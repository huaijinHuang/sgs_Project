extends "res://tools/headless/run_fire_collateral_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/MingbaiFire/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("mingbai_fire_mouse_interaction")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		for seats in [5, 8]:
			for mode in ["paid", "pass", "no_match"]: await _conditional_fire(seats, mode)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("命败火攻亮牌与弃牌真实鼠标验证", "亮牌与弃牌阶段分别保存载入；选择同花色牌或放弃；无同花色牌", "run_mingbai_fire_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _conditional_fire(seats: int, mode: String) -> void:
	ctx.begin_test("%d seats %s %dx%d" % [seats, mode, root.size.x, root.size.y])
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261014, seats)
	screen.model.runner.attach(Fixture.new_session(20261014, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 5, "hero_id": "jiantian_tazhu"}]}))
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, [Fixture.C_HUOGONG, Fixture.C_SHA_BLACK]), "give fire and wrong-suit card")
	if mode != "no_match": ctx.check(Fixture.give(session, 1, [Fixture.C_WUZHONG]), "give matching discard")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHAN_HEART, Fixture.C_TAO_HEART]), "give target hidden hand")
	if mode == "no_match":
		var deck: RefCounted = session.store.zone(&"zone:main_deck")
		var top: Array = deck.card_ids.filter(func(id: int): return int(session.store.card(id).suit) != 1).slice(0, 2)
		deck.card_ids.assign(top + Array(deck.card_ids).filter(func(id: int): return not top.has(id)))
	# Drive optional AI opening skills to the actor's real play controls.
	for _i in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: continue
		if request.context.get("phase", "") == "PLAY": break
		var view := Observe.build(session.kernel, request.seat_id)
		ctx.check(session.submit_decision(request.seat_id, Codec.encode(view.pending_request, {"option": "pass"})).accepted, "decline optional opening AI skill")
	var hp: int = session.store.player(2).health
	screen._refresh(true)
	await _click(_hand(Fixture.C_HUOGONG))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, UI.text("play")))
	ctx.check(_wait_for(session, "jiantian_mingbai"), "AI Mingbai offer")
	var view := Observe.build(session.kernel, 5)
	ctx.check(session.submit_decision(5, Codec.encode(view.pending_request, {"option": "发动命败"})).accepted, "AI activates Mingbai fixture")
	var reached_show := _wait_for(session, "huogong_show")
	ctx.check(reached_show, "target reveal still required")
	ctx.eq(session.store.player(2).health, hp, "no damage before reveal")
	if not reached_show:
		ctx.end_test()
		return
	session = _reload_fire_ui(session)
	ctx.eq(session.pending_request().context.reason, "huogong_show", "load retains mandatory reveal")
	_sync_display()
	for entry in screen.recent_cards: ctx.check(not entry.reveal, "no public reveal before target selects")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHAN_HEART]).accepted, "opponent selects reveal fixture")
	ctx.check(_wait_for(session, "huogong_discard"), "user matching discard required")
	ctx.eq(session.store.player(2).health, hp, "no damage before user discard")
	_sync_display()
	_check_reveal(session)
	await _capture("mingbai_fire_%d_%s_%dx%d" % [seats, mode, root.size.x, root.size.y])
	session = _reload_fire_ui(session)
	ctx.eq(session.pending_request().context.reason, "huogong_discard", "load retains user discard choice")
	_sync_display()
	_check_reveal(session)
	if mode == "paid":
		await _click(_hand(Fixture.C_WUZHONG))
		await _click(_button_text(screen.action_root, UI.text("respond")))
	else:
		if mode == "no_match": ctx.check(session.pending_request().card_candidates.is_empty(), "no matching card")
		await _click(_button_text(screen.action_root, UI.text("pass")))
	_drive_to_play(session)
	ctx.eq(session.store.player(2).health, hp - (1 if mode == "paid" else 0), "damage follows matching discard only")
	ctx.eq(session.store.card(10007).durability, 4, "one Mingbai charge across both loads")
	ctx.eq(session.store.card(Fixture.C_SHAN_HEART).current_zone_id, session.store.player(2).hand_zone_id, "revealed card retained")
	if mode != "no_match": ctx.eq(session.store.card(Fixture.C_WUZHONG).current_zone_id, &"zone:discard_pile" if mode == "paid" else session.store.player(1).hand_zone_id, "discard occurs only when chosen")
	ctx.end_test()

func _reload_fire_ui(session: RefCounted) -> RefCounted:
	var before := Full.summaries(session)
	ctx.check(screen.model.save().ok, "save mid-fire")
	screen._load_game()
	screen.set_process(false)
	var restored: RefCounted = screen.model.runner.session
	ctx.eq(Full.summaries(restored), before, "UI load preserves fire state")
	return restored
