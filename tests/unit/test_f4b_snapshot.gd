extends RefCounted
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2 = preload("res://tests/fixtures/f2_fixture.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Decision = preload("res://src/presentation/controllers/decision_codec.gd")
const AI = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const Delayed = preload("res://src/rules/settlement/delayed_trick_frame.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4b_snapshot")
	for scenario in ["duel", "dismantle", "snatch", "fire_attack", "fire_discard", "harvest", "nullify", "dying", "pin_dian", "delayed_judgment", "delayed_trick", "borrowed_sword", "borrowed_sword_slash", "chain", "dual_sword"]:
		_test_scenario(ctx, scenario)
	_test_completed_child(ctx)
	_test_terminal(ctx)
	_test_budget_and_turn_handoff(ctx)
	_test_invalid(ctx)
	_test_disk(ctx)
	_test_lifecycle(ctx)

func _setup(scenario: String) -> RefCounted:
	var session: RefCounted = Fixture.new_session(89001)
	Fixture.advance_to_play(session)
	match scenario:
		"dying":
			session.store.player(2).health = 1
			session.kernel.start_damage(1, 2, 1, CardEnums.DamageAttribute.NORMAL, &"f4b_test")
		"chain":
			session.kernel.set_chained(2, true)
			session.kernel.set_chained(3, true)
			session.store.player(3).health = 1
			session.kernel.start_damage(1, 2, 1, CardEnums.DamageAttribute.FIRE, &"f4b_test")
		"pin_dian":
			Fixture.give(session, 1, [Fixture.C_SHA_BLACK])
			Fixture.give(session, 2, [23])
			session.kernel.consume_pending_request()
			Fixture.start_pin_dian(session, 1, [1, 2], "f4b_pin")
		"delayed_judgment":
			Fixture.place_equipment(session, 2, Fixture.C_EQ_BAGUA)
			Fixture.give(session, 1, [Fixture.C_SHA_BLACK])
			session.kernel.consume_pending_request()
			session.advance()
			Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2])
		"delayed_trick":
			Fixture.place_judgment(session, 1, Fixture.C_LEBUSISHU, 2)
			Fixture.move_to_zone(session, 9001, session.kernel.zone_main_deck())
			Fixture.place_on_deck_top(session, 9001)
			session.kernel.consume_pending_request()
			var frame := Delayed.new()
			frame.source_seat_id = 2
			frame.processing_card_ids = [Fixture.C_LEBUSISHU]
			frame.local = {"card_id": Fixture.C_LEBUSISHU, "judged_seat_id": 1}
			session.kernel.push_frame(frame)
		"borrowed_sword", "borrowed_sword_slash":
			Fixture.place_equipment(session, 2, Fixture.C_EQ_QINGGANG)
			Fixture.give(session, 1, [Fixture.C_JIEDAO])
			Fixture.give(session, 2, [Fixture.C_SHA_BLACK])
			session.kernel.consume_pending_request()
			session.advance()
			session.submit_decision(1, Fixture.answer(session, {"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": Fixture.C_JIEDAO, "targets": [2], "forced_slash_target_seat_id": 3}))
		"dual_sword":
			Fixture.place_equipment(session, 1, Fixture.C_EQ_CIXIONG)
			session.store.player(1).gender = 1
			session.store.player(2).gender = 2
			Fixture.give(session, 1, [Fixture.C_SHA_BLACK])
			Fixture.give(session, 2, [Fixture.C_SHAN_HEART])
			session.kernel.consume_pending_request()
			session.advance()
			Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2])
		_:
			var card_id: int = {"duel": Fixture.C_JUEDOU, "dismantle": Fixture.C_GUOHE, "snatch": Fixture.C_SHUNSHOU,
				"fire_attack": Fixture.C_HUOGONG, "fire_discard": Fixture.C_HUOGONG, "harvest": Fixture.C_WUGU, "nullify": Fixture.C_WUZHONG}[scenario]
			Fixture.give(session, 1, [card_id])
			Fixture.give(session, 2, [Fixture.C_SHA_BLACK])
			if scenario == "nullify":
				Fixture.give(session, 2, [Fixture.C_WUXIE_A])
				Fixture.give(session, 3, [Fixture.C_WUXIE_B])
			session.kernel.consume_pending_request()
			session.advance()
			Fixture.use_card(session, 1, card_id, [1] if scenario == "nullify" else [] if scenario == "harvest" else [2])
	return session

