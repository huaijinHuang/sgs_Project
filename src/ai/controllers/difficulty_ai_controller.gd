## F6 / AUTH-B-STAGE-001. Detached visible data only; no rule object or RNG.
## v12 retains the v11 tactics and tightens response and finishing decisions.
extends RefCounted
const Base = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
const Fengjiuge = preload("res://src/ai/controllers/fengjiuge_tactics.gd")
const Wuyong = preload("res://src/ai/controllers/wuyong_tactics.gd")
const Wushuai = preload("res://src/ai/controllers/wushuai_tactics.gd")
const POLICY_ID := "difficulty-visible"
const POLICY_VERSION := "12"
const DIFFICULTIES := ["easy", "normal", "hard", "hash"]
const ATTACKS := ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", Tactics.BORROWED_SWORD]
## Damage causes that the source deliberately caused. Chain conduction and skill
## side effects are not evidence about the source's identity.
const INTENTIONAL_DAMAGE_CAUSES := ["slash", "vision_slash", "duel", "juedou", "huogong", "nanmanruqin", "wanjianqifa", "quanjian"]
const HOSTILE_TO_LORD_DEFS := ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", "nanmanruqin", "wanjianqifa"]
const HELPFUL_TO_LORD_DEFS := ["tao", "wuzhongshengyou", "taoyuanjieyi"]

var difficulty: String = "normal"
var think_delay_ms: int = 0
var decisions: int = 0
var event_cursor: int = 0
## Signed evidence about other seats from public events. Positive = acted against
## the lord (rebel leaning), negative = acted for the lord (lord leaning).
var lord_tendency: Dictionary = {}
var cancelled_actions: Dictionary = {}
var last_attempted_action: String = ""
var last_attempted_state_key: String = ""
var _action_cache: Variant = null
var fengjiuge_strategy_enabled := true
var fengjiuge_counter_enabled := true
var fengjiuge_floor_enabled := true
var fengjiuge_transition_enabled := true
var wuyong_strategy_enabled := true
var wushuai_strategy_enabled := true
var wushuai_counter_enabled := true

static func _is_black_suit(suit: int) -> bool:
	return suit == CardEnums.Suit.SPADE or suit == CardEnums.Suit.CLUB

static func _is_red_suit(suit: int) -> bool:
	return suit == CardEnums.Suit.HEART or suit == CardEnums.Suit.DIAMOND

func configure(level: String, delay_ms: int = 0) -> bool:
	if level not in DIFFICULTIES or delay_ms < 0 or delay_ms > 60000: return false
	difficulty = level
	think_delay_ms = delay_ms
	return true

func public_event_cursor() -> int:
	return event_cursor

func _state_key(observation: Dictionary) -> String:
	var turn: Dictionary = observation.get("turn", {})
	var t_num := int(turn.get("turn_number", 0))
	var p_idx := int(turn.get("phase_index", 0))
	var t_seat := int(turn.get("turn_seat_id", 0))
	var round_num := int(observation.get("round", 0))
	var obs_seat := int(observation.get("observer_seat_id", -1))
	var own := _player(obs_seat, observation)
	var hp := int(own.get("health", 0))
	var max_hp := int(own.get("max_health", 0))
	var ren := int(own.get("ren_count", 0))
	var hand_ids: Array = observation.get("own_hand_card_ids", []).duplicate()
	hand_ids.sort()

	var own_eq: Array = []
	for eq in own.get("equipment", []):
		own_eq.append(str(eq.get("definition_id", eq.get("card_id", ""))))
	own_eq.sort()
	var own_flags: Array = own.get("flags", []).duplicate()
	own_flags.sort()

	var player_states: Array = []
	for p in observation.get("players", []):
		var seat := int(p.get("seat_id", -1))
		var alive: bool = p.get("alive", false)
		var php := int(p.get("health", 0))
		var phand := int(p.get("hand_count", 0))
		var peq: Array = []
		for eq in p.get("equipment", []):
			peq.append(str(eq.get("definition_id", eq.get("card_id", ""))))
		peq.sort()
		var pflags: Array = p.get("flags", []).duplicate()
		pflags.sort()
		player_states.append("%d:%d:%d:%d:%s:%s" % [seat, 1 if alive else 0, php, phand, str(peq), str(pflags)])
	player_states.sort()

	return "%d:%d:%d:%d:%d:%d:%d:%d:%s:%s:%s:%s" % [
		round_num, t_num, p_idx, t_seat, obs_seat, hp, max_hp, ren,
		str(hand_ids), str(own_eq), str(own_flags), str(player_states)
	]

func choose(observation: Dictionary, request: Dictionary) -> Dictionary:
	if not observation.get("ok", false) or not request.get("candidates_visible", false): return {"ok": false, "error": "NOT_OWN_REQUEST"}
	var mode_id := StringName(observation.get("mode_id", ""))
	if not Modes.has_public_camps(mode_id) and mode_id not in [Modes.MODE_ID_5, Modes.MODE_ID_8]: return {"ok": false, "error": "UNSUPPORTED_AI_MODE"}
	_learn(observation)
	var reason_token := str(request.get("context", {}).get("reason", ""))
	if fengjiuge_strategy_enabled and reason_token in Fengjiuge.CHOICES:
		decisions += 1
		return Fengjiuge.decision(self, observation, request)
	if wushuai_strategy_enabled and reason_token in Wushuai.CHOICES:
		decisions += 1
		return Wushuai.decision(self, observation, request)
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled:
		request = Fengjiuge.filter_floor_candidates(self, request, observation)
	if fengjiuge_strategy_enabled:
		request = Fengjiuge.guardian_followup_request(self, request, observation)
	if wushuai_counter_enabled:
		request = Wushuai.filter_request(self, request, observation)
	if wuyong_strategy_enabled and difficulty in ["normal", "hard"]:
		request = Wuyong.prepare_request(self, observation, request)

	var cur_key := _state_key(observation)
	if last_attempted_state_key != "" and cur_key != last_attempted_state_key:
		cancelled_actions.clear()

	var kind := str(request.get("kind_token", ""))
	var payload := {"kind": kind}
	match kind:
		"CHOOSE_ACTION":
			var actions: Array = request.get("actions", [])
			var candidates: Array = []
			_action_cache = {}
			for action in actions:
				var aname := str(action.get("name", ""))
				if cancelled_actions.get(aname, "") == cur_key:
					continue
				if not _harms_known_friend(action, observation): candidates.append(action)
			# A voluntary play window can always end instead of forcing a friendly hit.
			if candidates.is_empty():
				for action in actions:
					if str(action.get("name", "")) == "pass":
						candidates.append(action)
						break
			# Never dead-end on a full veto: fall back to every legal action.
			if candidates.is_empty(): candidates = actions
			if candidates.is_empty():
				_action_cache = null
				return {"ok": false, "error": "NO_SAFE_LEGAL_ACTION"}
			var action: Dictionary = candidates[0]
			var best_score := _score_candidate(action, observation, request)
			for index in range(1, candidates.size()):
				var candidate: Dictionary = candidates[index]
				var value := _score_candidate(candidate, observation, request)
				if value > best_score or (value == best_score and _key(candidate) < _key(action)):
					action = candidate
					best_score = value
			_action_cache = null
			payload["action_kind"] = action.get("name", "")
			for key in ["card_id", "targets", "effect_scope_id", "forced_slash_target_seat_id"]:
				if action.has(key):
					payload[key] = action[key].duplicate() if key == "targets" else action[key]
			if payload.action_kind == "use_vision_slash":
				var cost: Array = Wushuai.non_converted_unmarked_hand(observation) if wushuai_counter_enabled else observation.get("own_hand_card_ids", []).duplicate()
				if not wushuai_counter_enabled:
					for face in observation.get("own_hand", []):
						if face.get("converted", false): cost.erase(face.card_id)
				_sort_cards(cost, observation, false)
				if cost.size() < 2: return {"ok": false, "error": "VISION_COST_MISSING"}
				payload["card_ids"] = cost.slice(0, 2)
			if payload.action_kind == "pass":
				last_attempted_action = ""
				last_attempted_state_key = ""
			else:
				last_attempted_action = payload.action_kind
				last_attempted_state_key = cur_key
		"CHOOSE_CARDS":
			var cards: Array = request.get("card_candidates", []).duplicate()
			var minimum := int(request.get("min_count", 0))
			var maximum := int(request.get("max_count", 0))
			var reason := str(request.get("context", {}).get("reason", ""))
			if request.get("can_pass", false) and (_pass_cards(reason, observation, request) or cards.size() < minimum):
				payload["pass"] = true
				if last_attempted_action != "" and reason in ["wuyong_songyoufeng_cards", "action_cost"]:
					cancelled_actions[last_attempted_action] = last_attempted_state_key
			else:
				if cards.size() < minimum: return {"ok": false, "error": "NO_LEGAL_CARDS"}
				if reason == "pin_dian_submit" and difficulty in ["normal", "hard"]:
					cards.sort_custom(func(a: int, b: int) -> bool:
						var ra := int(_face(a, observation).get("rank", 0))
						var rb := int(_face(b, observation).get("rank", 0))
						return ra > rb if ra != rb else a < b)
				elif reason == "wuyong_songyoufeng_cards":
					payload["card_ids"] = cards.slice(0, maxi(minimum, 1))
				elif reason == "wuyong_yinren_cards":
					payload["card_ids"] = cards
				elif reason == "qinbaisheng_hunya" and difficulty in ["normal", "hard"]:
					_sort_cards(cards, observation, false)
					var charges := _fist_charges(observation)
					var count := 1
					while count < mini(charges, mini(maximum, cards.size())) and _card_value(int(cards[count]), observation) < 30.0:
						count += 1
					payload["card_ids"] = cards.slice(0, count)
				elif reason == "landlord_bahu_judgment" and difficulty in ["normal", "hard"]:
					cards.sort_custom(func(a: int, b: int) -> bool:
						var va := _judgment_removal_value(a, observation)
						var vb := _judgment_removal_value(b, observation)
						return va > vb if va != vb else a < b)
				else:
					_sort_cards(cards, observation, reason in ["harvest_choose", "fairy_fanghua_pick"])
				if not payload.has("card_ids"):
					payload["card_ids"] = cards.slice(0, mini(cards.size() if maximum < 0 else maximum, maxi(minimum, 1)))
		"CHOOSE_TARGETS":
			var targets: Array = request.get("target_candidates", []).duplicate()
			var reason := str(request.get("context", {}).get("reason", ""))
			if reason in ["qinbaisheng_quanjian", "wuyong_songyoufeng_target", "qihai_huang_target"]:
				targets = targets.filter(func(seat: int): return not _known_friend(seat, observation) and not _is_target_card_protected(seat, observation))
				if targets.is_empty():
					if last_attempted_action != "":
						cancelled_actions[last_attempted_action] = last_attempted_state_key
					return {"ok": true, "payload": {"kind": kind, "targets": []}}
			var minimum := int(request.get("min_targets", 0))
			if targets.size() < minimum:
				if last_attempted_action != "":
					cancelled_actions[last_attempted_action] = last_attempted_state_key
				return {"ok": false, "error": "NO_LEGAL_TARGETS"}
			if reason == "mingge":
				targets = targets.filter(func(seat: int): return _mingge_target(seat, observation))
				if targets.is_empty():
					cancelled_actions["mingge"] = last_attempted_state_key
					return {"ok": true, "payload": {"kind": kind, "targets": []}}
				targets.sort_custom(func(a: int, b: int): return _target_score(a, observation) > _target_score(b, observation))
				payload["targets"] = targets.slice(0, mini(targets.size(), int(request.get("max_targets", 1))))
			elif reason == "honglian_guangyin_target":
				targets.sort_custom(func(a: int, b: int): return _relation(a, observation) < _relation(b, observation))
			elif reason == "qihai_huang_target":
				var cards: Array = observation.get("own_hand_card_ids", []).duplicate()
				_sort_cards(cards, observation, false)
				var own := _player(int(observation.observer_seat_id), observation)
				var extras := cards.slice(int(own.get("hu_count", 0)))
				targets.sort_custom(func(a: int, b: int): return _huang_value(a, observation, extras) > _huang_value(b, observation, extras))
			elif reason == "qinbaisheng_quanjian":
				targets.sort_custom(func(a: int, b: int): return _quanjian_value(a, observation) > _quanjian_value(b, observation))
			elif reason == "honglian_mingjia":
				targets.sort_custom(func(a: int, b: int): return int(_player(a, observation).get("health", 0)) > int(_player(b, observation).get("health", 0)))
			else: targets.sort_custom(func(a: int, b: int) -> bool: return _target_score(a, observation) > _target_score(b, observation) if _target_score(a, observation) != _target_score(b, observation) else a < b)
			if not payload.has("targets"):
				payload["targets"] = targets.slice(0, minimum)
		"CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE":
			var options: Array = request.get("options", []).duplicate()
			options.sort()
			if options.is_empty():
				if not request.get("can_pass", false): return {"ok": false, "error": "NO_LEGAL_OPTIONS"}
				payload["pass"] = true
				if last_attempted_action != "" and not str(request.get("context", {}).get("reason", "")).begins_with("inserted_"):
					cancelled_actions[last_attempted_action] = last_attempted_state_key
			else:
				var opt: Variant = _option(options, request, observation)
				if str(opt) in ["pass", "放弃", "自行响应"] and last_attempted_action != "" and not str(request.get("context", {}).get("reason", "")).begins_with("inserted_"):
					cancelled_actions[last_attempted_action] = last_attempted_state_key
				payload["option"] = opt
				if kind == "JUDGMENT_CHOICE": payload["rank"] = clampi(1, int(request.get("context", {}).get("rank_min", 1)), int(request.get("context", {}).get("rank_max", 13)))
		_: return {"ok": false, "error": "UNKNOWN_REQUEST:" + kind}
	decisions += 1
	return {"ok": true, "payload": payload}

