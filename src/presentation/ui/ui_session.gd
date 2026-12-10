extends "res://src/presentation/prototype/prototype_session.gd"
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const AudioPalette = preload("res://src/presentation/ui/audio_palette.gd")
const SnapshotFiles = preload("res://src/rules/records/snapshot_codec.gd")
const RngService = preload("res://src/rules/randomness/rng_service.gd")
const ContractSkills = preload("res://src/data/contract_skill_pool.gd")
const ContractDraft = preload("res://src/ai/contract_draft.gd")
const FENGJIUGE := "fengjiuge"
const IDENTITY_NOTES := ["", "loyalist", "rebel", "spy"]
var identity_notes: Dictionary = {}
# Personal auto-pass choices belong to one use, including its nested counters.
var nullify_pass_tricks: Dictionary = {}
var opening: Dictionary = {}
var candidates: Array = []
var selected_hero: String = ""
var skill_candidates: Array = []
var selected_skill: String = ""
var _contract_pool: Array = []
var dev_heroes_enabled: bool = false
var speed: int = 3
var effects_enabled: bool = true
var hero_dynamics_enabled: bool = true
var fangfei_skin: String = ""
var sound_enabled: bool = true
var sound_volume: float = 0.65
var sound_style: String = AudioPalette.DEFAULT
const DELAYS := [1800, 1400, 1000, 650, 350]
const SETTINGS_PATH := "res://.local/UIInteraction/settings.json"

func _init() -> void:
	if OS.has_feature("android"): slot = "user://saves/slot1.json"
	delay_ms = DELAYS[2]
	if FileAccess.file_exists(_settings_path()):
		var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(_settings_path()))
		if value is Dictionary:
			dev_heroes_enabled = bool(value.get("dev_heroes_enabled", false))
			set_speed(int(value.get("ai_speed", 3)), false)
			effects_enabled = bool(value.get("effects_enabled", true))
			hero_dynamics_enabled = bool(value.get("hero_dynamics_enabled", true))
			set_fangfei_skin(str(value.get("fangfei_skin", "")), false)
			sound_enabled = bool(value.get("sound_enabled", true))
			sound_volume = clampf(float(value.get("sound_volume", 0.65)), 0, 1)
			sound_style = AudioPalette.resolve(str(value.get("sound_style", AudioPalette.DEFAULT)))

func prepare(seed_value: int, seats: int, difficulty: String, p_player_seat: int = 0, contract: bool = false) -> bool:
	cancel_opening()
	var mode_id := Modes.default_mode_id(seats, contract)
	if mode_id == &"" or difficulty not in NEW_GAME_DIFFICULTIES: return false
	if contract:
		var catalog := Pool.Catalog.new()
		if not catalog.load_default(): return false
		_contract_pool = ContractSkills.available(catalog)
	var rows := Pool.shuffled(seed_value, true, dev_heroes_enabled)
	if rows.size() < maxi(5, seats): return false
	var probe := Session.new()
	# Contract variants share their base mode's identities, before any skills are chosen.
	if not probe.create_default_test_f2_session(seed_value, seats, Modes.default_mode_id(seats)):
		probe.close()
		return false
	var target_seat: int = p_player_seat
	if target_seat < 1 or target_seat > seats:
		if seats in [3, 4]:
			var seat_rng := RngService.new()
			seat_rng.initialize(seed_value)
			target_seat = seat_rng.next_int_in_range(1, seats)
		else:
			target_seat = 1
	var solo_seats: Array = []
	for camp_seats in probe.kernel.rules_query().alive_seats_by_camp().values():
		if camp_seats.size() == 1:
			solo_seats.append(int(camp_seats[0]))
	var projection := Observe.build(probe.kernel, target_seat)
	var own: Dictionary = {}
	for player in projection.players:
		if int(player.seat_id) == target_seat:
			own = player
			break
	if own.is_empty() and not projection.players.is_empty():
		own = projection.players[0]
	var lord: Dictionary = {}
	var fengjiuge_excluded_seat := -1
	for player in projection.players:
		if player.get("is_lord", false):
			lord = {"seat_id": player.seat_id, "seat_number": player.seat_number}
			if StringName(player.identity_id) in [Modes.IDENTITY_LORD, Modes.IDENTITY_LANDLORD]:
				fengjiuge_excluded_seat = int(player.seat_id)
	opening = {"seed": seed_value, "seats": seats, "difficulty": difficulty,
		"identity": own.identity_id, "seat_number": own.seat_number, "player_seat": target_seat, "lord": lord,
		"rows": rows, "mode_id": mode_id, "contract": contract, "solo_seats": solo_seats,
		"fengjiuge_excluded_seat": fengjiuge_excluded_seat}
	# 主公和地主跳过凤九歌，从同一武将池顺序补足五名候选。
	var eligible := rows if target_seat != fengjiuge_excluded_seat else rows.filter(func(hero: Dictionary):
		return hero.hero_id != FENGJIUGE)
	candidates = eligible.slice(0, 5)
	# 独立阵营席位仍可手选凤九歌，首选优先推荐其他武将。
	if solo_seats.has(target_seat) and candidates[0].hero_id == FENGJIUGE:
		candidates.append(candidates.pop_front())
	if contract:
		skill_candidates = ContractSkills.offer(_contract_pool, {}, seed_value, target_seat)
	probe.close()
	return true

