extends "res://tools/headless/run_honglian_tests.gd"

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/Honglian/Matches"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("honglian_complete_games")
	for seats in [5, 8]:
		for level in ["normal", "hard"]: _complete_game(seats, level)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("红莲魔尊完整对局验证", "正式开局，普通/困难、5/8人，逐席AI，独立存档恢复后继续至终局", "run_honglian_match_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _complete_game(seats: int, level: String) -> void:
	ctx.begin_test("Honglian full game %d %s" % [seats, level])
	var seed_value := 202610250 + seats + (20 if level == "hard" else 0)
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(seed_value, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 2, "hero_id": "honglian_mozun"}]}), "formal setup " + session.setup_error)
	var ais := {}
	for seat in session.state.seat_id_list():
		var ai := AI.new()
		ai.configure(level)
		ais[seat] = ai
	var inputs := 0
	var reloaded := false
	for _i in range(4000):
		var advanced: RefCounted = session.advance()
		if advanced.status == &"ERROR": ctx.check(false, "advance " + advanced.message); break
		if session.kernel.is_finished_session(): break
		if session.state.pending_request == null: continue
		if not reloaded and inputs >= 35:
			var snapshot := Full.export_session(session)
			var restored := Full.restore(snapshot)
			ctx.check(restored.ok, "independent middle-game load " + str(restored.get("error", "")))
			if not restored.ok: break
			ctx.eq(Full.summaries(restored.session), Full.summaries(session), "middle-game exact state")
			session.close()
			session = restored.session
			reloaded = true
		var seat: int = session.state.pending_request.seat_id
		var view := Observe.build(session.kernel, seat)
		var chosen: Dictionary = ais[seat].choose(view, view.pending_request)
		ctx.check(chosen.ok, "legal AI choice")
		if not chosen.ok: break
		var accepted: RefCounted = session.submit_decision(seat, Codec.encode(view.pending_request, chosen.payload))
		ctx.check(accepted.accepted, "accepted " + str(chosen.payload) + accepted.message)
		if not accepted.accepted: break
		inputs += 1
	ctx.check(session.kernel.finished, "reached final victory within input budget")
	ctx.check(reloaded or inputs < 35, "midgame restore exercised if game long enough")
	_snapshot(session)
	var summary := {"seed": seed_value, "seats": seats, "difficulty": level, "inputs": inputs, "turns": session.state.turn.turn_number, "round": session.state.story_runtime.get("round", 0), "finished": session.kernel.finished, "reloaded": reloaded, "fortune": session.store.player(2).hero_runtime.fortune, "victory": session.state.victory.to_dict() if session.state.victory != null else {}}
	print("HONGLIAN_FULL_GAME ", JSON.stringify(summary))
	var file := FileAccess.open(output + "/%d_%s.json" % [seats, level], FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "  "))
	session.close()
	ctx.end_test()
