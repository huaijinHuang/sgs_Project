## F4-A 用例：无牌判定（T43／T44；A v1.9 2.10 / P-008 GAP-F3-007 / B v1.3.2 15.1）。
##
## 断言目标：主牌堆空先重洗；重洗后仍空 → 显式 NO_RESULT／DECK_EXHAUSTED；
## 不产生虚假判定牌、判定时机或依赖该结果的效果；延时牌弃置一次，闪电不传递；
## 八卦阵不获得虚拟闪并继续正常闪响应；主牌空而弃牌非空时先重洗再正常判定。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_judgment_no_result")
	_test_t43_indulgence_no_result(ctx)
	_test_t43_supply_shortage_no_result(ctx)
	_test_t43_lightning_no_result_no_transfer(ctx)
	_test_t44_baguazhen_no_virtual_dodge(ctx)
	_test_t44_main_deck_empty_discard_nonempty_reshuffles(ctx)


## 每条无结果判定只写一次诊断事件，且不产生判定牌移动。
func _check_no_result_invariants(
	ctx: RefCounted, session: RefCounted, action: String, trick_card_id: int, label: String
) -> void:
	var diagnostics: Array = Fixture.actions(session, "judgment_no_result")
	ctx.eq(diagnostics.size(), 1, "%s：应恰好记录一次 judgment_no_result 诊断" % label)
	if diagnostics.size() == 1:
		var record: Dictionary = diagnostics[0]
		ctx.eq(str(record.get("status", "")), "NO_RESULT", "%s：状态应为 NO_RESULT" % label)
		ctx.eq(str(record.get("reason", "")), "DECK_EXHAUSTED", "%s：原因应为 DECK_EXHAUSTED" % label)
		ctx.check(not record.has("card_id") or int(record.get("card_id", -1)) < 0,
			"%s：无结果不得携带虚构判定牌（A v1.9 2.10）" % label)
		ctx.check(int(record.get("initiator_frame_id", -1)) >= 0, "%s：应记录判定发起帧" % label)
	var revealed: Array = Fixture.actions(session, "judgment_revealed")
	ctx.eq(revealed.size(), 0, "%s：无结果不得产生翻牌事件" % label)
	var effective: Array = Fixture.actions(session, "judgment_effective")
	ctx.eq(effective.size(), 0, "%s：无结果不得产生判定生效时机" % label)
	var discarded: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_ZONE_MOVE):
		var item: Dictionary = record
		if str(item.get("reason", "")) == "delayed_trick_no_result":
			discarded.append(item)
	ctx.eq(discarded.size(), 1, "%s：延时牌应只按无结果弃置一次" % label)
	if discarded.size() == 1:
		ctx.eq(str(discarded[0].get("target_zone_id", "")), "zone:discard_pile",
			"%s：无结果弃置的目标应是弃牌堆" % label)
		ctx.eq_int_array(Array(discarded[0].get("card_ids", [])), [trick_card_id],
			"%s：无结果应弃置发起判定的那一张延时牌" % label)
	ctx.eq(F4A.action_count(session, "delayed_trick_resolved"), 0,
		"%s：不得按「正常结算」重复弃置延时牌" % label)
	ctx.eq(F4A.action_count(session, action), 1, "%s：应记录一次 %s" % [label, action])


func _test_t43_indulgence_no_result(ctx: RefCounted) -> void:
	ctx.begin_test("T43-A：两堆皆空时乐不思蜀判定无结果，不跳过出牌阶段")
	var session: RefCounted = F4A.new_session(7811)
	if not Fixture.require_ready(session, ctx, "无结果-乐不思蜀"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_judgment(session, 2, Fixture.C_LEBUSISHU, 1), "置景：乐不思蜀在席位 2 判定区")
	var sink := F4A.empty_both_piles(session)
	ctx.check(F4A.both_piles_empty(session), "前置：主牌堆与弃牌堆皆空")
	ctx.check(String(sink) != "", "前置：已建立场外承接区")
	var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 6})
	ctx.check(not str(driven["stop_reason"]).begins_with("no_request:ERROR"),
		"无结果不得作为引擎错误中断推进：%s" % str(driven["stop_reason"]))
	_check_no_result_invariants(ctx, session, "indulgence_judgment_no_result", Fixture.C_LEBUSISHU, "乐不思蜀")
	ctx.check(not F4A.phase_skipped(session, 2, F2Enums.Phase.PLAY),
		"无结果不等于失败：不得跳过席位 2 的出牌阶段（A v1.9 2.10）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 0,
		"无结果判定不得造成任何伤害")
	ctx.end_test()


