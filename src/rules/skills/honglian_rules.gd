extends RefCounted
const Frame = preload("res://src/rules/skills/honglian_frame.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Cards = preload("res://src/data/card_enums.gd")

static func island_zone(seat: int) -> StringName:
	return Zones.out_of_game(StringName("honglian_island_%d" % seat))

static func initial_runtime(skills: Array) -> Dictionary:
	return {"skills": skills.filter(func(id): return id not in ["duzun", "huiwu", "zhouli", "guangyin"]), "bonus": [], "fortune": 9, "mingjia_done": false, "mingjia_locked": false, "huiwu_awakened": false, "shilian_awakened": false, "huiwu_record": {}, "mingjie_weights": [40, 35, 25], "mingjie_round_end": 0, "guangyin_turn": -1, "guangyin_used": [], "zhouli_pending": [], "before_dying_hp": 3}

static func push(host: RefCounted, operation: String, seat: int, extra: Dictionary = {}) -> RefCounted:
	var frame := Frame.new()
	frame.source_seat_id = seat
	frame.local = extra.duplicate(true)
	frame.local["operation"] = operation
	return host.push_frame(frame)

static func same_camp(host: RefCounted, a: int, b: int) -> bool:
	var first: RefCounted = host.store.player(a)
	var second: RefCounted = host.store.player(b)
	return a == b or (first.camp_id == second.camp_id and first.identity_id != &"spy" and second.identity_id != &"spy")

static func round_start(host: RefCounted, number: int) -> void:
	if number == 10:
		for seat in host.state.seat_id_list():
			var player: RefCounted = host.store.player(seat)
			var runtime: Dictionary = player.hero_runtime
			var native: bool = player.hero_id == &"honglian_mozun"
			if not native and runtime.get("contract_skill_id") != "duzun": continue
			if runtime.skills.has("duzun"): continue
			if native:
				runtime.skills.insert(runtime.skills.find("chunqiu"), "duzun")
			else:
				runtime.skills.append("duzun")
			if player.alive:
				host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "honglian_duzun_awakened"})
	if number != 9: return
	for seat in host.state.alive_seat_id_list():
		if host.fairy.has_skill(host, seat, "mingjia") and not host.store.player(seat).hero_runtime.mingjia_done:
			push(host, "mingjia", seat)

static func round_end(host: RefCounted) -> void:
	var remaining: Array = host.state.story_runtime.get("remaining", [])
	if remaining.any(func(seat): return host.store.player(int(seat)).alive): return
	var number := int(host.state.story_runtime.get("round", 0))
	host.wushuai.round_end(host, number)
	for seat in host.state.alive_seat_id_list():
		if not host.fairy.has_skill(host, seat, "mingjie"): continue
		var runtime: Dictionary = host.store.player(seat).hero_runtime
		if number <= int(runtime.mingjie_round_end) or number >= 9: continue
		runtime.mingjie_round_end = number
		var increment := mini(2, int(runtime.mingjie_weights[0]))
		runtime.mingjie_weights[0] -= increment
		runtime.mingjie_weights[2] += increment
		host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "honglian_mingjie_weights", "weights": runtime.mingjie_weights.duplicate(), "round": number})

static func turn_start(host: RefCounted, seat: int) -> void:
	var runtime: Dictionary = host.store.player(seat).hero_runtime
	var number := int(host.state.story_runtime.get("round", 0))
	if number >= 10 and host.fairy.has_skill(host, seat, "shilian") and not runtime.shilian_awakened:
		runtime.shilian_awakened = true
		runtime.skills.erase("shilian")
		runtime.skills.append_array(["zhouli", "guangyin"])
		host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "honglian_shilian_awakened"})
	if number in range(1, 10) and host.fairy.has_skill(host, seat, "mingjie"): push(host, "mingjie", seat)

static func red_hand(host: RefCounted, seat: int) -> Array:
	return host.zones.cards_in(Zones.hand(seat)).filter(func(id): return host.store.card(int(id)).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND])

