## F3 宝物、判定与拼点测试 —— A v1.8 3.6（宝物牌）／2.10（判定流程与宝物参与判定）／
## 2.11 与 3.6.7（拼点）／附录 E T37；B v1.2 14.6（拼点帧契约）；P-007 v1.1 变更 6；
## F-SPEC-001 S-05（拼点遮蔽）。
##
## 测试宝物为 GAP-008 已获准的专用测试数据（tests/fixtures/treasure_test_cards.json，
## 实例 9001～9005，无花色无点数、effect_id 为空），不进入正式内容清单。
##
## 覆盖：
##   宝物：置入宝物区、无上限不顶替、类型与区域双重隔离、无花色无点数（TR-01／TR-05／TR-10）；
##        宝物作为判定牌时由判定对象一并选定花色与点数，且不改变宝物本体属性（A 3.6.6）；
##   判定：自然翻出 → 改判 → 生效 → 判定牌去向（A 2.10 五步）；
##   拼点：私有提交与一次性揭示、双盲遮蔽、中断恢复、结算规则（A 2.11／3.6.7／B 14.6／T37）。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const PinDianFrameScript = preload("res://src/rules/settlement/pin_dian_frame.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f3_treasure_judgment_pindian")
	_test_treasure_zone_rules(ctx)
	_test_judgment_natural_reveal(ctx)
	_test_judgment_replace_card(ctx)
	_test_treasure_judgment_choice(ctx)
	_test_treasure_judgment_invalid_choice(ctx)
	_test_pin_dian_rank_compare(ctx)
	_test_pin_dian_treasure_rules(ctx)
	_test_pin_dian_privacy_and_reveal(ctx)
	_test_pin_dian_recovery_keeps_submissions(ctx)
	_test_pin_dian_dead_participant_skipped(ctx)
	_test_pin_dian_illegal_answers(ctx)
	_test_pin_dian_hidden_move_log(ctx)


## 正常＋边界：宝物区只能置入宝物牌、无数量上限、不顶替、不参与装备槽位；
## 宝物牌无花色无点数（A 3.6.2 TR-01／TR-05／TR-10、TR-15）。
## 覆盖牌名：（宝物为测试数据 test_baowu_jia／yi／bing，不属 43 个基础牌名）。
func _test_treasure_zone_rules(ctx: RefCounted) -> void:
	ctx.begin_test("正常＋边界：宝物区无上限不顶替、类型隔离、无花色点数（TR-01/05/10）")
	var session: RefCounted = Fixture.new_session(7701)
	if not Fixture.require_ready(session, ctx, "宝物区用例"):
		ctx.end_test()
		return
	var player: RefCounted = session.store.player(1)
	ctx.check(player.treasure_zone_id != player.equipment_zone_id,
		"宝物区必须是独立区域对象（DK-08）")
	for card_id in [9001, 9002, 9003]:
		var move: RefCounted = session.zones.move_cards(session.zones.make_request(
			Fixture.test_treasure_zone(), player.treasure_zone_id, [card_id], &"test_setup", false
		))
		ctx.expect_ok(move, "测试宝物 %d 应能置入宝物区" % card_id)
	ctx.eq(session.zones.treasure_count(1), 3, "宝物区没有数量上限且不顶替（TR-05）")
	ctx.eq(session.zones.equipment_count(1), 0, "宝物不得进入装备区")
	var definition: RefCounted = Fixture.definition_of(session, &"test_baowu_jia")
	ctx.check(definition != null, "测试宝物定义应存在于内容清单")
	if definition != null:
		ctx.check(definition.is_treasure(), "测试宝物应属于宝物大类")
		ctx.check(not definition.is_equipment(), "宝物不是装备牌（TR-03）")
		ctx.check(not definition.has_equip_slot(), "宝物不适用装备位（TR-02）")
	ctx.eq(session.zones.equip_slot_of(9001), CardEnums.EquipSlot.NOT_APPLICABLE,
		"宝物的装备位应为「不适用」")
	ctx.eq(String(session.kernel.rules_query().armor_definition_id(1)), "",
		"宝物区中的牌不得被当作防具（3.6.4）")
	var instance: RefCounted = session.store.card(9001)
	ctx.check(not instance.has_suit(), "宝物牌无花色（TR-10）")
	ctx.check(not instance.has_rank(), "宝物牌无点数（TR-10）")
	ctx.eq(int(instance.suit), CardEnums.SUIT_NONE, "无花色必须显式为 -1 而非 0")
	ctx.eq(int(instance.rank), CardEnums.RANK_NONE, "无点数必须显式为 -1 而非 0")
	ctx.end_test()


