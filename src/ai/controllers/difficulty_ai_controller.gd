## F6 / AUTH-B-STAGE-001. Detached visible data only; no rule object or RNG.
extends RefCounted
const Base = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const POLICY_ID := "difficulty-visible"
const POLICY_VERSION := "2"
const DIFFICULTIES := ["easy", "normal", "hard", "hash"]
const ATTACKS := ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", "jiedao"]
var difficulty: String = "normal"
var think_delay_ms: int = 0
var decisions: int = 0
var event_cursor: int = 0
var lord_tendency: Dictionary = {}

func configure(level: String, delay_ms: int = 0) -> bool:
	if level not in DIFFICULTIES or delay_ms < 0 or delay_ms > 60000: return false
	difficulty = level
	think_delay_ms = delay_ms
	return true

func public_event_cursor() -> int:
	return event_cursor

func choose(observation: Dictionary, request: Dictionary) -> Dictionary:
	if not observation.get("ok", false) or not request.get("candidates_visible", false): return {"ok": false, "error": "NOT_OWN_REQUEST"}
	if observation.get("mode_id", "") not in ["classic_identity_5", "classic_identity_8"]: return {"ok": false, "error": "UNSUPPORTED_AI_MODE"}
	_learn(observation)
	var kind := str(request.get("kind_token", ""))
	var payload := {"kind": kind}
	match kind:
		"CHOOSE_ACTION":
			var actions: Array = request.get("actions", []).duplicate(true)
			var candidates: Array = []
			for action in actions:
				if not _harms_known_friend(action, observation): candidates.append(action)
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
		"CHOOSE_CARDS":
			var cards: Array = request.get("card_candidates", []).duplicate()
			var minimum := int(request.get("min_count", 0))
			var maximum := int(request.get("max_count", 0))
			var reason := str(request.get("context", {}).get("reason", ""))
			if request.get("can_pass", false) and (_pass_cards(reason, observation, request) or cards.size() < minimum):
				payload["pass"] = true
			else:
				if cards.size() < minimum: return {"ok": false, "error": "NO_LEGAL_CARDS"}
				if reason == "pin_dian_submit" and difficulty in ["normal", "hard"]:
					cards.sort_custom(func(a: int, b: int) -> bool:
						var ra := int(_face(a, observation).get("rank", 0))
						var rb := int(_face(b, observation).get("rank", 0))
						return ra > rb if ra != rb else a < b)
				else:
					_sort_cards(cards, observation, reason == "harvest_choose")
				payload["card_ids"] = cards.slice(0, mini(cards.size() if maximum < 0 else maximum, maxi(minimum, 1)))
		"CHOOSE_TARGETS":
			var targets: Array = request.get("target_candidates", []).duplicate()
			if request.get("context", {}).get("reason", "") in ["qinbaisheng_quanjian", "wuyong_songyoufeng_target"]:
				targets = targets.filter(func(seat: int): return not _known_friend(seat, observation))
				if targets.is_empty():
					return {"ok": true, "payload": {"kind": kind, "targets": []}}
			var minimum := int(request.get("min_targets", 0))
			if targets.size() < minimum: return {"ok": false, "error": "NO_LEGAL_TARGETS"}
			targets.sort_custom(func(a: int, b: int) -> bool: return _target_score(a, observation) > _target_score(b, observation) if _target_score(a, observation) != _target_score(b, observation) else a < b)
			payload["targets"] = targets.slice(0, minimum)
		"CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE":
			var options: Array = request.get("options", []).duplicate()
			options.sort()
			if options.is_empty():
				if not request.get("can_pass", false): return {"ok": false, "error": "NO_LEGAL_OPTIONS"}
				payload["pass"] = true
			else:
				payload["option"] = _option(options, request, observation)
				if kind == "JUDGMENT_CHOICE": payload["rank"] = clampi(1, int(request.get("context", {}).get("rank_min", 1)), int(request.get("context", {}).get("rank_max", 13)))
		_: return {"ok": false, "error": "UNKNOWN_REQUEST:" + kind}
	decisions += 1
	return {"ok": true, "payload": payload}

func _learn(observation: Dictionary) -> void:
	var lord := -1
	for player in observation.get("players", []):
		if player.get("is_lord", false): lord = int(player.seat_id)
	for event in observation.get("public_events", []):
		var seq := int(event.get("seq", 0))
		if seq <= event_cursor: continue
		var data: Dictionary = event.get("payload", {})
		var actor := int(data.get("source_seat_id", -1))
		var target := int(data.get("target_seat_id", data.get("seat_id", -1)))
		if actor > 0 and actor != target and target == lord:
			var delta := 2 if event.get("type") == "DAMAGE_APPLIED" else -2 if event.get("type") == "HEALTH_RECOVERED" else 0
			if delta != 0: lord_tendency[actor] = clampi(int(lord_tendency.get(actor, 0)) + delta, -12, 12)
		event_cursor = seq

