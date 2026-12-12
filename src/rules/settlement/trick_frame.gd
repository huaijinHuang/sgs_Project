## 锦囊逐目标结算帧（TrickFrame）—— F3 的核心：逐目标无懈、先无懈后目标响应、逐目标牌效。
##
## 依据：B v1.2 14.1（当前目标步骤表 TARGET_BEGIN / NULLIFY_ASK / NULLIFY_RETURN /
##       TARGET_RESPONSE / TARGET_EFFECT / TARGET_ADVANCE）与 14.4（顺序 AOE 与终局收尾）；
##       A v1.8 2.6 第 4、5 步（单目标锦囊在该目标效果生效前建立窗口；多目标普通锦囊在每个
##       目标的效果生效前分别建立窗口；每个窗口从该锦囊使用者起逆时针询问所有存活角色；
##       先完整结算当前目标的无懈窗口及嵌套，再询问其响应，随后完成牌效及插入结算，
##       才进入下一目标）、2.12（后进先出与插入结算）、P-007 v1.1 变更 4。
##
## 关键状态（不得互相替代）：
##   - target_order / target_cursor ：原牌目标游标（A 2.6 目标顺序）
##   - 每个目标的作用域 scope_id    ：该目标的独立效果作用域（父作用域 + 询问游标）
##   - local["target_states"]       ：逐目标的局部结果（是否被抵消、是否完成响应、牌效结果）
## 无懈询问游标保存在作用域对象上（不占用本帧游标），子帧返回后只更新对应父作用域。
##
## 终局（B 14.4）：一旦 state.victory 产生，本帧立即进入技术收尾：不再询问、不再施加牌效、
## 不再推进目标；未处理的目标记为 cancelled。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const EffectScopeScript = preload("res://src/rules/settlement/effect_scope.gd")
const NullifyFrameScript = preload("res://src/rules/settlement/nullify_frame.gd")
const EffectFrameScript = preload("res://src/rules/settlement/effect_frame.gd")
const JudgmentFrameScript = preload("res://src/rules/settlement/judgment_frame.gd")

const STEP_TARGET_BEGIN := 0
const STEP_NULLIFY_ASK := 1
const STEP_NULLIFY_RETURN := 2
const STEP_TARGET_RESPONSE := 3
const STEP_RESPONSE_RESOLVE := 4
const STEP_TARGET_EFFECT := 5
const STEP_EFFECT_RETURN := 6
const STEP_TARGET_ADVANCE := 7
const STEP_DONE := 8
## F4-A 追加步骤（不重排既有常量，避免改变既有日志中的 step 名称）：
## 逐目标先无懈，再由**当前目标本人**通过标准 CHOOSE_CARDS 从专属池选牌（B v1.3.2 15.5）。
const STEP_POOL_CHOICE := 9
const STEP_POOL_RESOLVE := 10
const STEP_DODGE_JUDGMENT := 11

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
var _await_choice_frame: RefCounted = null
var _baguazhen_judgment_frame: RefCounted = null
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
	return "TRICK"


func step_name() -> String:
	match step_cursor:
		STEP_TARGET_BEGIN:
			return "TARGET_BEGIN"
		STEP_NULLIFY_ASK:
			return "NULLIFY_ASK"
		STEP_NULLIFY_RETURN:
			return "NULLIFY_RETURN"
		STEP_TARGET_RESPONSE:
			return "TARGET_RESPONSE"
		STEP_RESPONSE_RESOLVE:
			return "TARGET_RESPONSE_RESOLVE"
		STEP_TARGET_EFFECT:
			return "TARGET_EFFECT"
		STEP_EFFECT_RETURN:
			return "TARGET_EFFECT_RETURN"
		STEP_TARGET_ADVANCE:
			return "TARGET_ADVANCE"
		STEP_POOL_CHOICE:
			return "TARGET_POOL_CHOICE"
		STEP_POOL_RESOLVE:
			return "TARGET_POOL_RESOLVE"
		STEP_DODGE_JUDGMENT:
			return "TARGET_DODGE_JUDGMENT"
		_:
			return "TRICK_DONE"


## 本帧使用的实体牌 ID。
func trick_card_id() -> int:
	return int(local.get("card_id", -1))


## 本帧使用的锦囊牌定义 ID。
func trick_definition_id() -> StringName:
	var instance: RefCounted = host.store.card(trick_card_id())
	if instance == null:
		return StringName(local.get("virtual_definition_id", ""))
	return instance.definition_id


## 当前目标席位；越界返回 -1。
func current_target_seat_id() -> int:
	if target_cursor < 0 or target_cursor >= target_seat_ids.size():
		return -1
	return int(target_seat_ids[target_cursor])


