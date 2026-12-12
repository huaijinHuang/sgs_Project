extends RefCounted
## Formal content hooks. Match state and choices remain owned by the kernel.
const Catalog = preload("res://src/data/hero_catalog.gd")
const Frame = preload("res://src/rules/skills/fairy_frame.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const ContractSkills = preload("res://src/data/contract_skill_pool.gd")
const SUPPLY := &"fairy_supply"
const REMOVED := &"fairy_removed"

static func has_skill(host: RefCounted, seat: int, skill_id: String) -> bool:
	var player: RefCounted = host.store.player(seat)
	return player != null and player.alive and player.hero_runtime.get("skills", []).has(skill_id)

static func setup(host: RefCounted) -> bool:
	var catalog := Catalog.new()
	if not catalog.load_default(): return false
	for seat in host.state.seat_id_list():
		var player: RefCounted = host.store.player(seat)
		var hero := catalog.find(String(player.hero_id))
		var contract_id: String = player.hero_runtime.get("contract_skill_id", "")
		if hero.is_empty() and contract_id == "": continue
		var skills: Array = []
		for skill in hero.get("skills", []): skills.append(skill.skill_id)
		player.hero_runtime = {"skills": skills, "bonus": []}
		if skills.has("longming"):
			player.hero_runtime = {"skills": ["longming"], "bonus": [], "daoxin": 10}
		if skills.has("xianling") or skills.has("fanghua"):
			var resource: Dictionary = hero.get("initial_resource", {})
			player.hero_runtime.merge({"energy": int(resource.get("value", 0)), "energy_max": int(resource.get("maximum", 0)), "xianling_level": 1})
		if skills.has("zunya"):
			player.hero_runtime.merge({"zunya_used": false, "zunya_round": 0})
		if skills.has("qizong"):
			player.hero_runtime = {"skills": skills, "longzu_used": false, "sanqi_disabled_round": -1, "shang_count": 0, "bonus": []}
		if skills.has("quanjian"):
			player.hero_runtime = {"skills": skills, "quanjian_used": false, "hunya_remaining": 0, "bonus": []}
		if skills.has("siming"):
			player.hero_runtime = {"skills": skills, "bonus": []}
		if skills.has("boqing_quanjian"):
			player.hero_runtime = {"skills": skills, "bonus": [], "boqing_slash_turn": -1, "boqing_slash_count": 0}
		if skills.has("mingjie"):
			player.hero_runtime = host.honglian.initial_runtime(skills)
		if skills.has("wuliang"):
			player.hero_runtime = {"skills": skills, "bonus": [], "jueji_used": false}
			if not host.qihai.add_hu(host, seat, host.qihai.population(host)): return false
		if skills.has("qibing"):
			player.hero_runtime = {"skills": skills, "bonus": [], "faction_ids": hero.faction_ids.duplicate(), "qibing_awakened": false, "wuxianfeng_used": false, "wuxianfeng_remaining": 0, "tiewan_turn": -1, "tiewan_borrowers": [], "yinren_slash_turn": -1}
			player.hero_runtime.skills = skills.filter(func(id): return id not in ["songyoufeng", "wuxianfeng"])
		if contract_id != "":
			var runtime: Dictionary = player.hero_runtime
			if hero.is_empty(): runtime = {"skills": [], "bonus": []}
			runtime["contract_skill_id"] = contract_id
			if contract_id != "duzun": runtime.skills.append(contract_id)
			match contract_id:
				"xianling", "fanghua":
					runtime.merge({"zunya_used": false, "zunya_round": 0})
					runtime["energy"] = 3
					runtime["energy_max"] = 5
					runtime["xianling_level"] = 1
				"zunya":
					runtime.merge({"zunya_used": false, "zunya_round": 0})
				"qizong", "longzu":
					runtime.merge({"longzu_used": false, "sanqi_disabled_round": -1, "shang_count": 0})
				"hunya", "quanjian":
					runtime.merge({"quanjian_used": false, "hunya_remaining": 0})
				"boqing_quanjian":
					runtime.merge({"boqing_slash_turn": -1, "boqing_slash_count": 0})
				"yinren":
					runtime["yinren_slash_turn"] = -1
				"mingjie", "mingjia", "chunqiu", "shilian":
					runtime.merge(host.honglian.initial_runtime([]))
			player.hero_runtime = runtime
			if contract_id == "huang" and not host.qihai.add_hu(host, seat, host.qihai.population(host)): return false
		var supply: Array = host.zones.cards_in(Zones.out_of_game(SUPPLY))
		for card_definition in hero.get("starting_cards", []):
			var definition := StringName(str(card_definition))
			var ids := supply.filter(func(id: int): return host.instance_definition_id(id) == definition)
			if ids.is_empty(): return false
			var destination: StringName = player.treasure_zone_id if host.catalog.definition(definition).card_class == Cards.CardClass.TREASURE else player.hand_zone_id
			var move: RefCounted = host.zones.move_cards(host.make_move_request(Zones.out_of_game(SUPPLY), destination, [int(ids[0])], &"fairy_starting_card", {"seat_id": seat}))
			if not move.ok: return false
	for seat in host.state.seat_id_list():
		var player: RefCounted = host.store.player(seat)
		if player.hero_runtime.get("contract_skill_id") == "siming" and not _equip_contract_tower(host, player):
			return false
	return true

static func _equip_contract_tower(host: RefCounted, player: RefCounted) -> bool:
	var supply := Zones.out_of_game(SUPPLY)
	var ids := cards_of(host, supply, &"jiantian_ta")
	return not ids.is_empty() and host.zones.move_cards(host.make_move_request(supply, player.treasure_zone_id, [ids[0]], &"fairy_starting_card", {"seat_id": player.seat_id})).ok

static func protected(host: RefCounted, target: int, source: int, effect_kind: String = "card") -> bool:
	var player: RefCounted = host.store.player(target)
	if player == null or not player.alive: return false
	# 清贵光环与尊雅均只防止其他来源的牌效和技能，自身效果正常生效。
	if effect_kind == "skill" and source == target: return false
	var round_number := int(host.state.story_runtime.get("round", 0))
	if source != target and has_skill(host, target, "zunya") and int(player.hero_runtime.get("zunya_round", 0)) == round_number and round_number > 0: return true
	return has_skill(host, target, "qinggui_guanghuan") and round_number == 1 and source != target

## 当前实际生效的仙命技保护（zunya / qinggui_guanghuan）；无保护时返回空字符串。
## 供 prevent() 记录防止来源，也供【命败】穿透时在伤害结算处给出明确战况。
static func protection_skill(host: RefCounted, target: int, source: int, effect_kind: String = "card") -> String:
	if not protected(host, target, source, effect_kind): return ""
	var round_number := int(host.state.story_runtime.get("round", 0))
	if has_skill(host, target, "zunya") and int(host.store.player(target).hero_runtime.get("zunya_round", 0)) == round_number and round_number > 0: return "zunya"
	return "qinggui_guanghuan"

static func prevent(host: RefCounted, target: int, source: int, effect_kind: String = "card", reason: String = "") -> bool:
	var protection := protection_skill(host, target, source, effect_kind)
	if protection == "": return false
	host.log_event(&"PHASE_ACTION", {"seat_id": target, "source_seat_id": source, "action": "fairy_effect_prevented", "effect_kind": effect_kind, "reason": reason, "protection_skill": protection, "round": int(host.state.story_runtime.get("round", 0))})
	return true

static func push(host: RefCounted, operation: String, source: int, targets: Array = [], extra: Dictionary = {}) -> RefCounted:
	var frame := Frame.new()
	frame.source_seat_id = source
	frame.target_seat_ids = targets.duplicate()
	frame.local = extra.duplicate(true)
	frame.local["operation"] = operation
	return host.push_frame(frame)

static func round_state(host: RefCounted) -> Dictionary:
	if not host.state.story_runtime.is_empty(): return host.state.story_runtime
	# Older vanilla saves have turn history but no round state. Reconstruct it
	# from actual turns, preserving dead seats and skipped turns in that history.
	var runtime := {"round": 0, "remaining": []}
	var order: Array = host.numbered_seat_ids()
	if order.is_empty(): return runtime
	for event in host.journal.events:
		if event.get("type", "") != "TURN_STARTED": continue
		var seat := int(event.get("seat_id", -1))
		if seat == int(order[0]):
			runtime.round += 1
			runtime.remaining = order.duplicate()
		runtime.remaining.erase(seat)
	return runtime

static func before_turn(host: RefCounted, turn_seat: int, ordinary: bool = true) -> void:
	var runtime: Dictionary = round_state(host)
	host.state.story_runtime = runtime
	var remaining: Array = runtime.get("remaining", [])
	remaining = remaining.filter(func(seat: int): return host.store.player(seat) != null and host.store.player(seat).alive)
	var new_round := ordinary and remaining.is_empty()
	if new_round:
		runtime["round"] = int(runtime.get("round", 0)) + 1
		remaining = host.state.alive_seat_id_list()
		host.log_event(&"PHASE_ACTION", {"action": "story_round_started", "round": runtime.round, "seat_id": turn_seat})
	if ordinary: remaining.erase(turn_seat)
	runtime["remaining"] = remaining
	if not active(host): return
	var operations: Array = []
	# Opening draw already ran before round one. Each later round has one supply draw.
	for seat in host.alive_ring_counter_clockwise(turn_seat):
		if new_round and int(runtime.round) > 1:
			operations.append({"operation": "round_gain", "source": seat, "target": seat})
	for seat in host.alive_ring_counter_clockwise(turn_seat):
		if new_round and has_skill(host, seat, "zunya") and not host.store.player(seat).hero_runtime.get("zunya_used", false):
			operations.append({"operation": "zunya", "source": seat, "target": seat})
	for seat in host.alive_ring_counter_clockwise(turn_seat):
		# Check possession when this operation executes, after any round-start gain.
		operations.append({"operation": "qi_offer", "source": seat, "target": turn_seat})
	if not operations.is_empty(): push(host, "boundary", turn_seat, [turn_seat], {"operations": operations})
	if new_round: host.honglian.round_start(host, int(runtime.round))

static func active(host: RefCounted) -> bool:
	for player in host.state.players.values():
		if not player.hero_runtime.is_empty(): return true
	return false

static func state_problem(host: RefCounted) -> String:
	var round_number := 0
	if not host.state.story_runtime.is_empty():
		var runtime: Dictionary = host.state.story_runtime
		if not runtime.get("round") is int or int(runtime.round) < 0 or not runtime.get("remaining") is Array: return "仙女篇轮次状态无效"
		if not runtime.get("longting_marks", []) is Array: return "龙庭标记记录无效"
		for mark in runtime.get("longting_marks", []):
			if not mark is Dictionary or not mark.get("turn") is int or not mark.get("seat") is int or not mark.get("id") is int: return "龙庭标记格式无效"
			if host.store.player(mark.seat) == null or host.store.card(mark.id) == null: return "龙庭标记对象无效"
		round_number = int(runtime.round)
		var seen := {}
		for seat in runtime.remaining:
			if not seat is int or host.store.player(seat) == null or seen.has(seat): return "仙女篇轮次席位无效"
			seen[seat] = true
	var catalog := Catalog.new()
	if not catalog.load_default(): return "原创武将目录无效"
	var tower_problem: String = host.jiantian.state_problem(host)
	if tower_problem != "": return tower_problem
	var seen_heroes := {}
	var contract: bool = Modes.is_contract_mode(host.state.mode_id)
	var contract_pool := ContractSkills.available(catalog) if contract else []
	for player in host.state.players.values():
		var wu_problem: String = host.wushuai.state_problem(host, player)
		if wu_problem != "": return wu_problem
		var fengjiuge_problem: String = host.fengjiuge.state_problem(host, player)
		if fengjiuge_problem != "": return fengjiuge_problem
		var honglian_problem: String = host.honglian.public_state_problem(host, player)
		if honglian_problem != "": return honglian_problem
		var runtime: Dictionary = player.hero_runtime
		var hero := catalog.find(String(player.hero_id))
		var contract_id: Variant = runtime.get("contract_skill_id", "")
		if contract:
			var offer := ContractSkills.offer(contract_pool, hero, host.rng.get_seed(), int(player.seat_id))
			if not contract_id is String or not offer.any(func(skill: Dictionary): return skill.skill_id == contract_id): return "契约技能状态无效"
		elif runtime.has("contract_skill_id"): return "此模式不使用契约技能"
		if String(player.hero_id) != "qihai_laozu" and contract_id != "huang" and host.qihai.hu_count(host, int(player.seat_id)) > 0: return "角色缺少持有乎的技能"
		if not hero.is_empty():
			if seen_heroes.has(player.hero_id): return "同一原创武将重复入席"
			seen_heroes[player.hero_id] = true
		if not hero.is_empty() or contract or runtime.has("rumeng_skill"):
			var skills: Array = []
			for skill in hero.get("skills", []): skills.append(skill.skill_id)
			var native_skills := skills.duplicate()
			if player.hero_id == &"wushuai": skills = ["longming"]
			if contract: skills.append(contract_id)
			if round_number < 10: skills.erase("duzun")
			if skills.has("qibing") and not runtime.get("qibing_awakened", false): skills = skills.filter(func(id): return id not in ["songyoufeng", "wuxianfeng"])
			if not runtime.get("huiwu_awakened", false): skills.erase("huiwu")
			if skills.has("shilian"):
				if runtime.get("shilian_awakened", false):
					skills.erase("shilian")
					if not skills.has("zhouli"): skills.append("zhouli")
					if not skills.has("guangyin"): skills.append("guangyin")
				else:
					skills.erase("zhouli")
					skills.erase("guangyin")
			if int(runtime.get("mingge_level", 0)) == 3:
				skills.erase("feng_mingjia")
				skills.erase("hudao")
			skills = host.wushuai.expected_skills(player, skills)
			var current: Variant = runtime.get("skills")
			if contract:
				if not current is Array or current.size() != skills.size() or not skills.all(func(id): return current.count(id) == 1): return "原创武将技能状态无效"
			elif current != skills: return "原创武将技能状态无效"
			if native_skills.has("mingjie") or contract_id in ["mingjie", "mingjia", "chunqiu", "shilian"]:
				var problem: String = host.honglian.state_problem(host, player)
				if problem != "": return problem
			if skills.has("qizong") or skills.has("longzu"):
				var problem: String = host.longgong.state_problem(host, player)
				if problem != "": return problem
			if skills.has("quanjian") or skills.has("hunya"):
				var problem: String = host.qinbaisheng.state_problem(player)
				if problem != "": return problem
			if skills.has("qibing"):
				var problem: String = host.wuyong.state_problem(host, player)
				if problem != "": return problem
			if skills.has("boqing_quanjian"):
				var problem: String = host.boqing.state_problem(player)
				if problem != "": return problem
			if native_skills.has("wuliang"):
				var problem: String = host.qihai.state_problem(player)
				if problem != "": return problem
			if contract_id == "yinren" and not runtime.get("yinren_slash_turn") is int: return "隐忍回合状态无效"
			if skills.has("xianling") or skills.has("fanghua"):
				if not runtime.get("energy") is int or not runtime.get("energy_max") is int or not runtime.get("xianling_level") is int: return "原创武将资源状态无效"
				var maximum: int = int(hero.get("initial_resource", {}).get("maximum", 5))
				if int(runtime.energy_max) != maximum or int(runtime.energy) < 0 or int(runtime.energy) > maximum or int(runtime.xianling_level) not in [1, 2]: return "仙气或仙灵等级无效"
				if host.store.card(10006) == null: return "原创武将缺少场外牌内容"
			if skills.has("zunya"):
				if not runtime.get("zunya_used") is bool or not runtime.get("zunya_round") is int or int(runtime.zunya_round) < 0 or int(runtime.zunya_round) > round_number: return "尊雅状态无效"
				if int(runtime.zunya_round) > 0 and not runtime.zunya_used: return "尊雅使用次数与保护轮次冲突"
		elif runtime.has("skills") or runtime.has("energy"): return "非原创武将含伪造的原创技能状态"
		if not runtime.is_empty():
			if not runtime.get("bonus") is Array: return "仙灵奖励队列无效"
			for entry in runtime.bonus:
				if not entry is Dictionary or not entry.get("source") is int or not entry.get("count") is int or int(entry.count) <= 0 or host.store.player(int(entry.source)) == null: return "仙灵奖励条目无效"
	return ""

static func play_actions(host: RefCounted, seat: int) -> Array:
	var result: Array = []
	if not has_skill(host, seat, "xianling"): return result
	var player: RefCounted = host.store.player(seat)
	var grade := "二级" if int(player.hero_runtime.get("xianling_level", 1)) >= 2 else "一级"
	for cost in range(1, 4):
		if int(player.hero_runtime.energy) < cost: continue
		var name: String = ["", "无中生有", "桃园结义", "五谷丰登"][cost]
		result.append({"name": "xianling_%d" % cost, "label": grade + "仙灵 · " + name, "skill_id": "xianling", "skill_label": "%s · %d仙气\n%s仙灵" % [name, cost, grade], "targets": [], "card_id": -1})
	return result

static func action_problem(host: RefCounted, seat: int, decision: Dictionary) -> String:
	if not Array(decision.get("targets", [])).is_empty() or int(decision.get("card_id", -1)) != -1: return "仙灵不提交实体牌或自选目标"
	if not Array(decision.get("card_ids", [])).is_empty(): return "仙灵不消耗实体牌"
	for action in play_actions(host, seat):
		if action.name == decision.get("action_kind", ""): return ""
	return "仙灵不可用或仙气不足"

static func note_bonus(host: RefCounted, target: int, source: int, count: int) -> void:
	if count <= 0: return
	var player: RefCounted = host.store.player(source)
	if player == null or not player.alive: return
	if player.hero_runtime.is_empty(): player.hero_runtime = {"bonus": []}
	player.hero_runtime["bonus"].append({"source": source, "beneficiary": target, "count": count})

static func cards_of(host: RefCounted, zone: StringName, definition: StringName) -> Array:
	return host.zones.cards_in(zone).filter(func(id: int): return host.instance_definition_id(id) == definition)

static func move_to_hand(host: RefCounted, seat: int, ids: Array, reason: StringName) -> bool:
	if ids.is_empty(): return true
	var player: RefCounted = host.store.player(seat)
	var groups: Dictionary = host.zones.group_by_source_zone(ids)
	var keys: Array = groups.keys()
	keys.sort_custom(func(a, b): return String(a) < String(b))
	for zone in keys:
		var request: RefCounted = host.make_move_request(zone, player.hand_zone_id, groups[zone], reason, {"seat_id": seat})
		# Gained private deck faces must never be inferred from the public log.
		request.masked_public_projection = zone == Zones.MAIN_DECK or zone == Zones.out_of_game(SUPPLY)
		if not host.zones.move_cards(request).ok: return false
	return true

static func before_move(host: RefCounted, request: RefCounted) -> Array:
	if host.honglian.forced_move(host, request): return request.card_ids.duplicate()
	var remaining: Array = request.card_ids.duplicate()
	var source: RefCounted = host.store.zone(request.source_zone_id)
	if source == null or source.owner_seat_id < 1 or request.target_zone_id == source.zone_id: return remaining
	var seat := int(source.owner_seat_id)
	var player: RefCounted = host.store.player(seat)
	if player == null or not player.alive or source.zone_id != player.treasure_zone_id: return remaining
	for id in request.card_ids:
		if host.instance_definition_id(int(id)) != &"liuli_baiyuji": continue
		if protected(host, seat, seat, "card"): continue
		var sacrifice := cards_of(host, Zones.DISCARD_PILE, &"jinghun_xianqi")
		if sacrifice.is_empty(): continue
		var chosen: int = host.pick_random_card(sacrifice)
		var removed: RefCounted = host.zones.move_cards(host.make_move_request(Zones.DISCARD_PILE, Zones.out_of_game(REMOVED), [chosen], &"liuli_prevent_loss", {"seat_id": seat}))
		if removed.ok:
			remaining.erase(id)
			host.log_event(&"PHASE_ACTION", {"seat_id": seat, "action": "liuli_loss_prevented", "card_id": int(id), "removed_card_id": chosen})
	return remaining

static func after_move(host: RefCounted, request: RefCounted, ids: Array) -> void:
	if ids.is_empty() or host.is_finished_session(): return
	var target: RefCounted = host.store.zone(request.target_zone_id)
	if target == null or target.owner_seat_id < 1: return
	var seat := int(target.owner_seat_id)
	var player: RefCounted = host.store.player(seat)
	if player == null or not player.alive or target.zone_id != player.judgment_zone_id: return
	if cards_of(host, player.treasure_zone_id, &"liuli_baiyuji").is_empty(): return
	if cards_of(host, Zones.DISCARD_PILE, &"jinghun_xianqi").is_empty(): return
	if prevent(host, seat, seat, "card", "liuli_judgment_gain"): return
	push(host, "liuli_gain", seat, [seat], {"count": ids.size()})
