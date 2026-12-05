extends RefCounted

const Frame = preload("res://src/rules/skills/fengjiuge_frame.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const HERO := &"fengjiuge"
const ARMOR := "feng_mingjia"
const MINGJIA_MIN_HEALTH := 1
const MARK := "tianming"
const TRANSFER := "转移给凤九歌"
const PREPARE_DRAW := "发动命歌"
const DOUBLE_GAIN := &"mingge_bonus_draw"
const EXTRA_DISCARD := &"mingge_extra_discard"
const MARK_LIMITS := {"tianming": 2147483647, "shang_count": 13, "fortune": 9}


static func setup(host: RefCounted) -> void:
	for seat in host.state.seat_id_list():
		var player: RefCounted = host.store.player(seat)
		if player.hero_id != HERO:
			continue
		host.state.story_runtime = host.fairy.round_state(host)
		host.state.story_runtime["fengjiuge_seat"] = seat
		player.hero_runtime["mingge_level"] = 1
		var allies: Array = Array(host.rules_query().alive_seats_by_camp().get(player.camp_id, [])).filter(
			func(other: int): return other != seat)
		if not allies.is_empty():
			var protected_seat: int = host.pick_random_card(allies)
			set_mark(host, protected_seat, MARK, 1)
			host.log_event(&"PHASE_ACTION", {"seat_id": protected_seat, "action": "hudao_mark"})
		return


static func owner(host: RefCounted) -> int:
	var seat := int(host.state.story_runtime.get("fengjiuge_seat", -1))
	return seat if host.fairy.has_skill(host, seat, "mingge") else -1


static func level(host: RefCounted, seat: int) -> int:
	var player: RefCounted = host.store.player(seat)
	return int(player.hero_runtime.get("mingge_level", 0)) if player != null else 0


static func health_floor(host: RefCounted, seat: int) -> int:
	return MINGJIA_MIN_HEALTH if host.fairy.has_skill(host, seat, ARMOR) else 0


static func protect_owner(host: RefCounted, target: int, amount: int) -> int:
	var seat := owner(host)
	var player: RefCounted = host.store.player(target)
	if seat < 0 or seat == target or amount <= 0 or player == null or not player.alive:
		return -1
	if not host.fairy.has_skill(host, seat, "hudao") or int(player.hero_runtime.get(MARK, 0)) == 0:
		return -1
	return seat


static func reward_transfer(host: RefCounted, seat: int, protected_seat: int) -> void:
	for beneficiary in [seat, protected_seat]:
		var player: RefCounted = host.store.player(beneficiary)
		if not player.alive:
			continue
		host.zones.draw_cards(beneficiary, 2, &"hudao")
	if host.fairy.has_skill(host, seat, "xunji"):
		advance(host, seat, level(host, seat) + 1)


static func advance(host: RefCounted, seat: int, next_level: int) -> void:
	var player: RefCounted = host.store.player(seat)
	var previous := level(host, seat)
	if next_level <= previous or next_level > 3 or not host.fairy.has_skill(host, seat, "mingge"):
		return
	player.hero_runtime["mingge_level"] = next_level
	if next_level == 3:
		player.hero_runtime.skills.erase(ARMOR)
		player.hero_runtime.skills.erase("hudao")
		player.faction_id = &"mingyun"
		var camp: StringName = host.mode.opposing_camp(player.camp_id)
		var identity: StringName = host.mode.member_identity_for_camp(camp)
		player.camp_id = camp
		if identity != &"":
			player.identity_id = identity
	host.state.revision += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "mingge_level", "level": next_level})
	if next_level == 3:
		host.evaluate_victory(seat)


static func own_turn(host: RefCounted, seat: int) -> bool:
	return host.state.turn != null and host.state.turn.turn_seat_id == seat and host.state.turn.in_turn()


static func affects_ally(host: RefCounted, seat: int, required_level: int) -> bool:
	var singer := owner(host)
	return singer > 0 and level(host, singer) == required_level \
		and host.rules_query().same_camp(singer, seat)


static func affects_enemy(host: RefCounted, seat: int, minimum_level: int) -> bool:
	var singer := owner(host)
	return singer > 0 and level(host, singer) >= minimum_level \
		and not host.rules_query().same_camp(singer, seat)


static func hand_limit(host: RefCounted, seat: int, normal_limit: int) -> int:
	if affects_enemy(host, seat, 2):
		var runtime: Dictionary = host.state.story_runtime
		return int(runtime.get("mingge_hand_gained", 0)) if own_turn(host, seat) \
			and int(runtime.get("mingge_gain_turn", -1)) == host.state.turn.turn_number else 0
	if affects_ally(host, seat, 2):
		return normal_limit + int(host.store.player(seat).max_health)
	return normal_limit


static func bonus_draw_available(host: RefCounted, seat: int, reason: StringName) -> bool:
	return reason != DOUBLE_GAIN and not host.is_finished_session() and ally_turn_bonus(host, seat)


static func note_gain(host: RefCounted, seat: int, count: int) -> void:
	if count <= 0 or owner(host) < 0 or not own_turn(host, seat) or host.is_finished_session():
		return
	var runtime: Dictionary = host.state.story_runtime
	var turn_number: int = host.state.turn.turn_number
	if int(runtime.get("mingge_gain_turn", -1)) != turn_number:
		runtime["mingge_gain_turn"] = turn_number
		runtime["mingge_hand_gained"] = 0
	runtime["mingge_hand_gained"] += count


