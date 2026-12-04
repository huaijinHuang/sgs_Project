## F4-A／P-009 铁索传导测试用**阶段夹具**（阶段夹具／非正式牌集自然可达）。
##
## 适用范围：只被 `tests/` 下的用例引用；**不进入 `src/` 规则代码**，不新增牌效、
## 不新增测试开关、不修改免疫规则、不在正式流程里跳过任何结算步骤。
##
## 本夹具提供四类能力：
##   1) 有效回合锚点 `establish_turn_anchor`：用**真实入口**（`session.advance` 与
##      `session.submit_decision` 驱动的整回合推进，经 `f3_fixture.auto`）把会话推进到
##      指定席位的回合，使 `turn.turn_seat_id` 成为 B v1.3.3 15.3 要求的合法锚点。
##      **不使用**伤害来源或初始目标兜底；首个回合之外的锚点通过真实结束前一回合获得。
##   2) 批次中途观测点 `advance_until_action`：用内核既有 `step_once` 单步推进，精确停在
##      某条权威事件刚被记录的时刻（调度器已提交该步骤、尚未推进下一步），供用例在同一
##      批次内部断言真实进度或改变置景。
##   3) 依赖替身 `substitute_active_child_context`：只替换**当前活动传导子帧**的
##      `cause`／`card_id`，用于验证「传导子伤害被完全防止」的契约分支。
##   4) 权威投影 `authoritative_projection`：把「真实伤害序列 + 传导权威事件序列 +
##      各席位存活／体力／横置 + 终局次数」压成可逐项比较的纯数据，供 T56 的
##      「恢复续跑 vs 不中断对照」比对（不含修订号、请求序号等实现细节）。
##
## 为什么 3) 属于「阶段夹具／非正式牌集自然可达」（必须如实标注）：
##   内核把传导子伤害的 `cause` 固定为 `chain_conduction`（A 2.11 不改变 cause 与防具适用范围）。
##   `DamageFrame` 的全部「完全防止」来源中：
##     - `target_dead`、`chain_target_no_longer_chained` 与 cause 无关，但在新调度下已由
##       「到达席位时实时检查存活与连环状态」拦截，不会成为「到达时仍横置却被完全防止」的
##       传导子伤害；
##     - 藤甲（免疫南蛮／万箭／普通杀）、仁王盾（黑色杀）、寒冰剑（替代效果）都要求
##       `cause ≠ chain_conduction`。
##   因此「到达时仍横置的传导子伤害被完全防止」在**正式牌集端到端不可达**，只能在阶段夹具里
##   替换该子帧的 `cause`／`card_id` 来命中同一契约分支；其余流程（真实 DamageFrame 步骤、
##   真实帧栈、真实防具判定、真实事件日志、真实固定基数与前缀子帧）完全未经替换。
##   生产可达性缺口见 `archive/阶段实施与测试证据/F4-A_规格缺口清单.md` GAP-F4A-002／GAP-F4A-007。
##
## 为什么 2) 也是「阶段夹具」：批次内部「改变尚未到达席位的连环状态」在正式牌集里没有
##   可用入口（当前无界面阶段没有任何牌效能在调度器的两次检查之间行动）；改变本身仍走
##   内核既有 `set_chained` 入口，不直接改写状态字段。
extends RefCounted

const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const F3Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

## 传导相关权威事件（PHASE_ACTION 的 action；按真实提交顺序查询）。
const CHAIN_ACTIONS := [
	"chain_qualification_evaluated",
	"chain_conduction",
	"chain_seat_checked",
	"chain_child_dispatched",
	"chain_child_completed",
	"chain_damaged_and_reset",
	"chain_conduction_closed",
]


# ============================================================
# 1) 有效回合锚点
# ============================================================

## 只建立会话（不推进、不置景），供用例先完成全部置景再建立回合锚点：
## 回合锚点一旦建立就会发布出牌请求，而请求的过期令牌派生自席位的存活／体力／手牌数
## （B 第 10 章），因此置景必须在建立锚点之前完成，否则答复会被真实地判为过期令牌。
static func new_session(
	seed_value: int,
	seat_count: int = 5,
	mode_id: StringName = &"classic_identity_5"
) -> RefCounted:
	return F4A.new_session(seed_value, seat_count, mode_id)


## 建立会话并推进到指定席位的回合（`turn.turn_seat_id == anchor_seat_id`）。
static func new_anchored_session(
	seed_value: int,
	anchor_seat_id: int,
	seat_count: int = 5,
	mode_id: StringName = &"classic_identity_5"
) -> RefCounted:
	var session: RefCounted = new_session(seed_value, seat_count, mode_id)
	if session == null or not session.ready or not session.started:
		return session
	establish_turn_anchor(session, anchor_seat_id)
	return session