static func light_targets(host: RefCounted, seat: int, earlier: bool) -> Array:
	var number: int = host.seat_number(seat)
	return host.state.seat_id_list().filter(func(other): return (host.seat_number(int(other)) < number and not host.store.player(int(other)).alive) if earlier else (host.seat_number(int(other)) > number and host.store.player(int(other)).alive))

static func play_actions(host: RefCounted, seat: int) -> Array:
	var result: Array = []
	var runtime: Dictionary = host.store.player(seat).hero_runtime
	if host.fairy.has_skill(host, seat, "huiwu"): result.append(action("huiwu", "悔悟 · 记录/恢复"))
	if host.fairy.has_skill(host, seat, "zhouli") and not host.zones.cards_in(island_zone(seat)).is_empty(): result.append(action("zhouli", "宙离 · 弃岛摸牌"))
	if host.fairy.has_skill(host, seat, "guangyin"):
		var used: Array = runtime.guangyin_used if int(runtime.guangyin_turn) == host.state.turn.turn_number else []
		if (not used.has("earlier") and not light_targets(host, seat, true).is_empty()) or (not used.has("later") and not light_targets(host, seat, false).is_empty()): result.append(action("guangyin", "光阴 · 额外回合"))
	return result

static func action(id: String, label: String) -> Dictionary:
	return {"name": id, "label": label, "skill_id": id, "skill_label": label, "targets": [], "card_id": -1}

static func action_problem(host: RefCounted, seat: int, decision: Dictionary) -> String:
	if int(decision.get("card_id", -1)) != -1 or not Array(decision.get("card_ids", [])).is_empty() or not Array(decision.get("targets", [])).is_empty(): return "发动后单独选择技能选项、牌与目标"
	return "" if play_actions(host, seat).any(func(a): return a.name == decision.get("action_kind", "")) else "技能尚未觉醒、没有岛或本阶段次数已用尽"

static func on_death(host: RefCounted, victim: int, cause: String) -> void:
	# Follow the actual enclosing damage, including conduction; unrelated deaths do not awaken Huiwu.
	if cause != "dying": return
	var damage: RefCounted = null
	for frame in host.state.frames:
		if frame.kind_token() == "DAMAGE" and frame.target_seat_id() == victim: damage = frame
	if damage == null or int(damage.local.get("applied_amount", 0)) <= 0: return
	var origin: RefCounted = host.stack.find(int(damage.local.get("chain_origin_frame_id", -1)))
	if origin != null and origin.kind_token() == "CHAIN_CONDUCTION": origin = host.stack.find(int(origin.local.get("origin_frame_id", -1)))
	if origin == null: origin = damage
	if origin.local.get("cause", "") != "honglian_mingjie": return
	var owner := int(origin.source_seat_id)
	if owner == victim or not host.fairy.has_skill(host, owner, "mingjie") or not same_camp(host, owner, victim): return
	if host.store.player(owner).hero_id != &"honglian_mozun": return
	var runtime: Dictionary = host.store.player(owner).hero_runtime
	if runtime.huiwu_awakened: return
	runtime.huiwu_awakened = true
	runtime.skills.insert(runtime.skills.find("chunqiu") + 1, "huiwu")
	host.log_event(&"PHASE_ACTION", {"seat_id": owner, "target_seat_id": victim, "action": "honglian_huiwu_awakened"})

static func mark_card(host: RefCounted, card: int, delayed: bool, forced: bool) -> void:
	var ids: Array = host.state.story_runtime.get("honglian_forced_delayed", [])
	ids.erase(card)
	if forced and delayed: ids.append(card)
	if not ids.is_empty() or host.state.story_runtime.has("honglian_forced_delayed"): host.state.story_runtime["honglian_forced_delayed"] = ids

static func forced_move(_host: RefCounted, _request: RefCounted) -> bool:
	return false

