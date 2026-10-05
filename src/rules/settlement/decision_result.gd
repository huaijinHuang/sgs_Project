## 决策结果（DecisionInput 的校验与消费结果）。
##
## 依据：B v1.0 第 4 章 DecisionInput（输入序号、请求 ID、角色 ID、动作种类、
##       选择的牌/目标/选项）、第 5 章 submit_decision（合法答复被消费一次并推进状态修订号；
##       非法或过期答复被拒绝，当前请求保留）、第 6 章第 5 条、第 10 章（去重与过期拒绝）。
extends RefCounted

## 错误码。语义明确，便于测试逐条断言。
const ERROR_NONE := &""
const ERROR_NO_SESSION := &"NO_SESSION"
const ERROR_NO_PENDING_REQUEST := &"NO_PENDING_REQUEST"
const ERROR_WRONG_SEAT := &"WRONG_SEAT"
const ERROR_STALE_REQUEST_ID := &"STALE_REQUEST_ID"
const ERROR_STALE_REVISION := &"STALE_REVISION"
const ERROR_STALE_TOKEN := &"STALE_TOKEN"
const ERROR_ALREADY_ANSWERED := &"ALREADY_ANSWERED"
const ERROR_WRONG_KIND := &"WRONG_KIND"
const ERROR_MALFORMED_INPUT := &"MALFORMED_INPUT"
const ERROR_CARD_NOT_CANDIDATE := &"CARD_NOT_CANDIDATE"
const ERROR_TARGET_NOT_CANDIDATE := &"TARGET_NOT_CANDIDATE"
const ERROR_COUNT_OUT_OF_RANGE := &"COUNT_OUT_OF_RANGE"
const ERROR_OPTION_NOT_CANDIDATE := &"OPTION_NOT_CANDIDATE"
const ERROR_SEAT_NOT_ALIVE := &"SEAT_NOT_ALIVE"
const ERROR_RULE_REJECTED := &"RULE_REJECTED"
const ERROR_NO_ACTIVE_FRAME := &"NO_ACTIVE_FRAME"
## F4-A：协议与会话校验（B v1.3.2 16.3／16.4）。
const ERROR_PROTOCOL_MISMATCH := &"PROTOCOL_MISMATCH"
const ERROR_CROSS_SESSION := &"CROSS_SESSION"

## 是否被接受。
var accepted: bool = false
## 错误码；接受时为空。
var error_code: StringName = ERROR_NONE
## 说明。
var message: String = ""
## 被消费的请求 ID。
var request_id: StringName = &""
## 被消费的请求序号。
var request_seq: int = 0
## 提交输入的席位。
var seat_id: int = -1
## 提交前后的状态修订号与输入序号。
var revision_before: int = 0
var revision_after: int = 0
var input_seq: int = 0
## 答复声明的依据修订号（`based_on_revision`／兼容字段 `revision` 的显式映射结果）。
var based_on_revision: int = 0

## 规范化后的语义选择（只记录语义选择，不记录像素或动画时长；A v1.6 7.4）。
## {
##   "kind": String,
##   "action_kind": String, "card_id": int, "card_ids": Array[int], "targets": Array[int],
##   "option": String, "pass": bool
## }
var decision: Dictionary = {}


## 标记为拒绝。
func reject(p_error_code: StringName, p_message: String, p_revision: int) -> void:
	accepted = false
	error_code = p_error_code
	message = p_message
	revision_before = p_revision
	revision_after = p_revision


## 标记为接受。
func accept(p_request_id: StringName, p_request_seq: int, p_seat_id: int) -> void:
	accepted = true
	error_code = ERROR_NONE
	message = ""
	request_id = p_request_id
	request_seq = p_request_seq
	seat_id = p_seat_id


## 序列化。
func to_dict() -> Dictionary:
	return {
		"accepted": accepted,
		"error_code": String(error_code),
		"message": message,
		"request_id": String(request_id),
		"request_seq": request_seq,
		"seat_id": seat_id,
		"revision_before": revision_before,
		"revision_after": revision_after,
		"based_on_revision": based_on_revision,
		"input_seq": input_seq,
		"decision": decision.duplicate(true),
	}
