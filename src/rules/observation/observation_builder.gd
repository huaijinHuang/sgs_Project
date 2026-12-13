extends RefCounted
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")

static func resolve_observer(kernel: RefCounted, seat: int, kind: String = "auto") -> Dictionary:
	if seat == -1 or kind == "authoritative": return {"ok": false, "error": "AUTHORITATIVE_ACCESS_DENIED"}
	if seat > 0:
		if kernel.store.player(seat) == null or kind not in ["auto", "player", "ai"]:
			return {"ok": false, "error": "INVALID_OBSERVER"}
		return {"ok": true, "seat": seat}
	if seat == 0 or kind not in ["auto", "spectator"]: return {"ok": false, "error": "INVALID_OBSERVER"}
	return {"ok": true, "seat": -2, "diagnostic": "NEGATIVE_SEAT_PUBLIC_FALLBACK" if seat != -2 else ""}

static func card_face(kernel: RefCounted, card_id: int) -> Dictionary:
	var card: RefCounted = kernel.store.card(card_id)
	if card == null: return {}
	var face := {"card_id": card_id, "definition_id": String(card.definition_id), "suit": card.suit, "rank": card.rank}
	if card.durability >= 0: face["durability"] = card.durability
	if card.view_as != &"": face["converted"] = true
	return face

static func faces(kernel: RefCounted, ids: Array) -> Array:
	var result: Array = []
	for card_id in ids: result.append(card_face(kernel, int(card_id)))
	return result

static func scope_face(kernel: RefCounted, scope: RefCounted) -> Dictionary:
	if scope.source_card_id < 0 and scope.info.has("virtual_definition_id"):
		return {"card_id": -1, "definition_id": str(scope.info.virtual_definition_id), "suit": -1, "rank": -1, "virtual": true}
	return card_face(kernel, int(scope.source_card_id))

