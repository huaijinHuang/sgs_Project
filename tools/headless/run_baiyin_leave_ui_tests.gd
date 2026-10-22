extends "res://tools/headless/run_fairy_equipment_ui_tests.gd"
const Session = preload("res://src/rules/state/game_session.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/BaiyinLeave/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	ctx.begin_suite("baiyin_leave_actual_controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _dismantle_controls()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("白银狮子拆除界面回归", "实际鼠标事件点击过河拆桥、目标和白银狮子；核对体力标签", "run_baiyin_leave_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _dismantle_controls() -> void:
	ctx.begin_test("fairy dismantles lion via controls %dx%d" % [root.size.x, root.size.y])
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261020, 5)
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261020, 5, &"classic_identity_5", {"deal_starting_hands": false, "original_heroes": [{"seat_id": 1, "hero_id": "fangfei_xianzi"}]}), "formal fairy fixture")
	screen.model.runner.attach(session)
	screen.model._cursor = 0
	screen.model.events.clear()
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 1, "remaining": [1, 2, 3, 4, 5]}
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_BAIYIN).ok, "target wears lion")
	session.store.player(2).health = 1
	ctx.check(Fixture.give(session, 1, [Fixture.C_GUOHE]), "fairy holds dismantle")
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	_clear_animations()
	screen._show_page("table")
	screen._refresh(true)
	await process_frame
	ctx.eq(screen.table_root.get_node("Seat2/Health").text, "1/%d" % session.store.player(2).max_health, "visible initial health")
	var card_button: Button
	for child in screen.hand_scroll.get_child(0).get_children():
		if child is Button and int(child.get_meta("card_id", -1)) == Fixture.C_GUOHE: card_button = child; break
	ctx.check(card_button != null, "dismantle hand button exists")
	if card_button != null:
		screen.hand_scroll.ensure_control_visible(card_button)
		await _tap(card_button)
		await _tap(screen.table_root.get_node("Seat2"))
		ctx.check(not screen.action_root.get_node("Confirm").disabled, "card and target can confirm")
		await _tap(screen.action_root.get_node("Confirm"))
		for _i in range(100):
			session.advance()
			var request: RefCounted = session.state.pending_request
			if request == null: continue
			if request.context.get("reason", "") == "effect_dismantle_pick": break
			if request.context.get("reason", "") == "nullify_window":
				ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass nullify")
			else: ctx.check(false, "unexpected request: " + str(request.context)); break
		_clear_animations()
		screen._refresh(true)
		await process_frame
		var lion_button: Button
		for button in screen.target_pick_buttons:
			if button.name == "PublicCard83": lion_button = button; break
		ctx.check(lion_button != null, "lion selectable in target panel")
		if lion_button != null:
			await _tap(lion_button)
			_settle_to_play(session)
			_clear_animations()
			screen._refresh(true)
			await process_frame
			ctx.eq(session.store.player(2).health, 2, "former owner healed")
			ctx.eq(screen.table_root.get_node("Seat2/Health").text, "2/%d" % session.store.player(2).max_health, "visible health updated")
			ctx.check(not screen.table_root.get_node("Seat2").tooltip_text.contains("白银狮子"), "removed armor disappears from equipment display")
			ctx.eq(Fixture.actions(session, "baiyinshizi_heal_on_leave").size(), 1, "one heal after physical controls")
			await _capture("baiyin_dismantled_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()
