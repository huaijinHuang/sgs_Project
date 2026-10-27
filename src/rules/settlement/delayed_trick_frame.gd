## 延时锦囊结算帧（DelayedTrickFrame）—— 判定阶段对判定区一张延时锦囊的结算。
##
## 依据：A v1.8 2.5（判定阶段：结算判定区中所有延时锦囊；若有多张，按后进先出顺序结算，
##       即最后放置的先结算；结算完成的延时锦囊进入弃牌堆；闪电未生效时移动到下家判定区）、
##       2.12 T4（无懈可击抵消延时锦囊：在判定阶段结算该锦囊的结算开始时响应）、
##       2.6 第 4 步（单目标锦囊在该目标的效果生效前建立无懈窗口）、
##       B v1.2 14.1（延时锦囊保存原始使用者席位作为无懈询问来源；窗口从该使用者起逆时针
##       询问所有存活角色；闪电传入下一角色判定区属于区域流转，不重新声明使用，
##       也不改写原始使用者锚点）。
##
## 步骤：
##   step 0：建立逐目标结算（作用域锚点 = 原使用者；受影响目标 = 判定区所属角色）
##   step 1：等 TrickFrame（逐目标无懈窗口 + 先无懈后目标响应 + 牌效）完整返回
##   step 2：收尾——被有效抵消时延时牌进入弃牌堆（A 2.5）；未被抵消时由牌效自行处置
##           （闪电未触发时移至下家判定区），此处只处理「仍在该判定区」的牌
##   step 3：完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const TrickFrameScript = preload("res://src/rules/settlement/trick_frame.gd")
const EffectScopeScript = preload("res://src/rules/settlement/effect_scope.gd")

const STEP_BEGIN := 0
const STEP_WAIT := 1
const STEP_FINISH := 2
const STEP_DONE := 3

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.TRICK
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


func kind_token() -> String:
	return "DELAYED_TRICK"


func step_name() -> String:
	match step_cursor:
		STEP_BEGIN:
			return "DELAYED_TRICK_BEGIN"
		STEP_WAIT:
			return "DELAYED_TRICK_WAIT"
		STEP_FINISH:
			return "DELAYED_TRICK_FINISH"
		_:
			return "DELAYED_TRICK_DONE"


func trick_card_id() -> int:
	return int(local.get("card_id", -1))


## 判定区所属角色（延时牌当前的承受者）。
func judged_seat_id() -> int:
	return int(local.get("judged_seat_id", -1))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# 终局后不再结算延时锦囊（B 14.4 / A 2.3）：直接结束，牌的去向交给技术收尾。
	if host.is_finished_session():
		done = true
		result_code = &"delayed_trick_cancelled_after_finish"
		return StepResultScript.make_ok()
	match step_cursor:
		STEP_BEGIN:
			return _step_begin()
		STEP_WAIT:
			return _step_wait()
		STEP_FINISH:
			return _step_finish()
		_:
			done = true
			result_code = &"delayed_trick_resolved"
			return StepResultScript.make_ok()


func _step_begin() -> RefCounted:
	var card_id := trick_card_id()
	var judged := judged_seat_id()
	# 原使用者锚点（B 14.1）：由 CardUseFrame 在置入判定区时登记；缺失时不改写、只报明确错误。
	var origin: int = host.effect_seat_id(card_id)
	if origin < 0:
		return StepResultScript.make_error(
			&"NO_EFFECT_ORIGIN",
			"延时锦囊实体 %d 缺少原始使用者锚点（B 14.1 要求初始化测试状态也提供该来源）" % card_id
		)
	var trick_frame: RefCounted = TrickFrameScript.new()
	trick_frame.source_seat_id = origin
	trick_frame.target_seat_ids = [judged]
	trick_frame.processing_card_ids = [card_id]
	trick_frame.local["card_id"] = card_id
	trick_frame.local["targets"] = [judged]
	trick_frame.local["anchor_seat_id"] = origin
	trick_frame.local["judgment_context"] = true
	trick_frame.local["mingbai"] = host.jiantian.forced(host, card_id)
	host.push_frame(trick_frame)
	local["trick_frame_id"] = int(trick_frame.frame_id)
	# 保存子帧对象引用：子帧 done 的同一轮就会被弹栈，父帧重新推进时 stack.find() 找不到它。
	local["trick_frame"] = trick_frame
	host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
		"frame_id": trick_frame.frame_id,
		"frame_kind": trick_frame.kind_token(),
		"card_id": card_id,
		"targets": [judged],
		"effect_origin_seat_id": origin,
		"depth_after": host.stack.resolution_depth(),
	})
	step_cursor = STEP_WAIT
	return StepResultScript.make_ok()


func _step_wait() -> RefCounted:
	var trick_frame: RefCounted = local.get("trick_frame", null)
	if trick_frame != null and not bool(trick_frame.done):
		return StepResultScript.make_ok()
	if trick_frame != null:
		local["trick_target_states"] = Array(trick_frame.local.get("target_states", []))
	local.erase("trick_frame")
	step_cursor = STEP_FINISH
	return StepResultScript.make_ok()


## 收尾：仍留在本角色判定区的延时牌进入弃牌堆（A 2.5）。
## 被有效抵消时也走这里（牌效未执行，牌仍在判定区）；闪电未触发时牌效已把它移到下家判定区，
## 因此不在本判定区、不会被重复移动。
func _step_finish() -> RefCounted:
	var card_id := trick_card_id()
	var instance: RefCounted = host.store.card(card_id)
	var judged: RefCounted = host.store.player(judged_seat_id())
	if instance != null and judged != null and instance.current_zone_id == judged.judgment_zone_id:
		host.send_to_discard([card_id], &"delayed_trick_resolved", {
			"seat_id": judged_seat_id(),
			"trick_card_id": card_id,
		})
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": judged_seat_id(),
			"action": "delayed_trick_discarded",
			"card_id": card_id,
			"definition_id": String(instance.definition_id),
		})
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


func handle_decision(_decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "延时锦囊结算帧不接受答复")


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
		"card_id": trick_card_id(),
		"judged_seat_id": judged_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