## 正常：判定流程的自然翻出（A 2.10 五步：亮出 → 生效 → 判定牌进弃牌堆）。
## 覆盖牌名：（判定机制；本例判定牌为红桃 2 闪）。
func _test_judgment_natural_reveal(ctx: RefCounted) -> void:
	ctx.begin_test("正常：判定自然翻出牌堆顶并由调用者读取结果（A 2.10）")
	var session: RefCounted = Fixture.new_session(7702)
	if not Fixture.require_ready(session, ctx, "判定自然翻出用例"):
		ctx.end_test()
		return
	var frame: RefCounted = Fixture.run_judgment(session, 2, 1, Fixture.C_JUDGE_HEART)
	ctx.check(frame.done, "判定帧应已结束")
	var result: Dictionary = frame.judgment_result()
	ctx.eq(int(result.get("suit", -99)), CardEnums.Suit.HEART, "自然翻出的花色应为红桃")
	ctx.eq(int(result.get("rank", -99)), 2, "自然翻出的点数应为 2")
	ctx.eq(int(result.get("final_card_id", -1)), Fixture.C_JUDGE_HEART, "最终判定牌应为翻出的实体牌")
	ctx.eq(int(result.get("judged_seat_id", -1)), 2, "判定对象应为席位 2")
	ctx.check(bool(result.get("natural", false)), "自然翻出的判定应标记 natural=true")
	ctx.check(not bool(result.get("chose_suit_rank", true)), "非宝物判定不应标记自由选花色")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_JUDGE_HEART)), "zone:discard_pile",
		"判定牌生效后应进入弃牌堆（A 2.10 第 5 步）")
	ctx.check(Fixture.actions(session, "judgment_revealed").size() == 1, "应记录一次判定亮出")
	ctx.check(Fixture.actions(session, "judgment_effective").size() == 1, "应记录一次判定生效")
	ctx.end_test()


