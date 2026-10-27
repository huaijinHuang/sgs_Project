extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")
const Context = preload("res://tests/framework/test_context.gd")
var ctx := Context.new()

class TestModel extends "res://src/presentation/ui/ui_session.gd":
	static var settings_path: String
	func _settings_path() -> String:
		return settings_path

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var output: String = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	# All settings writes stay in the test output, including persistence checks.
	TestModel.settings_path = output + "/settings.json"
	var settings := FileAccess.open(TestModel.settings_path, FileAccess.WRITE)
	settings.store_string('{"ai_speed":3,"sound_enabled":false,"effects_enabled":false}')
	settings.close()
	root.size = Vector2i(1440, 900)
	ctx.begin_suite("developer_hero_switch")
	ctx.begin_test("legacy settings default off; actual checkbox input persists both directions")
	var screen := Screen.new()
	root.add_child(screen)
	screen.model.close()
	screen.model = TestModel.new()
	screen.ui_audio.configure(false, 0)
	screen.qa_pause = true
	screen.set_process(false)
	ctx.check(not screen.model.dev_heroes_enabled, "missing setting defaults off")
	screen._show_page("pool")
	await _settle()
	var library: Control = screen.page_root.get_node("HeroLibrary")
	ctx.check(not library.testing.button_pressed, "checkbox matches default")
	ctx.check(library.summary.text.contains("已排除"), "off explains match exclusion")
	await _click(library.testing)
	ctx.check(library.testing.button_pressed and screen.model.dev_heroes_enabled, "actual click enables match pool")
	ctx.eq(library.sections.get_child(-1).get_child_count(), Pool.test_all().size(), "test library still displays all developer heroes")
	var restored := TestModel.new()
	ctx.check(restored.dev_heroes_enabled, "enabled setting survives model recreation")
	restored.close()
	screen._show_page("lobby")
	screen._show_page("pool")
	await _settle()
	library = screen.page_root.get_node("HeroLibrary")
	ctx.check(library.testing.button_pressed, "reopening library preserves enabled checkbox")
	await _click(library.testing)
	ctx.check(not library.testing.button_pressed and not screen.model.dev_heroes_enabled, "actual click disables match pool")
	restored = TestModel.new()
	ctx.check(not restored.dev_heroes_enabled, "disabled setting survives model recreation")
	restored.close()
	ctx.end_test()
	for seats in [5, 8]:
		for enabled in [true, false]:
			ctx.begin_test("%d seats, test heroes enabled=%s, complete selection and factory" % [seats, enabled])
			screen.model.close()
			screen.model.slot = output + "/slot_%d_%s.json" % [seats, enabled]
			screen._show_page("pool")
			await _settle()
			library = screen.page_root.get_node("HeroLibrary")
			if library.testing.button_pressed != enabled: await _click(library.testing)
			ctx.eq(screen.model.dev_heroes_enabled, enabled, "checkbox controls model before new game")
			screen._show_page("lobby")
			# Find a deterministic enabled seed with developer heroes for both human and AI.
			var seed_value := 20261025
			if enabled:
				while not _has_test(Pool.shuffled(seed_value).slice(0, 5)) or not _has_test(Pool.shuffled(seed_value).slice(5, seats + 1)):
					seed_value += 1
			screen.setup_seed = seed_value
			screen.page_root.find_child("Mode%d" % seats, true, false).pressed.emit()
			ctx.eq(screen.page, "select", "mode button opens selection")
			ctx.eq(screen.model.candidates.size(), 5, "exactly five candidates")
			ctx.eq(screen.model.candidates, Pool.shuffled(seed_value, true, enabled).slice(0, 5), "filtered before unbiased sampling")
			var chosen: String = screen.model.candidates[0].hero_id
			if enabled:
				for hero in screen.model.candidates:
					if not hero.has("world_id"):
						chosen = hero.hero_id
						break
			screen.hero_buttons[chosen].pressed.emit()
			screen.confirm_hero_button.pressed.emit()
			ctx.eq(screen.page, "table", "confirm starts match")
			ctx.eq(screen.obs.players[0].hero_id, chosen, "selected human hero applied")
			var test_ids: Array = Pool.test_all().map(func(hero: Dictionary): return hero.hero_id)
			var ai_has_test := false
			var unique := {}
			for player in screen.obs.players:
				ctx.check(not unique.has(player.hero_id), "seats never duplicate heroes")
				unique[player.hero_id] = true
				if not enabled: ctx.check(not test_ids.has(player.hero_id), "human and every AI exclude developer heroes")
				elif player.seat_id != 1 and test_ids.has(player.hero_id): ai_has_test = true
			if enabled:
				ctx.check(test_ids.has(screen.obs.players[0].hero_id), "enabled permits human developer hero")
				ctx.check(ai_has_test, "enabled permits AI developer hero")
			ctx.end_test()
	ctx.begin_test("resources released")
	ctx.check(await Cleanup.dispose_screen(self, screen), "screen and audio cleanup")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("开发测试角色开关验证", "实际鼠标事件、设置保存、五人/八人候选与全部席位", "run_dev_hero_switch_ui_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _settle() -> void:
	for frame in range(3): await process_frame

func _click(button: BaseButton) -> void:
	var point: Vector2 = root.get_final_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, false)
	await _settle()

func _has_test(rows: Array) -> bool:
	return rows.any(func(hero: Dictionary): return not hero.has("world_id"))
