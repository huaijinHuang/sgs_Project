extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const Replay = preload("res://src/ai/controllers/random_replay_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or FileAccess.file_exists(args[1]):
		quit(1)
		return
	var ctx := Context.new()
	var exact: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0] + "/rng_exact_index.json"))
	ctx.begin_suite("test_f6_random_experiment_traces")
	for stage in ["pilot", "validation"]:
		var source_text := FileAccess.get_file_as_string(args[0] + "/" + stage + "/results.json")
		if exact.stages[stage].source_sha256 != source_text.sha256_text():
			ctx.record_harness_failure("evidence", "exact RNG index source mismatch")
			continue
		var data: Dictionary = JSON.parse_string(source_text)
		for row in data.games:
			if not row.has("trace_path"): continue
			ctx.begin_test("%s %d:%d:%s" % [stage, row.seats, row.seed, row.focal_policy])
			var replay := Replay.replay_file(row.trace_path)
			ctx.check(replay.ok, "actual sample trace file replay " + str(replay.get("error", "")))
			if replay.ok:
				ctx.eq(Full.summaries(replay.session), row.summaries, "three summaries match experiment row")
				var key := "%d:%d:%d:%s" % [row.seats, row.seed, row.focal_seat, row.focal_policy]
				var expected: Dictionary = exact.stages[stage].games[key]
				expected = {"seed": int(expected.seed), "calls": int(expected.calls), "state_decimal": expected.state_decimal}
				var actual: Dictionary = replay.session.rng.snapshot()
				ctx.eq({"seed": actual.seed, "calls": actual.calls, "state_decimal": str(actual.state)}, expected, "exact RNG state/count match")
				ctx.eq(replay.ai_calls, 0, "zero AI execution")
				replay.session.close()
			ctx.end_test()
	if ctx.finished_case_count("test_f6_random_experiment_traces") != 40: ctx.record_harness_failure("test_f6_random_experiment_traces", "40 preregistered focal-seat-1 traces required")
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "open failed")
	else:
		file.store_string(ctx.to_markdown("F6 random pilot and validation real file trace recheck", "B v1.3.8 / f6-random-record-1 / uniform-visible:1", "run_f6_random_trace_recheck.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
