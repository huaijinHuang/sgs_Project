## F5 standalone outer entry. Reuses previous suite definitions and harness guards.
extends "res://tools/headless/run_f4b_tests.gd"
const F5 = preload("res://tests/unit/test_f5_full_games.gd")
const F5_FIXES := [preload("res://tests/unit/test_f5_integration_fixes.gd")]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var output_root := String(args[1]) if args.size() > 1 else "res://.local/F5/final"
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_root))
	if error != OK:
		push_error("F5 evidence directory failed: %d" % error)
		quit(1)
		return
	print("F5 5 then 8 seats; test-only heroes; AUTH-F5-001 GPT/Codex implementation")
	print("Engine=%s architecture=%s gaps=%s protocol=%s content=%s" % [Engine.get_version_info()["string"], VersionDeclaration.ARCHITECTURE_VERSION, VersionDeclaration.SPEC_GAP_VERSION, VersionDeclaration.PROTOCOL_VERSION, VersionDeclaration.CONTENT_VERSION])
	var ctx: RefCounted = TestContextScript.new()
	_run_suites(ctx, F1_SUITES, "F1")
	_run_suites(ctx, F2_SUITES, "F2")
	_run_suites(ctx, F3_SUITES, "F3")
	_run_suites(ctx, F4A_SUITES, "F4-A")
	_run_suites(ctx, F4B_SUITES, "F4-B")
	_run_suites(ctx, F5_FIXES, "F5 integration fixes")
	var suite := F5.new()
	suite.output_root = output_root
	suite.run(ctx)
	if ctx.open_case_count("test_f5_full_games") != 0 or ctx.finished_case_count("test_f5_full_games") < 43:
		ctx.record_harness_failure("test_f5_full_games", "F5 incomplete: requires guards, baseline, 40 planned seeds and evidence")
	var evidence := resolve_evidence_path("res://.local/F5/final_tests.md")
	var file := FileAccess.open(evidence, FileAccess.WRITE)
	if file == null:
		ctx.record_harness_failure("evidence", "cannot open evidence")
	else:
		file.store_string(ctx.to_markdown("F5 整局与全部既有回归：GPT/Codex自验", "A v1.10 / B v1.3.5 / G v1.26 / P-009 v1.0 / baseline-visible:1", "run_f5_tests.gd -- <evidence> <per-game directory>"))
		file.flush()
		if file.get_error() != OK: ctx.record_harness_failure("evidence", "evidence write failed")
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	print("结论：%s" % ("全部通过" if ctx.all_passed() else "存在失败"))
	quit(0 if ctx.all_passed() else 1)
