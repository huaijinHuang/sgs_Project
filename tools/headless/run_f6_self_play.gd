## Reproducible comparison; no significance claim, no failed-seed filtering.
extends SceneTree
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const Versions = preload("res://src/version_declaration.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var root := str(args[0]) if args.size() > 0 else "res://.local/F6/statistics"
	var count := int(args[1]) if args.size() > 1 else 2
	if count <= 0 or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root)) != OK:
		quit(1)
		return
	var rows: Array = []
	var failures := 0
	var cold_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var cold_resources := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var warmup := _warmup()
	if not warmup.ok:
		print("F6 warmup failed: " + str(warmup))
		quit(1)
		return
	var object_base := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var primed_resources := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var started := Time.get_ticks_usec()
	for seats in [5, 8]:
		for index in range(count):
			var seed_value := (650000 if seats == 5 else 950000) + index
			# One tier at all seats: throughput samples are separated by tier.
			for level in ["easy", "normal", "hard"]:
				var row := _game(root, seats, seed_value, level, {}, -1)
				rows.append(row)
				if not row.ok: failures += 1
			# Rotate focal seat; exact same seed/opponent policies within each pair.
			for focal_seat in range(1, seats + 1):
				for level in ["hard", "hash"]:
					var row := _game(root, seats, seed_value, "hash", {focal_seat: level}, focal_seat)
					row["focal_policy"] = level
					rows.append(row)
					if not row.ok: failures += 1
	var output := {"schema": "f6-self-play-1", "content": "F5 test-only no-skill heroes, original160 cards, ordinary shuffled opening",
		"date": str(args[2]) if args.size() > 2 else "UNSPECIFIED; consult process execution evidence", "engine": Engine.get_version_info()["string"],
		"rule_architecture": Versions.ARCHITECTURE_VERSION, "ai_architecture": Versions.AI_ARCHITECTURE_VERSION, "policy_version": "2", "record_mode": "f5-record-1",
		"delay_ms": 0, "seed_count_per_size": count, "planned_games": count * 32,
		"completed_rows": rows.size(), "failures": failures, "process_id": OS.get_process_id(),
		"full_batch_elapsed_us": Time.get_ticks_usec() - started,
		"warmup": warmup, "cold_objects": cold_objects, "primed_objects": object_base,
		"cold_resources": cold_resources, "primed_resources": primed_resources,
		"objects_delta": int(Performance.get_monitor(Performance.OBJECT_COUNT)) - object_base,
		"comparison_baseline": "hash-visible:2 deterministic SHA256 ranking; NOT verified uniform random AI",
		"sampling_limit": "focal seats within seed are correlated; exploratory descriptive statistics, no S3 significance claim", "games": rows}
	var file := FileAccess.open(root + "/results.json", FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(output, "\t"))
	file.close()
	print("F6 self play planned=%d actual=%d failures=%d objects_delta=%d elapsed_us=%d" % [output.planned_games, rows.size(), failures, output.objects_delta, output.full_batch_elapsed_us])
	quit(0 if failures == 0 and rows.size() == output.planned_games and output.objects_delta == 0 else 1)

func _warmup() -> Dictionary:
	# Explicit ordinary game, kept separately; establishes dynamic resource-cache baseline.
	var runner: RefCounted = Fixture.new_runner(640000, 5, "normal")
	var result := Lab.run(runner)
	if runner != null: runner.close()
	return result

func _game(root: String, seats: int, seed_value: int, level: String, overrides: Dictionary, focal_seat: int) -> Dictionary:
	var started := Time.get_ticks_usec()
	var memory_before := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var runner: RefCounted = Fixture.new_runner(seed_value, seats, level, overrides)
	var setup_us := Time.get_ticks_usec() - started
	var row := Lab.run(runner)
	row["setup_us"] = setup_us
	row["pre_session_static_bytes"] = memory_before
	if row.ok: row["session_static_peak_delta_bytes"] = int(row.memory_static_peak_bytes) - memory_before
	row["level"] = level
	row["seed"] = seed_value
	row["seats"] = seats
	row["focal_seat"] = focal_seat
	if runner != null:
		row["illegal_inputs"] = runner.diagnostics.size()
		if not row.ok or not runner.diagnostics.is_empty():
			row["ok"] = false
			Files.write_file("%s/failed_%d_%d_%d_%s.json" % [root, seats, seed_value, focal_seat, str(overrides.get(focal_seat, level))], runner.export_record())
		runner.close()
	row["total_game_us"] = Time.get_ticks_usec() - started
	print("F6 sample seats=%d seed=%d level=%s focal=%d override=%s ok=%s us=%d" % [seats, seed_value, level, focal_seat, str(overrides.get(focal_seat, "")), str(row.ok), row.total_game_us])
	return row