func choose_hero(id: String) -> bool:
	for hero in candidates:
		if hero.hero_id == id:
			selected_hero = id
			if opening.get("contract", false):
				skill_candidates = ContractSkills.offer(_contract_pool, hero, int(opening.seed), int(opening.player_seat))
				if not skill_candidates.any(func(skill: Dictionary): return skill.skill_id == selected_skill):
					selected_skill = ""
			return true
	return false

func choose_skill(id: String) -> bool:
	if not skill_candidates.any(func(skill: Dictionary): return skill.skill_id == id): return false
	selected_skill = id
	return true

func can_confirm_hero() -> bool:
	return selected_hero != "" and (not opening.get("contract", false) or selected_skill != "")

func confirm_hero() -> bool:
	if opening.is_empty() or not can_confirm_hero(): return false
	var chosen := Pool.find(selected_hero)
	if chosen.is_empty(): return false
	var target_seat: int = int(opening.get("player_seat", 1))
	var heroes: Array = []
	var contract_skills := {}
	var others: Array = opening.rows.duplicate(true)
	for index in range(others.size() - 1, -1, -1):
		if others[index].hero_id == selected_hero: others.remove_at(index)
	var fengjiuge_excluded_seat := int(opening.fengjiuge_excluded_seat)
	for seat in range(1, int(opening.seats) + 1):
		if seat != target_seat and others[0].hero_id == FENGJIUGE:
			if seat == fengjiuge_excluded_seat and others.size() == 1:
				return false
			if seat == fengjiuge_excluded_seat or opening.solo_seats.has(seat):
				others.append(others.pop_front())
		var hero: Dictionary = chosen if seat == target_seat else others.pop_front()
		heroes.append({"seat_id": seat, "hero_id": hero.hero_id, "label": hero.label, "max_health": hero.max_health, "faction_id": hero.get("faction_id", ""), "gender": hero.get("gender", 0)})
		if opening.contract:
			var offer := ContractSkills.offer(_contract_pool, hero, int(opening.seed), seat)
			if offer.size() != ContractSkills.OFFER_COUNT: return false
			contract_skills[seat] = selected_skill if seat == target_seat else ContractDraft.choose(offer, hero, opening.mode_id, seat)
	# Reconstruct via the existing factory, with the SAME seed and no RNG consumed by UI selection.
	var result := start(int(opening.seed), int(opening.seats), str(opening.difficulty), heroes, target_seat, contract_skills)
	if result: cancel_opening()
	return result

func cancel_opening() -> void:
	opening.clear()
	candidates.clear()
	selected_hero = ""
	skill_candidates.clear()
	selected_skill = ""
	_contract_pool.clear()

func start(seed_value: int, seats: int, difficulty: String = "normal", hero_rows: Array = [], p_player_seat: int = 1, contract_skills: Dictionary = {}) -> bool:
	var result := super.start(seed_value, seats, difficulty, hero_rows, p_player_seat, contract_skills)
	if result:
		identity_notes.clear()
		nullify_pass_tricks.clear()
	return result

func pass_remaining_nullify(request_id: String) -> Dictionary:
	var observation := view()
	var request: Dictionary = observation.get("pending_request", {})
	var frame_id := int(observation.get("nullify_window", {}).get("trick_frame_id", -1))
	if autoplay or not request.get("candidates_visible", false) or request.get("request_id", "") != request_id or request.get("context", {}).get("reason", "") != "nullify_window" or frame_id < 0:
		return {"ok": false, "error": "STALE_NULLIFY_REQUEST"}
	var result := submit({"pass": true})
	if result.get("ok", false): nullify_pass_tricks[frame_id] = true
	return result

