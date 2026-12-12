## 无懈可击询问帧（NullifyFrame）—— 一层或多层嵌套的无懈窗口。
##
## 依据：B v1.2 14.1（NULLIFY_ASK：从本窗口锚点按逆时针逐个发布无懈询问，can_pass=true；
##       记录当前作用域和请求令牌；合法无懈压入子作用域，保存原目标及询问游标；
##       NULLIFY_RETURN：子帧完整返回，只更新对应父作用域结果；无懈有效则当前原牌效果取消；
##       无懈被反无懈抵消则原窗口从保存位置续问，尚未询问者不得漏问）、
##       A v1.8 2.6（每个窗口从该锦囊使用者开始，按逆时针依次询问所有存活角色；
##       任何被询问者均可为当前正在结算的目标使用无懈，不限于保护自己；
##       一张无懈只抵消当前目标的效果）、3.3（无懈可击自身可被无懈再次抵消，形成嵌套）、
##       2.12（后进先出：最内层无懈先结算）、P-007 v1.1 变更 4。
##
## 嵌套模型：本帧内部维护 `local["window_stack"]`（自底向上的窗口栈，元素为 scope_id）。
##   - 栈顶窗口负责发布询问；有人使用无懈时，**不新建帧**，而是建立子作用域并把子窗口压栈，
##     父窗口的询问游标保存在父作用域上（作用域对象就是游标载体）；
##   - 子窗口结束时弹栈：若子窗口有效，则父作用域被抵消、整个窗口结束；
##     若子窗口被抵消（反无懈），则从父作用域保存的游标继续询问，不漏问尚未询问者。
## 这样避免「无懈帧 preload 自身」的循环依赖，同时保持逐层作用域与独立游标。
##
## 步骤：
##   step 0：取栈顶窗口的当前待询问者（跳过已阵亡者，逐层推进游标）
##   step 1：发布无懈询问（CHOOSE_CARDS；can_pass=true）
##   step 2：消费答复（放弃 / 使用无懈）
##   step 3：完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const EffectScopeScript = preload("res://src/rules/settlement/effect_scope.gd")

const STEP_SELECT := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_DONE := 3

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.NULLIFY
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
	if not local.has("window_stack"):
		local["window_stack"] = [int(local.get("scope_id", -1))]


func kind_token() -> String:
	return "NULLIFY"


func step_name() -> String:
	match step_cursor:
		STEP_SELECT:
			return "NULLIFY_SELECT_ASKER"
		STEP_ASK:
			return "NULLIFY_ASK"
		STEP_RESOLVE:
			return "NULLIFY_RESOLVE"
		_:
			return "NULLIFY_DONE"


## 本帧最初负责的作用域（调用方传入；嵌套层在其子作用域上）。
func initial_scope() -> RefCounted:
	return host.scope(int(local.get("scope_id", -1)))


## 栈顶窗口（当前正在询问的那一层）。
func current_scope() -> RefCounted:
	var stack: Array = local.get("window_stack", [])
	if stack.is_empty():
		return null
	return host.scope(int(stack[stack.size() - 1]))


## 本窗口的受影响目标（原锦囊当前目标）。
func affected_seat_id() -> int:
	var scope := current_scope()
	if scope == null:
		return -1
	return int(scope.affected_seat_id)


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# 终局后不再询问无懈（B 14.4：进入 CLEANUP 后禁止新的游戏输入与牌效）。
	if host.is_finished_session():
		return _step_finish(&"cancelled_after_finish")
	match step_cursor:
		STEP_SELECT:
			return _step_select()
		STEP_ASK:
			return _step_ask()
		STEP_RESOLVE:
			return _step_resolve()
		_:
			done = true
			return StepResultScript.make_ok()


# ============================================================
# step 0：逐层推进游标，取当前待询问者
# ============================================================

