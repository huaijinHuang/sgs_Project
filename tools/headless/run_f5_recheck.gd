## Final-source verification after tightening recast validation.
## Re-run all previous suites, focused fixes, and every persisted whole-game input trace.
extends "res://tools/headless/run_f4b_tests.gd"
const Fixes := [preload("res://tests/unit/test_f5_integration_fixes.gd")]
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Regression = preload("res://src/ai/sessions/headless_regression.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func _initialize() -> void:
	var ctx: RefCounted = TestContextScript.new()
	_run_suites(ctx, F1_SUITES, "F1")
	_run_suites(ctx, F2_SUITES, "F2")
	_run_suites(ctx, F3_SUITES, "F3")
	_run_suites(ctx, F4A_SUITES, "F4-A")
	_run_suites(ctx, F4B_SUITES, "F4-B")
	_run_suites(ctx, Fixes, "F5 final fixes")
	ctx.begin_suite("test_f5_final_trace_recheck")
	var baselines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/f5_terminal_baselines.json"))
	for seats in [5, 8]:
		for index in range(20):
			var seed_value := (500100 if seats == 5 else 800100) + index
			ctx.begin_test("final source replay %d:%d" % [seats, seed_value])
			var replay := Replay.replay_file("res://.local/F5/final/%d_%d_record.json" % [seats, seed_value])
			ctx.check(replay.ok, "actual persisted trace accepted: " + str(replay.get("error", "")))
			if replay.ok:
				ctx.eq(Full.summaries(replay.session), baselines.games["%d:%d" % [seats, seed_value]].summaries, "final source terminal baseline unchanged")
				ctx.eq(Regression.check_state(replay.session), "", "all terminal invariants")
				replay.session.close()
			ctx.end_test()
	var file := FileAccess.open(resolve_evidence_path("res://.local/F5/recheck_tests.md"), FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "recheck evidence open failed")
	else:
		file.store_string(ctx.to_markdown("F5 最终源码定向复验：重铸终验＋全部40整局文件回放", "A v1.10 / B v1.3.5 / G v1.26", "run_f5_recheck.gd"))
		file.flush()
		if file.get_error() != OK: ctx.record_harness_failure("evidence", "recheck evidence write failed")
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	print("结论：%s" % ("全部通过" if ctx.all_passed() else "存在失败"))
	quit(0 if ctx.all_passed() else 1)