## 当前目标的作用域；无则 null。
func current_scope() -> RefCounted:
	return host.scope(int(local.get("current_scope_id", -1)))


## 当前目标的处理器实例（可能为 null，例如本牌不需要牌效）。
func current_handler() -> RefCounted:
	return local.get("handler", null)


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# B 14.4：终局后不再进行任何游戏效果；只做本帧的技术收尾。
	if host.is_finished_session() or host.is_lord_dead():
		return _step_terminated()
	match step_cursor:
		STEP_TARGET_BEGIN:
			return _step_target_begin()
		STEP_NULLIFY_ASK:
			return _step_nullify_ask()
		STEP_NULLIFY_RETURN:
			return _step_nullify_return()
		STEP_TARGET_RESPONSE:
			return _step_target_response()
		STEP_RESPONSE_RESOLVE:
			return _step_response_resolve()
		STEP_TARGET_EFFECT:
			return _step_target_effect()
		STEP_EFFECT_RETURN:
			return _step_effect_return()
		STEP_TARGET_ADVANCE:
			return _step_target_advance()
		STEP_POOL_CHOICE:
			return _step_pool_choice()
		STEP_POOL_RESOLVE:
			return _step_pool_resolve()
		STEP_DODGE_JUDGMENT:
			return _step_dodge_judgment()
		_:
			done = true
			result_code = &"trick_resolved"
			return StepResultScript.make_ok()


## 终局技术收尾：作废活动作用域、停止后续目标与牌效（B 14.4 / A 2.3）。
func _step_terminated() -> RefCounted:
	var scope: RefCounted = current_scope()
	if scope != null and scope.state == EffectScopeScript.State.OPEN:
		scope.state = EffectScopeScript.State.CANCELLED
	host.set_active_scope(-1)
	var cancelled: Array = []
	for index in range(target_cursor, target_seat_ids.size()):
		cancelled.append(int(target_seat_ids[index]))
	if not cancelled.is_empty():
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": source_seat_id,
			"action": "trick_targets_cancelled_after_finish",
			"card_id": trick_card_id(),
			"cancelled_targets": cancelled,
			"reason": "game_finished_stop_remaining_effects",
		})
	local["cancelled_targets"] = cancelled
	_finalize_pool("game_finished_stop_remaining_effects")
	done = true
	result_code = &"trick_cancelled_after_finish"
	return StepResultScript.make_ok()


## 清理由本帧建立的专属池：剩余且仍在处理区的成员弃置、标签清除、池关闭（B 15.5 / 14.4）。
## 幂等：已关闭或成员已被取走时不重复移动。
func _finalize_pool(reason: String) -> void:
	var pool_id := current_pool_id()
	if pool_id <= 0:
		return
	var move: RefCounted = host.finalize_transient_pool(pool_id, StringName(reason))
	if not move.ok:
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": source_seat_id,
			"reason": "专属池清池失败：%s" % move.message,
			"error_code": String(move.error_code),
			"pool_id": pool_id,
			"card_id": trick_card_id(),
		})


# ============================================================
# 步骤 0：建立当前目标的独立作用域（B 14.1 TARGET_BEGIN）
# ============================================================

func _step_target_begin() -> RefCounted:
	if local.get("wu_invalid", false):
		_finalize_pool("trick_targets_exhausted")
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	# 目标顺序：由 CardUseFrame 按 A 2.6 的目标顺序在声明阶段冻结（local["targets"]）。
	# 每次推进到目标时重验存活状态（P-007 变更 3 第 3 条）；已阵亡则跳过，不建立作用域。
	while target_cursor < target_seat_ids.size():
		var seat_id := int(target_seat_ids[target_cursor])
		var player: RefCounted = host.store.player(seat_id)
		if player != null and player.alive:
			break
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "trick_target_skipped",
			"reason": "target_not_alive",
			"card_id": trick_card_id(),
		})
		target_cursor += 1
	if target_cursor >= target_seat_ids.size():
		_finalize_pool("trick_targets_exhausted")
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	var target_seat_id := int(target_seat_ids[target_cursor])
	if host.boqing.immune_indulgence(host, target_seat_id, host.instance_definition_id(trick_card_id())):
		target_cursor += 1
		return StepResultScript.make_ok()
	if not local.get("mingbai", false) and host.fairy.prevent(host, target_seat_id, source_seat_id, "card", "trick_target"):
		target_cursor += 1
		return StepResultScript.make_ok()
	var anchor_seat_id: int = _nullify_anchor_seat_id()
	# 询问顺序：从原锦囊使用者起逆时针往下家询问所有存活角色（含使用者本人）。
	# 使用者已阵亡时保留其原座位作为方向锚点（B 14.1 / P-007 变更 4 第 5 条）。
	var ask_order: Array = host.seat_ring_counter_clockwise(anchor_seat_id)
	var scope: RefCounted = host.new_scope(
		frame_id, -1, EffectScopeScript.Kind.TRICK_TARGET, trick_card_id(),
		source_seat_id, target_seat_id, anchor_seat_id, ask_order
	)
	if local.has("virtual_definition_id"): scope.info["virtual_definition_id"] = str(local.virtual_definition_id)
	if local.has("forced_slash_target_seat_id"):
		scope.info["forced_slash_target_seat_id"] = int(local["forced_slash_target_seat_id"])
	local["current_scope_id"] = int(scope.scope_id)
	local["current_target_seat_id"] = target_seat_id
	local["effect_nullified"] = false
	local["response_made"] = false
	local["response_card_ids"] = []
	local["response_required"] = false
	local["response_published"] = false
	local["effect_finished"] = false
	local.erase("handler")
	local.erase("effect_frame_id")
	local.erase("nullify_frame_id")
	local.erase("nullify_frame")
	local.erase("baguazhen_asked")
	local.erase("awaiting")
	_await_choice_frame = null
	_baguazhen_judgment_frame = null
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "trick_target_begin",
		"card_id": trick_card_id(),
		"target_seat_id": target_seat_id,
		"scope_id": int(scope.scope_id),
		"anchor_seat_id": anchor_seat_id,
		"target_index": target_cursor,
		"target_count": target_seat_ids.size(),
	})
	step_cursor = STEP_NULLIFY_ASK
	return StepResultScript.make_ok()