static func build(kernel: RefCounted, seat: int, kind: String = "auto") -> Dictionary:
	var access := resolve_observer(kernel, seat, kind)
	if not access.ok: return access
	seat = int(access.seat)
	var seat_order: Array = kernel.numbered_seat_ids()
	var players: Array = []
	for seat_id in kernel.state.seat_id_list():
		var player: RefCounted = kernel.store.player(int(seat_id))
		var visible: bool = seat == int(seat_id) or player.identity_reveal != F2Enums.IdentityReveal.HIDDEN
		var row := {}
		var public_source: Dictionary = player.to_dict()
		for key in ["seat_id", "label", "hero_id", "health", "max_health", "alive", "dying", "is_lord", "identity_reveal", "flags", "gender", "faction_id", "hero_runtime"]:
			row[key] = public_source.get(key)
		var runtime: Dictionary = row.hero_runtime
		if seat != int(seat_id): runtime.erase("yizhi_ids")
		if seat == int(seat_id) and runtime.get("skills", []).has("yaowei") \
				and kernel.wushuai.get("legacy_yaowei_wine") == false:
			row["yaowei_wine_stacks"] = true
		if not kernel.fengjiuge.can_see_tianming(kernel, seat, int(seat_id)) and runtime.erase(kernel.fengjiuge.MARK):
			# For a test hero, setting the mark can also initialize an empty bonus list.
			if not runtime.has("skills") and runtime.get("bonus", []).is_empty(): runtime.erase("bonus")
		row["faction_ids"] = kernel.wuyong.factions(kernel, int(seat_id))
		row["ren_count"] = kernel.zones.cards_in(kernel.wuyong.ren_zone(int(seat_id))).size()
		row["wind_count"] = kernel.zones.cards_in(kernel.wuyong.wind_zone(int(seat_id))).size()
		row["island_count"] = kernel.zones.cards_in(kernel.honglian.island_zone(int(seat_id))).size()
		row["hu_count"] = kernel.qihai.hu_count(kernel, int(seat_id))
		row["seat_number"] = seat_order.find(int(seat_id)) + 1
		row["identity_id"] = String(player.identity_id) if visible else ""
		row["camp_id"] = String(player.camp_id) if visible else ""
		row["hand_count"] = kernel.hand_count(int(seat_id))
		for zone in ["equipment", "judgment", "treasure"]:
			row[zone] = faces(kernel, kernel.zones.cards_in(player.get(zone + "_zone_id")))
		players.append(row)
	var hidden := {}
	var pin_states: Array = []
	for frame in kernel.state.frames:
		if frame.kind_token() == "PIN_DIAN":
			pin_states.append(frame.public_state(seat))
			if not bool(frame.local.get("revealed", false)):
				for card_id in frame.processing_card_ids: hidden[int(card_id)] = true
	var processing: Array = []
	for card_id in kernel.zones.cards_in(ZoneIds.PROCESSING):
		if not hidden.has(int(card_id)): processing.append(int(card_id))
	var own: RefCounted = kernel.store.player(seat)
	var own_ids: Array = kernel.zones.cards_in(own.hand_zone_id) if own != null else []
	var request := project_request(kernel.state.pending_request, seat)
	var reason := str(request.get("context", {}).get("reason", ""))
	if reason == "jiantian_mingbai":
		request.context["damage_card_definition_id"] = String(kernel.instance_definition_id(int(kernel.state.pending_request.context.get("card_id", -1))))
	elif reason in ["wuyong_tiewan_response", "longgong_sangong"]:
		var frame: RefCounted = kernel.stack.find(kernel.state.pending_request.frame_id)
		if frame != null:
			var original: Dictionary = frame.local.get("original_request", {}).get("context", {})
			if reason == "wuyong_tiewan_response" and original.get("reason") in ["rescue_dying", "nullify_window"]:
				request.context["original_reason"] = original.reason
				if original.reason == "rescue_dying": request.context["dying_seat_id"] = int(original.dying_seat_id)
			if original.get("reason") == "jiedaosharen_command" and original.has("forced_slash_target_seat_id"):
				request.context["forced_slash_target_seat_id"] = int(original.forced_slash_target_seat_id)
	elif reason == "hudao":
		# The prompt owner can see the already announced hit. Keep its metadata
		# in the projection so recorded request digests stay compatible.
		var prompt: RefCounted = kernel.stack.find(kernel.state.pending_request.frame_id)
		if prompt != null:
			var damage: RefCounted = kernel.stack.find(int(prompt.local.get("damage_frame_id", -1)))
			if damage != null:
				request.context["source_seat_id"] = damage.source_seat_id
				request.context["attribute"] = int(damage.local.get("attribute", -1))
	var turn: Dictionary = kernel.state.turn.to_dict() if kernel.state.turn != null else {}
	turn["turn_seat_number"] = seat_order.find(int(turn.get("turn_seat_id", -1))) + 1
	var own_faces := faces(kernel, own_ids)
	if kernel.state.story_runtime.has("longting_marks"):
		for face in own_faces:
			if kernel.wushuai.has_mark(kernel, seat, face.card_id):
				face["longting_marked"] = true
	var sanqi := longgong_judgment_result(kernel)
	return {"ok": true, "observer_seat_id": seat, "revision": kernel.state.revision,
		"observer_seat_number": seat_order.find(seat) + 1, "seat_order": seat_order,
		"session_id": String(kernel.state.session_id), "protocol_version": kernel.state.protocol_version,
		"mode_id": String(kernel.state.mode_id), "turn": turn,
		"round": int(kernel.fairy.round_state(kernel).get("round", 0)),
		"players": players, "own_hand_card_ids": own_ids.duplicate(), "own_hand": own_faces,
		"main_deck_count": kernel.zones.cards_in(ZoneIds.MAIN_DECK).size(),
		"discard_pile_count": kernel.zones.cards_in(ZoneIds.DISCARD_PILE).size(),
		"discard_pile": faces(kernel, kernel.zones.cards_in(ZoneIds.DISCARD_PILE)),
		"processing": faces(kernel, processing), "pin_dian": pin_states,
		"longgong_judgments": sanqi.get("faces", []),
		"longgong_judgment_suit_count": int(sanqi.get("suit_count", 0)),
		"harvest_pools": harvest_pools(kernel),
		"nullify_window": nullify_window(kernel), "judgment_display": judgment_display(kernel),
		"suspended_nullify_windows": suspended_nullify_windows(kernel),
		"pending_request": request, "victory": kernel.state.victory.to_dict() if kernel.state.victory != null else {},
		"diagnostic": access.get("diagnostic", "")}.duplicate(true)

