## 最小规则状态快照（F4-A）—— T50「五谷等待选牌时保存恢复」所需的导出、独立重建与校验。
##
## 依据：B v1.3.2 15.5 / 16.8：
##   - 保存池初始序列／剩余成员、实体区域／标签、所属帧／作用域、目标游标、未答请求
##     及影响该场景续跑的状态；
##   - 导入先完成版本、内容指纹、区域唯一性、所有引用、帧／作用域树、请求归属和 RNG
##     完整性校验，再原子替换会话；**失败保留原会话，不出现半载入**；
##   - 恢复严格核验池一致性：剩余成员不重复且来自初始序列、均位于 processing 且标签一致、
##     同一实体不属于多个池、每个带标签实体对应存活池的剩余成员；
##   - 首版拒绝旧版不兼容快照；未知帧类型／schema 冲突拒绝；host 引用恢复时重新注入。
##
## 范围边界（如实登记，不冒称已完成）：完整 SessionSnapshot（控制器状态、跨场景快照、
## 持久记录与回放）属 **F4-B**；本编解码只覆盖 F4-A 需要的规则状态与帧往返。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")
## 注意：GameSession 反向 preload 本文件，因此这里只能用运行时 load 建立新会话，
## 避免 GDScript 的循环 preload。
const GAME_SESSION_PATH := "res://src/rules/state/game_session.gd"
const StateStoreScript = preload("res://src/rules/state/state_store.gd")
const ZoneServiceScript = preload("res://src/rules/zones/zone_service.gd")
const RngServiceScript = preload("res://src/rules/randomness/rng_service.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const TurnStateScript = preload("res://src/rules/state/turn_state.gd")
const EffectScopeScript = preload("res://src/rules/settlement/effect_scope.gd")
const TransientPoolScript = preload("res://src/rules/state/transient_pool.gd")
const ChoiceRequestScript = preload("res://src/rules/settlement/choice_request.gd")
const FrameCodecRegistryScript = preload("res://src/rules/settlement/frame_codec_registry.gd")
const ModeRepositoryScript = preload("res://src/data/mode_repository.gd")
const SessionFactoryScript = preload("res://src/rules/state/session_factory.gd")
const VictoryStrategyScript = preload("res://src/rules/victory/classic_identity_victory.gd")
const SessionKernelScript = preload("res://src/rules/state/session_kernel.gd")

## 快照 schema 标识；首版只接受本值（旧版不兼容快照拒绝加载）。
const SNAPSHOT_SCHEMA := "f4a-rule-snapshot-1"

## DamageFrame 中「实际扣血已经生效」之后的步骤（与 damage_frame.gd 的
## STEP_AFTER_RECEIVE=5／STEP_DYING=6／STEP_CHAIN=7 对应）。走到这些步骤的非传导子伤害帧
## 必经 `_step_apply`，其传导资格与固定上下文必须已捕获并持久化（AUD-F4A-Q05）。
const DAMAGE_STEPS_AFTER_CAPTURE := [5, 6, 7]

## 资格**成立时专属**的固定上下文键（`damage_frame.gd::_capture_chain_qualification()` 只在
## `qualifies == true` 分支写入）。资格为 false 的帧出现其中任一键，即代表「已成立资格被改成
## false」这类已提交事实冲突（AUD-F4A-Q06-B），必须原子拒绝；真实 false 路径没有这些键
## （普通伤害／完全防止／受伤时非横置只写 `chain_qualification_reason`）。
const QUALIFICATION_ONLY_CONTEXT_KEYS := [
	"chain_origin_target_seat_id", "chain_source_seat_id", "chain_attribute",
	"chain_card_id", "chain_base_amount",
]


# ============================================================
# 导出
# ============================================================

## 导出一个会话的规则状态（确定性键序；不含 Node、对象地址、闭包或墙钟）。
static func export(session: RefCounted) -> Dictionary:
	var state: RefCounted = session.state
	var zones_out := {}
	for zone_id in state.zone_id_list():
		var zone: RefCounted = state.zone(StringName(zone_id))
		zones_out[zone_id] = {
			"kind": int(zone.kind),
			"owner_seat_id": int(zone.owner_seat_id),
			"source_id": String(zone.source_id),
			"card_ids": zone.card_ids.duplicate(),
		}
	var cards_out := {}
	for card_id in state.card_id_list():
		var instance: RefCounted = state.card(int(card_id))
		cards_out[str(int(card_id))] = {
			"definition_id": String(instance.printed_definition_id),
			"suit": int(instance.suit),
			"rank": int(instance.rank),
			"current_zone_id": String(instance.current_zone_id),
			"source_set": String(instance.source_set),
			"transient_pool_id": int(instance.transient_pool_id),
			"durability": int(instance.durability),
		}
		if instance.current_zone_id == ZoneIds.PROCESSING and instance.view_as != &"":
			cards_out[str(int(card_id))]["view_as"] = String(instance.view_as)
	var players_out := {}
	for seat_id in state.seat_id_list():
		players_out[str(int(seat_id))] = state.player(int(seat_id)).to_dict()
	var scopes_out := {}
	var scope_ids: Array = state.effect_scopes.keys()
	scope_ids.sort()
	for value in scope_ids:
		var scope: RefCounted = state.scope(int(value))
		scopes_out[str(int(value))] = scope.to_dict() if scope != null else {}
	var pools_out := {}
	var pool_ids: Array = state.transient_pools.keys()
	pool_ids.sort()
	for value in pool_ids:
		var pool: RefCounted = state.transient_pool(int(value))
		pools_out[str(int(value))] = pool.to_dict() if pool != null else {}
	var frames_out: Array = []
	for frame in state.frames:
		frames_out.append(FrameCodecRegistryScript.serialize(frame))
	return {
		"schema": SNAPSHOT_SCHEMA,
		"versions": {
			"ruleset_version": session.state.ruleset_version,
			"architecture_version": session.state.architecture_version,
			"spec_gap_version": session.state.spec_gap_version,
			"content_version": String(session.state.content_version),
			"batch": session.state.batch,
			"protocol_version": String(state.protocol_version),
			"frame_schema_version": F2Enums.FRAME_SCHEMA_VERSION,
			# F4-A／P-009：传导调度状态的持久化兼容版本（B v1.3.3 15.3 最小恢复与兼容）。
			"chain_scheduler_version": F2Enums.FRAME_SCHEMA_VERSION,
		},
		"session": {
			"session_id": String(state.session_id),
			"is_test_session": bool(state.is_test_session),
			"mode_id": String(state.mode_id),
			"seat_count": state.players.size(),
			"started": bool(session.started),
		},
		"counters": {
			"revision": int(state.revision),
			"next_frame_id": int(state.next_frame_id),
			"request_seq": int(state.request_seq),
			"input_seq": int(state.input_seq),
			"next_scope_id": int(state.next_scope_id),
			"next_pool_id": int(state.next_pool_id),
			"termination_state": int(state.termination_state),
			"game_finished_logged": bool(state.game_finished_logged),
		},
		"rng": session.rng.snapshot(),
		"turn": state.turn.to_dict() if state.turn != null else {},
		"zones": zones_out,
		"cards": cards_out,
		"players": players_out,
		"effect_scopes": scopes_out,
		"transient_pools": pools_out,
		"effect_origins": _string_keyed(state.effect_origins),
		"jiu_boost_used": _string_keyed(state.jiu_boost_used),
		"turn_skip_marks": _string_keyed(state.turn_skip_marks),
		"story_runtime": state.story_runtime.duplicate(true),
		"pending_request": _request_to_dict(state.pending_request),
		"frames": frames_out,
		"journal_events": Array(session.journal.events).duplicate(true),
		"pool_consistency": Array(session.kernel.collect_pool_consistency_problems()) if session.kernel != null else [],
	}


static func _string_keyed(source: Dictionary) -> Dictionary:
	var result := {}
	var keys: Array = source.keys()
	keys.sort()
	for key in keys:
		result[str(key)] = source[key]
	return result


## 请求的完整内部结构（权威快照，含令牌；供恢复后继续回答同一请求）。
static func _request_to_dict(request: RefCounted) -> Dictionary:
	if request == null:
		return {}
	return {
		"request_id": String(request.request_id),
		"seq": int(request.seq),
		"seat_id": int(request.seat_id),
		"frame_id": int(request.frame_id),
		"owner_frame_id": int(request.owner_frame_id),
		"kind": int(request.kind),
		"actions": Array(request.actions).duplicate(true),
		"card_candidates": request.card_candidates.duplicate(),
		"min_count": int(request.min_count),
		"max_count": int(request.max_count),
		"target_candidates": request.target_candidates.duplicate(),
		"min_targets": int(request.min_targets),
		"max_targets": int(request.max_targets),
		"options": request.options.duplicate(),
		"can_pass": bool(request.can_pass),
		"context": request.context.duplicate(true),
		"revision": int(request.revision),
		"protocol": request.protocol.duplicate(true),
		"forced_slash_target_seat_id": int(request.forced_slash_target_seat_id),
		"token": request.token,
		"session_id": String(request.session_id),
		"protocol_version": request.protocol_version,
		"payload_whitelist": request.payload_whitelist.duplicate(),
		"dependency_note": request.dependency_note,
	}


static func _request_from_dict(data: Dictionary) -> RefCounted:
	if data.is_empty():
		return null
	var request: RefCounted = ChoiceRequestScript.new()
	request.request_id = StringName(str(data.get("request_id", "")))
	request.seq = int(data.get("seq", 0))
	request.seat_id = int(data.get("seat_id", -1))
	request.frame_id = int(data.get("frame_id", -1))
	request.owner_frame_id = int(data.get("owner_frame_id", -1))
	request.kind = int(data.get("kind", 0))
	request.actions = Array(data.get("actions", [])).duplicate(true)
	request.card_candidates = Array(data.get("card_candidates", [])).duplicate()
	request.min_count = int(data.get("min_count", 0))
	request.max_count = int(data.get("max_count", 0))
	request.target_candidates = Array(data.get("target_candidates", [])).duplicate()
	request.min_targets = int(data.get("min_targets", 0))
	request.max_targets = int(data.get("max_targets", 0))
	request.options = Array(data.get("options", [])).duplicate()
	request.can_pass = bool(data.get("can_pass", false))
	request.context = (data.get("context", {}) as Dictionary).duplicate(true)
	request.revision = int(data.get("revision", 0))
	request.protocol = (data.get("protocol", {}) as Dictionary).duplicate(true)
	request.forced_slash_target_seat_id = int(data.get("forced_slash_target_seat_id", -1))
	request.token = str(data.get("token", ""))
	request.session_id = StringName(str(data.get("session_id", "")))
	request.protocol_version = str(data.get("protocol_version", ""))
	request.payload_whitelist = Array(data.get("payload_whitelist", [])).duplicate()
	request.dependency_note = str(data.get("dependency_note", ""))
	return request


# ============================================================
# 导入（独立重建）
# ============================================================

## 从一个快照独立重建会话。返回 {"ok": bool, "session": RefCounted, "problems": Array}。
## 失败时返回 ok=false 且 session=null：调用方保留原会话（不存在半载入）。
static func import_snapshot(snapshot: Dictionary, allow_terminal_orphans: bool = false) -> Dictionary:
	var problems: Array = []
	if String(snapshot.get("schema", "")) != SNAPSHOT_SCHEMA:
		problems.append("快照 schema 不受支持：%s（首版只接受 %s）" % [
			str(snapshot.get("schema", "")), SNAPSHOT_SCHEMA,
		])
		return {"ok": false, "session": null, "problems": problems}
	var versions: Dictionary = snapshot.get("versions", {})
	var expected := {
		"ruleset_version": VersionDeclaration.RULESET_VERSION,
		"architecture_version": VersionDeclaration.ARCHITECTURE_VERSION,
		"spec_gap_version": VersionDeclaration.SPEC_GAP_VERSION,
		"content_version": VersionDeclaration.CONTENT_VERSION,
		"batch": VersionDeclaration.BATCH,
		"protocol_version": VersionDeclaration.PROTOCOL_VERSION,
		"frame_schema_version": F2Enums.FRAME_SCHEMA_VERSION,
	}
	for key in expected.keys():
		if str(versions.get(key, "")) != str(expected[key]):
			problems.append("快照版本不兼容：%s 期望 %s，收到 %s" % [
				key, str(expected[key]), str(versions.get(key, "")),
			])
	# F4-A／P-009 传导兼容门禁（B v1.3.3 15.3 最小恢复与兼容；F-ARCH-003 SUG-03）：
	# 旧快照没有 chain_scheduler_version，且旧版预填的计划集合无法反推新的控制游标，
	# 因此缺失、非法或与当前值不一致一律原子拒绝：不猜测补齐、不静默迁移。
	if str(versions.get("chain_scheduler_version", "")) != str(F2Enums.FRAME_SCHEMA_VERSION):
		problems.append(
			"UNSUPPORTED_SNAPSHOT：传导调度版本 chain_scheduler_version 缺失、非法或不受支持（期望 %s，收到 %s）"
			% [str(F2Enums.FRAME_SCHEMA_VERSION), str(versions.get("chain_scheduler_version", ""))]
		)
	if not problems.is_empty():
		return {"ok": false, "session": null, "problems": problems}

	var session_info: Dictionary = snapshot.get("session", {})
	var counters: Dictionary = snapshot.get("counters", {})
	var rng_data: Dictionary = snapshot.get("rng", {})
	var seat_count := int(session_info.get("seat_count", 0))
	if seat_count <= 0:
		problems.append("快照缺少有效席位数量")
		return {"ok": false, "session": null, "problems": problems}

	# ---- 建立空白会话（内容校验、区域与实体牌登记由既有工厂完成）----
	var session: RefCounted = (load(GAME_SESSION_PATH) as GDScript).new()
	var built := false
	var contract_content := ModeRepositoryScript.is_contract_mode(StringName(session_info.get("mode_id", "")))
	if bool(session_info.get("is_test_session", false)):
		built = session.create_default_test_session(int(rng_data.get("seed", 0)), seat_count, snapshot.get("cards", {}).has("10001"), contract_content)
	else:
		built = session.create_default_session(int(rng_data.get("seed", 0)), seat_count, snapshot.get("cards", {}).has("10001"), contract_content)
	if not built or not session.is_ready():
		problems.append("内容装配失败，无法重建会话：%s" % session.setup_error)
		return {"ok": false, "session": null, "problems": problems}

	var state: RefCounted = session.state
	var store: RefCounted = session.store

	# ---- 内容指纹：快照的实体牌集合必须与当前内容一致 ----
	var snapshot_cards: Dictionary = snapshot.get("cards", {})
	var content_ids := {}
	for card_id in state.card_id_list():
		content_ids[str(int(card_id))] = true
	for key in snapshot_cards.keys():
		if not content_ids.has(str(key)):
			problems.append("快照引用了当前内容不存在的实体牌：%s" % str(key))
	for key in content_ids.keys():
		if not snapshot_cards.has(str(key)):
			problems.append("快照缺少当前内容的实体牌：%s" % str(key))
	if not problems.is_empty():
		return {"ok": false, "session": null, "problems": problems}

	# ---- 清空既有区域并恢复实体牌与区域 ----
	for zone_id in state.zone_id_list():
		state.zone(StringName(zone_id)).card_ids.clear()
	for key in snapshot_cards.keys():
		var instance: RefCounted = state.card(int(key))
		var row: Dictionary = snapshot_cards[str(key)]
		instance.definition_id = StringName(str(row.get("definition_id", "")))
		instance.suit = int(row.get("suit", CardEnums.SUIT_NONE))
		instance.rank = int(row.get("rank", CardEnums.RANK_NONE))
		instance.source_set = StringName(str(row.get("source_set", "")))
		instance.current_zone_id = &""
		instance.transient_pool_id = int(row.get("transient_pool_id", 0))
		instance.durability = int(row.get("durability", instance.durability))

	var zones_data: Dictionary = snapshot.get("zones", {})
	var located := {}
	var zone_keys: Array = zones_data.keys()
	zone_keys.sort()
	for zone_key in zone_keys:
		var zone: RefCounted = state.zone(StringName(str(zone_key)))
		if zone == null:
			problems.append("快照引用了不存在的区域：%s" % str(zone_key))
			continue
		var row: Dictionary = zones_data[zone_key]
		var ordered: Array = []
		for value in Array(row.get("card_ids", [])):
			var card_id := int(value)
			if located.has(card_id):
				problems.append("实体牌 %d 同时出现在区域 %s 与 %s（违反一牌一区）" % [
					card_id, str(located[card_id]), str(zone_key),
				])
				continue
			if state.card(card_id) == null:
				problems.append("区域 %s 引用了不存在的实体牌 %d" % [str(zone_key), card_id])
				continue
			located[card_id] = str(zone_key)
			ordered.append(card_id)
		zone.card_ids.assign(ordered)
	for key in snapshot_cards.keys():
		var card_id := int(key)
		if not located.has(card_id):
			problems.append("实体牌 %d 不属于任何区域" % card_id)
			continue
		var instance: RefCounted = state.card(card_id)
		var declared_zone := StringName(str(snapshot_cards[key].get("current_zone_id", "")))
		if declared_zone != StringName(str(located[card_id])):
			problems.append("实体牌 %d 记录的当前区域 %s 与所在区域 %s 不一致" % [
				card_id, String(declared_zone), str(located[card_id]),
			])
		instance.current_zone_id = StringName(str(located[card_id]))
	if not problems.is_empty():
		return {"ok": false, "session": null, "problems": problems}

	# ---- 席位 ----
	var players_data: Dictionary = snapshot.get("players", {})
	if not snapshot.get("story_runtime", {}) is Dictionary:
		return {"ok": false, "session": null, "problems": ["Invalid story runtime"]}
	for key in players_data.keys():
		var player: RefCounted = store.player(int(key))
		if player == null:
			problems.append("快照引用了不存在的席位：%s" % str(key))
			continue
		var row: Dictionary = players_data[key]
		if not row.get("hero_runtime", {}) is Dictionary:
			return {"ok": false, "session": null, "problems": ["Invalid hero runtime"]}
		player.hero_id = StringName(str(row.get("hero_id", "")))
		player.hero_runtime = row.get("hero_runtime", {}).duplicate(true)
		player.label = StringName(str(row.get("label", "")))
		player.identity_id = StringName(str(row.get("identity_id", "")))
		player.camp_id = StringName(str(row.get("camp_id", "")))
		player.faction_id = StringName(str(row.get("faction_id", "")))
		player.gender = int(row.get("gender", 0))
		player.is_lord = bool(row.get("is_lord", false))
		player.identity_reveal = int(row.get("identity_reveal", F2Enums.IdentityReveal.HIDDEN))
		player.health = int(row.get("health", 0))
		player.max_health = int(row.get("max_health", 0))
		player.alive = bool(row.get("alive", true))
		player.dying = bool(row.get("dying", false))
		player.flags = {}
		for flag in Array(row.get("flags", [])):
			player.flags[str(flag)] = true
	if state.players.size() != players_data.size():
		problems.append("快照席位数 %d 与当前席位数 %d 不一致" % [
			players_data.size(), state.players.size(),
		])
	if not problems.is_empty():
		return {"ok": false, "session": null, "problems": problems}

	# ---- 计数器、回合、作用域、池与账本 ----
	state.revision = int(counters.get("revision", 0))
	state.next_frame_id = int(counters.get("next_frame_id", 0))
	state.request_seq = int(counters.get("request_seq", 0))
	state.input_seq = int(counters.get("input_seq", 0))
	state.next_scope_id = int(counters.get("next_scope_id", 0))
	state.next_pool_id = int(counters.get("next_pool_id", 0))
	state.termination_state = int(counters.get("termination_state", 0))
	state.game_finished_logged = bool(counters.get("game_finished_logged", false))
	state.story_runtime = snapshot.get("story_runtime", {}).duplicate(true)
	state.mode_id = StringName(str(session_info.get("mode_id", "classic_identity_5")))
	state.protocol_version = String(versions.get("protocol_version", VersionDeclaration.PROTOCOL_VERSION))

	var turn_data: Dictionary = snapshot.get("turn", {})
	if not turn_data.is_empty():
		var turn: RefCounted = TurnStateScript.new()
		turn.turn_seat_id = int(turn_data.get("turn_seat_id", -1))
		turn.phase = int(turn_data.get("phase", -1))
		turn.phase_index = int(turn_data.get("phase_index", -1))
		turn.slash_used_this_turn = int(turn_data.get("slash_used_this_turn", 0))
		turn.turn_number = int(turn_data.get("turn_number", 0))
		state.turn = turn

	state.effect_scopes = {}
	var scopes_data: Dictionary = snapshot.get("effect_scopes", {})
	for key in scopes_data.keys():
		var row: Dictionary = scopes_data[key]
		var scope: RefCounted = EffectScopeScript.new()
		scope.setup(
			int(row.get("scope_id", int(key))), int(row.get("owner_frame_id", -1)),
			int(row.get("parent_scope_id", -1)),
			0 if str(row.get("kind", "TRICK_TARGET")) == "TRICK_TARGET" else 1,
			int(row.get("source_card_id", -1)), int(row.get("source_seat_id", -1)),
			int(row.get("affected_seat_id", -1)), int(row.get("anchor_seat_id", -1)),
			Array(row.get("ask_order", [])).duplicate()
		)
		scope.cursor = int(row.get("cursor", 0))
		scope.nullified = bool(row.get("nullified", false))
		scope.state = _scope_state_from_token(str(row.get("state", "OPEN")))
		scope.info = (row.get("info", {}) as Dictionary).duplicate(true)
		state.effect_scopes[int(key)] = scope

	state.transient_pools = {}
	var pools_data: Dictionary = snapshot.get("transient_pools", {})
	for key in pools_data.keys():
		var pool: RefCounted = TransientPoolScript.new()
		pool.from_dict(pools_data[key])
		state.transient_pools[int(key)] = pool

	state.effect_origins = _int_keyed(snapshot.get("effect_origins", {}))
	state.jiu_boost_used = Dict_duplicate(snapshot.get("jiu_boost_used", {}))
	state.turn_skip_marks = Dict_duplicate(snapshot.get("turn_skip_marks", {}))
	state.victory = null
	state.pending_request = null
	state.frames = []

	# ---- RNG 完整性 ----
	session.rng.initialize(int(rng_data.get("seed", 0)))
	if not session.rng.restore(rng_data):
		problems.append("RNG 状态恢复失败（快照缺少合法的随机状态）")
		return {"ok": false, "session": null, "problems": problems}
	if int(session.rng.get_state()) != int(rng_data.get("state", session.rng.get_state())):
		problems.append("RNG 状态与快照不一致")
		return {"ok": false, "session": null, "problems": problems}

	# ---- 帧树：逐类型重建并校验步骤与局部字段 ----
	var mode: RefCounted = ModeRepositoryScript.by_id(state.mode_id)
	if mode == null:
		problems.append("快照的模式 ID 无法解析：%s" % String(state.mode_id))
		return {"ok": false, "session": null, "problems": problems}
	var strategy: RefCounted = SessionFactoryScript.create_victory_strategy(mode.victory_strategy_id)
	strategy.setup(mode)
	var kernel: RefCounted = SessionKernelScript.new(
		state, store, session.zones, session.catalog, session.rng, session.journal, mode, strategy
	)
	for player in state.players.values():
		if not player.hero_runtime.get("skills", []) is Array or not player.hero_runtime.get("yizhi_ids", []) is Array:
			return {"ok": false, "session": null, "problems": ["武将牌面状态无效"]}
		for id in session.zones.cards_in(player.hand_zone_id):
			kernel.wushuai.update_face(store.card(id), player)
	for id in session.zones.cards_in(ZoneIds.PROCESSING):
		var face: String = str(snapshot_cards[str(id)].get("view_as", ""))
		if face.is_empty(): continue
		var card: RefCounted = store.card(id)
		var allowed := {CardEnums.Suit.CLUB: "jiu", CardEnums.Suit.HEART: "huogong", CardEnums.Suit.DIAMOND: "huosha"}
		if allowed.get(card.suit) != face: return {"ok": false, "session": null, "problems": ["转化牌面无效"]}
		card.view_as = StringName(face)
	var frames_in: Array = snapshot.get("frames", [])
	var restored_by_id := {}
	for record in frames_in:
		var outcome: Dictionary = FrameCodecRegistryScript.deserialize(record, kernel)
		if not bool(outcome.get("ok", false)):
			problems.append(str(outcome.get("error", "帧重建失败")))
			continue
		var frame: RefCounted = outcome["frame"]
		frame.frame_id = int(record.get("frame_id", -1))
		frame.parent_frame_id = int(record.get("parent_frame_id", -1))
		state.frames.append(frame)
		restored_by_id[frame.frame_id] = frame
	if not problems.is_empty():
		return {"ok": false, "session": null, "problems": problems}
	# 帧归属完整性：父帧必须存在（或为 -1），帧 ID 不得重复。
	for frame in state.frames:
		if int(frame.frame_id) < 0 or restored_by_id.get(int(frame.frame_id)) != frame:
			problems.append("帧 ID 非法或重复：%d" % int(frame.frame_id))
		if int(frame.parent_frame_id) >= 0 and not restored_by_id.has(int(frame.parent_frame_id)) and not (allow_terminal_orphans and state.termination_state > 0):
			problems.append("帧 %d 的父帧 %d 不在快照内（帧／作用域树不完整）" % [
				int(frame.frame_id), int(frame.parent_frame_id),
			])
	if not problems.is_empty():
		return {"ok": false, "session": null, "problems": problems}
	for frame in state.frames:
		FrameCodecRegistryScript.relink(frame, restored_by_id)

	# ---- 未答请求 ----
	state.pending_request = _request_from_dict(snapshot.get("pending_request", {}))
	if state.pending_request != null:
		if not restored_by_id.has(int(state.pending_request.frame_id)):
			problems.append("待答请求所属帧 %d 不在快照内" % int(state.pending_request.frame_id))
			return {"ok": false, "session": null, "problems": problems}
		if int(state.pending_request.seat_id) < 0:
			problems.append("待答请求的接收席位非法：%d" % int(state.pending_request.seat_id))
			return {"ok": false, "session": null, "problems": problems}

	# ---- 传导批次帧的导入后严格校验（B v1.3.3 15.3 最小恢复与兼容；F-ARCH-003 SUG-03）----
	# 位置：帧重建与 relink 之后、返回 ok 之前；只读校验，不修补、不猜测补齐，
	# 也不扫描现存角色重造丢失的批次信息。origin_target_seat_id 所指角色已阵亡是
	# 合法可恢复状态，不因其 alive=false 拒绝恢复。
	var chain_problems: Array = _collect_chain_frame_problems(
		state.frames, restored_by_id, state.players.size(), kernel
	)
	# 初始伤害帧的已捕获资格与固定上下文（AUD-F4A-Q05）：初始救援时可能尚无调度帧，
	# 不能因为调度帧不存在而跳过；缺失／类型非法／不一致同样原子拒绝。
	for item in _collect_chain_damage_frame_problems(state.frames):
		chain_problems.append(str(item))
	if not chain_problems.is_empty():
		for item in chain_problems:
			problems.append(str(item))
		return {"ok": false, "session": null, "problems": problems}

	# ---- 日志（权威事件与输入游标）----
	session.journal.events = Array(snapshot.get("journal_events", [])).duplicate(true)

	# ---- 池一致性的双向校验（恢复后按实际状态重算，不信任快照自述）----
	var pool_problems: Array = Array(kernel.collect_pool_consistency_problems())
	if not pool_problems.is_empty():
		for item in pool_problems:
			problems.append("池一致性校验失败：%s" % str(item))
		return {"ok": false, "session": null, "problems": problems}

	session.kernel = kernel
	var story_problem: String = kernel.fairy.state_problem(kernel)
	if story_problem != "":
		session.close()
		return {"ok": false, "session": null, "problems": [story_problem]}
	session.started = bool(session_info.get("started", true))
	session.state.session_id = StringName(str(session_info.get("session_id", "")))
	return {"ok": true, "session": session, "problems": []}


static func _int_keyed(source: Dictionary) -> Dictionary:
	var result := {}
	for key in source.keys():
		result[int(key)] = source[key]
	return result


## CHAIN_CONDUCTION 帧的导入后严格校验（只读；不修补、不猜测补齐、不重造批次信息）。
## 依据 B v1.3.3 15.3「最小恢复与兼容」与 F-ARCH-003 SUG-03：校验锚点与检查环合法、
## 环与锚点起算的逆时针环等价、游标界限、完成／已检查序列的去重与越界、原帧与活动子帧
## 引用一致、活动子帧席位与其目标席位一致、固定上下文为整数且基数非负。
## AUD-F4A-Q06-A／C／D／E 追加：原伤害帧、调度帧与活动子帧三方**已保存固定上下文**
## （资格、来源、属性、牌引用、固定基数、原目标）必须同源，合法类型／枚举但相互矛盾一律拒绝。
## `origin_target_seat_id` 所指角色已阵亡属合法可恢复状态，本函数不读取其存活标记。
static func _collect_chain_frame_problems(
	p_frames: Array, p_frame_index: Dictionary, p_seat_count: int, p_kernel: RefCounted
) -> Array:
	var problems: Array = []
	for frame in p_frames:
		if frame == null or FrameCodecRegistryScript.frame_type_of(frame) != "CHAIN_CONDUCTION":
			continue
		var frame_id := int(frame.frame_id)
		# 帧自身的基础自检：锚点、环非空／长度／元素合法／含锚点、游标界限、
		# 完成与已检查序列去重及越界、基数非负、属性仅火／雷、子帧 ID 与席位配对。
		if frame.has_method("collect_context_problems"):
			for item in Array(frame.collect_context_problems(p_seat_count)):
				problems.append("传导调度帧 %d 上下文非法：%s" % [frame_id, str(item)])
		var ring: Array = Array(frame.local.get("seat_ring", []))
		var anchor := int(frame.local.get("anchor_seat_id", -1))
		# 检查环必须与内核按同一锚点重算的完整逆时针环逐元素等价（环形座次，非数值降序）。
		# 席位 ID 由模式装配决定（本工程为 1..N），合法性按席位集合判定而非 `0 <= seat < seat_count`；
		# 锚点非法／环元素非法由帧自身 collect_context_problems 报出，此处只避免误判与越界。
		if p_kernel != null and anchor >= 0 and p_kernel.store.player(anchor) != null:
			var expected_ring: Array = Array(p_kernel.seat_ring_counter_clockwise(anchor))
			if ring.size() != expected_ring.size():
				problems.append("传导调度帧 %d 的检查环长度 %d 与内核重算长度 %d 不一致" % [
					frame_id, ring.size(), expected_ring.size(),
				])
			else:
				for index in range(ring.size()):
					if int(ring[index]) != int(expected_ring[index]):
						problems.append(
							"传导调度帧 %d 的检查环与锚点 %d 起算的逆时针环不等价：下标 %d 期望 %d，收到 %d"
							% [frame_id, anchor, index, int(expected_ring[index]), int(ring[index])]
						)
						break
		# 固定上下文（源席位／属性／固定基数／原目标席位）必须是持久化的整数值。
		var fixed_context := {
			"source_seat_id": frame.source_seat_id,
			"attribute": frame.local.get("attribute", null),
			"chain_base_amount": frame.local.get("chain_base_amount", null),
			"origin_target_seat_id": frame.local.get("origin_target_seat_id", null),
		}
		for context_key in fixed_context.keys():
			if not _is_integer_value(fixed_context[context_key]):
				problems.append("传导调度帧 %d 的固定上下文 %s 不是整数：%s" % [
					frame_id, str(context_key), str(fixed_context[context_key]),
				])
		# 原伤害帧引用（AUD-F4A-Q04-C）：必须存在、必须是伤害帧，且调度帧的**实际父帧**
		# 就是它。只要求「引用对象存在」不足以证明批次归属；实际父子关系必须一致。
		var origin_frame_id := int(frame.local.get("origin_frame_id", -1))
		var origin_damage: RefCounted = null
		if origin_frame_id < 0:
			problems.append("传导调度帧 %d 缺少原伤害帧引用 origin_frame_id（必须指向批次原伤害帧）" % frame_id)
		else:
			if not p_frame_index.has(origin_frame_id):
				problems.append("传导调度帧 %d 的原伤害帧 %d 不在重建帧集合内" % [
					frame_id, origin_frame_id,
				])
			elif FrameCodecRegistryScript.frame_type_of(p_frame_index[origin_frame_id]) != "DAMAGE":
				problems.append("传导调度帧 %d 的原伤害帧 %d 不是伤害帧（实为 %s）" % [
					frame_id, origin_frame_id,
					FrameCodecRegistryScript.frame_type_of(p_frame_index[origin_frame_id]),
				])
			else:
				origin_damage = p_frame_index[origin_frame_id]
			if int(frame.parent_frame_id) != origin_frame_id:
				problems.append("传导调度帧 %d 的实际父帧 %d 与批次原伤害帧 %d 不一致" % [
					frame_id, int(frame.parent_frame_id), origin_frame_id,
				])
		# AUD-F4A-Q06-A／C／D（B v1.3.3 15.3「固定上下文一致」）：原伤害帧 → 调度器 → 活动
		# 子帧的**不可变固定上下文**必须同源。只校验类型／枚举合法不足以证明一致性：
		# 火→雷、`-1`→现存实体 ID 等单字段改写仍是合法类型／枚举，必须在此拒绝。
		# 本处只比较**已保存**的捕获事实，不读取当前存活／横置标记，也不把子目标经防具／
		# 技能修正后的实际扣血强行等于批次基数（避免误拒白银狮子／藤甲）。
		if origin_damage != null:
			_collect_scheduler_origin_conflicts(frame_id, frame, origin_damage, problems)
		# 活动子帧引用：-1 或必须存在于重建帧集合，且其目标席位等于记录的活动子帧席位。
		var child_id := int(frame.local.get("current_child_frame_id", -1))
		var active_seat := int(frame.local.get("active_child_seat_id", -1))
		if child_id < 0:
			continue
		if not p_frame_index.has(child_id):
			problems.append("传导调度帧 %d 的活动子帧 %d 不在重建帧集合内" % [frame_id, child_id])
			continue
		var child: RefCounted = p_frame_index[child_id]
		if FrameCodecRegistryScript.frame_type_of(child) != "DAMAGE":
			problems.append("传导调度帧 %d 的活动子帧 %d 不是伤害帧（实为 %s）" % [
				frame_id, child_id, FrameCodecRegistryScript.frame_type_of(child),
			])
		var child_seat := int(child.local.get("hudao_original_target", _frame_target_seat(child)))
		if child_seat != active_seat:
			problems.append("传导调度帧 %d 的活动子帧席位 %d 与子帧 %d 的目标席位 %d 不一致" % [
				frame_id, active_seat, child_id, child_seat,
			])
		# AUD-F4A-Q04-B／Q04-C：批次归属与固定上下文是**必需**字段，缺失、类型非法或与本批
		# 不一致都拒绝，不得「有键才检查」；同时核验子帧的**实际父帧**就是调度帧，而不是
		# 指向另一个确实存在的帧。
		if int(child.parent_frame_id) != frame_id:
			problems.append("传导调度帧 %d 的活动子帧 %d 实际父帧为 %d（应为调度帧 %d）" % [
				frame_id, child_id, int(child.parent_frame_id), frame_id,
			])
		var child_context := {
			"chain_origin_frame_id": frame_id,
			"chain_base_amount": int(frame.local.get("chain_base_amount", 0)),
			"chain_origin_source_seat_id": int(frame.source_seat_id),
			"chain_origin_target_seat_id": int(frame.local.get("origin_target_seat_id", -1)),
		}
		for context_key in child_context.keys():
			if not child.local.has(context_key):
				problems.append("传导调度帧 %d 的活动子帧 %d 缺少必需归属／上下文字段 %s" % [
					frame_id, child_id, str(context_key),
				])
				continue
			if not _is_integer_value(child.local[context_key]):
				problems.append("传导调度帧 %d 的活动子帧 %d 的 %s 类型非法：%s（必须为整数）" % [
					frame_id, child_id, str(context_key), str(child.local[context_key]),
				])
				continue
			if int(child.local[context_key]) != int(child_context[context_key]):
				problems.append("传导调度帧 %d 的活动子帧 %d 的 %s 为 %d，与本批 %d 不一致" % [
					frame_id, child_id, str(context_key),
					int(child.local[context_key]), int(child_context[context_key]),
				])
		# AUD-F4A-Q06-D／Q06-E：活动子帧的**实际来源席位**与**实际伤害属性／牌引用**也必须等于
		# 本批固定上下文。子帧由调度器用 `chain_source_seat_id()`／`attribute()`／`card_id()`
		# 创建，因此这三项与本批不一致即代表「矛盾状态仍可恢复」；只比较子帧自述的
		# `chain_origin_*` 字段无法发现通用 `source_seat_id` 被单字段改写的情形。
		if int(child.source_seat_id) != int(frame.source_seat_id):
			problems.append("传导调度帧 %d 的活动子帧 %d 实际来源席位 %d 与本批来源 %d 不一致" % [
				frame_id, child_id, int(child.source_seat_id), int(frame.source_seat_id),
			])
		var child_fixed := {
			"attribute": int(frame.local.get("attribute", CardEnums.DamageAttribute.NONE)),
			"card_id": int(frame.local.get("card_id", -1)),
		}
		for fixed_key in child_fixed.keys():
			if not child.local.has(fixed_key):
				problems.append("传导调度帧 %d 的活动子帧 %d 缺少必需固定上下文 %s" % [
					frame_id, child_id, str(fixed_key),
				])
				continue
			if not _is_integer_value(child.local[fixed_key]):
				problems.append("传导调度帧 %d 的活动子帧 %d 的 %s 类型非法：%s（必须为整数）" % [
					frame_id, child_id, str(fixed_key), str(child.local[fixed_key]),
				])
				continue
			if int(child.local[fixed_key]) != int(child_fixed[fixed_key]):
				problems.append("传导调度帧 %d 的活动子帧 %d 的 %s 为 %d，与本批固定值 %d 不一致" % [
					frame_id, child_id, str(fixed_key),
					int(child.local[fixed_key]), int(child_fixed[fixed_key]),
				])
	return problems


## 原伤害帧与调度帧之间的固定上下文一致性（AUD-F4A-Q06-A／C／D）。
##
## 调度帧只可能由**资格已成立**的初始伤害帧创建（`damage_frame.gd::_step_chain()` 在
## `chain_qualified` 为 false 时直接结束），因此原伤害帧必须保存资格 true 与全部固定上下文。
## 只校验「类型为整数」「属性属于火／雷」不能证明调度器与本批同源：火→雷、`-1`→现存实体 ID、
## 来源／基数漂移都必须在加载阶段原子拒绝。比较全部使用**已保存的捕获事实**，不读取当前
## 存活或横置标记，也不推算或补齐任何缺失值。
static func _collect_scheduler_origin_conflicts(
	p_frame_id: int, p_scheduler: RefCounted, p_origin: RefCounted, p_problems: Array
) -> void:
	var origin_qualified: Variant = p_origin.local.get("chain_qualified", null)
	if typeof(origin_qualified) != TYPE_BOOL:
		p_problems.append(
			"传导调度帧 %d 的原伤害帧 %d 缺少已捕获的传导资格 chain_qualified（批次上下文不完整，不得默认补齐）"
			% [p_frame_id, int(p_origin.frame_id)]
		)
	elif not bool(origin_qualified):
		p_problems.append(
			"传导调度帧 %d 的原伤害帧 %d 的传导资格为 false，与已启动的传导批次冲突（已提交资格事实不一致）"
			% [p_frame_id, int(p_origin.frame_id)]
		)
	var comparisons := [
		["attribute", p_scheduler.local.get("attribute", null), "chain_attribute"],
		["card_id", p_scheduler.local.get("card_id", null), "chain_card_id"],
		["chain_base_amount", p_scheduler.local.get("chain_base_amount", null), "chain_base_amount"],
		["source_seat_id", int(p_scheduler.source_seat_id), "chain_source_seat_id"],
		["origin_target_seat_id", p_scheduler.local.get("origin_target_seat_id", null), "chain_origin_target_seat_id"],
	]
	for entry in comparisons:
		var scheduler_key := str(entry[0])
		var scheduler_value: Variant = entry[1]
		var origin_key := str(entry[2])
		if not p_origin.local.has(origin_key) or not _is_integer_value(p_origin.local[origin_key]):
			p_problems.append(
				"传导调度帧 %d 的原伤害帧 %d 缺少必需的固定上下文 %s（批次上下文不完整，不猜测补齐）"
				% [p_frame_id, int(p_origin.frame_id), origin_key]
			)
			continue
		if not _is_integer_value(scheduler_value):
			# 调度帧自身的类型问题已由固定上下文整数校验报出，此处不重复报同一缺陷。
			continue
		if int(scheduler_value) != int(p_origin.local[origin_key]):
			p_problems.append(
				"传导调度帧 %d 的固定上下文 %s=%d 与原伤害帧 %d 的 %s=%d 不一致"
				% [
					p_frame_id, scheduler_key, int(scheduler_value),
					int(p_origin.frame_id), origin_key, int(p_origin.local[origin_key]),
				]
			)


## 初始伤害帧已捕获的传导资格与固定上下文校验（AUD-F4A-Q05／Q06-A／Q06-B／Q06-C；
## B v1.3.3 15.3 启动与上下文）。
##
## 初始救援等待时可能尚无调度帧，但初始 DAMAGE 已实际扣血并捕获资格。走到实际扣血之后的
## 步骤（AFTER_RECEIVE／DYING／CHAIN）必经 `DamageFrame._step_apply`，因此这些帧必须已经
## 持久化 `chain_qualified`：字段删除、类型非法或与已提交伤害／资格上下文冲突一律拒绝，
## 不把缺失默认成 false，也不从当前角色状态或死亡清理后的连环标记反推补齐。
##
## 除「类型／枚举合法」之外还核验**冗余保存数据之间的一致性**：固定属性必须等于本帧已提交
## 伤害属性、固定牌引用必须等于本帧已提交牌引用；资格为 false 时不得保留成立时专属上下文。
##
## 合法语义必须保留：资格 false（普通非属性伤害／完全防止／受伤时非横置）没有资格成立专属
## 上下文，仍可恢复；传导子帧永不重新发起传导，其归属由调度帧校验覆盖，不适用本函数。
static func _collect_chain_damage_frame_problems(p_frames: Array) -> Array:
	var problems: Array = []
	for frame in p_frames:
		if frame == null or FrameCodecRegistryScript.frame_type_of(frame) != "DAMAGE":
			continue
		if frame.local.has("chain_origin_frame_id"):
			continue
		var step := int(frame.step_cursor)
		if not DAMAGE_STEPS_AFTER_CAPTURE.has(step):
			continue
		var frame_id := int(frame.frame_id)
		if not frame.local.has("chain_qualified"):
			problems.append(
				"伤害帧 %d 已进入传导阶段（步骤 %d）但缺少已捕获的传导资格 chain_qualified（不得默认成 false）"
				% [frame_id, step]
			)
			continue
		var qualified: Variant = frame.local["chain_qualified"]
		if typeof(qualified) != TYPE_BOOL:
			problems.append("伤害帧 %d 的传导资格 chain_qualified 类型非法：%s（必须为布尔）" % [
				frame_id, str(qualified),
			])
			continue
		if not bool(qualified):
			# 合法资格 false：普通（非属性）伤害、无实际伤害／完全防止、受伤时非横置。
			# `_capture_chain_qualification()` 只在不成立分支写 `chain_qualification_reason`，
			# **不写**任何资格成立专属上下文；若这些字段仍然存在，说明「已成立资格被单字段
			# 改成 false」或捕获数据自相矛盾（AUD-F4A-Q06-B）。不得因 false 是合法布尔值
			# 就跳过一致性检查；同时真实 false 路径没有这些键，仍按原语义恢复。
			for stale_key in QUALIFICATION_ONLY_CONTEXT_KEYS:
				if frame.local.has(stale_key):
					problems.append(
						"伤害帧 %d 的传导资格为 false，但仍保留资格成立时的固定上下文 %s（已提交资格事实与捕获上下文冲突）"
						% [frame_id, str(stale_key)]
					)
			continue
		if frame.local.has("chain_qualification_reason"):
			# 成立分支不写不成立原因；两者同时存在即捕获事实自相矛盾。
			problems.append(
				"伤害帧 %d 的传导资格成立却保留了不成立原因 chain_qualification_reason=%s（已提交资格事实冲突）"
				% [frame_id, str(frame.local["chain_qualification_reason"])]
			)
		# 资格成立：条件必需的固定上下文必须存在、类型正确且与已提交伤害一致。
		var applied: Variant = frame.local.get("applied_amount", null)
		var applied_value := -1
		if _is_integer_value(applied):
			applied_value = int(applied)
		if applied_value <= 0:
			problems.append("伤害帧 %d 的传导资格成立但已提交实际伤害 applied_amount 非法：%s" % [
				frame_id, str(applied),
			])
		var required_context := {
			"chain_origin_target_seat_id": _frame_target_seat(frame),
			"chain_source_seat_id": int(frame.source_seat_id),
			"chain_base_amount": applied_value,
		}
		for context_key in required_context.keys():
			if not frame.local.has(context_key):
				problems.append("伤害帧 %d 的传导资格成立但缺少必需固定上下文 %s" % [
					frame_id, str(context_key),
				])
				continue
			if not _is_integer_value(frame.local[context_key]):
				problems.append("伤害帧 %d 的固定上下文 %s 类型非法：%s（必须为整数）" % [
					frame_id, str(context_key), str(frame.local[context_key]),
				])
				continue
			if int(frame.local[context_key]) != int(required_context[context_key]):
				problems.append("伤害帧 %d 的固定上下文 %s 为 %d，与已提交伤害上下文 %d 不一致" % [
					frame_id, str(context_key),
					int(frame.local[context_key]), int(required_context[context_key]),
				])
		if not frame.local.has("chain_attribute"):
			problems.append("伤害帧 %d 的传导资格成立但缺少必需固定上下文 chain_attribute" % frame_id)
		elif not _is_integer_value(frame.local["chain_attribute"]):
			problems.append("伤害帧 %d 的固定上下文 chain_attribute 类型非法：%s（必须为整数）" % [
				frame_id, str(frame.local["chain_attribute"]),
			])
		else:
			var attribute := int(frame.local["chain_attribute"])
			if attribute != CardEnums.DamageAttribute.FIRE and attribute != CardEnums.DamageAttribute.THUNDER:
				problems.append("伤害帧 %d 的传导资格成立但传导属性非法：%d（只允许火／雷）" % [
					frame_id, attribute,
				])
			# AUD-F4A-Q06-A：固定属性必须与本帧**已提交的伤害属性**同源。火→雷单字段改写
			# 仍是合法枚举，但不能与已提交伤害及捕获上下文冲突；不能仅验证属性属于火／雷。
			var frame_attribute: Variant = frame.local.get("attribute", null)
			if not _is_integer_value(frame_attribute):
				problems.append(
					"伤害帧 %d 的固定属性 chain_attribute 无法与本帧伤害属性核对：本帧 attribute 缺失或类型非法（%s）"
					% [frame_id, str(frame_attribute)]
				)
			elif int(frame_attribute) != attribute:
				problems.append(
					"伤害帧 %d 的固定属性 chain_attribute=%d 与本帧已提交伤害属性 attribute=%d 不一致"
					% [frame_id, attribute, int(frame_attribute)]
				)
		if not frame.local.has("chain_card_id"):
			problems.append("伤害帧 %d 的传导资格成立但缺少必需固定上下文 chain_card_id" % frame_id)
		elif not _is_integer_value(frame.local["chain_card_id"]):
			problems.append("伤害帧 %d 的固定上下文 chain_card_id 类型非法：%s（必须为整数）" % [
				frame_id, str(frame.local["chain_card_id"]),
			])
		else:
			# AUD-F4A-Q06-C：固定牌引用必须与本帧**已提交的牌引用**一致。`-1`（合法无实体牌）
			# 与现存实体 ID 之间不能单字段漂移；「整数类型合法」或「实体存在」都不等于引用一致。
			var frame_card_id: Variant = frame.local.get("card_id", null)
			if not _is_integer_value(frame_card_id):
				problems.append(
					"伤害帧 %d 的固定牌引用 chain_card_id 无法与本帧牌引用核对：本帧 card_id 缺失或类型非法（%s）"
					% [frame_id, str(frame_card_id)]
				)
			elif int(frame_card_id) != int(frame.local["chain_card_id"]):
				problems.append(
					"伤害帧 %d 的固定牌引用 chain_card_id=%d 与本帧已提交牌引用 card_id=%d 不一致"
					% [frame_id, int(frame.local["chain_card_id"]), int(frame_card_id)]
				)
	return problems


## 帧的目标席位：优先使用显式 target_seat_id()，否则取单目标数组首元素。
static func _frame_target_seat(frame: RefCounted) -> int:
	if frame == null:
		return -1
	if frame.has_method("target_seat_id"):
		return int(frame.target_seat_id())
	var targets: Array = Array(frame.target_seat_ids)
	if targets.is_empty():
		return -1
	return int(targets[0])


## 持久化整数判定：接受 int 与等值 float（JSON 往返），拒绝字符串／布尔／空值等非整数。
static func _is_integer_value(value: Variant) -> bool:
	match typeof(value):
		TYPE_INT:
			return true
		TYPE_FLOAT:
			return float(value) == floor(float(value))
		_:
			return false


static func Dict_duplicate(source: Variant) -> Dictionary:
	if source is Dictionary:
		return (source as Dictionary).duplicate(true)
	return {}


static func _scope_state_from_token(token: String) -> int:
	match token:
		"OPEN":
			return EffectScopeScript.State.OPEN
		"NULLIFIED":
			return EffectScopeScript.State.NULLIFIED
		"RESOLVED":
			return EffectScopeScript.State.RESOLVED
		"RESOLVED_NO_EFFECT":
			return EffectScopeScript.State.RESOLVED_NO_EFFECT
		"CANCELLED":
			return EffectScopeScript.State.CANCELLED
		_:
			return EffectScopeScript.State.OPEN
