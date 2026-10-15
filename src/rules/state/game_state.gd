## 权威对局状态（单一状态源）。
##
## 依据：B v1.0 第 4 章 GameState（会话 ID、模式、玩家、区域、实体牌、计数器、标记、终局结果；
##       单一权威状态；所有引用可校验；不含 UI 节点）、第 2 章（唯一状态写入权威性）。
##
## 本类只承载数据；写入一律经 StateStore（唯一合法状态写入者）。
## F1 只含状态与区域字段；F2 增加回合状态、结算帧栈、待答请求与终局结果（B 第 4 章 GameState）。
extends RefCounted

const VersionDeclaration = preload("res://src/version_declaration.gd")
const TurnStateScript = preload("res://src/rules/state/turn_state.gd")

## 会话 ID。
var session_id: StringName = &""
## 是否为测试对局（GAP-008 / B 第 9 章：测试标识必须写入会话、快照与记录）。
var is_test_session: bool = false
## 内容清单版本。
var content_version: StringName = VersionDeclaration.CONTENT_VERSION
## 规则依据版本。
var ruleset_version: String = VersionDeclaration.RULESET_VERSION
## 架构依据版本。
var architecture_version: String = VersionDeclaration.ARCHITECTURE_VERSION
## 缺口记录版本。
var spec_gap_version: String = VersionDeclaration.SPEC_GAP_VERSION
## 架构审计编号。
var architecture_audit: String = VersionDeclaration.ARCHITECTURE_AUDIT
## 当前实施批次。
var batch: String = VersionDeclaration.BATCH
## 状态修订号：每次成功提交改变一次（B 第 5 章 submit_decision / move_cards 的状态修订号）。
var revision: int = 0
## 实体牌：instance_id -> CardInstance。
var cards: Dictionary = {}
## 区域：zone_id(StringName) -> ZoneState。
var zones: Dictionary = {}
## 席位：seat_id(int) -> PlayerState。
var players: Dictionary = {}

## ---- F2 增量（B v1.0 第 4 章 GameState：当前回合/阶段、终局结果）----
## 模式 ID（由模式配置表定义；A v1.6 5.4）。
var mode_id: StringName = &""
## 回合状态（当前回合角色、当前阶段、阶段内计数器）。
var turn: RefCounted = null
## 结算帧栈（F2ResolutionStack）；栈顶为当前正在执行的结算帧。
var frames: Array = []
## 结算帧 ID 计数器（递增，帧 ID 在会话内唯一）。
var next_frame_id: int = 0
## 待答请求（ChoiceRequest）；无待答请求时为 null。
var pending_request: RefCounted = null
## 请求序号计数器（递增，每次生成请求时 +1；用于过期与重复答复拒绝）。
var request_seq: int = 0
## 面向玩家的输入序号计数器（递增，每次成功消费答复时 +1；B 第 10 章去重）。
var input_seq: int = 0
## 终局结果；未结束为 null，结束后为 VictoryResult。
var victory: RefCounted = null

## ---- F3 增量（B v1.2 14.1：效果作用域）----
## 效果作用域表：scope_id -> EffectScope。原锦囊每个目标、每层无懈各有独立作用域。
## 与帧栈一样属于单一权威状态：帧只保存 scope_id 引用，不持有第二份作用域副本。
var effect_scopes: Dictionary = {}
## 作用域 ID 计数器（单调递增，会话内唯一）。
var next_scope_id: int = 0
## 延时锦囊的原始使用者锚点：card_instance_id -> seat_id（B 14.1：延时锦囊保存原始使用者席位
## 作为无懈询问来源；闪电传入下一角色判定区不重新声明使用，也不改写该锚点）。
var effect_origins: Dictionary = {}
## 酒增伤额度计数：键为 "turn=<回合序号>:seat=<席位>" 的字符串（A v1.8 / B 14.2）。
var jiu_boost_used: Dictionary = {}
## 本回合的阶段跳过标记（乐不思蜀跳过出牌阶段、兵粮寸断跳过摸牌阶段；A 2.5）。
var turn_skip_marks: Dictionary = {}
## 终局技术收尾状态（B v1.2 14.4：RUNNING / CLEANUP / FINISHED）。
## 0=RUNNING，1=CLEANUP，2=FINISHED；用 int 而非枚举，避免数据层依赖规则层。
var termination_state: int = 0
## 已发布的 GAME_FINISHED 日志是否已记录（14.4：完成技术清理后只记录一次）。
var game_finished_logged: bool = false