static func project_request(request: RefCounted, seat: int) -> Dictionary:
	if request == null: return {}
	if seat != int(request.seat_id):
		return {"seat_id": request.seat_id, "kind_token": request.kind_token(), "candidates_visible": false,
			"card_candidate_count": request.card_candidates.size()}
	var result: Dictionary = request.to_dict(seat).duplicate(true)
	var context := {}
	for key in ["reason", "phase", "target_seat_id", "actor_seat_id", "dying_seat_id", "effect_scope_id", "scope_id", "forced_slash_target_seat_id", "attribute", "pool_id", "slash_limit", "slash_used_this_turn", "need_rank", "rank_min", "rank_max", "judged_seat_id", "suit_count"]:
		if request.context.has(key): context[key] = request.context[key]
	result["context"] = context
	# The owner already declared this card and these targets publicly. Keep the
	# fan decision self-contained (also after save/load), without exposing any hand.
	if request.context.get("reason", "") == "zhuqueyushan_convert":
		for key in ["card_id", "targets"]:
			if request.context.has(key): result.context[key] = request.context[key]
	if context.get("reason", "") in ["guanshifu_discard_two", "weapon_damage_alternative"] and request.context.has("card_id"):
		context["card_id"] = int(request.context.card_id)
	if context.get("reason", "") == "hanbingjian_pick":
		context["pick_number"] = int(request.context.get("pick_number", 1))
	for key in ["required_responses", "completed_responses", "damage_amount", "armor_ignored"]:
		if request.context.has(key): result.context[key] = request.context[key]
	if context.get("reason", "") == "slash_target_response" and request.context.has("source_seat_id"):
		context["source_seat_id"] = int(request.context.source_seat_id)
	if context.get("reason", "") in ["mingge", "mingge_count"]:
		for key in ["remaining_budget", "removed_total"]:
			if request.context.has(key): context[key] = int(request.context[key])
	if context.get("reason", "") == "xunji":
		for key in ["charges", "charge_max", "cost", "next_level", "next_max"]:
			if request.context.has(key): context[key] = int(request.context[key])
	if request.context.has("hu_count"): result.context["hu_count"] = int(request.context.hu_count)
	if request.context.has("hand_limit"): result.context["hand_limit"] = int(request.context.hand_limit)
	# This branch is reached only by the request owner; spectators receive counts.
	if request.context.has("private_faces"): result.context["private_faces"] = request.context.private_faces.duplicate(true)
	if request.context.has("private_view"): result.context["private_view"] = request.context.private_view
	for key in ["damage_targets", "damage_card_name"]:
		if request.context.has(key): result.context[key] = request.context[key].duplicate() if request.context[key] is Array else request.context[key]
	result["dependency_token"] = request.public_dependency_token()
	return result

static func longgong_judgments(kernel: RefCounted) -> Array:
	return longgong_judgment_result(kernel).get("faces", [])

static func longgong_judgment_result(kernel: RefCounted) -> Dictionary:
	for frame in kernel.state.frames:
		if frame.kind_token() != "LONGGONG" or frame.local.get("operation", "") != "sanqi" or frame.step_cursor != 2: continue
		var result: Array = []
		for judgment in frame.local.get("judgments", []):
			var face := card_face(kernel, int(judgment.get("final_card_id", -1)))
			if face.is_empty(): continue
			face["suit"] = int(judgment.get("suit", -1))
			face["rank"] = int(judgment.get("rank", -1))
			result.append(face)
		return {"faces": result, "suit_count": kernel.longgong.sanqi_suit_count(frame.local.get("judgments", []))}
	return {}

## Only public reveal history is retained here; never infer a picker from a card's
## current hand. This also reconstructs the display after loading a mid-pool save.
static func harvest_pools(kernel: RefCounted) -> Array:
	var result: Array = []
	for pool in kernel.state.transient_pools.values():
		if pool.closed: continue
		var picked := {}
		for index in range(kernel.journal.events.size() - 1, -1, -1):
			var event: Dictionary = kernel.journal.events[index]
			if str(event.get("type", "")) != "PHASE_ACTION" or int(event.get("pool_id", 0)) != int(pool.pool_id): continue
			if str(event.get("action", "")) == "harvest_reveal": break
			if str(event.get("action", "")) == "harvest_gained":
				picked[int(event.gained_card_id)] = int(event.seat_id)
		var target := int(pool.source_seat_id)
		for frame in kernel.state.frames:
			if int(frame.local.get("harvest_pool_id", 0)) == int(pool.pool_id):
				target = int(frame.local.get("current_target_seat_id", target))
		result.append({"pool_id": int(pool.pool_id), "source_seat_id": int(pool.source_seat_id),
			"target_seat_id": target, "cards": faces(kernel, pool.initial_card_ids),
			"remaining_card_ids": pool.remaining_card_ids.duplicate(), "picked_by": picked})
	return result

## The cards and affected seat of an open trick window are public. Response
## candidates remain private in project_request, including for counter-nullify.
static func nullify_window(kernel: RefCounted) -> Dictionary:
	var request: RefCounted = kernel.state.pending_request
	if request == null:
		# Accepting a response clears the request before the frame consumes it.
		# This is an active handoff, not an inserted/suspended settlement.
		var frame: RefCounted = kernel.stack.top()
		if frame == null or frame.kind_token() != "NULLIFY" or frame.done: return {}
		var current: RefCounted = frame.current_scope()
		if current == null: return {}
		var result := nullify_scope(kernel, current)
		result["resolving"] = true
		return result
	if request.context.get("reason", "") != "nullify_window": return {}
	var scope: RefCounted = kernel.scope(int(request.context.get("effect_scope_id", -1)))
	if scope == null: return {}
	return nullify_scope(kernel, scope, int(request.seat_id))

