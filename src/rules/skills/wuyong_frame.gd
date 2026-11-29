extends RefCounted
const Enums = preload("res://src/data/f2_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Result = preload("res://src/rules/settlement/step_result.gd")
const Request = preload("res://src/rules/settlement/choice_request.gd")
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
	return "WUYONG"

func step_name() -> String:
	return "WUYONG_%s_%d" % [local.get("operation", ""), step_cursor]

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
	result_code = &"wuyong_finished"
	return Result.make_ok()

func _answer() -> Dictionary:
	var value: Dictionary = local.get("decision", {}).duplicate(true)
	local.erase("decision")
	return value

func _ask(reason: String, options: Array = [], cards: Array = [], minimum: int = 1, maximum: int = 1, seat: int = -1, targets: Array = [], extra_context: Dictionary = {}) -> RefCounted:
	var request: RefCounted = host.make_choice_for_frame(self)
	request.seat_id = source_seat_id if seat < 0 else seat
	request.kind = Enums.ChoiceKind.CHOOSE_OPTION
	request.options = options
	request.can_pass = options.has("pass")
	request.context = {"reason": "wuyong_" + reason, "target_seat_id": int(local.get("recipient", -1))}
	request.context.merge(extra_context)
	if not targets.is_empty():
		request.kind = Enums.ChoiceKind.CHOOSE_TARGETS
		request.target_candidates = targets
		request.min_targets = minimum
		request.max_targets = maximum
	elif not cards.is_empty():
		request.kind = Enums.ChoiceKind.CHOOSE_CARDS
		request.card_candidates = cards
		request.min_count = minimum
		request.max_count = maximum
		request.can_pass = minimum == 0 or options.has("pass")
		if reason == "songyoufeng_cards":
			request.context["private_faces"] = cards.map(func(id: int):
				var card: RefCounted = host.store.card(id)
				return {"card_id": id, "definition_id": String(card.definition_id), "suit": card.suit, "rank": card.rank})
	host.publish_request(self, request)
	return Result.make_input(request)

func step() -> RefCounted:
	if host == null or host.is_closed(): return Result.make_error(&"HOST_RELEASED", "技能宿主已关闭")
	if host.is_finished_session() or host.is_lord_dead(): return _finish()
	match str(local.get("operation", "")):
		"tiewan_offer":
			if not local.has("decision"): return _ask("tiewan_offer", ["发动铁腕", "pass"])
			if _answer().get("option", "pass") != "pass": _collect()
			return _finish()
		"tiewan":
			_collect()
			return _finish()
		"response": return _response()
		"songyoufeng": return _songyoufeng()
		"wuxianfeng": return _wuxianfeng()
		"balance": return _balance()
		"turn_end": return _turn_end()
	return Result.make_error(&"UNKNOWN_WUYONG_OPERATION", "未知武庸技能结算")

func _collect() -> void:
	if not host.wuyong.lord_skill(host, source_seat_id): return
	var player: RefCounted = host.store.player(source_seat_id)
	if int(player.hero_runtime.tiewan_turn) != host.state.turn.turn_number: player.hero_runtime.tiewan_borrowers = []
	player.hero_runtime.tiewan_turn = host.state.turn.turn_number
	for seat in host.wuyong.wu_others(host, source_seat_id):
		if host.fairy.prevent(host, seat, source_seat_id, "skill", "tiewan"): continue
		var ids: Array = host.zones.cards_in(Zones.hand(seat))
		if ids.is_empty(): continue
		var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(Zones.hand(seat), player.hand_zone_id, ids, &"tiewan_borrow", {"seat_id": source_seat_id}))
		if move.ok and not player.hero_runtime.tiewan_borrowers.has(seat): player.hero_runtime.tiewan_borrowers.append(seat)
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "tiewan_collected", "count": player.hero_runtime.tiewan_borrowers.size()})

func _restore_response() -> RefCounted:
	var original: Dictionary = local.original_request
	var parent: RefCounted = host.stack.find(int(original.frame_id))
	if parent == null: return _finish()
	var request := Request.new()
	for key in ["kind", "seat_id", "card_candidates", "min_count", "max_count", "can_pass", "context"]: request.set(key, original[key])
	request.context["tiewan_done"] = true
	host.publish_request(parent, request)
	for key in ["current_ask_seq", "asked_request_seq", "dodge_request_seq", "response_request_seq", "ask_seq"]:
		if parent.local.has(key): parent.local[key] = int(request.seq)
	parent.local["reask_required"] = false
	return _finish()

