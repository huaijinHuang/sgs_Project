extends RefCounted
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const AI = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const Player = preload("res://src/presentation/controllers/player_controller.gd")
const Scripted = preload("res://src/ai/controllers/scripted_controller.gd")
const Selection = preload("res://src/presentation/controllers/selection_model.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Events = preload("res://src/rules/observation/event_projector.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Replay = preload("res://src/ai/controllers/replay_controller.gd")
const CompactReplay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const RandomReplay = preload("res://src/ai/controllers/random_replay_controller.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4b_control_records")
	_test_observers(ctx)
	_test_pin_secrets(ctx)
	_test_public_card_targets(ctx)
	_test_selection(ctx)
	_test_ai_kinds(ctx)
	_test_runner_record(ctx)
	_test_previous_catalog_replay(ctx)
	_test_rejection(ctx)
	_test_epoch(ctx)
	_test_determinism(ctx)

func _test_public_card_targets(ctx: RefCounted) -> void:
	ctx.begin_test("public card objects survive projection, including nested nullify")
	var session: RefCounted = Fixture.new_session(7504)
	ctx.check(Fixture.give(session, 1, [Fixture.C_WANJIAN, Fixture.C_WUXIE_A]), "initial card and counter-nullify prepared")
	ctx.check(Fixture.give(session, 5, [Fixture.C_WUXIE_B]), "opposing nullify prepared")
	ctx.check(Fixture.advance_to_play(session), "actual play phase reached")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_WANJIAN, [2, 3, 4, 5]).accepted, "real declared targets accepted")
	Fixture.auto(session, {"nullify_plan": [{"seat": 5, "card_id": Fixture.C_WUXIE_B}, {"seat": 1, "card_id": Fixture.C_WUXIE_A}], "stop_at_turn": 2})
	for seat in [1, 2, -2]:
		var projected: Dictionary = Events.project(session.kernel, session.journal.events, seat)
		var objects: Array = []
		for event in projected.events:
			if str(event.type) != "CARD_USED": continue
			if int(event.payload.get("card_id", -1)) == Fixture.C_WANJIAN:
				ctx.eq(event.payload.get("targets", []), [2, 3, 4, 5], "declared objects reach every authorized observer")
				event.payload.targets.clear()
				ctx.eq(session.journal.events[int(event.seq) - 1].targets, [2, 3, 4, 5], "projected objects are detached from rules")
			if str(event.payload.get("definition_id", "")) == "wuxiekeji": objects.append(event.payload.get("effect_target", {}))
		ctx.eq(objects.size(), 2, "both real nullify uses projected")
		if objects.size() == 2:
			ctx.eq(objects[0], {"seat_id": 1, "card_id": Fixture.C_WANJIAN, "definition_id": "wanjianqifa"}, "first nullify identifies the actual originating card")
			ctx.eq(objects[1], {"seat_id": 5, "card_id": Fixture.C_WUXIE_B, "definition_id": "wuxiekeji"}, "counter-nullify identifies the opposing nullify instead of the original card")
	var unknown := Events.project(session.kernel, [{"seq": 999, "type": "UNKNOWN", "targets": [1, 2], "dying_seat_id": 3, "context": "private"}], -2)
	ctx.eq(unknown.events[0].payload, {}, "target fields remain restricted to public card declarations")
	session.close()
	ctx.end_test()

func _runner(seed: int) -> RefCounted:
	var runner := Runner.new()
	runner.attach(Fixture.new_session(seed))
	for seat in runner.session.state.seat_id_list(): runner.registry.register(seat, AI.new())
	return runner

func _test_observers(ctx: RefCounted) -> void:
	ctx.begin_test("F4-O01-A observer authorization, complete card faces and detached copies")
	var session: RefCounted = Fixture.new_session(88001)
	Fixture.give(session, 1, [Fixture.C_SHA_BLACK])
	Fixture.give(session, 2, [Fixture.C_HUOGONG])
	Fixture.place_equipment(session, 2, Fixture.C_EQ_BAGUA)
	session.advance()
	ctx.check(not Observation.build(session.kernel, -1).ok, "-1 denied")
	ctx.check(not Observation.build(session.kernel, 1, "authoritative").ok, "authority kind denied")
	ctx.check(not Observation.build(session.kernel, 99).ok, "nonexistent seat denied")
	ctx.check(not Observation.build(session.kernel, 0).ok, "zero denied")
	ctx.check(not Observation.build(session.kernel, 1, "spectator").ok, "kind mismatch denied")
	ctx.check(not Observation.authoritative(session.kernel, null).ok, "missing capability denied")
	ctx.check(Observation.authoritative(session.kernel, session.kernel).ok, "internal capability allowed")
	var public := Observation.build(session.kernel, -2)
	ctx.eq(public.own_hand.size(), 0, "public no hand")
	ctx.eq(public.players[1].equipment[0].definition_id, "baguazhen", "equipment face visible")
	ctx.eq(Observation.build(session.kernel, -9).observer_seat_id, -2, "negative fallback public")
	var own := Observation.build(session.kernel, 1, "ai")
	ctx.eq(own.own_hand[0].card_id, Fixture.C_SHA_BLACK, "own face visible")
	ctx.eq(own.players[1].identity_id, "", "other identity private")
	var before := Full.summaries(session)
	own.players[0].health = -100
	own.pending_request.clear()
	ctx.eq(Full.summaries(session), before, "mutated copy cannot change authority")
	session.close()
	ctx.end_test()

