## F1 会话装配：把状态、区域服务、随机服务与事件日志组装成一个可运行的会话。
##
## 依据：B v1.0 第 2 章（测试运行器或应用启动脚本可以是外层 Godot 启动入口）、
##       第 3 章模块职责（StateStore / ZoneService / RngService / Journal）、
##       第 5 章 create_session 与 create_test_session、第 9 章测试入口边界。
##
## F2 增量：在 F1 装配之上增加「模式 → 身份 → 体力 → 起始手牌 → 规则内核」的装配
##       （见 SessionFactory）与无界面推进入口（advance / submit_decision）。
##
## 说明：B 未把「会话装配」单列为模块，此处只做最小装配，不含 AI、输入路由与控制器
##       （属 F4 的 SessionRunner）。F1 的装配职责就是建区域、登记实体牌、
##       初始化随机源并执行内容校验；装配失败时必须拒绝开局。
extends RefCounted

const VersionDeclaration = preload("res://src/version_declaration.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ContentLoaderScript = preload("res://src/data/content_loader.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const ValidationReportScript = preload("res://src/data/validation_report.gd")
const GameStateScript = preload("res://src/rules/state/game_state.gd")
const StateStoreScript = preload("res://src/rules/state/state_store.gd")
const ZoneServiceScript = preload("res://src/rules/zones/zone_service.gd")
const RngServiceScript = preload("res://src/rules/randomness/rng_service.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const SessionFactoryScript = preload("res://src/rules/state/session_factory.gd")
const AdvanceResultScript = preload("res://src/rules/settlement/advance_result.gd")
const SessionSnapshotScript = preload("res://src/rules/state/session_snapshot.gd")

## F2 默认席位数量（经典身份局 5 人局；A v1.6 5.2.1）。
const DEFAULT_F2_SEAT_COUNT := 5
## F2 默认模式（A v1.6 5.2.1）。
const DEFAULT_F2_MODE_ID := &"classic_identity_5"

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

## ---- F2 增量 ----
## 规则内核（结算栈宿主与唯一推进者）；未开始 F2 对局时为 null。
var kernel: RefCounted = null
## 开局装配结果（SessionBootstrapResult）。
var bootstrap: RefCounted = null
## 是否已开始对局（身份、体力与起始手牌已装配，首个回合已压栈）。
var started: bool = false
## F2 装配选项（模式、测试占位角色、显式身份等）。
var f2_options: Dictionary = {}
## 生命周期关闭不等同于游戏规则终局；关闭后仍可检查已有状态和日志。
var _closed: bool = false
var _outside_content_enabled: bool = false
var _contract_content_enabled: bool = false


## 取消本会话执行并解除内核拥有关系；幂等，不改变已提交的游戏结果或日志。
func close() -> void:
	if _closed:
		return
	_closed = true
	if kernel != null:
		kernel.close()
	kernel = null
	bootstrap = null
	started = false
	ready = false


func is_closed() -> bool:
	return _closed or (kernel != null and kernel.is_closed())


## 正式入口：加载正式内容并建立会话；含测试定义或校验失败时拒绝开局。
func create_default_session(seed_value: int, p_seat_count: int = DEFAULT_SEAT_COUNT, include_story: bool = false, contract_content: bool = false) -> bool:
	_contract_content_enabled = contract_content
	_outside_content_enabled = include_story or contract_content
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
func create_default_test_session(seed_value: int, p_seat_count: int = DEFAULT_SEAT_COUNT, include_story: bool = false, contract_content: bool = false) -> bool:
	_contract_content_enabled = contract_content
	_outside_content_enabled = include_story or contract_content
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


## F2 正式内容入口：建立完整对局会话并开局（B 第 5 章 create_session / 第 11 章 F2）。
## p_options 见 SessionFactory.bootstrap；正式入口拒绝测试占位角色。
func create_f2_session(
	seed_value: int,
	p_seat_count: int = DEFAULT_F2_SEAT_COUNT,
	p_mode_id: StringName = DEFAULT_F2_MODE_ID,
	p_options: Dictionary = {}
) -> bool:
	var options: Dictionary = p_options.duplicate(true)
	options["mode_id"] = p_mode_id
	if options.has("test_heroes"):
		setup_error = "正式入口拒绝测试占位角色配置（GAP-008 / B 第 9 章）"
		return false
	return _build_f2(seed_value, p_seat_count, options, false)


## F2 专用测试入口：允许测试占位角色与显式开局配置，并写入测试会话标识。
func create_default_test_f2_session(
	seed_value: int,
	p_seat_count: int = DEFAULT_F2_SEAT_COUNT,
	p_mode_id: StringName = DEFAULT_F2_MODE_ID,
	p_options: Dictionary = {}
) -> bool:
	var options: Dictionary = p_options.duplicate(true)
	options["mode_id"] = p_mode_id
	return _build_f2(seed_value, p_seat_count, options, true)


## F2 装配主体：先完成 F1 的内容校验与区域装配，再装配模式、身份、体力、起始手牌与规则内核。
func _build_f2(
	seed_value: int,
	p_seat_count: int,
	options: Dictionary,
	is_test_session: bool
) -> bool:
	_contract_content_enabled = StringName(options.get("mode_id", "")) == Modes.MODE_ID_CONTRACT
	_outside_content_enabled = not options.get("original_heroes", []).is_empty() or _contract_content_enabled
	var errors: Array = []
	var content := ContentLoaderScript.load_f1_content(is_test_session, errors)
	if not errors.is_empty():
		ready = false
		setup_error = "内容加载失败：%s" % "；".join(PackedStringArray(errors))
		return false
	var built: bool = false
	if is_test_session:
		built = create_test_session(
			content["catalog"], content["deck_instances"], content["test_instances"],
			content["expectation"], seed_value, p_seat_count
		)
	else:
		built = create_session(
			content["catalog"], content["deck_instances"], content["expectation"],
			seed_value, p_seat_count
		)
	if not built:
		return false
	f2_options = options.duplicate(true)
	return start_f2_game(options)


## 开局：装配模式、身份、体力与起始手牌，压入首个回合帧（A v1.6 5.2.3）。
func start_f2_game(p_options: Dictionary = {}) -> bool:
	if _closed:
		setup_error = "会话已关闭，须重新装配后开局"
		return false
	if not ready:
		setup_error = "会话未装配成功，不能开局"
		return false
	if started:
		setup_error = "对局已经开始，不能重复开局"
		return false
	var options: Dictionary = f2_options if p_options.is_empty() else p_options
	bootstrap = SessionFactoryScript.bootstrap(
		state, store, zones, catalog, rng, journal, options
	)
	if not bootstrap.ok:
		setup_error = "F2 开局装配失败：%s" % bootstrap.message
		return false
	# 规则内核（结算栈宿主）：由 SessionFactory 装配时一并建立并挂在本结果上，
	# 保证同一会话只有一个内核实例。
	kernel = bootstrap.kernel
	if kernel == null:
		setup_error = "规则内核建立失败"
		return false
	if not kernel.begin_first_turn():
		setup_error = "首个回合未能开始（无主公位或结算栈非空）"
		return false
	started = true
	for player in state.players.values():
		if player.hero_runtime.has("skills"):
			kernel.fairy.push(kernel, "opening_gain", player.seat_id, [player.seat_id])
	state.mode_id = bootstrap.mode_id
	return true


## 推进到边界（B 第 5 章 advance_until_boundary）。
func advance(p_budget: int = -1) -> RefCounted:
	if kernel == null:
		var result: RefCounted = AdvanceResultScript.new()
		result.status = AdvanceResultScript.STATUS_ERROR
		result.error_code = &"SESSION_CLOSED" if _closed else &"NOT_STARTED"
		result.message = "会话已关闭" if _closed else "对局尚未开局：请先调用 start_f2_game 或 create_f2_session"
		return result
	return kernel.advance_until_boundary(p_budget)


## 提交一次答复（B 第 5 章 submit_decision）。
func submit_decision(seat_id: int, raw: Dictionary) -> RefCounted:
	if kernel == null:
		var result: RefCounted = SessionFactoryScript.make_decision_result()
		result.reject(&"SESSION_CLOSED" if _closed else &"NOT_STARTED",
			"会话已关闭" if _closed else "对局尚未开局", int(state.revision) if state != null else 0)
		return result
	return kernel.submit_decision(seat_id, raw)


## 当前待答请求。
func pending_request() -> RefCounted:
	if kernel == null:
		return null
	return kernel.pending_request()


## 只读预览（B v1.3.2 16.3）：与最终提交复用同一无副作用校验核心；不改变任何状态。
func preview_decision(request_id: String, draft: Dictionary) -> Dictionary:
	if kernel == null:
		return {"ok": false, "code": "SESSION_CLOSED" if _closed else "NOT_STARTED",
			"problem": "会话已关闭" if _closed else "对局尚未开局"}
	return kernel.preview_decision(request_id, draft)


## 导出最小规则状态快照（F4-A / T50；完整跨场景快照属 F4-B）。
func export_rule_snapshot() -> Dictionary:
	if kernel == null or kernel.is_closed():
		return {}
	return SessionSnapshotScript.export(self)


## 从快照独立重建会话；失败返回 {"ok": false, "session": null, "problems": [...]}，
## 原会话保持不变（不存在半载入）。
static func restore_rule_snapshot(snapshot: Dictionary) -> Dictionary:
	return SessionSnapshotScript.import_snapshot(snapshot)


## 观察者投影（B 第 5 章 get_observation）。
func observation_for(observer_seat_id: int) -> Dictionary:
	if kernel == null:
		return {}
	return kernel.get_observation(observer_seat_id)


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
	# 重新装配之前关闭旧执行对象；旧结果可由调用方保留的状态／日志引用读取。
	close()
	_closed = false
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
	state.session_id = StringName("session_seed_%d" % seed_value)
	state.is_test_session = is_test_session
	store = StateStoreScript.new(state)
	store.create_fixed_zones()
	# Empty legacy zones are retained solely to import earlier physical-shang saves.
	for seat in range(1, p_seat_count + 1):
		store.create_out_of_game_zone(StringName("longgong_shang_%d" % seat))
		store.create_out_of_game_zone(StringName("wuyong_ren_%d" % seat))
		store.create_out_of_game_zone(StringName("wuyong_wind_%d" % seat))
		store.create_out_of_game_zone(StringName("qihai_hu_%d" % seat))
		store.create_out_of_game_zone(StringName("honglian_island_%d" % seat))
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
	# Formal outside cards are excluded from the base 160-card opening shuffle.
	if _outside_content_enabled and catalog.definition(&"jinghun_xianqi") != null:
		var outside_errors: Array = []
		var outside: Array = ContentLoaderScript.load_card_instances(ContentLoaderScript.FAIRY_CARDS_PATH, outside_errors)
		if not outside_errors.is_empty():
			setup_error = "场外牌加载失败：" + str(outside_errors)
			return false
		if _contract_content_enabled: outside.append_array(ContentLoaderScript.contract_tower_instances())
		store.create_out_of_game_zone(&"fairy_supply")
		store.create_out_of_game_zone(&"fairy_removed")
		for instance in outside:
			if not store.register_card(instance):
				setup_error = "场外牌登记失败"
				return false
		if not store.place_initial_cards(outside, ZoneIds.out_of_game(&"fairy_supply")):
			setup_error = "场外牌放置失败"
			return false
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
	parts.append_array(_f2_signature_parts())
	return "\n".join(parts)


## F2 增量签名：回合与阶段、角色属性、结算帧栈、待答请求与终局结果。
## 全部使用升序或栈序输出，不含对象地址、帧时间或系统时钟（A 7.3 DT-03）。
func _f2_signature_parts() -> PackedStringArray:
	var parts := PackedStringArray()
	if state.mode_id != &"":
		parts.append("mode=%s" % String(state.mode_id))
	if state.turn != null:
		parts.append("turn %s" % str(state.turn.to_dict()))
	parts.append("request_seq=%d input_seq=%d next_frame_id=%d" % [
		int(state.request_seq), int(state.input_seq), int(state.next_frame_id),
	])
	for seat_id in state.seat_id_list():
		var player: RefCounted = state.player(int(seat_id))
		if player == null:
			continue
		parts.append("player %s" % str(player.to_dict()))
	if state.pending_request != null:
		parts.append("pending %s" % state.pending_request.to_line())
	else:
		parts.append("pending none")
	if kernel != null:
		for line in kernel.stack.to_lines():
			parts.append("stack %s" % line)
	if state.victory != null:
		parts.append("victory %s" % state.victory.to_line())
	else:
		parts.append("victory none")
	return parts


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