## 本目标无懈窗口的锚点席位：原锦囊使用者（延时锦囊为原使用者，B 14.1）。
func _nullify_anchor_seat_id() -> int:
	var seat := int(local.get("anchor_seat_id", source_seat_id))
	if seat < 0:
		seat = source_seat_id
	return seat


# ============================================================
# 步骤 1～2：当前目标的无懈窗口与子帧返回（B 14.1 NULLIFY_ASK / NULLIFY_RETURN）
# ============================================================

func _step_nullify_ask() -> RefCounted:
	if local.get("mingbai", false) or local.get("unrespondable", false):
		var forced_scope: RefCounted = current_scope()
		if forced_scope != null: forced_scope.state = EffectScopeScript.State.RESOLVED
		if int(local.get("harvest_pool_id", 0)) > 0:
			step_cursor = STEP_POOL_CHOICE
			return StepResultScript.make_ok()
		step_cursor = STEP_TARGET_RESPONSE
		return StepResultScript.make_ok()
	var scope: RefCounted = current_scope()
	if scope == null:
		return StepResultScript.make_error(&"NO_SCOPE", "当前目标缺少效果作用域")
	host.set_active_scope(int(scope.scope_id))
	var frame: RefCounted = NullifyFrameScript.new()
	frame.source_seat_id = source_seat_id
	frame.target_seat_ids = [int(local.get("current_target_seat_id", -1))]
	frame.local["scope_id"] = int(scope.scope_id)
	frame.local["card_id"] = trick_card_id()
	host.push_frame(frame)
	local["nullify_frame_id"] = int(frame.frame_id)
	# 同时保存子帧对象引用：内核的推进循环会在子帧 done 的同一轮把它弹栈，
	# 父帧重新被推进时 stack.find() 已找不到它，只有对象引用才能读到子帧的完成状态。
	local["nullify_frame"] = frame
	step_cursor = STEP_NULLIFY_RETURN
	return StepResultScript.make_ok()


func _step_nullify_return() -> RefCounted:
	var frame: RefCounted = local.get("nullify_frame", null)
	if frame != null and not bool(frame.done):
		return StepResultScript.make_ok()
	local.erase("nullify_frame")
	# 子帧完整返回：只更新对应父作用域的结果（B 14.1）。
	host.set_active_scope(-1)
	var scope: RefCounted = current_scope()
	if scope == null:
		return StepResultScript.make_error(&"NO_SCOPE", "无懈窗口返回后找不到作用域")
	var nullified: bool = scope.nullified
	local["effect_nullified"] = nullified
	local["nullify_result"] = {
		"scope_id": int(scope.scope_id),
		"nullified": nullified,
	}
	scope.state = EffectScopeScript.State.RESOLVED
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "trick_nullify_window_closed",
		"card_id": trick_card_id(),
		"target_seat_id": int(local.get("current_target_seat_id", -1)),
		"target_index": target_cursor + 1,
		"target_count": target_seat_ids.size(),
		"scope_id": int(scope.scope_id),
		"nullified": nullified,
	})
	# 被有效抵消的目标不再要求出杀／出闪，也不施加其牌效（A 2.6 / P-007 变更 4 第 6 条）。
	# F4-A：被抵消的目标也不同时询问池选牌（T50：抵消不问选牌）。
	if nullified:
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	# F4-A（B 15.5）：先无懈，再由当前目标本人从专属池选牌；空池不创建无法回答的请求。
	if int(local.get("harvest_pool_id", 0)) > 0:
		step_cursor = STEP_POOL_CHOICE
		return StepResultScript.make_ok()
	step_cursor = STEP_TARGET_RESPONSE
	return StepResultScript.make_ok()


