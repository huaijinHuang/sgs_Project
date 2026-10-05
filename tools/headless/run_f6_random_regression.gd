extends "res://tools/headless/run_f4b_tests.gd"
const Fixes := [preload("res://tests/unit/test_f5_integration_fixes.gd")]
const AI = preload("res://tests/unit/test_f6_ai.gd")
const Harvest = preload("res://tests/unit/test_f6_harvest_short_deck.gd")
const Optimization = preload("res://tests/unit/test_f6_serialization_optimization.gd")
const Uniform = preload("res://tests/unit/test_f6_uniform_ai.gd")
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or FileAccess.file_exists(args[0] + "/tests.md"):
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0])) != OK:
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
	var uniform := Uniform.new()
	uniform.root = args[0]
	uniform.run(ctx)
	var f5: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/f5_terminal_baselines.json"))
	ctx.begin_suite("test_f5_final_trace_recheck")
	for seats in [5, 8]:
		for index in range(20):
			var seed_value := (500100 if seats == 5 else 800100) + index
			ctx.begin_test("frozen F5 trace %d:%d" % [seats, seed_value])
			var replay := Replay.replay_file("res://.local/F5/final/%d_%d_record.json" % [seats, seed_value])
			ctx.check(replay.ok, "old schema file accepted")
			if replay.ok:
				ctx.eq(Full.summaries(replay.session), f5.games["%d:%d" % [seats, seed_value]].summaries, "old baseline unchanged")
				replay.session.close()
			ctx.end_test()
	var f6: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.local/F6Opt/games/results.json"))
	ctx.begin_suite("test_f6_compatibility_trace")
	for row in f6:
		ctx.begin_test("frozen F6 trace %d:%s:%d" % [row.seats, row.difficulty, row.seed])
		var path := "res://.local/F6Opt/games/%d_%s_%d_record.json" % [row.seats, row.difficulty, row.seed]
		var replay := Replay.replay_file(path)
		ctx.check(replay.ok, "difficulty:2 old file accepted")
		if replay.ok:
			ctx.eq(Full.summaries(replay.session), row.summaries, "all old summaries unchanged")
			ctx.eq(replay.ai_calls, 0, "old replay AI calls zero")
			replay.session.close()
		ctx.end_test()
	for pair in [["test_f6_ai", 19], ["test_f6_harvest_short_deck", 4], ["test_f6_serialization_optimization", 3], ["test_f6_uniform_ai", 7], ["test_f5_final_trace_recheck", 40], ["test_f6_compatibility_trace", 24]]:
		if ctx.finished_case_count(pair[0]) != pair[1] or ctx.open_case_count(pair[0]) != 0: ctx.record_harness_failure(pair[0], "required complete cases")
	var file := FileAccess.open(args[0] + "/tests.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "open failed")
	else:
		file.store_string(ctx.to_markdown("F6 random baseline regression with old F5/F6 files", "A v1.10 / B v1.3.8 / old policy and rule baselines unchanged", "run_f6_random_regression.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
