extends RefCounted

const Enums = preload("res://src/data/f2_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Result = preload("res://src/rules/settlement/step_result.gd")
const FARMER_REWARD := "landlord_farmer_death_reward"
const DRAW_REWARD := "摸两张牌"
const HEAL_REWARD := "回复1点体力"

var frame_id: int = -1
var kind: int = Enums.FrameKind.EFFECT_CHOICE
var parent_frame_id: int = -1
var step_cursor: int = 0
var source_seat_id: int = -1
var target_seat_ids: Array = []
var target_cursor: int = 0
var processing_card_ids: Array = []
var local: Dictionary = {}
var processed_tokens: Dictionary = {}
var done: bool = false
var result_code: StringName = &""
var _host_ref: WeakRef
var host: RefCounted:
	get: return _host_ref.get_ref() if _host_ref != null else null
	set(value): _host_ref = weakref(value) if value != null else null


func initialize(value: RefCounted) -> void:
	host = value


func kind_token() -> String:
	return "LANDLORD"


func step_name() -> String:
	return "LANDLORD_%s_%d" % [local.get("operation", ""), step_cursor]


func step() -> RefCounted:
	if host == null or host.is_closed():
		return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	if host.is_finished_session():
		return _finish()
	var player: RefCounted = host.store.player(source_seat_id)
	if local.get("operation", "") == "farmer_death_reward":
		return _farmer_death_reward(player) if player.alive else _finish()
	if not host.landlord.owns_skills(host, source_seat_id):
		return _finish()
	match local.get("operation", ""):
		"bahu": return _feiyang(player)
		"qiangyi": return _qiangyi(player)
	return Result.make_error(&"UNKNOWN_LANDLORD_OPERATION", "未知地主技能")


func _farmer_death_reward(player: RefCounted) -> RefCounted:
	var can_heal: bool = player.health < player.max_health and not player.hero_runtime.get("longren_jimie", false)
	var answer := _answer()
	if can_heal and not answer.has("option"):
		var request := _request(FARMER_REWARD)
		request.kind = Enums.ChoiceKind.CHOOSE_OPTION
		request.options = [DRAW_REWARD, HEAL_REWARD]
		host.publish_request(self, request)
		return Result.make_input(request)
	if can_heal and answer.get("option", "") == HEAL_REWARD:
		var before: int = player.health
		var amount: int = host.heal(source_seat_id, 1)
		host.log_event(&"HEALTH_RECOVERED", {"seat_id": source_seat_id, "amount": amount,
			"health_before": before, "health_after": player.health, "cause": FARMER_REWARD})
	else:
		host.zones.draw_cards(source_seat_id, 2, StringName(FARMER_REWARD))
	return _finish()


# 询问和日志沿用旧标识，方便读档和回放。
func _feiyang(player: RefCounted) -> RefCounted:
	var hand: Array = host.landlord.feiyang_cost_cards(host, player)
	var judgments: Array = host.zones.cards_in(player.judgment_zone_id)
	if judgments.is_empty() or hand.size() < 2:
		return _finish()
	if not local.has("cost"):
		var answer := _answer()
		if answer.get("pass", false):
			return _finish()
		if not answer.has("card_ids"):
			return _ask_cards("landlord_bahu_cost", hand, 2, true)
		local["cost"] = answer.card_ids
		step_cursor = 1
	var answer := _answer()
	if not answer.has("card_ids"):
		return _ask_cards("landlord_bahu_judgment", judgments, 1)
	var cost: Array = local.cost
	var card := int(answer.card_ids[0])
	if not cost.all(func(id: int) -> bool: return hand.has(id)) or not judgments.has(card):
		return Result.make_error(&"STALE_BAHU_CARDS", "飞扬选中的牌已不在原区域")
	var paid: RefCounted = host.move_cards(host.make_move_request(
		player.hand_zone_id, Zones.DISCARD_PILE, cost, &"landlord_bahu_cost"))
	if not paid.ok:
		return Result.make_error(paid.error_code, paid.message)
	var removed: RefCounted = host.move_cards(host.make_move_request(
		player.judgment_zone_id, Zones.DISCARD_PILE, [card], &"landlord_bahu_judgment"))
	if not removed.ok:
		return Result.make_error(removed.error_code, removed.message)
	host.log_event(&"PHASE_ACTION", {"action": "landlord_bahu", "seat_id": source_seat_id, "card_id": card})
	return _finish()


func _qiangyi(player: RefCounted) -> RefCounted:
	var answer := _answer()
	if step_cursor == 0:
		if not answer.has("targets"):
			var candidates: Array = host.landlord.qiangyi_targets(host, source_seat_id)
			if candidates.is_empty():
				return _finish()
			var request := _request("landlord_qiangyi_target")
			request.kind = Enums.ChoiceKind.CHOOSE_TARGETS
			request.target_candidates = candidates
			request.min_targets = 1
			request.max_targets = 1
			request.can_pass = true
			host.publish_request(self, request)
			return Result.make_input(request)
		if answer.targets.is_empty():
			return _finish()
		var target := int(answer.targets[0])
		if not host.landlord.qiangyi_targets(host, source_seat_id).has(target):
			return _finish()
		host.landlord.mark_qiangyi_used(host, target)
		if host.fairy.prevent(host, target, source_seat_id, "skill", "landlord_qiangyi"):
			return _finish()
		var recipient: RefCounted = host.store.player(target)
		var card: int = host.pick_random_card(host.zones.cards_in(recipient.hand_zone_id))
		var take: RefCounted = host.make_masked_move_request(
			recipient.hand_zone_id, player.hand_zone_id, [card], &"landlord_qiangyi_take")
		take.actor_seat_id = source_seat_id
		# Complete the exchange before post-gain effects can remove a card needed for the return.
		var moved: RefCounted = host.zones.move_cards(take, true)
		if not moved.ok:
			return Result.make_error(moved.error_code, moved.message)
		if moved.moved_card_ids.is_empty():
			return _finish()
		target_seat_ids = [target]
		local["taken_card"] = card
		step_cursor = 1
		answer = {}
	var target := int(target_seat_ids[0])
	if not answer.has("card_ids"):
		var blocked: Array = local.get("blocked_return_cards", [])
		var candidates: Array = host.zones.cards_in(player.hand_zone_id).filter(func(id: int) -> bool:
			return not blocked.has(id))
		return _ask_cards("landlord_qiangyi_return", candidates, 1, false, target)
	var recipient: RefCounted = host.store.player(target)
	var card := int(answer.card_ids[0])
	var give: RefCounted = host.make_masked_move_request(
		player.hand_zone_id, recipient.hand_zone_id, [card], &"landlord_qiangyi_return")
	give.actor_seat_id = source_seat_id
	var moved: RefCounted = host.zones.move_cards(give, true)
	if not moved.ok:
		return Result.make_error(moved.error_code, moved.message)
	if moved.moved_card_ids.is_empty():
		# 司命 can prevent its holder from losing the tower. The exchange still needs a return.
		var blocked: Array = local.get("blocked_return_cards", [])
		blocked.append(card)
		local["blocked_return_cards"] = blocked
		return Result.make_ok()
	if card != int(local.taken_card):
		host.honglian.after_gain(host, host.store.zone(player.hand_zone_id), [int(local.taken_card)])
	host.honglian.after_gain(host, host.store.zone(recipient.hand_zone_id), moved.moved_card_ids)
	host.log_event(&"PHASE_ACTION", {"action": "landlord_qiangyi", "seat_id": source_seat_id, "target_seat_id": target})
	return _finish()


func _request(reason: String) -> RefCounted:
	var request: RefCounted = host.make_choice_for_frame(self)
	request.seat_id = source_seat_id
	request.context = {"reason": reason}
	return request


func _ask_cards(reason: String, candidates: Array, count: int, can_pass: bool = false, target: int = -1) -> RefCounted:
	var request := _request(reason)
	request.kind = Enums.ChoiceKind.CHOOSE_CARDS
	request.card_candidates = candidates
	request.min_count = count
	request.max_count = count
	request.can_pass = can_pass
	if target > 0:
		request.context["target_seat_id"] = target
	host.publish_request(self, request)
	return Result.make_input(request)


func _answer() -> Dictionary:
	var answer: Dictionary = local.get("decision", {})
	local.erase("decision")
	return answer


func _finish() -> RefCounted:
	done = true
	result_code = &"landlord_skill_finished"
	return Result.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	local["decision"] = decision.duplicate(true)
	return Result.make_ok()


func on_request_overtaken() -> void:
	local.erase("decision")


func cursor_state() -> Dictionary:
	return {"frame_id": frame_id, "kind": kind_token(), "step_cursor": step_cursor,
		"source_seat_id": source_seat_id, "done": done, "local": local.duplicate(true)}