func _find_nullify_window_info(observation: Dictionary, request: Dictionary) -> Dictionary:
	var reason := str(request.get("context", {}).get("reason", ""))
	if reason == "nullify_window":
		var window: Dictionary = observation.get("nullify_window", {})
		if not window.is_empty(): return window
	var ctx: Dictionary = request.get("context", {})
	if ctx.get("original_reason", "") == "nullify_window":
		var trick_id: int = int(ctx.get("trick_frame_id", -1))
		var target_id: int = int(ctx.get("target_seat_id", -1))
		if trick_id >= 0 and target_id >= 0:
			return {"trick_frame_id": trick_id, "target_seat_id": target_id}
	for suspended in observation.get("suspended_nullify_windows", []):
		return suspended
	if runner != null and runner.session != null:
		var kernel: RefCounted = runner.session.kernel if "kernel" in runner.session and runner.session.kernel != null else runner.session
		var top_frame: RefCounted = kernel.stack.top()
		if top_frame != null and top_frame.local.has("original_request"):
			var orig: Dictionary = top_frame.local.get("original_request", {})
			if orig.get("context", {}).get("reason", "") == "nullify_window":
				var nullify_frame: RefCounted = kernel.stack.find(int(orig.get("frame_id", -1)))
				if nullify_frame != null:
					var current: RefCounted = nullify_frame.current_scope()
					if current != null:
						var origin: RefCounted = current
						while origin != null and int(origin.parent_scope_id) > 0:
							origin = kernel.scope(int(origin.parent_scope_id))
						return {
							"trick_frame_id": int(origin.owner_frame_id) if origin != null else -1,
							"target_seat_id": int(current.affected_seat_id),
						}
	return {}

func auto_pass_decision(observation: Dictionary) -> Dictionary:
	if autoplay: return {}
	var request: Dictionary = observation.get("pending_request", {})
	if not request.get("candidates_visible", false): return {}
	var reason := str(request.get("context", {}).get("reason", ""))
	if reason == "nullify_window":
		var window: Dictionary = _find_nullify_window_info(observation, request)
		if int(window.get("target_seat_id", -1)) != player_seat and nullify_pass_tricks.has(int(window.get("trick_frame_id", -1))):
			return {"pass": true}
	elif reason in ["wuyong_tiewan_response", "longgong_sangong"]:
		var ctx: Dictionary = request.get("context", {})
		var is_nullify: bool = str(ctx.get("original_reason", "")) == "nullify_window"
		if not is_nullify and runner != null and runner.session != null:
			var kernel: RefCounted = runner.session.kernel if "kernel" in runner.session and runner.session.kernel != null else runner.session
			var top_frame: RefCounted = kernel.stack.top()
			if top_frame != null and top_frame.local.has("original_request"):
				var orig: Dictionary = top_frame.local.get("original_request", {})
				is_nullify = str(orig.get("context", {}).get("reason", "")) == "nullify_window"
		if is_nullify:
			var window: Dictionary = _find_nullify_window_info(observation, request)
			if int(window.get("target_seat_id", -1)) != player_seat and nullify_pass_tricks.has(int(window.get("trick_frame_id", -1))):
				return {"option": "自行响应"}
	return {}

func auto_pass_nullify(observation: Dictionary) -> bool:
	return not auto_pass_decision(observation).is_empty()

func step() -> Dictionary:
	if runner != null and not nullify_pass_tricks.is_empty():
		var decision := auto_pass_decision(view())
		var loop_guard := 0
		var last_result: Dictionary = {}
		while not decision.is_empty() and loop_guard < 10:
			loop_guard += 1
			last_result = submit(decision)
			if not last_result.get("ok", false) or runner == null or runner.stopped:
				return last_result
			decision = auto_pass_decision(view())
		if loop_guard > 0:
			return last_result
	return super.step()

func _prune_nullify_pass_tricks() -> void:
	if nullify_pass_tricks.is_empty(): return
	var active := {}
	if runner != null and runner.session.state.victory == null:
		for frame in runner.session.state.frames:
			if not frame.done: active[int(frame.frame_id)] = true
	for frame_id in nullify_pass_tricks.keys():
		if not active.has(frame_id): nullify_pass_tricks.erase(frame_id)

