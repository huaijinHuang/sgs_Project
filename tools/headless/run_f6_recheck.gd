## Final source check: rerun both failed fixed seeds completely, replay all other final-policy traces.
extends "res://tools/headless/run_f4b_tests.gd"
const AI = preload("res://tests/unit/test_f6_ai.gd")
const Harvest = preload("res://tests/unit/test_f6_harvest_short_deck.gd")
const Games = preload("res://tests/unit/test_f6_full_games.gd")
const Fixes := [preload("res://tests/unit/test_f5_integration_fixes.gd")]
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func _initialize() -> void:
	var ctx: RefCounted = TestContextScript.new()
	var args := OS.get_cmdline_user_args()
	var root := str(args[1]) if args.size() > 1 else "res://.local/F6/verified_games"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root)) != OK:
		quit(1)
		return
	_run_suites(ctx, F1_SUITES, "F1")
	_run_suites(ctx, F2_SUITES, "F2")
	_run_suites(ctx, F3_SUITES, "F3")
	_run_suites(ctx, F4A_SUITES, "F4-A")
	_run_suites(ctx, F4B_SUITES, "F4-B")
	_run_suites(ctx, Fixes, "F5 fixes")
	AI.new().run(ctx)
	Harvest.new().run(ctx)
	var repaired := ["5:hard:600100", "8:normal:900101"]
	var games := Games.new()
	games.output_root = root
	games.only_games = repaired
	games.run(ctx)
	ctx.begin_suite("test_f6_final_trace_recheck")
	var rows: Array = []
	for seats in [5, 8]:
		for level in ["easy", "normal", "hard"]:
			for index in range(4):
				var seed_value := (600100 if seats == 5 else 900100) + index
				var key := "%d:%s:%d" % [seats, level, seed_value]
				var stem := "%d_%s_%d" % [seats, level, seed_value]
				ctx.begin_test("final source file replay " + key)
				var source := "%s/%s_record.json" % [root if repaired.has(key) else "res://.local/F6/release_games", stem]
				var replay := Replay.replay_file(source)
				ctx.check(replay.ok, "all recorded operations and terminal digests " + str(replay.get("error", "")))
				if replay.ok:
					var data := Files.read_file(source)
					ctx.eq(Full.summaries(replay.session), data.value.final, "terminal three summaries")
					ctx.eq(replay.ai_calls, 0, "AI not recomputed")
					rows.append({"key": key, "source": source, "summaries": data.value.final, "repaired_full_cycle": repaired.has(key)})
					if not repaired.has(key):
						ctx.check(DirAccess.copy_absolute(ProjectSettings.globalize_path(source), ProjectSettings.globalize_path(root + "/" + stem + "_record.json")) == OK, "successful original trace copied exactly")
						ctx.check(DirAccess.copy_absolute(ProjectSettings.globalize_path("res://.local/F6/release_games/" + stem + "_save.json"), ProjectSettings.globalize_path(root + "/" + stem + "_save.json")) == OK, "original wait snapshot copied")
						replay.session.close()
				ctx.end_test()
	var index_file := FileAccess.open(root + "/trace_index.json", FileAccess.WRITE)
	if index_file == null: ctx.record_harness_failure("evidence", "trace index open failed")
	else:
		index_file.store_string(JSON.stringify(rows, "\t"))
		index_file.close()
	for pair in [["test_f6_ai", 19], ["test_f6_harvest_short_deck", 4], ["test_f6_full_games", 4], ["test_f6_final_trace_recheck", 24]]:
		if ctx.finished_case_count(pair[0]) != pair[1] or ctx.open_case_count(pair[0]) != 0: ctx.record_harness_failure(pair[0], "required case count")
	var file := FileAccess.open(resolve_evidence_path("res://.local/F6/verified_tests.md"), FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "open failed")
	else:
		file.store_string(ctx.to_markdown("F6 最终源码复验：五谷短堆修复、两原失败种子完整闭环、全部24文件回放", "A v1.10 / rule B v1.3.5 plus existing harvest contract repair / AI B v1.3.6 / policy:2", "run_f6_recheck.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