func _step_select() -> RefCounted:
	while true:
		var scope := current_scope()
		if scope == null:
			# 窗口栈空：本帧负责的（最外层）窗口已经结束。
			return _step_finish(&"window_closed")
		# 本层无懈已经被使用（游标走完）：该层窗口用掉后不再恢复，弹栈回到上一层续问
		# （B 14.1：无懈被反无懈抵消时原窗口从保存位置续问，尚未询问者不得漏问）。
		if scope.state == EffectScopeScript.State.RESOLVED_NO_EFFECT:
			if not _close_top_window():
				return _step_finish(&"window_closed")
			continue
		# 父作用域已被有效抵消：本层无懈生效，本窗口结束（不再有任何贡献）。
		if scope.nullified:
			return _step_finish(&"already_nullified")
		var cursor := int(scope.cursor)
		while cursor < scope.ask_order.size():
			var seat_id := int(scope.ask_order[cursor])
			var player: RefCounted = host.store.player(seat_id)
			if player == null or not player.alive:
				cursor += 1
				continue
			scope.cursor = cursor
			local["asker_seat_id"] = seat_id
			step_cursor = STEP_ASK
			return StepResultScript.make_ok()
		# 本层一轮无人使用无懈：本层窗口关闭（若是子层则先结算其父作用域结果）。
		scope.cursor = cursor
		if not _close_top_window():
			# 栈空：本帧的窗口全部结束。
			return _step_finish(&"window_closed")
		# 弹栈后继续处理下一层（while 循环）。
	return StepResultScript.make_ok()


## 关闭栈顶窗口并弹栈。
## 若弹栈的是**子窗口**（parent_scope_id >= 0），先把结果写回父作用域
## （有效 → 父作用域被抵消；被反无懈 → 父窗口从保存游标继续）。
## 若栈顶窗口本身已被抵消（parent.nullified 由子层写入），则直接收尾。
## 返回是否仍需继续处理（栈非空且父窗口仍开放）。
func _close_top_window() -> bool:
	var stack: Array = local.get("window_stack", [])
	if stack.is_empty():
		return false
	var scope_id := int(stack[stack.size() - 1])
	var scope: RefCounted = host.scope(scope_id)
	if scope != null:
		# 本层已经使用过无懈（游标走完且未被抵消）：窗口关闭且不再恢复（A 2.6：一张无懈
		# 只抵消当前目标的效果，窗口用掉后该层不再询问）。
		if scope.state == EffectScopeScript.State.RESOLVED_NO_EFFECT:
			stack.pop_back()
			local["window_stack"] = stack
			return not stack.is_empty()
		if int(scope.parent_scope_id) >= 0:
			_resolve_child_outcome(scope_id)
		if scope.state == EffectScopeScript.State.OPEN:
			scope.state = EffectScopeScript.State.RESOLVED
	stack.pop_back()
	local["window_stack"] = stack
	if stack.is_empty():
		return false
	# 父窗口被本层无懈抵消时，父窗口不再询问：继续弹栈直到栈空。
	var parent: RefCounted = host.scope(int(stack[stack.size() - 1]))
	if parent != null and parent.nullified:
		return _close_top_window()
	return true


## step 3 的收尾：逐层把仍开放的作用域标记为已结算，并结束本帧。
func _step_finish(reason: String) -> RefCounted:
	# All physical nullify cards belong to this window, including nested counters.
	# Keep them public in processing until the chain closes, then discard once.
	var remaining: Array = []
	for card_id in local.get("nullify_card_ids", []):
		var card: RefCounted = host.store.card(int(card_id))
		if card != null and card.current_zone_id == host.zone_processing(): remaining.append(int(card_id))
	if not remaining.is_empty():
		var move: RefCounted = host.send_to_discard(remaining, &"nullify_finished", {"frame_id": frame_id})
		if not move.ok: return StepResultScript.make_error(move.error_code, move.message)
	var stack: Array = local.get("window_stack", [])
	for scope_id in stack:
		var scope: RefCounted = host.scope(int(scope_id))
		if scope != null and scope.state == EffectScopeScript.State.OPEN:
			scope.state = EffectScopeScript.State.RESOLVED
	local["window_stack"] = []
	result_code = StringName(reason)
	local["finish_reason"] = reason
	done = true
	return StepResultScript.make_ok()