func _test_t43_supply_shortage_no_result(ctx: RefCounted) -> void:
	ctx.begin_test("T43-B：两堆皆空时兵粮寸断判定无结果，不跳过摸牌阶段")
	var session: RefCounted = F4A.new_session(7812)
	if not Fixture.require_ready(session, ctx, "无结果-兵粮寸断"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_judgment(session, 2, Fixture.C_BINGLIANG, 1), "置景：兵粮寸断在席位 2 判定区")
	F4A.empty_both_piles(session)
	ctx.check(F4A.both_piles_empty(session), "前置：两堆皆空")
	var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 6})
	ctx.check(not str(driven["stop_reason"]).begins_with("no_request:ERROR"),
		"无结果不得作为引擎错误中断推进：%s" % str(driven["stop_reason"]))
	_check_no_result_invariants(ctx, session, "supply_shortage_judgment_no_result", Fixture.C_BINGLIANG, "兵粮寸断")
	ctx.check(not F4A.phase_skipped(session, 2, F2Enums.Phase.DRAW),
		"无结果不等于失败：不得跳过席位 2 的摸牌阶段（A v1.9 2.10）")
	ctx.end_test()


func _test_t43_lightning_no_result_no_transfer(ctx: RefCounted) -> void:
	ctx.begin_test("T43-C：两堆皆空时闪电判定无结果，不造成伤害也不传递")
	var session: RefCounted = F4A.new_session(7813)
	if not Fixture.require_ready(session, ctx, "无结果-闪电"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_judgment(session, 2, Fixture.C_SHANDIAN, 1), "置景：闪电在席位 2 判定区")
	F4A.empty_both_piles(session)
	ctx.check(F4A.both_piles_empty(session), "前置：两堆皆空")
	var health_before: int = int(session.store.player(2).health)
	var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 6})
	ctx.check(not str(driven["stop_reason"]).begins_with("no_request:ERROR"),
		"无结果不得作为引擎错误中断推进：%s" % str(driven["stop_reason"]))
	_check_no_result_invariants(ctx, session, "shandian_judgment_no_result", Fixture.C_SHANDIAN, "闪电")
	var records: Array = Fixture.actions(session, "shandian_judgment_no_result")
	var record: Dictionary = records[0] if not records.is_empty() else {}
	ctx.eq(bool(record.get("triggered", true)), false, "无结果不得视为闪电触发")
	ctx.eq(bool(record.get("transferred", true)), false, "无结果时闪电不传递（A v1.9 3.4）")
	ctx.eq(F4A.action_count(session, "shandian_transferred"), 0, "不得记录闪电传递")
	ctx.eq(int(session.store.player(2).health), health_before, "无结果不得造成闪电伤害")
	for seat_id in session.state.seat_id_list():
		var player: RefCounted = session.store.player(int(seat_id))
		var judgment_ids: Array = session.zones.cards_in(player.judgment_zone_id)
		ctx.check(not judgment_ids.has(Fixture.C_SHANDIAN),
			"闪电不得停留在任何角色的判定区（席位 %d）" % int(seat_id))
	ctx.end_test()


