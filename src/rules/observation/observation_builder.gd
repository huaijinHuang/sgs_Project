extends RefCounted
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")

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
	return {"card_id": card_id, "definition_id": String(card.definition_id), "suit": card.suit, "rank": card.rank}

static func faces(kernel: RefCounted, ids: Array) -> Array:
	var result: Array = []
	for card_id in ids: result.append(card_face(kernel, int(card_id)))
	return result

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
		for key in ["seat_id", "label", "hero_id", "health", "max_health", "alive", "dying", "is_lord", "identity_reveal", "flags", "gender", "faction_id"]:
			row[key] = public_source.get(key)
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
	var turn: Dictionary = kernel.state.turn.to_dict() if kernel.state.turn != null else {}
	turn["turn_seat_number"] = seat_order.find(int(turn.get("turn_seat_id", -1))) + 1
	return {"ok": true, "observer_seat_id": seat, "revision": kernel.state.revision,
		"observer_seat_number": seat_order.find(seat) + 1, "seat_order": seat_order,
		"session_id": String(kernel.state.session_id), "protocol_version": kernel.state.protocol_version,
		"mode_id": String(kernel.state.mode_id), "turn": turn,
		"players": players, "own_hand_card_ids": own_ids.duplicate(), "own_hand": faces(kernel, own_ids),
		"main_deck_count": kernel.zones.cards_in(ZoneIds.MAIN_DECK).size(),
		"discard_pile_count": kernel.zones.cards_in(ZoneIds.DISCARD_PILE).size(),
		"discard_pile": faces(kernel, kernel.zones.cards_in(ZoneIds.DISCARD_PILE)),
		"processing": faces(kernel, processing), "pin_dian": pin_states,
		"pending_request": request, "victory": kernel.state.victory.to_dict() if kernel.state.victory != null else {},
		"diagnostic": access.get("diagnostic", "")}.duplicate(true)

static func project_request(request: RefCounted, seat: int) -> Dictionary:
	if request == null: return {}
	if seat != int(request.seat_id):
		return {"seat_id": request.seat_id, "kind_token": request.kind_token(), "candidates_visible": false,
			"card_candidate_count": request.card_candidates.size()}
	var result: Dictionary = request.to_dict(seat).duplicate(true)
	var context := {}
	for key in ["reason", "phase", "target_seat_id", "actor_seat_id", "dying_seat_id", "effect_scope_id", "scope_id", "forced_slash_target_seat_id", "attribute", "pool_id", "slash_limit", "slash_used_this_turn", "need_rank", "rank_min", "rank_max", "judged_seat_id"]:
		if request.context.has(key): context[key] = request.context[key]
	result["context"] = context
	result["dependency_token"] = request.public_dependency_token()
	return result

static func authoritative(kernel: RefCounted, capability: RefCounted) -> Dictionary:
	if capability != kernel: return {"ok": false, "error": "AUTHORITATIVE_ACCESS_DENIED"}
	return {"ok": true, "players": kernel.state.to_session_dict(), "events": kernel.journal.events.duplicate(true)}