## Public-information belief update. `lord_tendency` keeps signed evidence per seat:
## positive = acted against the lord (rebel leaning), negative = acted for the lord.
func _learn(observation: Dictionary) -> void:
	if Modes.has_public_camps(StringName(observation.get("mode_id", ""))):
		for event in observation.get("public_events", []):
			var seq := int(event.get("seq", 0))
			if seq > event_cursor: event_cursor = seq
		return
	var lord := -1
	var observer := int(observation.get("observer_seat_id", -1))
	for player in observation.get("players", []):
		if player.get("is_lord", false): lord = int(player.seat_id)
	if difficulty in ["easy", "normal"]:
		_learn_legacy(observation, lord, observer)
		return
	for event in observation.get("public_events", []):
		var seq := int(event.get("seq", 0))
		if seq <= event_cursor: continue
		var etype := str(event.get("type", ""))
		var data: Dictionary = event.get("payload", {})
		var actor := int(data.get("source_seat_id", data.get("seat_id", -1)))
		var target := int(data.get("target_seat_id", data.get("seat_id", -1)))
		var cause := str(data.get("cause", ""))
		var intentional := cause == "" or cause in INTENTIONAL_DAMAGE_CAUSES
		if fengjiuge_strategy_enabled and fengjiuge_counter_enabled:
			if etype == "DAMAGE_APPLIED" and intentional:
				target = int(data.get("original_target_seat_id", target))
			elif etype == "PHASE_ACTION" and data.get("action", "") == "mingge_level" and int(data.get("level", 0)) == 3:
				lord_tendency.erase(target)
		if wushuai_counter_enabled and etype == "PHASE_ACTION":
			if data.get("action", "") == "wu_grant" and data.get("skill", "") == "龙兴":
				lord_tendency.erase(actor)
			elif data.get("action", "") == "wu_rumeng":
				lord_tendency.erase(target)
		if actor > 0 and actor != observer and actor != target:
			# Direct evidence about the lord's wellbeing is the strongest signal.
			if target == lord:
				if etype == "DAMAGE_APPLIED":
					_adjust(actor, 2 if intentional else 1)
				elif etype in ["HEALTH_RECOVERED", "DYING_RESCUED"]:
					_adjust(actor, -2)
			# Indirect evidence: how the actor treats players already leaning to a side.
			var target_belief := int(lord_tendency.get(target, 0))
			if etype == "DAMAGE_APPLIED" and intentional:
				if target_belief >= 5:
					_adjust(actor, -1)
				elif target_belief <= -5:
					_adjust(actor, 1)
			elif etype in ["HEALTH_RECOVERED", "DYING_RESCUED"]:
				if target_belief >= 5:
					_adjust(actor, 1)
				elif target_belief <= -5:
					_adjust(actor, -1)
		if etype == "CARD_USED" and actor > 0 and actor != observer and actor != lord:
			var definition := str(data.get("definition_id", ""))
			var targets: Array = data.get("targets", [])
			if targets.has(lord):
				if definition in HOSTILE_TO_LORD_DEFS:
					if definition not in ["sha", "huosha", "leisha", "juedou", "huogong"]:
						_adjust(actor, 2)
				elif definition in HELPFUL_TO_LORD_DEFS:
					_adjust(actor, -1)
		event_cursor = seq

## v6-compatible coarse evidence for easy/normal: only damage/recovery on the lord.
func _learn_legacy(observation: Dictionary, lord: int, observer: int) -> void:
	for event in observation.get("public_events", []):
		var seq := int(event.get("seq", 0))
		if seq <= event_cursor: continue
		var etype := str(event.get("type", ""))
		var data: Dictionary = event.get("payload", {})
		var actor := int(data.get("source_seat_id", data.get("seat_id", -1)))
		var target := int(data.get("target_seat_id", data.get("seat_id", -1)))
		if fengjiuge_strategy_enabled and fengjiuge_counter_enabled:
			if etype == "DAMAGE_APPLIED" and str(data.get("cause", "")) != "chain_conduction":
				target = int(data.get("original_target_seat_id", target))
			elif etype == "PHASE_ACTION" and data.get("action", "") == "mingge_level" and int(data.get("level", 0)) == 3:
				lord_tendency.erase(target)
		if wushuai_counter_enabled and etype == "PHASE_ACTION":
			if data.get("action", "") == "wu_grant" and data.get("skill", "") == "龙兴":
				lord_tendency.erase(actor)
			elif data.get("action", "") == "wu_rumeng":
				lord_tendency.erase(target)
		if actor > 0 and actor != target and actor != observer and target == lord:
			var delta := 2 if etype == "DAMAGE_APPLIED" else -2 if etype in ["HEALTH_RECOVERED", "DYING_RESCUED"] else 0
			if delta != 0: _adjust(actor, delta)
		event_cursor = seq

func _adjust(seat: int, delta: int) -> void:
	if seat <= 0 or seat > 8 or delta == 0: return
	lord_tendency[seat] = clampi(int(lord_tendency.get(seat, 0)) + delta, -12, 12)

func _player(seat: int, observation: Dictionary) -> Dictionary:
	for player in observation.get("players", []):
		if int(player.get("seat_id", -1)) == seat: return player
	return {}

func _remaining_role_count(role: String, observation: Dictionary) -> int:
	var mode := str(observation.get("mode_id", ""))
	var total := 0
	if mode == "classic_identity_5":
		if role == "lord": total = 1
		elif role == "loyalist": total = 1
		elif role == "rebel": total = 2
		elif role == "spy": total = 1
	elif mode == "classic_identity_8":
		if role == "lord": total = 1
		elif role == "loyalist": total = 2
		elif role == "rebel": total = 4
		elif role == "spy": total = 1
	elif Modes.is_team_mode(StringName(mode)):
		if role in ["team_a", "camp_team_a", "team_b", "camp_team_b"]: total = 2
	var known := 0
	var own := _player(int(observation.get("observer_seat_id", -1)), observation)
	if str(own.get("identity_id", "")) == role: known += 1
	for p in observation.get("players", []):
		if int(p.get("seat_id", -1)) == int(observation.get("observer_seat_id", -1)): continue
		if str(p.get("identity_id", "")) == role: known += 1
	return maxi(0, total - known)

func _visible_distance(from_seat: int, to_seat: int, observation: Dictionary) -> int:
	if from_seat == to_seat: return 0
	var alive_seats: Array = []
	for p in observation.get("players", []):
		if p.get("alive", false):
			alive_seats.append(int(p.get("seat_id", -1)))
	var from_idx: int = alive_seats.find(from_seat)
	var to_idx: int = alive_seats.find(to_seat)
	if from_idx < 0 or to_idx < 0: return -1
	var total: int = alive_seats.size()
	var forward: int = (to_idx - from_idx + total) % total
	var backward: int = (from_idx - to_idx + total) % total
	var value: int = mini(forward, backward)

	var to_p := _player(to_seat, observation)
	for equip in to_p.get("equipment", []):
		var edef: String = str(equip.get("definition_id", ""))
		if edef in ["dilu", "jueying", "zhuahuangfeidian", "hualiu"]:
			value += 1
	if to_p.get("faction_id", "") == "tianting":
		for p in observation.get("players", []):
			if p.get("alive", false) and p.get("hero_runtime", {}).get("skills", []).has("qiqiang"):
				value += 1
				break
	var from_p := _player(from_seat, observation)
	for equip in from_p.get("equipment", []):
		var edef: String = str(equip.get("definition_id", ""))
		if edef in ["chitu", "dawan", "zixing"]:
			value -= 1
	return maxi(1, value)

func _living_count(observation: Dictionary) -> int:
	var count := 0
	for p in observation.get("players", []):
		if p.get("alive", false): count += 1
	return count

## Saturating map of signed evidence to [-1, 1]; scale controls tier depth.
static func _saturate(raw: float, scale: float) -> float:
	if raw == 0.0: return 0.0
	return signf(raw) * clampf(1.0 - exp(-absf(raw) / scale), 0.0, 1.0)

func _relation(seat: int, observation: Dictionary) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var other := _player(seat, observation)
	if seat == int(observation.observer_seat_id): return -1.0
	var camp := str(own.get("camp_id", ""))
	if own.get("identity_id") == "ambitious" or other.get("identity_id") == "ambitious": return 1.0
	var visible_camp := Fengjiuge.inferred_camp(other, observation) if fengjiuge_strategy_enabled else str(other.get("camp_id", ""))

	if _living_count(observation) == 2:
		# In any active 1v1 duel, the other player is guaranteed to be an enemy.
		return 1.0
	if fengjiuge_strategy_enabled and visible_camp == "" and Fengjiuge.protects_marked_seat(own, other):
		return 0.0 # A lord-side mark alone leaves the protector's identity ambiguous.

	if camp == "camp_spy":
		# v8: the v7 hard-only spy "shield the lord / clear rebels" plan measured a
		# large loss on the 30-seed validation set (8p spy 26.7% -> 3.3% versus v6).
		# The spy branch is therefore kept identical to the handover v6 controller for
		# every tier; the change was reverted, not re-tuned.
		var rem_rebels := _remaining_role_count("rebel", observation)
		var rem_loyalists := _remaining_role_count("loyalist", observation)
		if rem_rebels == 0 and rem_loyalists > 0:
			if other.get("is_lord", false): return -0.4
			return 0.9
		if other.get("is_lord", false):
			var lord_hp := int(other.get("health", 4))
			if lord_hp <= 2 or rem_rebels > rem_loyalists:
				return -0.8
			return -0.3
		var tendency := float(lord_tendency.get(seat, 0)) / 12.0
		if rem_rebels == 0: return 0.7
		if rem_loyalists == 0: return 0.8
		if rem_rebels > rem_loyalists:
			return clampf(0.5 + tendency * 0.4, 0.1, 1.0)
		return clampf(0.5 - tendency * 0.3, 0.1, 1.0)

	if visible_camp != "":
		if camp == visible_camp: return -1.0
		return 1.0

	var rem_reb := _remaining_role_count("rebel", observation)
	var rem_loy := _remaining_role_count("loyalist", observation)
	var raw := float(lord_tendency.get(seat, 0))

	if difficulty == "hard":
		if camp == "camp_rebel": raw = -raw
		var rel := _saturate(raw, 3.0)
		if absf(raw) < 0.5:
			if camp == "camp_lord":
				if rem_loy == 0: return 0.8
				if rem_reb == 0: return -0.6
				return 0.0
			elif camp == "camp_rebel":
				if rem_reb == 0: return 0.8
				return 0.0
		return rel

	var tendency := raw / 12.0
	if camp == "camp_lord":
		if rem_loy == 0: return 0.8
		if rem_reb == 0:
			if tendency > 0.2: return 0.8
			return -0.6
		return 1.0 if tendency > 0.25 else (-0.6 if tendency < -0.25 else 0.0)
	elif camp == "camp_rebel":
		if other.get("is_lord", false): return 1.0
		if rem_reb == 0: return 0.8
		return -1.0 if tendency > 0.25 else (0.8 if tendency < -0.25 else 0.0)
	return 0.0

## Spy relation is intentionally identical to the handover v6 controller (see _relation).

