extends RefCounted
const Frame = preload("res://src/rules/skills/qihai_frame.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")

static func hu_zone(seat: int) -> StringName:
	return Zones.out_of_game(StringName("qihai_hu_%d" % seat))

static func hu_count(host: RefCounted, seat: int) -> int:
	return host.zones.cards_in(hu_zone(seat)).size()

static func population(host: RefCounted) -> int:
	return host.state.alive_seat_id_list().size()

static func draw_count(host: RefCounted, seat: int, fallback: int = 2) -> int:
	return ceili(float(population(host)) / 2.0) + 3 if host.fairy.has_skill(host, seat, "wuliang") else fallback

static func targets(host: RefCounted, seat: int) -> Array:
	return host.alive_ring_counter_clockwise(seat).filter(func(other: int): return other != seat)

static func hand_cost_candidates(host: RefCounted, seat: int) -> Array:
	return host.jiantian.discard_candidates(host, host.zones.cards_in(Zones.hand(seat)))

static func push(host: RefCounted, operation: String, seat: int) -> RefCounted:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local = {"operation": operation}
	return host.push_frame(frame)

static func add_hu(host: RefCounted, seat: int, count: int) -> bool:
	var gained := 0
	for _i in range(count):
		if host.zones.cards_in(Zones.MAIN_DECK).is_empty(): host.zones.reshuffle_discard_into_main_deck(&"qihai_hu_reshuffle")
		var ids: Array = host.zones.cards_in(Zones.MAIN_DECK).slice(0, 1)
		if ids.is_empty(): break
		var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(Zones.MAIN_DECK, hu_zone(seat), ids, &"qihai_hu", {"seat_id": seat}))
		if not move.ok: return false
		gained += move.moved_card_ids.size()
	host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "qihai_hu_added", "count": gained, "remaining": hu_count(host, seat)})
	return true

static func play_actions(host: RefCounted, seat: int) -> Array:
	if targets(host, seat).is_empty(): return []
	var result: Array = []
	var count: int = hand_cost_candidates(host, seat).size()
	var hu: int = hu_count(host, seat)
	if host.fairy.has_skill(host, seat, "qihai") and count >= population(host): result.append(_action("qihai", "气海", "气海 · 弃%d张" % population(host)))
	if host.fairy.has_skill(host, seat, "huang") and count >= hu: result.append(_action("huang", "乎昂", "乎昂 · 弃%d张" % hu))
	if host.fairy.has_skill(host, seat, "jueji") and not host.store.player(seat).hero_runtime.get("jueji_used", false): result.append(_action("jueji", "绝计", "绝计 · 限定"))
	return result

static func _action(id: String, label: String, hint: String) -> Dictionary:
	return {"name": id, "label": label, "skill_id": id, "skill_label": hint, "targets": [], "card_id": -1}

static func action_problem(host: RefCounted, seat: int, decision: Dictionary) -> String:
	if int(decision.get("card_id", -1)) != -1 or not Array(decision.get("card_ids", [])).is_empty() or not Array(decision.get("targets", [])).is_empty(): return "气海老祖技能发动后单独选择牌和目标"
	for action in play_actions(host, seat):
		if action.name == decision.get("action_kind", ""): return ""
	return "手牌不足、限定技已使用或没有其他存活角色"

static func note_hit(host: RefCounted, damage: RefCounted) -> void:
	var parent: RefCounted = host.stack.find(int(damage.local.get("qihai_frame_id", -1)))
	if parent == null or parent.kind_token() != "QIHAI" or int(damage.local.get("applied_amount", 0)) <= 0: return
	var hits: Array = parent.local.get("hits", [])
	if not hits.has(damage.target_seat_id()): hits.append(damage.target_seat_id())
	parent.local["hits"] = hits

static func defer_victory(host: RefCounted) -> bool:
	if host.is_lord_dead(): return false
	# Finish resolving the blast before checking victory ahead of the owner's death.
	for frame in host.state.frames:
		if frame.kind_token() == "QIHAI" and frame.local.get("operation", "") == "jueji" and frame.local.get("committed", false) and frame.step_cursor < 4: return true
	return false

static func state_problem(player: RefCounted) -> String:
	return "绝计限定次数无效" if not player.hero_runtime.get("jueji_used") is bool else ""
