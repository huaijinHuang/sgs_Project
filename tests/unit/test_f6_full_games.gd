extends RefCounted
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
var output_root: String = "res://.local/F6/games"
var only_games: Array = []

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f6_full_games")
	ctx.begin_test("self play limits and enabled display delay fail explicitly")
	var guard: RefCounted = Fixture.new_runner(62000, 5)
	ctx.check(not Lab.run(guard, 0).ok, "budget failure")
	guard.registry.controllers[1].think_delay_ms = 1
	ctx.check(not Lab.run(guard).ok, "delay must be disabled")
	guard.close()
	ctx.end_test()
	var rows: Array = []
	var objects_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for seats in [5, 8]:
		for level in ["easy", "normal", "hard"]:
			for index in range(4):
				var seed_value := (600100 if seats == 5 else 900100) + index
				if not only_games.is_empty() and not only_games.has("%d:%s:%d" % [seats, level, seed_value]): continue
				ctx.begin_test("F6 %d %s %d repeat file replay saved continuation" % [seats, level, seed_value])
				var stem := "%s/%d_%s_%d" % [output_root, seats, level, seed_value]
				var runner: RefCounted = Fixture.new_runner(seed_value, seats, level)
				ctx.check(runner != null, "ordinary opening")
				if runner == null:
					ctx.end_test()
					continue
				ctx.check(runner.tick().ok, "first accepted request")
				var boundary: RefCounted = runner.session.advance()
				runner.writer.note_advance(runner.session, -1, String(boundary.status))
				ctx.eq(String(boundary.status), "NEED_INPUT", "real pending boundary")
				ctx.check(runner.save_file(stem + "_save.json").ok, "save persisted")
				var result := Lab.run(runner)
				result["difficulty"] = level
				rows.append(result)
				ctx.check(result.ok, "complete game " + str(result.get("error", "")))
				ctx.eq(runner.diagnostics, [], "all submitted decisions legal")
				ctx.check(runner.save_record(stem + "_record.json").ok, "trace persisted")
				if result.ok:
					var original_lines: Array = Array(runner.session.journal.to_lines())
					var controllers: Dictionary = runner.registry.snapshot()
					var repeated: RefCounted = Fixture.new_runner(seed_value, seats, level)
					var repeat_result := Lab.run(repeated)
					ctx.check(repeat_result.ok, "same seed completed")
					ctx.eq(repeat_result.get("summaries", {}), result.summaries, "repeat summaries")
					ctx.eq(Array(repeated.session.journal.to_lines()), original_lines, "repeat all event lines")
					ctx.eq(repeated.registry.snapshot(), controllers, "repeat beliefs and cursor")
					repeated.close()
					var resumed := Runner.new()
					resumed.writer = Compact.new()
					ctx.check(resumed.load_file(stem + "_save.json").ok, "file load")
					var continued := Lab.run(resumed)
					ctx.check(continued.ok, "continued completed")
					ctx.eq(continued.get("summaries", {}), result.summaries, "continued summaries")
					ctx.eq(Array(resumed.session.journal.to_lines()), original_lines, "continued all event lines")
					ctx.eq(resumed.registry.snapshot(), controllers, "continued all strategy state")
					resumed.close()
					var replay := Replay.replay_file(stem + "_record.json")
					ctx.check(replay.ok, "actual file replay " + str(replay.get("error", "")))
					if replay.ok:
						ctx.eq(Full.summaries(replay.session), result.summaries, "replay summaries")
						ctx.eq(Array(replay.session.journal.to_lines()), original_lines, "replay all event lines")
						ctx.eq(replay.ai_calls, 0, "replay does not execute AI")
						replay.session.close()
				runner.close()
				print("F6 game complete seats=%d level=%s seed=%d ok=%s" % [seats, level, seed_value, str(result.ok)])
				ctx.end_test()
	ctx.begin_test("closed game object trend and complete evidence index")
	ctx.eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects_before, 0, "object delta after 24 game cycles")
	ctx.eq(rows.size(), 24 if only_games.is_empty() else only_games.size(), "all planned games retained")
	var file := FileAccess.open(output_root + "/results.json", FileAccess.WRITE)
	ctx.check(file != null, "result evidence open")
	if file != null:
		file.store_string(JSON.stringify(rows, "\t"))
		file.close()
	ctx.end_test()
