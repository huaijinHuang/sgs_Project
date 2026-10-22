extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
## Real Godot controls with synthetic viewport input; isolated appearance storage.
const Palette = preload("res://src/presentation/ui/visual_theme.gd")
const Background = preload("res://src/presentation/ui/table_background.gd")
const Backdrop = preload("res://src/presentation/ui/ui_backdrop.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("neutral_theme_custom_backgrounds")
	_check_readability()
	_check_preferences()
	root.size = Vector2i(1440, 900)
	root.gui_embed_subwindows = true
	screen = Screen.new()
	screen.background_preferences = Background.new(output + "/ui/background.png")
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.ui_audio.configure(false, 0)
	for seats in [5, 8]:
		await _background_matrix(seats)
	await _neutral_pixels()
	ctx.begin_test("clean shutdown")
	ctx.check(await Cleanup.dispose_screen(self, screen), "audio resources released")
	ctx.end_test()
	var report := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	report.store_string(ctx.to_markdown("晴纸主题与自定义背景验证", "Godot viewport input; synthetic color fixtures; no manual mouse acceptance", "run_neutral_theme_tests.gd"))
	report.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _check_readability() -> void:
	ctx.begin_test("text contrast across surfaces and control states")
	for fill in [Palette.RECESSED, Palette.SURFACE, Palette.RAISED, Palette.HOVER, Palette.PRESSED, Palette.GOLD_SURFACE, Palette.SELECTED]:
		for ink in [Palette.PAPER, Palette.MUTED, Palette.GOLD, Palette.JADE, Palette.DANGER, Palette.SPECIAL]:
			ctx.check(_contrast(fill, ink) >= 4.5, "UI surface %s / text %s >= 4.5" % [fill.to_html(), ink.to_html()])
	for fill in [Palette.CARD, Palette.CARD_SELECTED, Palette.CARD_HOVER, Palette.CARD_PRESSED]:
		for ink in [Palette.CARD_INK, Palette.CARD_MUTED, Palette.CARD_RED, Palette.CARD_GREEN]:
			ctx.check(_contrast(fill, ink) >= 4.5, "paper surface %s / text %s >= 4.5" % [fill.to_html(), ink.to_html()])
	var theme := Theme.new()
	Palette.apply(theme)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var fill: Color = theme.get_stylebox(state, "AccentButton").bg_color
		var property: String = "font_color" if state == "normal" else "font_" + state + "_color"
		ctx.check(_contrast(fill, theme.get_color(property, "AccentButton")) >= 4.5, "primary action text remains readable: " + state)
	ctx.end_test()

func _luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return linear.r * 0.2126 + linear.g * 0.7152 + linear.b * 0.0722

func _contrast(a: Color, b: Color) -> float:
	var x := _luminance(a)
	var y := _luminance(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)

func _check_preferences() -> void:
	ctx.begin_test("appearance persistence legacy defaults and invalid data")
	var path := output + "/preferences/background.png"
	var prefs := Background.new(path)
	prefs.load_saved()
	ctx.eq(prefs.dimming, Palette.DEFAULT_DIMMING, "legacy installation uses default dimming")
	ctx.check(prefs.set_dimming(0.43), "save custom dimming")
	var restarted := Background.new(path)
	restarted.load_saved()
	ctx.check(is_equal_approx(restarted.dimming, 0.43), "new preferences instance restores dimming")
	ctx.check(prefs.set_dimming(5), "clamp excessive dimming")
	ctx.eq(prefs.dimming, 0.65, "upper bound")
	ctx.check(prefs.set_dimming(-2), "clamp negative dimming")
	ctx.eq(prefs.dimming, 0.0, "lower bound")
	ctx.check(not prefs.set_dimming(NAN), "reject nonfinite input")
	var config := ConfigFile.new()
	config.set_value("background", "dimming", "invalid")
	ctx.eq(config.save(path + ".cfg"), OK, "write corrupt value fixture")
	restarted.load_saved()
	ctx.eq(restarted.dimming, Palette.DEFAULT_DIMMING, "invalid stored type falls back safely")
	var blocked_path := output + "/blocked"
	var blocker := FileAccess.open(blocked_path, FileAccess.WRITE)
	blocker.store_string("not a directory")
	blocker.close()
	var blocked := Background.new(blocked_path + "/background.png")
	ctx.check(not blocked.set_dimming(0.51), "unwritable destination reports failure")
	ctx.eq(blocked.dimming, Palette.DEFAULT_DIMMING, "failed save retains current dimming")
	ctx.check(not blocked.message.is_empty(), "save failure has visible feedback")
	ctx.end_test()

func _background_matrix(seats: int) -> void:
	ctx.begin_test("%d seats backgrounds controls and state preservation" % seats)
	root.size = Vector2i(1440, 900)
	var session := _start(seats, Fixture.C_GUOHE)
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUZHONG, Fixture.C_SHA_RED, Fixture.C_TAO_HEART]), "representative own hand")
	ctx.check(Fixture.advance_to_play(session), "reach playable state")
	screen._refresh(true)
	await _settle_theme()
	var before := Full.summaries(session)
	await _capture("table%d_default" % seats)
	var samples := {
		"light": [Color("fffaf0"), Color("dfd6cc")],
		"warm": [Color("bc563b"), Color("f6b45b")],
		"cool": [Color("537cac"), Color("8ccccc")],
		"pink": [Color("c971bc"), Color("f0bed8")],
		"dark": [Color("13131f"), Color("3c244b")],
		"busy": [Color.WHITE, Color("24242b")]
	}
	for key in samples:
		var fixture_path: String = output + "/" + key + ".png"
		var image := Image.create(1200, 700, false, Image.FORMAT_RGBA8)
		image.fill(samples[key][0])
		for x in range(0, 1200, 60 if key == "busy" else 150):
			for y in range(0, 700, 60 if key == "busy" else 150):
				var pitch := 60 if key == "busy" else 150
				if (x / pitch + y / pitch) % 2 == 0:
					image.fill_rect(Rect2i(x, y, pitch, mini(pitch, 700 - y)), samples[key][1])
		ctx.eq(image.save_png(fixture_path), OK, "save color fixture")
		screen._background_selected(ProjectSettings.globalize_path(fixture_path))
		await _settle_theme()
		ctx.check(screen.table_root.get_node("PublicAreaLabel").get_theme_stylebox("normal").bg_color.a == 1.0, "public caption has its own opaque surface")
		await _capture("table%d_%s" % [seats, key])
		ctx.eq(Full.summaries(session), before, "background changes preserve rules and RNG")
	# Open settings through the actual control and use keyboard input on the slider.
	await _click(_button_text(screen.top_root, UI.text("settings")))
	await _click(_button_text(screen.modal_content, UI.text("background")))
	await _settle_theme()
	var slider: HSlider = screen.modal_content.get_node("BackgroundDimming")
	ctx.check(slider.editable, "custom image enables dimming control")
	var old_value := slider.value
	slider.grab_focus()
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_RIGHT
		event.pressed = pressed
		root.push_input(event, false)
	await process_frame
	ctx.eq(slider.value, old_value + 1, "keyboard changes real slider")
	ctx.check(is_equal_approx(screen.backdrop.dimming, slider.value / 100), "table updates immediately")
	var preview: Control = screen.modal_content.get_node("BackgroundPreview")
	ctx.eq(preview.dimming, screen.backdrop.dimming, "preview and table use the same dimming")
	var restarted := Background.new(screen.background_preferences.storage_path)
	restarted.load_saved()
	ctx.eq(restarted.dimming, screen.backdrop.dimming, "UI adjustment survives reload")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await _settle_theme()
		screen._open_modal("settings")
		await _settle_theme()
		var bounds: Rect2 = screen.dialog_box.get_global_rect()
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(bounds), "background dialog fits viewport")
		for child in screen.modal_content.get_children():
			if child is Control: ctx.check(bounds.encloses(child.get_global_rect()), "setting fits dialog: " + child.name)
		await _capture("settings%d_%dx%d" % [seats, dimensions.x, dimensions.y])
	ctx.eq(Full.summaries(session), before, "settings and resize preserve rules and RNG")
	await _click(screen.dialog_box.get_node("Close"))
	await _settle_theme()
	await _capture("table%d_busy_small" % seats)
	# Selection remains explicit on the strongest background fixture.
	await _click(_hand(Fixture.C_GUOHE))
	ctx.eq(screen.selected_card, Fixture.C_GUOHE, "card remains clickable over busy background")
	ctx.eq(_hand(Fixture.C_GUOHE).get_node("CardState").text, "✓ 已选择", "selection uses text as well as color")
	await _capture("table%d_selected_small" % seats)
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, UI.text("play")))
	ctx.check(_wait_for(session, "effect_dismantle_pick"), "real card action opens target choice")
	_sync_display()
	# Let the real presentation timer finish the settled nullification record.
	for tick in range(20): screen._process(0.5)
	await _settle_theme()
	await _capture("target_picker%d_small" % seats)
	ctx.check(screen.target_pick_root.visible, "target picker is visible")
	# Finish this fixture before switching to the next match.
	screen._return_lobby()
	screen.background_preferences.restore_default()
	ctx.end_test()

func _neutral_pixels() -> void:
	if not capture: return
	ctx.begin_test("rendered custom-image overlay has no color cast")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(120, 120)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var backdrop := Backdrop.new()
	backdrop.size = Vector2(120, 120)
	var image := Image.create(120, 120, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.8, 0.8))
	backdrop.set_background(ImageTexture.create_from_image(image))
	viewport.add_child(backdrop)
	for amount in [0.0, 0.28, 0.65]:
		backdrop.set_dimming(amount)
		await process_frame
		await RenderingServer.frame_post_draw
		var pixel := viewport.get_texture().get_image().get_pixel(60, 60)
		ctx.check(absf(pixel.r - pixel.g) < 0.006 and absf(pixel.g - pixel.b) < 0.006, "gray stays neutral at %.2f" % amount)
		ctx.check(absf(pixel.r - 0.8 * (1 - amount)) < 0.02, "dimming matches control")
	viewport.queue_free()
	await process_frame
	ctx.end_test()

func _settle_theme() -> void:
	var pointer := InputEventMouseMotion.new()
	pointer.position = Vector2(4, 4)
	pointer.global_position = pointer.position
	root.push_input(pointer, false)
	await process_frame
	await process_frame
	await create_timer(0.24).timeout
