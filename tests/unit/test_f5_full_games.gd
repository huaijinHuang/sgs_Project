## A v1.10 Appendix E R-01..05 / B v1.3.5; fixed seeds, no seed filtering.
extends RefCounted
const Fixture = preload("res://tests/fixtures/f5_fixture.gd")
const Regression = preload("res://src/ai/sessions/headless_regression.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const BASELINES := "res://tests/fixtures/f5_terminal_baselines.json"
var output_root: String = "res://.local/F5/final"
var rows: Array = []

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f5_full_games")
	var baseline_file := FileAccess.open(BASELINES, FileAccess.READ)
	ctx.begin_test("F5 frozen terminal baseline schema and all 40 fixed seeds")
	ctx.check(baseline_file != null, "frozen baseline exists")
	if baseline_file == null:
		ctx.end_test()
		return
	var baselines: Variant = JSON.parse_string(baseline_file.get_as_text())
	baseline_file.close()
	ctx.check(baselines is Dictionary and baselines.get("schema") == "f5-baselines-1" and baselines.get("policy") == "baseline-visible:1", "baseline schema and policy")
	ctx.end_test()
	if not baselines is Dictionary: return
	_test_guards(ctx)
	var object_baseline := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var memory_baseline := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	for seats in [5, 8]:
		for index in range(20):
			var seed_value := (500100 if seats == 5 else 800100) + index
			var key := "%d:%d" % [seats, seed_value]
			var row := _game(ctx, seats, seed_value, baselines.get("games", {}).get(key, {}))
			rows.append(row)
			print("F5 lifecycle game=%d objects_delta=%d static_bytes=%d" % [rows.size(), int(Performance.get_monitor(Performance.OBJECT_COUNT)) - object_baseline, int(Performance.get_monitor(Performance.MEMORY_STATIC))])
			print("F5 result " + JSON.stringify(row))
			if not row.get("ok", false): return
		print("F5 seats=%d all 20 seeds verified" % seats)
	ctx.begin_test("F5 per-game machine-readable evidence persists")
	ctx.check(Files.write_file(output_root + "/results.json", {"schema": "f5-results-1", "games": rows}).ok, "all 40 results saved")
	ctx.eq(rows.size(), 40, "5 and 8 seats each exactly 20")
	ctx.eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)), object_baseline, "40 create/load/repeat/replay/close cycles object count stable")
	print("F5 static baseline=%d final=%d" % [memory_baseline, int(Performance.get_monitor(Performance.MEMORY_STATIC))])
	ctx.end_test()

