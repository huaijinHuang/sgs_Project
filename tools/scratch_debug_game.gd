extends SceneTree

const Fixture = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func _initialize() -> void:
	print("Debugging seed 935010 focal 1 new_easy vs baseline_normal...")
	var runner := Fixture.new_runner(935010, 5, 1, "new_easy", "baseline_normal")
	for i in range(15000):
		var tick: Dictionary = runner.tick()
		if not tick.get("ok", false):
			print("Tick error at ", i, ": ", tick)
			quit(1)
			return
		if tick.get("status") == "FINISHED":
			print("Finished at tick ", i, " turns=", runner.session.state.turn.turn_number, " winner=", runner.session.state.victory.to_dict())
			quit(0)
			return
		if runner.session.state.turn.turn_number >= 50:
			for f in runner.session.state.frames:
				var basename: String = f.get_script().resource_path.get_file().get_basename()
				if basename == "wuyong_frame":
					print("Turn 50 tick ", i, " wuyong op=", f.local.get("operation"), " seat=", f.source_seat_id, " done=", f.done, " cursor=", f.step_cursor)
			if i > 520:
				quit(1)
				return
		if i % 2000 == 0:
			var alive := 0
			for p in runner.session.state.players.values():
				if p.alive: alive += 1
			print("Tick ", i, " turn=", runner.session.state.turn.turn_number, " alive_count=", alive)
	print("Exceeded 15000 ticks!")
	quit(1)
