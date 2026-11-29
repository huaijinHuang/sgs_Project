## F6 / AUTH-B-STAGE-001. Detached visible data only; no rule object or RNG.
## v9: corrected camp perspective; hard tactical damage, chain risk and weapon setup.
extends RefCounted
const Base = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const POLICY_ID := "difficulty-visible"
const POLICY_VERSION := "9"
const DIFFICULTIES := ["easy", "normal", "hard", "hash"]
const ATTACKS := ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", "jiedao"]
## Damage causes that the source deliberately caused. Chain conduction and skill
## side effects are not evidence about the source's identity.
const INTENTIONAL_DAMAGE_CAUSES := ["slash", "vision_slash", "duel", "juedou", "huogong", "nanmanruqin", "wanjianqifa", "quanjian"]
const HOSTILE_TO_LORD_DEFS := ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", "jiedao", "nanmanruqin", "wanjianqifa"]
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

	var cur_key := _state_key(observation)
	if last_attempted_state_key != "" and cur_key != last_attempted_state_key:
		cancelled_actions.clear()

	var kind := str(request.get("kind_token", ""))
	var payload := {"kind": kind}
	match kind:
		"CHOOSE_ACTION":
			var actions: Array = request.get("actions", []).duplicate(true)
			var candidates: Array = []
			for action in actions:
				var aname := str(action.get("name", ""))
				if cancelled_actions.get(aname, "") == cur_key:
					continue
				if not _harms_known_friend(action, observation): candidates.append(action)
			if candidates.is_empty():
				for action in actions:
					if str(action.get("name", "")) == "pass":
						candidates.append(action)
						break
			# Never dead-end on a full veto: fall back to every legal action.
			if candidates.is_empty(): candidates = actions.duplicate(true)
			if candidates.is_empty(): return {"ok": false, "error": "NO_SAFE_LEGAL_ACTION"}
			candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var sa := _action_score(a, observation, request)
				var sb := _action_score(b, observation, request)
				return sa > sb if sa != sb else _key(a) < _key(b))
			var action: Dictionary = candidates[0]
			payload["action_kind"] = action.get("name", "")
			for key in ["card_id", "targets", "effect_scope_id", "forced_slash_target_seat_id"]:
				if action.has(key): payload[key] = action[key]
			if payload.action_kind == "use_vision_slash":
				var cost: Array = observation.get("own_hand_card_ids", []).duplicate()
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
				else:
					_sort_cards(cards, observation, reason == "harvest_choose")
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
			if reason == "honglian_guangyin_target":
				targets.sort_custom(func(a: int, b: int): return _relation(a, observation) < _relation(b, observation))
			elif reason == "honglian_mingjia":
				targets.sort_custom(func(a: int, b: int): return int(_player(a, observation).get("health", 0)) > int(_player(b, observation).get("health", 0)))
			else: targets.sort_custom(func(a: int, b: int) -> bool: return _target_score(a, observation) > _target_score(b, observation) if _target_score(a, observation) != _target_score(b, observation) else a < b)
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
	var visible_camp := str(other.get("camp_id", ""))

	if _living_count(observation) == 2:
		# In any active 1v1 duel, the other player is guaranteed to be an enemy.
		return 1.0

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
	var camp := str(own.get("camp_id", ""))
	if camp != "" and camp == target.get("camp_id") and camp != "camp_spy": return true
	if camp == "camp_lord" and target.get("is_lord", false): return true
	# Public identity overrides historical guesses about that seat.
	if str(target.get("camp_id", "")) != "": return false
	if difficulty == "hard":
		# Inferred allies: neighbours who have been helping our camp.
		if camp == "camp_lord" and int(lord_tendency.get(seat, 0)) <= -4: return true
		if camp == "camp_rebel" and int(lord_tendency.get(seat, 0)) >= 4: return true
	return false

