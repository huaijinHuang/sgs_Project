## 铁索传导批次调度帧（ChainConductionFrame）—— P-009 定向工程实施的核心调度器。
##
## 依据：A v1.10 2.11（横置／铁索）、2.12（插入结算与陷阱 T7）、
##       P-009 v1.0 第 2/3/4 节（CONF-F4A-001～003）、
##       B v1.3.3 15.3（启动与上下文／起点与检查环／单目标推进／固定基数与死亡／进度与事件／
##       最小恢复与兼容）、F-ARCH-003 CHAIN-ARCH-01～07 与 SUG-01。
##
## 职责边界（只做调度，不做伤害结算本身）：
##   - 保存**不可变批次上下文**：原伤害帧 ID、最初目标席位、原来源、属性、牌引用、
##     固定基数 chain_base_amount、回合锚点 anchor_seat_id 与启动时读取的完整逆时针座位环；
##   - **一次只分派一个**符合条件席位的传导子伤害帧（`DAMAGE`），等待其伤害、救援、
##     死亡奖惩与胜负检查**完整结束**后才推进检查游标；父帧等待期间不得提前标记结束；
##   - 到达每一席时**实时**查询该角色的存活与连环状态（不使用启动时收集的静态名单）；
##   - 分离「计划检查环 / 真实检查游标 / 当前活动子帧 / 实际完成序列」，权威事件只记录
##     真实提交进度，启动事件不预报任何座位已完成；
##   - 非终局死亡不截断本批；任何胜负判定转 CLEANUP 后由统一出口（B 14.4）停止本帧继续推进。
##
## 步骤：
##   step 0 SCAN      ：到达检查游标所在的下一席，实时判定并记录真实结果
##   step 1 DISPATCH  ：为符合条件者创建并压入**单个**关联原批次的伤害子帧
##   step 2 WAIT      ：等待活动子帧被结算栈完整结算并出栈（本步骤不产生任何效果）
##   step 3 RESUME    ：子帧已完整结束 → 只记录一次真实完成结果
##   step 4 DONE      ：整环检查完毕 → 记录真实完成序列并结束
##
## 反 LIFO 倒置：本帧**从不**一次压入全体子帧。子帧在本帧为栈顶时压入，因而子帧先于本帧
## 被推进；子帧完成后出栈，本帧恢复为栈顶并在 RESUME 中提交一次完成，才继续下一席。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_SCAN := 0
const STEP_DISPATCH := 1
const STEP_WAIT := 2
const STEP_RESUME := 3
const STEP_DONE := 4

## 本帧在「到达某席位」时判定的真实结果（与 local["skipped_seat_ids"] 的取值一致）。
const RESULT_DAMAGED := "damaged"
const RESULT_SKIP_ORIGIN := "skip_origin_target"
const RESULT_SKIP_DEAD := "skip_dead"
const RESULT_SKIP_NOT_CHAINED := "skip_not_chained"
const RESULT_SKIP_MISSING := "skip_missing"

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.CHAIN_CONDUCTION
var parent_frame_id: int = -1
var step_cursor: int = STEP_SCAN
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

## 当前已分派、尚未确认完成的活动子帧对象引用。
## 快照只保存 `local["current_child_frame_id"]`，恢复时由 FrameCodecRegistry 按帧 ID 重连
## （对象地址与闭包不得作为持久数据）。
var _active_child_frame: RefCounted = null


func initialize(p_host: RefCounted) -> void:
	host = p_host
	# 从快照恢复时：活动子帧仍挂在栈上且未结束则继续等待；已结束（done）或已出栈则直接
	# 提交完成（子帧在其完成时刻已把真实结果交接给本帧，故不依赖子帧对象是否仍在栈内）。
	if step_cursor == STEP_WAIT:
		var child_id := current_child_frame_id()
		var child: RefCounted = host.stack.find(child_id) if child_id >= 0 else null
		if child != null and not child.done:
			return
		step_cursor = STEP_RESUME


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


## 持久化帧类型（FrameCodecRegistry 以此选择重建脚本与 schema）。
func frame_type() -> String:
	return "CHAIN_CONDUCTION"


func frame_schema() -> String:
	return "CHAIN_CONDUCTION.v1"