static func after_gain(host: RefCounted, zone: RefCounted, ids: Array) -> void:
	if ids.is_empty() or host.is_finished_session(): return
	if zone == null or zone.kind != Cards.ZoneKind.HAND: return
	var player: RefCounted = host.store.player(zone.owner_seat_id)
	var pending: Array = player.hero_runtime.get("zhouli_pending", [])
	if pending.is_empty(): return
	for definition in pending.duplicate():
		var matches: Array = ids.filter(func(id): return host.instance_definition_id(int(id)) == StringName(str(definition)) and host.store.card(int(id)).current_zone_id == zone.zone_id)
		if matches.is_empty(): continue
		pending.erase(definition)
		var move: RefCounted = host.zones.move_cards(host.make_move_request(zone.zone_id, Zones.DISCARD_PILE, matches, &"honglian_zhouli_next", {"seat_id": player.seat_id}))
		if not move.moved_card_ids.is_empty():
			host.log_event(&"PHASE_ACTION", {"seat_id": player.seat_id, "action": "honglian_zhouli_next", "definition_id": definition, "count": move.moved_card_ids.size()})

static func defer_victory(host: RefCounted) -> bool:
	if host.is_lord_dead(): return false
	# A temporarily returned character cannot win before its mandatory end-of-turn death.
	for frame in host.state.frames:
		if frame.kind_token() == "HONGLIAN" and frame.local.get("operation", "") == "guangyin" and frame.local.get("temporary", false) and frame.step_cursor < 4: return true
	return false

static func state_problem(host: RefCounted, player: RefCounted) -> String:
	var r: Dictionary = player.hero_runtime
	for key in ["mingjia_locked", "mingjia_done", "huiwu_awakened", "shilian_awakened"]:
		if not r.get(key) is bool: return "红莲觉醒或命枷状态无效"
	if not r.get("fortune") is int or int(r.fortune) not in range(10): return "红莲气运无效"
	if not r.get("mingjie_weights") is Array or r.mingjie_weights.size() != 3: return "命劫概率无效"
	var completed := int(r.get("mingjie_round_end", -1))
	if completed not in range(9): return "命劫轮末进度无效"
	for weight in r.mingjie_weights:
		if not weight is int or int(weight) < 0: return "命劫概率无效"
	var increase := int(r.mingjie_weights[2]) - 25
	if increase < 0 or increase > 2 * completed or increase % 2 != 0 or r.mingjie_weights != [40 - increase, 35, 25 + increase]: return "命劫概率与轮末进度不符"
	if not r.get("huiwu_record") is Dictionary or not r.get("guangyin_used") is Array or not r.get("zhouli_pending") is Array: return "红莲技能记录无效"
	if not r.huiwu_record.is_empty() and (not r.huiwu_record.get("health") is int or not r.huiwu_record.get("hand") is int or int(r.huiwu_record.health) < 1 or int(r.huiwu_record.hand) < 0): return "悔悟记录无效"
	if not r.get("guangyin_turn") is int or not r.get("before_dying_hp") is int: return "红莲回合记录无效"
	if r.mingjia_locked and player.alive and not player.has_flag(Enums.StateFlag.CHAINED): return "命枷不可解除连环"
	if not player.alive and not host.zones.cards_in(island_zone(player.seat_id)).is_empty(): return "阵亡角色仍持有岛"
	return ""

static func public_state_problem(host: RefCounted, player: RefCounted) -> String:
	var r: Dictionary = player.hero_runtime
	if r.has("mingjia_locked"):
		if not r.mingjia_locked is bool: return "命枷锁定标记无效"
		if r.mingjia_locked and player.alive and not player.has_flag(Enums.StateFlag.CHAINED): return "命枷连环状态不一致"
	if r.has("zhouli_pending"):
		if not r.zhouli_pending is Array: return "宙离记录无效"
		var seen := {}
		for name in r.zhouli_pending:
			if not name is String or not host.catalog.has_definition(StringName(name)) or seen.has(name): return "宙离牌名记录无效"
			seen[name] = true
	if player.hero_id != &"honglian_mozun" and r.get("contract_skill_id") != "shilian" and not host.zones.cards_in(island_zone(player.seat_id)).is_empty(): return "角色缺少持有岛的技能"
	return ""
