extends RefCounted
const Registry = preload("res://src/ai/sessions/controller_registry.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Events = preload("res://src/rules/observation/event_projector.gd")
const Decision = preload("res://src/presentation/controllers/decision_codec.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Rules = preload("res://src/rules/state/session_snapshot.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Writer = preload("res://src/rules/records/record_writer.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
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

func attach(value: RefCounted) -> void:
	if session != null: session.close()
	session = value
	controller_epoch += 1
	stopped = false
	_wait_request_id = ""
	decision_times_us.clear()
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
		var boundary: RefCounted = session.advance(budget)
		writer.note_advance(session, budget, String(boundary.status))
		if String(boundary.status) in ["ERROR", "SPEC_GAP"]:
			stopped = true
			return {"ok": false, "status": String(boundary.status), "error": String(boundary.error_code), "message": boundary.message}
		if String(boundary.status) != "NEED_INPUT": return {"ok": true, "status": String(boundary.status)}
	var request: RefCounted = session.pending_request()
	var controller: RefCounted = registry.controllers.get(request.seat_id)
	if controller == null: return {"ok": true, "status": "NEED_INPUT", "seat_id": request.seat_id}
	if controller.has_method("public_event_cursor") and not continuing_wait and controller.think_delay_ms > 0:
		_wait_request_id = String(request.request_id)
		_wait_deadline_ms = Time.get_ticks_msec() + int(controller.think_delay_ms)
		return {"ok": true, "status": "NEED_INPUT", "waiting": true}
	_wait_request_id = ""
	var observation := observe(request.seat_id)
	if controller.has_method("public_event_cursor"):
		var projected := Events.project(session.kernel, session.journal.events.slice(maxi(0, controller.public_event_cursor())), request.seat_id, "ai")
		if not projected.ok: return projected
		observation["public_events"] = projected.events
	var started_us := Time.get_ticks_usec()
	var choice: Dictionary = controller.choose(observation.duplicate(true), observation.pending_request.duplicate(true))
	decision_times_us.append(Time.get_ticks_usec() - started_us)
	if not choice.get("ok", false):
		stopped = true
		return choice
	if choice.get("waiting", false): return {"ok": true, "status": "NEED_INPUT"}
	var result := submit(request.seat_id, choice.payload, int(choice.get("epoch", controller_epoch)))
	# A failing automated strategy must not keep retrying the same bad answer.
	# Human drafts stay editable after validation rejects them.
	if not result.ok and not controller is Registry.Player: stopped = true
	return result

func submit(seat: int, payload: Dictionary, epoch: int) -> Dictionary:
	if session == null or stopped: return {"ok": false, "error": "RUNNER_STOPPED"}
	if epoch != controller_epoch: return {"ok": false, "error": "STALE_CONTROLLER_EPOCH"}
	var request: RefCounted = session.pending_request()
	if request == null or request.seat_id != seat: return {"ok": false, "error": "NOT_OWN_REQUEST"}
	var observation := observe(seat)
	var raw := Decision.encode(observation.pending_request, payload)
	var before := Full.summaries(session) if writer.requires_input_summaries else {}
	var request_digest := Canonical.digest(Rules._request_to_dict(request))
	var result: RefCounted = session.submit_decision(seat, raw)
	if not result.accepted:
		diagnostics.append({"seat_id": seat, "error": String(result.error_code), "message": result.message})
		return {"ok": false, "error": String(result.error_code), "message": result.message}
	writer.note_input(session, raw, result.decision, request_digest, before)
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
