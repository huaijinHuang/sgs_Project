extends "res://tools/headless/run_nullify_drag_ui_tests.gd"

var samples: Array = []

func _run() -> void:
	output = OS.get_cmdline_user_args()[0]
	capture = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.grab_focus()
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("hover_capture_setup")
	for seats in [5, 8]:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			ctx.begin_test("capture %d seats %s" % [seats, dimensions])
			root.size = dimensions
			var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
			screen.set_process(true)
			var prefix := "%d_%dx%d" % [seats, dimensions.x, dimensions.y]
			var before := Full.summaries(session)
			await _hold_pointer(Vector2(20, 20))
			await _snapshot(prefix + "_opaque")
			var point: Vector2 = screen.judgment_panel.get_global_rect().get_center()
			await _hold_pointer(point)
			await _snapshot(prefix + "_hover")
			await _hold_pointer(Vector2(20, 20))
			await _snapshot(prefix + "_restored")
			await _click(_panel_button("Yes"))
			await _click(_hand(Fixture.C_WUXIE_E))
			var selected: Dictionary = screen.draft.duplicate(true)
			await _hold_pointer(point)
			await _snapshot(prefix + "_selected_hover")
			samples[-1]["rules_rng_unchanged"] = Full.summaries(session) == before
			samples[-1]["draft_preserved"] = screen.draft == selected
			await _click(_fold_button())
			await _hold_pointer(screen.judgment_panel.get_global_rect().get_center())
			await _snapshot(prefix + "_folded")
			await _click(_fold_button())
			await _hold_pointer(screen.judgment_panel.get_global_rect().get_center())
			var title: Vector2 = screen.judgment_panel.get_node("Title").get_global_rect().get_center()
			_mouse_move(title, title)
			_mouse_button(title, true)
			_snapshot_metadata(prefix + "_dragging")
			_mouse_move(title + Vector2(40, 20), title, MOUSE_BUTTON_MASK_LEFT)
			_mouse_button(title + Vector2(40, 20), false)
			await _hold_pointer(screen.judgment_panel.get_global_rect().get_center())
			screen._open_modal("log")
			_snapshot_metadata(prefix + "_modal")
			screen._close_modal()
			await _hold_pointer(screen.judgment_panel.get_global_rect().get_center())
			root.focus_exited.emit()
			_snapshot_metadata(prefix + "_focus_lost")
			await _click(_panel_button("Use"))
			_drive_to_play(session)
			await _hold_pointer(Vector2(20, 20))
			await _snapshot(prefix + "_resolved")
			samples[-1]["selected_card_discarded"] = session.store.card(Fixture.C_WUXIE_E).current_zone_id == &"zone:discard_pile"
			screen._show_page("lobby")
			_snapshot_metadata(prefix + "_lobby")
			ctx.end_test()
	var file := FileAccess.open(output + "/hover_samples.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(samples, "\t"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _hold_pointer(point: Vector2) -> void:
	var elapsed := 0.0
	while elapsed < 0.25:
		_mouse_move(point, point)
		screen._update_nullify_hover()
		await process_frame
		elapsed += root.get_process_delta_time()

func _snapshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var status := image.save_png(output + "/" + name + ".png")
	_snapshot_metadata(name)
	samples[-1]["image_size"] = [image.get_width(), image.get_height()]
	samples[-1]["save_status"] = status
	print("HOVER_CAPTURE ", JSON.stringify(samples[-1]))

func _snapshot_metadata(name: String) -> void:
	var panel: Panel = screen.judgment_panel
	var row: Control = panel.get_node_or_null("Responses")
	samples.append({"name": name, "surface_alpha": panel.self_modulate.a,
		"children_alpha": panel.modulate.a, "title_alpha": panel.get_node("Title").modulate.a,
		"responses_alpha": row.modulate.a if row != null else -1.0,
		"hovered": screen._nullify_hovered, "window_focused": root.has_focus(),
		"dragging": screen._nullify_dragging, "folded": screen._nullify_collapsed,
		"mode": screen._judgment_mode, "draft": screen.draft.duplicate(true),
		"request_id": screen.obs.get("pending_request", {}).get("request_id", "")})