func _response() -> RefCounted:
	if step_cursor == 0:
		if not local.has("decision"):
			var extra := {}
			var original_ctx: Dictionary = local.get("original_request", {}).get("context", {})
			if original_ctx.get("reason", "") == "nullify_window":
				extra["original_reason"] = "nullify_window"
				var scope_id := int(original_ctx.get("effect_scope_id", -1))
				var scope: RefCounted = host.scope(scope_id)
				var origin: RefCounted = scope
				while origin != null and int(origin.parent_scope_id) > 0:
					origin = host.scope(int(origin.parent_scope_id))
				if origin != null: extra["trick_frame_id"] = int(origin.owner_frame_id)
				if scope != null: extra["target_seat_id"] = int(scope.affected_seat_id)
			return _ask("tiewan_response", ["发动铁腕", "自行响应"], [], 1, 1, -1, [], extra)
		if _answer().get("option", "") != "发动铁腕": return _restore_response()
		step_cursor = 1
	while target_cursor < local.helpers.size():
		var helper := int(local.helpers[target_cursor])
		var ids: Array = host.longgong.helper_candidates(host, helper, local.original_request)
		if ids.is_empty() or host.fairy.prevent(host, helper, source_seat_id, "skill", "tiewan"):
			target_cursor += 1
			continue
		if not local.has("decision"): return _ask("tiewan_forced", [], ids, 1, 1, helper)
		var chosen: Array = _answer().get("card_ids", [])
		if chosen.size() != 1 or not ids.has(chosen[0]): return Result.make_error(&"TIEWAN_REQUIRED", "铁腕响应不可拒绝，必须选择一张符合要求的牌")
		var parent: RefCounted = host.stack.find(int(local.original_request.frame_id))
		if parent == null: return _finish()
		parent.local["tiewan_supply"] = {"seat": source_seat_id, "helper": helper, "card": int(chosen[0])}
		# Interactive effects consume a completed choice after its frame is popped.
		# Carry the authorization to that effect's still-live owning frame as well.
		if parent.kind_token() == "EFFECT_CHOICE":
			var effect_parent: RefCounted = host.stack.find(parent.parent_frame_id)
			if effect_parent != null: effect_parent.local["tiewan_supply"] = parent.local.tiewan_supply.duplicate()
		var result: RefCounted = parent.handle_decision({"card_ids": chosen, "request_seq": int(local.original_request.seq), "pass": false})
		if result.status == &"ERROR": return result
		host.log_event(&"PHASE_ACTION", {"seat_id": helper, "target_seat_id": source_seat_id, "action": "tiewan_response_supplied"})
		return _finish()
	return _restore_response()

func _songyoufeng() -> RefCounted:
	if not host.wuyong.acquired(host, source_seat_id, "songyoufeng"): return _finish()
	var targets: Array = host.wuyong.song_targets(host, source_seat_id)
	if targets.is_empty(): return _finish()
	if step_cursor == 0:
		if not local.has("decision"): return _ask("songyoufeng_target", ["pass"], [], 1, 1, -1, targets)
		var chosen: Array = _answer().get("targets", [])
		if chosen.is_empty(): return _finish()
		local["recipient"] = int(chosen[0])
		step_cursor = 1
	var recipient := int(local.recipient)
	if not targets.has(recipient): return _finish()
	var ids: Array = host.zones.cards_in(host.wuyong.ren_zone(source_seat_id))
	var cost: int = host.wuyong.song_cost(host, recipient)
	if not local.has("decision"): return _ask("songyoufeng_cards", ["pass"], ids, cost, cost)
	var selected: Array = _answer().get("card_ids", [])
	if selected.is_empty(): return _finish()
	if selected.size() != cost or not selected.all(func(id: int): return ids.has(id)):
		return _ask("songyoufeng_cards", ["pass"], ids, cost, cost)
	if host.fairy.prevent(host, recipient, source_seat_id, "skill", "songyoufeng"): return _finish()
	var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(host.wuyong.ren_zone(source_seat_id), host.wuyong.wind_zone(recipient), selected, &"songyoufeng", {"seat_id": source_seat_id, "target_seat_id": recipient}))
	if not move.ok: return Result.make_error(move.error_code, move.message)
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "target_seat_id": recipient, "action": "songyoufeng_sent", "count": selected.size()})
	return _finish()

func _wuxianfeng() -> RefCounted:
	var player: RefCounted = host.store.player(source_seat_id)
	var ids: Array = host.zones.cards_in(host.wuyong.ren_zone(source_seat_id))
	if not host.wuyong.acquired(host, source_seat_id, "wuxianfeng") or player.hero_runtime.wuxianfeng_used or ids.size() < 3: return _finish()
	if host.fairy.prevent(host, source_seat_id, source_seat_id, "skill", "wuxianfeng"): return _finish()
	var move: RefCounted = host.zones.move_cards(host.make_move_request(host.wuyong.ren_zone(source_seat_id), Zones.DISCARD_PILE, ids, &"wuxianfeng_cost", {"seat_id": source_seat_id}))
	if not move.ok: return Result.make_error(move.error_code, move.message)
	player.hero_runtime.wuxianfeng_used = true
	player.hero_runtime.wuxianfeng_remaining = 10
	host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "wuxianfeng_activated", "remaining": 10})
	host.wuyong.after_move(host)
	return _finish()