func _contains_card(value: Variant, card_id: int) -> bool:
	if value is Dictionary:
		for key in value:
			if key in ["card_id", "own_submitted_card_id"] and value[key] == card_id: return true
			if key in ["card_ids", "card_candidates", "own_hand_card_ids", "revealed_card_ids"] and value[key] is Array and value[key].has(card_id): return true
			if _contains_card(value[key], card_id): return true
	elif value is Array:
		for item in value:
			if _contains_card(item, card_id): return true
	return false

func _test_pin_secrets(ctx: RefCounted) -> void:
	ctx.begin_test("F4-O01-B half-submitted pin dian: AI, spectator, request, log and projection secrecy")
	var session: RefCounted = Fixture.new_session(88002)
	Fixture.give(session, 1, [Fixture.C_SHA_BLACK])
	Fixture.give(session, 2, [23])
	Fixture.start_pin_dian(session, 1, [1, 2], "f4b_pin")
	session.advance()
	var accepted: RefCounted = session.submit_decision(1, Fixture.answer(session, {"kind": "CHOOSE_CARDS", "card_ids": [Fixture.C_SHA_BLACK]}))
	ctx.check(accepted.accepted, "first private submit accepted")
	session.advance()
	for seat in [-2, -8, 2, 3]:
		var observation := Observation.build(session.kernel, seat)
		ctx.check(not _contains_card(observation, Fixture.C_SHA_BLACK), "private first card hidden from seat %d" % seat)
		if observation.pending_request.has("dependency_token"):
			ctx.eq(observation.pending_request.dependency_token.length(), 64, "only opaque public handle")
			ctx.check(not observation.pending_request.dependency_token.contains("zone:"), "token has no internal material")
		ctx.eq(observation.pin_dian[0].submitted_count, 1, "submission count public")
		var events := Events.project(session.kernel, session.journal.events, seat)
		ctx.check(not _contains_card(events, Fixture.C_SHA_BLACK), "historical private moves/decisions hidden")
	ctx.check(_contains_card(Observation.build(session.kernel, 1), Fixture.C_SHA_BLACK), "submitter can see own card")
	ctx.check(not Observation.build(session.kernel, -2).pending_request.has("dependency_token"), "public no opaque token")
	ctx.check(not Events.project(session.kernel, session.journal.events, -1).ok, "events -1 denied")
	var malicious: Array = [{"seq": 999, "type": "UNKNOWN", "card_ids": [Fixture.C_SHA_BLACK], "secret": "sentinel"}]
	ctx.check(not _contains_card(Events.project(session.kernel, malicious, 2), Fixture.C_SHA_BLACK), "unknown event fields denied")
	ctx.check(session.submit_decision(2, Fixture.answer(session, {"kind": "CHOOSE_CARDS", "card_ids": [23]})).accepted, "second submit accepted")
	session.advance()
	ctx.check(_contains_card(Events.project(session.kernel, session.journal.events, -2), Fixture.C_SHA_BLACK), "once revealed card public")
	session.close()
	ctx.end_test()

