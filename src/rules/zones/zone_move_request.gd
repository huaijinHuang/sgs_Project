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
## 是否对**非本人观察者**遮蔽本次移动的实体牌关联（P-007 v1.1 变更 6 / B v1.2 14.6：
## 拼点的面朝下移牌在公开观察入口遮蔽实体 ID、牌名、花色、点数与宝物类型）。
## 权威完整日志与内部状态仍保存真实值；遮蔽只影响公共投影字段。
var masked_public_projection: bool = false

## ---- F4-A 增量（B v1.3.2 15.5 / 16.8 DEF-02：专属亮出池与实体标签的原子一致性）----
## 本次移动同时作用的专属池 ID；0 表示与池无关。
## 允许的模式：`create`（亮出进入处理区并登记池成员／标签，同一已提交步骤）、
## `take`（取牌：移牌、剩余成员删除与标签清除原子完成）、
## `extend`（五谷短牌堆重洗后，同一创建过程原子追加成员与标签）、
## `clear`（清池：移走剩余成员、清除标签并关闭池）。
var transient_pool_id: int = 0
## 池操作模式；&"" 表示无池操作。
var transient_pool_mode: StringName = &""
## `create` 模式的初始成员（升序）与归属信息。
var pool_initial_card_ids: Array = []
var pool_owner_frame_id: int = -1
var pool_source_card_id: int = -1
var pool_source_seat_id: int = -1
var pool_scope_id: int = -1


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
		"masked_public_projection": masked_public_projection,
		"transient_pool_id": transient_pool_id,
		"transient_pool_mode": String(transient_pool_mode),
	}