# ============================================================
# 步骤 3～4：当前目标的普通响应（先无懈后目标响应）
# ============================================================

func _step_target_response() -> RefCounted:
	# 已发布且未被越过（例如直接单步推进到本帧）：等待同一答复，不重复发布。
	# 被插入结算越过时 on_request_overtaken() 会把 response_published 复位，本步骤据此重新发布。
	if bool(local.get("response_published", false)):
		var pending: RefCounted = host.pending_request()
		if pending != null and int(pending.owner_frame_id) == frame_id:
			return StepResultScript.make_input(pending)
		local["response_published"] = false
	var seat_id := int(local.get("current_target_seat_id", -1))
	var target: RefCounted = host.store.player(seat_id)
	if target == null or not target.alive:
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()

	# 藤甲（A 3.5.2）：南蛮入侵与万箭齐发对装备藤甲的角色无效。
	var t_def := trick_definition_id()
	if t_def in [&"nanmanruqin", &"wanjianqifa"] and not bool(local.get("mingbai", false)):
		if host.rules_query().armor_definition_id(seat_id) == &"tengjia":
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": seat_id,
				"action": "tengjia_immune_aoe",
				"source_seat_id": source_seat_id,
				"target_seat_id": seat_id,
				"card_id": trick_card_id(),
				"trick_definition_id": String(t_def),
				"armor": "tengjia",
				"timing": "TARGET_RESPONSE",
			})
			step_cursor = STEP_TARGET_ADVANCE
			return StepResultScript.make_ok()

	var handler := _ensure_handler()
	# 没有响应要求的牌直接进入 TARGET_EFFECT（A 2.6 第 5 步）。
	if handler == null or handler.response_requirement() == &"":
		local["response_required"] = false
		step_cursor = STEP_TARGET_EFFECT
		return StepResultScript.make_ok()
	var need: StringName = handler.response_requirement()
	if local.get("mingbai", false) or local.get("unrespondable", false):
		local["handler_response_declined"] = true
		step_cursor = STEP_TARGET_EFFECT
		return StepResultScript.make_ok()

	# 八卦阵（A 3.5.2）：需要使用或打出【闪】时（如万箭齐发），可判定八卦阵。
	if need == &"shan" and host.rules_query().armor_definition_id(seat_id) == &"baguazhen" and not bool(local.get("baguazhen_asked", false)):
		local["baguazhen_asked"] = true
		var baguazhen_frame: RefCounted = host.kernel_new_choice_frame(
			seat_id, F2Enums.ChoiceKind.CHOOSE_OPTION,
			["use_baguazhen", "decline"], true,
			{
				"reason": "baguazhen_confirm",
				"source_seat_id": source_seat_id,
				"target_seat_id": seat_id,
				"card_id": trick_card_id(),
			}
		)
		_await_choice_frame = baguazhen_frame
		local["baguazhen_confirm_frame_id"] = int(baguazhen_frame.frame_id)
		local["awaiting"] = "baguazhen_confirm"
		step_cursor = STEP_RESPONSE_RESOLVE
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "baguazhen_ask",
			"source_seat_id": source_seat_id,
			"card_id": trick_card_id(),
		})
		return StepResultScript.make_ok()

	var candidates: Array = host.action_validator().response_card_candidates(seat_id, need)
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = seat_id
	request.card_candidates = candidates
	request.min_count = 1
	request.max_count = 1
	request.can_pass = true
	request.context = {
		"reason": "trick_target_response",
		"need": String(need),
		"source_seat_id": source_seat_id,
		"target_seat_id": seat_id,
		"card_id": trick_card_id(),
		"scope_id": int(local.get("current_scope_id", -1)),
	}
	host.publish_request(self, request)
	local["response_required"] = true
	local["response_published"] = true
	local["response_request_seq"] = int(request.seq)
	# 步骤游标停在 TARGET_RESPONSE：答复被真正消费之前不推进本帧
	# （B 第 6 章第 3 条：插入结算期间父帧步骤与游标保持不变；被越过后从本步骤重新发布）。
	# 只有 handle_decision 收到属于本次询问的答复时才推进到 STEP_RESPONSE_RESOLVE。
	return StepResultScript.make_input(request)


