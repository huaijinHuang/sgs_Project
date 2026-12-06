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
		"xunji":
			if not rules.can_upgrade(host, source_seat_id):
				return _finish()
			if answer.is_empty():
				return _ask(operation, F2Enums.ChoiceKind.CHOOSE_OPTION, [rules.XUNJI_UPGRADE, "pass"], [], {
					"cost": rules.upgrade_cost(host, source_seat_id),
					"charges": rules.charges(host, source_seat_id),
					"charge_max": rules.charge_max(host, source_seat_id),
					"next_level": rules.level(host, source_seat_id) + 1,
				})
			if answer.get("option", "") == rules.XUNJI_UPGRADE and rules.spend_upgrade(host, source_seat_id):
				local.erase("decision")
				if not host.is_finished_session() and rules.can_upgrade(host, source_seat_id):
					return StepResultScript.make_ok()
		"xunji_expand":
			if not rules.can_expand(host, source_seat_id):
				return _finish()
			if answer.is_empty():
				var maximum: int = rules.charge_max(host, source_seat_id)
				return _ask(operation, F2Enums.ChoiceKind.CHOOSE_OPTION, [rules.XUNJI_EXPAND, "pass"], [], {
					"charges": rules.charges(host, source_seat_id),
					"charge_max": maximum,
					"next_max": maximum + 1,
				})
			if answer.get("option", "") == rules.XUNJI_EXPAND:
				rules.expand_charge_max(host, source_seat_id)
		"mingge_prepare":
			if not rules.affects_ally(host, source_seat_id, 2):
				return _finish()
			if answer.is_empty():
				return _ask(operation, F2Enums.ChoiceKind.CHOOSE_OPTION, [rules.PREPARE_DRAW, "pass"])
			if answer.get("option", "") == rules.PREPARE_DRAW:
				host.zones.draw_cards(source_seat_id, player.max_health, &"mingge_prepare")
		"mingge":
			return _step_mingge(rules, answer)
	return _finish()


func _step_mingge(rules: RefCounted, answer: Dictionary) -> RefCounted:
	var removed_total := int(local.get("removed_total", 0))
	var used_targets: Array = local.get("targets", [])
	if not local.has("budget"):
		if rules.level(host, source_seat_id) != 1 or rules.used_this_turn(host, source_seat_id):
			return _finish()
		local["budget"] = rules.removable_budget(host, source_seat_id)
	var budget := int(local.get("budget", 0))
	var stage := str(local.get("stage", "target"))
	if stage == "count":
		var target_seat := int(local.get("target_seat", -1))
		var options: Array = rules.removal_options(host, target_seat, budget)
		if options.is_empty():
			local["stage"] = "target"
			local.erase("target_seat")
			local.erase("decision")
			return StepResultScript.make_ok()
		if answer.is_empty():
			return _ask("mingge_count", F2Enums.ChoiceKind.CHOOSE_OPTION, options + ["pass"], [], {
				"target_seat_id": target_seat,
				"remaining_budget": budget,
				"removed_total": removed_total,
			})
		var picked := str(answer.get("option", ""))
		local.erase("decision")
		local["stage"] = "target"
		local.erase("target_seat")
		var parsed: Dictionary = rules.parse_removal_option(picked)
		if not parsed.is_empty():
			var actually_removed: int = rules.remove_mark(host, source_seat_id, target_seat, str(parsed.marker), int(parsed.count))
			if actually_removed > 0:
				removed_total += actually_removed
				budget -= actually_removed
				local["removed_total"] = removed_total
				local["budget"] = budget
				if not used_targets.has(target_seat):
					used_targets.append(target_seat)
					local["targets"] = used_targets
		if budget <= 0 or rules.marked_targets(host, source_seat_id).is_empty():
			rules.finish_mingge_removal(host, source_seat_id, removed_total, used_targets)
			return _finish()
		return StepResultScript.make_ok()
	var targets: Array = rules.marked_targets(host, source_seat_id)
	if budget <= 0 or targets.is_empty():
		rules.finish_mingge_removal(host, source_seat_id, removed_total, used_targets)
		return _finish()
	if answer.is_empty():
		return _ask("mingge", F2Enums.ChoiceKind.CHOOSE_TARGETS, [], targets, {
			"remaining_budget": budget,
			"removed_total": removed_total,
		})
	var chosen: Array = answer.get("targets", [])
	local.erase("decision")
	if chosen.is_empty():
		rules.finish_mingge_removal(host, source_seat_id, removed_total, used_targets)
		return _finish()
	local["target_seat"] = int(chosen[0])
	local["stage"] = "count"
	return StepResultScript.make_ok()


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
		request.max_targets = 1 if reason == "mingge" else candidates.size()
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
