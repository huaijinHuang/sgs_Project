## 推进结果（advance_until_boundary 的返回值）。
##
## 依据：B v1.0 第 5 章 advance_until_boundary（可配置的计算步数预算；返回 NEED_INPUT、
##       FINISHED、SPEC_GAP、ERROR 或 BUDGET_YIELD；预算耗尽只让出执行，不产生胜负）、
##       第 6 章（需要玩家选择时保存 ChoiceRequest 并返回；规则不占用线程等待真人）。
extends RefCounted

const ERROR_NONE := &""

## 状态码。
const STATUS_NEED_INPUT := &"NEED_INPUT"      ## 需要玩家答复
const STATUS_FINISHED := &"FINISHED"          ## 对局已结束
const STATUS_BUDGET_YIELD := &"BUDGET_YIELD"  ## 步数预算耗尽，让出执行
const STATUS_SPEC_GAP := &"SPEC_GAP"          ## 遇到规范未定义的实际规则边界
const STATUS_ERROR := &"ERROR"                ## 规则或数据错误

## 状态码 Token（供报告）。
const STATUS_TOKENS := ["NEED_INPUT", "FINISHED", "BUDGET_YIELD", "SPEC_GAP", "ERROR"]

## 本次推进后的状态。
var status: StringName = STATUS_NEED_INPUT
## 错误码；仅 STATUS_ERROR / STATUS_SPEC_GAP 时非空。
var error_code: StringName = ERROR_NONE
## 说明。
var message: String = ""
## 本次推进执行并提交的步骤数。
var steps: int = 0
## 推进前后的状态修订号与事件序号。
var revision: int = 0
var journal_seq: int = 0
## 需要答复的请求（status = NEED_INPUT 时非 null）。
var request: RefCounted = null
## 终局结果（status = FINISHED 时非 null）。
var victory: RefCounted = null


## 是否已结束。
func is_finished() -> bool:
	return status == STATUS_FINISHED


## 是否需要输入。
func needs_input() -> bool:
	return status == STATUS_NEED_INPUT


## 是否正常停下（需要输入或已结束）。
func is_boundary() -> bool:
	return status == STATUS_NEED_INPUT or status == STATUS_FINISHED


## 序列化。
func to_dict() -> Dictionary:
	return {
		"status": String(status),
		"error_code": String(error_code),
		"message": message,
		"steps": steps,
		"revision": revision,
		"journal_seq": journal_seq,
		"request_id": String(request.request_id) if request != null else "",
		"finished": victory != null,
	}


## 简短文本（供日志与证据输出）。
func to_line() -> String:
	var parts := PackedStringArray()
	parts.append("status=%s" % String(status))
	parts.append("steps=%d" % steps)
	parts.append("rev=%d" % revision)
	parts.append("journal=%d" % journal_seq)
	if request != null:
		parts.append("| %s" % request.to_line())
	if victory != null:
		parts.append("| victory %s" % victory.to_line())
	if message != "":
		parts.append("| %s" % message)
	return " ".join(parts)