func close() -> void:
	nullify_pass_tricks.clear()
	super.close()

func set_identity_note(seat: int, identity: String) -> bool:
	if runner == null or identity not in IDENTITY_NOTES or seat == player_seat: return false
	# Personal notes use only the player's public projection, never real hidden roles.
	for player in view().get("players", []):
		if int(player.seat_id) != seat: continue
		if str(player.identity_id) != "": return false
		if identity == "": identity_notes.erase(seat)
		else: identity_notes[seat] = identity
		return true
	return false

func save() -> Dictionary:
	if runner == null: return {"ok": false, "error": "NO_GAME"}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(slot.get_base_dir()))
	var data: Dictionary = runner.snapshot()
	# Personal UI preferences stay outside rule/controller state and public logs.
	_prune_nullify_pass_tricks()
	data["presentation"] = {"identity_notes": identity_notes.duplicate(), "nullify_pass_tricks": nullify_pass_tricks.keys()}
	var result: Dictionary = SnapshotFiles.write_file(slot, data)
	message = Words.text("prototype.129") if result.ok else Words.text("prototype.130")
	return result

func load_saved() -> Dictionary:
	var result := super.load_saved()
	if not result.get("ok", false): return result
	identity_notes.clear()
	nullify_pass_tricks.clear()
	var saved: Dictionary = SnapshotFiles.read_file(slot)
	var data: Variant = saved.get("value", {})
	if data is Dictionary and data.get("presentation") is Dictionary:
		var tricks: Variant = data.presentation.get("nullify_pass_tricks", [])
		if tricks is Array:
			for frame_id in tricks:
				if (frame_id is int or frame_id is float) and int(frame_id) >= 0: nullify_pass_tricks[int(frame_id)] = true
		_prune_nullify_pass_tricks()
		var notes: Variant = data.presentation.get("identity_notes", {})
		if notes is Dictionary:
			for seat in notes:
				if str(seat).is_valid_int() and notes[seat] is String:
					set_identity_note(int(str(seat)), notes[seat])
	return result

func view() -> Dictionary:
	_prune_nullify_pass_tricks()
	var observation: Dictionary = super.view()
	var victory: Dictionary = observation.get("victory", {})
	if victory.get("finished", false):
		# The terminal result already publicly reveals everyone. Apply it to the
		# detached UI rows, without changing rule-owned identity_reveal flags.
		var revealed := {}
		for row in victory.get("revealed_identities", []): revealed[int(row.seat_id)] = row
		for player in observation.get("players", []):
			if revealed.has(int(player.seat_id)):
				player.identity_id = revealed[int(player.seat_id)].identity_id
				player.camp_id = revealed[int(player.seat_id)].camp_id
	return observation

func set_speed(value: int, persist: bool = true) -> void:
	speed = clampi(value, 1, 5)
	delay_ms = DELAYS[speed - 1]
	if runner != null: runner.set_presentation_delay(delay_ms)
	if persist:
		_save_settings()

func set_effects_enabled(value: bool, persist: bool = true) -> void:
	effects_enabled = value
	if persist: _save_settings()

func set_dev_heroes_enabled(value: bool, persist: bool = true) -> void:
	dev_heroes_enabled = value
	if persist: _save_settings()

func set_hero_dynamics_enabled(value: bool, persist: bool = true) -> void:
	hero_dynamics_enabled = value
	if persist: _save_settings()

func _settings_path() -> String:
	return "user://settings/ui.json" if OS.has_feature("android") else SETTINGS_PATH

func set_fangfei_skin(value: String, persist: bool = true) -> void:
	if value not in ["", "real", "divine", "dynamic"]: return
	fangfei_skin = value
	if persist: _save_settings()

func _save_settings() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_settings_path().get_base_dir()))
	var file := FileAccess.open(_settings_path(), FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify({"ai_speed": speed, "effects_enabled": effects_enabled, "hero_dynamics_enabled": hero_dynamics_enabled, "fangfei_skin": fangfei_skin, "sound_enabled": sound_enabled, "sound_volume": sound_volume, "sound_style": sound_style, "dev_heroes_enabled": dev_heroes_enabled}))

func set_sound(on: bool, gain: float, persist: bool = true) -> void:
	sound_enabled = on
	sound_volume = clampf(gain, 0, 1)
	if persist: _save_settings()

func set_sound_style(value: String, persist: bool = true) -> void:
	sound_style = AudioPalette.resolve(value)
	if persist: _save_settings()
