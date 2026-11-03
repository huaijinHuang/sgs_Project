## 回合帧（TurnFrame）—— 推进一名角色的六个阶段。
##
## 依据：A v1.8 2.5（每名角色依次经过六个阶段：准备、判定、摸牌、出牌、弃牌、结束；
##       阶段顺序不可颠倒；一个阶段内触发的结算全部完成后才进入下一阶段；
##       「阶段可以被技能跳过（如乐不思蜀跳过出牌阶段）」「若某阶段被跳过，则该阶段的开始时与
##       结束时时机不产生」）、2.11（翻面：轮到该角色回合开始时翻回正面并跳过该回合）、
##       2.12 T5（翻面角色跳过回合时不产生任何阶段时机）、
##       5.2.3 第 5 条（主公开始行动，按逆时针依次进行回合）、
##       B v1.2 第 3 章 TurnMachine（读取阶段跳过、翻面、额外回合等状态）、
##       第 7 章（被跳过阶段的时机不产生）。
##
## 步骤：
##   step 0：回合开始（清零回合内计数、写 TURN_STARTED；带翻面标记时翻回正面并跳过本回合全部阶段）
##   step 1：依次压入各阶段帧（跳过标记成立时不压帧、不产生该阶段时机；本次已处理完则转入 step 2）
##   step 2：回合结束，弹栈回到父帧（或由内核安排下一名存活角色）
##
## 本批未实现的机制：额外回合（A 2.11，属后续批次）。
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
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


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
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	var player: RefCounted = host.store.player(turn_seat_id())
	if player == null or not player.alive:
		# 回合角色已阵亡：跳过剩余阶段（A 2.9：阵亡角色不再参与任何结算）。
		# F5: a non-terminal death must still hand off after this turn frame is removed.
		# No ordinary end-phase timing is generated for the dead player.
		if player != null and not host.finished and host.state.victory == null:
			if not local.get("honglian_extra", false):
				host.honglian.round_end(host)
				host.pending_next_turn_from_seat = turn_seat_id()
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
	if not bool(local.get("fairy_boundary_done", false)):
		local["fairy_boundary_done"] = true
		host.fairy.before_turn(host, turn_seat_id(), not local.get("honglian_extra", false))
		if not host.top_frame_is(self): return StepResultScript.make_ok()
	if not local.get("jiantian_before_done", false):
		local["jiantian_before_done"] = true
		host.jiantian.boundary(host, turn_seat_id(), "before_turn")
		if not host.top_frame_is(self): return StepResultScript.make_ok()
	if not local.get("turn_initialized", false):
		local["turn_initialized"] = true
		var next_number := maxi(int(host.state.turn.turn_number), int(host.state.story_runtime.get("honglian_turn_serial", 0))) + 1
		host.state.turn.begin_turn(turn_seat_id(), next_number)
		host.log_event(EventJournalScript.EVENT_TURN_STARTED, {
			"seat_id": turn_seat_id(), "turn_number": int(host.state.turn.turn_number), "label": String(player.label),
		})
	if not local.get("honglian_turn_started", false):
		local["honglian_turn_started"] = true
		host.honglian.turn_start(host, turn_seat_id())
		if not host.top_frame_is(self): return StepResultScript.make_ok()
	# A 2.11 / A 2.12 T5：翻面角色的回合开始时翻回正面并跳过该回合，不产生任何阶段时机。
	# 这里在 begin_turn（回合确实开始、回合序号递增）之后处理，正常路径完全不变。
	if _consume_flipped_marker(player):
		target_cursor = PHASE_SEQUENCE.size()
		step_cursor = 2
		return StepResultScript.make_ok()
	step_cursor = 1
	return StepResultScript.make_ok()


## 回合开始时的翻面结算：带 F2Enums.StateFlag.FLIPPED 标记时翻回正面并跳过本回合。
## 返回是否因翻面跳过本回合（true 表示调用方应直接进入 step 2 回合结束）。
## 事件：EVENT_PHASE_ACTION，action=turn_skipped / reason=flipped，带 seat_id、turn_number 与 skipped_phase=-1
## （F3 尚无「回合被跳过」专用事件类型；若需独立事件类型由 Lead 在 event_journal.gd 增加，见回报）。
func _consume_flipped_marker(player: RefCounted) -> bool:
	if player == null or not player.has_flag(F2Enums.StateFlag.FLIPPED):
		return false
	# 翻回正面（A 2.11：「轮到该角色回合开始时，将其武将牌翻回正面并跳过该回合」）。
	# 走内核 set_flipped(seat_id, value)：规则层唯一状态写入者的统一入口。
	host.set_flipped(turn_seat_id(), false)
	local["turn_skip_reason"] = "flipped"
	result_code = &"turn_skipped_flipped"
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": turn_seat_id(),
		"turn_number": int(host.state.turn.turn_number),
		"action": "turn_skipped",
		"reason": "flipped",
		"skipped_phase": -1,
		"skipped_phase_label": "",
		"note": "翻面：翻回正面并跳过本回合全部阶段，不产生任何阶段时机（A 2.11 / A 2.12 T5）",
	})
	return true


