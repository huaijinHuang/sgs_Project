extends "res://tools/headless/run_nullify_drag_ui_tests.gd"
## Exercise the production stretch configuration with physical window coordinates.
var measurements: Array = []

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("window_scaling_physical_mouse")
	ctx.begin_test("default window, production stretch, lobby and settings")
	ctx.eq(ProjectSettings.get_setting("display/window/size/window_width_override"), 1728, "larger default width")
	ctx.eq(ProjectSettings.get_setting("display/window/size/window_height_override"), 1080, "larger default height")
	ctx.eq(root.content_scale_mode, Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "production canvas scaling")
	ctx.eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_EXPAND, "uniform scaling with expanded layout")
	await _settle_layout()
	await _capture("lobby_default")
	screen._open_modal("settings")
	await _settle_layout()
	ctx.check(screen.modal_content.has_node("Fullscreen"), "settings exposes fullscreen toggle")
	await _capture("settings_default")
	screen._close_modal()
	ctx.end_test()
	for seats in [5, 8]:
		await _opening_flow(seats)
		for dimensions in [Vector2i(1100, 800), Vector2i(1440, 900), Vector2i(1728, 1080), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			await _scaled_table(seats, dimensions)
		await _fullscreen_flow(seats)
	await _maximized_flow()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("窗口与全屏等比例缩放自验", "production canvas stretch, five/eight seats, physical mouse, drag, fullscreen restoration and rules preservation", "run_window_scaling_ui_tests.gd"))
	file = FileAccess.open(output + "/measurements.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(measurements, "\t"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _settle_layout() -> void:
	for index in range(4): await process_frame
	screen._layout()
	for index in range(3): await process_frame

func _opening_flow(seats: int) -> void:
	ctx.begin_test("%d seats lobby to hero selection to scaled table" % seats)
	root.size = Vector2i(1728, 1080)
	screen._show_page("lobby")
	await _settle_layout()
	var entry: Button
	for button in screen.page_root.find_children("*", "Button", true, false):
		if button.text.contains("%d 人围桌" % seats): entry = button
	await _click(entry)
	ctx.eq(screen.page, "select", "physical lobby click opens selection")
	await _settle_layout()
	var hero: Button = screen.hero_buttons.values()[0]
	await _click(hero)
	ctx.check(not screen.confirm_hero_button.disabled, "physical hero click enables confirmation")
	await _capture("selection%d_default" % seats)
	await _click(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "physical confirm opens table")
	await _settle_layout()
	ctx.check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(_physical_rect(screen.own_root.get_node("Seat1"))), "own card fits enlarged opening table")
	await _capture("opening%d_default" % seats)
	ctx.end_test()

func _physical_rect(node: Control) -> Rect2:
	return root.get_final_transform() * node.get_global_rect()

func _click(button: Button) -> void:
	ctx.check(button != null, "mouse control exists")
	if button == null: return
	await process_frame
	ctx.check(not button.disabled, "mouse control enabled")
	if button.disabled: return
	var point := button.get_global_rect().get_center()
	_mouse_move(point, point)
	_mouse_button(point, true)
	_mouse_button(point, false)
	await process_frame

