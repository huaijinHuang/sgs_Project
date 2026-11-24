extends RefCounted
const Enums = preload("res://src/data/f2_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Result = preload("res://src/rules/settlement/step_result.gd")
const STEP_DONE := 5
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
	return "QIHAI"

func step_name() -> String:
	return "QIHAI_%s_%d" % [local.get("operation", ""), step_cursor]

func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed(): return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	local["decision"] = decision.duplicate(true)
	return Result.make_ok()

func on_request_overtaken() -> void:
	local.erase("decision")

func cursor_state() -> Dictionary:
	return {"frame_id": frame_id, "kind": kind_token(), "step_cursor": step_cursor, "target_cursor": target_cursor, "local": local.duplicate(true), "done": done}

func _finish() -> RefCounted:
	done = true
	result_code = &"qihai_finished"
	return Result.make_ok()

func _answer() -> Dictionary:
	var answer: Dictionary = local.get("decision", {})
	local.erase("decision")
	return answer

func _ask(reason: String, cards: Array = [], count: int = 0, targets: Array = [], options: Array = [], context: Dictionary = {}) -> RefCounted:
	var request: RefCounted = host.make_choice_for_frame(self)
	request.seat_id = source_seat_id
	request.can_pass = true
	request.context = context.duplicate(true)
	request.context["reason"] = "qihai_" + reason
	request.context["hu_count"] = host.qihai.hu_count(host, source_seat_id)
	if not options.is_empty():
		request.kind = Enums.ChoiceKind.CHOOSE_OPTION
		request.options = options
	elif not targets.is_empty():
		request.kind = Enums.ChoiceKind.CHOOSE_TARGETS
		request.target_candidates = targets
		request.min_targets = 1
		request.max_targets = 1
	else:
		request.kind = Enums.ChoiceKind.CHOOSE_CARDS
		request.card_candidates = cards
		request.min_count = count
		request.max_count = count
	host.publish_request(self, request)
	return Result.make_input(request)

func _discard(ids: Array, reason: StringName) -> RefCounted:
	var move: RefCounted = host.zones.move_cards(host.make_move_request(Zones.hand(source_seat_id), Zones.DISCARD_PILE, ids, reason, {"seat_id": source_seat_id}))
	return Result.make_ok() if move.ok else Result.make_error(move.error_code, move.message)

func step() -> RefCounted:
	if host == null or host.is_closed(): return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	if host.is_finished_session() or host.is_lord_dead(): return _finish()
	var operation := str(local.get("operation", ""))
	# A committed explosion continues even if its owner dies during a nested effect.
	if not host.fairy.has_skill(host, source_seat_id, operation) and not (operation == "jueji" and local.get("committed", false)): return _finish()
	match operation:
		"qihai": return _qihai()
		"huang": return _huang()
		"jueji": return _jueji()
	return Result.make_error(&"UNKNOWN_QIHAI_OPERATION", "未知气海老祖技能结算")

func _use_slash(skill: String, bonus: int = 0) -> void:
	host.note_slash_used(source_seat_id)
	host.wuyong.used_slash(host, source_seat_id, &"sha")
	var wine: int = 1 if host.consume_jiu_boost(source_seat_id) else 0
	host.log_event(&"CARD_USED", {"seat_id": source_seat_id, "source_seat_id": source_seat_id, "card_id": -1, "definition_id": "sha", "virtual": true, "skill_id": skill, "targets": target_seat_ids.duplicate(), "cause": skill})
	host.new_slash_frame(source_seat_id, target_seat_ids, -1, {"definition_id": "sha", "cause": skill, "qihai_frame_id": frame_id, "qihai_ignore_armor": true, "unrespondable": skill == "huang", "qihai_bonus": bonus, "wine_boost": wine})

func _qihai() -> RefCounted:
	if step_cursor == 0:
		var cost: int = host.qihai.population(host)
		var ids: Array = host.qihai.hand_cost_candidates(host, source_seat_id)
		if ids.size() < cost or host.qihai.targets(host, source_seat_id).is_empty(): return _finish()
		if not local.has("decision"): return _ask("cost", ids, cost)
		var answer := _answer()
		if answer.get("pass", false) or answer.get("card_ids", []).is_empty(): return _finish()
		var moved := _discard(answer.card_ids, &"qihai_cost")
		if moved.status == &"ERROR": return moved
		target_seat_ids = host.qihai.targets(host, source_seat_id)
		local["hits"] = []
		step_cursor = 1
		_use_slash("qihai")
		return Result.make_ok()
	if step_cursor == 1:
		host.log_event(&"CARD_USE_FINISHED", {"seat_id": source_seat_id, "definition_id": "sha", "virtual": true, "skill_id": "qihai"})
		step_cursor = 2
	if step_cursor == 2:
		while target_cursor < target_seat_ids.size():
			var target := int(target_seat_ids[target_cursor])
			var player: RefCounted = host.store.player(target)
			if not player.alive or local.hits.has(target) or (host.hand_count(target) == 0 and host.zones.cards_in(player.equipment_zone_id).is_empty()):
				target_cursor += 1
				continue
			if not local.has("decision"): return _ask("clear", [], 0, [], ["弃置全部手牌和装备", "pass"], {"target_seat_id": target})
			if _answer().get("option", "pass") != "pass" and not host.fairy.prevent(host, target, source_seat_id, "skill", "qihai"):
				for zone in [player.hand_zone_id, player.equipment_zone_id]:
					var ids: Array = host.jiantian.discard_candidates(host, host.zones.cards_in(zone))
					if not ids.is_empty():
						var move: RefCounted = host.zones.move_cards(host.make_move_request(zone, Zones.DISCARD_PILE, ids, &"qihai_clear", {"seat_id": source_seat_id, "target_seat_id": target}))
						if not move.ok: return Result.make_error(move.error_code, move.message)
				host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "target_seat_id": target, "action": "qihai_cleared"})
			target_cursor += 1
			return Result.make_ok()
		step_cursor = 3
	if host.fairy.has_skill(host, source_seat_id, "huang") and not host.qihai.add_hu(host, source_seat_id, 1): return Result.make_error(&"HU_GAIN_FAILED", "乎扣置失败")
	return _finish()