func _known_friend(seat: int, observation: Dictionary) -> bool:
	var own := _player(int(observation.observer_seat_id), observation)
	var target := _player(seat, observation)
	if seat == int(observation.observer_seat_id): return true
	if _living_count(observation) == 2: return false
	if own.get("identity_id") == "ambitious" or target.get("identity_id") == "ambitious": return false
	var camp := str(own.get("camp_id", ""))
	var target_camp := Fengjiuge.inferred_camp(target, observation) if fengjiuge_strategy_enabled else str(target.get("camp_id", ""))
	if camp != "" and camp == target_camp and camp != "camp_spy": return true
	if camp == "camp_lord" and target.get("is_lord", false): return true
	# Public identity overrides historical guesses about that seat.
	if target_camp != "": return false
	if fengjiuge_strategy_enabled and Fengjiuge.protects_marked_seat(own, target): return true
	if difficulty == "hard":
		# Inferred allies: neighbours who have been helping our camp.
		if camp == "camp_lord" and int(lord_tendency.get(seat, 0)) <= -4: return true
		if camp == "camp_rebel" and int(lord_tendency.get(seat, 0)) >= 4: return true
	return false

func _harms_known_friend(action: Dictionary, observation: Dictionary) -> bool:
	if fengjiuge_strategy_enabled and Fengjiuge.harms_guardian(self, action, observation): return true
	var name := str(action.get("definition_id", ""))
	if name in ["nanmanruqin", "wanjianqifa"]:
		if difficulty in ["normal", "hard"] and Modes.has_public_camps(StringName(observation.get("mode_id", ""))):
			return _aoe_value(name, observation) < 0.0
		for player in observation.get("players", []):
			if player.get("alive", false) and int(player.seat_id) != int(observation.observer_seat_id) and _known_friend(int(player.seat_id), observation):
				var immune := _is_target_card_protected(int(player.seat_id), observation)
				for eq in player.get("equipment", []):
					if str(eq.get("definition_id", "")) == "tengjia":
						immune = true
						break
				if not immune: return true
	if name not in ATTACKS and action.get("name") != "use_vision_slash": return false
	for target in action.get("targets", []):
		if name in ["shunshouqianyang", "guohechaiqiao"] and difficulty in ["normal", "hard"] and _known_friend(int(target), observation):
			if _removable_control(_player(int(target), observation)) and not _is_target_card_protected(int(target), observation): continue
		if _known_friend(int(target), observation): return true
	if action.has("forced_slash_target_seat_id") and _known_friend(int(action.forced_slash_target_seat_id), observation): return true
	return false

func _aoe_value(definition: String, observation: Dictionary) -> float:
	if _action_cache == null:
		return _public_aoe_value(definition, observation)
	if not _action_cache.has(definition):
		_action_cache[definition] = _public_aoe_value(definition, observation)
	return float(_action_cache[definition])

