## 事件日志：按实际提交顺序记录有序事件。
##
## 依据：A v1.6 3.0.4 DK-04（洗牌必须写入日志，至少记录洗牌前的弃牌堆张数与洗牌后的主牌堆张数）、
##       DT-04（同种子同输入必须得到一致的日志）；B v1.0 第 3 章 Journal/记录模块、第 8 章。
##
## F1 只记录区域、洗牌与摸牌相关事件；回合/时机/结算深度等字段在后续批次扩展。
## 约束：事件不含帧时间、系统时间或计时器字段（A v1.6 7.3 DT-03）。
extends RefCounted

const EVENT_SESSION_CREATED := &"SESSION_CREATED"
const EVENT_ZONE_MOVE := &"ZONE_MOVE"
const EVENT_CARDS_DRAWN := &"CARDS_DRAWN"
const EVENT_DRAW_EMPTY := &"DRAW_EMPTY"
const EVENT_SHUFFLE := &"SHUFFLE"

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
			parts.append("%s=%s" % [key, str(record[key])])
		lines.append("%d %s %s" % [int(record["seq"]), str(record["type"]), " ".join(parts)])
	return lines
