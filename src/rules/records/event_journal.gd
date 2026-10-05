## 事件日志：按实际提交顺序记录有序事件。
##
## 依据：A v1.6 3.0.4 DK-04（洗牌必须写入日志，至少记录洗牌前的弃牌堆张数与洗牌后的主牌堆张数）、
##       DT-04（同种子同输入必须得到一致的日志）；B v1.0 第 3 章 Journal/记录模块、第 8 章。
##
## F1 只记录区域、洗牌与摸牌相关事件；F2 起增加回合、阶段、动作、结算、濒死、死亡与胜负事件。
## 约束：事件不含帧时间、系统时间或计时器字段（A v1.6 7.3 DT-03）。
extends RefCounted

const EVENT_SESSION_CREATED := &"SESSION_CREATED"
const EVENT_ZONE_MOVE := &"ZONE_MOVE"
const EVENT_CARDS_DRAWN := &"CARDS_DRAWN"
const EVENT_DRAW_EMPTY := &"DRAW_EMPTY"
const EVENT_SHUFFLE := &"SHUFFLE"

## ---- F2 增量事件类型（B v1.0 第 4 章 RuleEvent：时机、帧及父帧、结果、可见性范围）----
const EVENT_SESSION_STARTED := &"SESSION_STARTED"
const EVENT_TURN_STARTED := &"TURN_STARTED"
const EVENT_TURN_ENDED := &"TURN_ENDED"
const EVENT_PHASE_STARTED := &"PHASE_STARTED"
const EVENT_PHASE_ENDED := &"PHASE_ENDED"
const EVENT_PHASE_ACTION := &"PHASE_ACTION"
const EVENT_ON_DRAW := &"ON_DRAW"
const EVENT_FRAME_PUSHED := &"FRAME_PUSHED"
const EVENT_FRAME_POPPED := &"FRAME_POPPED"
const EVENT_CARD_USED := &"CARD_USED"
const EVENT_CARD_USE_FINISHED := &"CARD_USE_FINISHED"
const EVENT_CARD_RESPONDED := &"CARD_RESPONDED"
const EVENT_SLASH_STARTED := &"SLASH_STARTED"
const EVENT_SLASH_DECLINED := &"SLASH_DECLINED"
const EVENT_SLASH_DODGED := &"SLASH_DODGED"
const EVENT_CHOICE_REQUESTED := &"CHOICE_REQUESTED"
const EVENT_DECISION_ACCEPTED := &"DECISION_ACCEPTED"
const EVENT_REQUEST_OVERTAKEN := &"REQUEST_OVERTAKEN"
const EVENT_DAMAGE_STARTED := &"DAMAGE_STARTED"
## 时机事件（B v1.0 第 7 章时机表；本批只登记伤害相关时机）。
## 说明：本批没有任何防止伤害的来源（技能属 F3），因此不登记 DAMAGE_PREVENTED 事件，
## 避免留下永远不会产生的事件类型；F3 引入防止伤害机制时再一并扩展。
const EVENT_DAMAGE_APPLIED := &"DAMAGE_APPLIED"
const EVENT_DAMAGE_TIMING := &"DAMAGE_TIMING"
const EVENT_HEALTH_RECOVERED := &"HEALTH_RECOVERED"
const EVENT_DYING_STARTED := &"DYING_STARTED"
const EVENT_DYING_ASK := &"DYING_ASK"
const EVENT_DYING_RESCUED := &"DYING_RESCUED"
const EVENT_DYING_FAILED := &"DYING_FAILED"
const EVENT_RESCUE_DECLINED := &"RESCUE_DECLINED"
const EVENT_CHARACTER_DIED := &"CHARACTER_DIED"
const EVENT_ON_DEATH := &"ON_DEATH"
const EVENT_IDENTITY_REVEALED := &"IDENTITY_REVEALED"
const EVENT_DEATH_REWARD := &"DEATH_REWARD"
const EVENT_DEATH_DISCARD := &"DEATH_DISCARD"
const EVENT_HAND_DISCARDED := &"HAND_DISCARDED"
const EVENT_GAME_FINISHED := &"GAME_FINISHED"
const EVENT_VICTORY_CHECK := &"VICTORY_CHECK"
const EVENT_ACTION_REJECTED := &"ACTION_REJECTED"

## 有序事件列表。
var events: Array = []


## 追加一条事件，自动分配递增序号。
func append(event_type: StringName, payload: Dictionary) -> Dictionary:
	var record := {"seq": events.size() + 1, "type": String(event_type)}
	for key in payload.keys():
		record[key] = payload[key]
	events.append(record)
	return record


## 事件数量。
func size() -> int:
	return events.size()


## 最近一条事件；为空返回空字典。
func last() -> Dictionary:
	if events.is_empty():
		return {}
	return events[events.size() - 1]


## 按类型筛选事件。
func by_type(event_type: StringName) -> Array:
	var result: Array = []
	for record in events:
		if str(record.get("type", "")) == String(event_type):
			result.append(record)
	return result


## 清空（仅供测试装配使用）。
func clear() -> void:
	events = []


## 确定性文本投影，便于比较两次运行的日志是否一致（DT-04）。
func to_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for record in events:
		var keys: Array = []
		for key in record.keys():
			if String(key) != "seq" and String(key) != "type":
				keys.append(String(key))
		keys.sort()
		var parts := PackedStringArray()
		for key in keys:
			parts.append("%s=%s" % [key, _stable_text(record[key])])
		lines.append("%d %s %s" % [int(record["seq"]), str(record["type"]), " ".join(parts)])
	return lines


## Snapshot decoding sorts dictionary keys. Nested display must not depend on insertion order.
static func _stable_text(value: Variant) -> String:
	if value is Dictionary or value is Array:
		return JSON.stringify(value, "", true, true)
	return str(value)