func step_name() -> String:
	match step_cursor:
		STEP_SCAN:
			return "CHAIN_SCAN"
		STEP_DISPATCH:
			return "CHAIN_DISPATCH"
		STEP_WAIT:
			return "CHAIN_WAIT_CHILD"
		STEP_RESUME:
			return "CHAIN_RESUME_CHILD"
		_:
			return "CHAIN_DONE"


# ============================================================
# 不可变批次上下文（只读投影；全部为持久化的基础类型）
# ============================================================

## 原伤害帧 ID（批次归属；恢复后用于引用一致性校验，不要求等于父调度帧 ID）。
func origin_frame_id() -> int:
	return int(local.get("origin_frame_id", -1))


## 最初横置目标席位（已结算的初始伤害不重复施加；其阵亡不否定本批资格）。
func origin_target_seat_id() -> int:
	return int(local.get("origin_target_seat_id", -1))


## 原伤害来源席位（来源已阵亡也保留原 ID，不转移归责）。
func chain_source_seat_id() -> int:
	return int(local.get("source_seat_id", source_seat_id))


## 属性（火／雷；同属性传导）。
func attribute() -> int:
	return int(local.get("attribute", CardEnums.DamageAttribute.NONE))


## 固定基数：最初目标最终实际受到的伤害（不回写、不继承中间目标修正）。
func chain_base_amount() -> int:
	return int(local.get("chain_base_amount", 0))


## 牌引用（同牌引用；-1 表示无实体牌）。
func card_id() -> int:
	return int(local.get("card_id", -1))


## 批次启动时读取并固化的回合锚点原席位（后续不可变，即使该角色已阵亡）。
func anchor_seat_id() -> int:
	return int(local.get("anchor_seat_id", -1))


## 启动时读取的完整逆时针座位环（含锚点本人；环形座次而非全局数值降序）。
func seat_ring() -> Array:
	return Array(local.get("seat_ring", []))


## 真实检查游标（计划环中的下一个待检查下标）。
func check_cursor() -> int:
	return int(local.get("check_cursor", 0))


## 实际已检查席位（按真实提交顺序；跳过者也在其中）。
func checked_seat_ids() -> Array:
	return Array(local.get("checked_seat_ids", []))


## 实际已成功受到传导伤害的席位（真实完成序列，启动时不预填）。
func completed_seat_ids() -> Array:
	return Array(local.get("completed_seat_ids", []))


## 实际被跳过的席位（只记录真实已到达并跳过的席位）。
func skipped_seat_ids() -> Array:
	return Array(local.get("skipped_seat_ids", []))


## 当前已分派的活动子帧 ID（-1 表示无）。
func current_child_frame_id() -> int:
	return int(local.get("current_child_frame_id", -1))


## 当前活动子帧席位（-1 表示无）。
func active_child_seat_id() -> int:
	return int(local.get("active_child_seat_id", -1))


## 解析当前活动子帧对象：仅在它确实仍在结算栈内且**尚未结束**时返回它。
## 子帧已出栈或已结束都表示「该席位的完整结算已经结束」，本帧可提交完成并前进。
func active_child_frame() -> RefCounted:
	if _active_child_frame != null:
		var found: RefCounted = host.stack.find(int(_active_child_frame.frame_id))
		if found != null and not found.done:
			return found
		_active_child_frame = null
		return null
	var child_id := current_child_frame_id()
	if child_id < 0:
		return null
	var frame: RefCounted = host.stack.find(child_id)
	if frame == null or frame.done:
		return null
	_active_child_frame = frame
	return frame


# ============================================================
# 步骤
# ============================================================

func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# 终局熔断（B 14.4 / A 2.3）：任何胜负判定转 CLEANUP 后不得再产生新的传导子伤害。
	# 正常情况下终局收尾会移除本帧；此处为防御性出口，保证即使被推进也只结束不产效果。
	if host.is_finished_session() or host.is_lord_dead():
		step_cursor = STEP_DONE
		local["child_taken_over_by_victory"] = true
		return StepResultScript.make_ok()
	match step_cursor:
		STEP_SCAN:
			return _step_scan()
		STEP_DISPATCH:
			return _step_dispatch()
		STEP_WAIT:
			return _step_wait()
		STEP_RESUME:
			return _step_resume()
		_:
			return _step_done()


