## 区域移动计划：校验全部通过后提交给 StateStore 的唯一变更描述。
##
## 依据：B v1.0 第 5 章 move_cards（原子检查并移动）、第 6 章第 2 条
##       （步骤内先完成合法性检查，再提交状态变化与对应事件；失败不能留下部分移动的区域状态）。
##
## 设计要点：ZoneService 先完成全部校验并构造计划，StateStore 再一次性提交；
## 提交阶段不再做「可能失败」的判断，因此不会出现「牌已离手但未入区」的中间状态。
extends RefCounted

## 来源区域。
var source_zone_id: StringName = &""
## 目标区域。
var target_zone_id: StringName = &""
## 按顺序移入目标区域的实体牌。
var moved_card_ids: Array[int] = []
## 被顶替下来、需要移入 displaced_target_zone_id 的实体牌（装备区顶替，A v1.6 2.5）。
var displaced_card_ids: Array[int] = []
## 被顶替牌的处置区域（弃牌堆）。
var displaced_target_zone_id: StringName = &""
## 移动原因（用于日志，不参与结算）。
var reason: StringName = &"unspecified"
## 发起者席位；-1 表示系统/测试发起。
var actor_seat_id: int = -1

## ---- F4-A 增量（B v1.3.2 15.5 / 16.8 DEF-02）----
## 与本次移动原子提交的专属池操作。
var transient_pool_id: int = 0
var transient_pool_mode: StringName = &""
var pool_initial_card_ids: Array = []
var pool_owner_frame_id: int = -1
var pool_source_card_id: int = -1
var pool_source_seat_id: int = -1
var pool_scope_id: int = -1


## 序列化（供日志与排查）。
func to_dict() -> Dictionary:
	return {
		"source_zone_id": String(source_zone_id),
		"target_zone_id": String(target_zone_id),
		"moved_card_ids": Array(moved_card_ids),
		"displaced_card_ids": Array(displaced_card_ids),
		"displaced_target_zone_id": String(displaced_target_zone_id),
		"reason": String(reason),
		"actor_seat_id": actor_seat_id,
		"transient_pool_id": transient_pool_id,
		"transient_pool_mode": String(transient_pool_mode),
	}
