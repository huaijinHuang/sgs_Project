## 濒死救援帧（DyingFrame）—— A v1.6 2.9 的濒死流程。
##
## 依据：A v1.6 2.9：
##       1 某角色体力值不大于 0，进入濒死状态，立即暂停当前结算；
##       2 从当前回合角色开始，按逆时针顺序依次询问每位角色：是否可以对该濒死角色使用桃
##         （任何角色均可使用，回复 1 点体力）；濒死角色本人可使用桃或酒自救；
##       3 每当有一次回复，重新检查体力值是否大于 0：是则立即脱离濒死状态，继续被暂停的结算；
##         否则继续询问同一救援者，允许其继续使用合法救援牌。只有该救援者放弃或已无法继续
##         合法救援时，才询问下一位角色；
##       4 完成对所有角色的询问后，若体力值仍不大于 0，该角色阵亡。
##       2.13 第 39 问：负体力时同一救援者能连续使用多张桃。
##       示例：体力为 -2 的角色需要累计回复 3 点才能脱离濒死。
##
## 步骤：
##   step 0：进入濒死（状态标记 + 事件）
##   step 1：确定当前询问的救援者（游标）；询问名单走完后转入 step 6
##   step 2：发布救援询问（CHOOSE_CARDS，候选为手牌中的桃）
##   step 3：消费答复（放弃 → 推进到下一救援者；使用桃 → 回复 1 点并回到同一救援者）
##   step 4：回复后重新检查：体力 > 0 立即脱离濒死
##   step 5：未脱离则继续询问同一救援者（游标不变）
##   step 6：无人救回 → 压入死亡结算帧
##   step 7：完成
##
## 本批未实现：酒（A 2.11 / 3.2，用于濒死角色自救）属 F3 全量牌效；
## 救援过程中的技能插入由通用结算栈自动支持（T1 陷阱：濒死中再次濒死时新帧先完整结算）。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_START := 0
const STEP_SELECT_RESCUER := 1
const STEP_ASK := 2
const STEP_RESOLVE := 3
const STEP_RECHECK := 4
const STEP_SAME_RESCUER := 5
const STEP_DEATH := 6
const STEP_DONE := 7

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.DYING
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


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_START:
			return "DYING_START"
		STEP_SELECT_RESCUER:
			return "DYING_SELECT_RESCUER"
		STEP_ASK:
			return "DYING_ASK_RESCUER"
		STEP_RESOLVE:
			return "DYING_RESOLVE_RESCUE"
		STEP_RECHECK:
			return "DYING_RECHECK"
		STEP_SAME_RESCUER:
			return "DYING_SAME_RESCUER"
		STEP_DEATH:
			return "DYING_DEATH"
		_:
			return "DYING_DONE"


## 濒死角色席位。
func dying_seat_id() -> int:
	if target_seat_ids.is_empty():
		return -1
	return int(target_seat_ids[0])


## 当前询问的救援者席位；未选定为 -1。
func current_rescuer_seat_id() -> int:
	return int(local.get("rescuer_seat_id", -1))


## 询问顺序游标（在 local["rescuer_order"] 中的下标）。
func rescuer_cursor() -> int:
	return int(local.get("rescuer_cursor", 0))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_START:
			return _step_start()
		STEP_SELECT_RESCUER:
			return _step_select_rescuer()
		STEP_ASK:
			return _step_ask()
		STEP_RESOLVE:
			return _step_resolve()
		STEP_RECHECK:
			return _step_recheck()
		STEP_SAME_RESCUER:
			step_cursor = STEP_ASK
			return StepResultScript.make_ok()
		STEP_DEATH:
			return _step_death()
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：进入濒死。
func _step_start() -> RefCounted:
	var target: RefCounted = host.store.player(dying_seat_id())
	if target == null:
		return StepResultScript.make_error(&"NO_TARGET", "濒死角色席位不存在")
	if target.health > 0:
		# 已不满足濒死条件（例如回复发生在进入本帧之前）：直接结束。
		target.dying = false
		target.set_flag(F2Enums.StateFlag.DYING, false)
		_clear_jimie()
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	target.dying = true
	target.set_flag(F2Enums.StateFlag.DYING, true)
	# 询问顺序：从当前回合角色开始按逆时针顺序依次询问每位角色（A 2.9 第 2 条）。
	var start_seat_id: int = int(host.state.turn.turn_seat_id)
	if start_seat_id < 0:
		start_seat_id = dying_seat_id()
	local["rescuer_order"] = host.seat_ring_counter_clockwise(start_seat_id)
	local["rescuer_cursor"] = 0
	local["rescuer_seat_id"] = -1
	local["rescue_events"] = []
	local["asked_seats"] = []
	host.log_event(EventJournalScript.EVENT_DYING_STARTED, {
		"seat_id": dying_seat_id(),
		"health": target.health,
		"source_seat_id": source_seat_id,
		"rescuer_order": Array(local["rescuer_order"]),
		"turn_seat_id": start_seat_id,
	})
	step_cursor = STEP_SELECT_RESCUER
	if host.fairy.has_skill(host, dying_seat_id(), "chunqiu") and int(target.hero_runtime.fortune) > 0: host.honglian.push(host, "chunqiu", dying_seat_id())
	if host.fairy.has_skill(host, dying_seat_id(), "jimo"):
		host.wushuai.push(host, "jimo", dying_seat_id(), {"killer": source_seat_id})
	return StepResultScript.make_ok()