func _step_response_resolve() -> RefCounted:
	if str(local.get("awaiting", "")) == "baguazhen_confirm":
		return _resolve_baguazhen_confirm()
	var decision: Dictionary = local.get("decision", {})
	var card_ids: Array = decision.get("card_ids", [])
	var seat_id := int(local.get("current_target_seat_id", -1))
	if not card_ids.is_empty():
		# 选择响应牌必须落实为打出：先移入处理区，再弃置并发布公共响应事件。
		# 处理器只负责抵消当前目标的牌效，不能以 responded=true 代替实体牌消耗。
		var response_id := int(card_ids[0])
		var response_face: StringName = host.instance_definition_id(response_id)
		var handler := _ensure_handler()
		var need: StringName = handler.response_requirement()
		var context := {
			"need": String(need),
			"against_card_id": trick_card_id(),
			"source_seat_id": source_seat_id,
			"scope_id": int(local.get("current_scope_id", -1)),
		}
		var move: RefCounted = host.play_card(response_id, seat_id, &"card_play", context)
		if not move.ok:
			return StepResultScript.make_error(move.error_code, move.message)
		var discarded: RefCounted = host.send_to_discard(
			[response_id], &"card_played_finished", {"seat_id": seat_id}
		)
		if not discarded.ok:
			return StepResultScript.make_error(discarded.error_code, discarded.message)
		context["seat_id"] = seat_id
		context["card_id"] = response_id
		context["definition_id"] = String(response_face)
		host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, context)
		if host.wushuai.marked(host, seat_id, response_id): card_ids = []
	else:
		host.wushuai.missed(host, seat_id, source_seat_id)
	local["response_made"] = not card_ids.is_empty()
	local["response_card_ids"] = Array(card_ids)
	local.erase("decision")
	if card_ids.is_empty():
		local["handler_response_declined"] = true
	else:
		local["handler_response_made"] = true
	step_cursor = STEP_TARGET_EFFECT
	return StepResultScript.make_ok()


func _resolve_baguazhen_confirm() -> RefCounted:
	if _await_choice_frame != null and not _await_choice_frame.done:
		return StepResultScript.make_ok()
	var decision: Dictionary = _await_choice_frame.decision() if _await_choice_frame != null else {}
	local.erase("awaiting")
	local.erase("decision")
	_await_choice_frame = null
	if bool(decision.get("pass", false)) or str(decision.get("option", "")) == "decline":
		step_cursor = STEP_TARGET_RESPONSE
		return StepResultScript.make_ok()
	var seat_id := int(local.get("current_target_seat_id", -1))
	var frame: RefCounted = JudgmentFrameScript.new()
	frame.source_seat_id = seat_id
	frame.target_seat_ids = [seat_id]
	frame.local["judged_seat_id"] = seat_id
	frame.local["reason"] = "baguazhen"
	frame.local["need_rank"] = false
	for card_id in host.rules_query().equipment_card_ids(seat_id):
		if host.store.card(card_id).definition_id == &"baguazhen":
			frame.local["card_id"] = card_id
			break
	host.push_frame(frame)
	_baguazhen_judgment_frame = frame
	local["baguazhen_judgment_frame_id"] = int(frame.frame_id)
	step_cursor = STEP_DODGE_JUDGMENT
	return StepResultScript.make_ok()


func _step_dodge_judgment() -> RefCounted:
	var frame: RefCounted = _baguazhen_judgment_frame
	if frame == null:
		return StepResultScript.make_error(&"NO_JUDGMENT", "八卦阵判定帧缺失")
	if not frame.done:
		return StepResultScript.make_ok()
	var judgment: Dictionary = frame.judgment_result()
	var seat_id := int(local.get("current_target_seat_id", -1))
	if str(judgment.get("status", "RESULT")) == "NO_RESULT":
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "baguazhen_judgment_no_result",
			"status": "NO_RESULT",
			"reason": str(judgment.get("reason", "")),
			"virtual_dodge": false,
			"card_id": trick_card_id(),
			"note": "判定无结果：八卦阵不视为闪，继续正常闪响应",
		})
		step_cursor = STEP_TARGET_RESPONSE
		return StepResultScript.make_ok()
	var suit := int(judgment.get("suit", CardEnums.SUIT_NONE))
	var is_red: bool = suit == CardEnums.Suit.HEART or suit == CardEnums.Suit.DIAMOND
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "baguazhen_judgment",
		"judged_suit": suit,
		"judged_rank": int(judgment.get("rank", CardEnums.RANK_NONE)),
		"is_red": is_red,
		"virtual_dodge": is_red,
		"card_id": trick_card_id(),
	})
	if is_red:
		host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, {
			"seat_id": seat_id,
			"card_id": -1,
			"definition_id": "shan",
			"need": "shan",
			"against_card_id": trick_card_id(),
			"source_seat_id": source_seat_id,
			"virtual": true,
		})
		local["response_made"] = true
		local["response_card_ids"] = []
		local["handler_response_made"] = true
		step_cursor = STEP_TARGET_EFFECT
		return StepResultScript.make_ok()
	step_cursor = STEP_TARGET_RESPONSE
	return StepResultScript.make_ok()


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# F4-A：专属池选牌答复（与普通响应各自独立的询问与序号）。
	var incoming_seq: int = int(decision_input.get("request_seq", -1))
	if step_cursor == STEP_POOL_CHOICE:
		var pool_seq: int = int(local.get("pool_choice_request_seq", -2))
		if incoming_seq != pool_seq:
			return StepResultScript.make_ok()
		local["decision"] = decision_input.duplicate(true)
		step_cursor = STEP_POOL_RESOLVE
		return StepResultScript.make_ok()
	# 只接受本次响应询问的答复（插入结算越过旧询问后重新发布时，旧答复必须丢弃）。
	var current_seq: int = int(local.get("response_request_seq", -2))
	if incoming_seq != current_seq:
		return StepResultScript.make_ok()
	local["decision"] = decision_input.duplicate(true)
	# 答复已消费：此时才从询问步骤推进到消费步骤（询问期间游标保持 TARGET_RESPONSE）。
	step_cursor = STEP_RESPONSE_RESOLVE
	return StepResultScript.make_ok()