func _player(seat: int, observation: Dictionary) -> Dictionary:
	for player in observation.get("players", []):
		if int(player.get("seat_id", -1)) == seat: return player
	return {}

func _relation(seat: int, observation: Dictionary) -> float:
	var own := _player(int(observation.observer_seat_id), observation)
	var other := _player(seat, observation)
	if seat == int(observation.observer_seat_id): return -1.0
	var camp := str(own.get("camp_id", ""))
	var visible_camp := str(other.get("camp_id", ""))
	if camp == "camp_spy":
		var living := 0
		for p in observation.get("players", []):
			if p.get("alive", false): living += 1
		if other.get("is_lord", false) and living > 2: return -0.5
		return 0.5
	if visible_camp != "":
		if camp == visible_camp: return -1.0
		return 1.0
	if difficulty == "hard":
		var tendency := float(lord_tendency.get(seat, 0)) / 12.0
		return tendency if camp == "camp_lord" else -tendency
	return 0.0

func _known_friend(seat: int, observation: Dictionary) -> bool:
	var own := _player(int(observation.observer_seat_id), observation)
	var target := _player(seat, observation)
	return seat == int(observation.observer_seat_id) or str(own.get("camp_id", "")) != "" and own.get("camp_id") == target.get("camp_id") and own.get("camp_id") != "camp_spy"

func _harms_known_friend(action: Dictionary, observation: Dictionary) -> bool:
	var name := str(action.get("definition_id", ""))
	if name in ["nanmanruqin", "wanjianqifa"]:
		for player in observation.get("players", []):
			if player.get("alive", false) and int(player.seat_id) != int(observation.observer_seat_id) and _known_friend(int(player.seat_id), observation): return true
	if name not in ATTACKS and action.get("name") != "use_vision_slash": return false
	for target in action.get("targets", []):
		if _known_friend(int(target), observation): return true
	if action.has("forced_slash_target_seat_id") and _known_friend(int(action.forced_slash_target_seat_id), observation): return true
	return false

func _target_score(seat: int, observation: Dictionary) -> float:
	var player := _player(seat, observation)
	return 20.0 * _relation(seat, observation) + (5.0 - float(player.get("health", 4))) * 2.0 - float(player.get("hand_count", 0)) * 0.25

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if str(action.get("name", "")) == "wuxianfeng": return 90.0
	if str(action.get("name", "")) == "tiewan": return 45.0
	if str(action.get("name", "")) == "songyoufeng": return 30.0
	if str(action.get("name", "")) == "quanjian":
		var best := -10.0
		for player in observation.get("players", []):
			if not player.get("alive", false) or _known_friend(int(player.seat_id), observation): continue
			var runtime: Dictionary = player.get("hero_runtime", {})
			if int(observation.get("round", 0)) == 1 and runtime.get("skills", []).has("qinggui_guanghuan"): continue
			if int(observation.get("round", 0)) > 0 and int(runtime.get("zunya_round", 0)) == int(observation.round): continue
			best = maxf(best, 26.0 + _target_score(int(player.seat_id), observation))
		return best
	if str(action.get("name", "")) == "longzu":
		var value := -1.0
		for player in observation.get("players", []):
			if player.get("alive", false) and player.get("faction_id", "") == "longren": value -= _relation(int(player.seat_id), observation) * 40.0
		return value
	if difficulty == "hash": return float(_hash_value(_key(action), request))
	if str(action.get("name", "")).begins_with("xianling_"):
		var own := _player(int(observation.observer_seat_id), observation)
		var runtime: Dictionary = own.get("hero_runtime", {})
		var round_number := int(observation.get("round", 0))
		if int(runtime.get("zunya_round", 0)) == round_number and round_number > 0: return -10.0
		if action.name == "xianling_1": return -10.0 if round_number == 1 else 54.0
		if action.name == "xianling_2":
			var score := 0.0
			for player in observation.get("players", []):
				if player.get("alive", false): score -= _relation(int(player.seat_id), observation) * (float(player.max_health) - float(player.health)) * 8.0
			return score
		return 8.0
	if difficulty == "easy": return -float(Base._action_key(action).unicode_at(0)) - float(action.get("card_id", 0)) * 0.0001
	var name := str(action.get("name", ""))
	var definition := str(action.get("definition_id", ""))
	if name == "pass": return 0.0
	if name == "recast": return 2.0
	var own := _player(int(observation.observer_seat_id), observation)
	if definition == "tao": return 60.0 + (float(own.get("max_health", 4)) - float(own.get("health", 4))) * 5.0
	if definition == "wuzhongshengyou": return 55.0
	if definition == "jiu":
		for candidate in request.get("actions", []):
			if str(candidate.get("definition_id", "")) in ["sha", "huosha", "leisha"] and not _harms_known_friend(candidate, observation): return 22.0
		return -2.0
	if definition == "shandian": return -5.0
	if definition in ["nanmanruqin", "wanjianqifa", "taoyuanjieyi"]:
		var score := 0.0
		for player in observation.get("players", []):
			if not player.get("alive", false) or int(player.seat_id) == int(observation.observer_seat_id): continue
			if definition == "taoyuanjieyi": score -= _relation(int(player.seat_id), observation) * (float(player.max_health) - float(player.health)) * 8.0
			else:
				if _known_friend(int(player.seat_id), observation): return -50.0
				score += _relation(int(player.seat_id), observation) * 6.0
		return score
	if definition == "tiesuolianhuan":
		var score := 0.0
		for target in action.get("targets", []):
			var player := _player(int(target), observation)
			var chained: bool = player.get("flags", []).has("CHAINED")
			score += _relation(int(target), observation) * (-5.0 if chained else 5.0)
		return score
	if definition in ATTACKS or name == "use_vision_slash":
		var score := 12.0
		for target in action.get("targets", []):
			score += _target_score(int(target), observation)
			if _relation(int(target), observation) < 0: score -= 40.0
		if name == "use_vision_slash": score -= 10.0
		if definition == "huogong": score -= 6.0
		return score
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
		"tao": return 50.0 + (5.0 - float(own.get("health", 4))) * 5.0
		"shan": return 30.0 + pressure * (4.0 if difficulty == "hard" else 2.0)
		"wuxiekeji": return 25.0
		"wuzhongshengyou": return 40.0
		"sha", "huosha", "leisha": return 15.0
		"shandian": return 1.0
	return 10.0

