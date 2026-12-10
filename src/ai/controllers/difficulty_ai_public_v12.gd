extends "res://src/ai/controllers/legacy/difficulty_ai_v10.gd"

const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
const Fengjiuge = preload("res://src/ai/controllers/fengjiuge_tactics.gd")
const REVISED_POLICY_VERSION := "12-v10"
var fengjiuge_strategy_enabled := true
var fengjiuge_counter_enabled := true
var fengjiuge_floor_enabled := true
var fengjiuge_transition_enabled := true

func choose(observation: Dictionary, request: Dictionary) -> Dictionary:
	var reason := str(request.get("context", {}).get("reason", ""))
	if fengjiuge_strategy_enabled and reason in Fengjiuge.CHOICES and observation.get("ok", false) and request.get("candidates_visible", false):
		_learn(observation)
		decisions += 1
		return Fengjiuge.decision(self, observation, request)
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and observation.get("ok", false) and request.get("candidates_visible", false):
		request = Fengjiuge.filter_floor_candidates(self, request, observation)
	if fengjiuge_strategy_enabled and observation.get("ok", false) and request.get("candidates_visible", false):
		request = Fengjiuge.guardian_followup_request(self, request, observation)
	return super.choose(observation, request)

func _harms_known_friend(action: Dictionary, observation: Dictionary) -> bool:
	if fengjiuge_strategy_enabled and Fengjiuge.harms_guardian(self, action, observation): return true
	if action.get("definition_id") == Tactics.BORROWED_SWORD:
		return super._harms_known_friend(_borrowed_sword_candidate(action), observation)
	return super._harms_known_friend(action, observation)

func _known_friend(seat: int, observation: Dictionary) -> bool:
	if fengjiuge_strategy_enabled:
		var own := _player(int(observation.observer_seat_id), observation)
		var target := _player(seat, observation)
		if Fengjiuge.protects_marked_seat(own, target) and _living_count(observation) > 2:
			var camp := Fengjiuge.inferred_camp(target, observation)
			return camp == "" or camp == own.get("camp_id", "")
	return super._known_friend(seat, observation)

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled:
		var floor_score: Variant = Fengjiuge.floor_attack_score(self, action, observation)
		if floor_score != null: return float(floor_score)
		if action.get("name", "") == "songyoufeng": return Fengjiuge.songyoufeng_score(self, observation, true)
	if action.get("definition_id") == Tactics.BORROWED_SWORD:
		return super._action_score(_borrowed_sword_candidate(action), observation, request)
	var base := super._action_score(action, observation, request)
	if not fengjiuge_strategy_enabled: return base
	base = Fengjiuge.action_score(self, action, observation, base)
	return Fengjiuge.counter_action_score(self, action, observation, request, base) if fengjiuge_counter_enabled else base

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
	if damage < int(target.get("health", 4)):
		return score
	var runtime: Dictionary = target.get("hero_runtime", {})
	if runtime.get("skills", []).has("chunqiu") and int(runtime.get("fortune", 0)) > 0:
		return score
	var kill_bonus := 8.0
	if difficulty == "hard":
		kill_bonus = 28.0 if int(target.get("hand_count", 0)) == 0 else 20.0
	return score - kill_bonus * Tactics.teammate_rescue_chance(observation, target, damage)

func _pass_cards(reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if fengjiuge_strategy_enabled and Fengjiuge.guardian_can_be_hit_by_followup(self, reason, request, observation): return true
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.skip_floor_payment(self, reason, observation, request): return true
	if fengjiuge_strategy_enabled and Fengjiuge.save_defense(self, reason, observation, request): return true
	if fengjiuge_strategy_enabled and fengjiuge_counter_enabled and Fengjiuge.save_ally_defense(self, reason, observation, request): return true
	if reason == "jiedaosharen_command":
		return _known_friend(int(request.get("context", {}).get("forced_slash_target_seat_id", -1)), observation)
	if difficulty in ["normal", "hard"] and reason in ["duel_response", "slash_target_response"]:
		var own := _player(int(observation.observer_seat_id), observation)
		if Tactics.should_pass_incomplete_response(observation, request, own, reason):
			return true
	return super._pass_cards(reason, observation, request)

func _option(options: Array, request: Dictionary, observation: Dictionary) -> Variant:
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
	return super._pick_one_option(options, request, observation, stealing)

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