## step 1：压入当前阶段帧；全部阶段处理完后转入 step 2。
func _step_phase(player: RefCounted) -> RefCounted:
	if target_cursor >= PHASE_SEQUENCE.size():
		step_cursor = 2
		return StepResultScript.make_ok()
	var phase: int = PHASE_SEQUENCE[target_cursor]
	# A 2.5：阶段可以被技能跳过（乐不思蜀跳过出牌阶段、兵粮寸断跳过摸牌阶段）。
	# 跳过时不压入阶段帧、不产生该阶段的「开始时/结束时」时机（A 2.12 T5）。
	# 最小改动：跳过时【不调用】host.state.turn.enter_phase——即不进入该阶段；
	# turn_state.phase 只在真正执行的阶段被更新，因此请求令牌、观察投影与日志都不会看到被跳过的阶段。
	if _phase_is_skip_marked(player, phase):
		_clear_phase_skip_marker(player, phase)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": turn_seat_id(),
			"turn_number": int(host.state.turn.turn_number),
			"action": "phase_skipped",
			"reason": "phase_skipped",
			"skipped_phase": phase,
			"skipped_phase_label": F2Enums.phase_label(phase),
			"skipped_phase_index": target_cursor,
		})
		target_cursor += 1
		return StepResultScript.make_ok()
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


## 该阶段是否被标记为「跳过」（A 2.5：阶段可以被技能跳过；跳过时不产生该阶段时机）。
## 标记由内核统一维护：add_skipped_phase 同时写入 player.flags 与 state.turn_skip_marks，
## 本帧只经 host.phase_skipped(seat_id, phase) 只读查询（规则层唯一状态写入者）。
func _phase_is_skip_marked(player: RefCounted, phase: int) -> bool:
	if player == null:
		return false
	return bool(host.phase_skipped(turn_seat_id(), phase))


## 清除某阶段的跳过标记（跳过发生后立即清除，避免影响后续回合）。
## 走内核 clear_skipped_phase(seat_id, phase)：它同时清 player.flags 与 state.turn_skip_marks，
## 只清角色标记会留下全局残留。
func _clear_phase_skip_marker(player: RefCounted, phase: int) -> void:
	if player == null:
		return
	host.clear_skipped_phase(turn_seat_id(), phase)


## step 2：回合结束。
func _step_end(player: RefCounted) -> RefCounted:
	if not local.get("boqing_turn_end_done", false):
		local["boqing_turn_end_done"] = true
		if String(local.get("turn_skip_reason", "")) != "flipped":
			host.boqing.turn_end(host, turn_seat_id())
		if not host.top_frame_is(self): return StepResultScript.make_ok()
	if not local.get("wuyong_turn_end_done", false):
		local["wuyong_turn_end_done"] = true
		if String(local.get("turn_skip_reason", "")) != "flipped":
			if host.fairy.has_skill(host, turn_seat_id(), "yinren") or not host.zones.cards_in(host.wuyong.wind_zone(turn_seat_id())).is_empty():
				host.wuyong.turn_end(host, turn_seat_id())
				return StepResultScript.make_ok()
	if not local.get("longgong_turn_end_done", false):
		local["longgong_turn_end_done"] = true
		host.state.turn.enter_phase(-1, -1)
		host.log_event(EventJournalScript.EVENT_TURN_ENDED, {"seat_id": turn_seat_id(), "turn_number": int(host.state.turn.turn_number)})
		var seats: Array = [turn_seat_id()] if host.longgong.has_skill(host, turn_seat_id(), "benghuai") else []
		if not seats.is_empty():
			host.longgong.push(host, "turn_end", turn_seat_id(), seats, {"seats": seats})
			return StepResultScript.make_ok()
	# 注意：结束阶段的「阶段结束」时机由该阶段自己的 PhaseFrame 记录（每个阶段恰好一次）；
	if not local.get("jiantian_after_done", false):
		local["jiantian_after_done"] = true
		host.jiantian.boundary(host, turn_seat_id(), "after_turn")
		if not host.top_frame_is(self): return StepResultScript.make_ok()
	# 本步骤只负责记录回合结束，不再重复记录 PHASE_ENDED。
	host.state.turn.enter_phase(-1, -1)
	# 回合结束：把「开始下一回合」登记为待执行动作，由推进循环在本帧被移除之后调用，
	# 避免新回合帧在旧回合帧仍是栈顶时被压入（那样新帧的父帧会指向一个即将消失的帧）。
	if not local.get("honglian_extra", false):
		host.honglian.round_end(host)
		host.pending_next_turn_from_seat = turn_seat_id()
	done = true
	# 翻面跳过的回合：帧的最终 result_code 保留 turn_skipped_flipped（该值会写入 FRAME_POPPED 日志）；
	# 正常回合仍为 turn_finished。跳过的只是阶段，回合边界本身照常记录 TURN_ENDED 并交接下一名角色。
	if String(local.get("turn_skip_reason", "")) == "flipped":
		result_code = &"turn_skipped_flipped"
	else:
		result_code = &"turn_finished"
	return StepResultScript.make_ok()


## 帧不接受答复。
func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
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
