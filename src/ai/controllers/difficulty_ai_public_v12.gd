extends "res://src/ai/controllers/legacy/difficulty_ai_v10.gd"

const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
const Fengjiuge = preload("res://src/ai/controllers/fengjiuge_tactics.gd")
const Wuyong = preload("res://src/ai/controllers/wuyong_tactics.gd")
const Wushuai = preload("res://src/ai/controllers/wushuai_tactics.gd")
const REVISED_POLICY_VERSION := "12-v10"
var fengjiuge_strategy_enabled := true
var fengjiuge_counter_enabled := true
var fengjiuge_floor_enabled := true
var fengjiuge_transition_enabled := true
var wuyong_strategy_enabled := true
var wushuai_strategy_enabled := true
var wushuai_counter_enabled := true

func choose(observation: Dictionary, request: Dictionary) -> Dictionary:
	var reason := str(request.get("context", {}).get("reason", ""))
	if observation.get("ok", false) and request.get("candidates_visible", false):
		if fengjiuge_strategy_enabled and reason in Fengjiuge.CHOICES:
			_learn(observation)
			decisions += 1
			return Fengjiuge.decision(self, observation, request)
		if wushuai_strategy_enabled and reason in Wushuai.CHOICES:
			_learn(observation)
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
	var result := super.choose(observation, request)
	if result.get("ok", false) and result.get("payload", {}).get("action_kind", "") == "use_vision_slash":
		var cost: Array = Wushuai.non_converted_unmarked_hand(observation) if wushuai_counter_enabled else observation.get("own_hand_card_ids", []).duplicate()
		if not wushuai_counter_enabled:
			for face in observation.get("own_hand", []):
				if face.get("converted", false): cost.erase(int(face.get("card_id", -1)))
		_sort_cards(cost, observation, false)
		if cost.size() < 2: return {"ok": false, "error": "VISION_COST_MISSING"}
		result.payload["card_ids"] = cost.slice(0, 2)
	return result

func _relation(seat: int, observation: Dictionary) -> float:
	if seat == int(observation.observer_seat_id): return -1.0
	var own := _player(int(observation.observer_seat_id), observation)
	var other := _player(seat, observation)
	if own.get("identity_id") == "ambitious" or other.get("identity_id") == "ambitious": return 1.0
	return super._relation(seat, observation)

func _harms_known_friend(action: Dictionary, observation: Dictionary) -> bool:
	if fengjiuge_strategy_enabled and Fengjiuge.harms_guardian(self, action, observation): return true
	if action.get("definition_id") == Tactics.BORROWED_SWORD:
		return super._harms_known_friend(_borrowed_sword_candidate(action), observation)
	return super._harms_known_friend(action, observation)

func _known_friend(seat: int, observation: Dictionary) -> bool:
	if seat == int(observation.observer_seat_id): return true
	if _living_count(observation) == 2: return false
	var own := _player(int(observation.observer_seat_id), observation)
	var target := _player(seat, observation)
	if own.get("identity_id") == "ambitious" or target.get("identity_id") == "ambitious": return false
	if fengjiuge_strategy_enabled:
		if Fengjiuge.protects_marked_seat(own, target):
			var camp := Fengjiuge.inferred_camp(target, observation)
			return camp == "" or camp == own.get("camp_id", "")
	return super._known_friend(seat, observation)

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if wuyong_strategy_enabled and difficulty in ["normal", "hard"]:
		var priority: Variant = Wuyong.action_score(self, action, observation, request)
		if priority != null: return float(priority)
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled:
		var floor_score: Variant = Fengjiuge.floor_attack_score(self, action, observation)
		if floor_score != null: return float(floor_score)
		if action.get("name", "") == "songyoufeng": return Fengjiuge.songyoufeng_score(self, observation, true)
	var base := super._action_score(_borrowed_sword_candidate(action), observation, request) if action.get("definition_id") == Tactics.BORROWED_SWORD else super._action_score(action, observation, request)
	if fengjiuge_strategy_enabled:
		base = Fengjiuge.action_score(self, action, observation, base)
		if fengjiuge_counter_enabled:
			base = Fengjiuge.counter_action_score(self, action, observation, request, base)
	if wushuai_strategy_enabled:
		base = Wushuai.action_score(self, action, observation, request, base)
	if wushuai_counter_enabled:
		base = Wushuai.counter_action_score(self, action, observation, request, base)
	return base