static func nullify_scope(kernel: RefCounted, scope: RefCounted, responding_seat: int = -1) -> Dictionary:
	var origin: RefCounted = scope
	var depth := 0
	var active_path: Array = [int(scope.scope_id)]
	while int(origin.parent_scope_id) > 0:
		var parent: RefCounted = kernel.scope(int(origin.parent_scope_id))
		if parent == null: break
		origin = parent
		active_path.append(int(origin.scope_id))
		depth += 1
	var history: Array = []
	var ids: Array = kernel.state.effect_scopes.keys()
	ids.sort()
	for id in ids:
		var item: RefCounted = kernel.scope(int(id))
		if item == origin: continue
		var parent: RefCounted = kernel.scope(int(item.parent_scope_id))
		var ancestor: RefCounted = parent
		while ancestor != null and int(ancestor.parent_scope_id) > 0:
			ancestor = kernel.scope(int(ancestor.parent_scope_id))
		if ancestor != origin: continue
		history.append({"scope_id": int(item.scope_id), "parent_scope_id": int(item.parent_scope_id),
			"face": card_face(kernel, int(item.source_card_id)), "source_seat_id": int(item.source_seat_id),
			"against_seat_id": int(parent.source_seat_id), "against_face": scope_face(kernel, parent),
			"nullified": bool(item.nullified), "state": str(item.state_token()),
			"active": active_path.has(int(item.scope_id))})
	var definition: RefCounted = kernel.definition_of_card(int(origin.source_card_id))
	var target_index := 1
	var target_count := 1
	var forced_target := int(origin.info.get("forced_slash_target_seat_id", -1))
	for frame in kernel.state.frames:
		if int(frame.frame_id) == int(origin.owner_frame_id):
			target_index = int(frame.target_cursor) + 1
			target_count = frame.target_seat_ids.size()
			forced_target = int(frame.local.get("forced_slash_target_seat_id", forced_target))
	return {"scope_id": int(scope.scope_id), "root_scope_id": int(origin.scope_id), "depth": depth,
		"trick_frame_id": int(origin.owner_frame_id),
		"face": scope_face(kernel, scope),
		"trick_face": scope_face(kernel, origin),
		"trick_source_seat_id": int(origin.source_seat_id), "history": history,
		"target_index": target_index, "target_count": target_count,
		"forced_slash_target_seat_id": forced_target,
		"trick_nullified": bool(origin.nullified),
		"expected_effective": depth % 2 == 0 and not origin.nullified,
		"use_effective": depth % 2 == 1,
		"source_seat_id": int(scope.source_seat_id), "target_seat_id": int(scope.affected_seat_id),
		"responding_seat_id": responding_seat,
		"delayed": definition != null and definition.trick_timing == CardEnums.TrickTiming.DELAYED}

static func suspended_nullify_windows(kernel: RefCounted) -> Array:
	var result: Array = []
	var request: RefCounted = kernel.state.pending_request
	for frame in kernel.state.frames:
		if frame.kind_token() != "NULLIFY" or frame.done: continue
		if frame == kernel.stack.top(): continue
		if request != null and int(request.owner_frame_id) == int(frame.frame_id): continue
		var current: RefCounted = frame.current_scope()
		if current != null: result.append(nullify_scope(kernel, current))
	return result

static func judgment_display(kernel: RefCounted) -> Dictionary:
	for frame in kernel.state.frames:
		if frame.kind_token() != "JUDGMENT": continue
		var card_id := int(frame.local.get("final_card_id", -1))
		if card_id < 0: continue
		var face := card_face(kernel, card_id)
		if frame.local.has("final_suit"): face["suit"] = int(frame.local.final_suit)
		if frame.local.has("final_rank"): face["rank"] = int(frame.local.final_rank)
		var request: RefCounted = kernel.state.pending_request
		var choosing: bool = request != null and int(request.owner_frame_id) == int(frame.frame_id) and request.context.get("reason", "") == "treasure_judgment_choice"
		return {"face": face,
			"trick_face": card_face(kernel, int(frame.local.get("card_id", -1))),
			"seat": int(frame.judged_seat_id()), "reason": str(frame.local.get("reason", "")),
			"need_rank": bool(frame.local.get("need_rank", false)),
			"choosing": choosing}
	return {}

static func authoritative(kernel: RefCounted, capability: RefCounted) -> Dictionary:
	if capability != kernel: return {"ok": false, "error": "AUTHORITATIVE_ACCESS_DENIED"}
	return {"ok": true, "players": kernel.state.to_session_dict(), "events": kernel.journal.events.duplicate(true)}
