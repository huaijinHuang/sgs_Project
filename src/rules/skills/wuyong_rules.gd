extends RefCounted
const Frame = preload("res://src/rules/skills/wuyong_frame.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")
var _drawing: bool = false

static func ren_zone(seat: int) -> StringName:
	return Zones.out_of_game(StringName("wuyong_ren_%d" % seat))

static func wind_zone(seat: int) -> StringName:
	return Zones.out_of_game(StringName("wuyong_wind_%d" % seat))

static func push(host: RefCounted, operation: String, seat: int, extra: Dictionary = {}) -> RefCounted:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local = extra.duplicate(true)
	frame.local["operation"] = operation
	return host.push_frame(frame)

static func factions(host: RefCounted, seat: int) -> Array:
	var player: RefCounted = host.store.player(seat)
	if player == null: return []
	return player.hero_runtime.get("faction_ids", [String(player.faction_id)]).filter(func(id): return str(id) != "")

static func faction_count(host: RefCounted) -> int:
	var ids: Dictionary = {}
	for seat in host.state.alive_seat_id_list():
		for id in factions(host, seat): ids[str(id)] = true
	return ids.size()

static func active(host: RefCounted, seat: int) -> bool:
	var player: RefCounted = host.store.player(seat)
	return player != null and player.alive and player.max_health > 0 and int(player.hero_runtime.get("wuxianfeng_remaining", 0)) > 0

static func acquired(host: RefCounted, seat: int, skill: String) -> bool:
	return host.fairy.has_skill(host, seat, skill) and host.store.player(seat).hero_runtime.get("qibing_awakened", false)

static func wu_others(host: RefCounted, seat: int) -> Array:
	return host.alive_ring_counter_clockwise(seat).filter(func(other: int): return other != seat and factions(host, other).has("wujia"))

static func lord_skill(host: RefCounted, seat: int) -> bool:
	return host.fairy.has_skill(host, seat, "tiewan") and host.store.player(seat).is_lord

static func song_targets(host: RefCounted, seat: int) -> Array:
	var count: int = host.zones.cards_in(ren_zone(seat)).size()
	return host.state.alive_seat_id_list().filter(func(other: int):
		return other != seat and host.store.player(other).health > 0 \
				and count >= song_cost(host, other) and host.rules_query().distance_between(seat, other) == 1)

static func song_cost(host: RefCounted, target: int) -> int:
	return 2 * host.store.player(target).health

static func hand_slashes(host: RefCounted, seat: int) -> Array:
	return host.zones.cards_in(Zones.hand(seat)).filter(func(id: int):
		return host.action_validator().is_slash_definition(host.instance_definition_id(id)))

static func play_actions(host: RefCounted, seat: int) -> Array:
	var result: Array = []
	var player: RefCounted = host.store.player(seat)
	if lord_skill(host, seat) and wu_others(host, seat).any(func(other: int): return host.hand_count(other) > 0):
		result.append({"name": "tiewan", "label": "铁腕", "skill_id": "tiewan", "skill_label": "铁腕 · 收取武家手牌", "targets": [], "card_id": -1})
	var count: int = host.zones.cards_in(ren_zone(seat)).size()
	if acquired(host, seat, "songyoufeng") and not song_targets(host, seat).is_empty():
		result.append({"name": "songyoufeng", "label": "送友风", "skill_id": "songyoufeng", "skill_label": "送友风 · 转移枭", "targets": [], "card_id": -1})
	if acquired(host, seat, "wuxianfeng") and count >= 3 and not player.hero_runtime.get("wuxianfeng_used", false):
		result.append({"name": "wuxianfeng", "label": "无限风", "skill_id": "wuxianfeng", "skill_label": "无限风 · 限定", "targets": [], "card_id": -1})
	return result

static func action_problem(host: RefCounted, seat: int, decision: Dictionary) -> String:
	if int(decision.get("card_id", -1)) != -1 or not Array(decision.get("card_ids", [])).is_empty() or not Array(decision.get("targets", [])).is_empty(): return "武庸技能发动后单独选择牌和目标"
	for action in play_actions(host, seat):
		if action.name == decision.get("action_kind", ""): return ""
	return "武庸技能尚未觉醒、已使用或不满足条件"

static func prepare(host: RefCounted, seat: int) -> void:
	if host.fairy.has_skill(host, seat, "yinren"):
		var count: int = host.hand_count(seat)
		if count > 0 and hand_slashes(host, seat).is_empty(): host.zones.draw_cards(seat, count, &"yinren_draw")
	if host.fairy.has_skill(host, seat, "qibing") and not host.store.player(seat).hero_runtime.get("qibing_awakened", false) and host.zones.cards_in(ren_zone(seat)).size() >= 5:
		if not host.fairy.prevent(host, seat, seat, "skill", "qibing"):
			host.store.player(seat).hero_runtime.qibing_awakened = true
			host.store.player(seat).hero_runtime.skills.append_array(["songyoufeng", "wuxianfeng"])
			host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "qibing_awakened"})
	if lord_skill(host, seat) and wu_others(host, seat).any(func(other: int): return host.hand_count(other) > 0): push(host, "tiewan_offer", seat)

