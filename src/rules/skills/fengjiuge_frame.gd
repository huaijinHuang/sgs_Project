extends "res://src/rules/settlement/resolution_frame.gd"


func _setup() -> void:
	kind = F2Enums.FrameKind.EFFECT_CHOICE


func kind_token() -> String:
	return "FENGJIUGE"


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	if host.is_finished_session():
		return _finish()
	var rules: RefCounted = host.fengjiuge
	var operation := str(local.get("operation", ""))
	var answer: Dictionary = local.get("decision", {})
	if operation == "hudao":
		var damage: RefCounted = host.stack.find(int(local.damage_frame_id))
		if damage == null:
			return _finish()
		if answer.is_empty():
			return _ask(operation, F2Enums.ChoiceKind.CHOOSE_OPTION, [rules.TRANSFER, "pass"], [],
				{"damage_amount": damage.final_amount()})
		if answer.get("option", "") == rules.TRANSFER:
			damage.local["hudao_transfer"] = int(local.singer)
		return _finish()
	var player: RefCounted = host.store.player(source_seat_id)
	if player == null or not player.alive:
		return _finish()
	match operation:
		"weilaishen":
			var cost: Array = rules.future_cost(host, source_seat_id)
			if answer.is_empty() and cost.size() >= 9:
				return _ask(operation, F2Enums.ChoiceKind.CHOOSE_CARDS, [], cost)
			var cards: Array = answer.get("card_ids", [])
			if cards.size() == 9 and cards.all(func(id: int): return cost.has(id)):
				var result: RefCounted = host.send_to_discard(cards, &"weilaishen", {"seat_id": source_seat_id})
				if result.ok and result.moved_card_ids.size() == 9:
					rules.advance(host, source_seat_id, 3)
		"mingge_prepare":
			if not rules.affects_ally(host, source_seat_id, 2):
				return _finish()
			if answer.is_empty():
				return _ask(operation, F2Enums.ChoiceKind.CHOOSE_OPTION, [rules.PREPARE_DRAW, "pass"])
			if answer.get("option", "") == rules.PREPARE_DRAW:
				host.zones.draw_cards(source_seat_id, player.max_health, &"mingge_prepare")
		"mingge":
			var targets: Array = rules.marked_targets(host, source_seat_id)
			if rules.level(host, source_seat_id) != 1 or targets.is_empty():
				return _finish()
			if answer.is_empty():
				return _ask(operation, F2Enums.ChoiceKind.CHOOSE_TARGETS, [], targets)
			rules.remove_marks(host, source_seat_id, answer.get("targets", []))
	return _finish()


func _ask(reason: String, choice_kind: int, options: Array, candidates: Array = [],
		context: Dictionary = {}) -> RefCounted:
	var request: RefCounted = host.make_choice_for_frame(self)
	request.seat_id = source_seat_id
	request.kind = choice_kind
	request.can_pass = true
	request.options = options
	request.context = context.duplicate()
	request.context["reason"] = reason
	if choice_kind == F2Enums.ChoiceKind.CHOOSE_CARDS:
		request.card_candidates = candidates
		request.min_count = 9
		request.max_count = 9
	elif choice_kind == F2Enums.ChoiceKind.CHOOSE_TARGETS:
		request.target_candidates = candidates
		request.min_targets = 1
		request.max_targets = candidates.size()
	host.publish_request(self, request)
	return StepResultScript.make_input(request)


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	local["decision"] = decision.duplicate(true)
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	local.erase("decision")


func _finish() -> RefCounted:
	done = true
	result_code = &"fengjiuge_done"
	return StepResultScript.make_ok()