func _test_t44_baguazhen_no_virtual_dodge(ctx: RefCounted) -> void:
	ctx.begin_test("T44-A：两堆皆空时八卦阵判定无结果，不获得虚拟闪并继续正常闪响应")
	var session: RefCounted = F4A.new_session(7814)
	if not Fixture.require_ready(session, ctx, "无结果-八卦阵"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 2, Fixture.C_EQ_BAGUA), "置景：席位 2 装备八卦阵")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "置景：席位 1 持杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	F4A.empty_both_piles(session)
	ctx.check(F4A.both_piles_empty(session), "前置：两堆皆空")
	var confirm: RefCounted = F4A.advance_until_reason(session, "baguazhen_confirm")
	ctx.check(confirm != null, "应询问是否发动八卦阵")
	if confirm == null:
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 2, "use_baguazhen").accepted, "选择发动八卦阵应被接受")
	var dodge: RefCounted = F4A.advance_until_reason(session, "slash_target_response")
	ctx.check(dodge != null, "无结果后应继续原来的合法闪响应流程（A v1.9 2.10）")
	var diagnostics: Array = Fixture.actions(session, "baguazhen_judgment_no_result")
	ctx.eq(diagnostics.size(), 1, "应记录一次八卦阵判定无结果")
	if diagnostics.size() == 1:
		ctx.eq(bool((diagnostics[0] as Dictionary).get("virtual_dodge", true)), false,
			"无结果不得授予虚拟闪")
	ctx.eq(F4A.action_count(session, "baguazhen_judgment"), 0, "无结果不得记录正常八卦阵判定结果")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_SLASH_DODGED), 0,
		"无结果不得产生「杀被闪抵消」事件")
	var virtual_responds := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_CARD_RESPONDED):
		if bool((record as Dictionary).get("virtual", false)):
			virtual_responds += 1
	ctx.eq(virtual_responds, 0, "不得产生任何虚拟响应的牌事件")
	ctx.eq(Fixture.actions(session, "judgment_revealed").size(), 0, "无虚假判定牌移动")
	if dodge != null:
		ctx.check(Fixture.cards_request(session, 2, []).accepted, "正常闪响应中放弃应被接受")
		session.advance()
		ctx.eq(int(session.store.player(2).health), 3, "继续正常响应后该杀应正常结算 1 点伤害")
	ctx.end_test()


func _test_t44_main_deck_empty_discard_nonempty_reshuffles(ctx: RefCounted) -> void:
	ctx.begin_test("T44-B：主牌堆空而弃牌堆非空时先重洗，再正常判定")
	var session: RefCounted = F4A.new_session(7815)
	if not Fixture.require_ready(session, ctx, "重洗-八卦阵"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 2, Fixture.C_EQ_BAGUA), "置景：席位 2 装备八卦阵")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "置景：席位 1 持杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	ctx.expect_ok(F4A.drain_main_deck_to_discard(session), "置景：主牌堆清空、弃牌堆非空")
	ctx.eq(session.store.zone(session.kernel.zone_main_deck()).size(), 0, "前置：主牌堆为空")
	ctx.check(session.store.zone(session.kernel.zone_discard_pile()).size() > 0, "前置：弃牌堆非空")
	var shuffles_before: int = Fixture.event_count(session, EventJournalScript.EVENT_SHUFFLE)
	var confirm: RefCounted = F4A.advance_until_reason(session, "baguazhen_confirm")
	ctx.check(confirm != null, "应询问是否发动八卦阵")
	if confirm == null:
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 2, "use_baguazhen").accepted, "选择发动八卦阵应被接受")
	# 判定需要亮牌：应先重洗弃牌堆，再正常翻出判定牌。
	var guard := 0
	while guard < 8 and F4A.action_count(session, "baguazhen_judgment") == 0 \
			and Fixture.actions(session, "judgment_revealed").is_empty():
		guard += 1
		if session.pending_request() != null:
			break
		session.advance()
	ctx.check(Fixture.event_count(session, EventJournalScript.EVENT_SHUFFLE) > shuffles_before,
		"主牌堆空而弃牌堆非空时应先重洗（A 3.0.2 第 3 条）")
	ctx.eq(Fixture.actions(session, "judgment_revealed").size(), 1, "重洗后应正常翻出判定牌")
	ctx.eq(Fixture.actions(session, "judgment_no_result").size(), 0, "重洗后不得判定为无结果")
	ctx.eq(F4A.action_count(session, "baguazhen_judgment"), 1, "应记录一次正常八卦阵判定")
	var judged_records: Array = Fixture.actions(session, "baguazhen_judgment")
	var revealed_records: Array = Fixture.actions(session, "judgment_revealed")
	if judged_records.size() == 1 and revealed_records.size() == 1:
		var judged: Dictionary = judged_records[0]
		var revealed: Dictionary = revealed_records[0]
		ctx.eq(int(judged.get("judged_suit", -999)), int(revealed.get("suit", -998)),
			"八卦阵判定的花色必须来自实际翻出的判定牌")
	ctx.end_test()