func _answer(session: RefCounted, allow_nullify: bool = false) -> Dictionary:
	var request: RefCounted = session.pending_request()
	if request == null: return {"ok": false, "error": "NO_REQUEST"}
	var observation := Observation.build(session.kernel, request.seat_id)
	var ai := AI.new()
	var choice := ai.choose(observation, observation.pending_request)
	if not choice.ok: return choice
	if not allow_nullify and request.context.get("reason") == "nullify_window": choice.payload = {"pass": true}
	var raw := Decision.encode(observation.pending_request, choice.payload)
	var result: RefCounted = session.submit_decision(request.seat_id, raw)
	return {"ok": result.accepted, "error": result.message}

func _checkpoint(ctx: RefCounted, session: RefCounted, continue_steps: int = 4) -> bool:
	var original := Full.export_session(session)
	var before := Full.summaries(session)
	# Real disk encoding/decoding path, including integer keyed pin dian and 64-bit RNG state.
	var typed := Canonical.decode(Canonical.encode(original))
	ctx.check(typed.ok, "typed data restored")
	var outcome := Full.restore(typed.value)
	ctx.check(outcome.ok, "snapshot restored: " + str(outcome.get("error", "")))
	ctx.eq(Full.summaries(session), before, "export/import leaves original unchanged")
	if not outcome.ok: return false
	var restored: RefCounted = outcome.session
	ctx.check(restored != session and restored.kernel != session.kernel, "new independent objects")
	ctx.eq(Full.summaries(restored), before, "all runtime state matches immediately")
	for _index in range(continue_steps):
		if session.pending_request() != null:
			ctx.eq(_answer(session), _answer(restored), "same accepted input")
		var first: RefCounted = session.advance()
		var second: RefCounted = restored.advance()
		ctx.eq(String(first.status), String(second.status), "same boundary")
		ctx.eq(Full.summaries(session), Full.summaries(restored), "continued state/input/events exactly match")
		if String(first.status) == "FINISHED": break
	restored.close()
	return true

func _test_scenario(ctx: RefCounted, scenario: String) -> void:
	ctx.begin_test("F4-R01 real runtime restore: " + scenario)
	var session: RefCounted = _setup(scenario)
	var reached := false
	for _index in range(40):
		var boundary: RefCounted = session.advance()
		ctx.check(String(boundary.status) not in ["ERROR", "SPEC_GAP"], "scenario runs")
		if session.pending_request() != null:
			var request: RefCounted = session.pending_request()
			var reason := str(request.context.get("reason", ""))
			var matching: bool = {
				"duel": reason.contains("duel"), "dismantle": reason.contains("dismantle"), "snatch": reason.contains("snatch"),
				"fire_attack": reason.contains("huogong"), "harvest": reason.contains("harvest"),
				"fire_discard": reason == "huogong_discard", "borrowed_sword": reason == "jiedaosharen_command", "delayed_trick": reason == "treasure_judgment_choice",
				"borrowed_sword_slash": reason == "slash_target_response",
				"nullify": session.state.effect_scopes.size() >= 2,
				"dying": reason.contains("dying") or reason.contains("rescue"), "pin_dian": reason.contains("pin_dian") and session.kernel.stack.top().local.get("submitted", {}).size() == 1,
				"delayed_judgment": reason.contains("baguazhen"), "chain": reason.contains("dying") or reason.contains("rescue"),
				"dual_sword": reason.contains("cixiong"),
			}.get(scenario, false)
			if matching:
				reached = true
				_checkpoint(ctx, session)
				break
			if scenario == "borrowed_sword_slash" and reason == "jiedaosharen_command":
				ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHA_BLACK]).accepted, "wielder uses Slash")
				continue
			var answer := _answer(session, scenario == "nullify")
			ctx.check(answer.ok, "preparation answer: " + str(answer))
			if not answer.ok: break
		elif String(boundary.status) in ["FINISHED", "ERROR", "SPEC_GAP"]: break
	ctx.check(reached, "required nested boundary reached: " + scenario)
	session.close()
	ctx.end_test()