func _harms_known_friend(action: Dictionary, observation: Dictionary) -> bool:
	var name := str(action.get("definition_id", ""))
	if name in ["nanmanruqin", "wanjianqifa"]:
		for player in observation.get("players", []):
			if player.get("alive", false) and int(player.seat_id) != int(observation.observer_seat_id) and _known_friend(int(player.seat_id), observation):
				var immune := false
				for eq in player.get("equipment", []):
					if str(eq.get("definition_id", "")) == "tengjia":
						immune = true
						break
				if not immune: return true
	if name not in ATTACKS and action.get("name") != "use_vision_slash": return false
	for target in action.get("targets", []):
		if _known_friend(int(target), observation): return true
	if action.has("forced_slash_target_seat_id") and _known_friend(int(action.forced_slash_target_seat_id), observation): return true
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

func _predict_slash_damage(candidate: Dictionary, target_seat: int, observation: Dictionary, with_wine: bool) -> int:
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
		amount += 1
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
		var boosted: bool = difficulty == "hard" and own.get("flags", []).has("JIU_BOOST_READY")
		return _predict_slash_damage(candidate, target_seat, observation, boosted)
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

	# 2v2 mode: delayed tricks prioritize the immediately next-acting enemy
	if Modes.has_public_camps(StringName(observation.get("mode_id", ""))) and def in ["lebusishu", "bingliangcunduan"] and rel > 0.05:
		var observer_seat := int(observation.get("observer_seat_id", -1))
		var next_seats := [ (observer_seat % 4) + 1, ((observer_seat + 1) % 4) + 1, ((observer_seat + 2) % 4) + 1 ]
		for s in next_seats:
			var sp := _player(s, observation)
			if sp.get("alive", false) and _relation(s, observation) > 0.05:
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
	var is_damaging := def in ["sha", "huosha", "leisha", "juedou", "huogong"] or name == "use_vision_slash"
	if is_damaging:
		if predicted == 0:
			score -= 45.0 if difficulty == "hard" else 20.0
		elif predicted > 0:
			var tp := _player(target_seat, observation)
			var hp := int(tp.get("health", 4))
			if difficulty == "hard":
				score += 12.0 * maxi(0, mini(predicted, hp) - 1) * maxf(0.0, rel)
				score += _chain_collateral_score(action, target_seat, observation, predicted)
			if predicted >= hp and rel > 0.05:
				score += 20.0 if difficulty == "hard" else 8.0
				if int(tp.get("hand_count", 0)) == 0 and difficulty == "hard": score += 8.0

				# 3. Qin Baisheng Tongfeng countermeasure: prevent Lord/Core from suffering 1-HP flip
				if difficulty == "hard":
					var t_skills: Array = tp.get("hero_runtime", {}).get("skills", [])
					if t_skills.has("tongfeng") or str(tp.get("hero_id", "")) == "qinbaisheng":
						if _living_count(observation) <= 2:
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

			# 4. Longgong Longjia countermeasure & Shang death induction
			if difficulty == "hard":
				var t_skills: Array = tp.get("hero_runtime", {}).get("skills", [])
				if t_skills.has("longjia") or str(tp.get("hero_id", "")) == "longgong":
					var cface := _face(int(action.get("card_id", -1)), observation)
					var suit := int(cface.get("suit", -1))
					if _is_black_suit(suit):
						score -= 10.0
					elif _is_red_suit(suit):
						score += 6.0
					var shang := int(tp.get("hero_runtime", {}).get("shang_count", 0))
					if shang >= 10 and shang <= 12 and rel > 0.05:
						score += 20.0
		else:
			var hp2 := int(_player(target_seat, observation).get("health", 4))
			if difficulty == "hard" and def == "huogong": score += _chain_collateral_score(action, target_seat, observation, 1)
			if hp2 <= 1 and rel > 0.05:
				score += 8.0 if difficulty == "hard" else 3.0
	# A working armour makes a plain slash less reliable; qinggangjian ignores it.
	if is_damaging and predicted != 0 and not _can_ignore_armor(observation, def) and not _player(int(observation.observer_seat_id), observation).get("hero_runtime", {}).get("skills", []).has("duzun"):
		for equip in _player(target_seat, observation).get("equipment", []):
			if str(equip.get("definition_id", "")) == "baguazhen":
				score -= 6.0 if difficulty == "hard" else 3.0
	return score