func _test_selection(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I05 SelectionModel shared readonly preview and player waiting")
	var runner := _runner(88003)
	var player := Player.new()
	runner.registry.register(1, player)
	ctx.eq(runner.tick().status, "NEED_INPUT", "unanswered player stays waiting")
	var model := Selection.new()
	model.bind(runner.observe(1).pending_request)
	model.edit({"action_kind": "pass"})
	var before := Full.summaries(runner.session)
	ctx.check(model.preview(runner.session).ok, "preview valid")
	ctx.eq(Full.summaries(runner.session), before, "preview no effects")
	ctx.check(model.begin_submit().ok, "submission draft ready")
	ctx.eq(model.status, "SUBMITTING", "submission blocks editing")
	ctx.check(not model.begin_submit().ok, "double confirm blocked")
	player.queue({"action_kind": "pass"}, str(model.request.request_id), runner.controller_epoch)
	ctx.eq(runner.tick().status, "ACCEPTED", "player input accepted")
	model.complete(true)
	ctx.eq(model.status, "ACCEPTED", "accepted state")
	model.expire()
	ctx.check(model.draft.is_empty(), "expired clears selection")
	runner.close()
	ctx.end_test()

func _test_ai_kinds(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I05 baseline handles all current request types and unknown requests fail explicitly")
	var ai := AI.new()
	var observation := {"ok": true, "own_hand_card_ids": [30, 21]}
	var requests := [
		{"kind_token": "CHOOSE_ACTION", "actions": [{"name": "use_vision_slash", "targets": [2]}]},
		{"kind_token": "CHOOSE_CARDS", "card_candidates": [90, 40], "min_count": 1, "max_count": 1},
		{"kind_token": "CHOOSE_TARGETS", "target_candidates": [3, 2], "min_targets": 1},
		{"kind_token": "CHOOSE_OPTION", "options": ["let_source_draw_one"], "can_pass": false},
		{"kind_token": "CONFIRM_SKILL", "options": ["yes", "no"]},
		{"kind_token": "JUDGMENT_CHOICE", "options": ["heart", "club"]},
	]
	for request in requests:
		request["candidates_visible"] = true
		var choice := ai.choose(observation, request)
		ctx.check(choice.ok, "known request supported: " + request.kind_token)
		ctx.check(not choice.payload.get("pass", false), "non-pass candidate chosen")
	ctx.eq(ai.choose(observation, {"candidates_visible": true, "kind_token": "FUTURE"}).error, "UNKNOWN_REQUEST:FUTURE", "unknown explicit stop")
	ctx.check(not ai.choose(observation, {"candidates_visible": true, "kind_token": "CHOOSE_OPTION", "options": [], "can_pass": false}).ok, "no illegal empty option")
	var scripted := Scripted.new()
	scripted.payloads = [{"action_kind": "pass"}]
	ctx.check(scripted.choose({}, {}).ok, "scripted payload")
	ctx.check(scripted.choose({}, {}).waiting, "script end waits")
	ctx.end_test()

func _test_runner_record(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R02 runner accepted inputs, request dependencies, authoritative replay without AI")
	var runner := _runner(88004)
	for _index in range(18):
		var tick: Dictionary = runner.tick()
		ctx.check(tick.ok, "runner tick: " + str(tick))
		if not tick.ok or tick.get("status") == "FINISHED": break
	var record: Dictionary = runner.export_record()
	ctx.check(record.inputs.size() > 3, "real input sequence recorded")
	ctx.check(runner.save_record("res://.local/F4-B/test_record.json").ok, "record persisted")
	var disk_result := Replay.replay_file("res://.local/F4-B/test_record.json")
	ctx.check(disk_result.ok, "replay real persisted record")
	if disk_result.ok: disk_result.session.close()
	var result := Replay.replay(record)
	ctx.check(result.ok, "replay successful: " + str(result.get("error", "")))
	if result.ok:
		ctx.eq(Full.summaries(result.session), Full.summaries(runner.session), "replay all summaries match")
		ctx.eq(result.ai_calls, 0, "replay never runs AI")
		result.session.close()
	for variant in ["version", "content", "input", "dependency", "input_shape", "operation_shape", "initial_shape"]:
		var changed: Dictionary = record.duplicate(true)
		match variant:
			"version": changed.schema = "f4b-record-0"
			"content": changed.initial.content_fingerprint["res://data/cards/card_definitions.json"] = "tampered"
			"input": changed.inputs[0].raw.action_kind = "bad_action"
			"dependency": changed.inputs[0].request_digest = "tampered"
			"input_shape": changed.inputs[0] = "bad"
			"operation_shape": changed.operations[0].budget = {}
			"initial_shape": changed.initial = []
		changed.erase("digest")
		changed.digest = Canonical.digest(changed)
		var denied := Replay.replay(changed)
		ctx.check(not denied.ok, "tampering denied: " + variant)
		if variant in ["input", "dependency"]: ctx.eq(denied.input_index, 0, "first diverging input localized")
	runner.close()
	ctx.end_test()

func _test_previous_catalog_replay(ctx: RefCounted) -> void:
	ctx.begin_test("replay verifies state with the compatible catalog fingerprint recorded at opening")
	var runner := _runner(88004)
	var initial := Full.export_session(runner.session)
	initial.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_XUNJI_CHARGE_CATALOG_SHAS[0]
	var boundary: RefCounted = runner.session.advance()
	ctx.eq(String(boundary.status), "NEED_INPUT", "real request reached during replay")
	var current := Full.summaries(runner.session)
	var final_state := Full.export_session(runner.session)
	final_state.rule.erase("journal_events")
	final_state.content_fingerprint = initial.content_fingerprint
	var recorded := {"state": Canonical.digest(final_state), "events": current.events, "inputs": current.inputs}
	ctx.check(recorded.state != current.state, "previous catalog produces a different state digest")
	for format in [["f4b-record-1", Replay], ["f5-record-1", CompactReplay], ["f6-random-record-1", RandomReplay]]:
		var record := {"schema": format[0], "initial": initial, "inputs": [], "final": recorded,
			"operations": [{"op": "advance", "budget": -1, "status": String(boundary.status), "after": recorded}],
			"controllers": runner.registry.snapshot(), "final_rng": runner.session.rng.snapshot()}
		record["digest"] = Canonical.digest(record)
		var result: Dictionary = format[1].replay(record)
		ctx.check(result.ok, "%s replays a compatible catalog: %s" % [format[0], result.get("error", "")])
		if result.ok:
			ctx.eq(Full.summaries(result.session), current, "restored game uses the installed catalog")
			result.session.close()
	runner.close()
	ctx.end_test()

func _test_rejection(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R02 rejected attempts stay outside authoritative record and preserve all summaries")
	var runner := _runner(88005)
	runner.registry.controllers.clear()
	runner.tick()
	var before := Full.summaries(runner.session)
	var count: int = runner.writer.record.inputs.size()
	ctx.check(not runner.submit(1, {"action_kind": "unknown", "card_ids": [99999]}, runner.controller_epoch).ok, "illegal denied")
	ctx.eq(Full.summaries(runner.session), before, "zero side effects")
	ctx.eq(runner.writer.record.inputs.size(), count, "no recorded failed input")
	ctx.eq(runner.diagnostics.size(), 1, "external diagnostic")
	var request: RefCounted = runner.session.pending_request()
	var raw := {"request_id": String(request.request_id), "kind": request.kind_token(), "action_kind": "pass", "dependency_token": "fake"}
	ctx.check(not runner.session.submit_decision(1, raw).accepted, "forged opaque handle rejected")
	ctx.eq(Full.summaries(runner.session), before, "forged handle zero effects")
	ctx.check(runner.submit(1, {"action_kind": "pass"}, runner.controller_epoch).ok, "request still usable")
	ctx.check(not runner.submit(1, {"action_kind": "pass"}, runner.controller_epoch).ok, "double submit denied")
	runner.close()
	var automated := _runner(88005)
	var bad_strategy := Scripted.new()
	bad_strategy.payloads = [{"action_kind": "unknown"}]
	automated.registry.register(1, bad_strategy)
	ctx.check(not automated.tick().ok, "invalid automated decision rejected")
	ctx.check(automated.stopped, "bad automated strategy stops without repeated retry")
	automated.close()
	ctx.end_test()

func _test_epoch(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R01 load controller states and reject stale controller callbacks atomically")
	var runner := _runner(88006)
	runner.tick()
	var saved: Dictionary = runner.snapshot()
	var old_epoch: int = runner.controller_epoch
	var old_session: RefCounted = runner.session
	var old_kernel: RefCounted = old_session.kernel
	ctx.check(runner.load_snapshot(saved).ok, "load independent session")
	ctx.check(old_kernel.is_closed(), "old session closed")
	ctx.check(runner.controller_epoch > old_epoch, "new controller epoch")
	var before := Full.summaries(runner.session)
	ctx.check(not runner.submit(1, {"action_kind": "pass"}, old_epoch).ok, "stale callback denied")
	ctx.eq(Full.summaries(runner.session), before, "stale callback zero effects")
	var invalid: Dictionary = runner.snapshot()
	invalid.controllers[1].policy_version = "unsupported"
	var current_session: RefCounted = runner.session
	var current_epoch: int = runner.controller_epoch
	ctx.check(not runner.load_snapshot(invalid).ok, "bad controller state denied")
	ctx.check(runner.session == current_session, "failed load retains original object")
	ctx.eq(runner.controller_epoch, current_epoch, "failed load retains epoch")
	ctx.eq(Full.summaries(runner.session), before, "failed load retains rule state")
	runner.close()
	ctx.end_test()

func _test_determinism(ctx: RefCounted) -> void:
	ctx.begin_test("F4-R02 same seed and deterministic visible strategy yield identical inputs/state/events")
	var first := _runner(88007)
	var second := _runner(88007)
	for _index in range(12):
		ctx.eq(first.tick(), second.tick(), "same routing outcome")
	ctx.eq(Full.summaries(first.session), Full.summaries(second.session), "same authoritative summaries")
	ctx.eq(Canonical.digest(first.export_record()), Canonical.digest(second.export_record()), "same complete record")
	first.close()
	second.close()
	ctx.end_test()
