## F1 单元测试：权威状态的不变量（一牌一区、区域一致性、类型与容量、牌张守恒）。
##
## 覆盖：A v1.6 2.4（一张牌在同一时刻只能处于一个区域）、3.0.2 第 7 条（场上牌总量恒等）、
##       3.0.4 DK-02；B v1.0 第 4 章 ZoneState、第 5 章 move_cards。
extends RefCounted

const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_invariants")
	_test_initial_invariants(ctx)
	_test_invariants_after_moves(ctx)
	_test_conservation(ctx)
	_test_failed_move_keeps_signature(ctx)


## 初始状态即满足全部不变量。
func _test_initial_invariants(ctx: RefCounted) -> void:
	ctx.begin_test("开局状态满足一牌一区与区域一致性")
	var session := Fixture.new_test_session()
	ctx.check(session.ready, "测试会话应建立成功：%s" % session.setup_error)
	if not session.ready:
		ctx.end_test()
		return
	var violations: PackedStringArray = session.zones.collect_invariant_violations()
	ctx.check(violations.is_empty(), "开局不应有不变量违规：%s" % "；".join(violations))
	ctx.eq(session.state.cards.size(), 165, "应有 160 张基础牌与 5 张测试宝物")
	ctx.eq(session.zones.total_cards_in_zones(), 165, "区域内的牌数合计应与实体牌总数一致")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 160, "主牌堆应为 160 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "弃牌堆应为 0 张")
	ctx.eq(session.zones.cards_in(ZoneIds.PROCESSING).size(), 0, "处理区应为 0 张")
	ctx.eq(session.store.zone(ZoneIds.out_of_game(&"f1_test_treasure_source")).size(), 5,
		"测试场外牌堆应有 5 张宝物")
	ctx.end_test()


## 连续多类合法移动后不变量仍然成立。
func _test_invariants_after_moves(ctx: RefCounted) -> void:
	ctx.begin_test("多次合法移动后不变量仍成立")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "多次合法移动后不变量仍成立"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, [deck_ids[0], deck_ids[1]], &"f1_test"
			)
		),
		"两张进弃牌堆"
	)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.DISCARD_PILE, ZoneIds.hand(3), [deck_ids[0]], &"f1_test"
			)
		),
		"弃牌堆的牌进入席位 3 手牌"
	)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.PROCESSING, [deck_ids[2]], &"f1_test")
		),
		"一张进入处理区"
	)
	var violations: PackedStringArray = session.zones.collect_invariant_violations()
	ctx.check(violations.is_empty(), "移动后不应有不变量违规：%s" % "；".join(violations))
	ctx.eq(session.zones.cards_in(ZoneIds.PROCESSING).size(), 1, "处理区应有 1 张")
	ctx.eq(session.zones.hand_count(3), 1, "席位 3 手牌应为 1 张")
	ctx.end_test()


## 牌张守恒：所有区域的牌数之和恒等于实体牌总数（A 3.0.2 第 7 条）。
func _test_conservation(ctx: RefCounted) -> void:
	ctx.begin_test("任何变更后牌张守恒")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "任何变更后牌张守恒"):
		ctx.end_test()
		return
	var total: int = session.state.cards.size()
	ctx.eq(session.zones.total_cards_in_zones(), total, "初始守恒")
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var rejected: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.treasure(1), [deck_ids[0]], &"f1_test"
		)
	)
	ctx.expect_any_fail(rejected, "普通牌进宝物区应被拒绝")
	ctx.eq(session.zones.total_cards_in_zones(), total, "非法请求被拒后守恒")
	# 抽干主牌堆并摸牌，触发重洗，仍然守恒。
	var remaining: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, remaining, &"f1_test")
		),
		"把主牌堆全部移入弃牌堆"
	)
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 0, "主牌堆应为空")
	var draw: RefCounted = session.zones.draw_cards(1, 3, &"f1_test")
	ctx.check(draw.ok, "重洗后摸牌应成功")
	ctx.eq(draw.reshuffle_count, 1, "应触发一次弃牌堆重洗")
	ctx.eq(session.zones.total_cards_in_zones(), total, "重洗与摸牌后仍守恒")
	ctx.check(
		session.zones.collect_invariant_violations().is_empty(),
		"重洗后不变量应成立"
	)
	ctx.end_test()


## 被拒绝的请求不得改变状态（含修订号、区域、实体记录与日志）。
func _test_failed_move_keeps_signature(ctx: RefCounted) -> void:
	ctx.begin_test("被拒请求不改变状态签名")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "被拒请求不改变状态签名"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var signature_before: String = session.state_signature()
	var revision_before: int = session.state.revision
	var journal_before: int = session.journal.size()
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.treasure(1), [deck_ids[0]], &"f1_test"
		)
	)
	ctx.expect_any_fail(result, "普通牌进宝物区")
	ctx.eq(session.state.revision, revision_before, "修订号不应变化")
	ctx.eq(session.journal.size(), journal_before, "被拒请求不应写入事件日志")
	ctx.eq(session.state_signature(), signature_before, "状态签名不应变化")
	ctx.end_test()
