## 终局结果（胜负结算输出）。
##
## 依据：A v1.6 2.3（胜负结算输出：获胜阵营、获胜阵营的存活成员列表、全员身份揭示、
##       终局原因编号）、5.3.4（胜负策略必须能输出面向玩家的胜利条件文案）；
##       B v1.0 第 3 章 VictoryService（在 A 指定的死亡结算完成点调用可插拔胜负策略）。
extends RefCounted

## 是否已结束。
var finished: bool = false
## 获胜阵营 ID；未结束为空。
var winning_camp: StringName = &""
## 获胜阵营的存活成员席位（升序）；全员阵亡时为空数组。
var surviving_members: Array = []
## 全员身份揭示（供复盘界面）：元素为 {seat_id, identity_id, camp_id}，按 seat_id 升序。
var revealed_identities: Array = []
## 终局原因编号（对应 A v1.6 2.3 判定表序号 1..4；未结束为 0）。
var reason_code: int = 0
## 终局原因文案。
var reason_text: String = ""
## 使用的胜负策略 ID。
var strategy_id: StringName = &""
## 触发判定的席位（完成阵亡结算的角色）。
var trigger_seat_id: int = -1


## 序列化。
func to_dict() -> Dictionary:
	return {
		"finished": finished,
		"winning_camp": String(winning_camp),
		"surviving_members": Array(surviving_members),
		"revealed_identities": revealed_identities.duplicate(true),
		"reason_code": reason_code,
		"reason_text": reason_text,
		"strategy_id": String(strategy_id),
		"trigger_seat_id": trigger_seat_id,
	}


## 简短文本。
func to_line() -> String:
	if not finished:
		return "finished=false"
	return "finished=true camp=%s reason=%d members=%s text=%s" % [
		String(winning_camp), reason_code, str(surviving_members), reason_text,
	]
