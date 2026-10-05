## F4-A 用例：雌雄双股剑两级询问（T48／F4-I03；A v1.9 3.5.1 / B v1.3.2 15.4 DEF-03）。
##
## 断言目标：使用者先决定发动／不发动；发动后目标二选一且 can_pass=false；
## 无手牌时只有摸牌选项；有牌可弃恰一张或令来源摸牌；拒绝伪造 pass、空选项、
## 空弃与陈旧输入；技能处理完成后才询问闪，未答复保持等待。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")


## 置景：席位 1 装备雌雄双股剑并持有杀，双方异性别，进入出牌阶段。
func _scene(
	ctx: RefCounted, seed_value: int, target_cards: Array, source_cards: Array = []
) -> RefCounted:
	var session: RefCounted = F4A.new_session(seed_value)
	if not Fixture.require_ready(session, ctx, "雌雄双股剑场景"):
		return null
	ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_CIXIONG), "置景：装备雌雄双股剑")
	var hand: Array = [Fixture.C_SHA_BLACK]
	hand.append_array(source_cards)
	ctx.check(Fixture.give(session, 1, hand), "置景：席位 1 持杀")
	if not target_cards.is_empty():
		ctx.check(Fixture.give(session, 2, target_cards), "置景：席位 2 持牌")
	session.store.player(1).gender = 1
	session.store.player(2).gender = 2
	if not Fixture.advance_to_play(session):
		ctx.check(false, "应能推进到出牌阶段")
		return null
	return session


## 使用杀并停在「使用者发动询问」上。
func _use_and_reach_confirm(session: RefCounted) -> RefCounted:
	var decision: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2])
	if not decision.accepted:
		return null
	return F4A.advance_until_reason(session, "cixiongshuangguijian_confirm")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_dual_sword")
	_test_source_declines_no_target_ask(ctx)
	_test_target_request_shape_and_forged_pass(ctx)
	_test_no_hand_only_draw_option(ctx)
	_test_explicit_draw_option_and_order_before_dodge(ctx)
	_test_discard_choice_requires_exactly_one(ctx)


func _test_source_declines_no_target_ask(ctx: RefCounted) -> void:
	ctx.begin_test("T48-A：使用者不发动时不得向目标发任何询问")
	var session: RefCounted = _scene(ctx, 7900, [Fixture.C_TAO_HEART])
	if session == null:
		ctx.end_test()
		return
	var confirm: RefCounted = _use_and_reach_confirm(session)
	ctx.check(confirm != null, "应先询问使用者是否发动")
	if confirm == null:
		ctx.end_test()
		return
	ctx.eq(String(confirm.kind_token()), "CONFIRM_SKILL", "使用者询问应为 CONFIRM_SKILL")
	ctx.eq(confirm.can_pass, false, "使用者询问 must 显式提交发动／不发动（can_pass=false）")
	ctx.check(F4A.choose_option(session, 1, "decline", "CONFIRM_SKILL").accepted,
		"显式选择不发动应被接受")
	var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(driven["stop_reason"]), "stop_at_turn", "不发动路径应收敛")
	ctx.eq(Fixture.ask_seats(driven["asks"], "cixiongshuangguijian_choice").size(), 0,
		"不发动时不得向目标发出二选一询问（A v1.9 3.5.1）")
	ctx.eq(F4A.action_count(session, "cixiongshuangguijian_confirm_answer"), 1,
		"应记录一次使用者的不发动答复")
	ctx.eq(int(session.store.player(2).health), 3, "该杀仍应正常结算（未打出闪则受伤）")
	var draws := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_CARDS_DRAWN):
		if str((record as Dictionary).get("reason", "")) == "cixiongshuangguijian":
			draws += 1
	ctx.eq(draws, 0, "不发动时不得令使用者摸牌")
	ctx.end_test()


