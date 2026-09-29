## 区域移动请求（B v1.0 第 5 章 move_cards 的输入）。
##
## 依据：B v1.0 第 5 章「move_cards：来源/目的区域、实体牌 ID、原因与当前上下文；
##       原子检查并移动；拒绝类型、归属或容量非法的操作；成功后生成事件与必要触发」。
extends RefCounted

## 来源区域 ID。
var source_zone_id: StringName = &""
## 目标区域 ID。
var target_zone_id: StringName = &""
## 待移动的实体牌 ID（同一请求内不得重复）。
var card_ids: Array[int] = []
## 移动原因，用于日志。
var reason: StringName = &"unspecified"
## 是否允许装备区同槽位顶替（A v1.6 2.5：同类型顶替旧装备，旧装备进入弃牌堆）。
## 默认不允许：F1 只提供区域层能力，实际「使用装备牌」的时机由后续批次决定。
var allow_equipment_replacement: bool = false
## 发起者席位；-1 表示系统/测试发起。
var actor_seat_id: int = -1
## 上下文（不参与 F1 结算，只随日志留存）。
var context: Dictionary = {}


## 便捷构造。
func setup(
	p_source_zone_id: StringName,
	p_target_zone_id: StringName,
	p_card_ids: Array,
	p_reason: StringName = &"unspecified",
	p_allow_equipment_replacement: bool = false
) -> void:
	source_zone_id = p_source_zone_id
	target_zone_id = p_target_zone_id
	card_ids = []
	for value in p_card_ids:
		card_ids.append(int(value))
	reason = p_reason
	allow_equipment_replacement = p_allow_equipment_replacement


## 序列化。
func to_dict() -> Dictionary:
	return {
		"source_zone_id": String(source_zone_id),
		"target_zone_id": String(target_zone_id),
		"card_ids": Array(card_ids),
		"reason": String(reason),
		"allow_equipment_replacement": allow_equipment_replacement,
		"actor_seat_id": actor_seat_id,
	}
