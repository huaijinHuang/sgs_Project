## Development probe; retains every planned seed, never filters failures.
extends SceneTree
const Fixture = preload("res://tests/fixtures/f5_fixture.gd")
const Regression = preload("res://src/ai/sessions/headless_regression.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
func _initialize() -> void:
	var rows: Array = []
	var args := OS.get_cmdline_user_args()
	var seats := int(args[0]) if args.size() > 0 else 5
	var count := int(args[1]) if args.size() > 1 else 1
	for index in range(count):
		var seed_value := 500100 + index if seats == 5 else 800100 + index
		var runner: RefCounted = Fixture.new_runner(seed_value, seats)
		var start := Time.get_ticks_msec()
		var result := Regression.run_to_end(runner)
		result["seats"] = seats
		result["seed"] = seed_value
		result["elapsed_ms"] = Time.get_ticks_msec() - start
		print(JSON.stringify(result))
		rows.append(result)
		if not result.ok:
			if runner != null:
				runner.writer.seal(runner.session)
				Files.write_file("res://.local/F5/failed_%d.json" % seed_value, runner.export_record())
				var log_file := FileAccess.open("res://.local/F5/failed_%d_events.log" % seed_value, FileAccess.WRITE)
				log_file.store_string("\n".join(runner.session.journal.to_lines()))
				log_file.close()
				runner.close()
			quit(1)
			return
		if runner != null: runner.close()
	var file := FileAccess.open("res://.local/F5/discovery_%d.json" % seats, FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(rows, "\t"))
	file.close()
	quit(0)
