extends RefCounted

const Frame = preload("res://src/rules/skills/fengjiuge_frame.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const HERO := &"fengjiuge"
const ARMOR := "feng_mingjia"
const MINGJIA_MIN_HEALTH := 1
const MARK := "tianming"
const TRANSFER := "转移给凤九歌"
const PREPARE_DRAW := "发动命歌"
const XUNJI_UPGRADE := "发动寻己"
const XUNJI_EXPAND := "消耗蓄力提升上限"
const INITIAL_CHARGE_MAX := 3
const CHARGE_MAX_LIMIT := 5
const XUNJI_COSTS := {1: 3, 2: 5}
const DOUBLE_GAIN := &"mingge_bonus_draw"
const EXTRA_DISCARD := &"mingge_extra_discard"
const MARK_LIMITS := {"nu": 2147483647, "tianming": 2147483647, "shang_count": 13, "fortune": 9}
const REMOVABLE_MARKS := ["shang_count", "fortune", "nu"]
const MARK_LABELS := {"nu": "奴", "shang_count": "殇", "fortune": "气运"}


static func setup(host: RefCounted) -> void:
	for seat in host.state.seat_id_list():
		var player: RefCounted = host.store.player(seat)
		if player.hero_id != HERO:
			continue
		host.state.story_runtime = host.fairy.round_state(host)
		host.state.story_runtime["fengjiuge_seat"] = seat
		player.hero_runtime["mingge_level"] = 1
		player.hero_runtime["xunji_charge"] = 0
		player.hero_runtime["xunji_charge_max"] = INITIAL_CHARGE_MAX
		var hudao_camp: StringName = Modes.CAMP_LORD if player.identity_id == Modes.IDENTITY_SPY else player.camp_id
		var allies: Array = Array(host.rules_query().alive_seats_by_camp().get(hudao_camp, [])).filter(
			func(other: int): return other != seat)
		if not allies.is_empty():
			var protected_seat: int = host.pick_random_card(allies)
			set_mark(host, protected_seat, MARK, 1)
			host.log_event(&"PHASE_ACTION", {"seat_id": protected_seat, "action": "hudao_mark"})
		return


static func owner(host: RefCounted) -> int:
	var seat := int(host.state.story_runtime.get("fengjiuge_seat", -1))
	return seat if host.fairy.has_skill(host, seat, "mingge") else -1


static func can_see_tianming(host: RefCounted, observer: int, holder: int) -> bool:
	# The original giver can still see the mark after losing the skill or dying.
	return observer > 0 and (observer == holder or observer == int(host.state.story_runtime.get("fengjiuge_seat", -1)))


static func level(host: RefCounted, seat: int) -> int:
	var player: RefCounted = host.store.player(seat)
	return int(player.hero_runtime.get("mingge_level", 0)) if player != null else 0


static func charges(host: RefCounted, seat: int) -> int:
	var player: RefCounted = host.store.player(seat)
	return int(player.hero_runtime.get("xunji_charge", 0)) if player != null else 0


static func charge_max(host: RefCounted, seat: int) -> int:
	var player: RefCounted = host.store.player(seat)
	return int(player.hero_runtime.get("xunji_charge_max", INITIAL_CHARGE_MAX)) if player != null else 0


static func upgrade_cost(host: RefCounted, seat: int) -> int:
	return int(XUNJI_COSTS.get(level(host, seat), 0))


static func can_upgrade(host: RefCounted, seat: int) -> bool:
	if not _can_spend_charge(host, seat):
		return false
	var cost := upgrade_cost(host, seat)
	return cost > 0 and charges(host, seat) >= cost


static func can_expand(host: RefCounted, seat: int) -> bool:
	if not _can_spend_charge(host, seat):
		return false
	var maximum := charge_max(host, seat)
	return maximum < CHARGE_MAX_LIMIT and charges(host, seat) == maximum


static func _can_spend_charge(host: RefCounted, seat: int) -> bool:
	return host.state.turn.phase == Enums.Phase.PREPARE and host.state.turn.turn_seat_id == seat \
		and level(host, seat) < 3 and host.fairy.has_skill(host, seat, "xunji") and host.fairy.has_skill(host, seat, "mingge")


static func add_charge(host: RefCounted, seat: int, amount: int = 1) -> void:
	var player: RefCounted = host.store.player(seat)
	if player == null or not player.alive or level(host, seat) >= 3 or amount <= 0:
		return
	var before := charges(host, seat)
	var maximum := charge_max(host, seat)
	var total := mini(before + amount, maximum)
	var gained := total - before
	if gained > 0:
		player.hero_runtime["xunji_charge"] = total
		host.state.revision += 1
		host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "xunji_charge", "amount": gained, "charges": total, "charge_max": maximum})