## step 0：到达检查游标所在的下一席，**实时**判定结果（不用启动时的静态名单）。
## 只推进游标与记录真实结果；符合条件者不在此处压入子帧（下一席由 DISPATCH 单独处理）。
func _step_scan() -> RefCounted:
	var ring := seat_ring()
	var cursor := check_cursor()
	if cursor >= ring.size():
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	var seat_id := int(ring[cursor])
	local["current_result"] = ""
	local["current_result_seat_id"] = seat_id
	local["current_result_ring_index"] = cursor
	# 1) 最初目标已结算的伤害不重复施加：本批不再对其派发子伤害（第 1 席命中此分支）。
	if seat_id == origin_target_seat_id():
		_record_check(seat_id, cursor, RESULT_SKIP_ORIGIN)
		local["check_cursor"] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript.make_ok()
	var player: RefCounted = host.store.player(seat_id)
	# 2) 席位不存在 / 已阵亡 / 当前非横置：跳过，不记为受到伤害（跳过与成功受伤结果不同）。
	if player == null:
		_record_check(seat_id, cursor, RESULT_SKIP_MISSING)
		local["check_cursor"] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript.make_ok()
	if not player.alive:
		_record_check(seat_id, cursor, RESULT_SKIP_DEAD)
		local["check_cursor"] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript.make_ok()
	if not player.has_flag(F2Enums.StateFlag.CHAINED):
		_record_check(seat_id, cursor, RESULT_SKIP_NOT_CHAINED)
		local["check_cursor"] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript.make_ok()
	# 3) 符合条件：进入 DISPATCH，**由 DISPATCH 单独压入恰好一个子帧**后才推进游标。
	step_cursor = STEP_DISPATCH
	return StepResultScript.make_ok()


## step 1：为当前符合条件席位创建并压入**单个**传导子伤害帧，然后立即进入等待。
## 子帧带 `chain_origin_frame_id` = 本调度帧 ID（父子归属双向绑定）与固定基数上下文；
## 子帧自身不再发起新一轮传导（A 2.11：不二次传导）。
func _step_dispatch() -> RefCounted:
	var seat_id := int(local.get("current_result_seat_id", -1))
	if seat_id < 0:
		return StepResultScript.make_error(&"CHAIN_DISPATCH_NO_SEAT", "传导调度缺少待分派席位")
	var child: RefCounted = host.push_chain_damage_frame(
		frame_id, chain_source_seat_id(), seat_id, chain_base_amount(), attribute(),
		card_id(), origin_target_seat_id()
	)
	_active_child_frame = child
	local["current_child_frame_id"] = int(child.frame_id)
	local["active_child_seat_id"] = seat_id
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "chain_child_dispatched",
		"scheduler_frame_id": frame_id,
		"child_frame_id": int(child.frame_id),
		"ring_index": int(local.get("current_result_ring_index", -1)),
		"source_seat_id": chain_source_seat_id(),
		"attribute": attribute(),
		"chain_base_amount": chain_base_amount(),
	})
	step_cursor = STEP_WAIT
	return StepResultScript.make_ok()


## step 2：等待活动子帧被完整结算并出栈。
## 本步骤**不推进检查游标、不记录完成、不标记结束**（B 15.3：调度器等待期间不提前标记结束）。
## 子帧已经 `done`（其伤害、救援、死亡奖惩与胜负检查均已完整执行）时，在本步骤**就地**
## 读取并固化它的局部结果（实际伤害数值与是否被完全防止），这样即使子帧随后被内核正常
## 出栈，完成记录仍能给出「成功受伤」与「完全防止」的明确区别（B 15.3）。
func _step_wait() -> RefCounted:
	var child_id := current_child_frame_id()
	if child_id >= 0:
		var child: RefCounted = host.stack.find(child_id)
		if child != null and not child.done:
			# 子帧仍在完整结算中：本帧保持挂起，不推进游标、不记录完成、不标记结束。
			return StepResultScript.make_ok()
	# 子帧已结束（其结果已由子帧在完成时交接给本帧）或已出栈：进入 RESUME 提交真实完成。
	step_cursor = STEP_RESUME
	return StepResultScript.make_ok()