# Only the v10 inherited branches require the old internal spelling.
static func _borrowed_sword_candidate(action: Dictionary) -> Dictionary:
	var candidate := action.duplicate()
	candidate.definition_id = "jiedao"
	return candidate

func _attack_target_discipline(action: Dictionary, target_seat: int, observation: Dictionary) -> float:
	var definition := str(action.get("definition_id", ""))
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and (definition in Fengjiuge.SLASHES or action.get("name") == "use_vision_slash") \
			and Fengjiuge.at_health_floor(_player(target_seat, observation)):
		return -_target_score(target_seat, observation)
	var score := super._attack_target_discipline(action, target_seat, observation)
	if definition not in ["sha", "huosha", "leisha", "juedou", "huogong"] and action.get("name") != "use_vision_slash":
		return score
	if _relation(target_seat, observation) <= 0.05 or _is_target_card_protected(target_seat, observation):
		return score
	var target := _player(target_seat, observation)
	var damage := _predicted_damage(action, target_seat, observation)
	if fengjiuge_strategy_enabled:
		score += Fengjiuge.damage_adjustment(self, target, observation, damage)
	if wushuai_counter_enabled and damage != 0:
		score += Wushuai.pressure_adjustment(self, target, observation)
	var runtime: Dictionary = target.get("hero_runtime", {})
	if wushuai_counter_enabled and difficulty == "hard" and damage > 0 and runtime.get("skills", []).has("longxing") \
			and (definition in ["sha", "huosha", "leisha"] or action.get("name") == "use_vision_slash"):
		var arun: Dictionary = _player(int(observation.observer_seat_id), observation).get("hero_runtime", {})
		if int(arun.get("hunya_remaining", 0)) == 0 and not arun.get("skills", []).has("duzun"):
			score += (1.0 - _slash_unanswered(int(target.get("hand_count", 0)), arun.get("skills", []).has("wushuang"))) * 16.0
	if damage < int(target.get("health", 4)):
		return score
	if runtime.get("skills", []).has("chunqiu") and int(runtime.get("fortune", 0)) > 0:
		return score
	var kill_bonus := 8.0
	if difficulty == "hard":
		kill_bonus = 28.0 if int(target.get("hand_count", 0)) == 0 else 20.0
	return score - kill_bonus * Tactics.teammate_rescue_chance(observation, target, damage)

func _card_value(card_id: int, observation: Dictionary) -> float:
	var val := super._card_value(card_id, observation)
	if wushuai_strategy_enabled and difficulty in ["normal", "hard"]:
		val += Wushuai.card_value_adjustment(card_id, _face(card_id, observation), _player(int(observation.observer_seat_id), observation), observation)
	return val

