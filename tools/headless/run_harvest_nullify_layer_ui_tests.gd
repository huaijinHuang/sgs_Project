extends "res://tools/headless/run_chain_harvest_ui_tests.gd"
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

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
	screen.ui_audio.configure(false, 0.0)
	ctx.begin_suite("harvest_nullify_layer_handoff")
	for seats in [5, 8]:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			await _handoff(seats, dimensions)
		await _no_inquiry(seats)
		await _load_and_modal(seats)
	ctx.begin_test("release UI resources")
	ctx.check(await Cleanup.dispose_screen(self, screen), "audio resources released")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("五谷选牌与无懈窗口层级回归", "Actual controls, viewport mouse input, overlapping windows, result holds, next target, save/load and rule-state isolation", "run_harvest_nullify_layer_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _begin(seats: int) -> RefCounted:
	_start(seats)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUGU, Fixture.C_WUXIE_A]), "give harvest and nullify")
	ctx.check(Fixture.advance_to_play(session), "reach play phase")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_WUGU, session.state.alive_seat_id_list()).accepted, "play harvest")
	return session

func _closed_play() -> Dictionary:
	screen._sync_plays()
	for play in screen.play_queue:
		var state: Dictionary = play.get("judgment", {})
		if state.get("nullify_result", false) and state.window.trick_face.definition_id == "wugufengdeng": return play
	return {}

func _handoff(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats %s live nullify -> overlapping result -> immediate human pick -> next nullify" % [seats, dimensions])
	var session := _begin(seats)
	root.size = dimensions
	await process_frame
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.check(screen.judgment_root.visible, "live nullify panel visible")
	ctx.check(screen.judgment_root.get_index() > screen.harvest_root.get_index(), "live response remains above harvest")
	ctx.check(screen.harvest_buttons.values().all(func(button: Button): return button.disabled), "cannot choose before nullify resolves")
	var no: Button = screen.judgment_panel.get_node("Responses/No")
	await _mouse_click(no)
	var request: RefCounted = Harvest.new()._drive_to_choose(session)
	ctx.check(request != null and request.seat_id == 1, "human harvest request follows nullify")
	if request == null:
		ctx.end_test()
		return
	screen._refresh(true)
	var closing := _closed_play()
	ctx.check(not closing.is_empty(), "real closing display queued")
	if closing.is_empty():
		ctx.end_test()
		return
	# Keep the real result on screen and deliberately overlap both panels.
	screen._nullify_position = screen.harvest_panel.position
	screen._show_play(closing)
	await process_frame
	ctx.check(screen._judgment_hold > 0, "test exercises unexpired nullify result")
	ctx.check(screen.harvest_root.get_index() > screen.judgment_root.get_index(), "harvest automatically rises above finished nullify")
	ctx.check(not screen._result_holding(), "finished nullify does not lock harvest confirmation")
	var first := int(request.card_candidates[0])
	var last := int(request.card_candidates[-1])
	var before := Full.summaries(session)
	await _mouse_click(screen.harvest_buttons[first])
	ctx.eq(screen.draft.get("card_ids", []), [first], "overlapped first card receives real mouse click")
	await _mouse_click(screen.harvest_buttons[last])
	ctx.eq(screen.draft.get("card_ids", []), [last], "can switch selection while old result remains")
	ctx.eq(Full.summaries(session), before, "rendering and selection change no rule state or RNG")
	await _capture("harvest_%d_%dx%d_above_result" % [seats, dimensions.x, dimensions.y])
	var seq: int = session.state.input_seq
	var confirm: Button = screen.action_root.get_node("Confirm")
	ctx.check(not confirm.disabled, "confirmation enabled without waiting for result timer")
	await _mouse_click(confirm)
	ctx.eq(session.state.input_seq, seq + 1, "real confirmation immediately submits exactly once")
	session.advance()
	screen._refresh(true)
	ctx.eq(session.store.card(last).current_zone_id, session.store.player(1).hand_zone_id, "selected card granted to human")
	ctx.check(screen.harvest_root.visible, "pool remains visible for later players")
	ctx.eq(screen.obs.pending_request.get("context", {}).get("reason", ""), "nullify_window", "next target has its own response window")
	ctx.check(screen.judgment_root.get_index() > screen.harvest_root.get_index(), "new active nullify returns above harvest")
	ctx.check(screen.harvest_buttons.values().all(func(button: Button): return button.disabled), "no human pool selection during next target's nullify")
	await _capture("harvest_%d_%dx%d_next_nullify" % [seats, dimensions.x, dimensions.y])
	ctx.end_test()

func _no_inquiry(seats: int) -> void:
	ctx.begin_test("%d seats harvest with no current or held nullify window is immediately selectable" % seats)
	var session := _begin(seats)
	var request: RefCounted = Harvest.new()._drive_to_choose(session)
	ctx.check(request != null, "reach harvest choice")
	if request == null:
		ctx.end_test()
		return
	screen._reset_plays()
	screen._refresh(true)
	ctx.check(screen.obs.get("nullify_window", {}).is_empty() and screen._judgment_hold == 0, "no live inquiry or held result")
	ctx.check(screen.harvest_root.get_index() > screen.judgment_root.get_index(), "harvest is foreground when there was no inquiry")
	ctx.check(not screen.judgment_root.visible, "no unrelated nullify overlay is created")
	var id := int(request.card_candidates[0])
	await _mouse_click(screen.harvest_buttons[id])
	ctx.eq(screen.draft.get("card_ids", []), [id], "direct harvest card remains clickable")
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "direct harvest can be confirmed")
	ctx.end_test()

func _load_and_modal(seats: int) -> void:
	ctx.begin_test("%d seats foreground survives load and respects modals and AI picker" % seats)
	var session := _begin(seats)
	var request: RefCounted = Harvest.new()._drive_to_choose(session)
	ctx.check(request != null, "reach own picker")
	if request == null:
		ctx.end_test()
		return
	screen._refresh(true)
	screen._show_play(_closed_play())
	var before := Full.summaries(session)
	ctx.check(screen.model.save().ok, "save harvest choice")
	screen._load_game()
	screen.set_process(false)
	await process_frame
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "load leaves rules and RNG unchanged")
	ctx.check(screen.harvest_root.get_index() > screen.judgment_root.get_index(), "load restores foreground picker")
	screen._open_modal("settings")
	ctx.check(screen.modal_root.get_index() > screen.harvest_root.get_index(), "settings remain above harvest")
	screen._close_modal()
	request = session.pending_request()
	var id := int(request.card_candidates[-1])
	await _mouse_click(screen.harvest_buttons[id])
	await _mouse_click(screen.action_root.get_node("Confirm"))
	request = Harvest.new()._drive_to_choose(session)
	screen._refresh(true)
	ctx.check(request != null and request.seat_id != 1, "later AI player is picking")
	ctx.check(screen.harvest_root.get_index() > screen.judgment_root.get_index(), "AI harvest picking is also above completed inquiry")
	ctx.check(screen.harvest_buttons.values().all(func(button: Button): return button.disabled), "AI cards cannot be selected by human")
	screen._return_lobby()
	ctx.check(not screen.harvest_root.visible and not screen.judgment_root.visible, "lobby hides both overlays")
	ctx.end_test()

func _mouse_click(button: Button) -> void:
	ctx.check(button != null, "mouse control exists")
	if button == null: return
	await process_frame
	ctx.check(not button.disabled, "mouse control enabled")
	if button.disabled: return
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, false)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, false)
	await process_frame
