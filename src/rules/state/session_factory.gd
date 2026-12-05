## F2 会话工厂：建立模式、身份分配、体力与起始手牌，并装配规则内核。
##
## 依据：A v1.6 2.2（身份配置、主公身份明置、主公体力上限加 1）、2.2a（阵营由身份映射）、
##       5.2.3 开局流程（身份洗混后每人 1 张；主公先选将；各摸 4 张起始手牌；主公开始行动）、
##       B v1.0 第 5 章 create_session / create_test_session、第 9 章（测试占位角色只经测试入口、
##       测试标识写入会话；正式入口拒绝测试配置）、第 11 章 F2。
##
## 边界说明：
## - F2 不实施选将（正式武将池由需求方提供，GAP-008 的测试占位角色只用于专用测试入口）。
##   因此本工厂只装配「身份 + 体力 + 起始手牌」，不伪造武将记录；未提供测试占位数据时
##   hero_id 保持为空，体力使用模式配置的通用取值。
## - 随机性：身份洗混使用会话统一随机源（A 7.3 DT-01/DT-02），同种子必然可复现。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ModeRepositoryScript = preload("res://src/data/mode_repository.gd")
const ContractSkills = preload("res://src/data/contract_skill_pool.gd")
const ClassicVictoryScript = preload("res://src/rules/victory/classic_identity_victory.gd")
const Team2v2VictoryScript = preload("res://src/rules/victory/team_2v2_victory.gd")
const LandlordVictoryScript = preload("res://src/rules/victory/landlord_victory.gd")
const SessionKernelScript = preload("res://src/rules/state/session_kernel.gd")
const BootstrapResultScript = preload("res://src/rules/state/session_bootstrap_result.gd")
const DecisionResultScript = preload("res://src/rules/settlement/decision_result.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

## 正式内容下的通用体力上限取值（A v1.6 5.2：主公体力上限为武主体力上限加 1；
## 武将内容未提供时不伪造武将，使用 B v1.0 第 9 章允许的通用测试值 4）。
const DEFAULT_HERO_MAX_HEALTH := 4
## 正式选将未实施时的武将占位标签（不进入正式武将池，也不冒充需求方原创武将）。
const HERO_PLACEHOLDER := &""


## 装配会话。返回 BootstrapResult。
## p_options 支持的键：
##   mode_id: StringName                 —— 使用的模式（默认 classic_identity_5）
##   test_heroes: Array                  —— 测试占位角色：[{"seat_id": int, "label": String,
##                                           "hero_id": StringName, "max_health": int}]
##   identity_of_seat: Dictionary        —— 显式指定席位身份（测试用；缺省时不随机）
##   lord_seat_id: int                   —— 显式指定主公席位
##   hand_fill: Array                    —— 开局额外放入指定席位手牌的实体牌 ID 列表
##   starting_hand_size: int             —— 覆盖起始手牌数
##   deal_starting_hands: bool           —— 是否执行开局摸牌（默认 true）
##   contract_skills: Dictionary        —— 契约场每个席位选择的技能 ID
static func bootstrap(
	state: RefCounted,
	store: RefCounted,
	zones: RefCounted,
	catalog: RefCounted,
	rng: RefCounted,
	journal: RefCounted,
	options: Dictionary = {}
) -> RefCounted:
	var result: RefCounted = BootstrapResultScript.new()
	var mode_id: StringName = options.get("mode_id", &"classic_identity_5")
	var mode: RefCounted = ModeRepositoryScript.by_id(mode_id)
	if mode == null:
		result.fail("未知模式 ID：%s" % String(mode_id))
		return result
	var player_count: int = state.players.size()
	if not mode.supports_player_count(player_count):
		result.fail("模式 %s 不支持 %d 人局（允许 %d..%d）" % [
			String(mode_id), player_count, mode.min_players, mode.max_players,
		])
		return result
	result.mode_id = mode_id
	state.mode_id = mode_id

	# ---- 开局置景参数只允许专用测试入口使用（B 第 9 章 / GAP-008）----
	# 这些参数会绕过身份洗混与正常开局，若允许正式入口传入，等于用正式会话冒充测试置景。
	if not state.is_test_session:
		for forbidden in ["identity_of_seat", "hand_fill", "hand_fill_seat_id", "deal_starting_hands"]:
			if options.has(forbidden):
				result.fail(
					"正式入口拒绝测试置景参数「%s」（GAP-008 / B 第 9 章：测试边界只经专用测试入口）"
					% forbidden
				)
				return result

	# ---- 身份分配（A 2.2 开局流程第 1、2 条）----
	var assignment := _assign_identities(state, store, rng, mode, options)
	if not assignment.ok:
		result.fail(assignment.message)
		return result
	result.lord_seat_id = assignment.lord_seat_id
	result.identity_of_seat = assignment.identity_of_seat

	# ---- 测试占位角色（GAP-008；只经测试入口）----
	var test_heroes_by_seat := {}
	if not state.is_test_session and options.has("test_heroes"):
		# GAP-008 / B 第 9 章：测试占位角色只经专用测试入口，正式入口必须拒绝。
		result.fail("正式入口拒绝测试占位角色配置（GAP-008 / B 第 9 章）")
		return result
	if state.is_test_session:
		var rows: Variant = options.get("test_heroes", [])
		if rows is Array:
			for row in rows:
				if row is Dictionary:
					var row_dict: Dictionary = row
					test_heroes_by_seat[int(row_dict.get("seat_id", -1))] = row_dict

	# ---- 体力（A 2.2 关键设定：主公体力上限加 1）----
	var original_catalog: RefCounted = load("res://src/data/hero_catalog.gd").new()
	if not original_catalog.load_default():
		result.fail("原创武将目录无效")
		return result
	var contract := ModeRepositoryScript.is_contract_mode(mode_id)
	var skill_choices: Variant = options.get("contract_skills", {})
	if not skill_choices is Dictionary or skill_choices.size() != (player_count if contract else 0):
		result.fail("契约技能配置与模式或席位数不符")
		return result
	var contract_pool := ContractSkills.available(original_catalog) if contract else []
	for row in options.get("original_heroes", []):
		var hero: Dictionary = original_catalog.find(str(row.get("hero_id", "")))
		var seat := int(row.get("seat_id", -1))
		if hero.is_empty() or not hero.playable or store.player(seat) == null or test_heroes_by_seat.has(seat):
			result.fail("原创武将配置无效或尚未开放")
			return result
		test_heroes_by_seat[seat] = hero
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		var row: Dictionary = test_heroes_by_seat.get(int(seat_id), {})
		var base_health: int = int(row.get("max_health", DEFAULT_HERO_MAX_HEALTH))
		if row.has("hero_id"):
			player.hero_id = StringName(str(row["hero_id"]))
		elif player.hero_id == &"":
			player.hero_id = HERO_PLACEHOLDER
		if row.has("label"):
			player.label = StringName(str(row["label"]))
		if row.has("faction_id"):
			player.faction_id = StringName(str(row["faction_id"]))
		if row.has("gender"):
			player.gender = int(row["gender"])
		if contract:
			var id: Variant = skill_choices.get(int(seat_id))
			var offer := ContractSkills.offer(contract_pool, original_catalog.find(String(player.hero_id)), rng.get_seed(), int(seat_id))
			if not id is String or not offer.any(func(skill: Dictionary): return skill.skill_id == id):
				result.fail("席位 %d 的契约技能不在候选中" % int(seat_id))
				return result
			player.hero_runtime["contract_skill_id"] = id
		if player.is_lord:
			base_health += int(mode.lord_max_health_bonus)
		player.setup_health(base_health)
		result.max_health_of_seat[int(seat_id)] = base_health

	# ---- 起始手牌（A 5.2.3 第 4 条：各摸 4 张起始手牌）----
	var hand_size: int = int(options.get("starting_hand_size", mode.starting_hand_size))
	result.starting_hand_size = hand_size
	var deal: bool = bool(options.get("deal_starting_hands", true))
	if deal:
		for seat_id in state.seat_id_list():
			zones.draw_cards(int(seat_id), hand_size, &"starting_hand")

	# ---- 测试用的显式手牌补充（专用测试入口；不产生移动事件，属开局装配）----
	var hand_fill: Variant = options.get("hand_fill", [])
	if hand_fill is Array:
		var fill_ids: Array = []
		for card_id in hand_fill:
			fill_ids.append(int(card_id))
		fill_ids.sort()
		if not fill_ids.is_empty():
			var seat_id := int(options.get("hand_fill_seat_id", assignment.lord_seat_id))
			var player: RefCounted = store.player(seat_id)
			if player == null:
				result.fail("hand_fill 的目标席位不存在：%d" % seat_id)
				return result
			var movable: Array = []
			for card_id in fill_ids:
				var instance: RefCounted = store.card(card_id)
				if instance == null:
					continue
				if instance.current_zone_id == ZoneIds.MAIN_DECK:
					movable.append(card_id)
			if not movable.is_empty():
				var move: RefCounted = zones.move_cards(zones.make_request(
					ZoneIds.MAIN_DECK, player.hand_zone_id, movable, &"setup_hand_fill", false
				))
				if not move.ok:
					result.fail("hand_fill 失败：%s" % move.message)
					return result

	# ---- 规则内核与模式 ----
	var strategy: RefCounted = create_victory_strategy(mode.victory_strategy_id)
	strategy.setup(mode)
	var kernel: RefCounted = SessionKernelScript.new(
		state, store, zones, catalog, rng, journal, mode, strategy
	)
	if mode.lord_identity_id == &"":
		kernel.starting_seat_id = int(options.get("starting_seat_id", 1))
	result.kernel = kernel
	if not kernel.fairy.setup(kernel):
		result.fail("原创武将初始状态装配失败")
		return result
	result.ok = true
	journal.append(EventJournalScript.EVENT_SESSION_STARTED, {
		"mode_id": String(mode_id),
		"player_count": player_count,
		"lord_seat_id": result.lord_seat_id,
		"is_test_session": state.is_test_session,
		"strategy_id": String(strategy.strategy_id),
		"kernel_ready": kernel != null,
	})
	kernel.fengjiuge.setup(kernel)
	return result


## 建立一个答复校验结果对象（供会话在未开局时返回明确的拒绝；B 第 5 章 submit_decision）。
static func make_decision_result() -> RefCounted:
	return DecisionResultScript.new()


## 构造可插拔胜负策略。
static func create_victory_strategy(strategy_id: StringName) -> RefCounted:
	match strategy_id:
		&"team_2v2", &"team_battle":
			return Team2v2VictoryScript.new()
		&"landlord":
			return LandlordVictoryScript.new()
		_:
			return ClassicVictoryScript.new()


## 身份分配：
## - 经典身份局：按模式配置的身份组成，用会话统一随机源洗混后发给各席位。
## - 2v2 对抗模式：不分身份，队伍一占 1 号位与 4 号位，队伍二占 2 号位与 3 号位，全员明置。
static func _assign_identities(
	state: RefCounted,
	store: RefCounted,
	rng: RefCounted,
	mode: RefCounted,
	options: Dictionary
) -> RefCounted:
	var result: RefCounted = BootstrapResultScript.new()
	var seats: Array = state.seat_id_list()
	var explicit: Variant = options.get("identity_of_seat", null)
	var pool: Array = []
	if explicit is Dictionary and not (explicit as Dictionary).is_empty():
		var map: Dictionary = explicit
		for seat_id in seats:
			if not map.has(int(seat_id)):
				result.fail("显式身份配置缺少席位 %d" % int(seat_id))
				return result
			pool.append(StringName(str(map[int(seat_id)])))
		if pool.size() != seats.size():
			result.fail("身份数量 %d 与席位数量 %d 不一致" % [pool.size(), seats.size()])
			return result
		var lord_seat_id := -1
		for index in range(seats.size()):
			var seat_id := int(seats[index])
			var identity_id: StringName = StringName(str(pool[index]))
			var player: RefCounted = store.player(seat_id)
			if player == null:
				result.fail("席位 %d 不存在" % seat_id)
				return result
			player.identity_id = identity_id
			player.camp_id = mode.camp_of_identity(identity_id)
			if player.camp_id == &"":
				result.fail("身份 %s 在模式 %s 中没有阵营映射" % [
					String(identity_id), String(mode.mode_id),
				])
				return result
			player.is_lord = mode.is_lord_identity(identity_id)
			if player.is_lord:
				player.identity_reveal = F2Enums.IdentityReveal.PUBLIC
				lord_seat_id = seat_id
			else:
				player.identity_reveal = F2Enums.IdentityReveal.PUBLIC if mode.is_public_identity(identity_id) else F2Enums.IdentityReveal.HIDDEN
			result.identity_of_seat[seat_id] = identity_id
		if options.has("lord_seat_id"):
			lord_seat_id = int(options["lord_seat_id"])
		if mode.lord_identity_id != &"" and lord_seat_id < 0:
			result.fail("身份分配未产生主公位（模式 %s）" % String(mode.mode_id))
			return result
		result.lord_seat_id = lord_seat_id
		result.ok = true
		return result

	# 无显式身份且无主公时（2v2 对抗模式）：1/4号位为队伍一，2/3号位为队伍二
	if mode.lord_identity_id == &"":
		var first_seat := int(options.get("starting_seat_id", 1))
		var order := _seat_ring_for_seats(seats, first_seat)
		if order.size() != 4:
			result.fail("2v2 模式需恰好 4 个席位，实际：%d" % order.size())
			return result
		var seat_team_map := {
			int(order[0]): ModeRepositoryScript.IDENTITY_TEAM_A,
			int(order[1]): ModeRepositoryScript.IDENTITY_TEAM_B,
			int(order[2]): ModeRepositoryScript.IDENTITY_TEAM_B,
			int(order[3]): ModeRepositoryScript.IDENTITY_TEAM_A,
		}
		for seat_id in seats:
			var sid := int(seat_id)
			var identity_id: StringName = seat_team_map.get(sid, &"")
			var player: RefCounted = store.player(sid)
			if player == null:
				result.fail("席位 %d 不存在" % sid)
				return result
			player.identity_id = identity_id
			player.camp_id = mode.camp_of_identity(identity_id)
			player.is_lord = false
			player.identity_reveal = F2Enums.IdentityReveal.PUBLIC
			result.identity_of_seat[sid] = identity_id
		result.lord_seat_id = -1
		result.ok = true
		return result

	# 由模式身份组成装配。有固定首席时，将对应身份留给该席位。
	var counts: Dictionary = mode.identity_count(seats.size())
	var keys: Array = counts.keys()
	keys.sort()
	for identity_id in keys:
		for _index in range(int(counts[identity_id])):
			pool.append(StringName(str(identity_id)))
	if pool.size() != seats.size():
		result.fail("身份数量 %d 与席位数量 %d 不一致" % [pool.size(), seats.size()])
		return result
	var fixed_seat := int(mode.fixed_lord_seat_id)
	if fixed_seat > 0:
		if not seats.has(fixed_seat) or not pool.has(mode.lord_identity_id):
			result.fail("固定首席身份与席位配置不符")
			return result
		pool.erase(mode.lord_identity_id)
		pool.insert(seats.find(fixed_seat), mode.lord_identity_id)
	else:
		pool = rng.shuffled(pool)
	var lord_seat_id := -1
	for index in range(seats.size()):
		var seat_id := int(seats[index])
		var identity_id: StringName = StringName(str(pool[index]))
		var player: RefCounted = store.player(seat_id)
		if player == null:
			result.fail("席位 %d 不存在" % seat_id)
			return result
		player.identity_id = identity_id
		player.camp_id = mode.camp_of_identity(identity_id)
		if player.camp_id == &"":
			result.fail("身份 %s 在模式 %s 中没有阵营映射" % [
				String(identity_id), String(mode.mode_id),
			])
			return result
		player.is_lord = mode.is_lord_identity(identity_id)
		if player.is_lord:
			player.identity_reveal = F2Enums.IdentityReveal.PUBLIC
			lord_seat_id = seat_id
		else:
			player.identity_reveal = F2Enums.IdentityReveal.PUBLIC if mode.is_public_identity(identity_id) else F2Enums.IdentityReveal.HIDDEN
		result.identity_of_seat[seat_id] = identity_id
	if fixed_seat <= 0 and options.has("lord_seat_id"):
		lord_seat_id = int(options["lord_seat_id"])
	if lord_seat_id < 0:
		result.fail("身份分配未产生主公位（模式 %s）" % String(mode.mode_id))
		return result
	result.lord_seat_id = lord_seat_id
	result.ok = true
	return result


## 静态计算逆时针席位环。
static func _seat_ring_for_seats(seats: Array, from_seat_id: int) -> Array:
	var values: Array = []
	for seat in seats:
		values.append(int(seat))
	values.sort()
	if not values.has(from_seat_id):
		return values
	var size := values.size()
	var start_index := values.find(from_seat_id)
	var ring: Array = []
	for offset in range(size):
		ring.append(int(values[(start_index - offset + size * size) % size]))
	return ring