static func expand_charge_max(host: RefCounted, seat: int) -> bool:
	if not can_expand(host, seat):
		return false
	var player: RefCounted = host.store.player(seat)
	var cost := charges(host, seat)
	var next_max := charge_max(host, seat) + 1
	player.hero_runtime["xunji_charge"] = 0
	player.hero_runtime["xunji_charge_max"] = next_max
	host.state.revision += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "xunji_expand", "cost": cost, "charge_max": next_max})
	return true


static func spend_upgrade(host: RefCounted, seat: int) -> bool:
	if not can_upgrade(host, seat):
		return false
	var player: RefCounted = host.store.player(seat)
	var cost := upgrade_cost(host, seat)
	var remaining := charges(host, seat) - cost
	var next_level := level(host, seat) + 1
	player.hero_runtime["xunji_charge"] = remaining
	host.state.revision += 1
	host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "xunji_upgrade", "cost": cost, "charges": remaining, "charge_max": charge_max(host, seat), "level": next_level})
	advance(host, seat, next_level)
	return true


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
		add_charge(host, seat, 1)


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


static func benefits_at_level_three(host: RefCounted, seat: int) -> bool:
	var singer := owner(host)
	return singer > 0 and level(host, singer) == 3 \
		and (seat == singer or not host.rules_query().same_camp(singer, seat))


static func penalized_at_level_three(host: RefCounted, seat: int) -> bool:
	var singer := owner(host)
	return singer > 0 and level(host, singer) == 3 and seat != singer \
		and host.rules_query().same_camp(singer, seat)


static func hand_limit(host: RefCounted, seat: int, normal_limit: int) -> int:
	var singer := owner(host)
	if singer <= 0:
		return normal_limit
	var grade := level(host, singer)
	if grade >= 3:
		if penalized_at_level_three(host, seat):
			return _turn_gain_limit(host, seat)
		return normal_limit
	if not host.rules_query().same_camp(singer, seat):
		return _turn_gain_limit(host, seat) if grade == 2 else normal_limit
	if grade == 2:
		return normal_limit + int(host.store.player(seat).max_health)
	return normal_limit


static func _turn_gain_limit(host: RefCounted, seat: int) -> int:
	var runtime: Dictionary = host.state.story_runtime
	return int(runtime.get("mingge_hand_gained", 0)) if own_turn(host, seat) \
		and int(runtime.get("mingge_gain_turn", -1)) == host.state.turn.turn_number else 0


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
	if player == null or not player.alive or not penalized_at_level_three(host, seat):
		return
	var candidates: Array = []
	for zone in [player.hand_zone_id, player.equipment_zone_id, player.treasure_zone_id]:
		candidates.append_array(host.zones.cards_in(zone))
	candidates = host.jiantian.discard_candidates(host, candidates).filter(
		func(id: int): return not exclusions.has(id))
	if not candidates.is_empty():
		host.send_to_discard([host.pick_random_card(candidates)], EXTRA_DISCARD, {"seat_id": seat})


static func ally_turn_bonus(host: RefCounted, seat: int) -> bool:
	return own_turn(host, seat) and benefits_at_level_three(host, seat)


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


static func used_this_turn(host: RefCounted, seat: int) -> bool:
	var player: RefCounted = host.store.player(seat)
	if player == null or host.state.turn == null:
		return false
	return int(player.hero_runtime.get("mingge_used_turn", -1)) == int(host.state.turn.turn_number)


static func removable_budget(host: RefCounted, seat: int) -> int:
	var player: RefCounted = host.store.player(seat)
	return maxi(0, int(player.health) - 1) if player != null and player.alive else 0


static func mark_count(player: RefCounted) -> int:
	var count := 0
	for marker in REMOVABLE_MARKS:
		count += int(player.hero_runtime.get(marker, 0))
	return count