## step 3：活动子帧已完整结束（伤害、救援、死亡奖惩与胜负检查均已完成）→ 记录一次真实完成，
## 然后才推进检查游标继续下一席。子帧在等待中因终局被技术收尾移除时，只结束不记录完成。
func _step_resume() -> RefCounted:
	var seat_id := int(local.get("active_child_seat_id", -1))
	var child_id := current_child_frame_id()
	if seat_id >= 0:
		# 该席位确实受到本次传导伤害（与「跳过」「完全防止」结果显式区分）：
		# 补齐到达记录并写入真实完成序列；子帧自身的伤害／救援／死亡／胜负已全部结束。
		local["completed_seat_ids"] = _append_unique(completed_seat_ids(), seat_id)
		local["checked_seat_ids"] = _append_unique(checked_seat_ids(), seat_id)
		_record_completion(seat_id, child_id)
	local["current_child_frame_id"] = -1
	local["active_child_seat_id"] = -1
	local["current_result"] = ""
	_active_child_frame = null
	local["check_cursor"] = check_cursor() + 1
	step_cursor = STEP_SCAN
	return StepResultScript.make_ok()


## step 4：整环检查完毕 → 记录真实完成／跳过序列并结束（不预报、不回填计划集合）。
func _step_done() -> RefCounted:
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": origin_target_seat_id(),
		"action": "chain_conduction_closed",
		"scheduler_frame_id": frame_id,
		"origin_frame_id": origin_frame_id(),
		"anchor_seat_id": anchor_seat_id(),
		"planned_seat_ids": Array(local.get("planned_seat_ids", [])),
		"checked_seat_ids": checked_seat_ids(),
		"completed_seat_ids": completed_seat_ids(),
		"skipped_seat_ids": skipped_seat_ids(),
		"note": "只记录真实提交进度；跳过者不计为受到伤害（B v1.3.3 15.3 进度与事件）",
	})
	result_code = &"chain_conduction_closed"
	done = true
	return StepResultScript.make_ok()


## 到达某席位时记录一次真实结果（权威日志按真实提交顺序追加）。
func _record_check(seat_id: int, ring_index: int, result: String) -> void:
	var skipped: Array = skipped_seat_ids()
	skipped.append(seat_id)
	local["skipped_seat_ids"] = skipped
	local["current_result"] = result
	local["checked_seat_ids"] = _append_unique(checked_seat_ids(), seat_id)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "chain_seat_checked",
		"result": result,
		"ring_index": ring_index,
		"scheduler_frame_id": frame_id,
		"anchor_seat_id": anchor_seat_id(),
		"origin_target_seat_id": origin_target_seat_id(),
		"checked_count_after": Array(local["checked_seat_ids"]).size(),
	})


## 子帧完整结束后记录一次真实完成结果（含该子帧的局部实际伤害与是否被完全防止）。
## 结果优先取 WAIT 步骤就地固化的值（子帧出栈后仍可读取）；只有子帧在等待期间被终局
## 技术收尾移除时才会没有固化值，此时如实标记为「未提交完成结果」，不伪造数值。
func _record_completion(seat_id: int, child_id: int) -> void:
	var applied := -1
	var prevented := false
	var captured := bool(local.get("child_result_captured", false))
	if captured:
		applied = int(local.get("child_applied_amount", -1))
		prevented = bool(local.get("child_prevented", false))
	else:
		# 子帧仍在栈内（异常顺序）：现读一次，仍读不到则保持「未提交」。
		var child: RefCounted = host.stack.find(child_id) if child_id >= 0 else null
		if child != null:
			applied = int(child.local.get("applied_amount", -1))
			prevented = bool(child.local.get("prevented", false))
			captured = true
	var ring_index := int(local.get("current_result_ring_index", -1))
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "chain_child_completed",
		"scheduler_frame_id": frame_id,
		"child_frame_id": child_id,
		"applied_amount": applied,
		"prevented": prevented,
		"result_captured": captured,
		"ring_index": ring_index,
	})
	# 到达该席位的真实结果：实际受到传导伤害（与各类跳过结果区分；完全防止者
	# 不重置也不伪造受伤，但确实已到达并完整结算过该席位的子伤害）。
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "chain_seat_checked",
		"result": RESULT_DAMAGED,
		"ring_index": ring_index,
		"scheduler_frame_id": frame_id,
		"anchor_seat_id": anchor_seat_id(),
		"origin_target_seat_id": origin_target_seat_id(),
		"applied_amount": applied,
		"prevented": prevented,
		"checked_count_after": checked_seat_ids().size(),
	})


## 追加一次且保持稳定顺序（不去重以外的任何重排；重复项不得出现）。
func _append_unique(values: Array, value: int) -> Array:
	var result: Array = Array(values)
	if not result.has(value):
		result.append(value)
	return result


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "传导调度帧不接受答复")