## 边界／嵌套：改判用新牌替换判定牌后重新进入判定流程，原判定牌也进入弃牌堆（A 2.10 第 2 步）。
## 覆盖牌名：（判定机制；改判用牌为黑桃 2 八卦阵）。
func _test_judgment_replace_card(ctx: RefCounted) -> void:
	ctx.begin_test("边界：改判替换判定牌并重走走查流程（A 2.10 第 2 步）")
	var session: RefCounted = Fixture.new_session(7703)
	if not Fixture.require_ready(session, ctx, "改判用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_on_deck_top(session, Fixture.C_JUDGE_HEART), "测试置景：牌堆顶置红桃 2")
	var frame: RefCounted = session.kernel.new_judgment_frame(2, 1, "test_judgment", {})
	ctx.check(session.kernel.step_once() != null, "判定帧应能执行亮牌步骤")
	ctx.eq(String(frame.step_name()), "JUDGMENT_EFFECTIVE", "亮牌后应停在判定牌生效步骤之前")
	var problem: String = frame.replace_final_card(Fixture.C_JUDGE_SPADE_2)
	ctx.eq(problem, "", "在判定牌生效前改判应被接受")
	session.advance()
	ctx.check(frame.done, "改判后判定帧应能完成")
	var result: Dictionary = frame.judgment_result()
	ctx.eq(int(result.get("final_card_id", -1)), Fixture.C_JUDGE_SPADE_2, "最终判定牌应为改判后的牌")
	ctx.eq(int(result.get("suit", -99)), CardEnums.Suit.SPADE, "改判后花效应为黑桃")
	ctx.check(not bool(result.get("natural", true)), "改判的判定应标记 natural=false")
	ctx.eq(int(result.get("original_card_id", -1)), Fixture.C_JUDGE_HEART,
		"结果应保留原判定牌引用")
	ctx.check(Fixture.actions(session, "judgment_replaced").size() == 1, "应记录一次改判")
	ctx.end_test()


## 正常：最终判定牌为宝物时，由判定对象一次性选定花色与点数，只用于本次判定，
## 不改变宝物本体的无花色无点数属性（A 3.6.6 / B 第 6 章）。
## 覆盖牌名：（判定机制；判定牌为测试宝物 9001）。
func _test_treasure_judgment_choice(ctx: RefCounted) -> void:
	ctx.begin_test("正常：宝物判定由判定对象选定花色与点数且不改宝物本体（A 3.6.6）")
	var session: RefCounted = Fixture.new_session(7704)
	if not Fixture.require_ready(session, ctx, "宝物判定用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_on_deck_top(session, 9001), "测试置景：牌堆顶置测试宝物")
	var frame: RefCounted = session.kernel.new_judgment_frame(2, 1, "test_judgment", {
		"need_rank": true,
	})
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null
		and str(request.context.get("reason", "")) == "treasure_judgment_choice",
		"宝物判定应发布花色（与点数）选择询问（A 3.6.6）")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(request.kind_token(), "JUDGMENT_CHOICE", "宝物判定应使用 JUDGMENT_CHOICE 请求种类")
	ctx.eq(str(request.options), str(["spade", "heart", "club", "diamond"]),
		"应提供四种花色选项")
	ctx.check(bool(request.context.get("need_rank", false)), "闪电类判定应同时索要点数")
	ctx.check(session.submit_decision(2, {
		"request_id": String(request.request_id), "revision": int(session.state.revision),
		"kind": "JUDGMENT_CHOICE", "option": "spade", "rank": 7,
	}).accepted, "判定对象提交花色与点数应被接受")
	session.advance()
	ctx.check(frame.done, "宝物判定帧应已完成")
	var result: Dictionary = frame.judgment_result()
	ctx.check(bool(result.get("chose_suit_rank", false)), "结果应标记由判定对象选定")
	ctx.eq(int(result.get("suit", -99)), CardEnums.Suit.SPADE, "本次判定花色应为所选黑桃")
	ctx.eq(int(result.get("rank", -99)), 7, "本次判定点数应为所选 7")
	ctx.eq(int(result.get("final_card_id", -1)), 9001, "最终判定牌应为该宝物实体")
	var instance: RefCounted = session.store.card(9001)
	ctx.check(not instance.has_suit(), "选定花色不得写回宝物本体（A 3.6.6）")
	ctx.check(not instance.has_rank(), "选定点数不得写回宝物本体（A 3.6.6）")
	ctx.eq(String(Fixture.zone_of(session, 9001)), "zone:discard_pile",
		"判定完成后宝物判定牌应进入弃牌堆")
	ctx.end_test()


## 边界：宝物判定的非法花色与越界点数被拒绝且无副作用；请求保留（B 第 5、6 章）。
## 覆盖牌名：（判定机制；判定牌为测试宝物 9002）。
func _test_treasure_judgment_invalid_choice(ctx: RefCounted) -> void:
	ctx.begin_test("边界：宝物判定的非法花色／越界点数被拒绝且无副作用（A 3.6.6）")
	var session: RefCounted = Fixture.new_session(7705)
	if not Fixture.require_ready(session, ctx, "宝物判定非法选择用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_on_deck_top(session, 9002), "测试置景：牌堆顶置测试宝物")
	var frame: RefCounted = session.kernel.new_judgment_frame(2, 1, "test_judgment", {
		"need_rank": true,
	})
	session.advance()
	var request: RefCounted = session.pending_request()
	if request == null:
		ctx.check(false, "应发布宝物判定选择询问")
		ctx.end_test()
		return
	var revision := int(session.state.revision)
	var journal_size: int = session.journal.size()
	ctx.check(not session.submit_decision(2, {
		"request_id": String(request.request_id), "revision": revision,
		"kind": "JUDGMENT_CHOICE", "option": "none", "rank": 7,
	}).accepted, "不在候选内的花色应被拒绝")
	ctx.check(not session.submit_decision(2, {
		"request_id": String(request.request_id), "revision": revision,
		"kind": "JUDGMENT_CHOICE", "option": "spade", "rank": 99,
	}).accepted, "越界点数应被拒绝")
	ctx.check(not session.submit_decision(2, {
		"request_id": String(request.request_id), "revision": revision,
		"kind": "JUDGMENT_CHOICE", "option": "spade",
	}).accepted, "需要点数时缺少点数应被拒绝")
	ctx.eq(int(session.state.revision), revision, "被拒绝的选择不得改变修订号")
	ctx.eq(session.journal.size(), journal_size, "被拒绝的选择不得写入事件日志")
	ctx.check(session.pending_request() != null, "被拒绝后判定选择询问应保留")
	ctx.check(session.submit_decision(2, {
		"request_id": String(request.request_id), "revision": revision,
		"kind": "JUDGMENT_CHOICE", "option": "club", "rank": 9,
	}).accepted, "合法选择应被接受")
	session.advance()
	ctx.eq(int(frame.judgment_result().get("suit", -99)), CardEnums.Suit.CLUB,
		"最终花色应为合法提交的梅花")
	ctx.end_test()


## 正常：拼点点数严格最大者赢，最大点数并列则所有人都没赢；结果只有 WIN／NOT_WIN
## （A 2.11 / TR-16）。
## 覆盖牌名：（拼点机制；拼点牌为杀与无中生有等手牌）。
func _test_pin_dian_rank_compare(ctx: RefCounted) -> void:
	ctx.begin_test("正常：拼点点数比较与并列全员没赢，结果只有 WIN／NOT_WIN（A 2.11）")
	var session: RefCounted = Fixture.new_session(7706)
	if not Fixture.require_ready(session, ctx, "拼点点数用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持黑桃 7 杀")
	ctx.check(Fixture.give(session, 2, [23]), "测试置景：席位 2 持黑桃 8 杀")
	var frame: RefCounted = Fixture.start_pin_dian(session, 1, [1, 2], "test_pin_dian")
	var result: Dictionary = Fixture.auto(session, {
		"pin_dian_plan": [{"seat": 1, "card_id": Fixture.C_SHA_BLACK}, {"seat": 2, "card_id": 23}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(Fixture.ask_seats(result["asks"], "pin_dian_submit")), str([1, 2]),
		"发起者应先提交，其余参与者随后提交（B 14.6）")
	ctx.check(frame != null, "应能找到拼点帧")
	if frame != null:
		var results: Dictionary = frame.results()
		ctx.eq(str(results.get(1, "")), String(PinDianFrameScript.RESULT_NOT_WIN),
			"点数较小者应「没赢」")
		ctx.eq(str(results.get(2, "")), String(PinDianFrameScript.RESULT_WIN),
			"点数严格最大者应「赢」")
		ctx.eq(frame.result_reason(), "rank_compare", "结果原因应为点数比较")
		ctx.check(frame.is_winner(2), "席位 2 应为赢家")
		ctx.check(not frame.is_winner(1), "席位 1 不应为赢家")
		for seat_id in results.keys():
			var value := str(results[seat_id])
			ctx.check(value == String(PinDianFrameScript.RESULT_WIN)
				or value == String(PinDianFrameScript.RESULT_NOT_WIN),
				"拼点结果只能取 WIN／NOT_WIN（TR-16）")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_SHA_BLACK)), "zone:discard_pile",
		"拼点牌应进入弃牌堆（A 2.11）")
	ctx.check(Fixture.event_count(session, EventJournalScript.EVENT_CARD_USED) == 0,
		"拼点不是使用，不得产生使用事件（P-007 变更 6 第 5 条）")

	var tie: RefCounted = Fixture.new_session(7707)
	if not Fixture.require_ready(tie, ctx, "拼点并列用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(tie, 1, [21]), "测试置景：席位 1 持黑桃 7 杀")
	ctx.check(Fixture.give(tie, 2, [Fixture.C_WUZHONG]), "测试置景：席位 2 持红桃 7 无中生有")
	var tie_frame: RefCounted = Fixture.start_pin_dian(tie, 1, [1, 2], "test_pin_dian")
	Fixture.auto(tie, {
		"pin_dian_plan": [{"seat": 1, "card_id": 21}, {"seat": 2, "card_id": Fixture.C_WUZHONG}],
		"stop_at_turn": 2,
	})
	ctx.check(tie_frame != null, "应能找到并列用例的拼点帧")
	if tie_frame != null:
		ctx.eq(str(tie_frame.results().get(1, "")), String(PinDianFrameScript.RESULT_NOT_WIN),
			"最大点数并列时所有人都没赢（A 2.11）")
		ctx.eq(str(tie_frame.results().get(2, "")), String(PinDianFrameScript.RESULT_NOT_WIN),
			"最大点数并列时所有人都没赢（A 2.11）")
		ctx.eq(tie_frame.result_reason(), "rank_compare", "并列仍属点数比较分支")
	ctx.end_test()


## 正常／边界：宝物参与拼点——只有一人用宝物则该人赢；两人及以上用宝物则所有人都没赢，
## 含使用普通手牌的参与者（A 3.6.7）。
## 覆盖牌名：（拼点机制；拼点牌为测试宝物 9001／9002 与普通手牌）。
func _test_pin_dian_treasure_rules(ctx: RefCounted) -> void:
	ctx.begin_test("正常＋边界：宝物拼点规则（A 3.6.7）")
	var single: RefCounted = Fixture.new_session(7708)
	if not Fixture.require_ready(single, ctx, "单宝物拼点用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.take_treasure_to_hand(single, 1, 9001).ok, "测试置景：宝物 9001 入手牌")
	ctx.check(Fixture.give(single, 2, [23]), "测试置景：席位 2 持普通手牌")
	var single_frame: RefCounted = Fixture.start_pin_dian(single, 1, [1, 2], "test_pin_dian")
	Fixture.auto(single, {
		"pin_dian_plan": [{"seat": 1, "card_id": 9001}, {"seat": 2, "card_id": 23}],
		"stop_at_turn": 2,
	})
	ctx.check(single_frame != null, "应能找到单宝物拼点帧")
	if single_frame != null:
		ctx.eq(single_frame.result_reason(), "single_treasure", "只有一人用宝物时原因应为 single_treasure")
		ctx.check(single_frame.is_winner(1), "唯一使用宝物者应赢（A 3.6.7 第 1 条）")
		ctx.check(not single_frame.is_winner(2), "其他参与者应没赢")

	var double: RefCounted = Fixture.new_session(7709)
	if not Fixture.require_ready(double, ctx, "双宝物拼点用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.take_treasure_to_hand(double, 1, 9001).ok, "测试置景：宝物 9001 入手牌")
	ctx.check(Fixture.take_treasure_to_hand(double, 2, 9002).ok, "测试置景：宝物 9002 入手牌")
	ctx.check(Fixture.give(double, 3, [23]), "测试置景：席位 3 持普通手牌")
	var double_frame: RefCounted = Fixture.start_pin_dian(double, 1, [1, 2, 3], "test_pin_dian")
	var double_result: Dictionary = Fixture.auto(double, {
		"pin_dian_plan": [
			{"seat": 1, "card_id": 9001}, {"seat": 3, "card_id": 23}, {"seat": 2, "card_id": 9002},
		],
		"stop_at_turn": 2,
	})
	ctx.eq(str(Fixture.ask_seats(double_result["asks"], "pin_dian_submit")), str([1, 3, 2]),
		"其余参与者应按当前回合角色起的逆时针顺序过滤（B 14.6）")
	ctx.check(double_frame != null, "应能找到双宝物拼点帧")
	if double_frame != null:
		ctx.eq(double_frame.result_reason(), "two_or_more_treasures",
			"两人及以上用宝物时原因应为 two_or_more_treasures")
		for seat_id in [1, 2, 3]:
			ctx.eq(str(double_frame.results().get(seat_id, "")),
				String(PinDianFrameScript.RESULT_NOT_WIN),
				"两人及以上用宝物时所有人都没赢（A 3.6.7 第 2 条）")
	ctx.end_test()


## T37／S-05：全部提交前公共观察只见提交状态与数量，不见实体 ID／牌名／花色／点数／宝物类型；
## 全部提交后一次性揭示，揭示事件只发生一次（B 14.6 / P-007 变更 6 第 3、4 条）。
## 覆盖牌名：（拼点机制；拼点牌为杀）。
func _test_pin_dian_privacy_and_reveal(ctx: RefCounted) -> void:
	ctx.begin_test("T37/S-05：拼点全提交前遮蔽、全部提交后一次性揭示（B 14.6）")
	var session: RefCounted = Fixture.new_session(7710)
	if not Fixture.require_ready(session, ctx, "拼点遮蔽用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持黑桃 7 杀")
	ctx.check(Fixture.give(session, 2, [23]), "测试置景：席位 2 持黑桃 8 杀")
	var used_before := Fixture.event_count(session, EventJournalScript.EVENT_CARD_USED)
	var responded_before := Fixture.event_count(session, EventJournalScript.EVENT_CARD_RESPONDED)
	var frame: RefCounted = Fixture.start_pin_dian(session, 1, [1, 2], "test_pin_dian")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and str(request.context.get("reason", "")) == "pin_dian_submit",
		"应逐个询问私有提交（B 14.6）")
	if request == null:
		ctx.end_test()
		return
	ctx.check(not request.context.has("card_id"), "提交询问上下文不得携带实体牌 ID")
	ctx.check(not request.context.has("definition_id"), "提交询问上下文不得携带牌名")
	ctx.check(frame != null, "应能找到拼点帧")
	if frame == null:
		ctx.end_test()
		return
	var empty_state: Dictionary = frame.public_state(-1)
	ctx.check(not bool(empty_state.get("revealed", true)), "提交前不得标记已揭示")
	ctx.eq(str(empty_state.get("reveal_entries", [])), str([]), "提交前不得返回揭示条目")
	ctx.eq(str(empty_state.get("results", [])), str([]), "提交前不得返回结果")
	ctx.eq(str(empty_state.get("submitted_seat_ids", [])), str([]), "尚未提交时列表应为空")
	ctx.check(Fixture.cards_request(session, 1, [Fixture.C_SHA_BLACK]).accepted, "发起者提交应被接受")
	session.advance()
	var partial: Dictionary = frame.public_state(-1)
	ctx.eq(str(partial.get("submitted_seat_ids", [])), str([1]), "只见已提交席位")
	ctx.eq(int(partial.get("submitted_count", -1)), 1, "只见已提交数量")
	ctx.eq(str(partial.get("reveal_entries", [])), str([]), "全部提交前不得揭示条目")
	ctx.eq(str(partial.get("results", [])), str([]), "全部提交前不得返回结果")
	var other_view: Dictionary = frame.public_state(2)
	ctx.check(not other_view.has("own_submitted_card_id"),
		"尚未提交的参与者不得看到任何人的私有牌")
	ctx.check(not partial.has("private_cards"), "公共状态不得暴露私有牌表")
	# 权威帧局部字段保存真实值并可序列化（B 14.6：私有选择须可序列化）。
	var cursor: Dictionary = frame.cursor_state()
	var local: Dictionary = cursor.get("local", {})
	ctx.check(local.has("private_cards"), "权威帧局部字段应保存私有提交（可序列化）")
	var owner_view: Dictionary = frame.public_state(1)
	ctx.eq(int(owner_view.get("own_submitted_card_id", -1)), Fixture.C_SHA_BLACK,
		"原拥有者可查看自己的提交")
	ctx.eq(Fixture.actions(session, "pin_dian_reveal").size(), 0, "全部提交前不得揭示")
	ctx.check(Fixture.cards_request(session, 2, [23]).accepted, "后提交者提交应被接受")
	session.advance()
	ctx.eq(Fixture.actions(session, "pin_dian_reveal").size(), 1, "揭示事件只应发生一次")
	var revealed: Dictionary = frame.public_state(-1)
	ctx.check(bool(revealed.get("revealed", false)), "全部提交后应标记已揭示")
	ctx.eq((revealed.get("reveal_entries", []) as Array).size(), 2, "应一次性揭示全部拼点牌")
	ctx.eq(str((revealed.get("results", {}) as Dictionary).get(2, "")),
		String(PinDianFrameScript.RESULT_WIN), "点数较大者应赢")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_CARD_USED), used_before,
		"拼点不得产生使用事件（P-007 变更 6 第 5 条）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_CARD_RESPONDED), responded_before,
		"拼点不得产生打出事件（P-007 变更 6 第 5 条）")
	ctx.end_test()


## S-04／P-007：拼点提交期间插入结算后恢复同一帧——已提交记录保留、不重问已提交者、
## 不提前揭示（B 14.6 / P-007 变更 6 第 5 条）。
## 覆盖牌名：（拼点机制；拼点牌为杀）。
func _test_pin_dian_recovery_keeps_submissions(ctx: RefCounted) -> void:
	ctx.begin_test("S-04：拼点中断恢复保留私有提交且不重问已提交者（B 14.6）")
	var session: RefCounted = Fixture.new_session(7711)
	if not Fixture.require_ready(session, ctx, "拼点恢复用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(session, 2, [23]), "测试置景：席位 2 持杀")
	var frame: RefCounted = Fixture.start_pin_dian(session, 1, [1, 2], "test_pin_dian")
	session.advance()
	var first: RefCounted = session.pending_request()
	ctx.check(first != null and int(first.seat_id) == 1, "应首先询问发起者私有提交")
	if first == null:
		ctx.end_test()
		return
	ctx.check(Fixture.cards_request(session, 1, [Fixture.C_SHA_BLACK]).accepted, "发起者提交应被接受")
	session.advance()
	var second: RefCounted = session.pending_request()
	ctx.check(second != null and int(second.seat_id) == 2, "随后应询问第二位参与者")
	if frame == null:
		ctx.check(false, "应能找到拼点帧")
		ctx.end_test()
		return
	# 在第二位参与者提交前插入一次伤害→濒死→死亡的嵌套结算。
	Fixture.damage_into_dying(session, 3, 1)
	var resumed: RefCounted = null
	var guard := 0
	while guard < 40:
		guard += 1
		var current: RefCounted = session.pending_request()
		if current == null:
			session.advance()
			continue
		var reason := str(current.context.get("reason", ""))
		if reason == "rescue_dying":
			ctx.check(Fixture.cards_request(session, int(current.seat_id), []).accepted,
				"放弃救援应被接受")
			continue
		if reason == "pin_dian_submit":
			resumed = current
			break
		ctx.check(false, "嵌套结算期间出现了未预期的请求：%s" % reason)
		break
	ctx.check(resumed != null, "插入结算完成后应回到拼点提交询问")
	if resumed == null:
		ctx.end_test()
		return
	ctx.eq(int(resumed.seat_id), 2, "恢复后应只询问尚未提交的参与者，不重问已提交者")
	var cursor: Dictionary = frame.cursor_state()
	var local: Dictionary = cursor.get("local", {})
	ctx.check((local.get("submitted", {}) as Dictionary).has(1),
		"恢复后已提交记录必须保留（B 14.6）")
	ctx.eq(int((local.get("private_cards", {}) as Dictionary).get(1, -1)), Fixture.C_SHA_BLACK,
		"恢复后私有提交牌引用必须保留")
	ctx.check(not bool(cursor.get("revealed", false)), "恢复后不得提前揭示")
	ctx.eq(Fixture.actions(session, "pin_dian_reveal").size(), 0, "恢复后仍不得揭示")
	ctx.check(Fixture.cards_request(session, 2, [23]).accepted, "恢复后剩余参与者提交应被接受")
	session.advance()
	ctx.eq(Fixture.actions(session, "pin_dian_reveal").size(), 1, "全部提交后应恰好揭示一次")
	ctx.eq(str(frame.results().get(2, "")), String(PinDianFrameScript.RESULT_WIN),
		"恢复后结果应正常计算")
	ctx.end_test()


## 边界：参与者在拼点开始前已阵亡时跳过，不产生提交询问，也不产生结果条目（A 2.9 / 2.11）。
## 覆盖牌名：（拼点机制；拼点牌为杀）。
func _test_pin_dian_dead_participant_skipped(ctx: RefCounted) -> void:
	ctx.begin_test("边界：已阵亡的拼点参与者被跳过（A 2.9）")
	var session: RefCounted = Fixture.new_session(7712)
	if not Fixture.require_ready(session, ctx, "拼点阵亡参与者用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(session, 2, [23]), "测试置景：席位 2 持杀")
	session.kernel.start_death(2, -1, &"test_death")
	session.advance()
	ctx.check(not session.store.player(2).alive, "用例前置：席位 2 应已阵亡")
	session.kernel.consume_pending_request()
	var frame: RefCounted = Fixture.start_pin_dian(session, 1, [1, 2], "test_pin_dian")
	var result: Dictionary = Fixture.auto(session, {
		"pin_dian_plan": [{"seat": 1, "card_id": Fixture.C_SHA_BLACK}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(Fixture.ask_seats(result["asks"], "pin_dian_submit")), str([1]),
		"已阵亡的参与者不应被询问（A 2.9）")
	ctx.check(frame != null, "应能找到拼点帧")
	if frame != null:
		ctx.eq((frame.public_state(-1).get("reveal_entries", []) as Array).size(), 1,
			"只应揭示实际提交的一人")
		ctx.eq(str(frame.results().get(1, "")), String(PinDianFrameScript.RESULT_WIN),
			"唯一提交者的点数严格最大，应判为赢")
		ctx.check(not frame.results().has(2), "未提交的参与者不应出现在结果中")
	ctx.end_test()


## 边界：拼点的非法／过期／重复答复一律拒绝且不改变已有提交；合法提交进入处理区面朝下暂存
## （B 14.6 / P-007 变更 6 第 6 条）。
## 覆盖牌名：（拼点机制；拼点牌为杀）。
func _test_pin_dian_illegal_answers(ctx: RefCounted) -> void:
	ctx.begin_test("边界：拼点非法／重复答复被拒绝且不改变提交（B 14.6）")
	var session: RefCounted = Fixture.new_session(7713)
	if not Fixture.require_ready(session, ctx, "拼点非法答复用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(session, 2, [23]), "测试置景：席位 2 持杀")
	Fixture.start_pin_dian(session, 1, [1, 2], "test_pin_dian")
	session.advance()
	var request: RefCounted = session.pending_request()
	if request == null:
		ctx.check(false, "应发布拼点提交询问")
		ctx.end_test()
		return
	var revision := int(session.state.revision)
	var journal_size: int = session.journal.size()
	var request_id := String(request.request_id)
	ctx.check(not session.submit_decision(1, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [999999],
	}).accepted, "不存在的牌应被拒绝")
	ctx.check(not session.submit_decision(1, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [23],
	}).accepted, "他人手牌不在本人候选内，应被拒绝")
	ctx.check(not session.submit_decision(1, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [],
	}).accepted, "拼点提交不允许放弃（can_pass=false）")
	ctx.eq(String(session.submit_decision(2, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [23],
	}).error_code), "WRONG_SEAT", "非接收角色的答复应报 WRONG_SEAT")
	ctx.eq(int(session.state.revision), revision, "被拒绝的答复不得改变修订号")
	ctx.eq(session.journal.size(), journal_size, "被拒绝的答复不得写入事件日志")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_SHA_BLACK)),
		String(session.store.player(1).hand_zone_id), "被拒绝的答复不得移动任何牌")
	ctx.check(Fixture.cards_request(session, 1, [Fixture.C_SHA_BLACK]).accepted, "合法提交应被接受")
	ctx.check(not session.submit_decision(1, {
		"request_id": request_id, "revision": int(session.state.revision),
		"kind": "CHOOSE_CARDS", "card_ids": [Fixture.C_SHA_BLACK],
	}).accepted, "同一请求不得被消费两次")
	session.advance()
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_SHA_BLACK)), "zone:processing",
		"合法提交的牌应面朝下暂存于处理区（B 14.6）")
	var next: RefCounted = session.pending_request()
	ctx.check(next != null and int(next.seat_id) == 2, "应继续询问下一位参与者")
	ctx.end_test()