func _mouse_button(point: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_index = button
	event.pressed = pressed
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	root.push_input(event, false)

func _mouse_move(point: Vector2, previous: Vector2, buttons: int = 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.relative = root.get_final_transform().basis_xform(point - previous)
	event.button_mask = buttons
	root.push_input(event, false)

func _check_scaled_geometry() -> void:
	var physical := Rect2(Vector2.ZERO, Vector2(root.size))
	var scale := root.get_final_transform().get_scale()
	ctx.check(absf(scale.x - scale.y) < 0.001, "horizontal and vertical scale agree within viewport pixel rounding")
	ctx.check(is_equal_approx(scale.x, minf(float(root.size.x) / 1440.0, float(root.size.y) / 900.0)), "scale grows with actual window dimensions")
	for node in [screen.hand_root, screen.own_root.get_node("Seat1"), screen.judgment_panel, _panel_button("No"), screen.action_root]:
		ctx.check(physical.grow(1).encloses(_physical_rect(node)), "visible control fits actual window: " + str(node.name))
	for node in screen.table_root.get_children():
		if str(node.name).begins_with("Seat"):
			ctx.check(physical.grow(1).encloses(_physical_rect(node)), "opponent fits actual window: " + str(node.name))
	ctx.check(not _physical_rect(screen.judgment_panel).intersects(_physical_rect(screen.hand_root)), "response panel leaves hand accessible")
	var hero: Control = screen.own_root.get_node("Seat1")
	ctx.check(_physical_rect(hero).size.is_equal_approx(hero.size * scale), "entire hero card scales uniformly")
	measurements.append({"seats": screen.setup_seats, "window": str(root.size), "logical": str(screen.size), "scale": str(scale), "own_card_pixels": str(_physical_rect(hero).size), "opponent_card_pixels": str(_physical_rect(screen.table_root.get_node("Seat2")).size), "mode": root.mode})

func _scaled_table(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats scaled interaction at %dx%d" % [seats, dimensions.x, dimensions.y])
	root.size = dimensions
	await _settle_layout()
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	await _settle_layout()
	var before := Full.summaries(session)
	_check_scaled_geometry()
	await _capture("table%d_%dx%d" % [seats, dimensions.x, dimensions.y])
	await _drag(Vector2(32, 24))
	await _click(_fold_button())
	ctx.check(screen._nullify_collapsed, "scaled fold button accepts physical click")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	ctx.eq(screen.draft.get("card_ids", []), [Fixture.C_WUXIE_E], "scaled hand click selects intended card")
	ctx.check(not _panel_button("Use").disabled, "response use enabled after scaled hand selection")
	await _drag(Vector2(-20, 12))
	ctx.eq(Full.summaries(session), before, "resize and physical input preserve rules and RNG until submit")
	await _capture("selected%d_%dx%d" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("Use"))
	_drive_to_play(session)
	ctx.eq(session.store.card(Fixture.C_WUXIE_E).current_zone_id, &"zone:discard_pile", "scaled use click submits exactly selected response")
	ctx.end_test()

func _f11(echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F11
	event.pressed = true
	event.echo = echo
	root.push_input(event)

func _fullscreen_flow(seats: int) -> void:
	ctx.begin_test("%d seats real fullscreen, settings toggle and restore" % seats)
	root.size = Vector2i(1440, 900)
	await _settle_layout()
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	await _settle_layout()
	var before := Full.summaries(session)
	var previous_size := root.size
	var previous_position := root.position
	_f11()
	await _settle_layout()
	ctx.eq(root.mode, Window.MODE_EXCLUSIVE_FULLSCREEN, "F11 enters real fullscreen")
	_f11(true)
	ctx.eq(root.mode, Window.MODE_EXCLUSIVE_FULLSCREEN, "key repeat does not toggle fullscreen")
	_check_scaled_geometry()
	await _drag(Vector2(32, 20))
	await _click(_fold_button())
	ctx.check(screen._nullify_collapsed, "fullscreen fold works at scaled position")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	var draft: Dictionary = screen.draft.duplicate(true)
	ctx.eq(draft.get("card_ids", []), [Fixture.C_WUXIE_E], "fullscreen hand click works")
	await _capture("fullscreen%d_selected" % seats)
	screen._open_modal("settings")
	await _settle_layout()
	ctx.eq(screen.modal_content.get_node("Fullscreen").text, "退出全屏（F11）", "settings button reflects fullscreen mode")
	await _click(screen.modal_content.get_node("Fullscreen"))
	await _settle_layout()
	ctx.eq(root.mode, Window.MODE_WINDOWED, "settings exits fullscreen")
	ctx.eq(root.size, previous_size, "previous window dimensions restored")
	ctx.eq(root.position, previous_position, "previous window position restored")
	screen._close_modal()
	ctx.eq(screen.draft, draft, "fullscreen and modal keep response draft")
	ctx.eq(Full.summaries(session), before, "fullscreen and modal preserve rules and RNG")
	await _click(_panel_button("Use"))
	_drive_to_play(session)
	ctx.eq(session.store.card(Fixture.C_WUXIE_E).current_zone_id, &"zone:discard_pile", "selected response submits after fullscreen exit")
	ctx.end_test()

func _maximized_flow() -> void:
	ctx.begin_test("maximized window remains maximized after fullscreen")
	root.mode = Window.MODE_MAXIMIZED
	await _settle_layout()
	ctx.eq(root.mode, Window.MODE_MAXIMIZED, "native maximize succeeds")
	var previous_size := root.size
	var session: RefCounted = screen.model.runner.session
	var before := Full.summaries(session)
	_f11()
	await _settle_layout()
	ctx.eq(root.mode, Window.MODE_EXCLUSIVE_FULLSCREEN, "maximized F11 enters fullscreen")
	_f11()
	await _settle_layout()
	ctx.eq(root.mode, Window.MODE_MAXIMIZED, "fullscreen exit restores maximized mode")
	ctx.eq(root.size, previous_size, "maximized dimensions restored")
	ctx.eq(Full.summaries(session), before, "maximize and fullscreen preserve rules and RNG")
	ctx.end_test()
