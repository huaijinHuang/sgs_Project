extends "res://src/ai/controllers/legacy/difficulty_ai_v10.gd"

const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
const REVISED_POLICY_VERSION := "12-v10"

func _harms_known_friend(action: Dictionary, observation: Dictionary) -> bool:
	if action.get("definition_id") == Tactics.BORROWED_SWORD:
		return super._harms_known_friend(_borrowed_sword_candidate(action), observation)
	return super._harms_known_friend(action, observation)

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if action.get("definition_id") == Tactics.BORROWED_SWORD:
		return super._action_score(_borrowed_sword_candidate(action), observation, request)
	return super._action_score(action, observation, request)

# Only the v10 inherited branches require the old internal spelling.
static func _borrowed_sword_candidate(action: Dictionary) -> Dictionary:
	var candidate := action.duplicate()
	candidate.definition_id = "jiedao"
	return candidate

func _attack_target_discipline(action: Dictionary, target_seat: int, observation: Dictionary) -> float:
	var score := super._attack_target_discipline(action, target_seat, observation)
	var definition := str(action.get("definition_id", ""))
	if definition not in ["sha", "huosha", "leisha", "juedou", "huogong"] and action.get("name") != "use_vision_slash":
		return score
	if _relation(target_seat, observation) <= 0.05 or _is_target_card_protected(target_seat, observation):
		return score
	var target := _player(target_seat, observation)
	var damage := _predicted_damage(action, target_seat, observation)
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
	if reason == "jiedaosharen_command":
		return _known_friend(int(request.get("context", {}).get("forced_slash_target_seat_id", -1)), observation)
	if difficulty in ["normal", "hard"] and reason in ["duel_response", "slash_target_response"]:
		var own := _player(int(observation.observer_seat_id), observation)
		if Tactics.should_pass_incomplete_response(observation, request, own, reason):
			return true
	return super._pass_cards(reason, observation, request)

func _option(options: Array, request: Dictionary, observation: Dictionary) -> Variant:
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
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