## ---- F4-A 增量（B v1.3.2 16.3 / 16.8）----
## 统一输入协议版本：请求与答复都必须携带并与本值一致，否则拒绝（跨协议答复不迁移）。
var protocol_version: String = VersionDeclaration.PROTOCOL_VERSION
## 会话内专属亮出池表：pool_id -> TransientPool（F4-A 五谷丰登；B 15.5 / 16.8 DEF-02）。
var transient_pools: Dictionary = {}
## 池 ID 计数器（单调递增，会话内唯一；0 保留为「无池」）。
var next_pool_id: int = 0
## Story round boundary; flipped turns count, dead seats are removed.
var story_runtime: Dictionary = {}


## 取专属池；不存在返回 null。
func transient_pool(pool_id: int) -> RefCounted:
	if transient_pools.has(pool_id):
		return transient_pools[pool_id]
	return null


## 建立回合状态对象（幂等）。
func ensure_turn_state() -> RefCounted:
	if turn == null:
		turn = TurnStateScript.new()
	return turn


## 取区域；不存在返回 null。
func zone(zone_id: StringName) -> RefCounted:
	if zones.has(zone_id):
		return zones[zone_id]
	return null


## 取实体牌；不存在返回 null。
func card(instance_id: int) -> RefCounted:
	if cards.has(instance_id):
		return cards[instance_id]
	return null


## 取席位；不存在返回 null。
func player(seat_id: int) -> RefCounted:
	if players.has(seat_id):
		return players[seat_id]
	return null


## 区域 ID 升序列表（字符串形式，保证比较顺序确定）。
func zone_id_list() -> Array:
	var result: Array = []
	for key in zones.keys():
		result.append(String(key))
	result.sort()
	return result


## 实体牌 ID 升序列表。
func card_id_list() -> Array:
	var result: Array[int] = []
	for key in cards.keys():
		result.append(int(key))
	result.sort()
	return result


## 席位 ID 升序列表。
func seat_id_list() -> Array:
	var result: Array[int] = []
	for key in players.keys():
		result.append(int(key))
	result.sort()
	return result


## 存活席位 ID 升序列表（A v1.6 2.9：阵亡角色不再参与任何结算）。
func alive_seat_id_list() -> Array:
	var result: Array[int] = []
	for key in players.keys():
		var player: RefCounted = players[key]
		if player.alive:
			result.append(int(key))
	result.sort()
	return result


## 存活且非濒死的席位 ID 升序列表。
func active_seat_id_list() -> Array:
	var result: Array[int] = []
	for key in players.keys():
		var player: RefCounted = players[key]
		if player.alive and not player.dying:
			result.append(int(key))
	result.sort()
	return result


## 取效果作用域；不存在返回 null。
func scope(scope_id: int) -> RefCounted:
	if effect_scopes.has(scope_id):
		return effect_scopes[scope_id]
	return null


## 会话是否已产生终局结果。
func is_finished() -> bool:
	return victory != null


## 会话标识（供快照与报告）。
func to_session_dict() -> Dictionary:
	return {
		"session_id": String(session_id),
		"is_test_session": is_test_session,
		"content_version": String(content_version),
		"ruleset_version": ruleset_version,
		"architecture_version": architecture_version,
		"spec_gap_version": spec_gap_version,
		"architecture_audit": architecture_audit,
		"batch": batch,
		"revision": revision,
		"card_count": cards.size(),
		"zone_count": zones.size(),
		"seat_count": players.size(),
		"mode_id": String(mode_id),
		"frame_depth": frames.size(),
		"has_pending_request": pending_request != null,
		"finished": victory != null,
	}
