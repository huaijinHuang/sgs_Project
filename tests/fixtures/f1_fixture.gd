## 测试夹具：为 F1 测试套件提供一致的会话与内容装配。
##
## 依据：A v1.6 7.8（分层测试）；B v1.0 第 9 章（测试入口与正式入口隔离）、第 11 章 F1。
##
## 测试一律经 create_default_test_session（专用测试入口）建立会话：
## 它会加载显式标记的测试宝物数据、写入测试会话标识，并照常执行 160 张牌表与区域类型校验。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ContentLoaderScript = preload("res://src/data/content_loader.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const GameSessionScript = preload("res://src/rules/state/game_session.gd")

## F1 测试使用的默认种子。
const DEFAULT_SEED := 20260929
## F1 测试使用的默认席位数（F1 只建立角色区域，不解释身份配置）。
const DEFAULT_SEATS := 4


## 加载内容（include_test_fixture=true 时含测试宝物）。
static func load_content(include_test_fixture: bool) -> Dictionary:
	var errors := PackedStringArray()
	var content := ContentLoaderScript.load_f1_content(include_test_fixture, errors)
	content["load_errors"] = errors
	return content


## 建立一个测试会话；失败时返回的会话 ready 为 false，可由用例断言失败原因。
static func new_test_session(seed_value: int = DEFAULT_SEED, seat_count: int = DEFAULT_SEATS) -> RefCounted:
	var session: RefCounted = GameSessionScript.new()
	session.create_default_test_session(seed_value, seat_count)
	return session


## 建立一个正式会话（用于验证正式入口拒绝测试内容等行为）。
static func new_formal_session(seed_value: int = DEFAULT_SEED, seat_count: int = DEFAULT_SEATS) -> RefCounted:
	var session: RefCounted = GameSessionScript.new()
	session.create_default_session(seed_value, seat_count)
	return session


## 在主牌堆中按牌名取实体牌 ID。
static func instance_ids_by_definition(instances: Array, definition_id: StringName) -> Array:
	var result: Array = []
	for instance in instances:
		if instance.definition_id == definition_id:
			result.append(instance.instance_id)
	result.sort()
	return result


## 按大类取实体牌 ID。
static func instance_ids_by_class(instances: Array, catalog: RefCounted, card_class: int) -> Array:
	var result: Array = []
	for instance in instances:
		if catalog.card_class_of(instance.definition_id) == card_class:
			result.append(instance.instance_id)
	result.sort()
	return result


## 按装备位取实体牌 ID。
static func instance_ids_by_slot(instances: Array, catalog: RefCounted, slot: int) -> Array:
	var result: Array = []
	for instance in instances:
		if catalog.equip_slot_of(instance.definition_id) == slot:
			result.append(instance.instance_id)
	result.sort()
	return result


## 按花色与点数取实体牌 ID。
static func instance_id_by_face(
	instances: Array, definition_id: StringName, suit: int, rank: int
) -> int:
	for instance in instances:
		if instance.definition_id == definition_id and instance.suit == suit and instance.rank == rank:
			return instance.instance_id
	return -1


## 取某位席位的第一个手牌 ID；空手牌返回 -1。
static func hand_zone_ids(session: RefCounted, seat_id: int) -> Array:
	return session.zones.cards_in(ZoneIds.hand(seat_id))