## step 1：确定当前救援者（游标）。
func _step_select_rescuer() -> RefCounted:
	if not host.store.player(dying_seat_id()).alive:
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	if _dying_health() > 0: return _step_recheck()
	var order: Array = local.get("rescuer_order", [])
	var cursor: int = rescuer_cursor()
	if cursor >= order.size():
		step_cursor = STEP_DEATH
		return StepResultScript.make_ok()
	var seat_id := int(order[cursor])
	var player: RefCounted = host.store.player(seat_id)
	if player == null or not player.alive:
		# 已阵亡角色不再参与任何结算（A 2.9）。
		local["rescuer_cursor"] = cursor + 1
		return StepResultScript.make_ok()
	local["rescuer_seat_id"] = seat_id
	step_cursor = STEP_ASK
	return StepResultScript.make_ok()


## step 2：发布救援询问。
func _step_ask() -> RefCounted:
	var rescuer_seat_id := current_rescuer_seat_id()
	var players_label: String = ""
	var rescuer: RefCounted = host.store.player(rescuer_seat_id)
	if rescuer != null:
		players_label = String(rescuer.label)
	var candidates: Array = host.action_validator().rescue_card_candidates(
		rescuer_seat_id, dying_seat_id()
	)
	host.log_event(EventJournalScript.EVENT_DYING_ASK, {
		"seat_id": rescuer_seat_id,
		"label": players_label,
		"dying_seat_id": dying_seat_id(),
		"dying_health": host.store.player(dying_seat_id()).health if host.store.player(dying_seat_id()) != null else 0,
		"candidate_count": candidates.size(),
	})
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = rescuer_seat_id
	request.card_candidates = candidates
	request.min_count = 1
	request.max_count = 1
	request.can_pass = true
	request.context = {
		"need": "tao",
		"reason": "rescue_dying",
		"dying_seat_id": dying_seat_id(),
		"rescuer_seat_id": rescuer_seat_id,
	}
	host.publish_request(self, request)
	local["current_ask_seq"] = int(request.seq)
	local["asked_request_seq"] = int(request.seq)
	local["reask_required"] = false
	_note_asked(rescuer_seat_id)
	step_cursor = STEP_RESOLVE
	return StepResultScript.make_input(request)


