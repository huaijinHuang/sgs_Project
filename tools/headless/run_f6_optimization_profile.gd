## Fixed ordinary openings, strict invariants and terminal hashes; diagnostic script only.
extends SceneTree
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or FileAccess.file_exists(args[0]):
		push_error("Specify a new results path")
		quit(1)
		return
	var runner: RefCounted = Fixture.new_runner(640000, 5, "normal")
	var warmup := Lab.run(runner)
	runner.close()
	if not warmup.ok:
		push_error("Warmup failed: " + str(warmup))
		quit(1)
		return
	var baseline_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var rows: Array = []
	var failures := 0
	for seats in [5, 8]:
		for level in ["easy", "normal", "hard"]:
			var seed_value := 650000 if seats == 5 else 950000
			var started := Time.get_ticks_usec()
			runner = Fixture.new_runner(seed_value, seats, level)
			runner.profiling_enabled = args.size() > 1 and args[1] == "stages"
			var setup_us := Time.get_ticks_usec() - started
			var result := Lab.run(runner)
			result["setup_us"] = setup_us
			result["level"] = level
			result["illegal_inputs"] = runner.diagnostics.size()
			runner.close()
			result["total_game_us"] = Time.get_ticks_usec() - started
			rows.append(result)
			if not result.ok or result.illegal_inputs != 0: failures += 1
			print("F6 profile seats=%d level=%s seed=%d us=%d" % [seats, level, seed_value, result.total_game_us])
	var delta := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - baseline_objects
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"schema": "f6-optimization-profile-1", "warmup": warmup,
		"games": rows, "failures": failures, "object_delta": delta,
		"timing_scope": "setup plus strict per-tick checks, terminal record seal and hashes, close", "engine": Engine.get_version_info()["string"]}, "\t"))
	file.close()
	quit(0 if failures == 0 and delta == 0 else 1)
