## F1 会话装配：把状态、区域服务、随机服务与事件日志组装成一个可运行的会话。
##
## 依据：B v1.0 第 2 章（测试运行器或应用启动脚本可以是外层 Godot 启动入口）、
##       第 3 章模块职责（StateStore / ZoneService / RngService / Journal）、
##       第 5 章 create_session 与 create_test_session、第 9 章测试入口边界。
##
## 说明：B 未把「会话装配」单列为模块，此处只做最小装配，不含 AI、输入路由与控制器
##       （属 F4 的 SessionRunner）。F1 的装配职责就是建区域、登记实体牌、
##       初始化随机源并执行内容校验；装配失败时必须拒绝开局。
extends RefCounted

const VersionDeclaration = preload("res://src/version_declaration.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ContentLoaderScript = preload("res://src/data/content_loader.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const ValidationReportScript = preload("res://src/data/validation_report.gd")
const GameStateScript = preload("res://src/rules/state/game_state.gd")
const StateStoreScript = preload("res://src/rules/state/state_store.gd")
const ZoneServiceScript = preload("res://src/rules/zones/zone_service.gd")
const RngServiceScript = preload("res://src/rules/randomness/rng_service.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

## F1 默认席位数量。F1 只建立角色区域，不解释人数与身份配置（属 F2 的模式配置）。
const DEFAULT_SEAT_COUNT := 4
## 测试宝物数据的场外牌堆来源标识（A v1.6 3.6.1：宝物牌的典型来源是场外牌堆）。
const TEST_OUT_OF_GAME_SOURCE := &"f1_test_treasure_source"

## 权威状态。
var state: RefCounted
## 状态仓（唯一写入者）。
var store: RefCounted
## 区域服务（统一移动、重洗、摸牌）。
var zones: RefCounted
## 随机服务（会话唯一随机源）。
var rng: RefCounted
## 事件日志。
var journal: RefCounted
## 是否装配成功。
var ready: bool = false
## 装配失败原因。
var setup_error: String = ""
## 内容校验报告。
var content_report: RefCounted = null
## 实际使用的实体牌。
var deck_instances: Array = []
## 实际使用的测试牌。
var test_instances: Array = []
## 本次会话使用的内容清单。
var catalog: RefCounted = null
## 使用的席位数量。
var seat_count: int = 0


## 正式入口：加载正式内容并建立会话；含测试定义或校验失败时拒绝开局。
func create_default_session(seed_value: int, p_seat_count: int = DEFAULT_SEAT_COUNT) -> bool:
	var errors: Array = []
	var content := ContentLoaderScript.load_f1_content(false, errors)
	if not errors.is_empty():
		ready = false
		setup_error = "内容加载失败：%s" % "；".join(PackedStringArray(errors))
		return false
	return create_session(
		content["catalog"], content["deck_instances"], content["expectation"],
		seed_value, p_seat_count
	)


## 测试入口：额外加载显式标记的测试宝物数据，并在会话上写明测试标识。
func create_default_test_session(seed_value: int, p_seat_count: int = DEFAULT_SEAT_COUNT) -> bool:
	var errors: Array = []
	var content := ContentLoaderScript.load_f1_content(true, errors)
	if not errors.is_empty():
		ready = false
		setup_error = "内容加载失败：%s" % "；".join(PackedStringArray(errors))
		return false
	return create_test_session(
		content["catalog"], content["deck_instances"], content["test_instances"],
		content["expectation"], seed_value, p_seat_count
	)


## 正式内容入口（B 第 5 章 create_session）。
## 拒绝测试内容；牌表校验失败则拒绝正常开局。
func create_session(
	catalog: RefCounted,
	p_deck_instances: Array,
	expectation: Dictionary,
	seed_value: int,
	p_seat_count: int = DEFAULT_SEAT_COUNT
) -> bool:
	if catalog.contains_test_definitions():
		setup_error = "正式入口拒绝测试内容：%s" % ", ".join(
			PackedStringArray(catalog.test_definition_ids())
		)
		ready = false
		return false
	return _build(catalog, p_deck_instances, [], expectation, seed_value, p_seat_count, false)


## 专用测试内容入口（B 第 5 章 create_test_session）。
## 允许显式标记的测试数据，但不放宽牌表数量、唯一 ID、区域类型与移动校验。
func create_test_session(
	catalog: RefCounted,
	p_deck_instances: Array,
	p_test_instances: Array,
	expectation: Dictionary,
	seed_value: int,
	p_seat_count: int = DEFAULT_SEAT_COUNT
) -> bool:
	return _build(
		catalog, p_deck_instances, p_test_instances, expectation,
		seed_value, p_seat_count, true
	)


## 装配主体。
## 注意：参数一律使用 p_ 前缀，避免遮蔽同名成员（成员 catalog 曾因 `catalog = catalog`
## 的自赋值而始终为 null，见 F1 实施记录「评审修复」）。
func _build(
	p_catalog: RefCounted,
	p_deck_instances: Array,
	p_test_instances: Array,
	expectation: Dictionary,
	seed_value: int,
	p_seat_count: int,
	is_test_session: bool
) -> bool:
	ready = false
	setup_error = ""
	catalog = p_catalog
	if p_seat_count < 1:
		setup_error = "席位数量必须大于 0：%d" % p_seat_count
		return false

	# ---- 内容校验：任何一项不通过都拒绝开局（A 3.8 / B 9）----
	var combined: RefCounted = ValidationReportScript.new()
	combined.title = "F1 内容校验"
	combined.spec_reference = "%s / %s / %s / %s" % [
		VersionDeclaration.RULESET_VERSION,
		VersionDeclaration.ARCHITECTURE_VERSION,
		VersionDeclaration.SPEC_GAP_VERSION,
		VersionDeclaration.ARCHITECTURE_AUDIT,
	]
	var definition_report := ContentValidatorScript.validate_definitions(p_catalog)
	combined.checks.append_array(definition_report.checks)
	var deck_report := ContentValidatorScript.validate_base_deck(p_catalog, p_deck_instances, expectation)
	combined.checks.append_array(deck_report.checks)
	if not p_test_instances.is_empty():
		var treasure_report := ContentValidatorScript.validate_test_treasures(p_catalog, p_test_instances)
		combined.checks.append_array(treasure_report.checks)
	content_report = combined
	if not combined.passed():
		setup_error = "内容校验失败：%s" % "；".join(combined.failure_summary())
		return false

	# ---- 建立权威状态 ----
	state = GameStateScript.new()
	state.session_id = StringName("f1_session_seed_%d" % seed_value)
	state.is_test_session = is_test_session
	store = StateStoreScript.new(state)
	store.create_fixed_zones()
	seat_count = p_seat_count
	for index in range(p_seat_count):
		var seat_id := index + 1
		if store.create_player(seat_id, StringName("测试席位%d" % seat_id)) == null:
			setup_error = "建立席位失败：%d" % seat_id
			return false

	rng = RngServiceScript.new()
	rng.initialize(seed_value)
	journal = EventJournalScript.new()
	zones = ZoneServiceScript.new(store, catalog, rng, journal)

	# ---- 登记实体牌：基础 160 张开局全部在主牌堆（A 3.0.2 第 1 条）----
	for instance in p_deck_instances:
		if not store.register_card(instance):
			setup_error = "实体牌登记失败（ID 重复或为空）：%d" % instance.instance_id
			return false
	for instance in p_test_instances:
		if not store.register_card(instance):
			setup_error = "测试实体牌登记失败（ID 重复或为空）：%d" % instance.instance_id
			return false
	if not store.place_initial_cards(p_deck_instances, ZoneIds.MAIN_DECK):
		setup_error = "基础牌库初始放置失败"
		return false

	# ---- 开局洗牌：主牌堆「洗混后使用」（A 2.1 游戏组成、A 3.0.2 第 6 条），
	#      必须使用统一随机源（A 3.0.4 DK-03），并按 DK-04 写入日志。----
	var main_deck: RefCounted = store.zone(ZoneIds.MAIN_DECK)
	var shuffled_deck: Array[int] = rng.shuffled_ints(main_deck.card_ids_copy())
	main_deck.card_ids.assign(shuffled_deck)
	journal.append(EventJournalScript.EVENT_SHUFFLE, {
		"discard_before": 0,
		"deck_after": main_deck.size(),
		"moved": shuffled_deck.size(),
		"skipped": false,
		"reason": "opening_shuffle",
	})

	if not p_test_instances.is_empty():
		# 宝物牌的典型来源是场外牌堆（A v1.6 3.6.1）：测试宝物先独立成区，不混入基础牌堆。
		if store.create_out_of_game_zone(TEST_OUT_OF_GAME_SOURCE) == null:
			setup_error = "建立测试场外牌堆失败"
			return false
		if not store.place_initial_cards(p_test_instances, ZoneIds.out_of_game(TEST_OUT_OF_GAME_SOURCE)):
			setup_error = "测试宝物初始放置失败"
			return false

	deck_instances = p_deck_instances
	test_instances = p_test_instances
	state.revision = 1
	journal.append(EventJournalScript.EVENT_SESSION_CREATED, {
		"session_id": String(state.session_id),
		"is_test_session": is_test_session,
		"seat_count": p_seat_count,
		"deck_size": p_deck_instances.size(),
		"test_card_count": p_test_instances.size(),
		"seed": seed_value,
		"content_version": String(state.content_version),
	})
	ready = true
	return true


## 会话标识。
func is_ready() -> bool:
	return ready


## 状态签名：用于确定性比对（DT-04）。
## 只使用有序区域列表、实体牌记录、随机状态与日志；不含任何时间或对象地址。
func state_signature() -> String:
	var parts := PackedStringArray()
	parts.append("session=%s" % String(state.session_id))
	parts.append("is_test_session=%s" % str(state.is_test_session))
	parts.append("content_version=%s" % String(state.content_version))
	parts.append("revision=%d" % int(state.revision))
	parts.append("rng_seed=%d" % int(rng.get_seed()))
	parts.append("rng_state=%d" % int(rng.get_state()))
	parts.append("rng_calls=%d" % int(rng.get_call_count()))
	for zone_id in state.zone_id_list():
		var zone: RefCounted = state.zone(StringName(str(zone_id)))
		if zone == null:
			continue
		var ids := PackedStringArray()
		for card_id in zone.card_ids:
			ids.append(str(card_id))
		parts.append("zone %s kind=%d size=%d [%s]" % [
			String(zone_id), int(zone.kind), zone.size(), ",".join(ids),
		])
	for card_id in state.card_id_list():
		var instance: RefCounted = state.card(int(card_id))
		if instance == null:
			continue
		parts.append("card %d def=%s suit=%d rank=%d zone=%s" % [
			int(instance.instance_id), String(instance.definition_id),
			int(instance.suit), int(instance.rank), String(instance.current_zone_id),
		])
	for line in journal.to_lines():
		parts.append("log %s" % line)
	return "\n".join(parts)


## 会话摘要（供报告使用）。
func summary() -> Dictionary:
	var result := {
		"ready": ready,
		"setup_error": setup_error,
		"seat_count": seat_count,
		"total_cards": state.cards.size() if state != null else 0,
		"total_cards_in_zones": zones.total_cards_in_zones() if zones != null else 0,
		"zone_count": state.zones.size() if state != null else 0,
		"revision": int(state.revision) if state != null else 0,
		"rng_seed": int(rng.get_seed()) if rng != null else 0,
		"rng_state": int(rng.get_state()) if rng != null else 0,
		"journal_events": journal.size() if journal != null else 0,
	}
	if state != null:
		result["is_test_session"] = state.is_test_session
		result["content_version"] = String(state.content_version)
	return result