## 用真实入口把会话推进到指定席位的回合；返回锚点是否有效。
## 首个回合的主公席位由 `advance` 直接开始；其余席位通过真实结束前面各回合获得
## （回合顺序为内核的完整逆时针座位环，与 B 15.3 的检查环同向）。
static func establish_turn_anchor(session: RefCounted, seat_id: int) -> bool:
	if session == null or session.kernel == null or session.state == null:
		return false
	if session.state.turn != null and int(session.state.turn.turn_seat_id) == seat_id:
		return true
	var lord_seat_id := _lord_seat(session)
	if lord_seat_id < 0:
		return false
	var ring: Array = session.kernel.seat_ring_counter_clockwise(lord_seat_id)
	var index: int = ring.find(seat_id)
	if index < 0:
		return false
	# 回合序号从 1 起；第 index+1 个回合的角色即 ring[index]。
	F3Fixture.auto(session, {"stop_at_turn": index + 1}, 800)
	return session.state.turn != null and int(session.state.turn.turn_seat_id) == seat_id


static func turn_anchor_of(session: RefCounted) -> int:
	if session == null or session.state == null or session.state.turn == null:
		return -1
	return int(session.state.turn.turn_seat_id)


static func _lord_seat(session: RefCounted) -> int:
	for value in session.state.seat_id_list():
		var player: RefCounted = session.store.player(int(value))
		if player != null and player.is_lord:
			return int(value)
	return -1


# ============================================================
# 2) 批次中途观测点（阶段夹具）
# ============================================================

## 用 `step_once` 单步推进，直到日志中出现指定 action（可限定 seat_id）为止。
## 出现待答请求或明确错误即停止返回 false（不越过请求）。
static func advance_until_action(
	session: RefCounted, action: String, seat_id: int = -1, limit: int = 400
) -> bool:
	if has_action(session, action, seat_id):
		return true
	var guard := 0
	while guard < limit:
		guard += 1
		if session.pending_request() != null:
			return false
		var result: RefCounted = session.kernel.step_once()
		if result != null and String(result.status) != "OK":
			return false
		if has_action(session, action, seat_id):
			return true
		if session.kernel.finished:
			return false
	return false


static func has_action(session: RefCounted, action: String, seat_id: int = -1) -> bool:
	for record in session.journal.events:
		if str(record.get("type", "")) != "PHASE_ACTION":
			continue
		if str(record.get("action", "")) != action:
			continue
		if seat_id >= 0 and int(record.get("seat_id", -1)) != seat_id:
			continue
		return true
	return false


# ============================================================
# 3) 依赖替身（阶段夹具）
# ============================================================

## 只替换当前活动传导子帧的 cause／card_id（其余输入与全部流程保持真实）。
static func substitute_active_child_context(
	session: RefCounted, cause: StringName, card_id: int
) -> bool:
	var scheduler: RefCounted = scheduler_frame(session)
	if scheduler == null:
		return false
	var child_id := int(scheduler.local.get("current_child_frame_id", -1))
	if child_id < 0:
		return false
	var child: RefCounted = session.kernel.stack.find(child_id)
	if child == null:
		return false
	child.local["cause"] = String(cause)
	child.local["card_id"] = int(card_id)
	return true


# ============================================================
# 调度帧与权威事件查询
# ============================================================

static func scheduler_frames(session: RefCounted) -> Array:
	var result: Array = []
	for frame in session.state.frames:
		if str(frame.kind_token()) == "CHAIN_CONDUCTION":
			result.append(frame)
	return result


static func scheduler_frame(session: RefCounted) -> RefCounted:
	var frames: Array = scheduler_frames(session)
	if frames.is_empty():
		return null
	return frames[0]


static func scheduler_local(session: RefCounted) -> Dictionary:
	var scheduler: RefCounted = scheduler_frame(session)
	if scheduler == null:
		return {}
	return scheduler.local.duplicate(true)


static func records_of(session: RefCounted, action: String) -> Array:
	return F3Fixture.actions(session, action)


static func check_records(session: RefCounted) -> Array:
	var result: Array = []
	for record in records_of(session, "chain_seat_checked"):
		result.append({
			"seat_id": int(record.get("seat_id", -1)),
			"ring_index": int(record.get("ring_index", -1)),
			"result": str(record.get("result", "")),
		})
	return result


