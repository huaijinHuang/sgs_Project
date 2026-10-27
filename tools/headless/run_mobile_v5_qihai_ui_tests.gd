extends "res://tools/headless/run_qihai_ui_tests.gd"

func _tap(control: Control) -> void:
	# Layout and container sorting settle before deriving physical pointer coordinates.
	await process_frame
	await process_frame
	await super._tap(control)

# Match the actual new-game developer-hero setting while finding a natural sample.
func _prepare_sampled_hero(hero_id: String, seats: int, first_seed: int, require_lord: bool = false) -> bool:
	for seed_value in range(first_seed, first_seed + 256):
		var sample: Array = SelectionPool.shuffled(seed_value, true, screen.model.dev_heroes_enabled).slice(0, 5)
		if not sample.any(func(hero: Dictionary): return hero.hero_id == hero_id): continue
		if not screen.model.prepare(seed_value, seats, "normal"): return false
		if not require_lord or screen.model.opening.identity == "lord": return true
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/mobile_v5_qihai"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	screen.mobile_layout = true
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.ui_audio.configure(false, 0)
	ctx.begin_suite("mobile_v5_qihai_controls")
	await _q_library()
	for seats in [5,8]: await _q_selection(seats)
	for dimensions in [Vector2i(1280,720), Vector2i(1200,540), Vector2i(1200,900)]:
		root.min_size = Vector2i.ZERO
		root.size = dimensions
		await process_frame
		await _q_buttons_and_huang()
		await _q_area_controls()
		await _q_jueji_controls()
	ctx.begin_test("cleanup")
	ctx.check(await CleanupQ.dispose_screen(self,screen), "resources released")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("Mobile v5 Qihai controls", "Real viewport clicks at three aspect ratios; natural five-choice sampling, costs, targets, boosts, area attacks, mandatory death, save/load.", "run_mobile_v5_qihai_ui_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