## step 3：消费答复。
func _step_resolve() -> RefCounted:
	# 询问可能已被插入结算越过：越过时标记 reask_required，本步骤在不改变游标的前提下
	# 重新发布询问（保持父帧步骤与游标不变，B 第 6 章第 3 条）。
	# 若把越过的空答复当成「放弃救援」，会错误推进询问游标，甚至漏问救援者。
	if needs_reask():
		return _step_ask()
	# 陈旧答复防御：答复所属的询问序号与当前询问不一致时，重新询问。
	var decision: Dictionary = local.get("decision", {})
	var decision_seq: int = int(local.get("decision_request_seq", -1))
	var asked_seq: int = int(local.get("asked_request_seq", -2))
	if decision_seq >= 0 and decision_seq != asked_seq:
		return _step_ask()
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		var declined_by_self := current_rescuer_seat_id() == dying_seat_id()
		# 空选择：放弃救援，或已无法继续合法救援（A 2.9 第 3 条）。
		# 推进询问游标，询问下一位角色。
		host.log_event(EventJournalScript.EVENT_RESCUE_DECLINED, {
			"seat_id": current_rescuer_seat_id(),
			"dying_seat_id": dying_seat_id(),
			"dying_health": _dying_health(),
		})
		local["rescuer_cursor"] = rescuer_cursor() + 1
		local["rescuer_seat_id"] = -1
		step_cursor = STEP_SELECT_RESCUER
		if declined_by_self and not local.get("sanqi_rescue_asked", false):
			local["sanqi_rescue_asked"] = true
			if host.longgong.sanqi_available(host, dying_seat_id()): host.longgong.push(host, "sanqi_rescue", dying_seat_id())
		return StepResultScript.make_ok()
	var card_id := int(card_ids[0])
	var rescuer: RefCounted = host.store.player(host.wuyong.provider(host, current_rescuer_seat_id(), card_id))
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		rescuer.hand_zone_id, host.zone_processing(), [card_id], &"rescue_card",
		{
			"seat_id": current_rescuer_seat_id(),
			"frame_id": frame_id,
			"dying_seat_id": dying_seat_id(),
		}
	))
	if not move.ok:
		# 牌已不在手牌区：按未响应处理（不改变任何已提交状态）。
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": current_rescuer_seat_id(),
			"reason": move.message,
			"error_code": String(move.error_code),
		})
		step_cursor = STEP_ASK
		return StepResultScript.make_input(host.make_choice_for_frame(self))
	var instance: RefCounted = host.store.card(card_id)
	host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, {
		"seat_id": current_rescuer_seat_id(),
		"card_id": card_id,
		"definition_id": String(instance.definition_id) if instance != null else "",
		"need": "tao",
		"dying_seat_id": dying_seat_id(),
	})
	var before := _dying_health()
	var prevented: bool = host.fairy.prevent(host, dying_seat_id(), current_rescuer_seat_id(), "card", "rescue_tao")
	# 龙人寂灭只防止「桃」的回复；酒的自救仍然生效。
	var jimie_blocks_tao: bool = bool(host.store.player(dying_seat_id()).hero_runtime.get("longren_jimie", false)) \
		and instance != null and instance.definition_id == &"tao"
	prevented = prevented or jimie_blocks_tao
	prevented = prevented or host.wushuai.marked(host, current_rescuer_seat_id(), card_id)
	var restored: int = 0 if prevented else host.heal(dying_seat_id(), 1)
	var events: Array = local.get("rescue_events", [])
	events.append({
		"rescuer_seat_id": current_rescuer_seat_id(),
		"card_id": card_id,
		"health_before": before,
		"health_after": _dying_health(),
	})
	local["rescue_events"] = events
	host.log_event(EventJournalScript.EVENT_HEALTH_RECOVERED, {
		"seat_id": dying_seat_id(),
		"source_seat_id": current_rescuer_seat_id(),
		"card_id": card_id,
		"before": before,
		"after": _dying_health(),
		"amount": restored,
		"cause": "rescue_tao",
	})
	var discard: RefCounted = host.zones.move_cards(host.make_move_request(
		host.zone_processing(), host.zone_discard_pile(), [card_id], &"rescue_card_finished",
		{"seat_id": current_rescuer_seat_id(), "frame_id": frame_id}
	))
	if not discard.ok:
		return StepResultScript.make_error(discard.error_code, discard.message)
	step_cursor = STEP_RECHECK
	return StepResultScript.make_ok()


## step 4：回复后重新检查是否脱离濒死（A 2.9 第 3 条）。
func _step_recheck() -> RefCounted:
	if _dying_health() > 0:
		var target: RefCounted = host.store.player(dying_seat_id())
		if target == null:
			return StepResultScript.make_error(&"NO_TARGET", "濒死角色席位不存在")
		target.dying = false
		target.set_flag(F2Enums.StateFlag.DYING, false)
		# 龙人寂灭引发的这次濒死已结束，防止桃的标记随之解除（酒自救成功时不会永续免疫桃）。
		_clear_jimie()
		host.log_event(EventJournalScript.EVENT_DYING_RESCUED, {
			"seat_id": dying_seat_id(),
			"health": target.health,
			"rescue_events": Array(local.get("rescue_events", [])),
		})
		result_code = &"rescued"
		step_cursor = STEP_DONE
		done = true
		return StepResultScript.make_ok()
	# 未脱离：继续询问同一救援者（A 2.9 第 3 条）。
	step_cursor = STEP_SAME_RESCUER
	return StepResultScript.make_ok()