func _score_candidate(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if _action_cache == null or action.get("definition_id", "") not in ["sha", "huosha", "leisha"]:
		return _action_score(action, observation, request)
	if not _action_cache.has(action):
		_action_cache[action] = _action_score(action, observation, request)
	return float(_action_cache[action])

func _public_aoe_value(definition: String, observation: Dictionary) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var runtime: Dictionary = own.get("hero_runtime", {})
	var boosted := 1 + int(runtime.get("shang_count", 0))
	var forced: bool = runtime.get("skills", []).has("duzun") or int(runtime.get("hunya_remaining", 0)) > 0
	var value := -5.0
	var ally_exposed := false
	var enemy_in_danger := false
	for target in observation.get("players", []):
		var seat := int(target.seat_id)
		if seat == int(own.seat_id) or not target.get("alive", false) or _is_target_card_protected(seat, observation): continue
		var damage := boosted
		var bagua := false
		for eq in target.get("equipment", []):
			if eq.get("definition_id") == "tengjia": damage = 0
			if eq.get("definition_id") == "baiyinshizi": damage = mini(1, damage)
			if eq.get("definition_id") == "baguazhen" and definition == "wanjianqifa": bagua = true
		if damage == 0: continue
		if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.at_health_floor(target): continue
		var friendly := _known_friend(seat, observation)
		var hp := int(target.get("health", 4))
		if friendly and hp - damage <= 1: return -100.0
		var tr: Dictionary = target.get("hero_runtime", {})
		var revival: bool = tr.get("skills", []).has("chunqiu") and int(tr.get("fortune", 0)) > 0
		var count := int(target.get("hand_count", 0))
		var miss_response := 1.0
		if not forced:
			var matching := 44 if definition == "nanmanruqin" else 24
			if wushuai_counter_enabled and tr.get("skills", []).has("longxing"):
				matching = 61 if definition == "nanmanruqin" else 0
			for i in range(clampi(count, 0, 160 - matching + 1)):
				miss_response *= float(160 - matching - i) / (160 - i)
		var hp_value := 20.0 * mini(hp, damage)
		if hp <= damage: hp_value += -28.0 if revival else 42.0
		if tr.get("skills", []).has("longjia"): hp_value *= 0.5
		var loss := hp_value * miss_response + 7.0 * (1.0 - miss_response)
		if bagua and not forced: loss *= 0.5
		value += -loss if friendly else loss
		if friendly: ally_exposed = true
		elif not revival and (hp <= damage or count == 0): enemy_in_danger = true
	if ally_exposed and not enemy_in_danger: return -1.0
	return value

func _removable_control(player: Dictionary) -> bool:
	for face in player.get("judgment", []):
		if _harmful_control(face, player): return true
	return false

func _harmful_control(face: Dictionary, player: Dictionary) -> bool:
	match str(face.get("definition_id", "")):
		"bingliangcunduan": return true
		"lebusishu": return not player.get("hero_runtime", {}).get("skills", []).has("huijian")
	return false

func _target_score(seat: int, observation: Dictionary) -> float:
	var player := _player(seat, observation)
	var rel := _relation(seat, observation)
	var score := 20.0 * rel + (5.0 - float(player.get("health", 4))) * 2.0 - float(player.get("hand_count", 0)) * 0.25
	if difficulty in ["normal", "hard"] and rel > 0.05:
		if int(player.get("health", 4)) <= 1: score += 10.0
		if int(player.get("hand_count", 0)) == 0: score += 4.0
		if difficulty == "hard":
			var trun: Dictionary = player.get("hero_runtime", {})
			if (trun.get("skills", []).has("wuliang") or str(player.get("hero_id", "")) == "qihai_laozu") and int(player.get("hand_count", 0)) >= 4:
				score += 4.0
	if Modes.has_public_camps(StringName(observation.get("mode_id", ""))) and rel > 0.05:
		score += (4.0 - float(player.get("health", 4))) * 3.0
	return score

## Compare the enemy turns we can remove. A fresh Quanjian is an immediate
## five-Slash threat; a stocked Chunqiu usually needs several dying windows.
func _pressure_priority(target: Dictionary, observation: Dictionary) -> float:
	var seat := int(target.get("seat_id", -1))
	if seat < 1: return 0.0
	if _relation(seat, observation) <= 0.2: return 0.0
	var runtime: Dictionary = target.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	var own := _player(int(observation.observer_seat_id), observation)
	var threat := Wushuai.pressure_adjustment(self, target, observation) if wushuai_counter_enabled else 0.0
	if own.get("identity_id") == "rebel" and target.get("is_lord", false): threat += 20.0
	if not target.get("flags", []).has("FLIPPED"):
		if skills.has("quanjian") and not runtime.get("quanjian_used", false): threat += 15.0
		if skills.has("boqing_quanjian") or skills.has("fanghua") or skills.has("wuliang"): threat += 8.0
	if skills.has("chunqiu") and int(runtime.get("fortune", 0)) >= 3:
		for p in observation.get("players", []):
			var other := int(p.seat_id)
			if other != seat and p.get("alive", false) and _relation(other, observation) > 0.2:
				threat -= 26.0
				break
	return threat

func _has_attribute_attack(observation: Dictionary) -> bool:
	for face in observation.get("own_hand", []):
		var def := str(face.get("definition_id", ""))
		if def in ["huosha", "leisha", "huogong"]:
			return true
	return false

func _can_ignore_armor(observation: Dictionary, card_def: String = "") -> bool:
	if card_def != "" and not (card_def in ["sha", "huosha", "leisha"]):
		return false
	var own := _player(int(observation.get("observer_seat_id", -1)), observation)
	for eq in own.get("equipment", []):
		if str(eq.get("definition_id", "")) == "qinggangjian":
			return true
	var skills: Array = own.get("hero_runtime", {}).get("skills", [])
	if skills.has("longya") or skills.has("jianmei"):
		return true
	return false

func _is_target_card_protected(target_seat: int, observation: Dictionary) -> bool:
	var tp := _player(target_seat, observation)
	if tp.is_empty() or not tp.get("alive", false):
		return false
	var trun: Dictionary = tp.get("hero_runtime", {})
	var tskills: Array = trun.get("skills", [])
	var round_num := int(observation.get("round", 0))
	var observer_seat := int(observation.get("observer_seat_id", -1))

	# Zunya prevents other sources' card effects during its active round.
	var has_zunya := tskills.has("zunya") or (tskills.is_empty() and str(tp.get("hero_id", "")) == "fangfei_xianzi")
	if has_zunya and int(trun.get("zunya_round", 0)) == round_num and round_num > 0 and observer_seat != target_seat:
		return true

	# Qinggui Guanghuan: prevents other sources' card effects in round 1 (fairy_rules.gd:53)
	var has_qinggui := tskills.has("qinggui_guanghuan") or (tskills.is_empty() and str(tp.get("hero_id", "")) == "fangfei_xianzi")
	if has_qinggui and round_num == 1 and observer_seat != target_seat:
		return true

	return false

func _predict_slash_damage(candidate: Dictionary, target_seat: int, observation: Dictionary, with_wine: bool, wine_bonus: int = 1) -> int:
	var tp := _player(target_seat, observation)
	if not tp.get("alive", false):
		return 0
	if _is_target_card_protected(target_seat, observation):
		return 0
	var own := _player(int(observation.get("observer_seat_id", -1)), observation)
	var def := str(candidate.get("definition_id", ""))
	var aname := str(candidate.get("name", ""))
	if aname == "use_vision_slash":
		def = "sha"
	var force_hit: bool = false
	var ignore_armor := _can_ignore_armor(observation, def)

	var cface := _face(int(candidate.get("card_id", -1)), observation)
	var suit := int(cface.get("suit", -1))
	var is_black := _is_black_suit(suit)

	var amount := 1
	if with_wine:
		amount += wine_bonus
	if difficulty == "hard" and own.get("hero_runtime", {}).get("skills", []).has("qizong"):
		amount += int(own.get("hero_runtime", {}).get("shang_count", 0))

	# Gudingdao bonus: +1 damage if target has 0 hand cards
	var has_gudingdao := false
	for eq in own.get("equipment", []):
		if str(eq.get("definition_id", "")) == "gudingdao":
			has_gudingdao = true
			break
	if has_gudingdao and int(tp.get("hand_count", 0)) == 0:
		amount += 1

	# Armor modifiers in damage settlement (damage_frame.gd:277-330)
	if not ignore_armor:
		var target_armor := ""
		for eq in tp.get("equipment", []):
			var edef := str(eq.get("definition_id", ""))
			if edef in ["renwangdun", "tengjia", "baiyinshizi"]:
				target_armor = edef
				break
		match target_armor:
			"renwangdun":
				if not force_hit and is_black and def in ["sha", "huosha", "leisha"]:
					return 0
			"tengjia":
				if not force_hit and def == "sha":
					return 0
				elif def == "huosha":
					amount += 1
			"baiyinshizi":
				if not force_hit and amount > 1:
					amount = 1
	return amount

func _effective_wine_attack_eval(observation: Dictionary, request: Dictionary) -> Dictionary:
	var best_enemy_hp := 999
	var has_kill := false
	var valid_attack_found := false
	var has_effective_bonus := false
	var max_damage_diff := 0
	var kill_setup_score := 50.0
	var threshold := 0.2 if difficulty == "hard" else 0.0

	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		var aname := str(candidate.get("name", ""))
		var is_attack := (def in ["sha", "huosha", "leisha"] or aname == "use_vision_slash")
		if not is_attack:
			continue
		if _harms_known_friend(candidate, observation):
			continue
		var targets: Array = candidate.get("targets", [])
		for tgt in targets:
			var target_seat := int(tgt)
			if _relation(target_seat, observation) <= threshold:
				continue
			var tp := _player(target_seat, observation)
			if not tp.get("alive", false):
				continue

			var dmg_without := _predict_slash_damage(candidate, target_seat, observation, false)
			var dmg_with := _predict_slash_damage(candidate, target_seat, observation, true)
			if difficulty == "hard" and _chain_collateral_score(candidate, target_seat, observation, dmg_with) < -20.0:
				continue

			if dmg_with <= 0 and dmg_without <= 0:
				continue

			valid_attack_found = true
			var thp := int(tp.get("health", 4))
			if thp < best_enemy_hp:
				best_enemy_hp = thp

			var diff := dmg_with - dmg_without
			if diff > max_damage_diff:
				max_damage_diff = diff
			if diff > 0:
				has_effective_bonus = true

			# Kill assessment: wine achieves a kill if target would survive direct slash,
			# but is defeated by the wine-boosted slash.
			# If dmg_without >= thp, direct slash ALREADY kills the target without wine.
			if dmg_without < thp and thp <= dmg_with:
				has_kill = true
				if difficulty == "hard": kill_setup_score = maxf(kill_setup_score, _action_score(candidate, observation, request) + 5.0)

	return {
		"valid_attack_found": valid_attack_found,
		"has_kill": has_kill,
		"has_effective_bonus": has_effective_bonus,
		"max_damage_diff": max_damage_diff,
		"kill_setup_score": kill_setup_score,
		"best_enemy_hp": best_enemy_hp
	}

## Best predicted damage of one candidate action against one seat; -1 when the
## action's damage cannot be predicted from visible information only.
func _predicted_damage(candidate: Dictionary, target_seat: int, observation: Dictionary) -> int:
	var def := str(candidate.get("definition_id", ""))
	var aname := str(candidate.get("name", ""))
	if def in ["sha", "huosha", "leisha"] or aname == "use_vision_slash":
		var own := _player(int(observation.observer_seat_id), observation)
		var stacks: bool = wushuai_strategy_enabled and own.get("yaowei_wine_stacks", false) and difficulty in ["normal", "hard"]
		var boosted: bool = (difficulty == "hard" or stacks) and own.get("flags", []).has("JIU_BOOST_READY")
		var bonus := 1 + int(own.get("hero_runtime", {}).get("yaowei_wine_extra", 0)) if stacks else 1
		return _predict_slash_damage(candidate, target_seat, observation, boosted, bonus)
	if def in ["juedou", "huogong"]:
		if def == "juedou" and _player(int(observation.observer_seat_id), observation).get("hero_runtime", {}).get("skills", []).has("duzun"): return 1
		if difficulty == "hard" and _is_target_card_protected(target_seat, observation): return 0
		return -1
	return 0

## Conditional on the initial elemental hit connecting. No hidden dodge cards are
## assumed. Conduction uses the initial final damage, then each recipient's armor;
## the source's armor piercing and wine are not applied again to child damage.
func _chain_collateral_score(action: Dictionary, origin: int, observation: Dictionary, damage: int) -> float:
	var definition := str(action.get("definition_id", ""))
	if definition not in ["huosha", "leisha", "huogong"] or damage <= 0: return 0.0
	if not _player(origin, observation).get("flags", []).has("CHAINED"): return 0.0
	var own := _player(int(observation.observer_seat_id), observation)
	var score := 0.0
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat == origin or not player.get("alive", false) or not player.get("flags", []).has("CHAINED"): continue
		if _is_target_card_protected(seat, observation): continue
		var received := damage
		if own.get("hero_runtime", {}).get("skills", []).has("qizong"):
			received += int(own.get("hero_runtime", {}).get("shang_count", 0))
		for equip in player.get("equipment", []):
			if equip.get("definition_id", "") == "tengjia" and definition != "leisha": received += 1
			if equip.get("definition_id", "") == "baiyinshizi": received = mini(received, 1)
		var rel := _relation(seat, observation)
		var value := 16.0 * received
		if received >= int(player.get("health", 4)):
			value += 35.0
			if rel < 0 and (player.get("is_lord", false) or seat == int(observation.observer_seat_id)): value += 80.0
		score += rel * value
	return score

## One visible follow-up: equip armor-piercing/damage weapon before an already
## legal slash when it raises effective damage. This never invents legal targets.
func _weapon_setup_score(definition: String, observation: Dictionary, request: Dictionary) -> float:
	if definition not in ["qinggangjian", "gudingdao"]: return -100.0
	var simulated := observation.duplicate(true)
	var own := _player(int(observation.observer_seat_id), simulated)
	var equipment: Array = []
	for face in own.get("equipment", []):
		if str(face.get("definition_id", "")) in ["zhugeliannu", "qinggangjian", "hanbingjian", "qinglongyanyuedao", "zhangbashemao", "guanshifu", "fangtianhuaji", "qilinong", "gudingdao", "zhuqueyushan", "cixiongshuangguijian"]: continue
		equipment.append(face)
	equipment.append({"definition_id": definition})
	own["equipment"] = equipment
	var best := -100.0
	for candidate in request.get("actions", []):
		if str(candidate.get("definition_id", "")) not in ["sha", "huosha", "leisha"]: continue
		if _harms_known_friend(candidate, observation): continue
		for target in candidate.get("targets", []):
			if _relation(int(target), observation) <= 0.2: continue
			var before := _predicted_damage(candidate, int(target), observation)
			var after := _predicted_damage(candidate, int(target), simulated)
			if after <= before or _chain_collateral_score(candidate, int(target), simulated, after) < -20.0: continue
			best = maxf(best, _action_score(candidate, simulated, request) + 5.0)
	return best

## Expected enemy share among the still-anonymous seats, from public counts only.
## A lord-camp seat faces mostly rebels among unknowns (4 rebels vs 3 in 8p), while
## a rebel faces mostly fellow rebels, so the same aggression has opposite value.
func _neutral_enemy_probability(observation: Dictionary) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var camp := str(own.get("camp_id", ""))
	if camp != "camp_lord" and camp != "camp_rebel": return 0.0
	var unknown := 0
	for p in observation.get("players", []):
		if not p.get("alive", false): continue
		if int(p.get("seat_id", -1)) == int(observation.observer_seat_id): continue
		if str(p.get("camp_id", "")) != "": continue
		unknown += 1
	if unknown <= 0: return 0.0
	var role := "rebel" if camp == "camp_lord" else "loyalist"
	return clampf(float(_remaining_role_count(role, observation)) / float(unknown), 0.0, 1.0)

## Target discipline score for aggressive candidates, shared by hard/normal.
func _attack_target_discipline(action: Dictionary, target_seat: int, observation: Dictionary) -> float:
	var rel := _relation(target_seat, observation)
	var def := str(action.get("definition_id", ""))
	var name := str(action.get("name", ""))
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and (def in Fengjiuge.SLASHES or name == "use_vision_slash") \
			and Fengjiuge.at_health_floor(_player(target_seat, observation)):
		return -_target_score(target_seat, observation)
	var score := 0.0

	# 1. Complete card protection (Fangfei Xianzi in Round 1 or during active Zunya)
	if _is_target_card_protected(target_seat, observation):
		return -80.0 if difficulty == "hard" else -30.0

	# 2. Hero specific immunity & counter for delayed tricks
	if def == "lebusishu":
		var target_p := _player(target_seat, observation)
		var t_skills: Array = target_p.get("hero_runtime", {}).get("skills", [])
		if t_skills.has("huijian") or str(target_p.get("hero_id", "")) == "boqing":
			return -100.0
	elif def == "bingliangcunduan" and difficulty == "hard":
		var target_p := _player(target_seat, observation)
		var t_skills: Array = target_p.get("hero_runtime", {}).get("skills", [])
		if (t_skills.has("huijian") or str(target_p.get("hero_id", "")) == "boqing") and rel > 0.05:
			score += 15.0

	# Seat IDs are stable references. seat_order follows the actual turn direction.
	if Modes.has_public_camps(StringName(observation.get("mode_id", ""))) and def in ["lebusishu", "bingliangcunduan"] and rel > 0.05:
		var observer_seat := int(observation.get("observer_seat_id", -1))
		var order: Array = observation.get("seat_order", [])
		var start := order.find(observer_seat)
		for offset in range(1, order.size()):
			var s := int(order[(start + offset) % order.size()])
			var sp := _player(s, observation)
			if sp.get("alive", false) and not sp.get("flags", []).has("FLIPPED") and _relation(s, observation) > 0.05:
				if s == target_seat:
					score += 25.0
				break

	if rel <= 0.05:
		if difficulty == "hard":
			# No defensive information at all: value the attack by the known enemy share.
			score -= clampf(30.0 - 45.0 * _neutral_enemy_probability(observation), 0.0, 30.0)
		else:
			score -= 10.0
	var predicted := _predicted_damage(action, target_seat, observation)
	if def == "juedou" and predicted != 0:
		var own := _player(int(observation.observer_seat_id), observation)
		var target := _player(target_seat, observation)
		var win := _duel_hit_chance(own, target, observation)
		var risk := 80.0 if int(own.get("health", 4)) <= 2 else 54.0
		score += 12.0 * win - risk * (1.0 - win)
	var is_damaging := def in ["sha", "huosha", "leisha", "juedou", "huogong"] or name == "use_vision_slash"
	if is_damaging:
		if fengjiuge_strategy_enabled:
			score += Fengjiuge.damage_adjustment(self, _player(target_seat, observation), observation, predicted)
		if predicted != 0: score += _pressure_priority(_player(target_seat, observation), observation)
		if predicted == 0:
			score -= 45.0 if difficulty == "hard" else 20.0
		elif predicted > 0:
			var tp := _player(target_seat, observation)
			var hp := int(tp.get("health", 4))
			var runtime: Dictionary = tp.get("hero_runtime", {})
			var skills: Array = runtime.get("skills", [])
			var can_revive: bool = skills.has("chunqiu") and int(runtime.get("fortune", 0)) > 0
			if difficulty == "hard":
				score += 12.0 * maxi(0, mini(predicted, hp) - 1) * maxf(0.0, rel)
				score += _chain_collateral_score(action, target_seat, observation, predicted)
				if rel > 0.05:
					var attacker := _player(int(observation.observer_seat_id), observation)
					var attack_runtime: Dictionary = attacker.get("hero_runtime", {})
					if def in ["sha", "huosha", "leisha"] or name == "use_vision_slash":
						var chance := 1.0
						if int(attack_runtime.get("hunya_remaining", 0)) == 0 and not attack_runtime.get("skills", []).has("duzun") \
								and not (wushuai_counter_enabled and skills.has("longxing")):
							chance = _slash_unanswered(int(tp.get("hand_count", 0)), attack_runtime.get("skills", []).has("wushuang"))
						score -= (1.0 - chance) * 16.0
					if skills.has("longjia"):
						# The colour of the judgment card controls Dragon Armor.
						score -= 8.0
					if skills.has("qizong") and int(runtime.get("shang_count", 0)) == 12:
						score += 25.0
					if can_revive and predicted >= hp and _living_count(observation) > 2:
						score -= 8.0 + 3.0 * maxi(0, int(runtime.fortune) - 1)
			if predicted >= hp and rel > 0.05 and not can_revive:
				var kill_bonus := 20.0 if difficulty == "hard" else 8.0
				if int(tp.get("hand_count", 0)) == 0 and difficulty == "hard": kill_bonus += 8.0
				var ends_match: bool = tp.get("is_lord", false) and _player(int(observation.observer_seat_id), observation).get("camp_id", "") in ["camp_rebel", "camp_farmer"] \
					and (not wushuai_counter_enabled or not Wushuai.has_ambitious_alive(observation, target_seat))
				if ends_match: kill_bonus += 40.0
				score += kill_bonus * (1.0 - Tactics.teammate_rescue_chance(observation, tp, predicted))

				# 3. Qin Baisheng Tongfeng countermeasure: prevent Lord/Core from suffering 1-HP flip
				if difficulty == "hard":
					var t_skills: Array = tp.get("hero_runtime", {}).get("skills", [])
					if t_skills.has("tongfeng") or str(tp.get("hero_id", "")) == "qinbaisheng":
						if _living_count(observation) <= 2 or ends_match:
							score += 20.0
						else:
							var own_p := _player(int(observation.get("observer_seat_id", -1)), observation)
							var own_hp := int(own_p.get("health", 4))
							var own_flags: Array = own_p.get("flags", [])
							var is_lord := bool(own_p.get("is_lord", false))
							if is_lord:
								score -= 70.0
							elif own_hp >= 2 and not own_flags.has("FLIPPED"):
								score -= 40.0
							elif own_hp <= 1 or own_flags.has("FLIPPED"):
								score += 10.0

		else:
			var hp2 := int(_player(target_seat, observation).get("health", 4))
			if difficulty == "hard" and def == "huogong": score += _chain_collateral_score(action, target_seat, observation, 1)
			if hp2 <= 1 and rel > 0.05:
				score += 8.0 if difficulty == "hard" else 3.0
	# A working armour makes a plain slash less reliable; qinggangjian ignores it.
	if (def in ["sha", "huosha", "leisha"] or name == "use_vision_slash") and predicted != 0 and not _can_ignore_armor(observation, def) and not _player(int(observation.observer_seat_id), observation).get("hero_runtime", {}).get("skills", []).has("duzun"):
		for equip in _player(target_seat, observation).get("equipment", []):
			if str(equip.get("definition_id", "")) == "baguazhen":
				score -= 6.0 if difficulty == "hard" else 3.0
	return score

## Target responds first. To hurt us it must pay for one more round than we can.
func _duel_hit_chance(own: Dictionary, target: Dictionary, observation: Dictionary) -> float:
	var runtime: Dictionary = own.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	if int(runtime.get("hunya_remaining", 0)) > 0 or skills.has("duzun"): return 1.0
	var slashes := 0
	for face in observation.get("own_hand", []):
		if face.get("definition_id", "") in ["sha", "huosha", "leisha"]: slashes += 1
	var target_skills: Array = target.get("hero_runtime", {}).get("skills", [])
	var slash_pool := 61 if wushuai_counter_enabled and target_skills.has("longxing") else 44
	var non_slash_pool := 160 - slash_pool
	var own_cost := 2 if target_skills.has("wushuang") else 1
	var threshold := (floori(float(slashes) / own_cost) + 1) * (2 if skills.has("wushuang") else 1)
	var n := clampi(int(target.get("hand_count", 0)), 0, 160)
	if threshold > mini(n, slash_pool): return 1.0
	# Distribution of fewer than threshold Slashes in n unknown base-deck cards.
	var counts := PackedFloat64Array()
	counts.resize(threshold)
	counts[0] = 1.0
	for i in range(n):
		for k in range(mini(i + 1, threshold - 1), -1, -1):
			var stay := counts[k] * maxi(0, non_slash_pool - i + k)
			var gain := counts[k - 1] * (slash_pool + 1 - k) if k > 0 else 0.0
			counts[k] = (stay + gain) / (160 - i)
	var win := 0.0
	for value in counts: win += value
	return clampf(win, 0.0, 1.0)

## Base-deck prior for an unknown hand. P(0 dodges), or P(0 or 1) for Wushuang.
static func _slash_unanswered(hand_count: int, needs_two: bool) -> float:
	var n := clampi(hand_count, 0, 160)
	var zero := 1.0
	var one := 0.0
	for i in range(n):
		one = (one * (137 - i) + zero * 24) / (160 - i)
		zero *= float(maxi(0, 136 - i)) / (160 - i)
		if zero == 0.0 and one == 0.0: break
	return zero + one if needs_two else zero

func _qihai_action_score(skill: String, observation: Dictionary) -> float:
	return Fengjiuge.qihai_action_score(self, skill, observation, fengjiuge_strategy_enabled and fengjiuge_floor_enabled)

func _huang_value(target: int, observation: Dictionary, extra_cards: Array) -> float:
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.at_health_floor(_player(target, observation)): return -100.0
	var own := _player(int(observation.observer_seat_id), observation)
	var hp := int(_player(target, observation).get("health", 4))
	var amount := _huang_base_damage(own, _player(target, observation))
	var rel := _relation(target, observation)
	var value := rel * (18.0 * mini(amount, hp) + (40.0 if amount >= hp else 0.0)) + _pressure_priority(_player(target, observation), observation)
	return value + maxf(0.0, _huang_boost_gain(target, observation, extra_cards, amount))

func _huang_base_damage(own: Dictionary, target: Dictionary) -> int:
	var runtime: Dictionary = own.get("hero_runtime", {})
	var shang := int(runtime.get("shang_count", 0)) if runtime.get("skills", []).has("qizong") else 0
	var blade: bool = int(target.get("hand_count", 0)) == 0 and own.get("equipment", []).any(func(face: Dictionary): return face.get("definition_id") == "gudingdao")
	return 1 + int(own.get("flags", []).has("JIU_BOOST_READY")) + shang + int(blade)

## The second payment buys only the additional damage. Price it again at the
## actual response window because the hand may change after the first payment.
func _huang_boost_gain(target: int, observation: Dictionary, extra_cards: Array, base_damage: int) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var hu := int(own.get("hu_count", 0))
	var player := _player(target, observation)
	var hp := int(player.get("health", 4))
	if hu <= 0 or extra_cards.size() < hu or hp <= base_damage: return 0.0
	var extra := mini(hu, hp - base_damage)
	var gain := _relation(target, observation) * (18.0 * extra + (40.0 if base_damage + extra >= hp else 0.0))
	for id in extra_cards.slice(0, hu): gain -= _card_value(int(id), observation) * 0.25
	return gain

func _quanjian_value(seat: int, observation: Dictionary) -> float:
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.at_health_floor(_player(seat, observation)): return -100.0
	if _known_friend(seat, observation) or _is_target_card_protected(seat, observation): return -100.0
	var own := _player(int(observation.observer_seat_id), observation)
	var target := _player(seat, observation)
	var own_skills: Array = own.get("hero_runtime", {}).get("skills", [])
	# Played virtual slashes inherit skill-based armor piercing only.
	if not own_skills.has("longya") and not own_skills.has("jianmei"):
		if target.get("equipment", []).any(func(face: Dictionary): return face.get("definition_id") == "tengjia"): return -100.0
	var runtime: Dictionary = target.get("hero_runtime", {})
	var score := 26.0 + _target_score(seat, observation) - 5.0 * maxi(0, int(own.get("health", 3)) - 1)
	score += _pressure_priority(target, observation)
	if runtime.get("skills", []).has("chunqiu") and int(runtime.get("fortune", 0)) >= 5:
		score -= 50.0
	if _relation(seat, observation) <= 0.0: score -= 35.0
	return score

## One, two and three uninterrupted hits deal 1, 3 and 6 cumulative damage.
func _fist_charges(observation: Dictionary) -> int:
	var own := _player(int(observation.observer_seat_id), observation)
	var runtime: Dictionary = own.get("hero_runtime", {})
	if not runtime.get("skills", []).has("quanjian") or runtime.get("quanjian_used", false): return 1
	var best := 0.0
	var charges := 1
	for target in observation.get("players", []):
		var seat := int(target.seat_id)
		if not target.get("alive", false) or _relation(seat, observation) <= 0.2: continue
		var value := _quanjian_value(seat, observation)
		if value <= best: continue
		best = value
		var hp := int(target.get("health", 4))
		var hits := 1 if hp == 1 else (2 if hp <= 3 else 3)
		charges = mini(hits, int(target.get("hand_count", 0)))
	return maxi(1, charges)

func _mingge_target(seat: int, observation: Dictionary) -> bool:
	var target := _player(seat, observation)
	var runtime: Dictionary = target.get("hero_runtime", {})
	return target.get("alive", false) and not _known_friend(seat, observation) \
		and (int(runtime.get("shang_count", 0)) > 0 or int(runtime.get("fortune", 0)) > 0)


func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if wuyong_strategy_enabled and difficulty in ["normal", "hard"]:
		var priority: Variant = Wuyong.action_score(self, action, observation, request)
		if priority != null: return float(priority)
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled:
		var floor_score: Variant = Fengjiuge.floor_attack_score(self, action, observation)
		if floor_score != null: return float(floor_score)
	var base := _base_action_score(action, observation, request)
	if fengjiuge_strategy_enabled:
		base = Fengjiuge.action_score(self, action, observation, base)
		if fengjiuge_counter_enabled:
			base = Fengjiuge.counter_action_score(self, action, observation, request, base)
	if wushuai_strategy_enabled:
		base = Wushuai.action_score(self, action, observation, request, base)
	if wushuai_counter_enabled:
		base = Wushuai.counter_action_score(self, action, observation, request, base)
	return base

func _base_action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	var aname := str(action.get("name", ""))
	if aname == "qiangyi": return 42.0
	if aname in ["qihai", "huang", "jueji"]: return _qihai_action_score(aname, observation)
	if aname in ["huiwu", "zhouli", "guangyin"]:
		var own := _player(int(observation.observer_seat_id), observation)
		var runtime: Dictionary = own.get("hero_runtime", {})
		if aname == "zhouli": return 55.0
		if aname == "guangyin":
			for target in observation.players:
				if int(target.seat_id) == int(observation.observer_seat_id): continue
				var eligible: bool = (int(target.seat_number) < int(own.seat_number) and not target.alive) or (int(target.seat_number) > int(own.seat_number) and target.alive)
				if eligible and _known_friend(int(target.seat_id), observation): return 65.0
			return -100.0
		var record: Dictionary = runtime.get("huiwu_record", {})
		if record.is_empty(): return 80.0
		var can_heal: bool = mini(int(record.health), int(own.max_health)) > int(own.health)
		var can_draw: bool = int(record.hand) > int(own.hand_count) and int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0)) > 0
		if can_heal or can_draw: return 90.0
		if int(own.health) >= int(record.health) and int(own.hand_count) > int(record.hand): return 35.0
		return -100.0
	if aname == "mingge":
		return 48.0 if observation.players.any(func(player: Dictionary): return _mingge_target(int(player.seat_id), observation)) else -100.0
	if aname == "wuxianfeng": return 90.0
	if aname == "tiewan": return 45.0
	if aname == "songyoufeng":
		return Fengjiuge.songyoufeng_score(self, observation, fengjiuge_strategy_enabled and fengjiuge_floor_enabled)
	if aname == "quanjian":
		var best := -100.0
		for player in observation.get("players", []):
			if player.get("alive", false): best = maxf(best, _quanjian_value(int(player.seat_id), observation))
		if difficulty == "easy": return best if best > 0.0 else -100.0
		var runtime: Dictionary = _player(int(observation.observer_seat_id), observation).get("hero_runtime", {})
		if best > 0 and int(runtime.get("hunya_remaining", 0)) >= 2: return best + 45.0
		return best
	if aname == "longzu":
		var value := -1.0
		for player in observation.get("players", []):
			if player.get("alive", false) and player.get("faction_id", "") == "longren" and not _is_target_card_protected(int(player.seat_id), observation):
				value += _relation(int(player.seat_id), observation) * 40.0
		if difficulty == "easy": return value if value > 0.0 else -100.0
		return value
	if difficulty == "hash": return float(_hash_value(_key(action), request))
	if aname.begins_with("xianling_"):
		if action.name == "xianling_1": return 54.0
		if action.name == "xianling_2":
			return _team_heal_value(observation, true)
		return 8.0

	var definition := str(action.get("definition_id", ""))
	if difficulty == "hard" and definition in ["qinggangjian", "gudingdao"]:
		var setup_score := _weapon_setup_score(definition, observation, request)
		if setup_score > 0.0: return setup_score
	if definition == "jiu":
		var eval := _effective_wine_attack_eval(observation, request)
		if difficulty == "hard" and eval.has_kill: return float(eval.kill_setup_score)
		var own := _player(int(observation.observer_seat_id), observation)
		var own_hp := int(own.get("health", 4))
		if not eval.valid_attack_found or not eval.get("has_effective_bonus", false):
			return -100.0 if difficulty == "easy" else -20.0
		if own_hp <= 1:
			if eval.has_kill:
				return -45.0 if difficulty == "easy" else 50.0
			return -100.0 if difficulty == "easy" else -10.0
		elif own_hp == 2:
			if eval.has_kill:
				return -45.0 if difficulty == "easy" else 50.0
			return -48.0 if difficulty == "easy" else (20.0 if difficulty in ["normal", "hard"] else 15.0)
		else:
			if eval.has_kill:
				return -45.0 if difficulty == "easy" else 50.0
			return -48.0 if difficulty == "easy" else (24.0 if eval.best_enemy_hp >= 2 else 18.0)

	if difficulty == "easy": return -float(Base._action_key(action).unicode_at(0)) - float(action.get("card_id", 0)) * 0.0001

	var name := str(action.get("name", ""))
	if name == "pass": return 0.0
	if name == "recast":
		if _has_attribute_attack(observation):
			var unchained_enemies := 0
			for player in observation.get("players", []):
				var seat := int(player.get("seat_id", -1))
				if seat != int(observation.observer_seat_id) and player.get("alive", false) and _relation(seat, observation) > 0:
					if not player.get("flags", []).has("CHAINED"):
						unchained_enemies += 1
			if unchained_enemies >= 2:
				return 14.0
		return 26.0

	var own := _player(int(observation.observer_seat_id), observation)
	if definition == "tao":
		var wounded := float(own.get("max_health", 4)) - float(own.get("health", 4))
		var runtime: Dictionary = own.get("hero_runtime", {})
		if runtime.get("skills", []).has("chunqiu") and int(runtime.get("fortune", 0)) >= 5 and int(own.get("hand_count", 0)) < int(runtime.fortune):
			for ally in observation.get("players", []):
				if int(ally.seat_id) != int(own.seat_id) and ally.get("alive", false) and _known_friend(int(ally.seat_id), observation) and int(ally.get("health", 4)) <= 2:
					return -1.0
		return 60.0 + wounded * 5.0 if wounded > 0 else -10.0
	if definition == "wuzhongshengyou": return 55.0
	if definition == "shandian": return -5.0
	if definition == "taoyuanjieyi": return _team_heal_value(observation, false)
	if definition in ["nanmanruqin", "wanjianqifa"]:
		if Modes.has_public_camps(StringName(observation.get("mode_id", ""))): return _aoe_value(definition, observation)
		var score := 0.0
		for player in observation.get("players", []):
			if not player.get("alive", false) or int(player.seat_id) == int(observation.observer_seat_id): continue
			if _is_target_card_protected(int(player.seat_id), observation): continue
			if player.get("equipment", []).any(func(eq: Dictionary): return eq.get("definition_id", "") == "tengjia"): continue
			if _known_friend(int(player.seat_id), observation): return -50.0
			score += _relation(int(player.seat_id), observation) * 6.0
		return score
	if definition == "tiesuolianhuan":
		var score := 0.0
		var has_attr := _has_attribute_attack(observation)
		var targets: Array = action.get("targets", [])
		for target in targets:
			var player := _player(int(target), observation)
			var chained: bool = player.get("flags", []).has("CHAINED")
			var rel := _relation(int(target), observation)
			if rel > 0:
				if not chained:
					score += 18.0 * rel
					if has_attr: score += 15.0 * rel
					if difficulty == "hard":
						var t_skills: Array = player.get("hero_runtime", {}).get("skills", [])
						if (t_skills.has("mingjie") or str(player.get("hero_id", "")) == "honglian_mozun") and int(observation.get("round", 0)) < 9:
							score += 16.0
				else:
					score -= 20.0 * rel
			else:
				if chained:
					score += 10.0
				else:
					score -= 25.0
		if score > 0 and has_attr and targets.size() >= 2:
			score += 10.0
		if own.get("hero_runtime", {}).get("skills", []).has("mingjie") and int(observation.get("round", 0)) in range(1, 9):
			score += _next_mingjie_chain_gain(targets, observation, own)
		return score
	if definition == Tactics.BORROWED_SWORD:
		var score := 8.0
		var victim := int(action.get("forced_slash_target_seat_id", -1))
		var targets: Array = action.get("targets", [])
		if victim > 0:
			var victim_rel := _relation(victim, observation)
			score += 20.0 * victim_rel
			if victim_rel <= 0.05: score -= 30.0 if difficulty == "hard" else 8.0
		for target in targets:
			score += _target_score(int(target), observation) * 0.25
		return score
	if definition in ATTACKS or name == "use_vision_slash":
		var score := 12.0
		var followup_score := -INF
		for target in action.get("targets", []):
			if definition in ["shunshouqianyang", "guohechaiqiao"]:
				var victim := _player(int(target), observation)
				if _known_friend(int(target), observation) and _removable_control(victim) and not _is_target_card_protected(int(target), observation):
					return 53.0 if definition == "shunshouqianyang" else 46.0
				if int(victim.get("hand_count", 0)) == 0 and victim.get("equipment", []).is_empty() and victim.get("treasure", []).is_empty() and _removable_control(victim):
					return -30.0
				if int(victim.get("hand_count", 0)) == 1 and _relation(int(target), observation) > 0.2 and not _is_target_card_protected(int(target), observation):
					# With no other region available the picker must take the last hand card.
					if victim.get("equipment", []).is_empty() and victim.get("treasure", []).is_empty() and victim.get("judgment", []).is_empty():
						for follow in request.get("actions", []):
							if follow.get("definition_id", "") not in ["sha", "huosha", "leisha"] or follow.get("targets", []) != [target]: continue
							if int(own.get("hero_runtime", {}).get("hunya_remaining", 0)) > 0 or own.get("hero_runtime", {}).get("skills", []).has("duzun"): break
							var slash_score := _score_candidate(follow, observation, request)
							followup_score = maxf(followup_score, slash_score + 2.0)
			score += _target_score(int(target), observation)
			if _relation(int(target), observation) < 0: score -= 40.0
			var tp := _player(int(target), observation)
			for equip in ([] if _can_ignore_armor(observation, definition) else tp.get("equipment", [])):
				var edef := str(equip.get("definition_id", ""))
				if edef == "tengjia" and definition == "sha": score -= 25.0
				elif edef == "renwangdun" and definition in ["sha", "huosha", "leisha"]:
					var cface := _face(int(action.get("card_id", -1)), observation)
					if _is_black_suit(int(cface.get("suit", -1))): score -= 25.0
			if difficulty in ["normal", "hard"]:
				score += _attack_target_discipline(action, int(target), observation)
		if name == "use_vision_slash": score -= 10.0
		if difficulty == "hard" and (definition in ["sha", "huosha", "leisha"] or name == "use_vision_slash"):
			var runtime: Dictionary = own.get("hero_runtime", {})
			if runtime.get("skills", []).has("qibing") and not runtime.get("qibing_awakened", false) and int(runtime.get("yinren_slash_turn", -1)) != int(observation.get("turn", {}).get("turn_number", 0)):
				var ren := int(own.get("ren_count", 0))
				var slashes := Array(observation.get("own_hand", [])).filter(func(face: Dictionary): return face.get("definition_id", "") in ["sha", "huosha", "leisha"]).size()
				if ren < 5 and ren + slashes >= 5 and int(own.get("health", 4)) > 1:
					# Accept one quiet turn to reach awakening, except for a finishing attack.
					if not Array(action.get("targets", [])).any(func(t: int): return _predicted_damage(action, t, observation) >= int(_player(t, observation).get("health", 4))):
						score = minf(score, -1.0)
		if definition == "huogong":
			if observation.get("own_hand_card_ids", []).size() < 2: score -= 20.0
			else: score -= 6.0
		return maxf(score, followup_score)
	var equip_face := _face(int(action.get("card_id", -1)), observation)
	var equip_def := str(equip_face.get("definition_id", definition))
	if equip_def in ["baguazhen", "renwangdun", "baiyinshizi", "tengjia"]:
		var has_armor := false
		for face in own.get("equipment", []):
			if face.get("definition_id", "") in ["baguazhen", "renwangdun", "baiyinshizi", "tengjia"]: has_armor = true
		if not has_armor: return 35.0 if equip_def in ["baguazhen", "renwangdun"] else 25.0
		if equip_def == "tengjia": return -15.0
		return 5.0
	if equip_def in ["zhugeliannu", "qinggangjian", "hanbingjian", "qinglongyanyuedao", "zhangbashemao", "guanshifu", "fangtianhuaji", "qilinong"]:
		var has_weapon := false
		var cur_weapon := ""
		for face in own.get("equipment", []):
			if face.get("definition_id", "") in ["zhugeliannu", "qinggangjian", "hanbingjian", "qinglongyanyuedao", "zhangbashemao", "guanshifu", "fangtianhuaji", "qilinong"]:
				has_weapon = true
				cur_weapon = str(face.get("definition_id", ""))
		if not has_weapon: return 30.0
		if cur_weapon == "zhugeliannu": return -20.0
		return 8.0
	if equip_def in ["chitu", "dayuan", "zihuangfeidian", "dilu", "jueying", "zhuahuangfeidian", "hualiu"]:
		return 20.0
	return 10.0

