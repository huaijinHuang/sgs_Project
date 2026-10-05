extends "res://tools/headless/run_f4b_tests.gd"
const F6 = preload("res://tests/unit/test_f6_ai.gd")
const Games = preload("res://tests/unit/test_f6_full_games.gd")
const Fixes := [preload("res://tests/unit/test_f5_integration_fixes.gd")]
const Harvest = preload("res://tests/unit/test_f6_harvest_short_deck.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var root := str(args[1]) if args.size() > 1 else "res://.local/F6/games"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root)) != OK:
		quit(1)
		return
	var ctx: RefCounted = TestContextScript.new()
	if args.size() < 3 or args[2] != "focused":
		_run_suites(ctx, F1_SUITES, "F1")
		_run_suites(ctx, F2_SUITES, "F2")
		_run_suites(ctx, F3_SUITES, "F3")
		_run_suites(ctx, F4A_SUITES, "F4-A")
		_run_suites(ctx, F4B_SUITES, "F4-B")
		_run_suites(ctx, Fixes, "F5 fixes")
	F6.new().run(ctx)
	Harvest.new().run(ctx)
	var games := Games.new()
	games.output_root = root
	games.run(ctx)
	for name in ["test_f6_ai", "test_f6_full_games"]:
		var expected := 19 if name == "test_f6_ai" else 26
		if ctx.finished_case_count(name) != expected or ctx.open_case_count(name) != 0: ctx.record_harness_failure(name, "expected %d complete cases" % expected)
	var file := FileAccess.open(resolve_evidence_path("res://.local/F6/all_tests.md"), FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "open failed")
	else:
		file.store_string(ctx.to_markdown("F6 三档AI与既有回归 GPT/Codex自验", "A v1.10 / rule B v1.3.5 / outer AI B v1.3.6 / f6-ai-1", "run_f6_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
