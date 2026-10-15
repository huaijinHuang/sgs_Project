## 多目标效果帧（MultiEffectFrame）—— 无锦囊无懈窗口的牌效逐目标结算。
##
## 依据：A v1.8 2.6（使用牌的标准流程：锦囊无懈窗口只属于**锦囊牌**——「锦囊无懈窗口」；
##       基本牌不产生锦囊无懈窗口，例如杀由闪响应抵消）、2.9（桃在濒死结算中对其使用）、
##       B v1.2 14.1（逐目标无懈只针对锦囊牌）、第 6 章（新帧压入栈顶，原帧游标保持不变）。
##
## 用途：基本牌（桃／酒／无中生有以外的自身效果牌、南蛮以外）与不需要无懈窗口的
## 多目标牌效，逐目标按 A 2.6 的目标顺序结算，每个目标的牌效与插入结算完整完成后再下一个。
## 与 TrickFrame 的区别：本帧**不建立效果作用域、不发布无懈询问**。
##
## 步骤：
##   step 0：取下一个存活目标（已阵亡跳过）
##   step 1：为目标建立处理器并压入 EffectFrame（交互）或在下一步立即结算（非交互）
##   step 2：等 EffectFrame 返回
##   step 3：推进目标游标
##   step 4：完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const EffectFrameScript = preload("res://src/rules/settlement/effect_frame.gd")

const STEP_PICK_TARGET := 0
const STEP_EFFECT := 1
const STEP_EFFECT_RETURN := 2
const STEP_ADVANCE := 3
const STEP_DONE := 4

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
	if processing_card_ids.is_empty() and int(local.get("card_id", -1)) >= 0:
		processing_card_ids = [int(local.get("card_id", -1))]


func kind_token() -> String:
	return "MULTI_EFFECT"


func step_name() -> String:
	match step_cursor:
		STEP_PICK_TARGET:
			return "EFFECT_PICK_TARGET"
		STEP_EFFECT:
			return "EFFECT_APPLY"
		STEP_EFFECT_RETURN:
			return "EFFECT_RETURN"
		STEP_ADVANCE:
			return "EFFECT_ADVANCE"
		_:
			return "EFFECT_DONE"


func card_id() -> int:
	return int(local.get("card_id", -1))


func target_seat_id() -> int:
	if target_cursor < 0 or target_cursor >= target_seat_ids.size():
		return -1
	return int(target_seat_ids[target_cursor])


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# B 14.4 / A 2.3：终局后停止后续牌效。
	if host.is_finished_session():
		done = true
		result_code = &"effect_cancelled_after_finish"
		return StepResultScript.make_ok()
	match step_cursor:
		STEP_PICK_TARGET:
			return _step_pick_target()
		STEP_EFFECT:
			return _step_effect()
		STEP_EFFECT_RETURN:
			return _step_effect_return()
		STEP_ADVANCE:
			step_cursor = STEP_PICK_TARGET
			target_cursor += 1
			local.erase("handler")
			return StepResultScript.make_ok()
		_:
			done = true
			result_code = &"effect_resolved"
			return StepResultScript.make_ok()


## 取下一个存活目标。
func _step_pick_target() -> RefCounted:
	while target_cursor < target_seat_ids.size():
		var seat_id := int(target_seat_ids[target_cursor])
		var player: RefCounted = host.store.player(seat_id)
		if player != null and player.alive:
			return _step_effect()
		target_cursor += 1
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


## 为当前目标建立处理器：交互式压入 EffectFrame，非交互式立即结算。
func _step_effect() -> RefCounted:
	if host.fairy.prevent(host, target_seat_id(), source_seat_id, "card", "basic_card"):
		step_cursor = STEP_ADVANCE
		return StepResultScript.make_ok()
	var instance: RefCounted = host.store.card(card_id())
	if instance == null:
		return StepResultScript.make_error(&"CARD_NOT_FOUND", "牌效帧缺少实体牌")
	var definition: RefCounted = host.catalog.definition(instance.definition_id)
	if definition == null:
		return StepResultScript.make_error(&"NO_DEFINITION", "牌定义不存在：%s" % String(instance.definition_id))
	if definition.effect_id == &"":
		# 没有绑定效果的牌（例如闪）：牌效为空，直接推进。
		step_cursor = STEP_ADVANCE
		return StepResultScript.make_ok()
	var context := _effect_context()
	var handler: RefCounted = host.effect_registry().create_handler(
		definition.effect_id, host, context
	)
	if handler == null:
		return StepResultScript.make_error(
			&"EFFECT_NOT_REGISTERED",
			"牌「%s」的 effect_id=%s 没有登记的处理（B 第 3 章）" % [
				String(definition.definition_id), String(definition.effect_id),
			]
		)
	local["handler"] = handler
	if not handler.interactive():
		var depth_before: int = host.stack.depth()
		var outcome: Dictionary = handler.resolve(context)
		local["effect_result"] = outcome.duplicate(true)
		if not bool(outcome.get("ok", true)):
			return StepResultScript.make_error(
				&"EFFECT_FAILED", str(outcome.get("error", "牌效结算失败"))
			)
		if host.stack.depth() > depth_before:
			step_cursor = STEP_ADVANCE
			return StepResultScript.make_ok()
		step_cursor = STEP_ADVANCE
		return StepResultScript.make_ok()
	var effect_frame: RefCounted = EffectFrameScript.new()
	effect_frame.source_seat_id = source_seat_id
	effect_frame.target_seat_ids = [target_seat_id()]
	effect_frame.local["handler"] = handler
	effect_frame.local["card_id"] = card_id()
	effect_frame.local["definition_id"] = String(definition.definition_id)
	host.push_frame(effect_frame)
	# 保存**子帧对象引用**（不能只存 frame_id 再 stack.find：内核在子帧 done 的同一轮就会把它弹栈，
	# 本帧重新推进时 find() 会返回 null，导致读不到处理器的局部结果）。
	local["effect_frame"] = effect_frame
	step_cursor = STEP_EFFECT_RETURN
	return StepResultScript.make_ok()


func _step_effect_return() -> RefCounted:
	var frame: RefCounted = local.get("effect_frame", null)
	if frame != null and not frame.done:
		return StepResultScript.make_ok()
	var handler: RefCounted = local.get("handler", null)
	if handler != null:
		local["effect_result"] = handler.result.duplicate(true)
	local.erase("effect_frame")
	step_cursor = STEP_ADVANCE
	return StepResultScript.make_ok()


## 处理器上下文（含该类牌的辅助参数，例如借刀杀人的辅助杀目标）。
func _effect_context() -> Dictionary:
	var context := {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"card_id": card_id(),
		"frame_id": frame_id,
		"scope_id": -1,
	}
	if local.has("forced_slash_target_seat_id"):
		context["forced_slash_target_seat_id"] = int(local["forced_slash_target_seat_id"])
	return context


func handle_decision(_decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "多目标效果帧不接受答复")


func on_request_overtaken() -> void:
	pass


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": card_id(),
		"target_seat_ids": Array(target_seat_ids),
		"target_cursor": target_cursor,
		"current_target_seat_id": target_seat_id(),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