func _sort_cards(cards: Array, observation: Dictionary, highest: bool) -> void:
	if difficulty in ["easy", "hash"]:
		cards.sort()
		return
	cards.sort_custom(func(a: int, b: int) -> bool:
		var va := _card_value(a, observation)
		var vb := _card_value(b, observation)
		return (va > vb if highest else va < vb) if va != vb else a < b)

func _pass_cards(reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason == "qinbaisheng_hunya":
		var cards: Array = request.get("card_candidates", []).duplicate()
		if cards.size() <= 1: return true
		_sort_cards(cards, observation, false)
		return _card_value(int(cards[0]), observation) >= 30.0
	if reason == "nullify_window": return true
	if reason == "rescue_dying":
		var target := int(request.get("context", {}).get("dying_seat_id", -1))
		return target != int(observation.observer_seat_id) and _relation(target, observation) >= 0
	if reason == "guanshifu_discard_two" and difficulty in ["normal", "hard"]:
		var cards: Array = request.get("card_candidates", []).duplicate()
		_sort_cards(cards, observation, false)
		return cards.size() < 2 or _card_value(int(cards[1]), observation) >= 30.0
	return false

func _option(options: Array, request: Dictionary, observation: Dictionary) -> Variant:
	var reason := str(request.get("context", {}).get("reason", ""))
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
		# No access to the target's hand; choose a suit from visible information only.
		return options[_hash_value("sanqi_suit", request) % options.size()]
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
		if reason in ["baguazhen_confirm", "cixiongshuangguijian_confirm"]:
			for token in ["activate_baguazhen", "activate_cixiong_shuang_gu_jian", "yes", "activate", "invoke", "confirm"]:
				if options.has(token): return token
		if reason == "cixiongshuangguijian_choice":
			for token in ["let_source_draw_one", "draw", "let_source_draw"]:
				if options.has(token) and observation.get("own_hand", []).size() <= 1: return token
	return options[0]

static func _key(action: Dictionary) -> String:
	return Canonical.digest(action)

static func _hash_value(key: String, request: Dictionary) -> int:
	return (str(request.get("session_id", "")) + ":" + str(request.get("seq", 0)) + ":" + key).sha256_text().substr(0, 7).hex_to_int()

func snapshot() -> Dictionary:
	return {"type": "ai", "schema": "f6-ai-1", "policy_id": "hash-visible" if difficulty == "hash" else POLICY_ID,
		"policy_version": POLICY_VERSION, "difficulty": difficulty, "think_delay_ms": think_delay_ms,
		"decisions": decisions, "event_cursor": event_cursor, "lord_tendency": lord_tendency.duplicate(true)}

func restore(data: Dictionary) -> bool:
	if data.get("type") != "ai" or data.get("schema") != "f6-ai-1" or data.get("policy_version") != POLICY_VERSION or data.get("difficulty") not in DIFFICULTIES: return false
	var level := str(data.difficulty)
	if data.get("policy_id") != ("hash-visible" if level == "hash" else POLICY_ID): return false
	for key in ["decisions", "event_cursor", "think_delay_ms"]:
		if not data.get(key) is int or int(data[key]) < 0: return false
	if int(data.think_delay_ms) > 60000 or not data.get("lord_tendency") is Dictionary: return false
	for seat in data.lord_tendency:
		if not seat is int or seat <= 0 or seat > 8 or not data.lord_tendency[seat] is int or absi(data.lord_tendency[seat]) > 12: return false
	difficulty = level
	think_delay_ms = data.think_delay_ms
	decisions = data.decisions
	event_cursor = data.event_cursor
	lord_tendency = data.lord_tendency.duplicate(true)
	return true
