## 席位（角色）状态 —— F1 所需的最小字段。
##
## 依据：A v1.6 2.4（角色区域指手牌、装备区、宝物区、判定区四个区域）；
##       B v1.0 第 4 章 PlayerState（席位 ID、所属区域等）。
##
## 本批只建立「席位 ↔ 四个角色区域」的关联；武将、身份、阵营、势力、体力与技能字段
## 属于 F2/F3 的范围，不在 F1 中创建没有实际用途的占位字段。
extends RefCounted

const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")

## 席位 ID。
var seat_id: int = -1
## 席位的显示标签（F1 只用「测试席位N」这类标签；正式武将内容由需求方提供）。
var label: StringName = &""
## 手牌区 ID。
var hand_zone_id: StringName = &""
## 装备区 ID。
var equipment_zone_id: StringName = &""
## 宝物区 ID。
var treasure_zone_id: StringName = &""
## 判定区 ID。
var judgment_zone_id: StringName = &""


## 初始化席位与四个角色区域 ID。
func setup(p_seat_id: int, p_label: StringName) -> void:
	seat_id = p_seat_id
	label = p_label
	hand_zone_id = ZoneIds.hand(p_seat_id)
	equipment_zone_id = ZoneIds.equipment(p_seat_id)
	treasure_zone_id = ZoneIds.treasure(p_seat_id)
	judgment_zone_id = ZoneIds.judgment(p_seat_id)


## 四个角色区域 ID。
func character_zone_ids() -> Array:
	return [
		hand_zone_id, equipment_zone_id, treasure_zone_id, judgment_zone_id,
	]


## 序列化。
func to_dict() -> Dictionary:
	return {
		"seat_id": seat_id,
		"label": String(label),
		"hand_zone_id": String(hand_zone_id),
		"equipment_zone_id": String(equipment_zone_id),
		"treasure_zone_id": String(treasure_zone_id),
		"judgment_zone_id": String(judgment_zone_id),
	}
