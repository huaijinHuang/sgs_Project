## 区域状态：一个有序的区域对象。
##
## 依据：A v1.6 2.4（一张牌在同一时刻只能处于一个区域）、3.0.4 DK-01/DK-05/DK-08；
##       B v1.0 第 4 章 ZoneState（区域 ID、种类、所属角色或场外来源、实体牌的明确次序）。
##
## 次序约定：card_ids[0] 为「堆顶/队首」，新进入的牌追加到末尾。
##   - 主牌堆：摸牌统一从索引 0 取（A v1.6 2.4「摸牌统一从主牌堆顶取」）。
##   - 弃牌堆/处理区/角色区域：进入顺序即列表顺序，末尾为最近进入。
##
## 容量策略不写在这里：装备区四槽位与宝物区无上限由 ZoneService 按定义类型判定
## （容量与类型都是区域规则，不是存储结构）。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")

## 区域 ID。
var zone_id: StringName = &""
## 区域种类，CardEnums.ZoneKind。
var kind: int = -1
## 归属席位；-1 表示无归属（主牌堆、弃牌堆、处理区、场外牌堆）。
var owner_seat_id: int = -1
## 场外牌堆的来源标识；仅种类为 OUT_OF_GAME 时使用。
var source_id: StringName = &""
## 有序实体牌列表。
var card_ids: Array[int] = []


## 初始化区域。
func setup(
	p_zone_id: StringName,
	p_kind: int,
	p_owner_seat_id: int = -1,
	p_source_id: StringName = &""
) -> void:
	zone_id = p_zone_id
	kind = p_kind
	owner_seat_id = p_owner_seat_id
	source_id = p_source_id
	card_ids = []


## 区域内的牌数。
func size() -> int:
	return card_ids.size()


## 是否为空。
func is_empty() -> bool:
	return card_ids.is_empty()


## 是否包含该实体牌。
func has_card(card_id: int) -> bool:
	return card_ids.has(card_id)


## 实体牌的下标；不存在返回 -1。
func index_of(card_id: int) -> int:
	return card_ids.find(card_id)


## 堆顶/队首的实体牌；空区域返回 -1。
func top_card_id() -> int:
	if card_ids.is_empty():
		return -1
	return card_ids[0]


## 从堆顶/队首取出若干张（不改动区域内容，仅返回副本）。
func peek_top(count: int) -> Array[int]:
	var result: Array[int] = []
	var limit: int = mini(count, card_ids.size())
	for index in range(limit):
		result.append(card_ids[index])
	return result


## 追加一张牌到末尾。
func append_card(card_id: int) -> void:
	card_ids.append(card_id)


## 在指定下标插入。
func insert_card(index: int, card_id: int) -> void:
	card_ids.insert(index, card_id)


## 移除一张牌；成功返回 true。
func remove_card(card_id: int) -> bool:
	var index: int = card_ids.find(card_id)
	if index < 0:
		return false
	card_ids.remove_at(index)
	return true


## 有序列表副本。
func card_ids_copy() -> Array[int]:
	var result: Array[int] = []
	result.assign(card_ids)
	return result


## 序列化。
func to_dict() -> Dictionary:
	return {
		"zone_id": String(zone_id),
		"kind": kind,
		"kind_label": CardEnums.zone_kind_label(kind),
		"owner_seat_id": owner_seat_id,
		"source_id": String(source_id),
		"card_ids": Array(card_ids),
		"size": card_ids.size(),
	}
