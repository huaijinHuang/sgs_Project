extends "res://tools/headless/run_f4b_tests.gd"
const Optimization = preload("res://tests/unit/test_f6_serialization_optimization.gd")
const AI = preload("res://tests/unit/test_f6_ai.gd")
const Harvest = preload("res://tests/unit/test_f6_harvest_short_deck.gd")
const Games = preload("res://tests/unit/test_f6_full_games.gd")
const Fixes := [preload("res://tests/unit/test_f5_integration_fixes.gd")]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or FileAccess.file_exists(args[0]):
		push_error("Specify new test evidence and games paths")
		quit(1)
		return
	var ctx: RefCounted = TestContextScript.new()
	_run_suites(ctx, F1_SUITES, "F1")
	_run_suites(ctx, F2_SUITES, "F2")
	_run_suites(ctx, F3_SUITES, "F3")
	_run_suites(ctx, F4A_SUITES, "F4-A")
	_run_suites(ctx, F4B_SUITES, "F4-B")
	_run_suites(ctx, Fixes, "F5 fixes")
	AI.new().run(ctx)
	Harvest.new().run(ctx)
	Optimization.new().run(ctx)
	var games := Games.new()
	games.output_root = args[1]
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[1])) != OK:
		ctx.record_harness_failure("evidence", "games directory creation failed")
	else: games.run(ctx)
	for pair in [["test_f6_ai", 19], ["test_f6_harvest_short_deck", 4], ["test_f6_full_games", 26], ["test_f6_serialization_optimization", 3]]:
		if ctx.finished_case_count(pair[0]) != pair[1] or ctx.open_case_count(pair[0]) != 0: ctx.record_harness_failure(pair[0], "required complete cases")
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "open failed")
	else:
		file.store_string(ctx.to_markdown("F6 B v1.3.7 serialization optimization and 24 full four-path games", "A v1.10 / rule B v1.3.5 / outer B v1.3.7 / policies :2 unchanged", "run_f6_optimization_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