## 发布无懈询问（can_pass=true；候选与提交共用数据化校验，B 14.1）。
func _step_ask() -> RefCounted:
	var scope := current_scope()
	if scope == null:
		return _step_finish(&"window_closed")
	var seat_id := int(local.get("asker_seat_id", -1))
	host.set_active_scope(int(scope.scope_id))
	var candidates: Array = host.nullify_candidates(seat_id, int(scope.scope_id))
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = seat_id
	request.card_candidates = candidates
	request.min_count = 1
	request.max_count = 1
	request.can_pass = true
	request.context = {
		"reason": "nullify_window",
		"effect_scope_id": int(scope.scope_id),
		"card_id": int(scope.source_card_id),
		"source_seat_id": int(scope.source_seat_id),
		"affected_seat_id": int(scope.affected_seat_id),
		"anchor_seat_id": int(scope.anchor_seat_id),
		"targets_empty": true,
		"note": "目标为当前活动锦囊效果作用域，角色目标列表为空（B v1.2 14.1）",
	}
	host.publish_request(self, request)
	local["ask_seq"] = int(request.seq)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "nullify_ask",
		"scope_id": int(scope.scope_id),
		"affected_seat_id": int(scope.affected_seat_id),
		"anchor_seat_id": int(scope.anchor_seat_id),
		"cursor": int(scope.cursor),
		"candidate_count": candidates.size(),
	})
	step_cursor = STEP_RESOLVE
	return StepResultScript.make_input(request)


## 消费答复：放弃则推进游标；使用无懈则建立子作用域并把子窗口压栈。
func _step_resolve() -> RefCounted:
	var scope := current_scope()
	if scope == null:
		return _step_finish(&"window_closed")
	var seat_id := int(local.get("asker_seat_id", -1))
	var decision: Dictionary = local.get("decision", {})
	local.erase("decision")
	var card_ids: Array = decision.get("card_ids", [])
	var pass_flag: bool = bool(decision.get("pass", false))
	if card_ids.is_empty() or pass_flag:
		# 放弃：推进本窗口询问游标，继续下一位（A 2.6）。
		scope.cursor = int(scope.cursor) + 1
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "nullify_pass",
			"scope_id": int(scope.scope_id),
			"cursor_after": int(scope.cursor),
		})
		step_cursor = STEP_SELECT
		return StepResultScript.make_ok()
	var nullify_card_id := int(card_ids[0])
	var problem: String = host.nullify_problem(seat_id, nullify_card_id, int(scope.scope_id))
	if problem != "":
		# 非法答复不得改变任何已提交状态（B 第 6 章第 5 条）：重新发布询问，游标不动。
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": seat_id,
			"reason": problem,
			"error_code": "NULLIFY_DECISION_REJECTED",
			"scope_id": int(scope.scope_id),
		})
		host.consume_pending_request()
		step_cursor = STEP_ASK
		return StepResultScript.make_ok()
	return _play_nullify(seat_id, nullify_card_id, scope)