static func before_card_loss(host: RefCounted, source: RefCounted, target: RefCounted,
		moved: Array, displaced: Array, reason: StringName) -> void:
	if reason == EXTRA_DISCARD or reason == &"death" or host.is_finished_session():
		return
	var source_seat: int = source.owner_seat_id
	var target_seat: int = target.owner_seat_id
	var exclusions: Array = moved + displaced
	if source_seat > 0 and source_seat != target_seat \
			and source.kind in [Cards.ZoneKind.HAND, Cards.ZoneKind.EQUIPMENT, Cards.ZoneKind.TREASURE]:
		_discard_extra(host, source_seat, exclusions)
	if not displaced.is_empty():
		_discard_extra(host, target_seat, exclusions)


static func _discard_extra(host: RefCounted, seat: int, exclusions: Array) -> void:
	var player: RefCounted = host.store.player(seat)
	if player == null or not player.alive or not affects_enemy(host, seat, 3):
		return
	var candidates: Array = []
	for zone in [player.hand_zone_id, player.equipment_zone_id, player.treasure_zone_id]:
		candidates.append_array(host.zones.cards_in(zone))
	candidates = host.jiantian.discard_candidates(host, candidates).filter(
		func(id: int): return not exclusions.has(id))
	if not candidates.is_empty():
		host.send_to_discard([host.pick_random_card(candidates)], EXTRA_DISCARD, {"seat_id": seat})


static func ally_turn_bonus(host: RefCounted, seat: int) -> bool:
	return own_turn(host, seat) and affects_ally(host, seat, 3)


static func set_mark(host: RefCounted, seat: int, marker: String, value: int) -> void:
	var player: RefCounted = host.store.player(seat)
	var previous := int(player.hero_runtime.get(marker, 0))
	if value == previous:
		return
	var extra := 1 if ally_turn_bonus(host, seat) else 0
	if not player.hero_runtime.has("bonus"):
		player.hero_runtime["bonus"] = []
	player.hero_runtime[marker] = clampi(value + extra, 0, int(MARK_LIMITS[marker]))
	if owner(host) > 0:
		host.state.revision += 1


static func mark_count(player: RefCounted) -> int:
	var count := 0
	for marker in MARK_LIMITS:
		count += int(player.hero_runtime.get(marker, 0))
	return count


static func marked_targets(host: RefCounted, seat: int) -> Array:
	return host.state.alive_seat_id_list().filter(func(other: int): return other != seat \
		and mark_count(host.store.player(other)) > 0)


static func play_actions(host: RefCounted, seat: int) -> Array:
	if owner(host) != seat or level(host, seat) != 1 or marked_targets(host, seat).is_empty():
		return []
	return [{"name": "mingge", "skill_id": "mingge", "skill_label": "命歌 · 移除标记",
		"label": "命歌 · 移除标记", "targets": [], "card_id": -1}]


static func remove_marks(host: RefCounted, seat: int, targets: Array) -> void:
	var removed := 0
	for target in targets:
		var player: RefCounted = host.store.player(int(target))
		if not player.alive or int(target) == seat:
			continue
		for marker in MARK_LIMITS:
			var count := int(player.hero_runtime.get(marker, 0))
			if count > 0:
				set_mark(host, int(target), marker, 0)
				removed += count - int(player.hero_runtime[marker])
	if removed <= 0:
		return
	var player: RefCounted = host.store.player(seat)
	var before: int = player.health
	host.apply_health_loss(seat, removed)
	host.log_event(&"HEALTH_LOST", {"seat_id": seat, "source_seat_id": -1,
		"amount": before - player.health, "health_before": before, "health_after": player.health,
		"cause": "mingge", "marks_removed": removed, "targets": targets})
	host.longgong.add_shang(host, seat, before - player.health)
	host.start_dying_if_needed(seat, -1)


static func future_cost(host: RefCounted, seat: int) -> Array:
	if not host.fairy.has_skill(host, seat, "weilaishen") or level(host, seat) >= 3:
		return []
	return host.jiantian.discard_candidates(host, host.honglian.red_hand(host, seat))


static func push(host: RefCounted, operation: String, seat: int, context: Dictionary = {}) -> void:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local = context.duplicate()
	frame.local["operation"] = operation
	host.push_frame(frame)


static func state_problem(host: RefCounted, player: RefCounted) -> String:
	var runtime: Dictionary = player.hero_runtime
	if runtime.has(MARK) and (not runtime[MARK] is int or int(runtime[MARK]) < 0):
		return "天命标记无效"
	if player.hero_id != HERO:
		return "非凤九歌角色含命歌等级" if runtime.has("mingge_level") else ""
	var grade: Variant = runtime.get("mingge_level")
	if not grade is int or grade not in range(1, 4) or host.state.story_runtime.get("fengjiuge_seat") != player.seat_id:
		return "命歌等级或席位无效"
	var faction := &"mingyun" if grade == 3 else &"tianting"
	var expected_camp: StringName = host.mode.camp_of_identity(player.identity_id)
	var floor := MINGJIA_MIN_HEALTH if grade < 3 else 0
	if player.faction_id != faction or player.camp_id != expected_camp:
		return "凤九歌势力或阵营无效"
	if floor > 0 and (not player.alive or player.dying or player.health < floor):
		return "命甲保护状态无效"
	return ""
