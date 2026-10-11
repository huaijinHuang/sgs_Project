extends "res://tools/headless/run_baguazhen_ui_tests.gd"
const HarvestFixture = preload("res://tests/unit/test_f4a_harvest_pool.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("settlement_windows_text_and_drag")
	for seats in [5, 8]:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			await _collateral_window(seats, dimensions)
			await _judgment_drag(seats, dimensions)
			await _bagua_drag(seats, dimensions)
			await _harvest_drag(seats, dimensions)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("结算窗口文字与拖拽回归", "collateral roles across counter/load/closure; four draggable windows; physical mouse, bounds, reuse, drafts and RNG", "run_settlement_windows_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _mouse_move(point: Vector2, previous: Vector2, buttons: int = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.relative = root.get_final_transform().basis_xform(point - previous)
	event.button_mask = buttons
	root.push_input(event, false)

func _mouse_button(point: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_index = button
	event.pressed = pressed
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	root.push_input(event, false)

func _move_window(panel: Panel, delta: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	await process_frame
	var point: Vector2 = panel.get_node("DragHandle").get_global_rect().get_center()
	_mouse_move(point, point)
	_mouse_button(point, true, button)
	var previous := point
	for fraction in [0.25, 0.5, 1.0]:
		var next: Vector2 = point + delta * fraction
		_mouse_move(next, previous, MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT)
		previous = next
	_mouse_button(previous, false, button)
	await process_frame
	ctx.eq(screen._drag_window, "", "release stops window dragging")

func _exercise_drag(panel: Panel, kind: String) -> void:
	ctx.check(panel.has_node("DragHandle") and panel.has_node("DragGrip"), "visible functional drag bar: " + kind)
	var session: RefCounted = screen.model.runner.session
	var before := Full.summaries(session)
	var panel_id: int = panel.get_instance_id()
	var handle_id: int = panel.get_node("DragHandle").get_instance_id()
	var initial: Vector2 = panel.position
	await _move_window(panel, Vector2(40, 25), MOUSE_BUTTON_RIGHT)
	ctx.eq(panel.position, initial, "right mouse cannot drag")
	await _move_window(panel, Vector2(40, 25))
	var expected: Vector2 = (initial + Vector2(40, 25)).clamp(Vector2(12, 12), screen.size - panel.size - Vector2(12, 12))
	ctx.check(panel.position.distance_to(expected) < 0.001, "physical pointer moves window without jumping")
	var pos: Vector2 = panel.position
	for index in range(3):
		screen._refresh(true)
		await process_frame
		ctx.eq(panel.get_instance_id(), panel_id, "refresh reuses mounted window")
		ctx.eq(panel.get_node("DragHandle").get_instance_id(), handle_id, "refresh reuses capture handle")
		ctx.eq(panel.position, pos, "refresh retains dragged position")
	screen._layout()
	screen.set_process(false)
	ctx.eq(panel.position, pos, "layout retains dragged position")
	var point: Vector2 = panel.get_node("DragHandle").get_global_rect().get_center()
	_mouse_move(point, point)
	_mouse_button(point, true)
	ctx.eq(screen._drag_window, kind, "left drag records correct window")
	get_root().focus_exited.emit()
	ctx.eq(screen._drag_window, "", "focus loss cancels all window kinds")
	_mouse_move(point + Vector2(20, 20), point, MOUSE_BUTTON_MASK_LEFT)
	_mouse_button(point + Vector2(20, 20), false)
	ctx.eq(panel.position, pos, "cancelled gesture cannot move window")
	await _move_window(panel, Vector2(-3000, -3000))
	ctx.eq(panel.position, Vector2(12, 12), "top-left clamp keeps bar accessible")
	await _move_window(panel, Vector2(3000, 3000))
	ctx.eq(panel.position, screen.size - panel.size - Vector2(12, 12), "bottom-right clamp keeps entire window visible")
	# Return to a useful position before interacting with cards and controls.
	await _move_window(panel, pos - panel.position)
	ctx.check(panel.position.distance_to(pos) < 0.001, "return from edge follows pointer")
	ctx.eq(Full.summaries(session), before, "dragging and layout preserve rules and RNG")
	ctx.check(Rect2(Vector2(12, 12), screen.size - Vector2(24, 24)).encloses(panel.get_global_rect()), "moved panel stays in viewport")

func _reach_seat(session: RefCounted, seat: int) -> bool:
	for index in range(50):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("reason", "") != "nullify_window": return false
		if request.seat_id == seat:
			screen._refresh(true)
			return true
		if not Fixture.cards_request(session, request.seat_id, []).accepted: return false
	return false

func _check_collateral_roles(window: Dictionary) -> void:
	ctx.eq(window.forced_slash_target_seat_id, 3, "public window retains forced victim")
	var label: Label = screen.judgment_panel.get_node("EffectContext")
	ctx.check(label.text.contains("出杀者：" + screen._settlement_player(2)), "text names wielder")
	ctx.check(label.text.contains("被杀者：" + screen._settlement_player(3)), "text names victim")
	ctx.check(label.is_visible_in_tree(), "both roles remain visible even folded")
	for name in ["OriginalTrickCard", "RespondingNullifyCard", "JudgmentCard"]:
		ctx.check(not screen.judgment_panel.has_node(NodePath(name)), "nullify is text-only: " + name)
	ctx.check(screen.judgment_panel.size.x <= 640 and screen.judgment_panel.size.y <= 330, "response window has smaller footprint")

func _collateral_window(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats collateral text and drag at %s" % [seats, dimensions])
	var session := _start(seats, Fixture.C_JIEDAO)
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_ZHUGELIANNU).ok, "wielder has weapon")
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUXIE_E]), "human can counter")
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "wielder can nullify")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_JIEDAO))
	await _click(_hero(2))
	await _click(_hero(3))
	await _click(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	_check_collateral_roles(screen.obs.nullify_window)
	ctx.eq(Observe.build(session.kernel, -2, "spectator").nullify_window, screen.obs.nullify_window, "roles are public without private response candidates")
	await _exercise_drag(screen.judgment_panel, "nullify")
	await _capture("collateral%d_%dx%d_plain" % [seats, dimensions.x, dimensions.y])
	await _click(screen.judgment_panel.get_node("FoldToggle"))
	_check_collateral_roles(screen.obs.nullify_window)
	ctx.check(screen.model.save().ok, "save moved/folded collateral")
	var before := Full.summaries(session)
	screen._load_game()
	screen.set_process(false)
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "load preserves rules and public roles")
	_check_collateral_roles(screen.obs.nullify_window)
	await _click(_panel_button("No"))
	ctx.check(_reach_seat(session, 2), "reach wielder's nullify response")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "wielder nullifies original trick")
	ctx.check(_reach_seat(session, 1), "human receives counter-nullify")
	ctx.eq(screen.obs.nullify_window.depth, 1, "actual counter layer")
	_check_collateral_roles(screen.obs.nullify_window)
	ctx.check(screen.judgment_panel.get_node("RespondingTo").text.contains(screen._settlement_player(2)), "counter text names nullify owner")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	var draft: Dictionary = screen.draft.duplicate(true)
	await _exercise_drag(screen.judgment_panel, "nullify")
	ctx.eq(screen.draft, draft, "drag retains selected counter card")
	await _capture("collateral%d_%dx%d_counter" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("Use"))
	ctx.check(_wait_for(session, "jiedaosharen_command"), "counter restores forced command")
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "wielder declines command")
	_drive_to_play(session)
	screen._refresh(true)
	var closed := {}
	for event in screen.model.events:
		if event.payload.get("action", "") == "trick_nullify_window_closed": closed = event.payload.window
	ctx.check(not closed.is_empty(), "closure projection available after owner frame ends")
	if not closed.is_empty():
		screen._show_play({"judgment": {"nullify_result": true, "window": closed}})
		_check_collateral_roles(closed)
	ctx.end_test()

