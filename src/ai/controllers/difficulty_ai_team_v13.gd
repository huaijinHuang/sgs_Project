extends "res://src/ai/controllers/difficulty_ai_public_v12.gd"

const TEAM_POLICY_VERSION := "13-team"

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if difficulty not in ["normal", "hard"] or action.get("definition_id") != "huogong":
		return super._action_score(action, observation, request)
	var targets: Array = action.get("targets", [])
	if targets.size() != 1: return -100.0
	var seat := int(targets[0])
	if _is_target_card_protected(seat, observation) or int(_player(seat, observation).get("hand_count", 0)) == 0:
		return -100.0
	var gain := _fire_gain(seat, observation)
	var cheapest := [INF, INF, INF, INF]
	for face in observation.get("own_hand", []):
		if wushuai_counter_enabled and face.get("longting_marked", false): continue
		var id := int(face.card_id)
		var suit := int(face.get("suit", -1))
		if id != int(action.card_id) and suit in range(4):
			cheapest[suit] = minf(cheapest[suit], _card_value(id, observation))
	# A full Wuxianfeng hand refills once when Fire Attack leaves it. Price
	# that unknown card at ordinary discard value, without inspecting the deck.
	var own := _player(int(observation.observer_seat_id), observation)
	var available := int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0))
	var refill: bool = (int(own.get("hero_runtime", {}).get("wuxianfeng_remaining", 0)) > 0
		and int(own.get("hand_count", 0)) <= int(own.get("max_health", 0)) and available > 0)
	var score := -_card_value(int(action.card_id), observation)
	for cost in cheapest:
		var net := maxf(0.0, gain - float(cost))
		if refill: net += 0.25 * maxf(0.0, gain - 10.0 - net)
		score += net * 0.25
	if wushuai_strategy_enabled:
		score = Wushuai.action_score(self, action, observation, request, score)
	if wushuai_counter_enabled:
		score = Wushuai.counter_action_score(self, action, observation, request, score)
	return score

func _pass_cards(reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason != "huogong_discard" or difficulty not in ["normal", "hard"]:
		return super._pass_cards(reason, observation, request)
	if wushuai_counter_enabled and request.get(Wushuai.NO_UNMARKED_RESPONSE, false): return true
	if fengjiuge_strategy_enabled and Fengjiuge.guardian_can_be_hit_by_followup(self, reason, request, observation): return true
	var gain := _fire_gain(int(request.get("context", {}).get("target_seat_id", -1)), observation)
	for id in request.get("card_candidates", []):
		if _card_value(int(id), observation) < gain: return false
	return true

func _fire_gain(seat: int, observation: Dictionary) -> float:
	var target := _player(seat, observation)
	var own := _player(int(observation.observer_seat_id), observation)
	var runtime: Dictionary = own.get("hero_runtime", {})
	var damage := 1
	if runtime.get("skills", []).has("qizong"): damage += int(runtime.get("shang_count", 0))
	for armor in target.get("equipment", []):
		if armor.get("definition_id") == "tengjia": damage += 1
		if armor.get("definition_id") == "baiyinshizi": damage = 1
	var hp := int(target.get("health", 4))
	if fengjiuge_strategy_enabled and fengjiuge_floor_enabled and Fengjiuge.at_health_floor(target):
		return _chain_collateral_score({"definition_id": "huogong"}, seat, observation, damage)
	var feng_adjustment := Fengjiuge.damage_adjustment(self, target, observation, damage) if fengjiuge_strategy_enabled else 0.0
	if feng_adjustment <= -70.0:
		return 0.0
	var value := 32.0 * mini(hp, damage)
	var defense: Dictionary = target.get("hero_runtime", {})
	if damage >= hp and not (defense.get("skills", []).has("chunqiu") and int(defense.get("fortune", 0)) > 0):
		value += 40.0 * (1.0 - Tactics.teammate_rescue_chance(observation, target, damage))
	value *= _relation(seat, observation)
	value += feng_adjustment
	value += _chain_collateral_score({"definition_id": "huogong"}, seat, observation, damage)
	return value * 0.5 if defense.get("skills", []).has("longjia") else value

func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.policy_version = TEAM_POLICY_VERSION
	return data

func restore(data: Dictionary) -> bool:
	if data.get("policy_version") != TEAM_POLICY_VERSION: return false
	var inherited := data.duplicate()
	inherited.policy_version = REVISED_POLICY_VERSION
	return super.restore(inherited)
