extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Background = preload("res://src/presentation/ui/table_background.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")
var ctx: RefCounted = Context.new()
var output: String
var capture: bool = false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1, 2]:
		quit(1)
		return
	output = args[0]
	capture = args.size() == 2 and args[1] == "--capture"
	if FileAccess.file_exists(output + "/results.md"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	ctx.begin_suite("Local table background import and settings controls")
	var source := output + "/本地测试背景.PNG"
	var image := Image.create(1600, 900, false, Image.FORMAT_RGBA8)
	image.fill(Color("365a78"))
	image.fill_rect(Rect2i(0, 0, 500, 900), Color("6a4761"))
	image.fill_rect(Rect2i(1100, 0, 500, 900), Color("527b69"))
	image.fill_rect(Rect2i(0, 680, 1600, 220), Color("283b50"))
	ctx.begin_test("owned image persists, replacement, invalid selection and reset")
	ctx.eq(image.save_png(source), OK, "create Unicode / uppercase-extension fixture")
	var path := output + "/owned/background.png"
	var preferences := Background.new(path)
	preferences.load_saved()
	ctx.check(preferences.texture == null, "first launch uses default")
	ctx.check(preferences.import_image(source), "PNG imported")
	ctx.check(FileAccess.file_exists(path), "owned copy saved")
	var saved := FileAccess.get_file_as_bytes(path)
	var previous: ImageTexture = preferences.texture
	ctx.check(not preferences.import_image(output + "/missing.jpg"), "missing image rejected")
	ctx.check(not preferences.import_image("res://project.godot"), "unsupported file rejected")
	var invalid := output + "/invalid.jpg"
	var file := FileAccess.open(invalid, FileAccess.WRITE)
	file.store_string("This is not a JPEG image.")
	file.close()
	ctx.check(not preferences.import_image(invalid), "corrupt image rejected")
	ctx.eq(preferences.texture, previous, "failed selection retains live texture")
	ctx.eq(FileAccess.get_file_as_bytes(path), saved, "failed selection retains saved image")
	ctx.check(preferences.message != "", "failure has actionable feedback")
	var jpg := output + "/替换.jpeg"
	image.fill(Color("735569"))
	ctx.eq(image.save_jpg(jpg), OK, "create JPEG fixture")
	ctx.check(preferences.import_image(jpg), "JPEG replaces existing PNG copy")
	ctx.check(FileAccess.get_file_as_bytes(path) != saved, "saved image replaced")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(jpg))
	var reloaded := Background.new(path)
	reloaded.load_saved()
	ctx.check(reloaded.texture != null, "reload works after source deletion")
	ctx.eq(reloaded.texture.get_size(), Vector2(1600, 900), "reload keeps aspect ratio")
	ctx.check(reloaded.restore_default(), "restore default succeeds")
	ctx.check(reloaded.texture == null and not FileAccess.file_exists(path), "reset clears image and persistence")
	preferences.load_saved()
	ctx.check(preferences.texture == null, "default retained after restart")
	ctx.end_test()

	ctx.begin_test("portrait, WebP, large image and storage failure")
	var portrait := output + "/portrait.webp"
	var tall := Image.create(120, 600, false, Image.FORMAT_RGBA8)
	tall.fill(Color("597b75"))
	ctx.eq(tall.save_webp(portrait), OK, "create WebP fixture")
	ctx.check(preferences.import_image(portrait), "portrait WebP imported")
	ctx.eq(preferences.texture.get_size(), Vector2(120, 600), "portrait ratio preserved")
	var large := Image.create(5000, 100, false, Image.FORMAT_RGBA8)
	large.fill(Color("7c6651"))
	var wide := output + "/wide.png"
	ctx.eq(large.save_png(wide), OK, "create large image fixture")
	ctx.check(preferences.import_image(wide), "large image imported")
	ctx.eq(preferences.texture.get_width(), 4096, "large image fits compatibility renderer")
	ctx.eq(preferences.texture.get_height(), 82, "large image resizes proportionally")
	var blocked := output + "/blocked.png"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(blocked))
	var unsaved := Background.new(blocked)
	ctx.check(not unsaved.import_image(source), "occupied destination rejected")
	ctx.check(unsaved.texture == null, "unsaved selection is not applied")
	ctx.check(not FileAccess.file_exists(blocked + ".tmp.png"), "temporary import cleaned up")
	ctx.end_test()

	for seats in [5, 8]:
		ctx.begin_test("%d-seat real settings controls, picker, pause and page lifecycle" % seats)
		var table := Screen.new()
		var table_path := output + "/table%d/background.png" % seats
		table.background_preferences = Background.new(table_path)
		root.add_child(table)
		table.model.slot = output + "/table%d/slot.json" % seats
		table.qa_pause = true
		table.setup_seed = 3 if seats == 5 else 2
		table._begin_mode(seats)
		table._select_hero(table.model.candidates[0].hero_id)
		table._confirm_hero()
		ctx.check(_press(table.top_root, UI.text("settings")), "top right settings entry")
		ctx.check(_press(table.modal_content, UI.text("background")), "background tab")
		await process_frame
		await _capture("settings%d_default" % seats)
		var before := Full.summaries(table.model.runner.session)
		var rng_before: Dictionary = table.model.runner.session.rng.snapshot()
		table.qa_pause = false
		table._create_background_dialog()
		ctx.check(table.background_dialog.use_native_dialog, "desktop uses native picker")
		# Use the engine fallback picker to automate the same controls without an OS dialog.
		table.background_dialog.use_native_dialog = false
		ctx.check(_press(table.modal_content, UI.text("upload_background")), "upload opens file picker")
		ctx.check(table.background_dialog != null, "file picker constructed")
		ctx.eq(table.background_dialog.access, FileDialog.ACCESS_FILESYSTEM, "local file system allowed")
		ctx.eq(table.background_dialog.file_mode, FileDialog.FILE_MODE_OPEN_FILE, "single existing file")
		table._process(1.0)
		ctx.eq(Full.summaries(table.model.runner.session), before, "picker does not advance match")
		table.background_dialog.get_cancel_button().pressed.emit()
		await process_frame
		ctx.check(table.backdrop.background_texture == null, "cancel leaves default unchanged")
		ctx.check(not table.background_dialog.visible, "cancel closes picker")
		ctx.check(_press(table.modal_content, UI.text("upload_background")), "reopen picker")
		table.background_dialog.current_path = ProjectSettings.globalize_path(source)
		await process_frame
		table.background_dialog.get_ok_button().pressed.emit()
		ctx.check(table.backdrop.background_texture != null, "selected image reaches table backdrop")
		ctx.eq(table.modal_content.get_node("BackgroundPreview").background_texture,
			table.backdrop.background_texture, "preview shows applied image")
		ctx.check(FileAccess.file_exists(table_path), "UI import persists")
		await process_frame
		ctx.check(table.modal_content.get_rect().end.y <= table.dialog_box.size.y,
			"background tab fits dialog")
		await _capture("settings%d_custom" % seats)
		var applied: Texture2D = table.backdrop.background_texture
		table.background_dialog.file_selected.emit(ProjectSettings.globalize_path(output + "/missing.jpg"))
		ctx.eq(table.backdrop.background_texture, applied, "UI error retains applied background")
		ctx.check(table.modal_content.get_node("BackgroundStatus").text.contains("不存在"), "UI error visible")
		table._process(1.0)
		ctx.eq(Full.summaries(table.model.runner.session), before, "background settings do not change game state")
		ctx.eq(table.model.runner.session.rng.snapshot(), rng_before, "background import does not advance RNG")
		ctx.eq(table.backdrop.mouse_filter, Control.MOUSE_FILTER_IGNORE, "background passes input to cards")
		table.qa_pause = true
		table._close_modal()
		await _capture("table%d_custom" % seats)
		root.size = Vector2i(1100, 800)
		await process_frame
		await _capture("table%d_custom_small" % seats)
		table._open_modal("settings")
		await _capture("settings%d_small" % seats)
		ctx.check(_press(table.modal_content, UI.text("reset_background")), "restore button signal")
		ctx.check(table.backdrop.background_texture == null, "UI restores procedural background")
		ctx.check(not FileAccess.file_exists(table_path), "UI restore clears saved copy")
		table.background_dialog.file_selected.emit(ProjectSettings.globalize_path(portrait))
		table._close_modal()
		await _capture("table%d_portrait_small" % seats)
		table._return_lobby()
		ctx.check(table.backdrop.background_texture == null, "custom background only applies to table")
		table.model.close()
		table.queue_free()
		await process_frame
		var restarted := Screen.new()
		restarted.background_preferences = Background.new(table_path)
		root.add_child(restarted)
		ctx.check(restarted.background_preferences.texture != null, "new UI loads saved background")
		ctx.check(restarted.backdrop.background_texture == null, "lobby keeps its default appearance")
		restarted._show_page("table")
		ctx.check(restarted.backdrop.background_texture != null, "saved image reapplied when entering table")
		restarted.background_preferences.restore_default()
		restarted.model.close()
		restarted.queue_free()
		await process_frame
		root.size = Vector2i(1440, 900)
		ctx.end_test()

	file = FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("牌桌自定义背景自验", "本地图片背景功能", "run_background_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _press(node: Node, label: String) -> bool:
	if node is Button and node.text == label and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press(child, label): return true
	return false

func _capture(name: String) -> void:
	if not capture: return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	ctx.eq(root.get_texture().get_image().save_png(output + "/" + name + ".png"), OK,
		"capture " + name)