static func marked_targets(host: RefCounted, seat: int) -> Array:
	return host.state.alive_seat_id_list().filter(func(other: int): return other != seat \
		and mark_count(host.store.player(other)) > 0)


static func play_actions(host: RefCounted, seat: int) -> Array:
	if owner(host) != seat or level(host, seat) != 1 or used_this_turn(host, seat) \
			or removable_budget(host, seat) <= 0 or marked_targets(host, seat).is_empty():
		return []
	return [{"name": "mingge", "skill_id": "mingge", "skill_label": "命歌 · 移除标记",
		"label": "命歌 · 移除标记", "targets": [], "card_id": -1}]


static func removal_options(host: RefCounted, target: int, budget: int) -> Array:
	var player: RefCounted = host.store.player(target)
	if player == null or not player.alive or budget <= 0:
		return []
	var options: Array = []
	for marker in REMOVABLE_MARKS:
		var count := int(player.hero_runtime.get(marker, 0))
		var label: String = str(MARK_LABELS[marker])
		for n in range(1, mini(count, budget) + 1):
			options.append("移除%d个%s" % [n, label])
	return options


static func parse_removal_option(option: String) -> Dictionary:
	for marker in REMOVABLE_MARKS:
		var label: String = str(MARK_LABELS[marker])
		if option.begins_with("移除") and option.ends_with("个" + label):
			var middle := option.trim_prefix("移除").trim_suffix("个" + label)
			if middle.is_valid_int() and int(middle) > 0:
				return {"marker": marker, "count": int(middle)}
	return {}


static func remove_mark(host: RefCounted, seat: int, target: int, marker: String, amount: int) -> int:
	if target == seat or amount <= 0 or marker not in REMOVABLE_MARKS:
		return 0
	var player: RefCounted = host.store.player(target)
	if player == null or not player.alive:
		return 0
	var before := int(player.hero_runtime.get(marker, 0))
	var take := mini(before, amount)
	if take <= 0:
		return 0
	set_mark(host, target, marker, before - take)
	return maxi(0, before - int(player.hero_runtime.get(marker, 0)))


static func finish_mingge_removal(host: RefCounted, seat: int, removed: int, targets: Array) -> void:
	if removed <= 0:
		return
	var player: RefCounted = host.store.player(seat)
	if host.state.turn != null:
		player.hero_runtime["mingge_used_turn"] = int(host.state.turn.turn_number)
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
		return "非凤九歌角色含命歌等级" if runtime.has("mingge_level") or runtime.has("xunji_charge") or runtime.has("xunji_charge_max") or runtime.has("mingge_used_turn") else ""
	if runtime.has("mingge_used_turn") and not runtime["mingge_used_turn"] is int:
		return "命歌回合状态无效"
	var max_charge: int = INITIAL_CHARGE_MAX
	if runtime.has("xunji_charge_max"):
		if not runtime["xunji_charge_max"] is int or int(runtime["xunji_charge_max"]) not in range(INITIAL_CHARGE_MAX, CHARGE_MAX_LIMIT + 1):
			return "寻己蓄力上限无效"
		max_charge = int(runtime["xunji_charge_max"])
	if runtime.has("xunji_charge") and (not runtime["xunji_charge"] is int or int(runtime["xunji_charge"]) < 0 or int(runtime["xunji_charge"]) > max_charge):
		return "寻己蓄力点无效"
	var grade: Variant = runtime.get("mingge_level")
	if not grade is int or grade not in range(1, 4) or host.state.story_runtime.get("fengjiuge_seat") != player.seat_id:
		return "命歌等级或席位无效"
	var faction := &"mingyun" if grade == 3 else &"tianting"
	if runtime.get("rumeng_skill") == "zedao": faction = &"longren"
	var expected_camp: StringName = player.camp_id if player.identity_id == &"ambitious" else host.mode.camp_of_identity(player.identity_id)
	var floor := MINGJIA_MIN_HEALTH if grade < 3 else 0
	if player.faction_id != faction or player.camp_id != expected_camp:
		return "凤九歌势力或阵营无效"
	if floor > 0 and (not player.alive or player.dying or player.health < floor):
		return "命甲保护状态无效"
	return ""