## step 6：询问名单走完仍未救回 → 阵亡（A 2.9 第 4 条）。
## 判死前必须确认名单内每一位存活角色都已经就当前体力被询问过：
## 插入结算可能让本帧的询问被越过，若不重新询问就判死，会漏掉尚未被询问的救援者。
func _step_death() -> RefCounted:
	if _dying_health() > 0:
		var recovered: RefCounted = host.store.player(dying_seat_id())
		if recovered != null:
			recovered.dying = false
			recovered.set_flag(F2Enums.StateFlag.DYING, false)
		_clear_jimie()
		result_code = &"rescued"
		step_cursor = STEP_DONE
		done = true
		return StepResultScript.make_ok()
	var order: Array = local.get("rescuer_order", [])
	for seat_id in order:
		var player: RefCounted = host.store.player(int(seat_id))
		if player == null or not player.alive:
			continue
		if not _has_asked(int(seat_id)):
			# 还有存活角色未被询问：回到「选择救援者」继续询问，不判死。
			local["rescuer_cursor"] = 0
			step_cursor = STEP_SELECT_RESCUER
			return StepResultScript.make_ok()
	host.log_event(EventJournalScript.EVENT_DYING_FAILED, {
		"seat_id": dying_seat_id(),
		"health": _dying_health(),
		"rescue_events": Array(local.get("rescue_events", [])),
	})
	result_code = &"died"
	_clear_jimie()
	host.start_death(dying_seat_id(), source_seat_id, &"dying")
	if host.stack.top() != null and host.stack.top().kind_token() == "DEATH":
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": host.stack.top().frame_id,
			"frame_kind": host.stack.top().kind_token(),
			"targets": [dying_seat_id()],
			"depth_after": host.stack.resolution_depth(),
		})
	step_cursor = STEP_DONE
	done = true
	return StepResultScript.make_ok()


func _dying_health() -> int:
	var target: RefCounted = host.store.player(dying_seat_id())
	if target == null:
		return 0
	return target.health


## 清除「龙人寂灭」的防止桃标记（龙人寂灭只防止其引发的这次濒死中的桃，酒自救不受限制）。
func _clear_jimie() -> void:
	var target: RefCounted = host.store.player(dying_seat_id())
	if target == null:
		return
	target.hero_runtime.erase("longren_jimie")


## 救援询问被规则越过（例如本帧等待救援答复时又插入了新的伤害结算）：
## 标记「需要重新询问」，由「消费答复」步骤在保持游标不变的前提下重新发布询问。
## 关键点：本帧的步骤游标在插入结算期间保持不变（B 第 6 章第 3 条），
## 若在此处改写 step_cursor，父帧的游标就不再是插入前的位置。
func on_request_overtaken() -> void:
	local.erase("decision")
	local["reask_required"] = true


## 是否应重新发布当前询问（越过标记未消费）。
func needs_reask() -> bool:
	return bool(local.get("reask_required", false))


## 进入某位救援者的询问：记录本轮已询问的席位（用于防止跳过未询问者直接判死）。
func _note_asked(seat_id: int) -> void:
	var asked: Array = local.get("asked_seats", [])
	if not asked.has(seat_id):
		asked.append(seat_id)
		local["asked_seats"] = asked


## 是否已询问过该席位（本轮）。
func _has_asked(seat_id: int) -> bool:
	return (local.get("asked_seats", []) as Array).has(seat_id)


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# 只接受「当前这一轮询问」的答复：插入结算越过旧询问后重新询问时，
	# 属于旧询问的答复必须丢弃，否则会被当成「放弃救援」而错误推进游标。
	var incoming_seq: int = int(decision.get("request_seq", -1))
	var current_seq: int = int(local.get("current_ask_seq", -2))
	if incoming_seq != current_seq:
		return StepResultScript.make_ok()
	local["decision"] = decision.duplicate(true)
	local["decision_request_seq"] = incoming_seq
	return StepResultScript.make_ok()


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"dying_seat_id": dying_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"rescuer_seat_id": current_rescuer_seat_id(),
		"rescuer_cursor": rescuer_cursor(),
		"rescuer_order": Array(local.get("rescuer_order", [])),
		"rescue_events": Array(local.get("rescue_events", [])),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
