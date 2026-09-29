## 步骤结果（结算帧执行一个步骤后的返回值）。
##
## 依据：B v1.0 第 6 章（执行栈顶帧的一个明确步骤；需要玩家选择时保存请求并返回 NEED_INPUT；
##       失败不能留下部分移动的区域状态）。
extends RefCounted

const STATUS_OK := &"OK"
const STATUS_NEED_INPUT := &"NEED_INPUT"
const STATUS_ERROR := &"ERROR"
const STATUS_SPEC_GAP := &"SPEC_GAP"

## 状态码。
var status: StringName = STATUS_OK
## 错误码；仅失败时非空。
var error_code: StringName = &""
## 说明。
var message: String = ""
## 需要答复的请求（status = NEED_INPUT 时非 null）。
var request: RefCounted = null


static func make_ok() -> RefCounted:
	var result: RefCounted = load("res://src/rules/settlement/step_result.gd").new()
	result.status = STATUS_OK
	return result


static func make_input(request: RefCounted) -> RefCounted:
	var result: RefCounted = load("res://src/rules/settlement/step_result.gd").new()
	result.status = STATUS_NEED_INPUT
	result.request = request
	return result


static func make_error(p_error_code: StringName, p_message: String) -> RefCounted:
	var result: RefCounted = load("res://src/rules/settlement/step_result.gd").new()
	result.status = STATUS_ERROR
	result.error_code = p_error_code
	result.message = p_message
	return result


static func make_spec_gap(p_message: String) -> RefCounted:
	var result: RefCounted = load("res://src/rules/settlement/step_result.gd").new()
	result.status = STATUS_SPEC_GAP
	result.error_code = &"SPEC_GAP"
	result.message = p_message
	return result


## 序列化。
func to_dict() -> Dictionary:
	return {
		"status": String(status),
		"error_code": String(error_code),
		"message": message,
		"has_request": request != null,
	}
