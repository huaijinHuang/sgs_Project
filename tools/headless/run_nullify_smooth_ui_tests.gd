extends "res://tools/headless/run_nullify_flicker_ui_tests.gd"

var refresh_times: Array = []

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
	ctx.begin_suite("nullify_transition_smoothness")
	for seats in [5, 8]:
		await _controls(seats)
		await _closing_frame(seats)
	refresh_times.sort()
	print("selection refresh microseconds: median=%d p95=%d max=%d samples=%d" % [refresh_times[refresh_times.size()/2], refresh_times[int(refresh_times.size()*0.95)], refresh_times.back(), refresh_times.size()])
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("无懈窗口切换流畅度回归", "persistent controls across selection and real response transitions; no blank closing frame", "run_nullify_smooth_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _controls(seats: int) -> void:
	ctx.begin_test("%d seats persistent controls through selection and foreign responses" % seats)
	root.size = Vector2i(1100, 800) if seats == 8 else Vector2i(1440, 900)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "foreign player holds counter")
	screen._refresh(true)
	await process_frame
	await process_frame
	var original: int = screen.judgment_panel.get_node("EffectContext").get_instance_id()
	var history: int = screen.judgment_panel.get_node("NullifyHistory").get_instance_id()
	var title: int = screen.judgment_panel.get_node("Title").get_instance_id()
	var hand := _hand(Fixture.C_WUXIE_E).get_instance_id()
	var no := _panel_button("No").get_instance_id()
	var foreign_seat: int = screen.table_root.get_node("Seat2").get_instance_id()
	var rect: Rect2 = screen.judgment_panel.get_global_rect()
	await _capture("smooth%d_before" % seats)
	var card_pixels := _original_pixels() if capture else 0
	_panel_button("Yes").pressed.emit()
	ctx.eq(_panel_button("No").get_instance_id(), no, "no button keeps hover and focus when choosing yes")
	for index in range(40):
		var start := Time.get_ticks_usec()
		screen._card_clicked(Fixture.C_WUXIE_E)
		refresh_times.append(Time.get_ticks_usec() - start)
		ctx.eq(screen.judgment_panel.get_node("EffectContext").get_instance_id(), original, "original effect context retained while selecting")
		ctx.eq(screen.judgment_panel.get_node("Title").get_instance_id(), title, "title retained while selecting")
		ctx.eq(screen.judgment_panel.get_node("NullifyHistory").get_instance_id(), history, "history retained while selecting")
		ctx.eq(_hand(Fixture.C_WUXIE_E).get_instance_id(), hand, "hand card retained while selecting")
		ctx.eq(_panel_button("No").get_instance_id(), no, "no button retained while selecting")
		ctx.eq(_panel_button("Use").disabled, index % 2 == 1, "use enablement follows exact selection")
		await process_frame
		ctx.eq(screen.judgment_panel.get_global_rect(), rect, "panel geometry stable on first transition frame")
		if capture:
			await RenderingServer.frame_post_draw
			ctx.eq(_original_pixels(), card_pixels, "original card pixels unchanged on first rendered selection frame")
	await _capture("smooth%d_selection" % seats)
	_panel_button("No").pressed.emit()
	ctx.check(_to_seat(session, 2), "foreign response reached")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "foreign player uses counter")
	var response_start := Time.get_ticks_usec()
	screen._refresh(true)
	print("%d seats foreign-card refresh microseconds: %d" % [seats, Time.get_ticks_usec() - response_start])
	await process_frame
	ctx.eq(screen.judgment_panel.get_node("EffectContext").get_instance_id(), original, "original effect context retained through chain extension")
	ctx.eq(screen.judgment_panel.get_node("NullifyHistory").get_instance_id(), history, "same scroll through chain extension")
	ctx.eq(screen.judgment_panel.get_global_rect(), rect, "counter transition geometry stable")
	ctx.eq(screen.table_root.get_node("Seat2").get_instance_id(), foreign_seat, "seat updates its hand count without portrait reconstruction")
	if capture:
		await RenderingServer.frame_post_draw
		ctx.eq(_original_pixels(), card_pixels, "original card remains rendered through foreign chain extension")
	ctx.check(_to_seat(session, 1), "human next counter reached")
	ctx.eq(screen.table_root.get_node("Seat2").get_instance_id(), foreign_seat, "seat retained after actual response consumption")
	ctx.check(screen.judgment_panel.get_node("RespondingTo").text.contains(screen._settlement_player(2)), "counter owner text updated correctly")
	await _capture("smooth%d_counter" % seats)
	ctx.end_test()

func _closing_frame(seats: int) -> void:
	ctx.begin_test("%d seats closure result appears in same UI frame" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	screen._reset_plays()
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	_panel_button("No").pressed.emit()
	# Let the actual UI process advance until the rules emit closure.
	screen.qa_pause = false
	var closed := false
	for index in range(100):
		screen._process(1.0/60.0)
		await process_frame
		if not Fixture.actions(session, "trick_nullify_window_closed").is_empty():
			closed = true
			ctx.check(screen.judgment_root.visible, "no blank frame at closure")
			ctx.check(screen._judgment_hold > 0, "closure result already presented before frame ends")
			if is_instance_valid(screen.judgment_panel) and screen.judgment_panel.has_node("Title"):
				ctx.check(screen.judgment_panel.get_node("Title").text.begins_with("无懈结算"), "exact closure outcome shown immediately")
			else: ctx.check(false, "exact closure outcome shown immediately")
			break
	screen.qa_pause = true
	ctx.check(closed, "actual runner reached closure")
	await _capture("smooth%d_closed" % seats)
	ctx.end_test()

func _original_pixels() -> int:
	var bounds: Rect2 = screen.judgment_panel.get_node("EffectContext").get_global_rect().grow(-2)
	bounds = root.get_final_transform() * bounds
	return hash(root.get_texture().get_image().get_region(Rect2i(bounds)).get_data())
