extends RefCounted
const Cards = preload("res://src/data/card_enums.gd")
## Tower resources follow the physical card, independently of its holder's skills.
const Frame = preload("res://src/rules/skills/jiantian_frame.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")

static func tower(host: RefCounted, seat: int) -> RefCounted:
	var player: RefCounted = host.store.player(seat)
	if player == null: return null
	for id in host.zones.cards_in(player.treasure_zone_id):
		var card: RefCounted = host.store.card(id)
		if card.definition_id == &"jiantian_ta": return card
	return null

static func discardable(host: RefCounted, id: int) -> bool:
	var card: RefCounted = host.store.card(id)
	if card != null and host.wushuai.is_fixed_treasure(id) and host.store.zone(card.current_zone_id).kind == Cards.ZoneKind.TREASURE: return false
	return card != null and (card.definition_id != &"jiantian_ta" or card.durability == 0)

static func discard_candidates(host: RefCounted, ids: Array) -> Array:
	return ids.filter(func(id: int): return discardable(host, id))

static func state_problem(host: RefCounted) -> String:
	for card in host.state.cards.values():
		if card.definition_id == &"jiantian_ta":
			if card.durability < 0 or card.durability > 5: return "监天塔耐久无效"
		elif card.durability != -1: return "非耐久牌含伪造的耐久值"
	return ""

static func before_move(host: RefCounted, request: RefCounted, candidates: Array) -> Array:
	if host.honglian.forced_move(host, request): return candidates.duplicate()
	var allowed := candidates.duplicate()
	var source: RefCounted = host.store.zone(request.source_zone_id)
	var destination: RefCounted = host.store.zone(request.target_zone_id)
	for id in candidates:
		var card: RefCounted = host.store.card(int(id))
		if card.definition_id != &"jiantian_ta": continue
		if request.reason == &"death": continue
		# Discard immunity has priority over Siming, so an immune discard costs no HP cap.
		if request.target_zone_id == Zones.DISCARD_PILE and card.durability > 0:
			allowed.erase(id)
			continue
		if source == null or destination == null or source.owner_seat_id < 1: continue
		var seat := int(source.owner_seat_id)
		if source.zone_id == destination.zone_id or destination.owner_seat_id == seat: continue
		# Normal use retains possession through processing; it is not a loss to another holder.
		if request.target_zone_id == Zones.PROCESSING and request.reason == &"card_use": continue
		if not host.fairy.has_skill(host, seat, "siming") or host.fairy.prevent(host, seat, seat, "skill", "siming"): continue
		host.reduce_max_health(seat, 1, &"siming")
		var exhausted: bool = request.reason == &"jiantian_exhausted" and card.durability == 0
		if not exhausted: allowed.erase(id)
		host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "siming_loss", "prevented": not exhausted, "max_health": host.store.player(seat).max_health, "reason": String(request.reason)})
	return allowed

static func push(host: RefCounted, operation: String, seat: int, extra: Dictionary = {}) -> RefCounted:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local = extra.duplicate(true)
	frame.target_seat_ids = extra.get("owners", []).duplicate()
	frame.local["operation"] = operation
	return host.push_frame(frame)

static func boundary(host: RefCounted, turn_seat: int, operation: String) -> void:
	var owners: Array = host.alive_ring_counter_clockwise(turn_seat).filter(func(seat: int): return host.fairy.has_skill(host, seat, "jiantian"))
	if not owners.is_empty(): push(host, operation, turn_seat, {"owners": owners, "turn_seat": turn_seat})

static func damage_card(host: RefCounted, id: int) -> bool:
	return host.instance_definition_id(id) in [&"sha", &"huosha", &"leisha", &"juedou", &"huogong", &"nanmanruqin", &"wanjianqifa"]

static func offer_mingbai(host: RefCounted, use: RefCounted) -> void:
	if use.local.get("mingbai", false): return
	if host.state.turn.phase != Enums.Phase.PLAY or host.state.turn.turn_seat_id != use.source_seat_id or not damage_card(host, use.used_card_id()): return
	var owners: Array = []
	for seat in host.alive_ring_counter_clockwise(use.source_seat_id):
		var card: RefCounted = tower(host, int(seat))
		if seat != use.source_seat_id and host.fairy.has_skill(host, int(seat), "mingbai") and card != null and card.durability > 0: owners.append(seat)
	if not owners.is_empty(): push(host, "mingbai", use.source_seat_id, {"owners": owners, "use_frame_id": use.frame_id, "card_id": use.used_card_id()})

static func forced(host: RefCounted, id: int) -> bool:
	if host.state.story_runtime.get("honglian_forced_delayed", []).has(id): return true
	for frame in host.state.frames:
		if frame.kind_token() == "CARD_USE" and int(frame.local.get("card_id", -1)) == id and frame.local.get("mingbai", false): return true
	return false

static func consume(host: RefCounted, seat: int) -> bool:
	var card: RefCounted = tower(host, seat)
	if card == null or card.durability <= 0: return false
	card.durability -= 1
	host.state.revision += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "mingbai_consumed", "durability": card.durability})
	if card.durability == 0:
		var move: RefCounted = host.zones.move_cards(host.make_move_request(card.current_zone_id, Zones.DISCARD_PILE, [card.instance_id], &"jiantian_exhausted", {"seat_id": seat}))
		return move.ok
	return true
