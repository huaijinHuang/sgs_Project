extends SceneTree
const Fixture = preload("res://tests/fixtures/f5_fixture.gd")
const Regression = preload("res://src/ai/sessions/headless_regression.gd")
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
func _initialize() -> void:
	var rows: Array = []
	var valid := true
	for pair in [[5,500106],[8,800111],[8,800114]]:
		var first: RefCounted = Fixture.new_runner(pair[1],pair[0])
		var second: RefCounted = Fixture.new_runner(pair[1],pair[0])
		var a := Regression.run_to_end(first)
		var b := Regression.run_to_end(second)
		var prefix := "res://.local/F5/order_%d_%d" % pair
		var saved: Dictionary = first.save_record(prefix + "_record.json")
		var replay := Replay.replay_file(prefix + "_record.json")
		var okay: bool = a.ok and b.ok and a.summaries == b.summaries and first.session.journal.to_lines() == second.session.journal.to_lines() and saved.ok and replay.ok
		if replay.ok:
			okay = okay and Full.summaries(replay.session) == a.summaries and replay.session.journal.to_lines() == first.session.journal.to_lines()
			replay.session.close()
		Files.write_file(prefix + "_terminal.json",Full.export_session(first.session))
		a["seats"] = pair[0]
		a["seed"] = pair[1]
		a["repeat_and_disk_replay"] = okay
		print("MIGRATION " + JSON.stringify(a))
		rows.append(a)
		valid = valid and okay
		first.close()
		second.close()
	Files.write_file("res://.local/F5/order_migration_results.json",{"games":rows})
	print("MIGRATION VALID=" + str(valid))
	quit(0 if valid else 1)