## Compare the two chain layouts at the owner's next natural turn. Mingjie
## hits its owner in either layout; only propagation changes the team's return.
func _next_mingjie_chain_gain(targets: Array, observation: Dictionary, own: Dictionary) -> float:
	var runtime: Dictionary = own.get("hero_runtime", {})
	var survives: bool = int(own.get("health", 3)) > 3 or (runtime.get("skills", []).has("chunqiu") and int(runtime.get("fortune", 0)) >= 2)
	if not survives: return 0.0
	var before := 0.0
	var after := 0.0
	var was_linked: bool = own.get("flags", []).has("CHAINED")
	var will_link := was_linked
	if targets.has(int(own.seat_id)) and not runtime.get("mingjia_locked", false): will_link = not was_linked
	for p in observation.get("players", []):
		var seat := int(p.seat_id)
		if seat == int(own.seat_id) or not p.get("alive", false): continue
		var linked: bool = p.get("flags", []).has("CHAINED")
		var toggles: bool = targets.has(seat) and not p.get("hero_runtime", {}).get("mingjia_locked", false) and not _is_target_card_protected(seat, observation)
		var impact := _relation(seat, observation) * 43.0
		if p.get("equipment", []).any(func(face: Dictionary): return face.get("definition_id") == "baiyinshizi"): impact *= 0.55
		if p.get("hero_runtime", {}).get("skills", []).has("longjia"): impact *= 0.5
		if _known_friend(seat, observation) and int(p.get("health", 4)) <= 2: impact -= 70.0
		if linked and was_linked: before += impact
		if linked != toggles and will_link: after += impact
	return after - before