# ============================================================
# 恢复与校验
# ============================================================

## 批次上下文的一致性自检（导入快照后由 SessionSnapshot 调用；也用于帧局部证据输出）。
## 返回空数组表示一致；否则返回可定位的问题列表。**只读**，不修补、不猜测补齐。
##
## `p_seat_count` 仅用于判断环长度是否等于席位数；席位 ID 的合法性一律以会话实际的
## 席位集合为准（席位 ID 由模式装配决定，**不是** 0..N-1 的连续下标）。
func collect_context_problems(p_seat_count: int) -> PackedStringArray:
	var problems := PackedStringArray()
	var ring := seat_ring()
	var anchor := anchor_seat_id()
	var seat_ids: Array = []
	for value in host.state.seat_id_list():
		seat_ids.append(int(value))
	if anchor < 0 or not seat_ids.has(anchor):
		problems.append("传导调度帧 %d 的回合锚点非法：%d（合法席位 %s）" % [
			frame_id, anchor, str(seat_ids),
		])
	if ring.is_empty():
		problems.append("传导调度帧 %d 的检查环为空" % frame_id)
	if p_seat_count > 0 and ring.size() != p_seat_count:
		problems.append("传导调度帧 %d 的检查环长度 %d 与席位数 %d 不一致" % [
			frame_id, ring.size(), p_seat_count,
		])
	var seen := {}
	for value in ring:
		var seat_id := int(value)
		if not seat_ids.has(seat_id):
			problems.append("传导调度帧 %d 的检查环含非法席位：%d（合法席位 %s）" % [
				frame_id, seat_id, str(seat_ids),
			])
		if seen.has(seat_id):
			problems.append("传导调度帧 %d 的检查环含重复席位：%d" % [frame_id, seat_id])
		seen[seat_id] = true
	if not ring.is_empty() and anchor >= 0 and seat_ids.has(anchor) and not seen.has(anchor):
		problems.append("传导调度帧 %d 的检查环不含回合锚点 %d（必须含起点本人）" % [frame_id, anchor])
	var cursor := check_cursor()
	if cursor < 0 or cursor > ring.size():
		problems.append("传导调度帧 %d 的检查游标越界：%d（环长 %d）" % [
			frame_id, cursor, ring.size(),
		])
	var completed_seen := {}
	for value in completed_seat_ids():
		var seat_id := int(value)
		if completed_seen.has(seat_id):
			problems.append("传导调度帧 %d 的完成序列含重复席位：%d" % [frame_id, seat_id])
		completed_seen[seat_id] = true
		if not seen.has(seat_id):
			problems.append("传导调度帧 %d 的完成席位 %d 不在检查环内" % [frame_id, seat_id])
	var checked_seen := {}
	for value in checked_seat_ids():
		var seat_id := int(value)
		if checked_seen.has(seat_id):
			problems.append("传导调度帧 %d 的已检查序列含重复席位：%d" % [frame_id, seat_id])
		checked_seen[seat_id] = true
		if not seen.has(seat_id):
			problems.append("传导调度帧 %d 的已检查席位 %d 不在检查环内" % [frame_id, seat_id])
	if checked_seat_ids().size() > cursor:
		problems.append("传导调度帧 %d 的已检查席位数 %d 超过检查游标 %d" % [
			frame_id, checked_seat_ids().size(), cursor,
		])
	var base := chain_base_amount()
	if base < 0:
		problems.append("传导调度帧 %d 的固定基数为负：%d" % [frame_id, base])
	var attr := attribute()
	if attr != CardEnums.DamageAttribute.FIRE and attr != CardEnums.DamageAttribute.THUNDER:
		problems.append("传导调度帧 %d 的传导属性非法：%d（只允许火／雷）" % [frame_id, attr])
	var child_id := current_child_frame_id()
	if child_id < 0 and active_child_seat_id() >= 0:
		problems.append("传导调度帧 %d 记录了活动子帧席位 %d 但没有活动子帧 ID" % [
			frame_id, active_child_seat_id(),
		])
	if child_id >= 0 and active_child_seat_id() < 0:
		problems.append("传导调度帧 %d 记录了活动子帧 %d 但没有活动子帧席位" % [
			frame_id, child_id,
		])
	if child_id >= 0 and not seen.has(active_child_seat_id()):
		problems.append("传导调度帧 %d 的活动子帧席位 %d 不在检查环内" % [
			frame_id, active_child_seat_id(),
		])
	# AUD-F4A-Q04-A（B v1.3.3 15.3 最小恢复与兼容）：
	# 游标落在合法范围内**不等于**与真实进度一致。必须把「调度步骤／检查游标／活动子目标／
	# 分派环索引／真实已提交前缀」作为一个整体核验：游标必须恰等于真实已检查前缀长度，
	# 且该前缀必须逐元素等于检查环开头；有活动子帧时环上该下标必须正是活动子目标，
	# 步骤必须仍处于等待子帧。禁止用「扫描现存角色」或计划集合重造批次或进度。
	var checked: Array = checked_seat_ids()
	if checked.size() != cursor:
		problems.append(
			"传导调度帧 %d 的真实已检查进度 %d 与检查游标 %d 不一致（游标必须等于真实已提交前缀长度）"
			% [frame_id, checked.size(), cursor]
		)
	elif cursor > ring.size():
		# 游标越界已由上方界限校验报出，此处只避免越界索引。
		pass
	else:
		for index in range(checked.size()):
			if int(checked[index]) != int(ring[index]):
				problems.append(
					"传导调度帧 %d 的已检查序列与检查环前缀不一致：下标 %d 应为席位 %d，实为 %d"
					% [frame_id, index, int(ring[index]), int(checked[index])]
				)
				break
	var checked_prefix := {}
	for index in range(mini(checked.size(), ring.size())):
		checked_prefix[int(checked[index])] = true
	for value in completed_seat_ids():
		if not checked_prefix.has(int(value)):
			problems.append("传导调度帧 %d 的完成席位 %d 不在真实已检查前缀内（进度不一致）" % [
				frame_id, int(value),
			])
	for value in skipped_seat_ids():
		if not checked_prefix.has(int(value)):
			problems.append("传导调度帧 %d 的跳过席位 %d 不在真实已检查前缀内（进度不一致）" % [
				frame_id, int(value),
			])
	if child_id >= 0:
		if step_cursor != STEP_WAIT:
			problems.append("传导调度帧 %d 记录了活动子帧 %d 但调度步骤为 %d，应处于等待子帧（%d）" % [
				frame_id, child_id, step_cursor, STEP_WAIT,
			])
		if cursor < 0 or cursor >= ring.size():
			problems.append("传导调度帧 %d 记录了活动子帧 %d 但检查游标 %d 不在检查环内（环长 %d）" % [
				frame_id, child_id, cursor, ring.size(),
			])
		elif int(ring[cursor]) != active_child_seat_id():
			problems.append("传导调度帧 %d 的检查游标 %d 指向席位 %d，与活动子帧席位 %d 不一致" % [
				frame_id, cursor, int(ring[cursor]), active_child_seat_id(),
			])
		var dispatch_index := int(local.get("current_result_ring_index", -1))
		if dispatch_index != cursor:
			problems.append("传导调度帧 %d 的分派环索引 %d 与检查游标 %d 不一致" % [
				frame_id, dispatch_index, cursor,
			])
	elif step_cursor == STEP_WAIT:
		problems.append("传导调度帧 %d 处于等待子帧步骤但没有活动子帧 ID" % frame_id)
	return problems


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"frame_type": frame_type(),
		"frame_schema": frame_schema(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"target_seat_ids": Array(target_seat_ids),
		"origin_frame_id": origin_frame_id(),
		"origin_target_seat_id": origin_target_seat_id(),
		"chain_source_seat_id": chain_source_seat_id(),
		"attribute": attribute(),
		"chain_base_amount": chain_base_amount(),
		"card_id": card_id(),
		"anchor_seat_id": anchor_seat_id(),
		"seat_ring": seat_ring(),
		"check_cursor": check_cursor(),
		"planned_seat_ids": Array(local.get("planned_seat_ids", [])),
		"checked_seat_ids": checked_seat_ids(),
		"completed_seat_ids": completed_seat_ids(),
		"skipped_seat_ids": skipped_seat_ids(),
		"current_child_frame_id": current_child_frame_id(),
		"active_child_seat_id": active_child_seat_id(),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}


## 本帧不发布任何请求；被规则越过时无需作废局部选择。
func on_request_overtaken() -> void:
	pass