static func dispatched_records(session: RefCounted) -> Array:
	var result: Array = []
	for record in records_of(session, "chain_child_dispatched"):
		result.append({
			"seat_id": int(record.get("seat_id", -1)),
			"child_frame_id": int(record.get("child_frame_id", -1)),
			"scheduler_frame_id": int(record.get("scheduler_frame_id", -1)),
		})
	return result


static func completed_records(session: RefCounted) -> Array:
	var result: Array = []
	for record in records_of(session, "chain_child_completed"):
		result.append({
			"seat_id": int(record.get("seat_id", -1)),
			"child_frame_id": int(record.get("child_frame_id", -1)),
			"scheduler_frame_id": int(record.get("scheduler_frame_id", -1)),
			"applied_amount": int(record.get("applied_amount", -1)),
			"prevented": bool(record.get("prevented", false)),
		})
	return result


static func start_record(session: RefCounted) -> Dictionary:
	var records: Array = records_of(session, "chain_conduction")
	if records.is_empty():
		return {}
	return records[0]


static func closed_record(session: RefCounted) -> Dictionary:
	var records: Array = records_of(session, "chain_conduction_closed")
	if records.is_empty():
		return {}
	return records[0]


static func seats_of(records: Array) -> Array:
	var result: Array = []
	for record in records:
		result.append(int((record as Dictionary).get("seat_id", -1)))
	return result


static func results_of(records: Array) -> Array:
	var result: Array = []
	for record in records:
		result.append(str((record as Dictionary).get("result", "")))
	return result


static func records_for_seat(records: Array, seat_id: int) -> Array:
	var result: Array = []
	for record in records:
		if int((record as Dictionary).get("seat_id", -1)) == seat_id:
			result.append(record)
	return result


static func damage_records(session: RefCounted) -> Array:
	var result: Array = []
	for record in F3Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED):
		result.append({
			"target_seat_id": int(record.get("target_seat_id", -1)),
			"amount": int(record.get("amount", -1)),
			"attribute": int(record.get("attribute", -1)),
			"cause": str(record.get("cause", "")),
		})
	return result


static func damage_targets(session: RefCounted) -> Array:
	var result: Array = []
	for record in damage_records(session):
		result.append(int((record as Dictionary).get("target_seat_id", -1)))
	return result


static func damage_amounts(session: RefCounted) -> Array:
	var result: Array = []
	for record in damage_records(session):
		result.append(int((record as Dictionary).get("amount", -1)))
	return result


static func seat_state(session: RefCounted, seat_id: int) -> Dictionary:
	var player: RefCounted = session.store.player(seat_id)
	if player == null:
		return {"seat_id": seat_id, "missing": true}
	return {
		"seat_id": seat_id,
		"alive": bool(player.alive),
		"health": int(player.health),
		"chained": bool(player.has_flag(F2Enums.StateFlag.CHAINED)),
	}


# ============================================================
# 4) 权威投影（T56 恢复对照）
# ============================================================

## 纯数据投影：不含修订号、请求序号、帧 ID 等实现细节，只保留「权威状态与事件序列」。
static func authoritative_projection(session: RefCounted) -> Dictionary:
	var chain_actions: Array = []
	for action in CHAIN_ACTIONS:
		for record in records_of(session, action):
			chain_actions.append([
				action,
				int(record.get("seat_id", -1)),
				str(record.get("result", "")),
				int(record.get("child_frame_id", -1)),
				int(record.get("applied_amount", -1)),
				bool(record.get("prevented", false)),
			])
	var seats: Array = []
	for value in session.state.seat_id_list():
		seats.append(seat_state(session, int(value)))
	return {
		"damages": damage_records(session),
		"chain_actions": chain_actions,
		"seats": seats,
		"game_finished": F3Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED),
		"victory_reason": int(session.state.victory.reason_code) if session.state.victory != null else -1,
	}


# ============================================================
# 快照辅助（T56 篡改用例）
# ============================================================

## 快照中 CHAIN_CONDUCTION 帧记录的**引用**（对 `snapshot.duplicate(true)` 的副本直接改）。
static func snapshot_scheduler_row(snapshot: Dictionary) -> Dictionary:
	for row in Array(snapshot.get("frames", [])):
		if str((row as Dictionary).get("frame_type", "")) == "CHAIN_CONDUCTION":
			return row
	return {}


static func snapshot_frame_rows(snapshot: Dictionary, frame_type: String) -> Array:
	var result: Array = []
	for row in Array(snapshot.get("frames", [])):
		if str((row as Dictionary).get("frame_type", "")) == frame_type:
			result.append(row)
	return result
