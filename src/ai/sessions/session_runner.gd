extends RefCounted
const Registry = preload("res://src/ai/sessions/controller_registry.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Events = preload("res://src/rules/observation/event_projector.gd")
const Decision = preload("res://src/presentation/controllers/decision_codec.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Rules = preload("res://src/rules/state/session_snapshot.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Writer = preload("res://src/rules/records/record_writer.gd")
const RandomWriter = preload("res://src/rules/records/random_record_writer.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const NULLIFY_DELAY_MS: int = 120
var session: RefCounted
var registry: RefCounted = Registry.new()
var writer: RefCounted = Writer.new()
var controller_epoch: int = 1
var diagnostics: Array = []
var stopped: bool = false
## F6 outer diagnostics and nonblocking presentation wait; never rule state.
var decision_times_us: Array = []
var _wait_request_id: String = ""
var _wait_deadline_ms: int = 0
## Optional outer-only stage timings; never serialized or used by decisions.
var profiling_enabled: bool = false
var profile_us: Dictionary = {}

func _profile_start() -> int:
	return Time.get_ticks_usec() if profiling_enabled else 0

## UI preference only: restart an outstanding presentation wait with the new duration.
## No rule state, random stream, strategy difficulty or input history is modified.
func set_presentation_delay(delay_ms: int) -> void:
	for controller in registry.controllers.values():
		if controller.has_method("public_event_cursor"): controller.think_delay_ms = maxi(0, delay_ms)
	if _wait_request_id != "" and session != null:
		var request: RefCounted = session.pending_request()
		if request != null and String(request.request_id) == _wait_request_id:
			_wait_deadline_ms = Time.get_ticks_msec() + _presentation_delay_ms(request, registry.controllers.get(request.seat_id))

func _presentation_delay_ms(request: RefCounted, controller: RefCounted) -> int:
	if controller == null or not controller.has_method("public_event_cursor"): return 0
	var delay_ms := maxi(0, int(controller.think_delay_ms))
	# Only AI nullify prompts use a shorter presentation wait. The controller
	# still chooses and submits normally, preserving input order and strategy.
	if request.kind_token() == "CHOOSE_CARDS" and request.context.get("reason", "") == "nullify_window":
		if request.can_pass and request.card_candidates.is_empty(): return 0
		return mini(delay_ms, NULLIFY_DELAY_MS)
	return delay_ms

func _profile_end(stage: String, started: int) -> void:
	if profiling_enabled: profile_us[stage] = int(profile_us.get(stage, 0)) + Time.get_ticks_usec() - started

func attach(value: RefCounted) -> void:
	if session != null: session.close()
	session = value
	controller_epoch += 1
	stopped = false
	_wait_request_id = ""
	decision_times_us.clear()
	profile_us.clear()
	for controller in registry.controllers.values():
		if controller is Registry.UniformAI and not writer.has_method("note_random"): writer = RandomWriter.new()
	writer.begin(session, registry.snapshot())

func observe(seat: int, kind: String = "auto") -> Dictionary:
	if session == null: return {"ok": false, "error": "RUNNER_CLOSED"}
	var result := Observation.build(session.kernel, seat, kind)
	if result.get("diagnostic", "") != "": diagnostics.append(result.diagnostic)
	return result

func projected_batch(seat: int, after_seq: int = 0, kind: String = "auto") -> Dictionary:
	var observation := observe(seat, kind)
	if not observation.get("ok", false): return observation
	var events := Events.project(session.kernel, session.journal.events.slice(maxi(0, after_seq)), seat, kind)
	return {"ok": true, "start_seq": after_seq + 1, "end_seq": session.journal.size(),
		"revision": session.state.revision, "observation": observation, "events": events.events}

func tick(budget: int = -1) -> Dictionary:
	if stopped or session == null: return {"ok": false, "error": "RUNNER_STOPPED"}
	var pending: RefCounted = session.pending_request()
	var continuing_wait: bool = _wait_request_id != "" and pending != null and String(pending.request_id) == _wait_request_id
	if continuing_wait and Time.get_ticks_msec() < _wait_deadline_ms: return {"ok": true, "status": "NEED_INPUT", "waiting": true}
	if not continuing_wait:
		_wait_request_id = ""
		var advance_start := _profile_start()
		var boundary: RefCounted = session.advance(budget)
		_profile_end("advance", advance_start)
		var advance_record_start := _profile_start()
		writer.note_advance(session, budget, String(boundary.status))
		_profile_end("advance_record", advance_record_start)
		if String(boundary.status) in ["ERROR", "SPEC_GAP"]:
			stopped = true
			return {"ok": false, "status": String(boundary.status), "error": String(boundary.error_code), "message": boundary.message}
		if String(boundary.status) != "NEED_INPUT": return {"ok": true, "status": String(boundary.status)}
	var request: RefCounted = session.pending_request()
	var controller: RefCounted = registry.controllers.get(request.seat_id)
	if controller == null: return {"ok": true, "status": "NEED_INPUT", "seat_id": request.seat_id}
	var presentation_delay_ms := _presentation_delay_ms(request, controller)
	if not continuing_wait and presentation_delay_ms > 0:
		_wait_request_id = String(request.request_id)
		_wait_deadline_ms = Time.get_ticks_msec() + presentation_delay_ms
		return {"ok": true, "status": "NEED_INPUT", "waiting": true}
	_wait_request_id = ""
	var observation_start := _profile_start()
	var observation := observe(request.seat_id)
	_profile_end("choose_observation", observation_start)
	if controller.has_method("public_event_cursor"):
		var events_start := _profile_start()
		var cursor := maxi(0, int(controller.public_event_cursor()))
		if (controller is Registry.DifficultyAI or controller is Registry.DifficultyPublicAI) and Modes.has_public_camps(session.state.mode_id):
			# Public-camp v12 controllers only advance their cursor. The projector
			# emits an envelope for every journal entry, including masked entries.
			var end_seq: int = session.journal.size()
			observation["public_events"] = [{"seq": end_seq}] if end_seq > cursor else []
		else:
			var projected := Events.project(session.kernel, session.journal.events.slice(cursor), request.seat_id, "ai")
			if not projected.ok: return projected
			observation["public_events"] = projected.events
		_profile_end("event_projection", events_start)
	var started_us := Time.get_ticks_usec()
	var random_before: Dictionary = session.rng.snapshot() if controller is Registry.UniformAI else {}
	var policy_before: Dictionary = controller.snapshot() if controller is Registry.UniformAI else {}
	# The projection already owns its data. Keep the separate request argument
	# detached so a controller cannot mutate it through its copy of the view.
	var choice: Dictionary = _random_choice(controller, observation, request) if controller is Registry.UniformAI else controller.choose(observation, observation.pending_request.duplicate(true))
	decision_times_us.append(Time.get_ticks_usec() - started_us)
	if not choice.get("ok", false):
		if not random_before.is_empty():
			session.rng.restore(random_before)
			controller.restore(policy_before)
		stopped = true
		return choice
	if choice.get("waiting", false): return {"ok": true, "status": "NEED_INPUT"}
	var result := submit(request.seat_id, choice.payload, int(choice.get("epoch", controller_epoch)), choice.get("random_operations", []))
	if not result.ok and not random_before.is_empty():
		session.rng.restore(random_before)
		controller.restore(policy_before)
	# A failing automated strategy must not keep retrying the same bad answer.
	# Human drafts stay editable after validation rejects them.
	if not result.ok and not controller is Registry.Player: stopped = true
	return result

func _random_choice(controller: RefCounted, observation: Dictionary, request: RefCounted) -> Dictionary:
	if not writer.has_method("note_random"): return {"ok": false, "error": "RANDOM_RECORD_REQUIRED"}
	var tickets: Array = []
	var operations: Array = []
	var request_digest := Canonical.digest(Rules._request_to_dict(request))
	for index in range(1024):
		var choice: Dictionary = controller.choose(observation.duplicate(true), observation.pending_request.duplicate(true), tickets.duplicate(true))
		if not choice.get("ok", false): return choice
		if not choice.has("needs_random"):
			choice["random_operations"] = operations
			return choice
		var needed: Dictionary = choice.needs_random
		var before: Dictionary = session.rng.snapshot()
		var value: int = session.rng.next_int_in_range(needed.low, needed.high)
		tickets.append({"low": needed.low, "high": needed.high, "value": value})
		operations.append({"op": "random", "request_id": String(request.request_id), "seat_id": request.seat_id,
			"request_digest": request_digest, "draw_index": index, "low": needed.low, "high": needed.high,
			"value": value, "before": before, "after": session.rng.snapshot()})
	return {"ok": false, "error": "RANDOM_DRAW_LIMIT"}

func submit(seat: int, payload: Dictionary, epoch: int, random_operations: Array = []) -> Dictionary:
	if session == null or stopped: return {"ok": false, "error": "RUNNER_STOPPED"}
	if epoch != controller_epoch: return {"ok": false, "error": "STALE_CONTROLLER_EPOCH"}
	var request: RefCounted = session.pending_request()
	if request == null or request.seat_id != seat: return {"ok": false, "error": "NOT_OWN_REQUEST"}
	var observation_start := _profile_start()
	var projected_request := Observation.project_request(request, seat)
	_profile_end("submit_observation", observation_start)
	var encoding_start := _profile_start()
	var raw := Decision.encode(projected_request, payload)
	_profile_end("decision_encoding", encoding_start)
	var before := Full.summaries(session) if writer.requires_input_summaries else {}
	var digest_start := _profile_start()
	var request_digest := Canonical.digest(Rules._request_to_dict(request))
	_profile_end("request_digest", digest_start)
	var submit_start := _profile_start()
	var result: RefCounted = session.submit_decision(seat, raw)
	_profile_end("rule_submit", submit_start)
	if not result.accepted:
		diagnostics.append({"seat_id": seat, "error": String(result.error_code), "message": result.message})
		return {"ok": false, "error": String(result.error_code), "message": result.message}
	var record_start := _profile_start()
	for operation in random_operations: writer.note_random(operation)
	writer.note_input(session, raw, result.decision, request_digest, before)
	_profile_end("input_record", record_start)
	_wait_request_id = ""
	return {"ok": true, "status": "ACCEPTED", "input_seq": result.input_seq}

func snapshot() -> Dictionary:
	return {"schema": "f4b-runner-1", "session": Full.export_session(session), "controllers": registry.snapshot()}

func load_snapshot(data: Dictionary) -> Dictionary:
	if data.get("schema") != "f4b-runner-1" or not data.get("session") is Dictionary or not data.get("controllers") is Dictionary: return {"ok": false, "error": "RUNNER_SCHEMA"}
	var restored := Full.restore(data.session)
	if not restored.ok: return restored
	var replacement: RefCounted = restored.session
	var controllers := Registry.from_snapshot(data.controllers, replacement.state.seat_id_list())
	if not controllers.ok:
		replacement.close()
		return controllers
	for controller in controllers.registry.controllers.values():
		if controller.has_method("public_event_cursor"):
			if controller.public_event_cursor() > replacement.journal.size():
				replacement.close()
				return {"ok": false, "error": "INVALID_AI_EVENT_CURSOR"}
			for seat in controller.lord_tendency:
				if not replacement.state.seat_id_list().has(seat):
					replacement.close()
					return {"ok": false, "error": "INVALID_AI_BELIEF_SEAT"}
	registry = controllers.registry
	attach(replacement)
	return {"ok": true, "controller_epoch": controller_epoch}

func save_file(path: String) -> Dictionary:
	return Files.write_file(path, snapshot())

func save_record(path: String) -> Dictionary:
	return Files.write_file(path, export_record())

func load_file(path: String) -> Dictionary:
	var result := Files.read_file(path)
	if not result.ok: return result
	if not result.value is Dictionary: return {"ok": false, "error": "RUNNER_SCHEMA"}
	return load_snapshot(result.value)

func export_record() -> Dictionary:
	# Capture strategies registered after attach as metadata, without altering rule input history.
	writer.record.controllers = registry.snapshot()
	return writer.export_record()

func close() -> void:
	controller_epoch += 1
	stopped = true
	_wait_request_id = ""
	registry.controllers.clear()
	if session != null: session.close()
	session = null
