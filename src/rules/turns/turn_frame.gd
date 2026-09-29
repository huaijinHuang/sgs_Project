## 回合帧（TurnFrame）—— 推进一名角色的六个阶段。
##
## 依据：A v1.6 2.5（每名角色依次经过六个阶段：准备、判定、摸牌、出牌、弃牌、结束；
##       阶段顺序不可颠倒；一个阶段内触发的结算全部完成后才进入下一阶段）、
##       5.2.3 第 5 条（主公开始行动，按逆时针依次进行回合）、
##       B v1.0 第 3 章 TurnMachine（回合与六阶段推进；读取阶段跳过、翻面、额外回合等状态）。
##
## 步骤：
##   step 0：回合开始（清零回合内计数、写 TURN_STARTED）
##   step 1：依次压入各阶段帧（本次已处理完则转入 step 2）
##   step 2：回合结束，弹栈回到父帧（或由内核安排下一名存活角色）
##
## 本批未实现的状态：翻面跳过回合、额外回合、阶段跳过（属 A 2.5 与 2.11 的 F3/F4 机制）。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const PhaseFrameScript = preload("res://src/rules/turns/phase_frame.gd")
const PlayFrameScript = preload("res://src/rules/turns/play_frame.gd")
const DiscardFrameScript = preload("res://src/rules/turns/discard_frame.gd")

## 六阶段固定顺序（A v1.6 2.5）。TurnMachine 只按此顺序推进，不可颠倒。
const PHASE_SEQUENCE := [
	F2Enums.Phase.PREPARE,
	F2Enums.Phase.JUDGMENT,
	F2Enums.Phase.DRAW,
	F2Enums.Phase.PLAY,
	F2Enums.Phase.DISCARD,
	F2Enums.Phase.FINISH,
]

## 帧属性（与 ResolutionFrame 保持同一套字段；本文件独立实现以便 preload 无环）。
var frame_id: int = -1
var kind: int = F2Enums.FrameKind.TURN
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


## 初始化（由内核调用）。
func initialize(p_host: RefCounted) -> void:
	host = p_host


## 帧类型 Token。
func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


## 当前步骤名称。
func step_name() -> String:
	match step_cursor:
		0:
			return "TURN_BEGIN"
		1:
			return "TURN_PHASE"
		2:
			return "TURN_END"
		_:
			return "TURN_DONE"


## 当前待执行的阶段。
func current_phase() -> int:
	if target_cursor < 0 or target_cursor >= PHASE_SEQUENCE.size():
		return -1
	return PHASE_SEQUENCE[target_cursor]


## 回合角色席位。
func turn_seat_id() -> int:
	return int(local.get("seat_id", -1))


## 执行一个步骤。
func step() -> RefCounted:
	var player: RefCounted = host.store.player(turn_seat_id())
	if player == null or not player.alive:
		# 回合角色已阵亡：跳过剩余阶段（A 2.9：阵亡角色不再参与任何结算）。
		done = true
		result_code = &"turn_skipped_dead"
		return StepResultScript.make_ok()
	match step_cursor:
		0:
			return _step_begin(player)
		1:
			return _step_phase(player)
		2:
			return _step_end(player)
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：回合开始。
func _step_begin(player: RefCounted) -> RefCounted:
	host.state.turn.begin_turn(turn_seat_id(), int(host.state.turn.turn_number) + 1)
	host.log_event(EventJournalScript.EVENT_TURN_STARTED, {
		"seat_id": turn_seat_id(),
		"turn_number": int(host.state.turn.turn_number),
		"label": String(player.label),
	})
	step_cursor = 1
	return StepResultScript.make_ok()


## step 1：压入当前阶段帧；全部阶段处理完后转入 step 2。
func _step_phase(player: RefCounted) -> RefCounted:
	if target_cursor >= PHASE_SEQUENCE.size():
		step_cursor = 2
		return StepResultScript.make_ok()
	var phase: int = PHASE_SEQUENCE[target_cursor]
	var frame: RefCounted = null
	match phase:
		F2Enums.Phase.PLAY:
			frame = PlayFrameScript.new()
		F2Enums.Phase.DISCARD:
			frame = DiscardFrameScript.new()
		_:
			frame = PhaseFrameScript.new()
			frame.kind = F2Enums.FrameKind.PHASE
			frame.local["phase"] = phase
			frame.local["phase_index"] = target_cursor
	# 先压栈子帧，再交给它自行记录阶段开始事件：
	# 这样 PHASE_STARTED 由真正执行该阶段的帧记录，事件里的帧字段与实际执行者一致
	# （避免先记父帧再压子帧导致日志帧归属错位）。
	var pushed: RefCounted = host.push_frame(frame)
	pushed.local["phase"] = phase
	pushed.local["phase_index"] = target_cursor
	pushed.target_seat_ids = [turn_seat_id()]
	host.state.turn.enter_phase(phase, target_cursor)
	host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
		"frame_id": pushed.frame_id,
		"frame_kind": pushed.kind_token(),
		"phase": phase,
		"depth_after": host.stack.resolution_depth(),
	})
	target_cursor += 1
	return StepResultScript.make_ok()


## step 2：回合结束。
func _step_end(player: RefCounted) -> RefCounted:
	host.log_event(EventJournalScript.EVENT_PHASE_ENDED, {
		"seat_id": turn_seat_id(),
		"phase_index": PHASE_SEQUENCE.size() - 1,
		"phase": F2Enums.Phase.FINISH,
	})
	host.state.turn.enter_phase(-1, -1)
	host.log_event(EventJournalScript.EVENT_TURN_ENDED, {
		"seat_id": turn_seat_id(),
		"turn_number": int(host.state.turn.turn_number),
	})
	# 回合结束：本帧的子帧此时都已弹栈完成。调用 host.begin_next_turn 原子地
	# 清空本回合遗留的栈并安排下一名存活角色；否则「本帧弹栈」与「压入下一回合」
	# 的顺序会依赖调用时机，留下已结束的回合帧（A 2.5：回合结束后轮到下一名存活角色）。
	host.begin_next_turn(turn_seat_id())
	done = true
	result_code = &"turn_finished"
	return StepResultScript.make_ok()


## 帧不接受答复。
func handle_decision(decision: Dictionary) -> RefCounted:
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "回合帧不接受答复")


## 游标状态（可序列化）。
func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"seat_id": turn_seat_id(),
		"phase_cursor": target_cursor,
		"current_phase": current_phase(),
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
