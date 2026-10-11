extends "res://tools/headless/run_nullify_fold_ui_tests.gd"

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
	ctx.begin_suite("nullify_drag_mouse_and_lifecycle")
	for seats in [5, 8]:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]: await _drag_flow(seats, dimensions)
		await _drag_edges(seats)
		await _drag_history_and_lifecycle(seats)
		await _drag_insertion(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("无懈窗口拖拽交互回归", "real mouse capture, folded/expanded position, response draft, edges, resize, history, focus, insertion and load", "run_nullify_drag_ui_tests.gd"))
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

func _drag(delta: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	await process_frame
	# Use the actual title, which is drawn above the input handle but ignores input.
	var start: Vector2 = screen.judgment_panel.get_node("Title").get_global_rect().get_center()
	_mouse_move(start, start)
	_mouse_button(start, true, button)
	ctx.eq(screen._nullify_dragging, button == MOUSE_BUTTON_LEFT, "only left title press starts drag")
	var previous := start
	for fraction in [0.25, 0.5, 1.0]:
		var point: Vector2 = start + delta * fraction
		_mouse_move(point, previous, MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT)
		previous = point
		# Push one complete synthetic gesture before native window mouse updates.
	_mouse_button(previous, false, button)
	await process_frame
	ctx.check(not screen._nullify_dragging, "release ends capture")
	var pos: Vector2 = screen.judgment_panel.position
	_mouse_move(start, previous)
	await process_frame
	ctx.eq(screen.judgment_panel.position, pos, "mouse motion after release cannot move panel")

func _check_drag_bounds() -> void:
	ctx.check(Rect2(Vector2(12, 12), screen.size - Vector2(24, 24)).encloses(screen.judgment_panel.get_global_rect()), "entire moved panel stays inside viewport margin")
	ctx.check(screen.judgment_panel.get_global_rect().encloses(_fold_button().get_global_rect()), "fold button remains reachable")
	var row: Control = screen.judgment_panel.get_node_or_null("Responses")
	if row != null:
		for child in row.get_children(): ctx.check(screen.judgment_panel.get_global_rect().encloses(child.get_global_rect()), "response remains inside moved panel")

func _drag_flow(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats title drag at %dx%d through selection and counters" % [seats, dimensions.x, dimensions.y])
	root.size = dimensions
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "foreign counter available")
	screen._refresh(true)
	await process_frame
	var before := Full.summaries(session)
	var panel_id: int = screen.judgment_panel.get_instance_id()
	var history_id: int = screen.judgment_panel.get_node("NullifyHistory").get_instance_id()
	var start: Vector2 = screen.judgment_panel.position
	await _drag(Vector2(72, 42))
	ctx.check(screen.judgment_panel.position.distance_to(start + Vector2(72, 42)) < 0.001, "title drag follows pointer without jumping")
	_check_drag_bounds()
	await _capture("drag%d_%dx%d_expanded" % [seats, dimensions.x, dimensions.y])
	var pos: Vector2 = screen.judgment_panel.position
	await _click(_fold_button())
	ctx.eq(screen.judgment_panel.position, pos, "fold click is not drag")
	ctx.check(not screen._nullify_dragging and screen._nullify_collapsed, "fold button remains independent")
	await _drag(Vector2(-90, 80))
	ctx.check(screen.judgment_panel.position.distance_to(pos + Vector2(-90, 80)) < 0.001, "collapsed window also moves within subpixel conversion tolerance")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	var draft: Dictionary = screen.draft.duplicate(true)
	pos = screen.judgment_panel.position
	await _drag(Vector2(30, -20))
	ctx.eq(screen.draft, draft, "drag preserves selected hand and response draft")
	ctx.check(not _panel_button("Use").disabled, "selected response remains enabled")
	pos += Vector2(30, -20)
	for index in range(4):
		screen._refresh(true)
		await process_frame
		ctx.eq(screen.judgment_panel.position, pos, "forced refresh does not recenter")
		ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "drag does not reconstruct panel")
		ctx.eq(screen.judgment_panel.get_node("NullifyHistory").get_instance_id(), history_id, "history survives drag")
	ctx.eq(Full.summaries(session), before, "all dragging and selection preserve rules and RNG")
	await _capture("drag%d_%dx%d_compact_selected" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("Use"))
	ctx.eq(screen.judgment_panel.position, pos, "accepted response keeps custom position")
	ctx.check(_to_seat(session, 2), "foreign response reached")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "foreign counter submitted")
	ctx.check(_to_seat(session, 1), "human counter reached")
	await process_frame
	ctx.eq(screen.judgment_panel.position, pos, "counter prompt preserves position")
	ctx.check(screen._nullify_collapsed, "counter preserves compact state")
	ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("反无懈"), "moved context updates")
	await _capture("drag%d_%dx%d_counter" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("No"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 1, "moved use and pass resolve real chain")
	ctx.eq(session.store.card(Fixture.C_WUXIE_E).current_zone_id, &"zone:discard_pile", "only selected cost consumed")
	ctx.end_test()

func _drag_edges(seats: int) -> void:
	ctx.begin_test("%d seats screen edges, expand, resize, right button and focus" % seats)
	root.size = Vector2i(1440, 900)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	var before := Full.summaries(session)
	var start: Vector2 = screen.judgment_panel.position
	await _drag(Vector2(80, 40), MOUSE_BUTTON_RIGHT)
	ctx.eq(screen.judgment_panel.position, start, "right drag does not move window")
	await _drag(Vector2(-3000, -3000))
	ctx.eq(screen.judgment_panel.position, Vector2(12, 12), "pointer outside top left clamps window")
	_check_drag_bounds()
	await _click(_fold_button())
	await _drag(Vector2(3000, 3000))
	ctx.eq(screen.judgment_panel.position, screen.size - screen.judgment_panel.size - Vector2(12, 12), "compact bottom right clamp")
	_check_drag_bounds()
	await _capture("drag%d_compact_edge" % seats)
	await _click(_fold_button())
	_check_drag_bounds()
	ctx.eq(screen.judgment_panel.position.y, screen.size.y - screen.judgment_panel.size.y - 12, "expanding at bottom keeps whole window accessible")
	var before_resize: Vector2 = screen.judgment_panel.position
	root.size = Vector2i(1100, 800)
	await process_frame
	screen._layout()
	await process_frame
	_check_drag_bounds()
	var resized_max: Vector2 = screen.size - screen.judgment_panel.size - Vector2(12, 12)
	ctx.eq(screen.judgment_panel.position, before_resize.clamp(Vector2(12, 12), resized_max), "shrinking viewport repositions into logical bounds")
	await _capture("drag%d_expanded_resize" % seats)
	var point: Vector2 = screen.judgment_panel.get_node("Title").get_global_rect().get_center()
	_mouse_move(point, point)
	_mouse_button(point, true)
	ctx.check(screen._nullify_dragging, "start drag before focus loss")
	get_root().focus_exited.emit()
	ctx.check(not screen._nullify_dragging, "focus loss cancels drag")
	var pos: Vector2 = screen.judgment_panel.position
	_mouse_move(point + Vector2(30, 30), point, MOUSE_BUTTON_MASK_LEFT)
	_mouse_button(point + Vector2(30, 30), false)
	ctx.eq(screen.judgment_panel.position, pos, "cancelled gesture cannot move window")
	ctx.eq(Full.summaries(session), before, "edges, resize and focus preserve rules and RNG")
	ctx.end_test()

func _drag_history_and_lifecycle(seats: int) -> void:
	ctx.begin_test("%d seats drag retains history, modal cancels, load and lobby reset" % seats)
	root.size = Vector2i(1440, 900)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	var ids: Array = []
	for id in session.state.card_id_list():
		if str(session.store.card(int(id)).definition_id) == "wuxiekeji": ids.append(int(id))
	for index in range(ids.size()): ctx.check(Fixture.give(session, 1 + index % seats, [ids[index]]), "distribute real response cards")
	session.kernel.consume_pending_request()
	for index in range(ids.size()):
		var owner := 1 + index % seats
		ctx.check(_to_seat(session, owner), "next long-chain owner")
		ctx.check(Fixture.cards_request(session, owner, [ids[index]]).accepted, "extend chain")
	ctx.check(_to_seat(session, 1), "human long-chain prompt")
	await process_frame
	await process_frame
	var scroll: ScrollContainer = screen.judgment_panel.get_node("NullifyHistory")
	scroll.scroll_vertical = 42
	await process_frame
	var offset := scroll.scroll_vertical
	ctx.check(offset > 0, "history actually scrolls")
	await _drag(Vector2(-110, 35))
	await _click(_fold_button())
	await _drag(Vector2(20, -30))
	await _click(_fold_button())
	ctx.eq(scroll.scroll_vertical, offset, "drag and fold preserve manual history position")
	await _capture("drag%d_history" % seats)
	var pos: Vector2 = screen.judgment_panel.position
	var point: Vector2 = screen.judgment_panel.get_node("Title").get_global_rect().get_center()
	_mouse_move(point, point)
	_mouse_button(point, true)
	screen._open_modal("log")
	ctx.check(not screen._nullify_dragging, "modal opening cancels active drag")
	_mouse_button(point, false)
	screen._close_modal()
	ctx.eq(screen.judgment_panel.position, pos, "modal preserves chosen position")
	ctx.check(screen.model.save().ok, "save moved window")
	var before := Full.summaries(session)
	screen._load_game()
	screen.set_process(false)
	await process_frame
	ctx.eq(Full.summaries(screen.model.runner.session), before, "load preserves authoritative state")
	ctx.eq(screen._nullify_position, Vector2.INF, "load resets local placement")
	ctx.eq(screen.judgment_panel.position, Vector2((screen.size.x - screen.judgment_panel.size.x) * 0.5, maxf(116, screen.size.y - 630)), "load restores centered default")
	await _drag(Vector2(60, 25))
	screen._return_lobby()
	ctx.check(not screen.judgment_root.visible and not screen._nullify_dragging, "lobby clears live gesture and panel")
	ctx.eq(screen._nullify_position, Vector2.INF, "lobby clears placement")
	ctx.end_test()

func _drag_insertion(seats: int) -> void:
	ctx.begin_test("%d seats moved outer window retains location through insertion and closing result" % seats)
	root.size = Vector2i(1440, 900)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	await _drag(Vector2(-85, 30))
	var pos: Vector2 = screen.judgment_panel.position
	ctx.check(Fixture.move_to_zone(session, Fixture.C_WUZHONG, &"zone:processing").ok, "inserted public trick")
	session.kernel.consume_pending_request()
	var inner := TrickFrame.new()
	inner.source_seat_id = 3
	inner.target_seat_ids = [3]
	inner.local["card_id"] = Fixture.C_WUZHONG
	session.kernel.push_frame(inner)
	screen._refresh(true)
	ctx.check(screen.judgment_panel.has_node("SuspendedNotice"), "actual outer suspension is displayed")
	ctx.check(not screen.judgment_panel.has_node("DragHandle"), "pause notice does not retain drag surface")
	ctx.eq(screen._nullify_position, pos, "suspension retains placement preference")
	ctx.check(_to_seat(session, 1), "inner prompt reached")
	ctx.eq(screen.judgment_panel.position, pos, "inner response uses chosen position")
	await _click(_panel_button("No"))
	ctx.eq(screen.judgment_panel.position, pos, "inner handoff retains position")
	ctx.check(_to_seat(session, 1), "outer human prompt resumes")
	ctx.eq(screen.obs.nullify_window.trick_face.card_id, Fixture.C_LEBUSISHU, "outer trick resumed")
	ctx.eq(screen.judgment_panel.position, pos, "resumed outer placement retained")
	await _click(_panel_button("No"))
	_drive_to_play(session)
	screen._refresh(true)
	screen._sync_plays()
	var closed := _closed_display(Fixture.C_LEBUSISHU, 1)
	ctx.check(not closed.is_empty(), "outer closing result available")
	screen._show_play(closed)
	await process_frame
	ctx.eq(screen.judgment_panel.position, pos, "closing result retains chosen position")
	await _drag(Vector2(25, -10))
	ctx.check(screen.judgment_panel.position.distance_to(pos + Vector2(25, -10)) < 0.001, "closing result also draggable")
	await _capture("drag%d_closed" % seats)
	ctx.end_test()
