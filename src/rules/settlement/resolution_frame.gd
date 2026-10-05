## 结算帧基类（ResolutionFrame）。
##
## 依据：B v1.0 第 4 章 ResolutionFrame 契约（递增帧 ID、帧类型、父帧 ID、流程步骤、来源、
##       目标序列、目标/询问游标、处理区牌 ID、局部结果、已处理触发集合；必须可序列化，
##       不能把闭包、协程对象或节点引用作为唯一恢复依据）、第 6 章结算模型（验证输入后执行
##       栈顶帧的一个明确步骤；产生插入结算时新帧压栈，原帧的步骤与游标保持不变；
##       子帧完成后弹栈回到父帧）。
##
## 实现约束：
## - 帧的「步骤」用整数游标表示，帧的全部可变状态都是可序列化的基础类型；
## - 帧不持有协程、不持有 Callable 作为唯一状态、不持有 Node；
## - 帧只通过 host（SessionKernel）提供的规则步骤改动权威状态。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const ChoiceRequestScript = preload("res://src/rules/settlement/choice_request.gd")

## 递增帧 ID。
var frame_id: int = -1
## 帧类型（F2Enums.FrameKind）。
var kind: int = F2Enums.FrameKind.TURN
## 父帧 ID；根帧为 -1。
var parent_frame_id: int = -1
## 当前步骤游标（帧内的流程步骤编号，从 0 开始）。
var step_cursor: int = 0
## 来源席位（谁发起的这次结算）；无来源为 -1。
var source_seat_id: int = -1
## 目标席位序列（结算顺序，已确定；结算期间不重排）。
var target_seat_ids: Array = []
## 目标游标：下一个待结算的目标在 target_seat_ids 中的下标。
var target_cursor: int = 0
## 本帧占用的处理区牌 ID。
var processing_card_ids: Array = []
## 局部结果（帧内结算过程的语义结果，如伤害数值、救援结果；只放基础类型）。
var local: Dictionary = {}
## 已处理的触发/时机集合（同一事件实例内不重复处理；A 2.12）。
var processed_tokens: Dictionary = {}
## 帧是否已结束。
var done: bool = false
## 帧结果标记（如 "dodged" / "damaged" / "rescued" / "died"），供父帧读取。
var result_code: StringName = &""
## 提供规则能力与权威状态的宿主（SessionKernel）。
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


## 初始化帧。子类在 _setup 里设置帧类型与游标。
func initialize(p_host: RefCounted) -> void:
	host = p_host
	_setup()


## 子类覆写：设置本帧的初始状态。
func _setup() -> void:
	pass


## 帧类型 Token。
func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


## 当前步骤的名称（用于日志、报告与快照；必须稳定可读）。
func step_name() -> String:
	return "STEP_%d" % step_cursor


## 执行一个步骤。返回 StepResult：
##   status = OK        本步骤已提交，可继续下一步（或帧已完成）
##   status = NEED_INPUT 需要玩家答复，request 非 null
##   status = ERROR / SPEC_GAP 明确失败
func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	var result: RefCounted = StepResultScript.new()
	result.error_code = &"FRAME_NOT_IMPLEMENTED"
	result.message = "结算帧未实现 step()：%s" % kind_token()
	result.status = StepResultScript.STATUS_ERROR
	return result


## 消费一次针对本帧的答复；由 host 在校验请求后调用。
## 返回 StepResult。
func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	var result: RefCounted = StepResultScript.new()
	result.error_code = &"FRAME_REJECTS_DECISION"
	result.message = "结算帧不接受答复：%s" % kind_token()
	result.status = StepResultScript.STATUS_ERROR
	return result


## 本帧的步骤与游标（可序列化清单，不含闭包与对象引用）。
func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"target_seat_ids": Array(target_seat_ids),
		"target_cursor": target_cursor,
		"processing_card_ids": Array(processing_card_ids),
		"processed_tokens": processed_tokens.duplicate(true),
		"done": done,
		"result_code": String(result_code),
		"local": _serializable_local(),
	}


## 帧内局部结果的确定性文本（键排序）。
func _serializable_local() -> Dictionary:
	var result := {}
	var keys: Array = local.keys()
	keys.sort()
	for key in keys:
		var value: Variant = local[key]
		if value is Array:
			result[String(key)] = Array(value)
		elif value is Dictionary:
			result[String(key)] = (value as Dictionary).duplicate(true)
		else:
			result[String(key)] = value
	return result


## 本帧发布的待答请求被规则越过（例如结算继续推进、该询问已作废）时的回调。
## 默认不做任何事；需要「重新发布询问」的帧必须覆写它，
## 否则会把已作废的 local["decision"] 当成有效答复消费。
func on_request_overtaken() -> void:
	pass


## 本帧是否应重新发布当前询问（请求被越过但尚未重新发布时由帧自行实现）。
## 默认否；「消费答复」步骤的帧必须覆写它，否则会把作废的答复当成有效答案。
func needs_reask() -> bool:
	return false


## 新建一个请求并登记到权威状态（唯一入口；保证 request_seq 递增与令牌一致）。
func make_request(p_kind: int) -> RefCounted:
	var request: RefCounted = ChoiceRequestScript.new()
	request.kind = p_kind
	request.frame_id = frame_id
	request.revision = int(host.state_revision())
	return request


## 供子类调用的便捷构造：把请求交给 host 发布（生成 ID、序号、令牌并写入权威状态）。
func publish_request(request: RefCounted) -> RefCounted:
	return host.publish_request(self, request)