func _huang() -> RefCounted:
	if step_cursor == 0:
		var targets: Array = host.qihai.targets(host, source_seat_id)
		if targets.is_empty(): return _finish()
		if not local.has("decision"): return _ask("huang_target", [], 0, targets)
		target_seat_ids = _answer().get("targets", []).duplicate()
		if target_seat_ids.is_empty(): return _finish()
		local["hu"] = host.qihai.hu_count(host, source_seat_id)
		step_cursor = 1
	if step_cursor == 1:
		var count := int(local.hu)
		var ids: Array = host.qihai.hand_cost_candidates(host, source_seat_id)
		if ids.size() < count: return _finish()
		if count > 0:
			if not local.has("decision"): return _ask("huang_cost", ids, count)
			var answer := _answer()
			if answer.get("pass", false) or answer.get("card_ids", []).is_empty(): return _finish()
			var moved := _discard(answer.card_ids, &"huang_cost")
			if moved.status == &"ERROR": return moved
		step_cursor = 2
	if step_cursor == 2:
		var count := int(local.hu)
		var ids: Array = host.qihai.hand_cost_candidates(host, source_seat_id)
		local["bonus"] = 0
		if count > 0 and ids.size() >= count:
			if not local.has("decision"): return _ask("huang_boost", ids, count, [], [], {"target_seat_id": int(target_seat_ids[0])})
			var answer := _answer()
			if not answer.get("pass", false) and not answer.get("card_ids", []).is_empty():
				var moved := _discard(answer.card_ids, &"huang_boost")
				if moved.status == &"ERROR": return moved
				local["bonus"] = count
		step_cursor = 3
		_use_slash("huang", int(local.bonus))
		return Result.make_ok()
	host.log_event(&"CARD_USE_FINISHED", {"seat_id": source_seat_id, "definition_id": "sha", "virtual": true, "skill_id": "huang"})
	return _finish()

func _jueji() -> RefCounted:
	var player: RefCounted = host.store.player(source_seat_id)
	if step_cursor == 0:
		if player.hero_runtime.jueji_used: return _finish()
		if not local.has("decision"): return _ask("jueji", [], 0, [], ["发动绝计并阵亡", "pass"])
		if _answer().get("option", "pass") == "pass": return _finish()
		target_seat_ids = host.qihai.targets(host, source_seat_id)
		local["hu"] = host.qihai.hu_count(host, source_seat_id)
		local["amounts"] = []
		# Freeze every target's distance before discarding Hu or resolving deaths.
		for target in target_seat_ids:
			var distance: int = host.rules_query().distance_between(int(target), source_seat_id)
			local.amounts.append(ceili(float(local.hu) / float(distance + 1)))
		var ids: Array = host.zones.cards_in(host.qihai.hu_zone(source_seat_id))
		if not ids.is_empty():
			var move: RefCounted = host.zones.move_cards(host.make_move_request(host.qihai.hu_zone(source_seat_id), Zones.DISCARD_PILE, ids, &"jueji_cost", {"seat_id": source_seat_id}))
			if not move.ok: return Result.make_error(move.error_code, move.message)
		player.hero_runtime.jueji_used = true
		local["committed"] = true
		step_cursor = 1
		host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "jueji_activated", "count": int(local.hu), "targets": target_seat_ids.duplicate(), "amounts": local.amounts.duplicate()})
	if step_cursor == 1:
		while target_cursor < target_seat_ids.size():
			if host.is_finished_session() or host.is_lord_dead():
				if not host.is_finished_session(): host.evaluate_victory(source_seat_id)
				return _finish()
			var target := int(target_seat_ids[target_cursor])
			var amount := int(local.amounts[target_cursor])
			target_cursor += 1
			if not host.store.player(target).alive or amount <= 0: continue
			host.start_damage(source_seat_id, target, amount, Cards.DamageAttribute.NORMAL, &"jueji", -1)
			return Result.make_ok()
		step_cursor = 4
		if host.evaluate_victory(source_seat_id) != null: return _finish()
		if player.alive:
			host.start_death(source_seat_id, -1, &"jueji")
			return Result.make_ok()
	return _finish()