# ============================================================
# 步骤 5～6：当前目标的牌效与插入结算
# ============================================================

## 步骤 5～6：当前目标的牌效与插入结算。
## 交互式处理器的推进循环写在本方法内：**每个步骤只推进处理器一步**，若处理器已压入子帧
## （选择帧 / 判定帧 / 杀帧）则原地等待，由结算栈先完整结算子帧（B 第 6 章第 3 条）。
## 非交互式处理器一次结算完毕；若其结算压入了插入帧（例如南蛮／万箭的伤害），
## 同样由结算栈先完成插入帧再推进目标。
func _step_target_effect() -> RefCounted:
	var handler := _ensure_handler()
	if handler == null:
		# 本牌没有绑定的效果处理器：不得用默认行为掩盖缺口（B 第 6 章）。
		return StepResultScript.make_error(
			&"EFFECT_NOT_REGISTERED",
			"牌「%s」（effect_id=%s）没有绑定的效果处理器（B 第 3 章 EffectRegistry）" % [
				String(local.get("definition_id", "")),
				String(local.get("effect_id", "")),
			]
		)
	# 交互式处理器：若已压入子帧则先等子帧完成（不推进处理器步骤）。
	# handler.waiting 是本帧重新进入时的唯一判据；子帧已经返回（本帧重新成为栈顶）时清除它，
	# 让处理器继续推进并自行消费子帧结果（B 第 6 章第 3 条：子帧完成后回到父帧继续）。
	var handler_ctx := current_handler()
	if handler.interactive() and handler_ctx != null:
		if host.top_frame_is(self):
			if bool(handler_ctx.waiting):
				handler_ctx.waiting = false
		elif bool(handler_ctx.waiting):
			# 子帧仍占据栈顶：本帧原地等待，不推进处理器。
			return StepResultScript.make_ok()
	if handler.interactive() and not host.top_frame_is(self):
		return StepResultScript.make_ok()
	# 处理器已经结束（例如响应未打出杀／闪时 on_response_declined 直接造成伤害并置 done）：
	# 记录局部结果并推进到下一目标。
	if handler.done:
		local["effect_result"] = handler.result.duplicate(true)
		local["effect_finished"] = true
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	# 响应未满足：按处理器声明的规则处理（例如南蛮／万箭未打出杀／闪则受伤）。
	if bool(local.get("handler_response_declined", false)):
		local.erase("handler_response_declined")
		host.consume_pending_request()
		handler.on_response_declined()
	elif bool(local.get("handler_response_made", false)):
		local.erase("handler_response_made")
		host.consume_pending_request()
		handler.on_response_made(Array(local.get("response_card_ids", [])))
	if handler.done:
		local["effect_result"] = handler.result.duplicate(true)
		local["effect_finished"] = true
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	if bool(local.get("effect_finished", false)):
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	# 非交互效果：在本步骤立即结算（一次完成）。无懈窗口已在 TARGET_BEGIN/NULLIFY_* 完成，
	# 因此这里的牌效是「当前目标未被有效抵消」后的效果（A 2.6 第 5 步）。
	if not handler.interactive():
		var depth_before: int = host.stack.depth()
		var outcome: Dictionary = handler.resolve(_effect_context())
		if int(local.get("xianling_level", 1)) >= 2 and local.get("virtual_definition_id", "") == "taoyuanjieyi":
			host.fairy.note_bonus(host, int(local.get("current_target_seat_id", -1)), source_seat_id, int(outcome.get("amount", 0)))
		local["effect_result"] = outcome.duplicate(true)
		if not bool(outcome.get("ok", true)):
			return StepResultScript.make_error(
				&"EFFECT_FAILED", str(outcome.get("error", "牌效结算失败"))
			)
		local["effect_finished"] = true
		step_cursor = STEP_TARGET_ADVANCE
		# 若结算压入了插入帧（例如南蛮／万箭的伤害），由结算栈先完成它；
		# 本帧在下一轮重新进入 TARGET_ADVANCE 前不会再施加任何牌效。
		if host.stack.depth() > depth_before:
			return StepResultScript.make_ok()
		return StepResultScript.make_ok()
	# 交互效果：直接由本帧游标推进处理器（处理器自己负责压入子帧与读取答复）。
	var status: int = handler.step()
	if handler.error_code != &"":
		return StepResultScript.make_error(handler.error_code, handler.error_message)
	if status == 2:
		# StepStatus.ERROR
		return StepResultScript.make_error(&"EFFECT_STEP_ERROR", "牌效处理器返回错误")
	if handler.done:
		local["effect_result"] = handler.result.duplicate(true)
		local["effect_finished"] = true
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	# 尚未完成：原地继续（子帧仍在栈内时会在下一轮被先结算）。
	return StepResultScript.make_ok()