func _qihai_action_score(skill: String, observation: Dictionary) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var hu := int(own.get("hu_count", 0))
	var cards: Array = observation.get("own_hand_card_ids", []).duplicate()
	_sort_cards(cards, observation, false)
	var alive: Array = observation.get("players", []).filter(func(p: Dictionary): return p.get("alive", false))
	var cost: int = alive.size() if skill == "qihai" else hu
	var cost_value := 0.0
	for id in cards.slice(0, cost): cost_value += _card_value(int(id), observation) * 0.25
	var best := -100.0
	var total := 0.0
	var enemy_lord_killed := false
	if skill == "jueji" and (own.get("is_lord", false) or own.get("identity_id", "") == "spy"): return -100.0
	for player in alive:
		var target := int(player.seat_id)
		if target == int(observation.observer_seat_id) or _is_target_card_protected(target, observation): continue
		var rel := _relation(target, observation)
		var amount := 1
		if skill == "huang" and cards.size() >= 2 * hu: amount += hu
		if skill == "jueji":
			amount = ceili(float(hu) / float(_visible_distance(target, int(observation.observer_seat_id), observation) + 1))
			# Jueji is ordinary damage and retains armor reduction.
			for equip in player.get("equipment", []):
				if equip.get("definition_id", "") == "baiyinshizi": amount = mini(amount, 1)
		var lethal: bool = amount >= int(player.get("health", 4)) and amount > 0
		if skill == "jueji" and player.get("is_lord", false) and lethal:
			if rel <= 0: return -100.0
			enemy_lord_killed = true
		var value := rel * (18.0 * amount + (40.0 if lethal else 0.0))
		if skill == "qihai" and rel > 0: value += minf(16.0, float(player.get("hand_count", 0)) * 2.0)
		total += value
		if rel > 0 and not _known_friend(target, observation): best = maxf(best, value)
	if skill == "jueji":
		if enemy_lord_killed: return total + 100.0
		return total - 90.0 if int(own.get("health", 5)) <= 2 else -100.0
	if skill == "huang": return best - cost_value
	return total - cost_value + 5.0

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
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
	if aname == "wuxianfeng": return 90.0
	if aname == "tiewan": return 45.0
	if aname == "songyoufeng":
		var own := _player(int(observation.observer_seat_id), observation)
		var count := int(own.get("ren_count", 0))
		if count < 2: return -100.0
		var best_target_score := -100.0
		for player in observation.get("players", []):
			var seat := int(player.get("seat_id", -1))
			if seat == int(observation.observer_seat_id) or not player.get("alive", false): continue
			var health := int(player.get("health", 0))
			if health <= 0 or count < 2 * health: continue
			if _known_friend(seat, observation): continue
			if _visible_distance(int(observation.observer_seat_id), seat, observation) != 1: continue
			if _is_target_card_protected(seat, observation): continue
			var t_score := _target_score(seat, observation)
			if t_score > best_target_score:
				best_target_score = t_score
		if best_target_score <= -50.0: return -100.0
		return 20.0 + best_target_score
	if aname == "quanjian":
		var best := -10.0
		for player in observation.get("players", []):
			if not player.get("alive", false) or _known_friend(int(player.seat_id), observation): continue
			var runtime: Dictionary = player.get("hero_runtime", {})
			if int(observation.get("round", 0)) == 1 and runtime.get("skills", []).has("qinggui_guanghuan"): continue
			if int(observation.get("round", 0)) > 0 and int(runtime.get("zunya_round", 0)) == int(observation.round): continue
			best = maxf(best, 26.0 + _target_score(int(player.seat_id), observation))
		if difficulty == "easy": return best if best > 0.0 else -100.0
		return best
	if aname == "longzu":
		var value := -1.0
		for player in observation.get("players", []):
			if player.get("alive", false) and player.get("faction_id", "") == "longren": value -= _relation(int(player.seat_id), observation) * 40.0
		if difficulty == "easy": return value if value > 0.0 else -100.0
		return value
	if difficulty == "hash": return float(_hash_value(_key(action), request))
	if aname.begins_with("xianling_"):
		if action.name == "xianling_1": return 54.0
		if action.name == "xianling_2":
			var score := 0.0
			for player in observation.get("players", []):
				if player.get("alive", false): score -= _relation(int(player.seat_id), observation) * (float(player.max_health) - float(player.health)) * 8.0
			return score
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
		return 60.0 + wounded * 5.0 if wounded > 0 else -10.0
	if definition == "wuzhongshengyou": return 55.0
	if definition == "shandian": return -5.0
	if definition in ["nanmanruqin", "wanjianqifa", "taoyuanjieyi"]:
		var score := 0.0
		for player in observation.get("players", []):
			if not player.get("alive", false) or int(player.seat_id) == int(observation.observer_seat_id): continue
			if definition == "taoyuanjieyi": score -= _relation(int(player.seat_id), observation) * (float(player.max_health) - float(player.health)) * 8.0
			else:
				var has_tengjia := false
				for eq in player.get("equipment", []):
					if str(eq.get("definition_id", "")) == "tengjia":
						has_tengjia = true
						break
				if has_tengjia:
					continue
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
		return score
	if definition == "jiedao":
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
		for target in action.get("targets", []):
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
		if definition == "huogong":
			if observation.get("own_hand_card_ids", []).size() < 2: score -= 20.0
			else: score -= 6.0
		return score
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
	var pressure := 0
	for player in observation.get("players", []):
		if player.get("alive", false) and int(player.seat_id) != int(observation.observer_seat_id) and _relation(int(player.seat_id), observation) >= 0: pressure += 1
	match definition:
		"tao": return 50.0 + (float(own.get("max_health", 4)) - float(own.get("health", 4))) * 5.0
		"jiu":
			var hp := float(own.get("health", 4))
			if hp <= 1:
				return 65.0
			elif hp == 2:
				return 25.0
			return 15.0 if _has_slash(observation) else 8.0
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
				return maxf(12.0, base_val - idx * 12.0)
			return base_val
		"wuxiekeji":
			if difficulty == "hard":
				return 25.0 + 5.0 + _nullify_hold_bonus(observation)
			return 25.0
		"wuzhongshengyou": return 40.0
		"sha", "huosha", "leisha":
			var val := 15.0
			if difficulty == "hard":
				var own_skills: Array = own.get("hero_runtime", {}).get("skills", [])
				if own_skills.has("jiandun") or str(own.get("hero_id", "")) == "boqing":
					val += 10.0
				if definition in ["huosha", "leisha"]:
					val += 3.0
			return val
		"shandian": return 1.0
	return 10.0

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
	if reason == "wuyong_yinren_cards":
		var player := _player(int(observation.observer_seat_id), observation)
		return not player.get("hero_runtime", {}).has("qibing_awakened")
	if reason == "qihai_huang_boost":
		var target := int(request.get("context", {}).get("target_seat_id", -1))
		return _relation(target, observation) <= 0 or _is_target_card_protected(target, observation)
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
		if difficulty == "hard": return _relation(target, observation) > -0.5
		return _relation(target, observation) >= 0
	if reason == "guanshifu_discard_two" and difficulty in ["normal", "hard"]:
		var cards: Array = request.get("card_candidates", []).duplicate()
		_sort_cards(cards, observation, false)
		return cards.size() < 2 or _card_value(int(cards[1]), observation) >= 30.0
	return false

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
	var reason := str(request.get("context", {}).get("reason", ""))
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
		for target in request.get("context", {}).get("damage_targets", []): score += _relation(int(target), observation)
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
	if reason in ["effect_dismantle_pick", "effect_snatch_pick"]:
		return _pick_one_option(options, request, observation, reason == "effect_snatch_pick")
	if reason == "zhuqueyushan_convert":
		var target := int(request.get("context", {}).get("target_seat_id", -1))
		var declared: Array = request.get("context", {}).get("targets", [])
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
				# Removing a harmful delayed trick only helps when the target is ours.
				score = 8.0 if rel < -0.3 else 3.0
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

