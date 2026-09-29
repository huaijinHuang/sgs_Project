## F1 单元测试：确定性与可复现性。
##
## 覆盖：A v1.6 7.3 的 DT-04（同种子加同输入序列必须得到完全一致的状态与日志，
##       列为回归测试项）、附录 E 的 R-02（同一对局跑两遍比对日志）在 F1 范围内的子集。
##
## 运行期错误的口径：引擎的 SCRIPT ERROR 写在 stderr，GDScript 内部无法读取自身 stderr，
## 因此由外层检查脚本 tools/checks/run_headless_check.ps1 统一扫描 stdout+stderr，
## 出现 SCRIPT ERROR / Parse Error 即判失败（见 F2 审计 H-1 的处理记录）。
extends RefCounted

const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_determinism")
	_test_same_seed_same_signature(ctx)
	_test_same_seed_same_journal(ctx)
	_test_different_seed_differs(ctx)


## 同种子 + 同操作序列 → 完全一致的状态签名。
func _test_same_seed_same_signature(ctx: RefCounted) -> void:
	ctx.begin_test("同种子同操作序列得到相同状态与随机状态（DT-04）")
	var first := _run_sequence(20260929)
	var second := _run_sequence(20260929)
	if not Fixture.require_ready(first, ctx, "第一个会话"):
		ctx.end_test()
		return
	if not Fixture.require_ready(second, ctx, "第二个会话"):
		ctx.end_test()
		return
	ctx.eq(first.rng.get_seed(), second.rng.get_seed(), "种子应一致")
	ctx.eq(first.rng.get_state(), second.rng.get_state(), "结束时随机状态应一致")
	ctx.eq(first.rng.get_call_count(), second.rng.get_call_count(), "随机调用次数应一致")
	ctx.eq(first.state_signature(), second.state_signature(), "状态签名应逐字一致")
	ctx.eq_int_array(
		first.zones.cards_in(ZoneIds.MAIN_DECK),
		second.zones.cards_in(ZoneIds.MAIN_DECK),
		"重洗后的主牌堆顺序应一致"
	)
	ctx.end_test()


## 同种子两次运行的事件日志逐行一致（R-02 在 F1 范围内的子集）。
func _test_same_seed_same_journal(ctx: RefCounted) -> void:
	ctx.begin_test("同种子两次运行的事件日志逐行一致（R-02 子集）")
	var first := _run_sequence(555)
	var second := _run_sequence(555)
	if not Fixture.require_ready(first, ctx, "第一个会话"):
		ctx.end_test()
		return
	if not Fixture.require_ready(second, ctx, "第二个会话"):
		ctx.end_test()
		return
	var first_lines: PackedStringArray = first.journal.to_lines()
	var second_lines: PackedStringArray = second.journal.to_lines()
	ctx.eq(first_lines.size(), second_lines.size(), "事件条数应一致")
	ctx.check(first_lines.size() > 0, "应产生事件日志")
	var mismatched := 0
	var limit: int = mini(first_lines.size(), second_lines.size())
	for index in range(limit):
		if first_lines[index] != second_lines[index]:
			mismatched += 1
	ctx.eq(mismatched, 0, "事件日志应逐行一致")
	ctx.end_test()


## 不同种子必须产生不同的随机结果（洗牌顺序不同）。
func _test_different_seed_differs(ctx: RefCounted) -> void:
	ctx.begin_test("不同种子产生不同的洗牌顺序")
	var first := _run_sequence(1)
	var second := _run_sequence(2)
	if not Fixture.require_ready(first, ctx, "第一个会话"):
		ctx.end_test()
		return
	if not Fixture.require_ready(second, ctx, "第二个会话"):
		ctx.end_test()
		return
	var first_deck: Array = first.zones.cards_in(ZoneIds.MAIN_DECK)
	var second_deck: Array = second.zones.cards_in(ZoneIds.MAIN_DECK)
	ctx.eq(first_deck.size(), second_deck.size(), "两个会话的主牌堆张数应一致")
	ctx.check(first_deck != second_deck, "不同种子的重洗顺序应不同")
	ctx.end_test()


## 固定的操作序列：摸牌 → 弃牌 → 手牌弃置 → 抽干主牌堆 → 跨边界摸牌。
func _run_sequence(seed_value: int) -> RefCounted:
	var session := Fixture.new_test_session(seed_value)
	if not session.ready:
		return session
	session.zones.draw_cards(1, 3, &"seq_draw")
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var to_discard: Array = []
	for index in range(mini(5, deck_ids.size())):
		to_discard.append(deck_ids[index])
	session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, to_discard, &"seq_discard")
	)
	var hand_ids: Array = session.zones.cards_in(ZoneIds.hand(1))
	var to_discard_from_hand: Array = []
	for index in range(mini(2, hand_ids.size())):
		to_discard_from_hand.append(hand_ids[index])
	session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.hand(1), ZoneIds.DISCARD_PILE, to_discard_from_hand, &"seq_discard_hand"
		)
	)
	var remaining: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, remaining, &"seq_drain")
	)
	session.zones.draw_cards(2, 4, &"seq_draw2")
	return session