func _test_target_request_shape_and_forged_pass(ctx: RefCounted) -> void:
	ctx.begin_test("T48-B：目标二选一 can_pass=false，伪造 pass 与空选项被拒绝且零副作用")
	var session: RefCounted = _scene(ctx, 7901, [Fixture.C_TAO_HEART])
	if session == null:
		ctx.end_test()
		return
	var confirm: RefCounted = _use_and_reach_confirm(session)
	ctx.check(confirm != null, "应先询问使用者是否发动")
	if confirm == null:
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 1, "activate_cixiong_shuang_gu_jian", "CONFIRM_SKILL").accepted,
		"使用者显式选择发动应被接受")
	var request: RefCounted = F4A.advance_until_reason(session, "cixiongshuangguijian_choice")
	ctx.check(request != null, "发动后应询问目标二选一")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(request.seat_id, 2, "二选一询问的接收者应为目标本人")
	ctx.eq(request.can_pass, false, "目标请求必须 can_pass=false（B 15.4 DEF-03）")
	ctx.eq(str(request.options), str(["discard_one_card", "let_source_draw_one"]),
		"有手牌目标应同时获得弃牌与摸牌两个选项")
	var before: Dictionary = F4A.state_fingerprint(session)
	var forged_pass: RefCounted = F4A.answer(session, 2, {"kind": "CHOOSE_OPTION", "pass": true})
	ctx.check(not forged_pass.accepted, "伪造 pass 必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "伪造 pass 被拒绝后零副作用")
	var empty_option: RefCounted = F4A.answer(session, 2, {"kind": "CHOOSE_OPTION", "option": ""})
	ctx.check(not empty_option.accepted, "空选项必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "空选项被拒绝后零副作用")
	var wrong_seat: RefCounted = F4A.answer(session, 3, {"kind": "CHOOSE_OPTION", "option": "let_source_draw_one"})
	ctx.check(not wrong_seat.accepted, "非接收者提交必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "错误席位被拒绝后零副作用")
	ctx.check(session.pending_request() != null, "被拒绝后原请求应保持待答（未答复等待）")
	ctx.eq(String(session.pending_request().request_id), String(request.request_id),
		"保持待答的必须是同一个请求")
	ctx.end_test()


## 构造「使用者发动」的答复（在确认询问下）。
func _confirm_payload(session: RefCounted) -> Dictionary:
	var request: RefCounted = session.pending_request()
	if request != null and String(request.kind_token()) == "CONFIRM_SKILL":
		return {"kind": "CONFIRM_SKILL", "option": "activate_cixiong_shuang_gu_jian"}
	return {"kind": "CONFIRM_SKILL", "option": "activate_cixiong_shuang_gu_jian"}


func _test_no_hand_only_draw_option(ctx: RefCounted) -> void:
	ctx.begin_test("T48-C：无手牌目标只有摸牌选项，禁止空弃与弃牌分支")
	var session: RefCounted = _scene(ctx, 7902, [])
	if session == null:
		ctx.end_test()
		return
	var confirm: RefCounted = _use_and_reach_confirm(session)
	if confirm == null:
		ctx.check(false, "应先询问使用者是否发动")
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 1, "activate_cixiong_shuang_gu_jian", "CONFIRM_SKILL").accepted,
		"使用者发动应被接受")
	var request: RefCounted = F4A.advance_until_reason(session, "cixiongshuangguijian_choice")
	ctx.check(request != null, "应询问目标二选一")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(str(request.options), str(["let_source_draw_one"]),
		"无手牌目标只应获得「令使用者摸一张牌」选项")
	var source_hand_before: int = int(session.zones.hand_count(1))
	var before: Dictionary = F4A.state_fingerprint(session)
	var forged_discard: RefCounted = F4A.answer(session, 2, {
		"kind": "CHOOSE_OPTION", "option": "discard_one_card",
	})
	ctx.check(not forged_discard.accepted, "无手牌目标提交弃牌选项必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "非法弃牌被拒绝后零副作用")
	ctx.check(session.zones.hand_count(2) == 0, "拒绝不得凭空减少手牌")
	ctx.check(F4A.choose_option(session, 2, "let_source_draw_one").accepted,
		"显式选择令使用者摸牌应被接受")
	F4A.settle(session)
	ctx.eq(int(session.zones.hand_count(1)), source_hand_before + 1,
		"选择该分支时使用者应摸一张牌")
	ctx.eq(session.zones.hand_count(2), 0, "目标不得凭空获得或失去手牌")
	ctx.end_test()


func _test_explicit_draw_option_and_order_before_dodge(ctx: RefCounted) -> void:
	ctx.begin_test("T48-D：显式摸牌选项、先技能后闪且未答复保持等待")
	var session: RefCounted = _scene(ctx, 7903, [Fixture.C_TAO_HEART])
	if session == null:
		ctx.end_test()
		return
	var confirm: RefCounted = _use_and_reach_confirm(session)
	if confirm == null:
		ctx.check(false, "应先询问使用者是否发动")
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 1, "activate_cixiong_shuang_gu_jian", "CONFIRM_SKILL").accepted,
		"使用者发动应被接受")
	var choice: RefCounted = F4A.advance_until_reason(session, "cixiongshuangguijian_choice")
	ctx.check(choice != null, "应询问目标二选一")
	if choice == null:
		ctx.end_test()
		return
	# 未答复：必须保持等待，且不得提前询问闪。
	ctx.check(session.pending_request() != null, "未答复时请求应保持待答（不设超时代答）")
	var dodge_probe: RefCounted = session.pending_request()
	ctx.eq(str(dodge_probe.context.get("reason", "")), "cixiongshuangguijian_choice",
		"技能处理完成之前不得询问闪（A v1.9 3.5.1）")
	var source_hand_before: int = int(session.zones.hand_count(1))
	ctx.check(F4A.choose_option(session, 2, "let_source_draw_one").accepted,
		"显式选择令使用者摸牌应被接受")
	F4A.settle(session)
	ctx.eq(int(session.zones.hand_count(1)), source_hand_before + 1, "使用者应摸一张牌")
	var dodge: RefCounted = session.pending_request()
	ctx.check(dodge != null and str(dodge.context.get("reason", "")) == "slash_target_response",
		"技能处理完成后才询问闪")
	var choice_index := Fixture.first_request_index_for(session, "cixiongshuangguijian_choice", 2)
	var dodge_index := Fixture.first_request_index_for(session, "slash_target_response", 2)
	ctx.check(choice_index >= 0 and dodge_index > choice_index, "先技能后闪的顺序必须成立")
	if dodge != null:
		ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
		F4A.settle(session)
		ctx.eq(int(session.store.player(2).health), 3, "该杀仍应正常结算 1 点伤害")
	ctx.end_test()


