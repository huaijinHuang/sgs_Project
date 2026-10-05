## 效果结算帧（EffectFrame）—— 承载「单效果、可交互」的牌效推进。
##
## 依据：B v1.2 第 6 章（新帧压入栈顶，原帧的步骤与游标保持不变；始终先完成新帧）、
##       A v1.8 2.6 第 5 步（逐目标：当前目标的牌效及其插入结算先完整完成）。
##
## 用途：把「需要多步交互」的牌效交给独立的帧执行，使父帧（牌使用帧 / 锦囊逐目标帧）
## 的步骤与游标保持不变；交互处理器在自己的 step() 里读取子帧结果。
## 处理器实例由父帧构造并放入 local["handler"]。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const EffectHandlerScript = preload("res://src/rules/effects/effect_handler.gd")

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.CARD_USE
var parent_frame_id: int = -1
var step_cursor: int = 0
var source_seat_id: int = -1
var target_seat_ids: Array = []
var target_cursor: int = 0
var processing_card_ids: Array = []
var local: Dictionary = {}
var processed_tokens: Dictionary = {}
var done: bool = false
var result_code: StringName = &""
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


func initialize(p_host: RefCounted) -> void:
	host = p_host
	if target_seat_ids.is_empty():
		target_seat_ids.assign(local.get("targets", []))


func kind_token() -> String:
	return "EFFECT"


func step_name() -> String:
	if done:
		return "EFFECT_DONE"
	return "EFFECT_STEP_%d" % step_cursor


## 本帧承载的处理器。
func handler() -> RefCounted:
	return local.get("handler", null)


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	var current: RefCounted = handler()
	if current == null:
		done = true
		result_code = &"effect_no_handler"
		return StepResultScript.make_ok()
	# 子帧（选择帧 / 判定帧 / 杀帧等）仍在栈顶时不得重新进入处理器步骤。
	if not host.top_frame_is(self):
		return StepResultScript.make_ok()
	if current.done:
		done = true
		result_code = &"effect_finished"
		return StepResultScript.make_ok()
	if current.waiting:
		current.waiting = false
	var status: int = current.step()
	step_cursor += 1
	if current.error_code != &"":
		return StepResultScript.make_error(current.error_code, current.error_message)
	if status == EffectHandlerScript.StepStatus.ERROR:
		return StepResultScript.make_error(&"EFFECT_STEP_ERROR", "牌效处理器返回错误")
	if current.done:
		done = true
		result_code = &"effect_finished"
		return StepResultScript.make_ok()
	if status == EffectHandlerScript.StepStatus.WAIT:
		return StepResultScript.make_ok()
	# DONE 但处理器尚未标记完成：下一轮继续（处理器仍可继续推进）。
	return StepResultScript.make_ok()


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	var current: RefCounted = handler()
	if current != null:
		return current.handle_decision(decision_input)
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "效果帧不接受答复")


func on_request_overtaken() -> void:
	var current: RefCounted = handler()
	if current != null:
		current.on_request_overtaken()


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"handler_done": bool(handler().done) if handler() != null else true,
		"local": local.duplicate(true),
	}