## 规范断言：拼点的秘密移动在做公开投影的移牌日志中同样遮蔽实体关联（P-007 变更 6 第 6 条 / S-05）。
## 覆盖牌名：（拼点机制）。
## 本用例守护该条文（引擎已实现）：秘密移牌的公开日志不得再暴露实体关联。
func _test_pin_dian_hidden_move_log(ctx: RefCounted) -> void:
	ctx.begin_test("规范：拼点面朝下移牌的 ZONE_MOVE 遮蔽实体关联（P-007 变更 6 第 6 条）")
	var session: RefCounted = Fixture.new_session(7714)
	if not Fixture.require_ready(session, ctx, "拼点移牌遮蔽用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(session, 2, [23]), "测试置景：席位 2 持杀")
	var frame: RefCounted = Fixture.start_pin_dian(session, 1, [1, 2], "test_pin_dian")
	ctx.check(frame != null, "应建立拼点帧")
	session.advance()
	if session.pending_request() == null:
		ctx.check(false, "应发布拼点提交询问")
		ctx.end_test()
		return
	ctx.check(Fixture.cards_request(session, 1, [Fixture.C_SHA_BLACK]).accepted, "提交应被接受")
	session.advance()
	var hidden_moves: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_ZONE_MOVE):
		var item: Dictionary = record
		if str((item.get("context", {}) as Dictionary).get("projection", "")) \
				== "private_until_all_submitted":
			hidden_moves.append(item)
	ctx.eq(hidden_moves.size(), 1, "应记录一次面朝下的秘密移动")
	if hidden_moves.size() == 1:
		var event: Dictionary = hidden_moves[0]
		ctx.check(not event.has("card_ids"),
			"秘密移动的公开日志不得包含实体牌 ID（P-007 变更 6 第 6 条）")
		ctx.eq(str(event.get("cards_masked", false)), "true",
			"秘密移动应显式标记牌面已遮蔽")
	ctx.end_test()