func _test_discard_choice_requires_exactly_one(ctx: RefCounted) -> void:
	ctx.begin_test("T48-E：选择弃牌时必须恰弃一张且不可空弃或选候选外的牌")
	var session: RefCounted = _scene(ctx, 7904, [Fixture.C_TAO_HEART])
	if session == null:
		ctx.end_test()
		return
	var confirm: RefCounted = _use_and_reach_confirm(session)
	if confirm == null:
		ctx.check(false, "应先询问使用者是否发动")
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 1, "activate_cixiong_shuang_gu_jian", "CONFIRM_SKILL").accepted,
		"使用者发动应被接受")
	var choice: RefCounted = F4A.advance_until_reason(session, "cixiongshuangguijian_choice")
	ctx.check(choice != null, "应询问目标二选一")
	if choice == null:
		ctx.end_test()
		return
	ctx.check(F4A.choose_option(session, 2, "discard_one_card").accepted, "选择弃置一张手牌应被接受")
	var discard_request: RefCounted = F4A.advance_until_reason(session, "cixiongshuangguijian_discard")
	ctx.check(discard_request != null, "应接着由目标选择要弃置的手牌")
	if discard_request == null:
		ctx.end_test()
		return
	ctx.eq(discard_request.min_count, 1, "弃牌子请求的最少张数应为 1")
	ctx.eq(discard_request.max_count, 1, "弃牌子请求的最多张数应为 1")
	ctx.eq(discard_request.can_pass, false, "弃牌子请求不可放弃")
	ctx.eq_int_array(discard_request.card_candidates, [Fixture.C_TAO_HEART],
		"候选应恰为该目标的手牌")
	var before: Dictionary = F4A.state_fingerprint(session)
	ctx.check(not Fixture.cards_request(session, 2, []).accepted, "空弃必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "空弃被拒绝后零副作用")
	ctx.check(not Fixture.cards_request(session, 2, [Fixture.C_SHA_BLACK]).accepted,
		"候选之外的牌必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "候选外被拒绝后零副作用")
	ctx.check(not Fixture.cards_request(session, 2, [Fixture.C_TAO_HEART, Fixture.C_SHAN_HEART]).accepted,
		"一次提交超过一张必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "超量被拒绝后零副作用")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_TAO_HEART]).accepted, "恰弃一张应被接受")
	F4A.settle(session)
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_TAO_HEART)), "zone:discard_pile",
		"被弃置的手牌应进入弃牌堆")
	ctx.eq(int(session.zones.hand_count(2)), 0, "目标应恰好失去一张手牌")
	var draws := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_CARDS_DRAWN):
		if str((record as Dictionary).get("reason", "")) == "cixiongshuangguijian":
			draws += 1
	ctx.eq(draws, 0, "选择弃牌时使用者不得摸牌")
	var dodge: RefCounted = session.pending_request()
	ctx.check(dodge != null and str(dodge.context.get("reason", "")) == "slash_target_response",
		"处理该选择之后才询问闪")
	ctx.end_test()
