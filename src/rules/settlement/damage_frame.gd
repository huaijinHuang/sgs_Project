## 伤害结算帧（DamageFrame）—— A v1.6 2.8 的伤害结算流程。
##
## 依据：A v1.6 2.8：
##       1 确定：伤害来源、受伤角色、伤害数值、伤害属性；
##       2 时机「造成伤害时」：技能可修改数值或防止伤害；若伤害被完全防止，流程终止，不进入第 3 步；
##       3 时机「受到伤害时」：受伤方技能可介入；
##       4 实际扣减体力（体力值减去伤害数值）；
##       5 时机「受到伤害后」：触发奸雄类、反馈类、刚烈类、遗计类技能（技能系统属后续批次）；
##       6 若体力值不大于 0，进入濒死流程（见 2.9）。
##       另：一次伤害只触发一次「受到伤害后」；伤害来源可以是「无来源」。
##
## 步骤：
##   step 0：BEFORE_CAUSE_DAMAGE（造成伤害时）
##   step 1：（可能被技能防止/改量，本批无条件通过）
##   step 2：BEFORE_RECEIVE_DAMAGE（受到伤害时）
##   step 3：实际扣减体力
##   step 4：AFTER_RECEIVE_DAMAGE（受到伤害后，只触发一次）
##   step 5：若体力值不大于 0，压入濒死帧（插入结算，父帧游标保持不变）
##   step 6：完成
##
## 本批未实现：属性伤害传导（铁索连环）、藤甲类防具加伤、白银狮子减伤等，
## 属 F3 全量机制；伤害属性仍照实记录，不伪造传导。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_BEFORE_CAUSE := 0
const STEP_AFTER_CAUSE := 1
const STEP_BEFORE_RECEIVE := 2
const STEP_APPLY := 3
const STEP_AFTER_RECEIVE := 4
const STEP_DYING := 5
const STEP_DONE := 6

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.DAMAGE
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
var host: RefCounted = null


func initialize(p_host: RefCounted) -> void:
	host = p_host
	if target_seat_ids.is_empty():
		target_seat_ids.assign(local.get("targets", []))


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_BEFORE_CAUSE:
			return "DAMAGE_BEFORE_CAUSE"
		STEP_AFTER_CAUSE:
			return "DAMAGE_AFTER_CAUSE"
		STEP_BEFORE_RECEIVE:
			return "DAMAGE_BEFORE_RECEIVE"
		STEP_APPLY:
			return "DAMAGE_APPLY"
		STEP_AFTER_RECEIVE:
			return "DAMAGE_AFTER_RECEIVE"
		STEP_DYING:
			return "DAMAGE_CHECK_DYING"
		_:
			return "DAMAGE_DONE"


func target_seat_id() -> int:
	if target_seat_ids.is_empty():
		return -1
	return int(target_seat_ids[0])


func amount() -> int:
	return int(local.get("amount", 0))


func step() -> RefCounted:
	match step_cursor:
		STEP_BEFORE_CAUSE:
			return _step_before_cause()
		STEP_AFTER_CAUSE:
			step_cursor = STEP_BEFORE_RECEIVE
			return StepResultScript.make_ok()
		STEP_BEFORE_RECEIVE:
			return _step_before_receive()
		STEP_APPLY:
			return _step_apply()
		STEP_AFTER_RECEIVE:
			return _step_after_receive()
		STEP_DYING:
			return _step_dying()
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：时机「造成伤害时」。
func _step_before_cause() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	local["prevented"] = false
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	if not target.alive:
		# 已阵亡角色不再参与任何结算（A 2.9）。
		local["prevented"] = true
		local["prevent_reason"] = "target_dead"
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	local["health_before"] = target.health
	host.log_event(EventJournalScript.EVENT_DAMAGE_STARTED, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"amount": amount(),
		"attribute": int(local.get("attribute", CardEnums.DamageAttribute.NONE)),
		"cause": str(local.get("cause", "")),
		"card_id": int(local.get("card_id", -1)),
		"timing": "BEFORE_CAUSE_DAMAGE",
	})
	step_cursor = STEP_AFTER_CAUSE
	return StepResultScript.make_ok()


## step 2：时机「受到伤害时」。
func _step_before_receive() -> RefCounted:
	host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"amount": amount(),
		"timing": "BEFORE_RECEIVE_DAMAGE",
	})
	step_cursor = STEP_APPLY
	return StepResultScript.make_ok()


## step 3：实际扣减体力（A 2.8 第 4 步）。
func _step_apply() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	var before: int = target.health
	host.apply_health_loss(target_seat_id(), amount())
	host.log_event(EventJournalScript.EVENT_DAMAGE_APPLIED, {
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"amount": amount(),
		"attribute": int(local.get("attribute", CardEnums.DamageAttribute.NONE)),
		"health_before": before,
		"health_after": target.health,
		"cause": str(local.get("cause", "")),
		"card_id": int(local.get("card_id", -1)),
		"timing": "AFTER_DAMAGE",
	})
	step_cursor = STEP_AFTER_RECEIVE
	return StepResultScript.make_ok()


## step 4：时机「受到伤害后」（一次伤害只触发一次；A 2.8）。
func _step_after_receive() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	var token := "AFTER_RECEIVE_DAMAGE:%d:%d" % [frame_id, target_seat_id()]
	if not processed_tokens.has(token):
		processed_tokens[token] = true
		host.log_event(EventJournalScript.EVENT_DAMAGE_TIMING, {
			"source_seat_id": source_seat_id,
			"target_seat_id": target_seat_id(),
			"amount": amount(),
			"health_after": target.health,
			"timing": "AFTER_RECEIVE_DAMAGE",
		})
	step_cursor = STEP_DYING
	return StepResultScript.make_ok()


## step 5：体力值不大于 0 则进入濒死流程（插入新帧；本帧游标保持不变）。
func _step_dying() -> RefCounted:
	var target: RefCounted = host.store.player(target_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "伤害目标席位不存在")
	if target.health <= 0 and target.alive and not target.dying:
		host.start_dying_if_needed(target_seat_id(), source_seat_id)
		if host.stack.top() != null and host.stack.top().kind_token() == "DYING":
			host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
				"frame_id": host.stack.top().frame_id,
				"frame_kind": host.stack.top().kind_token(),
				"targets": [target_seat_id()],
				"depth_after": host.stack.resolution_depth(),
			})
	# 伤害帧到此结束：濒死帧是它压入的兄弟帧（同属插入结算），
	# 由死亡帧在死亡后交回本帧完成（A 2.9 死亡结算顺序第 6 条）。
	step_cursor = STEP_DONE
	local["dying_started"] = target.health <= 0
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "伤害帧不接受答复")


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"target_seat_id": target_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}

## 本帧发布的待答请求被规则越过时的回调（统一帧接口）。
## 本帧的询问只用于「继续推进」，没有需要作废的局部选择，因此无需额外处理；
## 需要丢弃已作废选择的帧（出牌阶段帧）会覆写本方法。
func on_request_overtaken() -> void:
	pass