func _game(ctx: RefCounted, seats: int, seed_value: int, baseline: Dictionary) -> Dictionary:
	ctx.begin_test("F5 %d seats seed %d R-01..05" % [seats, seed_value])
	var started := Time.get_ticks_msec()
	var runner: RefCounted = Fixture.new_runner(seed_value, seats)
	ctx.check(runner != null, "ordinary test opening created")
	if runner == null:
		ctx.end_test()
		return {"ok": false, "seed": seed_value}
	ctx.check(runner.session.state.is_test_session, "explicit test content")
	ctx.eq(runner.session.zones.cards_in(Zones.MAIN_DECK).size(), 160 - 4 * seats, "full 160 deck minus starting hands")
	var identities := {}
	for seat in runner.session.state.seat_id_list():
		var player: RefCounted = runner.session.state.player(seat)
		identities[String(player.identity_id)] = int(identities.get(String(player.identity_id), 0)) + 1
		ctx.eq(player.max_health, 5 if player.is_lord else 4, "ordinary health")
		ctx.eq(runner.session.zones.hand_count(seat), 4, "four starting cards")
	ctx.eq(identities, {"lord": 1, "loyalist": 1 if seats == 5 else 2, "rebel": 2 if seats == 5 else 4, "spy": 1}, "identity distribution")
	var prefix := "%s/%d_%d" % [output_root, seats, seed_value]
	# Reach an actual pending input after at least one accepted input.
	var first: Dictionary = runner.tick()
	ctx.check(first.get("ok", false) and first.get("status") == "ACCEPTED", "first input accepted")
	var boundary: RefCounted = runner.session.advance()
	runner.writer.note_advance(runner.session, -1, String(boundary.status))
	ctx.eq(String(boundary.status), "NEED_INPUT", "save at real pending request")
	ctx.check(runner.save_file(prefix + "_save.json").ok, "save file persisted")
	var restored := Runner.new()
	restored.writer = Compact.new()
	var loaded: Dictionary = restored.load_file(prefix + "_save.json")
	ctx.check(loaded.get("ok", false), "new runner loads actual file: " + str(loaded.get("error", "")))
	if not loaded.get("ok", false):
		runner.close()
		restored.close()
		ctx.end_test()
		return {"ok": false, "seed": seed_value, "error": "SAVE_LOAD_FAILED"}
	ctx.eq(Full.summaries(restored.session), Full.summaries(runner.session), "saved boundary complete equality")
	ctx.eq(restored.registry.snapshot(), runner.registry.snapshot(), "controller continuation state restored")
	var original := Regression.run_to_end(runner)
	ctx.check(original.ok, "original real terminal: " + str(original))
	if not original.ok:
		runner.close()
		restored.close()
		ctx.end_test()
		return original
	ctx.check(not baseline.is_empty(), "pre-frozen baseline contains this planned seed")
	ctx.eq(original.summaries, baseline.get("summaries", {}), "R-01 frozen terminal state/events/inputs")
	# Ordinary JSON baselines decode numbers as floats and names as strings.
	# Compare their declared JSON representation; typed authoritative hashes above remain exact.
	ctx.eq(JSON.parse_string(JSON.stringify(original.victory)), baseline.get("victory", {}), "R-01 frozen victory JSON representation")
	var resumed := Regression.run_to_end(restored)
	ctx.check(resumed.ok, "R-05 restored runner reaches terminal: " + str(resumed))
	ctx.eq(resumed.get("summaries"), original.summaries, "R-05 all terminal summaries identical")
	ctx.check(restored.session.journal.to_lines() == runner.session.journal.to_lines(), "R-05 log line equality")
	ctx.eq(restored.registry.snapshot(), runner.registry.snapshot(), "R-05 final strategy state identical")
	restored.close()
	var repeat: RefCounted = Fixture.new_runner(seed_value, seats)
	var repeated := Regression.run_to_end(repeat)
	ctx.check(repeated.ok, "R-02 same seed repeat completes")
	ctx.eq(repeated.get("summaries"), original.summaries, "R-02 terminal complete equality")
	ctx.check(repeat.session.journal.to_lines() == runner.session.journal.to_lines(), "R-02 log line equality")
	repeat.close()
	ctx.check(runner.save_record(prefix + "_record.json").ok, "complete trace persists")
	var replayed := Replay.replay_file(prefix + "_record.json")
	ctx.check(replayed.get("ok", false), "R-03 actual disk replay: " + str(replayed.get("error", "")))
	if replayed.get("ok", false):
		ctx.eq(Full.summaries(replayed.session), original.summaries, "R-03 terminal all summaries")
		ctx.check(replayed.session.journal.to_lines() == runner.session.journal.to_lines(), "R-03 exact log lines")
		ctx.eq(replayed.ai_calls, 0, "replay never calls AI")
		replayed.session.close()
	var log_file := FileAccess.open(prefix + "_events.log", FileAccess.WRITE)
	ctx.check(log_file != null, "original log file opens")
	if log_file != null:
		log_file.store_string("\n".join(runner.session.journal.to_lines()))
		log_file.flush()
		ctx.eq(log_file.get_error(), OK, "original log persisted")
		log_file.close()
	var result := original.duplicate(true)
	result["seats"] = seats
	result["seed"] = seed_value
	result["elapsed_ms"] = Time.get_ticks_msec() - started
	result["record"] = prefix + "_record.json"
	result["save"] = prefix + "_save.json"
	result["checks"] = ["R-01", "R-02", "R-03", "R-04", "R-05"]
	runner.close()
	ctx.end_test()
	return result

func _test_guards(ctx: RefCounted) -> void:
	ctx.begin_test("F5 limits, missing controllers and corrupt compact traces fail explicitly")
	var runner: RefCounted = Fixture.new_runner(500100, 5)
	ctx.eq(Regression.run_to_end(runner, 0).error, "TICK_LIMIT_EXCEEDED", "limit is failure, never invented draw")
	ctx.check(runner.session.state.victory == null, "limit creates no victory")
	runner.registry.controllers.clear()
	ctx.eq(Regression.run_to_end(runner, 1).error, "UNANSWERED_AUTOMATED_REQUEST", "missing controller explicit")
	runner.close()
	runner = Fixture.new_runner(500100, 5)
	runner.tick()
	runner.writer.seal(runner.session)
	var record: Dictionary = runner.export_record()
	for variant in ["schema", "dependency", "raw", "shape", "order", "budget", "unknown", "final", "missing_input"]:
		var bad: Dictionary = record.duplicate(true)
		match variant:
			"schema": bad.schema = "f5-record-0"
			"dependency": bad.inputs[0].request_digest = "bad"
			"raw": bad.inputs[0].raw.action_kind = "bad"
			"shape": bad.inputs[0] = []
			"order": bad.operations[1].index = 7
			"budget": bad.operations[0].budget = "bad"
			"unknown": bad.operations[0].op = "bad"
			"final": bad.final.state = "bad"
			"missing_input": bad.inputs.clear()
		bad.erase("digest")
		bad.digest = Canonical.digest(bad)
		var denied := Replay.replay(bad)
		ctx.check(not denied.ok, "tamper refused: " + variant)
	var control := Replay.replay(record)
	ctx.check(control.ok, "valid compact trace control")
	if control.ok: control.session.close()
	runner.close()
	ctx.end_test()
