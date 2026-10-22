extends "res://tools/headless/run_fairy_equipment_ui_tests.gd"
const Session = preload("res://src/rules/state/game_session.gd")
const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/LiuliSnatch/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("liuli_snatch_actual_controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		for seats in [5, 8]:
			for qi_count in [0, 1]:
				await _snatch(seats, qi_count)
			await _snatch(seats, 0, true)
	ctx.begin_test("release UI and audio before engine shutdown")
	ctx.check(await AudioCleanup.dispose_screen(self, screen), "screen and synthesized audio resources released")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("顺手牵羊选取琉璃白玉屐回归", "实际鼠标事件点击手牌、目标与宝物；有无净魂仙气及待选牌存读档", "run_liuli_snatch_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _settle(session: RefCounted, reason: String) -> bool:
	for _i in range(100):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR":
			ctx.check(false, result.message)
			return false
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.context.get("reason", "") == reason or (reason == "play" and request.kind == Enums.ChoiceKind.CHOOSE_ACTION): return true
		if request.context.get("reason", "") == "nullify_window":
			ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass nullify")
		else:
			ctx.check(false, "unexpected request: " + str(request.context))
			return false
	ctx.check(false, "settlement bounded")
	return false

func _snatch(seats: int, qi_count: int, crowded: bool = false) -> void:
	ctx.begin_test("%d seats qi=%d crowded=%s %dx%d" % [seats, qi_count, crowded, root.size.x, root.size.y])
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261020, seats)
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261020, seats, StringName("classic_identity_%d" % seats), {"deal_starting_hands": false, "original_heroes": [{"seat_id": 2, "hero_id": "fangfei_xianzi"}]}), "formal fairy target")
	screen.model.runner.attach(session)
	screen.model._cursor = 0
	screen.model.events.clear()
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": session.state.alive_seat_id_list()}
	if qi_count > 0: ctx.check(Fixture.move_to_zone(session, 10001, session.kernel.zone_discard_pile()).ok, "one discarded qi")
	if crowded:
		ctx.check(Fixture.give(session, 2, range(50, 78)), "large target hand")
		ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_QINGGANG).ok, "public weapon")
		ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_BAGUA).ok, "public armor")
		ctx.check(Fixture.place_judgment(session, 2, Fixture.C_LEBUSISHU, 3).ok, "public judgment")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHUNSHOU, 12]), "actor holds two snatches")
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	screen._show_page("table")
	for attempt in range(1 + qi_count):
		_clear_animations()
		screen._refresh(true)
		await process_frame
		var card_id: int = Fixture.C_SHUNSHOU if attempt == 0 else 12
		var hand_button: Button
		for child in screen.hand_scroll.get_child(0).get_children():
			if child is Button and int(child.get_meta("card_id", -1)) == card_id: hand_button = child; break
		ctx.check(hand_button != null, "snatch hand control exists")
		if hand_button == null: break
		screen.hand_scroll.ensure_control_visible(hand_button)
		await _tap(hand_button)
		await _tap(screen.table_root.get_node("Seat2"))
		ctx.check(not screen.action_root.get_node("Confirm").disabled, "treasure-only target legal")
		await _tap(screen.action_root.get_node("Confirm"))
		if not _settle(session, "effect_snatch_pick"): break
		ctx.check(session.state.pending_request.options.has("card:10006"), "slipper is a legal public choice")
		ctx.check(screen.model.save().get("ok", false), "save pending selection")
		var before := Full.summaries(session)
		screen._load_game()
		session = screen.model.runner.session
		ctx.eq(Full.summaries(session), before, "pending selection survives load")
		_clear_animations()
		screen._refresh(true)
		await process_frame
		var slipper: Button
		for button in screen.target_pick_buttons:
			if button.name == "PublicCard10006": slipper = button; break
		ctx.check(slipper != null and not slipper.disabled, "slipper has clickable control")
		if slipper == null: break
		var scroll: ScrollContainer = screen.target_pick_panel.get_node("CardScroll")
		if not scroll.get_global_rect().encloses(slipper.get_global_rect()): print("CLIPPED_SLIPPER viewport=", scroll.get_global_rect(), " card=", slipper.get_global_rect(), " text=", slipper.text)
		ctx.check(scroll.get_global_rect().encloses(slipper.get_global_rect()), "slipper visible immediately without scrolling past hidden hand")
		if crowded and seats == 5: await _capture("liuli_visible_%dx%d" % [root.size.x, root.size.y])
		scroll.ensure_control_visible(slipper)
		await _tap(slipper)
		if not _settle(session, "play"): break
		var prevented := qi_count > 0 and attempt == 0
		ctx.eq(session.store.card(10006).current_zone_id, session.store.player(2).treasure_zone_id if prevented else session.store.player(1).hand_zone_id, "only available discarded qi prevents loss")
		ctx.eq(Fixture.actions(session, "liuli_loss_prevented").size(), 1 if qi_count > 0 else 0, "prevention happens exactly once")
		if qi_count > 0: ctx.eq(String(session.store.card(10001).current_zone_id), "zone:out_of_game:fairy_removed", "payment removed from game")
	ctx.end_test()