func _test_budget_and_turn_handoff(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R01 budget yields and empty-stack next-turn handoff preserve deterministic continuation")
	var session: RefCounted = Fixture.new_session(89010)
	ctx.eq(String(session.advance(1).status), "BUDGET_YIELD", "real budget yield")
	_checkpoint(ctx, session, 1)
	var hit := false
	for _index in range(500):
		if session.pending_request() != null:
			var request: RefCounted = session.pending_request()
			var payload := {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)}
			if request.kind_token() == "CHOOSE_ACTION": payload = {"action_kind": "pass"}
			session.submit_decision(request.seat_id, Fixture.answer(session, payload))
		var step: RefCounted = session.kernel.step_once()
		ctx.check(String(step.status) not in ["ERROR", "SPEC_GAP"], "turn stepping succeeds")
		if session.state.frames.is_empty() and session.kernel.pending_next_turn_from_seat > 0:
			hit = true
			_checkpoint(ctx, session, 1)
			break
	ctx.check(hit, "empty-stack handoff actually reached")
	session.close()
	ctx.end_test()

func _test_completed_child(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R01 completed child result remains available after stack pop and handler sharing retained")
	var session: RefCounted = _setup("duel")
	var hit := false
	for _index in range(120):
		if session.pending_request() != null: _answer(session)
		var step: RefCounted = session.kernel.step_once()
		ctx.check(String(step.status) not in ["ERROR", "SPEC_GAP"], "single step works")
		for frame in session.state.frames:
			if frame.kind_token() not in ["EFFECT", "TRICK"]: continue
			var handler: RefCounted = frame.local.get("handler")
			if handler == null or handler.effect_id() != &"effect_juedou": continue
			var child: RefCounted = handler.get("_frame")
			if child != null and child.done and session.kernel.stack.find(child.frame_id) == null:
				hit = true
				_checkpoint(ctx, session, 2)
				break
		if hit: break
	ctx.check(hit, "actual popped child checkpoint reached")
	session.close()
	ctx.end_test()

func _test_terminal(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R01 real victory CLEANUP and FINISHED restoration, no repeated game effects/events")
	var session: RefCounted = _setup("dying")
	# Lord death makes an actual terminal result through damage/dying/death steps.
	session.store.player(1).health = 1
	session.kernel.start_damage(2, 1, 1, CardEnums.DamageAttribute.NORMAL, &"f4b_test")
	var hit := false
	for _index in range(150):
		if session.pending_request() != null: _answer(session)
		session.kernel.step_once()
		if session.state.victory != null:
			hit = true
			break
	ctx.check(hit, "victory produced by real death")
	ctx.eq(session.state.termination_state, 1, "CLEANUP captured before advance")
	_checkpoint(ctx, session, 1)
	ctx.eq(session.state.termination_state, 2, "restored cleanup advances to FINISHED")
	var events: int = session.journal.size()
	_checkpoint(ctx, session, 2)
	ctx.eq(session.journal.size(), events, "FINISHED never duplicates events")
	session.close()
	ctx.end_test()

func _test_invalid(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R01 malformed schema, graph, counters, pending dependencies and content rejected atomically")
	var session: RefCounted = Fixture.new_session(89002)
	session.advance()
	var snapshot := Full.export_session(session)
	var before := Full.summaries(session)
	for kind in ["schema", "content", "legacy_rules", "legacy_content", "legacy_architecture", "card_content", "row_type", "rng_type", "unknown_type", "dangling", "cycle", "field", "step", "scope", "input_counter", "token", "terminal", "player_value", "request_value", "victory_value", "session_value"]:
		var changed: Dictionary = snapshot.duplicate(true)
		match kind:
			"schema": changed.schema = "f4b-session-0"
			"content": changed.content_fingerprint.clear()
			"legacy_rules": changed.rule.versions.ruleset_version = "A v1.10"
			"legacy_content": changed.rule.versions.content_version = "content-f3-1"
			"legacy_architecture": changed.rule.versions.architecture_version = "B v1.3.10"
			"card_content": changed.rule.cards["1"].rank = 13
			"row_type": changed.rule.players["1"] = []
			"rng_type": changed.rule.rng.state = "broken"
			"unknown_type": changed.runtime.objects[0].type = "UNKNOWN"
			"dangling": changed.runtime.roots[0]["$runtime_ref"] = 99999
			"cycle": changed.runtime.objects[0].fields.local["evil"] = {"$runtime_ref": 0}
			"field": changed.runtime.objects[0].fields["evil"] = 1
			"step": changed.runtime.objects[0].fields.step_cursor = 99999
			"scope": changed.kernel.active_scope_id = 99999
			"input_counter": changed.rule.counters.input_seq = 100
			"token": changed.rule.pending_request.token = "stale"
			"terminal": changed.kernel.finished = true
			"player_value": changed.rule.players["1"].health = {}
			"request_value": changed.rule.pending_request.context = []
			"victory_value": changed.victory = {"finished": "bad"}
			"session_value": changed.rule.session.seat_count = {}
		var result := Full.restore(changed)
		ctx.check(not result.ok, "invalid rejected: " + kind)
		ctx.eq(Full.summaries(session), before, "original unchanged: " + kind)
		if result.ok: result.session.close()
	session.close()
	ctx.end_test()

func _test_disk(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R01 typed JSON file, full session replacement and clear I/O failures")
	var runner := Runner.new()
	runner.attach(Fixture.new_session(89003))
	runner.tick()
	var original := Full.summaries(runner.session)
	var path := "res://.local/F4-B/test_save.json"
	ctx.check(runner.save_file(path).ok, "disk write succeeds")
	ctx.check(runner.load_file(path).ok, "disk read/rebuild succeeds")
	ctx.eq(Full.summaries(runner.session), original, "64-bit RNG and full state unchanged")
	ctx.check(runner.save_file(path).ok, "replace existing save succeeds")
	ctx.check(not runner.save_file("res://.local/F4-B/missing/subdirectory/save.json").ok, "write failure reported")
	ctx.check(not runner.load_file("res://.local/F4-B/missing.json").ok, "missing read reported")
	var typed := {1: {2: [9223372036854775807, -9223372036854775807]}, "text": "中文"}
	ctx.check(Files.write_file("res://.local/F4-B/test_typed.json", typed).ok, "typed write")
	var read := Files.read_file("res://.local/F4-B/test_typed.json")
	ctx.check(read.ok, "typed read")
	ctx.eq(Canonical.digest(read.value), Canonical.digest(typed), "integer keys and extremes preserved")
	runner.close()
	ctx.end_test()

func _test_lifecycle(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01 twenty create/load/close cycles return objects and report memory trend")
	var start_objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var start_memory := OS.get_static_memory_usage()
	var samples: Array = []
	for index in range(20):
		var runner := Runner.new()
		runner.attach(Fixture.new_session(89100 + index))
		runner.tick()
		var saved := runner.snapshot()
		ctx.check(runner.load_snapshot(saved).ok, "load cycle %d" % index)
		runner.close()
		runner = null
		samples.append({"cycle": index + 1, "objects": Performance.get_monitor(Performance.OBJECT_COUNT), "memory_bytes": OS.get_static_memory_usage()})
	var delta := Performance.get_monitor(Performance.OBJECT_COUNT) - start_objects
	ctx.eq(int(delta), 0, "no live object growth across cycles")
	print("F4-B lifecycle: baseline_objects=%d object_delta=%d baseline_bytes=%d samples=%s" % [start_objects, delta, start_memory, str(samples)])
	ctx.end_test()
