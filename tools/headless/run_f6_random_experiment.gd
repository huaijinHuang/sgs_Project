## Predeclared pilot and disjoint validation. All rows, including failures, retained.
extends SceneTree
const Fixture = preload("res://tests/fixtures/f6_random_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or args[1] not in ["pilot", "validation"] or FileAccess.file_exists(args[0] + "/results.json"):
		push_error("New output root, stage and frozen ASCII plan required")
		quit(1)
		return
	var plan_text := FileAccess.get_file_as_string(args[2])
	var plan: Variant = JSON.parse_string(plan_text)
	if not plan is Dictionary or plan.get("schema") != "f6-random-experiment-plan-1" or not plan.get(args[1]) is Dictionary:
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0])) != OK:
		quit(1)
		return
	var warmup_runner: RefCounted = Fixture.new_runner(669900, 5, 1, "hard")
	var warmup := Lab.run(warmup_runner)
	if warmup_runner != null: warmup_runner.close()
	if not warmup.ok:
		print("Warmup failed " + str(warmup))
		quit(1)
		return
	var object_base := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var started := Time.get_ticks_usec()
	var result := {"schema": "f6-random-experiment-results-1", "stage": args[1], "plan_sha256": plan_text.sha256_text(),
		"plan": plan, "engine": Engine.get_version_info()["string"], "content": plan.content, "games": [],
		"failures": 0, "illegal_inputs": 0, "objects_delta": 0, "planned_games": int(plan[args[1] + "_games"]),
		"warmup": warmup, "started_date": "2026-10-03 America/New_York", "process_id": OS.get_process_id()}
	for seats in [5, 8]:
		for seed_value in plan[args[1]][str(seats)]:
			for focal in range(1, seats + 1):
				for policy in ["hard", "uniform"]:
					var row := _game(args[0], int(seed_value), seats, focal, policy, int(plan.max_ticks_per_game))
					result.games.append(row)
					if not row.ok: result.failures += 1
					result.illegal_inputs += row.illegal_inputs
					result["elapsed_us"] = Time.get_ticks_usec() - started
					result.objects_delta = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - object_base
					if not _save(args[0] + "/results.json", result):
						quit(1)
						return
	print("Random experiment stage=%s planned=%d actual=%d failures=%d illegal=%d delta=%d us=%d" % [args[1], result.planned_games, result.games.size(), result.failures, result.illegal_inputs, result.objects_delta, result.elapsed_us])
	quit(0 if result.failures == 0 and result.illegal_inputs == 0 and result.games.size() == result.planned_games and result.objects_delta == 0 else 1)

func _game(root: String, seed_value: int, seats: int, focal: int, policy: String, limit: int) -> Dictionary:
	var started := Time.get_ticks_usec()
	var runner: RefCounted = Fixture.new_runner(seed_value, seats, focal, policy)
	var setup_us := Time.get_ticks_usec() - started
	var row := Lab.run(runner, limit)
	row["seed"] = seed_value
	row["seats"] = seats
	row["focal_seat"] = focal
	row["focal_policy"] = policy
	row["setup_us"] = setup_us
	row["illegal_inputs"] = runner.diagnostics.size() if runner != null else 0
	if runner != null:
		row["final_rng"] = runner.session.rng.snapshot()
		# Plain JSON readers in Godot use doubles. Future runs carry state as decimal text.
		row.final_rng["state_decimal"] = str(row.final_rng.state)
		row.final_rng.erase("state")
		# Every failure and the preregistered focal-seat-1 samples keep real traces.
		if not row.ok or row.illegal_inputs != 0 or focal == 1:
			var path := "%s/%d_%d_%d_%s_record.json" % [root, seats, seed_value, focal, policy]
			var saved: Dictionary = runner.save_record(path)
			row["trace_path"] = path
			if not saved.ok:
				row["ok"] = false
				row["error"] = "TRACE_WRITE_FAILED"
		if row.illegal_inputs != 0: row["ok"] = false
		runner.close()
	row["total_game_us"] = Time.get_ticks_usec() - started
	print("Random sample seats=%d seed=%d focal=%d policy=%s ok=%s us=%d" % [seats, seed_value, focal, policy, str(row.ok), row.total_game_us])
	return row

func _save(path: String, result: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	return true