func _step_effect_return() -> RefCounted:
	var frame: RefCounted = host.stack.find(int(local.get("effect_frame_id", -1)))
	if frame != null and not frame.done:
		return StepResultScript.make_ok()
	var handler := current_handler()
	if handler != null:
		local["effect_result"] = handler.result.duplicate(true)
	local["effect_finished"] = true
	step_cursor = STEP_TARGET_ADVANCE
	return StepResultScript.make_ok()


## 构造处理器上下文（含逐目标作用域与辅助参数）。
func _effect_context() -> Dictionary:
	var context := {
		"source_seat_id": source_seat_id,
		"target_seat_id": int(local.get("current_target_seat_id", -1)),
		"card_id": trick_card_id(),
		"scope_id": int(local.get("current_scope_id", -1)),
		"frame_id": frame_id,
		"definition_id": String(local.get("definition_id", "")),
		"mingbai": bool(local.get("mingbai", false)),
		"unrespondable": bool(local.get("unrespondable", false)),
	}
	if local.has("forced_slash_target_seat_id"):
		context["forced_slash_target_seat_id"] = int(local["forced_slash_target_seat_id"])
	if local.has("damage_attribute"):
		context["attribute"] = int(local["damage_attribute"])
	return context


## 取得当前目标的处理器实例。
## 每个目标使用**独立**的处理器实例（避免把上一个目标的答复、子帧引用带进下一个目标，
## B 14.1：子结果只返回对应父作用域）；但在**同一目标**内必须复用同一实例并保留其推进状态
## （交互式处理器把子帧引用与局部结果保存在自身），否则会重复压入新的询问子帧。
func _ensure_handler() -> RefCounted:
	if local.get("handler") != null and int(local.get("handler_target_cursor", -1)) == target_cursor:
		return local["handler"]
	var instance: RefCounted = host.store.card(trick_card_id())
	if instance == null and not local.has("virtual_definition_id"):
		return null
	var definition_id: StringName = StringName(local.get("virtual_definition_id", "")) if instance == null else instance.definition_id
	var definition: RefCounted = host.catalog.definition(definition_id)
	if definition == null:
		return null
	local["definition_id"] = String(definition_id)
	local["effect_id"] = String(definition.effect_id)
	local["damage_attribute"] = int(definition.damage_attribute)
	if definition.effect_id == &"":
		return null
	var handler: RefCounted = host.effect_registry().create_handler(
		definition.effect_id, host, _effect_context()
	)
	if handler == null:
		return null
	local["handler"] = handler
	local["handler_target_cursor"] = target_cursor
	return handler


# ============================================================
# 步骤 9～10：专属池的逐目标标准选牌（F4-A / B v1.3.2 15.5）
# ============================================================

## 当前目标专属池的构建信息：{ok, pool_id}；无池时为 pool_id=0。
func current_pool_id() -> int:
	return int(local.get("harvest_pool_id", 0))