func _team_heal_value(observation: Dictionary, from_xianling: bool) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var draws_bonus := from_xianling and int(own.get("hero_runtime", {}).get("xianling_level", 1)) >= 2
	var score := -1.0
	for p in observation.get("players", []):
		if not p.get("alive", false) or int(p.get("health", 4)) >= int(p.get("max_health", 4)): continue
		var seat := int(p.seat_id)
		if _is_target_card_protected(seat, observation): continue
		var hp := int(p.health)
		var value := 40.0 if hp == 1 else (25.0 if hp == 2 else 16.0)
		score -= _relation(seat, observation) * value
		if draws_bonus: score += 10.0
	return score

func _face(card_id: int, observation: Dictionary) -> Dictionary:
	for face in observation.get("pending_request", {}).get("context", {}).get("private_faces", []):
		if int(face.card_id) == card_id: return face
	for zone in ["own_hand", "processing", "discard_pile"]:
		for face in observation.get(zone, []):
			if int(face.get("card_id", -1)) == card_id: return face
	for player in observation.get("players", []):
		for zone in ["equipment", "judgment", "treasure"]:
			for face in player.get(zone, []):
				if int(face.get("card_id", -1)) == card_id: return face
	return {}

func _card_value(card_id: int, observation: Dictionary) -> float:
	var face := _face(card_id, observation)
	var definition := str(face.get("definition_id", ""))
	var own := _player(int(observation.observer_seat_id), observation)
	var wu_bonus := Wushuai.card_value_adjustment(card_id, face, own, observation) if wushuai_strategy_enabled and difficulty in ["normal", "hard"] else 0.0
	var pressure := 0
	for player in observation.get("players", []):
		if player.get("alive", false) and int(player.seat_id) != int(observation.observer_seat_id) and _relation(int(player.seat_id), observation) >= 0: pressure += 1
	match definition:
		"tao": return 50.0 + (float(own.get("max_health", 4)) - float(own.get("health", 4))) * 5.0 + wu_bonus
		"jiu":
			var hp := float(own.get("health", 4))
			if hp <= 1:
				return 65.0 + wu_bonus
			elif hp == 2:
				return 25.0 + wu_bonus
			return (15.0 if _has_slash(observation) else 8.0) + wu_bonus
		"shan":
			var shan_count := 0
			for c in observation.get("own_hand", []):
				if str(c.get("definition_id", "")) == "shan": shan_count += 1
			var base_val := 30.0 + pressure * (4.0 if difficulty == "hard" else 2.0)
			if shan_count > 1 and difficulty in ["normal", "hard"]:
				var idx := 0
				for c in observation.get("own_hand", []):
					if str(c.get("definition_id", "")) == "shan":
						if int(c.get("card_id", -1)) == card_id: break
						idx += 1
				return maxf(12.0, base_val - idx * 12.0) + wu_bonus
			return base_val + wu_bonus
		"wuxiekeji":
			if difficulty == "hard":
				return 25.0 + 5.0 + _nullify_hold_bonus(observation) + wu_bonus
			return 25.0 + wu_bonus
		"wuzhongshengyou": return 40.0 + wu_bonus
		"sha", "huosha", "leisha":
			var val := 15.0
			if difficulty == "hard":
				var own_skills: Array = own.get("hero_runtime", {}).get("skills", [])
				if own_skills.has("jiandun") or str(own.get("hero_id", "")) == "boqing":
					val += 10.0
				if definition in ["huosha", "leisha"]:
					val += 3.0
			return val + wu_bonus
		"shandian": return 1.0 + wu_bonus
	return 10.0 + wu_bonus

## An unused wuxiekeji gains value while a dangerous delayed trick is pending.
func _nullify_hold_bonus(observation: Dictionary) -> float:
	var bonus := 0.0
	var own_seat := int(observation.get("observer_seat_id", -1))
	for player in observation.get("players", []):
		for face in player.get("judgment", []):
			var def := str(face.get("definition_id", ""))
			if def in ["lebusishu", "bingliangcunduan"]:
				bonus += 6.0 if _relation(int(player.get("seat_id", -1)), observation) < 0 else -4.0
		if int(player.get("seat_id", -1)) == own_seat and player.get("flags", []).has("CHAINED"):
			bonus += 2.0
	return bonus