static func turn_end(host: RefCounted, seat: int, skipped: bool) -> void:
	var player: RefCounted = host.store.player(seat)
	if player == null or not player.alive: return
	var runtime: Dictionary = player.hero_runtime
	var can_store_slashes: bool = not skipped and host.fairy.has_skill(host, seat, "yinren")
	var has_songyoufeng: bool = not host.zones.cards_in(wind_zone(seat)).is_empty()
	if can_store_slashes or has_songyoufeng or active(host, seat) or not runtime.get("tiewan_borrowers", []).is_empty():
		push(host, "turn_end", seat, {"skipped": skipped})

static func used_slash(host: RefCounted, seat: int) -> void:
	if host.fairy.has_skill(host, seat, "yinren"):
		host.store.player(seat).hero_runtime["yinren_slash_turn"] = host.state.turn.turn_number

# Refill on hand loss. Surplus requires a mandatory choice before settlement resumes.
func after_move(host: RefCounted) -> void:
	if _drawing or host.is_closed() or host.is_finished_session() or host.is_lord_dead(): return
	_drawing = true
	for seat in host.state.alive_seat_id_list():
		if not active(host, seat): continue
		var missing: int = host.store.player(seat).max_health - host.hand_count(seat)
		if missing > 0: host.zones.draw_cards(seat, missing, &"wuxianfeng_draw")
	_drawing = false

func enforce(host: RefCounted) -> bool:
	if host.is_finished_session() or host.is_lord_dead(): return false
	after_move(host)
	for frame in host.state.frames:
		if frame.kind_token() == "WUYONG" and frame.local.get("operation", "") == "balance" and not frame.done: return false
	for seat in host.state.alive_seat_id_list():
		if active(host, seat) and host.hand_count(seat) > host.store.player(seat).max_health:
			host.consume_pending_request()
			push(host, "balance", seat)
			return true
	return false

static func intercept_response(host: RefCounted, request: RefCounted) -> bool:
	if request == null or request.kind != Enums.ChoiceKind.CHOOSE_CARDS or request.context.get("tiewan_done", false): return false
	var seat: int = request.seat_id
	if host.state.turn.turn_seat_id == seat or not lord_skill(host, seat): return false
	if request.context.get("reason", "") != "nullify_window" and str(request.context.get("need", "")) not in ["sha", "shan", "tao"]: return false
	var helpers: Array = host.alive_ring_counter_clockwise(seat).filter(func(other: int): return other != seat and host.store.player(other).camp_id == host.store.player(seat).camp_id)
	if helpers.is_empty(): return false
	host.state.pending_request = null
	push(host, "response", seat, {"original_request": request.to_dict(), "helpers": helpers})
	return true

# Authorization is scoped to the exact response frame and selected physical card.
# The supplier plays from their own hand; no artificial gain/loss on Wu Yong.
static func provider(host: RefCounted, seat: int, card: int) -> int:
	var frame: RefCounted = host.stack.top()
	if frame == null: return seat
	var supply: Dictionary = frame.local.get("tiewan_supply", {})
	if int(supply.get("seat", -1)) != seat or int(supply.get("card", -1)) != card: return seat
	var helper := int(supply.get("helper", -1))
	var player: RefCounted = host.store.player(helper)
	if player == null or not player.alive or player.camp_id != host.store.player(seat).camp_id or not host.zones.cards_in(player.hand_zone_id).has(card): return seat
	return helper

static func state_problem(host: RefCounted, player: RefCounted) -> String:
	var r: Dictionary = player.hero_runtime
	for key in ["qibing_awakened", "wuxianfeng_used"]:
		if not r.get(key) is bool: return "武庸技能标记无效"
	for key in ["wuxianfeng_remaining", "tiewan_turn", "yinren_slash_turn"]:
		if not r.get(key) is int: return "武庸技能计时无效"
	if int(r.wuxianfeng_remaining) not in range(11) or (int(r.wuxianfeng_remaining) > 0 and (not r.qibing_awakened or not r.wuxianfeng_used)): return "无限风状态无效"
	if r.get("faction_ids") != (["longren"] if r.get("rumeng_skill") == "zedao" else ["wujia", "nanmeng"]) or not r.get("tiewan_borrowers") is Array: return "武庸双势力或铁腕状态无效"
	for seat in r.tiewan_borrowers:
		if not seat is int or host.store.player(seat) == null or seat == player.seat_id: return "铁腕归还对象无效"
	return ""
