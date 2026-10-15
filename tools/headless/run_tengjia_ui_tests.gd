## 藤甲普通杀免疫：真实牌桌与响应控件回归。
extends "res://tools/headless/run_target_pick_ui_tests.gd"

const Events = preload("res://src/rules/records/event_journal.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("tengjia_slash_ui")
	for seats in [5, 8]:
		for target in [1, 2]:
			for card in [Fixture.C_SHA_BLACK, Fixture.C_SHA_RED]:
				await _slash(seats, target, card, -1, false, false)
		for card in [52, 13]:
			for dodge in [false, true]:
				await _slash(seats, 1, card, -1, false, dodge)
		for dodge in [false, true]:
			await _slash(seats, 1, Fixture.C_SHA_BLACK, Fixture.C_EQ_QINGGANG, false, dodge)
		await _slash(seats, 1, Fixture.C_SHA_BLACK, Fixture.C_EQ_ZHUQUE, true, false)
		await _slash(seats, 1, Fixture.C_SHA_BLACK, Fixture.C_EQ_ZHUQUE, false, false)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("藤甲普通杀与属性杀牌桌回归", "5/8 seats, human/opponent targets, real UI response controls, fire/thunder, Qinggang and Zhuque", "run_tengjia_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _slash(seats: int, target: int, card: int, weapon: int, convert: bool, dodge: bool) -> void:
	ctx.begin_test("%d seats target=%d card=%d weapon=%d convert=%s dodge=%s" % [seats, target, card, weapon, convert, dodge])
	var source := 2 if target == 1 else 1
	var session := _start(seats, card)
	ctx.check(Fixture.give(session, source, [card]), "attacker holds actual slash")
	ctx.check(Fixture.give(session, target, [Fixture.C_SHAN_HEART]), "target holds actual dodge")
	ctx.expect_ok(Fixture.place_equipment(session, target, Fixture.C_EQ_TENGJIA), "target wears Tengjia")
	if weapon >= 0: ctx.expect_ok(Fixture.place_equipment(session, source, weapon), "attacker wears weapon")
	if source == 2:
		for turn in range(2, seats + 2):
			var advanced := Fixture.auto(session, {"stop_at_turn": turn})
			ctx.eq(str(advanced.stop_reason), "stop_at_turn", "advance to next turn")
			if session.pending_request() != null and session.pending_request().seat_id == source: break
	ctx.check(Fixture.advance_to_play(session), "reach attacker play phase")
	var hp: int = session.store.player(target).health
	ctx.check(Fixture.use_card(session, source, card, [target]).accepted, "legal slash declaration accepted")
	session.advance()
	if weapon == Fixture.C_EQ_ZHUQUE:
		var conversion: RefCounted = session.pending_request()
		ctx.check(conversion != null and conversion.context.get("reason", "") == "zhuqueyushan_convert", "fan asks before slash resolves")
		if conversion == null:
			ctx.end_test()
			return
		var before := Full.summaries(session)
		screen._refresh(true)
		ctx.check(screen.model.save().ok, "save while deciding fan conversion")
		screen._load_game()
		screen.set_process(false)
		session = screen.model.runner.session
		ctx.eq(Full.summaries(session), before, "fan conversion state survives load")
		ctx.check(session.submit_decision(source, Fixture.answer(session, {
			"kind": "CHOOSE_OPTION", "option": "convert_to_fire" if convert else "keep_normal",
		})).accepted, "fan choice accepted")
		session.advance()
	screen._refresh(true)
	await process_frame
	var immune := card in [Fixture.C_SHA_BLACK, Fixture.C_SHA_RED] and weapon != Fixture.C_EQ_QINGGANG and not convert
	if immune:
		ctx.eq(Fixture.first_request_index_for(session, "slash_target_response", target), -1, "no dodge request ever published for immune target")
		ctx.check(not screen.obs.pending_request.get("context", {}).get("reason", "").begins_with("slash"), "table does not show slash response")
		ctx.eq(Fixture.actions(session, "tengjia_immune_normal_slash").size(), 1, "exactly one armor immunity record")
		ctx.eq(Fixture.event_count(session, Events.EVENT_DAMAGE_STARTED), 0, "immune slash never starts damage")
		ctx.eq(Fixture.event_count(session, Events.EVENT_SLASH_DODGED), 0, "immunity is not a dodge")
		ctx.eq(Fixture.event_count(session, Events.EVENT_CARD_RESPONDED), 0, "immunity consumes no response")
		ctx.eq(session.store.player(target).health, hp, "immune target keeps health")
		ctx.eq(session.store.card(Fixture.C_SHAN_HEART).current_zone_id, session.store.player(target).hand_zone_id, "dodge stays in hand")
	else:
		var request: RefCounted = session.pending_request()
		ctx.check(request != null and request.seat_id == target and request.context.get("reason", "") == "slash_target_response", "effective slash asks target for dodge")
		if request == null or request.seat_id != target:
			ctx.end_test()
			return
		ctx.eq(screen.obs.pending_request.context.get("reason", ""), "slash_target_response", "actual table presents response")
		ctx.check(screen.model.save().ok, "save effective slash response")
		screen._load_game()
		screen.set_process(false)
		session = screen.model.runner.session
		ctx.eq(screen.obs.pending_request.context.get("reason", ""), "slash_target_response", "effective slash response survives load")
		if dodge:
			screen._card_clicked(Fixture.C_SHAN_HEART)
			ctx.check(_press(screen.action_root, "确认选择"), "actual UI submits selected dodge")
		else:
			ctx.check(_press(screen.action_root, "放弃响应"), "actual UI declines dodge")
		session.advance()
		screen._refresh(true)
		var amount := 2 if card == 52 or convert else 1
		ctx.eq(session.store.player(target).health, hp - (0 if dodge else amount), "exact damage after UI response")
		ctx.eq(Fixture.event_count(session, Events.EVENT_SLASH_DODGED), 1 if dodge else 0, "dodge event only follows actual dodge")
	ctx.eq(session.store.card(card).current_zone_id, session.kernel.zone_discard_pile(), "slash completes and leaves processing")
	ctx.end_test()