func _has_slash(observation: Dictionary) -> bool:
	for face in observation.get("own_hand", []):
		if str(face.get("definition_id", "")) in ["sha", "huosha", "leisha"]: return true
	return false

func _sort_cards(cards: Array, observation: Dictionary, highest: bool) -> void:
	if difficulty in ["easy", "hash"]:
		cards.sort()
		return
	cards.sort_custom(func(a: int, b: int) -> bool:
		var va := _card_value(a, observation)
		var vb := _card_value(b, observation)
		return (va > vb if highest else va < vb) if va != vb else a < b)

func _pass_cards(reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if wushuai_counter_enabled and request.get(Wushuai.NO_UNMARKED_RESPONSE, false): return true
	if wuyong_strategy_enabled and difficulty in ["normal", "hard"] and reason == "rescue_dying" \
			and Wuyong.uncertain_rescue(self, observation, request.context): return true
	if fengjiuge_strategy_enabled and Fengjiuge.guardian_can_be_hit_by_followup(self, reason, request, observation): return true
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.skip_floor_payment(self, reason, observation, request): return true
	if fengjiuge_strategy_enabled and Fengjiuge.save_defense(self, reason, observation, request): return true
	if fengjiuge_strategy_enabled and fengjiuge_counter_enabled and Fengjiuge.save_ally_defense(self, reason, observation, request): return true
	if wushuai_strategy_enabled and Wushuai.save_defense_for_anxu(self, reason, observation, request): return true
	if wushuai_strategy_enabled and Wushuai.skip_costly_fire_discard(self, reason, observation, request): return true
	if reason == "jiedaosharen_command":
		return _known_friend(int(request.get("context", {}).get("forced_slash_target_seat_id", -1)), observation)
	if reason == "slash_target_response" and difficulty in ["normal", "hard"]:
		var own := _player(int(observation.observer_seat_id), observation)
		var runtime: Dictionary = own.get("hero_runtime", {})
		if int(own.get("health", 4)) == 1 and runtime.get("skills", []).has("chunqiu") and int(runtime.get("fortune", 0)) >= 5:
			if not own.get("flags", []).has("CHAINED") and int(runtime.get("shang_count", 0)) < 12 and int(own.get("hand_count", 0)) < int(runtime.fortune) - 1 and int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0)) >= int(runtime.fortune) - 1:
				return true
	if difficulty in ["normal", "hard"] and reason in ["duel_response", "slash_target_response"]:
		var own := _player(int(observation.observer_seat_id), observation)
		if Tactics.should_pass_incomplete_response(observation, request, own, reason): return true
	if reason == "landlord_bahu_cost" and difficulty in ["normal", "hard"]:
		var cards: Array = request.get("card_candidates", []).duplicate()
		_sort_cards(cards, observation, false)
		if cards.size() < 2: return true
		var benefit := 0.0
		var own := _player(int(observation.observer_seat_id), observation)
		for face in own.get("judgment", []):
			benefit = maxf(benefit, _judgment_removal_value(int(face.card_id), observation))
		return benefit <= _card_value(int(cards[0]), observation) + _card_value(int(cards[1]), observation)
	if reason == "wuyong_yinren_cards":
		var player := _player(int(observation.observer_seat_id), observation)
		return not player.get("hero_runtime", {}).has("qibing_awakened")
	if reason == "qihai_huang_boost":
		var target := int(request.get("context", {}).get("target_seat_id", -1))
		var own := _player(int(observation.observer_seat_id), observation)
		var extra: Array = request.get("card_candidates", []).duplicate()
		_sort_cards(extra, observation, false)
		return _is_target_card_protected(target, observation) or _huang_boost_gain(target, observation, extra, _huang_base_damage(own, _player(target, observation))) <= 0
	if reason == "boqing_jiandun" and difficulty == "hard":
		var own := _player(int(observation.observer_seat_id), observation)
		var damage := int(request.get("context", {}).get("damage_amount", 1))
		return damage == 1 and int(own.get("health", 4)) >= 3 and int(observation.get("turn", {}).get("turn_seat_id", -1)) == int(own.seat_id) and request.get("card_candidates", []).size() == 2
	if reason == "honglian_islands" and difficulty in ["normal", "hard"]:
		var cards: Array = request.get("card_candidates", []).duplicate()
		_sort_cards(cards, observation, false)
		return cards.is_empty() or _card_value(int(cards[0]), observation) >= 30.0
	if reason == "qinbaisheng_hunya":
		var cards: Array = request.get("card_candidates", []).duplicate()
		if cards.size() <= 1: return true
		_sort_cards(cards, observation, false)
		return _card_value(int(cards[0]), observation) >= 30.0
	if reason == "nullify_window":
		if difficulty == "easy": return true
		var window: Dictionary = observation.get("nullify_window", {})
		if window.is_empty(): return true
		var target := int(window.get("target_seat_id", -1))
		var trick_def := str(window.get("trick_face", {}).get("definition_id", ""))
		var expected := bool(window.get("expected_effective", true))
		var rel := _relation(target, observation)
		var is_harmful := trick_def in ["lebusishu", "bingliangcunduan", "shandian", "shunshouqianyang", "guohechaiqiao", "nanmanruqin", "wanjianqifa", "juedou", "huogong"]
		var is_beneficial := trick_def in ["wuzhongshengyou", "taoyuanjieyi"]
		if trick_def in ["shunshouqianyang", "guohechaiqiao"] and _removable_control(_player(target, observation)):
			var source := int(window.get("trick_source_seat_id", -1))
			if source > 0 and _known_friend(source, observation) and _known_friend(target, observation):
				return expected or difficulty != "hard"
		if difficulty == "hard" and is_harmful and rel < 0 and expected:
			# Do not burn a nullify on a trick that costs a protected friend almost nothing.
			if trick_def in ["shunshouqianyang", "guohechaiqiao"] and _target_low_value(target, observation):
				return true
		if is_harmful:
			if rel < 0:
				if expected: return false
				return true
			elif rel > 0:
				if not expected and difficulty == "hard": return false
				return true
		elif is_beneficial:
			if rel > 0:
				if expected: return false
				return true
			elif rel < 0:
				if not expected and difficulty == "hard": return false
				return true
		return true
	if reason == "rescue_dying":
		var target := int(request.get("context", {}).get("dying_seat_id", -1))
		if target == int(observation.observer_seat_id): return false
		var own := _player(int(observation.observer_seat_id), observation)
		if own.get("identity_id", "") == "spy" and _player(target, observation).get("is_lord", false):
			return _living_count(observation) <= 2
		if difficulty == "hard": return _relation(target, observation) > -0.5
		return _relation(target, observation) >= 0
	if reason == "guanshifu_discard_two" and difficulty in ["normal", "hard"]:
		var cards: Array = request.get("card_candidates", []).duplicate()
		_sort_cards(cards, observation, false)
		return cards.size() < 2 or _card_value(int(cards[1]), observation) >= 30.0
	return false

## Compare removing one delayed trick with sacrificing the two cheapest legal cards.
func _judgment_removal_value(card_id: int, observation: Dictionary) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var skills: Array = own.get("hero_runtime", {}).get("skills", [])
	match str(_face(card_id, observation).get("definition_id", "")):
		"lebusishu":
			if skills.has("huijian"): return 0.0
			return 25.0 + 5.0 * mini(6, int(own.get("hand_count", 0)))
		"bingliangcunduan":
			return 45.0 if skills.has("wuliang") else 18.0
		"shandian":
			var vulnerable: bool = int(own.get("health", 4)) <= 3 or own.get("flags", []).has("CHAINED")
			return 30.0 if vulnerable else 12.0
	return 0.0

func _target_low_value(target: int, observation: Dictionary) -> bool:
	var tp := _player(target, observation)
	if tp.is_empty(): return true
	if int(tp.get("hand_count", 0)) > 0: return false
	for zone in ["equipment", "treasure", "judgment"]:
		if not tp.get(zone, []).is_empty(): return false
	return true

func _target_cheap_vs_aoe(target: int, trick_def: String, observation: Dictionary) -> bool:
	var tp := _player(target, observation)
	if tp.is_empty(): return true
	return int(tp.get("hand_count", 0)) >= 2

