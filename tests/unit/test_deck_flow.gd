## F1 单元测试：摸牌、弃牌堆重洗与两堆皆空的边界。
##
## 覆盖：A v1.6 2.4（摸牌统一从主牌堆顶取）、2.5（摸牌阶段摸 2 张）、
##       3.0.2 流转规则第 1/3/4 条、3.0.4 的 DK-03/DK-04/DK-06、
##       2.12 陷阱 T8；附录 E 的 U-06、U-07。
extends RefCounted

const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_deck_flow")
	_test_initial_piles(ctx)
	_test_opening_shuffle(ctx)
	_test_draw_order(ctx)
	_test_reshuffle_when_deck_exhausted(ctx)
	_test_both_piles_empty(ctx)
	_test_cross_boundary_draw(ctx)
	_test_shuffle_event_fields(ctx)


## 开局：主牌堆 160 张，弃牌堆 0 张（A 3.0.2 第 1 条）。
func _test_initial_piles(ctx: RefCounted) -> void:
	ctx.begin_test("开局主牌堆 160 张、弃牌堆 0 张")
	var session := Fixture.new_test_session()
	ctx.check(session.ready, "测试会话应建立成功：%s" % session.setup_error)
	if not session.ready:
		ctx.end_test()
		return
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 160, "主牌堆应为 160 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "弃牌堆应为 0 张")
	ctx.end_test()


## 开局洗牌：主牌堆「洗混后使用」，必须经统一随机源并写日志（A 2.1 / 3.0.2 第 6 条 / DK-03 / DK-04）。
func _test_opening_shuffle(ctx: RefCounted) -> void:
	ctx.begin_test("开局洗牌经 RngService 并写日志（DK-03 / DK-04）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "开局洗牌经 RngService 并写日志（DK-03 / DK-04）"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.eq(deck_ids.size(), 160, "开局主牌堆应为 160 张")
	# 160 张的 Fisher–Yates 需要 159 次取随机；调用次数大于 0 说明确实经 RngService 洗过牌。
	ctx.check(session.rng.get_call_count() > 0, "开局洗牌必须经 RngService 消耗随机数")
	var shuffle_events: Array = session.journal.by_type(EventJournalScript.EVENT_SHUFFLE)
	ctx.check(shuffle_events.size() > 0, "开局洗牌必须写入日志")
	if not shuffle_events.is_empty():
		var event: Dictionary = shuffle_events[0]
		ctx.eq(int(event.get("deck_after", -1)), 160, "开局洗牌后主牌堆应为 160 张")
		ctx.eq(int(event.get("discard_before", -1)), 0, "开局时弃牌堆应为 0 张")
		ctx.check(bool(event.get("skipped", true)) == false, "开局洗牌不应记成跳过")
	# 洗牌后顺序不应等于牌表录入顺序（录入顺序即 instance_id 1..160）。
	var file_order: Array = []
	for index in range(1, 161):
		file_order.append(index)
	ctx.check(deck_ids != file_order, "开局洗牌后主牌堆顺序不应等于牌表录入顺序")
	# 牌张守恒不受洗牌影响。
	ctx.eq(session.zones.total_cards_in_zones(), 165, "洗牌后牌张总数应守恒")
	ctx.check(session.zones.collect_invariant_violations().is_empty(), "洗牌后不变量应成立")
	ctx.end_test()


## 摸牌从主牌堆顶取，顺序确定。
func _test_draw_order(ctx: RefCounted) -> void:
	ctx.begin_test("摸牌从主牌堆顶依次取牌")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "摸牌从主牌堆顶依次取牌"):
		ctx.end_test()
		return
	var expected: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var first_two: Array = [expected[0], expected[1]]
	var draw: RefCounted = session.zones.draw_cards(1, 2, &"draw_phase")
	ctx.check(draw.ok, "摸 2 张应成功")
	ctx.eq_int_array(draw.drawn_card_ids, first_two, "摸到的牌应为原主牌堆前两张")
	ctx.eq(draw.reshuffle_count, 0, "未耗尽时不应重洗")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 158, "主牌堆应剩 158 张")
	ctx.eq(session.zones.hand_count(1), 2, "席位 1 手牌应为 2 张")
	for card_id in first_two:
		ctx.eq(
			String(session.store.card(card_id).current_zone_id), String(ZoneIds.hand(1)),
			"实体牌 %d 的当前区域应为手牌区" % card_id
		)
	ctx.end_test()


