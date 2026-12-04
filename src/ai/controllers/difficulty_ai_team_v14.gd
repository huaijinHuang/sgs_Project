extends "res://src/ai/controllers/difficulty_ai_team_v13.gd"

const CHAIN_POLICY_VERSION := "14-team"

func _action_score(action: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if action.get("definition_id") != "tiesuolianhuan" or difficulty not in ["normal", "hard"]:
		return super._action_score(action, observation, request)
	if action.get("name") == "recast": return 26.0
	if action.get("name") != "use_card": return super._action_score(action, observation, request)
	var before: Array[int] = []
	for player in observation.players:
		if player.get("alive", false) and player.get("flags", []).has("CHAINED"):
			before.append(int(player.seat_id))
	var after := before.duplicate()
	var ineffective := 0
	for target in action.get("targets", []):
		var seat := int(target)
		var player := _player(seat, observation)
		var locked: bool = before.has(seat) and player.get("hero_runtime", {}).get("mingjia_locked", false)
		if locked or _is_target_card_protected(seat, observation):
			ineffective += 1
		elif before.has(seat): after.erase(seat)
		else: after.append(seat)
	var gain := _chain_position_value(after, observation) - _chain_position_value(before, observation)
	# Only front-load a chain ahead of a Slash that is actually offered and
	# can start conduction, with no allied seat left on the chain.
	if gain > 0.0 and after.size() >= 2 and after.all(func(seat: int): return _relation(seat, observation) > 0):
		for follow in request.get("actions", []):
			if follow.get("name") != "use_card" or follow.get("definition_id") not in ["huosha", "leisha"]: continue
			var targets: Array = follow.get("targets", [])
			if targets.size() != 1 or not after.has(int(targets[0])): continue
			if _predicted_damage(follow, int(targets[0]), observation) <= 0: continue
			gain = maxf(gain, super._action_score(follow, observation, request) + 1.0)
	return gain - ineffective

func _chain_position_value(linked: Array[int], observation: Dictionary) -> float:
	var enemies := 0
	var exposure := 0.0
	for seat in linked:
		if _relation(seat, observation) > 0:
			enemies += 1
		else:
			exposure += 2.0
			if linked.size() >= 2:
				exposure += 48.0 if int(_player(seat, observation).get("health", 4)) == 1 else 27.0
	return 32.0 * maxi(enemies - 1, 0) - exposure

func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.policy_version = CHAIN_POLICY_VERSION
	return data

func restore(data: Dictionary) -> bool:
	if data.get("policy_version") != CHAIN_POLICY_VERSION: return false
	var inherited := data.duplicate()
	inherited.policy_version = TEAM_POLICY_VERSION
	return super.restore(inherited)