## 向当前目标发标准 CHOOSE_CARDS 请求（候选仅为本次池的剩余成员；min=max=1；can_pass=false）。
func _step_pool_choice() -> RefCounted:
	var pool_id := current_pool_id()
	if pool_id <= 0:
		step_cursor = STEP_TARGET_RESPONSE
		return StepResultScript.make_ok()
	var seat_id := int(local.get("current_target_seat_id", -1))
	var target: RefCounted = host.store.player(seat_id)
	if target == null or not target.alive:
		# 已死亡的目标不发选牌请求（B 15.5）。
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	if bool(local.get("pool_choice_published", false)):
		var pending: RefCounted = host.pending_request()
		if pending != null and int(pending.owner_frame_id) == frame_id:
			return StepResultScript.make_input(pending)
		local["pool_choice_published"] = false
	var candidates: Array = host.pool_choice_candidates(pool_id)
	if candidates.is_empty():
		# 空池：不创建无法回答的请求（T50）。
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "harvest_pool_empty_skip",
			"pool_id": pool_id,
			"card_id": trick_card_id(),
			"target_seat_id": seat_id,
		})
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = seat_id
	request.card_candidates = candidates
	request.min_count = 1
	request.max_count = 1
	request.can_pass = false
	request.context = {
		"reason": "harvest_choose",
		"pool_id": pool_id,
		"source_seat_id": int(local.get("harvest_source_seat_id", source_seat_id)),
		"target_seat_id": seat_id,
		"card_id": trick_card_id(),
		"scope_id": int(local.get("current_scope_id", -1)),
		"note": "候选仅为本次剩余亮出池；允许选择非最小 ID（B 15.5 / F4-I01）",
	}
	host.publish_request(self, request)
	local["pool_choice_published"] = true
	local["pool_choice_request_seq"] = int(request.seq)
	return StepResultScript.make_input(request)


## 消费池选牌答复：移牌（处理区 → 当前目标手牌）、剩余成员删除与标签清除原子完成。
func _step_pool_resolve() -> RefCounted:
	var pool_id := current_pool_id()
	var seat_id := int(local.get("current_target_seat_id", -1))
	var decision: Dictionary = local.get("decision", {})
	local.erase("decision")
	local["pool_choice_published"] = false
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript.make_ok()
	var card_id := int(card_ids[0])
	var move: RefCounted = host.take_pool_card(pool_id, card_id, seat_id, &"harvest_gain")
	if not move.ok:
		var pool: RefCounted = host.transient_pool(pool_id)
		return StepResultScript.make_error(
			&"HARVEST_TAKE_FAILED",
			"池取牌失败（候选与提交共用同一校验）：%s；池状态 %s" % [
				move.message,
				pool.to_line() if pool != null else "池不存在",
			]
		)
	if int(local.get("xianling_level", 1)) >= 2 and local.get("virtual_definition_id", "") == "wugufengdeng":
		host.fairy.note_bonus(host, seat_id, source_seat_id, 1)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "harvest_gained",
		"pool_id": pool_id,
		"gained_card_id": card_id,
		"card_id": trick_card_id(),
		"target_seat_id": seat_id,
		"remaining": Array(host.transient_pool(pool_id).remaining_card_ids) if host.transient_pool(pool_id) != null else [],
	})
	step_cursor = STEP_TARGET_ADVANCE
	return StepResultScript.make_ok()


# ============================================================
# 步骤 7：推进原牌目标游标（B 14.1 TARGET_ADVANCE）
# ============================================================

func _step_target_advance() -> RefCounted:
	host.set_active_scope(-1)
	var states: Array = local.get("target_states", [])
	states.append({
		"target_seat_id": int(local.get("current_target_seat_id", -1)),
		"scope_id": int(local.get("current_scope_id", -1)),
		"nullified": bool(local.get("effect_nullified", false)),
		"response_made": bool(local.get("response_made", false)),
		"effect_result": (local.get("effect_result", {}) as Dictionary).duplicate(true),
	})
	local["target_states"] = states
	target_cursor += 1
	local.erase("handler")
	local.erase("handler_target_cursor")
	local.erase("effect_frame_id")
	local.erase("nullify_frame_id")
	local.erase("nullify_frame")
	local.erase("baguazhen_asked")
	local.erase("awaiting")
	_await_choice_frame = null
	_baguazhen_judgment_frame = null
	step_cursor = STEP_TARGET_BEGIN
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	# 本帧发布的普通响应询问被规则越过（例如插入濒死结算）：作废局部答复并准备好重新发布，
	# 帧游标、目标游标与作用域都保持不变（B 第 6 章第 3 条）。
	# 询问期间游标本就停在 STEP_TARGET_RESPONSE，因此这里不改游标；下一次步进由
	# _step_target_response 重新发布同一目标、同一作用域的响应询问。
	local.erase("decision")
	local["response_published"] = false
	# F4-A：池选牌询问被越过（例如插入终局）时同样作废局部答复，准备好重新发布。
	local["pool_choice_published"] = false


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": trick_card_id(),
		"target_seat_ids": Array(target_seat_ids),
		"target_cursor": target_cursor,
		"current_target_seat_id": current_target_seat_id(),
		"current_scope_id": int(local.get("current_scope_id", -1)),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
