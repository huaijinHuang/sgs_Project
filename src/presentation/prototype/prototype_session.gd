extends RefCounted
const Words = preload("res://src/presentation/prototype/prototype_words.gd")
## Only the detached seat-1 projection is exposed to the table.
const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Player = preload("res://src/presentation/controllers/player_controller.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const PublicAI = preload("res://src/ai/controllers/difficulty_ai_public_v12.gd")
const TeamAI = preload("res://src/ai/controllers/difficulty_ai_team_v13.gd")
const ChainAI = preload("res://src/ai/controllers/difficulty_ai_team_v14.gd")
const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
const LegacyAI9 = preload("res://src/ai/controllers/legacy/difficulty_ai_v9.gd")
const LegacyAI10 = preload("res://src/ai/controllers/legacy/difficulty_ai_v10.gd")
const LegacyAI11 = preload("res://src/ai/controllers/legacy/difficulty_ai_v11.gd")
const Selection = preload("res://src/presentation/controllers/selection_model.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const Modes = preload("res://src/data/mode_repository.gd")
## New matches expose two levels; archived controllers still restore their original level.
const NEW_GAME_DIFFICULTIES := ["normal", "hard"]
var runner: RefCounted
var selection: RefCounted = Selection.new()
var autoplay: bool = false
var level: String = "normal"
var delay_ms: int = 200
var slot: String = "res://.local/PlayablePrototype/slot1.json"
var events: Array = []
var _cursor: int = 0
var message: String = Words.text("prototype.117")
var player_seat: int = 1

func start(seed_value: int, seats: int, difficulty: String = "normal", hero_rows: Array = [], p_player_seat: int = 1, contract_skills: Dictionary = {}) -> bool:
	var mode_name := Modes.default_mode_id(seats, not contract_skills.is_empty())
	if mode_name == &"" or difficulty not in NEW_GAME_DIFFICULTIES: return false
	player_seat = p_player_seat if p_player_seat in range(1, seats + 1) else 1
	var value := Session.new()
	var heroes: Array = hero_rows.duplicate(true)
	if heroes.is_empty():
		for seat in range(1, seats + 1):
			heroes.append({"seat_id": seat, "hero_id": "prototype_test_%d" % seat,
				"label": Words.text("prototype.118") % seat, "max_health": 4})
	var originals: Array = []
	var tests: Array = []
	var catalog: RefCounted = load("res://src/data/hero_catalog.gd").new()
	catalog.load_default()
	for row in heroes:
		if catalog.find(str(row.hero_id)).is_empty(): tests.append(row)
		else: originals.append({"seat_id": row.seat_id, "hero_id": row.hero_id})
	var options := {"test_heroes": tests, "original_heroes": originals}
	if not contract_skills.is_empty():
		options["contract_skills"] = contract_skills
	if not value.create_default_test_f2_session(seed_value, seats, mode_name, options):
		message = value.setup_error
		value.close()
		return false
	if runner != null:
		save()
		runner.close()
	runner = Runner.new()
	runner.writer = Compact.new()
	level = difficulty
	autoplay = false
	for seat in range(1, seats + 1):
		var controller: RefCounted = Player.new() if seat == player_seat else _ai(mode_name)
		runner.registry.register(seat, controller)
	runner.attach(value)
	_cursor = 0
	events.clear()
	selection.expire()
	message = Words.text("prototype.119") % runner.session.kernel.seat_number(player_seat)
	step()
	return true

func _ai(mode_id: StringName) -> RefCounted:
	# New games adopt a challenger per mode after paired competition; restores
	# select the exact recorded version independently in ControllerRegistry.
	var use_v11_tactics := mode_id in Tactics.V11_TACTIC_MODES
	var result: RefCounted
	if mode_id == Modes.MODE_ID_2V2:
		result = ChainAI.new() if level == "normal" else TeamAI.new()
	elif use_v11_tactics: result = AI.new()
	else: result = PublicAI.new()
	result.configure(level, delay_ms)
	return result

func view() -> Dictionary:
	if runner == null: return {}
	var batch: Dictionary = runner.projected_batch(player_seat, _cursor)
	if not batch.get("ok", false): return {}
	_cursor = int(batch.end_seq)
	events.append_array(batch.events)
	if events.size() > 300: events = events.slice(events.size() - 300)
	var observation: Dictionary = batch.observation
	var request: Dictionary = observation.get("pending_request", {})
	if request.get("candidates_visible", false) and not autoplay:
		if selection.request.get("request_id", "") != request.get("request_id", ""):
			selection.bind(request)
	elif not selection.request.is_empty(): selection.expire()
	return observation

func human_waiting() -> bool:
	var observation := view()
	return not autoplay and observation.get("pending_request", {}).get("candidates_visible", false)

func step() -> Dictionary:
	if runner == null: return {"ok": true, "status": "LOBBY"}
	if human_waiting(): return {"ok": true, "status": "HUMAN_WAITING"}
	var result: Dictionary = runner.tick()
	if not result.get("ok", false): message = Words.text("prototype.120") + str(result.get("message", result.get("error", Words.text("prototype.121"))))
	view()
	return result

func submit(payload: Dictionary) -> Dictionary:
	if not human_waiting(): return {"ok": false, "message": Words.text("prototype.122")}
	selection.edit(payload)
	var preview: Dictionary = selection.preview(runner.session)
	if not preview.get("ok", false):
		message = Words.text("prototype.123") + str(preview.get("problem", Words.text("prototype.124")))
		return preview
	var controller: RefCounted = runner.registry.controllers[player_seat]
	controller.queue(payload, str(selection.request.request_id), runner.controller_epoch)
	var result: Dictionary = runner.tick()
	selection.complete(result.get("ok", false))
	message = Words.text("prototype.125") if result.get("ok", false) else Words.text("prototype.123") + str(result.get("message", Words.text("prototype.126")))
	view()
	return result

func toggle_autoplay() -> void:
	if runner == null: return
	autoplay = not autoplay
	runner.controller_epoch += 1
	runner.registry.register(player_seat, _ai(runner.session.state.mode_id) if autoplay else Player.new())
	selection.expire()
	message = (Words.text("prototype.127") if autoplay else Words.text("prototype.128")) % runner.session.kernel.seat_number(player_seat)
	view()

func save() -> Dictionary:
	if runner == null: return {"ok": false, "error": "NO_GAME"}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(slot.get_base_dir()))
	var result: Dictionary = runner.save_file(slot)
	message = Words.text("prototype.129") if result.ok else Words.text("prototype.130")
	return result

func load_saved() -> Dictionary:
	var candidate: RefCounted = runner if runner != null else Runner.new()
	if runner == null: candidate.writer = Compact.new()
	var result: Dictionary = candidate.load_file(slot)
	if not result.ok:
		if runner == null: candidate.close()
		message = Words.text("prototype.131")
		return result
	runner = candidate
	player_seat = 1
	for seat_id in runner.registry.controllers.keys():
		if runner.registry.controllers[seat_id] is Player:
			player_seat = int(seat_id)
			break
	var controller: RefCounted = runner.registry.controllers.get(player_seat)
	autoplay = not controller is Player
	for item in runner.registry.controllers.values():
		if item is AI or item is LegacyAI9 or item is LegacyAI10 or item is LegacyAI11:
			level = item.difficulty
			item.think_delay_ms = delay_ms
	selection.expire()
	_cursor = 0
	events.clear()
	message = Words.text("prototype.132")
	view()
	return result

func close() -> void:
	selection.expire()
	if runner != null: runner.close()
	runner = null