func _judgment_drag(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats delayed judgment drag at %s" % [seats, dimensions])
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	await _click(_panel_button("No"))
	_drive_to_play(session)
	_sync_display()
	ctx.check(screen.judgment_panel.has_node("JudgmentCard"), "real judgment keeps card face")
	await _exercise_drag(screen.judgment_panel, "judgment")
	await _capture("judgment_drag%d_%dx%d" % [seats, dimensions.x, dimensions.y])
	ctx.end_test()

func _bagua_drag(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats bagua activation/result drag at %s" % [seats, dimensions])
	var session := _setup_bagua(seats, 1, "red")
	var treasure: bool = dimensions.x == 1100
	if treasure: ctx.check(Fixture.place_on_deck_top(session, 9001), "treasure tests moved suit picker")
	await _exercise_drag(screen.judgment_panel, "baguazhen")
	var pos: Vector2 = screen.judgment_panel.position
	await _capture("bagua_drag%d_%dx%d_activation" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("BaguaYes"))
	session.advance()
	screen._refresh(true)
	if treasure:
		ctx.eq(screen.obs.pending_request.kind_token, "JUDGMENT_CHOICE", "live treasure suit selection")
		await _exercise_drag(screen.judgment_panel, "baguazhen")
		pos = screen.judgment_panel.position
		ctx.check(not screen.side_root.get_global_rect().intersects(screen.judgment_panel.get_global_rect()), "moved suit picker stays separate")
		await _click(_button_text(screen.side_root, screen._option_text("heart")))
		ctx.eq(screen.draft.get("option", ""), "heart", "physical mouse selects suit after dragging live judgment")
		await _click(screen.action_root.get_node("Confirm"))
		session.advance()
		screen._refresh(true)
	screen._sync_plays()
	for play in screen.play_queue:
		if play.get("judgment", {}).get("reason", "") == "baguazhen":
			screen._show_play(play)
			break
	screen.play_queue.clear()
	ctx.eq(screen.judgment_panel.position, pos, "bagua result keeps activation placement")
	ctx.check(screen.judgment_panel.has_node("JudgmentCard"), "bagua result keeps actual card face")
	await _exercise_drag(screen.judgment_panel, "baguazhen")
	await _capture("bagua_drag%d_%dx%d_result" % [seats, dimensions.x, dimensions.y])
	ctx.end_test()

func _harvest_drag(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats harvest drag/select/handoff at %s" % [seats, dimensions])
	var session := _start(seats, Fixture.C_WUGU)
	var helper := HarvestFixture.new()
	var request: RefCounted = helper._start_harvest_until_choose(session, ctx, "drag harvest")
	ctx.check(request != null, "human harvest picker reached")
	if request == null:
		ctx.end_test()
		return
	screen._refresh(true)
	var id := int(request.card_candidates[0])
	var panel_id: int = screen.harvest_panel.get_instance_id()
	var card_id: int = screen.harvest_buttons[id].get_instance_id()
	await _exercise_drag(screen.harvest_panel, "harvest")
	await _click(screen.harvest_buttons[id])
	ctx.eq(screen.draft.get("card_ids", []), [id], "physical click selects moved harvest card")
	ctx.eq(screen.harvest_buttons[id].get_instance_id(), card_id, "selection reuses card button")
	await _exercise_drag(screen.harvest_panel, "harvest")
	ctx.eq(screen.draft.get("card_ids", []), [id], "harvest dragging preserves draft")
	await _capture("harvest_drag%d_%dx%d_selected" % [seats, dimensions.x, dimensions.y])
	await _click(screen.action_root.get_node("Confirm"))
	request = helper._drive_to_choose(session)
	screen._refresh(true)
	ctx.eq(screen.harvest_panel.get_instance_id(), panel_id, "handoff retains draggable harvest panel")
	ctx.check(screen.harvest_buttons[id].has_node("PickedShade"), "chosen card retains ownership overlay")
	ctx.check(screen.model.save().ok, "save moved harvest")
	var before := Full.summaries(session)
	screen._load_game()
	screen.set_process(false)
	ctx.eq(Full.summaries(screen.model.runner.session), before, "load preserves pool, RNG and request")
	ctx.check(screen._window_positions.is_empty(), "load clears local placement only")
	await _exercise_drag(screen.harvest_panel, "harvest")
	await _capture("harvest_drag%d_%dx%d_loaded" % [seats, dimensions.x, dimensions.y])
	screen._return_lobby()
	ctx.check(screen._drag_window == "" and screen._window_positions.is_empty(), "lobby clears drag and all placements")
	ctx.end_test()
