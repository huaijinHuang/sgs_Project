extends SceneTree
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Context = preload("res://tests/framework/test_context.gd")
var ctx := Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var output: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/SelectionSampling"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("random_five_candidates")
	for config in [[5, false], [8, false], [5, true], [8, true]]:
		var seats: int = config[0]
		var include_tests: bool = config[1]
		ctx.begin_test("sample five distinct heroes before showing selection; seats=%d; tests=%s" % [seats, include_tests])
		var model := Model.new()
		model.set_dev_heroes_enabled(include_tests, false)
		var seen := {}
		var combinations := {}
		for seed_value in range(20261014, 20261046):
			ctx.check(model.prepare(seed_value, seats, "normal"), "prepare")
			ctx.eq(model.candidates.size(), 5, "always five")
			ctx.eq(model.candidates, Pool.shuffled(seed_value, true, include_tests).slice(0, 5), "unbiased prefix of independent shuffled pool, no forced hero replacement")
			if not include_tests:
				ctx.check(model.opening.rows.all(func(hero: Dictionary): return hero.has("world_id") and hero.playable), "entire match pool excludes developer heroes")
			ctx.check(model.runner == null, "selection does not start match")
			var ids: Array = []
			for hero in model.candidates:
				ctx.check(not ids.has(hero.hero_id), "without replacement")
				ids.append(hero.hero_id)
				seen[hero.hero_id] = true
			combinations[str(ids)] = true
			var outside: Dictionary = Pool.all().filter(func(hero: Dictionary): return not ids.has(hero.hero_id))[0]
			ctx.check(not model.choose_hero(outside.hero_id), "cannot choose unsampled hero")
			ctx.check(model.choose_hero(ids[0]), "sampled hero selectable")
			ctx.check(model.prepare(seed_value, seats, "normal"), "repeat seed")
			ctx.eq(model.candidates.map(func(hero: Dictionary): return hero.hero_id), ids, "same seed reproducible")
			ctx.eq(model.selected_hero, "", "new preparation clears prior selection")
		ctx.check(combinations.size() > 1, "different seeds vary candidates")
		ctx.check(seen.size() > 5, "pool not restricted to fixed five")
		for hero in Pool.all(include_tests):
			ctx.check(seen.has(hero.hero_id), "every playable pool hero can be sampled: " + hero.hero_id)
		model.close()
		ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("随机五选一选将验证", "五人/八人，32种种子，抽样不重复、不强塞正式武将、候选外不可选", "run_selection_sampling_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