func _balance() -> RefCounted:
	if not host.wuyong.active(host, source_seat_id): return _finish()
	var limit: int = host.store.player(source_seat_id).max_health
	var surplus: int = host.hand_count(source_seat_id) - limit
	if surplus <= 0: return _finish()
	var ids: Array = host.jiantian.discard_candidates(host, host.zones.cards_in(Zones.hand(source_seat_id)))
	var required: int = mini(surplus, ids.size())
	if required == 0: return Result.make_error(&"WUXIANFENG_NO_DISCARD", "无限风没有足够可弃置的手牌")
	var chosen: Array = _answer().get("card_ids", [])
	if chosen.size() != required or not chosen.all(func(id: int): return ids.has(id)):
		return _ask("wuxianfeng_discard", [], ids, required, required, -1, [], {"hand_limit": limit})
	var move: RefCounted = host.zones.move_cards(host.make_move_request(Zones.hand(source_seat_id), Zones.DISCARD_PILE, chosen, &"wuxianfeng_discard", {"seat_id": source_seat_id}))
	if not move.ok: return Result.make_error(move.error_code, move.message)
	return _finish()

func _turn_end() -> RefCounted:
	var player: RefCounted = host.store.player(source_seat_id)
	if player == null or not player.alive: return _finish()
	if step_cursor == 0:
		var decision := _answer()
		if not local.get("skipped", false) and host.fairy.has_skill(host, source_seat_id, "yinren") and int(player.hero_runtime.yinren_slash_turn) != host.state.turn.turn_number:
			var candidates: Array = host.wuyong.hand_slashes(host, source_seat_id)
			if not candidates.is_empty():
				# Older saves may still have the original optional trigger pending.
				if decision.is_empty() or decision.get("option", "") == "发动隐忍":
					return _ask("yinren_cards", [], candidates, 0, candidates.size())
				var selected: Array = decision.get("card_ids", [])
				if not selected.is_empty() and not host.fairy.prevent(host, source_seat_id, source_seat_id, "skill", "yinren"):
					var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(player.hand_zone_id, host.wuyong.ren_zone(source_seat_id), selected, &"yinren", {"seat_id": source_seat_id}))
					if not move.ok: return Result.make_error(move.error_code, move.message)
					host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "yinren_added", "count": selected.size()})
		step_cursor = 1
	if step_cursor == 1:
		var borrowers: Array = player.hero_runtime.get("tiewan_borrowers", [])
		while target_cursor < borrowers.size():
			var recipient := int(borrowers[target_cursor])
			local["recipient"] = recipient
			var ids: Array = host.zones.cards_in(player.hand_zone_id)
			if host.store.player(recipient).alive and not ids.is_empty():
				if not local.has("decision"): return _ask("tiewan_return", [], ids, 0, ids.size())
				var selected: Array = _answer().get("card_ids", [])
				if not selected.is_empty(): host.zones.move_cards(host.make_masked_move_request(player.hand_zone_id, Zones.hand(recipient), selected, &"tiewan_return", {"seat_id": source_seat_id, "target_seat_id": recipient}))
			target_cursor += 1
		if host.fairy.has_skill(host, source_seat_id, "tiewan"): player.hero_runtime.tiewan_borrowers = []
		step_cursor = 2
	if step_cursor == 2:
		var wind_zone: StringName = host.wuyong.wind_zone(source_seat_id)
		var ids: Array = host.zones.cards_in(wind_zone)
		if not ids.is_empty():
			# Each transfer adds an even number of cards, so discarding one alternates the next effect.
			var move: RefCounted = host.zones.move_cards(host.make_move_request(wind_zone, Zones.DISCARD_PILE, ids.slice(0, 1), &"songyoufeng_decay", {"seat_id": source_seat_id}))
			if not move.ok: return Result.make_error(move.error_code, move.message)
			step_cursor = 3
			if ids.size() % 2 == 0:
				host.longgong.push(host, "lose_hp", source_seat_id, [source_seat_id], {"amount": 1, "cause": "songyoufeng"})
			else:
				host.reduce_max_health(source_seat_id, 1, &"songyoufeng")
			return Result.make_ok()
	if host.wuyong.active(host, source_seat_id):
		player.hero_runtime.wuxianfeng_remaining -= 1
		host.log_event(&"PHASE_ACTION", {"seat_id": source_seat_id, "action": "wuxianfeng_tick", "remaining": player.hero_runtime.wuxianfeng_remaining})
	return _finish()