## 使用一层无懈：实体牌进入处理区，建立子作用域并把子窗口压栈。
func _play_nullify(seat_id: int, nullify_card_id: int, current: RefCounted) -> RefCounted:
	var player: RefCounted = host.store.player(host.wuyong.provider(host, seat_id, nullify_card_id))
	var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(
		player.hand_zone_id, host.zone_processing(), [nullify_card_id], &"nullify_card",
		{"seat_id": seat_id, "frame_id": frame_id, "scope_id": int(current.scope_id)}
	))
	if not move.ok:
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": seat_id,
			"reason": move.message,
			"error_code": String(move.error_code),
			"scope_id": int(current.scope_id),
		})
		host.consume_pending_request()
		step_cursor = STEP_ASK
		return StepResultScript.make_ok()
	# 保存父窗口的询问游标：先越过本层使用者，再继续（B 14.1 NULLIFY_RETURN 续问语义）。
	current.cursor = int(current.cursor) + 1
	if host.wushuai.marked(host, seat_id, nullify_card_id):
		host.send_to_discard([nullify_card_id], &"nullify_card_finished")
		step_cursor = STEP_SELECT
		return StepResultScript.make_ok()
	# 本层是否被抵消**不在这里决定**：由子窗口（反无懈）关闭时判定——
	#   - 子窗口有效（无人反无懈）→ 本层无懈生效，父作用域被抵消，整个窗口关闭；
	#   - 子窗口被反无懈抵消 → 本窗口从保存的游标继续询问尚未询问者
	#     （P-007 v1.1 变更 4 第 5 条：反无懈回应的是该张无懈自身，子帧恢复时原窗口继续
	#     保存的询问游标，不改原牌目标游标）。
	# 因此这里**不得**把本层标记为「已用尽且不再恢复」：那会让被反无懈抵消后的原窗口
	# 无法续问（T32 的真实缺陷）。
	# 子窗口锚点 = 该张无懈的使用者；已阵亡则沿原座位方向从下一存活者起问（B 14.1）。
	var child_ask_order: Array = host.seat_ring_counter_clockwise(seat_id)
	var child: RefCounted = host.new_scope(
		frame_id, int(current.scope_id), EffectScopeScript.Kind.NULLIFY, nullify_card_id,
		seat_id, int(current.affected_seat_id), seat_id, child_ask_order
	)
	# A Hunya-covered use of Nullify cannot itself receive a counter-Nullify.
	if host.qinbaisheng.consume_use(host, seat_id): child.cursor = child.ask_order.size()
	host.log_event(EventJournalScript.EVENT_CARD_USED, {
		"seat_id": seat_id,
		"card_id": nullify_card_id,
		"definition_id": "wuxiekeji",
		"targets": [],
		"effect_scope_id": int(current.scope_id),
		"child_scope_id": int(child.scope_id),
		"frame_step": "nullify_used",
	})
	local["nullify_card_ids"] = Array(local.get("nullify_card_ids", [])) + [nullify_card_id]
	local["nullify_seats"] = Array(local.get("nullify_seats", [])) + [seat_id]
	var stack: Array = local.get("window_stack", [])
	stack.append(int(child.scope_id))
	local["window_stack"] = stack
	step_cursor = STEP_SELECT
	return StepResultScript.make_ok()


## 子窗口弹栈后的收尾判定（由 _step_select 的循环在弹栈后读取）。
## 说明：为了保持「子窗口结束 → 更新父作用域 → 父窗口续问」的语义，
## `_step_select` 在弹栈后立即继续处理父窗口；父作用域的抵消状态在弹栈时已由
## `_resolve_child_outcome()` 写入。
func _resolve_child_outcome(child_scope_id: int) -> void:
	var child: RefCounted = host.scope(child_scope_id)
	if child == null:
		return
	var parent: RefCounted = host.scope(int(child.parent_scope_id))
	if parent == null:
		return
	if child.nullified:
		# 本层无懈被反无懈抵消：父窗口从保存的游标继续询问尚未询问者（B 14.1）。
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": int(child.source_seat_id),
			"action": "nullify_countered",
			"scope_id": int(parent.scope_id),
			"child_scope_id": int(child.scope_id),
			"cursor_resume": int(parent.cursor),
		})
		return
	# 本层无懈有效：父作用域被抵消（原锦囊当前目标的效果被取消）。
	parent.nullified = true
	parent.state = EffectScopeScript.State.NULLIFIED
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": int(child.source_seat_id),
		"action": "nullify_effective",
		"scope_id": int(parent.scope_id),
		"affected_seat_id": int(parent.affected_seat_id),
		"source_card_id": int(parent.source_card_id),
	})


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# 只接受当前询问序号的答复：插入结算越过旧询问后重新发布时，旧答复必须丢弃。
	var incoming_seq: int = int(decision_input.get("request_seq", -1))
	var current_seq: int = int(local.get("ask_seq", -2))
	if incoming_seq != current_seq:
		return StepResultScript.make_ok()
	local["decision"] = decision_input.duplicate(true)
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	local.erase("decision")
	if step_cursor == STEP_RESOLVE:
		step_cursor = STEP_ASK


func cursor_state() -> Dictionary:
	var stack: Array = local.get("window_stack", [])
	var current := current_scope()
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"scope_id": int(local.get("scope_id", -1)),
		"window_stack": Array(stack),
		"depth": stack.size(),
		"current_scope_id": int(current.scope_id) if current != null else -1,
		"parent_scope_id": int(current.parent_scope_id) if current != null else -1,
		"affected_seat_id": affected_seat_id(),
		"anchor_seat_id": int(current.anchor_seat_id) if current != null else -1,
		"cursor": int(current.cursor) if current != null else -1,
		"ask_order": Array(current.ask_order) if current != null else [],
		"nullified": bool(current.nullified) if current != null else false,
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