## U-06 / T8：主牌堆耗尽时，弃牌堆洗混后重新置入主牌堆。
func _test_reshuffle_when_deck_exhausted(ctx: RefCounted) -> void:
	ctx.begin_test("主牌堆耗尽时弃牌堆重洗入主牌堆（U-06 / T8）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "主牌堆耗尽时弃牌堆重洗入主牌堆（U-06 / T8）"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, deck_ids, &"drain")
		),
		"把 160 张全部移入弃牌堆"
	)
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 0, "主牌堆应为空")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 160, "弃牌堆应为 160 张")
	var draw: RefCounted = session.zones.draw_cards(1, 1, &"draw_after_drain")
	ctx.check(draw.ok, "重洗后摸牌不应报错")
	ctx.eq(draw.reshuffle_count, 1, "应发生一次重洗")
	ctx.eq(draw.drawn_card_ids.size(), 1, "应摸到 1 张")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 159, "重洗后主牌堆应为 159 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "重洗后弃牌堆应为 0 张")
	ctx.eq(session.zones.hand_count(1), 1, "手牌应为 1 张")
	ctx.eq(session.zones.total_cards_in_zones(), 165, "牌张总数应守恒")
	ctx.check(
		session.zones.collect_invariant_violations().is_empty(), "重洗后不变量应成立"
	)
	ctx.end_test()


## U-07 / DK-06：主牌堆与弃牌堆同时为空时摸牌不产生牌，也不报错。
func _test_both_piles_empty(ctx: RefCounted) -> void:
	ctx.begin_test("两堆皆空时摸牌不产生牌且不报错（U-07 / DK-06）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "两堆皆空时摸牌不产生牌且不报错（U-07 / DK-06）"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.hand(1), deck_ids, &"drain_to_hand")
		),
		"把主牌堆全部移入手牌（弃牌堆保持为空）"
	)
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 0, "主牌堆应为空")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "弃牌堆应为空")
	var draw: RefCounted = session.zones.draw_cards(2, 3, &"draw_empty")
	ctx.check(draw.ok, "两堆皆空时摸牌不得报错")
	ctx.eq(draw.drawn_card_ids.size(), 0, "不应摸到任何牌")
	ctx.eq(draw.empty_draw_count, 3, "应记录 3 次空摸")
	ctx.eq(draw.reshuffle_count, 0, "没有可重洗的牌")
	ctx.eq(session.zones.hand_count(2), 0, "席位 2 手牌应仍为 0")
	ctx.check(
		session.journal.by_type(EventJournalScript.EVENT_DRAW_EMPTY).size() > 0,
		"空摸应照常写入日志"
	)
	ctx.end_test()


## 跨越牌堆耗尽边界：先摸完旧堆顶，再摸重洗后的牌。
func _test_cross_boundary_draw(ctx: RefCounted) -> void:
	ctx.begin_test("跨越牌堆耗尽边界摸牌")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "跨越牌堆耗尽边界摸牌"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var top_card: int = deck_ids[0]
	var to_discard: Array = []
	for index in range(1, deck_ids.size()):
		to_discard.append(deck_ids[index])
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, to_discard, &"prepare_boundary"
			)
		),
		"只留 1 张在主牌堆"
	)
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 1, "主牌堆应剩 1 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 159, "弃牌堆应为 159 张")
	var draw: RefCounted = session.zones.draw_cards(1, 3, &"draw_crossing")
	ctx.check(draw.ok, "跨越边界的摸牌应成功")
	ctx.eq(draw.drawn_card_ids.size(), 3, "应摸到 3 张")
	ctx.eq(draw.drawn_card_ids[0], top_card, "第一张应来自耗尽前的主牌堆顶")
	ctx.eq(draw.reshuffle_count, 1, "应发生一次重洗")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 157, "主牌堆应剩 157 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "弃牌堆应被清空")
	ctx.eq(session.zones.hand_count(1), 3, "手牌应为 3 张")
	ctx.eq(session.zones.total_cards_in_zones(), 165, "牌张总数应守恒")
	ctx.end_test()


## DK-04：洗牌日志必须记录洗牌前的弃牌堆张数与洗牌后的主牌堆张数。
func _test_shuffle_event_fields(ctx: RefCounted) -> void:
	ctx.begin_test("洗牌事件记录洗牌前后的张数（DK-04）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "洗牌事件记录洗牌前后的张数（DK-04）"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, deck_ids, &"drain")
		),
		"把 160 张全部移入弃牌堆"
	)
	var draw: RefCounted = session.zones.draw_cards(1, 1, &"draw_after_drain")
	ctx.check(draw.ok, "重洗后摸牌应成功")
	var shuffle_events: Array = session.journal.by_type(EventJournalScript.EVENT_SHUFFLE)
	ctx.check(shuffle_events.size() > 0, "应存在洗牌事件")
	if shuffle_events.is_empty():
		ctx.end_test()
		return
	var event: Dictionary = shuffle_events[shuffle_events.size() - 1]
	ctx.eq(int(event.get("discard_before", -1)), 160, "应记录洗牌前的弃牌堆张数 160")
	ctx.eq(int(event.get("deck_after", -1)), 160, "应记录洗牌后的主牌堆张数 160")
	ctx.eq(int(event.get("moved", -1)), 160, "应记录重洗的牌数")
	ctx.check(bool(event.get("skipped", true)) == false, "该事件不应该是跳过状态")
	ctx.end_test()