func _option(options: Array, request: Dictionary, observation: Dictionary) -> Variant:
	if wuyong_strategy_enabled and difficulty in ["normal", "hard"]:
		var choice := Wuyong.option(self, observation, request)
		if choice != "" and options.has(choice): return choice
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled:
		var alternative := Fengjiuge.floor_weapon_option(self, options, request, observation)
		if alternative != "": return alternative
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
	if reason == "landlord_farmer_death_reward" and options.has("回复1点体力"):
		var own := _player(int(observation.observer_seat_id), observation)
		return "回复1点体力" if int(own.get("health", 4)) <= 2 else "摸两张牌"
	if reason in ["wuyong_tiewan_response", "longgong_sangong"] and context.has("forced_slash_target_seat_id"):
		if _known_friend(int(context.forced_slash_target_seat_id), observation): return "自行响应"
	if reason in ["wu_yizhi", "wu_anxu", "wu_longting", "wu_yaowei", "wu_palace", "wu_jimo"]:
		if reason in ["wu_yaowei", "wu_longting"] and _known_friend(int(context.target_seat_id), observation): return "pass"
		if reason == "wu_jimo":
			var own := _player(int(observation.observer_seat_id), observation)
			if not own.get("hero_runtime", {}).get("longren_jimie", false):
				var rescue := 0
				for face in observation.get("own_hand", []):
					if face.definition_id in ["tao", "jiu"]: rescue += 1
				if rescue > -int(own.health): return "pass"
		return request.options[0]
	if reason == "hudao": return "转移给凤九歌"
	if reason == "xunji": return "发动寻己" if options.has("发动寻己") else options[0]
	if reason == "mingge_count":
		return Tactics.mingge_removal_option(options)
	if reason == "mingge_prepare": return "发动命歌"
	if reason == "honglian_shilian": return "开始石莲判定"
	if reason == "honglian_chunqiu": return "气运-1，恢复并摸牌"
	if reason == "honglian_huiwu":
		var own := _player(int(observation.observer_seat_id), observation)
		var record: Dictionary = own.get("hero_runtime", {}).get("huiwu_record", {})
		var can_restore: bool = not record.is_empty() and (mini(int(record.health), int(own.max_health)) > int(own.health) or (int(record.hand) > int(own.hand_count) and int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0)) > 0))
		return "恢复上次记录" if can_restore else "记录当前状态"
	if reason == "honglian_guangyin":
		var own := _player(int(observation.observer_seat_id), observation)
		for target in observation.players:
			if not _known_friend(int(target.seat_id), observation): continue
			var choice: String = "前有古人" if int(target.seat_number) < int(own.seat_number) and not target.alive else "后有来者" if int(target.seat_number) > int(own.seat_number) and target.alive else "pass"
			if choice != "pass" and options.has(choice): return choice
		return "pass"
	if reason == "honglian_zhouli_name":
		if options.has("shan"): return "shan"
		return options[0]
	if reason == "qihai_clear": return "弃置全部手牌和装备" if _relation(int(request.get("context", {}).get("target_seat_id", -1)), observation) > 0 else "pass"
	if reason == "qihai_jueji": return "发动绝计并阵亡" if _qihai_action_score("jueji", observation) > 0 else "pass"
	if reason in ["wuyong_tiewan_offer", "wuyong_tiewan_response"]: return "发动铁腕"
	if reason == "wuyong_yinren": return "发动隐忍"
	if reason == "boqing_draw_offer": return "摸一张牌"
	if reason == "jiantian_mingbai":
		var score := 0.0
		var actor := _player(int(context.get("target_seat_id", -1)), observation)
		for target in context.get("damage_targets", []):
			var p := _player(int(target), observation)
			if not Tactics.fire_attack_can_resolve(request, actor, p): return "pass"
			var rel := _relation(int(target), observation)
			if difficulty == "hard" and rel < 0 and int(p.get("health", 4)) <= 1: return "pass"
			score += rel * (2.0 if int(p.get("health", 4)) <= 1 else 1.0)
		var own := _player(int(observation.observer_seat_id), observation)
		for face in own.get("treasure", []):
			if face.get("definition_id", "") == "jiantian_ta" and int(face.get("durability", 0)) == 1 and int(own.get("max_health", 0)) <= 1: return "pass"
		return "发动命败" if score > 0 else "pass"
	if reason == "longgong_sanqi_suit":
		return options[_hash_value("sanqi_suit", request) % options.size()]
	if reason == "longgong_longjia":
		if options.has("发动龙甲"): return "发动龙甲"
	if reason == "longgong_sanqi":
		if options.has("发动三气归来"): return "发动三气归来"
	if reason == "longgong_longzu":
		if options.has("发动龙人寂灭"): return "发动龙人寂灭"
	if reason == "longgong_sanqi_rescue":
		return _choose_sanqi_rescue_suit(options, request, observation)
	if reason == "baguazhen_confirm":
		# A free judgement chance for a dodge is always worth taking.
		for token in ["use_baguazhen", "activate_baguazhen", "yes", "activate", "invoke", "confirm"]:
			if options.has(token): return token
	if reason == "cixiongshuangguijian_confirm":
		for token in ["activate_cixiong_shuang_gu_jian", "yes", "activate", "invoke", "confirm"]:
			if options.has(token): return token
	if reason in ["effect_dismantle_pick", "effect_snatch_pick", "hanbingjian_pick"]:
		return _pick_one_option(options, request, observation, reason == "effect_snatch_pick")
	if reason == "zhuqueyushan_convert":
		var target := int(request.get("context", {}).get("target_seat_id", -1))
		var declared: Array = request.get("context", {}).get("targets", [])
		if fengjiuge_strategy_enabled and options.has("keep_normal") and Fengjiuge.harms_guardian(self,
			{"definition_id": "huosha", "targets": declared if not declared.is_empty() else [target]}, observation):
			return "keep_normal"
		if not declared.is_empty(): target = int(declared[0])
		var tp := _player(target, observation)
		if difficulty == "hard":
			var card_id := int(request.get("context", {}).get("card_id", -1))
			var fire := {"definition_id": "huosha", "name": "use_card", "card_id": card_id}
			var normal := {"definition_id": "sha", "name": "use_card", "card_id": card_id}
			var fire_damage := _predicted_damage(fire, target, observation)
			var normal_damage := _predicted_damage(normal, target, observation)
			var gain := 12.0 * (fire_damage - normal_damage) + _chain_collateral_score(fire, target, observation, fire_damage)
			if gain > 0.0 and options.has("convert_to_fire"): return "convert_to_fire"
			if options.has("keep_normal"): return "keep_normal"
		var chained := false
		for p in observation.get("players", []):
			if not p.get("flags", []).is_empty() and p.get("flags", []).has("CHAINED"):
				if int(p.get("seat_id", -1)) == target: chained = true
		var tengjia := false
		for equip in tp.get("equipment", []):
			if str(equip.get("definition_id", "")) == "tengjia": tengjia = true
		if (chained or tengjia) and options.has("convert_to_fire"): return "convert_to_fire"
		if options.has("keep_normal"): return "keep_normal"
	if reason == "weapon_damage_alternative":
		if options.has("accept_damage"): return "accept_damage"
	if reason.begins_with("fairy_"):
		if reason == "fairy_fanghua": return "发动芳华"
		if reason == "fairy_liuli_gain": return "获得净魂仙气"
		if reason == "fairy_lianbu": return "获得无懈可击" if options.has("获得无懈可击") else "获得闪"
		if reason == "fairy_zunya":
			var own := _player(int(observation.observer_seat_id), observation)
			return "发动尊雅" if int(observation.get("round", 0)) > 1 and int(own.get("health", 4)) <= 2 else "pass"
		if reason == "fairy_qi_offer":
			var target := _player(int(request.get("context", {}).get("target_seat_id", -1)), observation)
			var useful: bool = not target.get("judgment", []).is_empty() or target.get("flags", []).has("CHAINED") or target.get("flags", []).has("FLIPPED")
			return "使用净魂仙气" if useful and _relation(int(target.get("seat_id", -1)), observation) < 0 else "pass"
		if reason == "fairy_qi_region":
			if options.has("清空判定区"): return "清空判定区"
			for option in options:
				if option == "清空判定区" or str(option).begins_with("保留"): return option
		if reason == "fairy_qi_states": return "消除横置与翻面"
	if difficulty in ["normal", "hard"]:
		if reason == "cixiongshuangguijian_choice":
			for token in ["let_source_draw_one", "draw", "let_source_draw"]:
				if options.has(token) and observation.get("own_hand", []).size() <= 1: return token
	return options[0]

## Choose which visible/hidden card to dismantle or snatch. Uses only public faces
## plus the target's hand count.
func _pick_one_option(options: Array, request: Dictionary, observation: Dictionary, stealing: bool) -> Variant:
	if fengjiuge_strategy_enabled and fengjiuge_counter_enabled:
		var priority := Fengjiuge.counter_pick(self, options, request, observation)
		if priority != "": return priority
	if wushuai_counter_enabled:
		var palace_pick := Wushuai.counter_pick(self, options, request, observation, stealing)
		if palace_pick != "": return palace_pick
	var target := int(request.get("context", {}).get("target_seat_id", -1))
	var tp := _player(target, observation)
	var hand_count := int(tp.get("hand_count", 0))
	var rel := _relation(target, observation)
	var best: Variant = options[0]
	var best_score := -1000.0
	for option in options:
		var text := str(option)
		var score := 0.0
		if text == "random_hand":
			score = 5.0
			if hand_count <= 0: score = -50.0
			elif hand_count == 1: score = 7.0
			elif hand_count >= 3: score = 4.5
		elif text.begins_with("card:"):
			var card_id := int(text.substr(5))
			var face := _face(card_id, observation)
			var definition := str(face.get("definition_id", ""))
			var in_judgment := false
			for judgment_face in tp.get("judgment", []):
				if int(judgment_face.get("card_id", -1)) == card_id: in_judgment = true
			if in_judgment:
				if _harmful_control(face, tp):
					score = 20.0 if rel < -0.3 else -5.0
				else:
					score = 2.0
			else:
				score = _equipment_take_value(definition, observation, stealing)
		if score > best_score:
			best_score = score
			best = option
	return best

func _equipment_take_value(definition: String, observation: Dictionary, stealing: bool) -> float:
	var own := _player(int(observation.get("observer_seat_id", -1)), observation)
	var has_armor := false
	var has_weapon := false
	for face in own.get("equipment", []):
		var def := str(face.get("definition_id", ""))
		if def in ["baguazhen", "renwangdun", "baiyinshizi", "tengjia"]: has_armor = true
		if def in ["zhugeliannu", "qinggangjian", "hanbingjian", "qinglongyanyuedao", "zhangbashemao", "guanshifu", "fangtianhuaji", "qilinong"]: has_weapon = true
	match definition:
		"longgong_palace":
			return (14.0 if stealing else 12.5) if wushuai_counter_enabled else 4.0
		"baguazhen", "renwangdun":
			return 9.0 if (stealing and not has_armor) else 8.0
		"tengjia", "baiyinshizi":
			return 8.0 if (stealing and not has_armor) else 7.0
		"qinggangjian", "zhugeliannu", "gudingdao":
			return 8.5 if (stealing and not has_weapon) else 7.5
		"qinglongyanyuedao", "zhangbashemao", "fangtianhuaji", "guanshifu", "hanbingjian", "qilinong":
			return 7.0 if (stealing and not has_weapon) else 6.5
		"chitu", "dayuan", "zihuangfeidian", "dilu", "jueying", "zhuahuangfeidian", "hualiu":
			return 6.5
	return 4.0

func _choose_sanqi_rescue_suit(options: Array, request: Dictionary, observation: Dictionary) -> Variant:
	if options.has("使用桃"): return "使用桃"
	if options.has("使用酒"): return "使用酒"
	const SUIT_MAP := {
		"spade": 0, "heart": 1, "club": 2, "diamond": 3,
		"黑桃": 0, "红桃": 1, "梅花": 2, "方块": 3
	}
	var suit_options: Array = []
	for opt in options:
		var s := str(opt)
		if SUIT_MAP.has(s):
			suit_options.append(opt)
	if suit_options.is_empty():
		return "pass" if options.has("pass") else options[0]
	if suit_options.size() == 1:
		return suit_options[0]

	var total_shans := 0
	var total_taos := 0
	for face in observation.get("own_hand", []):
		var def := str(face.get("definition_id", ""))
		if def == "shan": total_shans += 1
		elif def in ["tao", "jiu"]: total_taos += 1

	var best_suit: Variant = suit_options[0]
	var min_cost: float = 1e9

	for opt in suit_options:
		var suit_idx: int = int(SUIT_MAP[str(opt)])
		var count := 0
		var card_val_sum := 0.0
		var suit_shans := 0
		var suit_taos := 0

		for face in observation.get("own_hand", []):
			if int(face.get("suit", -1)) == suit_idx:
				count += 1
				var cid := int(face.get("card_id", -1))
				var cval := _card_value(cid, observation)
				card_val_sum += cval
				var def := str(face.get("definition_id", ""))
				if def == "shan": suit_shans += 1
				elif def in ["tao", "jiu"]: suit_taos += 1

		# Cost evaluation:
		# 1. Total strategic value of cards sacrificed
		# 2. Number of cards discarded penalty (preserving more hand cards after reviving to 1 HP)
		# 3. Defensive retention penalty (preserving life-saving Peach/Wine or sole Dodge at lethal 1 HP)
		var cost := card_val_sum + float(count) * 10.0
		if total_taos > 0 and suit_taos == total_taos:
			cost += 40.0
		if total_shans > 0 and suit_shans == total_shans:
			cost += 25.0

		if cost < min_cost:
			min_cost = cost
			best_suit = opt

	return best_suit

static func _key(action: Dictionary) -> String:
	return Canonical.digest(action)

static func _hash_value(key: String, request: Dictionary) -> int:
	return (str(request.get("session_id", "")) + ":" + str(request.get("seq", 0)) + ":" + key).sha256_text().substr(0, 7).hex_to_int()

func snapshot() -> Dictionary:
	return {
		"type": "ai",
		"schema": "f6-ai-1",
		"policy_id": "hash-visible" if difficulty == "hash" else POLICY_ID,
		"policy_version": POLICY_VERSION,
		"difficulty": difficulty,
		"think_delay_ms": think_delay_ms,
		"decisions": decisions,
		"event_cursor": event_cursor,
		"lord_tendency": lord_tendency.duplicate(true),
		"cancelled_actions": cancelled_actions.duplicate(true),
		"last_attempted_action": last_attempted_action,
		"last_attempted_state_key": last_attempted_state_key
	}

func restore(data: Dictionary) -> bool:
	if not data is Dictionary: return false
	if data.get("type") != "ai" or data.get("schema") != "f6-ai-1": return false
	var ver: Variant = data.get("policy_version")
	if not ver is String or ver != POLICY_VERSION: return false
	var diff: Variant = data.get("difficulty")
	if not diff is String or diff not in DIFFICULTIES: return false
	var pid: Variant = data.get("policy_id")
	var expected_pid: String = "hash-visible" if diff == "hash" else POLICY_ID
	if not pid is String or pid != expected_pid: return false

	var dec: Variant = data.get("decisions")
	if not dec is int or int(dec) < 0: return false
	var cur: Variant = data.get("event_cursor")
	if not cur is int or int(cur) < 0: return false
	var delay: Variant = data.get("think_delay_ms")
	if not delay is int or int(delay) < 0 or int(delay) > 60000: return false

	var tendency: Variant = data.get("lord_tendency")
	if not tendency is Dictionary: return false
	for seat in tendency:
		if not seat is int or int(seat) <= 0 or int(seat) > 8: return false
		var val: Variant = tendency[seat]
		if not val is int or absi(int(val)) > 12: return false

	var cancelled: Variant = data.get("cancelled_actions")
	if not cancelled is Dictionary: return false
	for action_name in cancelled:
		if not (action_name is String or action_name is StringName): return false
		if str(action_name).is_empty(): return false
		var skey: Variant = cancelled[action_name]
		if not skey is String or str(skey).is_empty(): return false

	var last_act: Variant = data.get("last_attempted_action")
	if not last_act is String: return false
	var last_key: Variant = data.get("last_attempted_state_key")
	if not last_key is String: return false

	var s_last_act: String = str(last_act)
	var s_last_key: String = str(last_key)
	if s_last_act.is_empty() != s_last_key.is_empty():
		return false
	if not s_last_act.is_empty():
		if cancelled.has(s_last_act) and cancelled[s_last_act] != s_last_key:
			return false

	difficulty = str(diff)
	think_delay_ms = int(delay)
	decisions = int(dec)
	event_cursor = int(cur)
	lord_tendency = tendency.duplicate(true)
	cancelled_actions = cancelled.duplicate(true)
	last_attempted_action = s_last_act
	last_attempted_state_key = s_last_key
	return true