func _pass_cards(reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if wushuai_counter_enabled and request.get(Wushuai.NO_UNMARKED_RESPONSE, false): return true
	if fengjiuge_strategy_enabled and Fengjiuge.guardian_can_be_hit_by_followup(self, reason, request, observation): return true
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.skip_floor_payment(self, reason, observation, request): return true
	if fengjiuge_strategy_enabled and Fengjiuge.save_defense(self, reason, observation, request): return true
	if fengjiuge_strategy_enabled and fengjiuge_counter_enabled and Fengjiuge.save_ally_defense(self, reason, observation, request): return true
	if wushuai_strategy_enabled and Wushuai.save_defense_for_anxu(self, reason, observation, request): return true
	if wushuai_strategy_enabled and Wushuai.skip_costly_fire_discard(self, reason, observation, request): return true
	if reason == "jiedaosharen_command":
		return _known_friend(int(request.get("context", {}).get("forced_slash_target_seat_id", -1)), observation)
	if difficulty in ["normal", "hard"] and reason in ["duel_response", "slash_target_response"]:
		var own := _player(int(observation.observer_seat_id), observation)
		if Tactics.should_pass_incomplete_response(observation, request, own, reason):
			return true
	return super._pass_cards(reason, observation, request)

func _option(options: Array, request: Dictionary, observation: Dictionary) -> Variant:
	if wuyong_strategy_enabled and difficulty in ["normal", "hard"]:
		var choice := Wuyong.option(self, observation, request)
		if choice != "" and options.has(choice): return choice
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled:
		var alternative := Fengjiuge.floor_weapon_option(self, options, request, observation)
		if alternative != "": return alternative
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
	if fengjiuge_strategy_enabled and reason == "zhuqueyushan_convert" and options.has("keep_normal"):
		var targets: Array = context.get("targets", [int(context.get("target_seat_id", -1))])
		if Fengjiuge.harms_guardian(self, {"definition_id": "huosha", "targets": targets}, observation): return "keep_normal"
	if reason == "mingge_count":
		return Tactics.mingge_removal_option(options)
	if reason == "landlord_farmer_death_reward" and options.has("回复1点体力"):
		var own := _player(int(observation.observer_seat_id), observation)
		return "回复1点体力" if int(own.get("health", 4)) <= 2 else "摸两张牌"
	if reason in ["wuyong_tiewan_response", "longgong_sangong"] and context.has("forced_slash_target_seat_id"):
		if _known_friend(int(context.forced_slash_target_seat_id), observation): return "自行响应"
	if reason == "jiantian_mingbai" and context.get("damage_card_definition_id") == "huogong":
		var actor := _player(int(context.get("target_seat_id", -1)), observation)
		for target in context.get("damage_targets", []):
			if not Tactics.fire_attack_can_resolve(request, actor, _player(int(target), observation)):
				return "pass"
	return super._option(options, request, observation)

func _huang_value(target: int, observation: Dictionary, extra_cards: Array) -> float:
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.at_health_floor(_player(target, observation)): return -100.0
	return super._huang_value(target, observation, extra_cards)

func _qihai_action_score(skill: String, observation: Dictionary) -> float:
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled: return Fengjiuge.qihai_action_score(self, skill, observation, true)
	return super._qihai_action_score(skill, observation)

func _quanjian_value(seat: int, observation: Dictionary) -> float:
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.at_health_floor(_player(seat, observation)): return -100.0
	return super._quanjian_value(seat, observation)

func _pick_one_option(options: Array, request: Dictionary, observation: Dictionary, stealing: bool) -> Variant:
	if fengjiuge_strategy_enabled and fengjiuge_counter_enabled:
		var priority := Fengjiuge.counter_pick(self, options, request, observation)
		if priority != "": return priority
	if wushuai_counter_enabled:
		var palace_pick := Wushuai.counter_pick(self, options, request, observation, stealing)
		if palace_pick != "": return palace_pick
	return super._pick_one_option(options, request, observation, stealing)

func _equipment_take_value(definition: String, observation: Dictionary, stealing: bool) -> float:
	if wushuai_counter_enabled and definition == "longgong_palace":
		return 14.0 if stealing else 12.5
	return super._equipment_take_value(definition, observation, stealing)

func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.policy_version = REVISED_POLICY_VERSION
	return data

func restore(data: Dictionary) -> bool:
	if data.get("policy_version") != REVISED_POLICY_VERSION:
		return false
	var inherited_data := data.duplicate()
	inherited_data.policy_version = POLICY_VERSION
	return super.restore(inherited_data)
