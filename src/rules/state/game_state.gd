## 权威对局状态（单一状态源）。
##
## 依据：B v1.0 第 4 章 GameState（会话 ID、模式、玩家、区域、实体牌、计数器、标记、终局结果；
##       单一权威状态；所有引用可校验；不含 UI 节点）、第 2 章（唯一状态写入权威性）。
##
## 本类只承载数据；写入一律经 StateStore（唯一合法状态写入者）。
## F1 不含回合/阶段/终局字段：这些在 F2 起随 TurnMachine 与 VictoryService 增加，避免空占位。
extends RefCounted

const VersionDeclaration = preload("res://src/version_declaration.gd")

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
	}
