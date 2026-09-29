## 出牌阶段帧（PlayFrame）—— 出牌阶段的交互循环。
##
## 依据：A v1.6 2.5 第 4 条（出牌阶段：可以使用基本牌、使用锦囊牌、使用装备牌、发动主动技；
##       出牌阶段的动作可以任意顺序、任意次数进行，直到玩家宣布结束阶段）、
##       2.6（使用牌的标准流程）、2.13 第 3 问（杀每回合默认 1 张）、
##       B v1.0 第 6 章（需要玩家选择时保存 ChoiceRequest 并返回 NEED_INPUT）。
##
## 步骤：
##   step 0：出牌阶段开始
##   step 1：生成合法动作候选并发布 CHOOSE_ACTION 请求
##   step 2：消费答复（使用某张牌 → 压入牌使用帧；或结束出牌阶段）
##   完成后回到回合帧的下一阶段
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const CardUseFrameScript = preload("res://src/rules/settlement/card_use_frame.gd")

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.PHASE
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


func kind_token() -> String:
	return F2Enums.frame_kind_token(F2Enums.FrameKind.PHASE)


func step_name() -> String:
	match step_cursor:
		0:
			return "PLAY_START"
		1:
			return "PLAY_ASK_ACTION"
		2:
			return "PLAY_RESOLVE_ACTION"
		3:
			return "PLAY_END"
		_:
			return "PLAY_DONE"


## 出牌阶段所属席位。
func play_seat_id() -> int:
	return int(local.get("seat_id", host.state.turn.turn_seat_id))


func step() -> RefCounted:
	match step_cursor:
		0:
			host.log_event(EventJournalScript.EVENT_PHASE_STARTED, {
				"seat_id": play_seat_id(),
				"phase_index": int(local.get("phase_index", F2Enums.Phase.PLAY)),
				"phase": F2Enums.Phase.PLAY,
			})
			step_cursor = 1
			return StepResultScript.make_ok()
		1:
			return _step_ask_action()
		2:
			# 由 _apply_decision 决定后续游标：使用牌回到「重新询问」，结束出牌阶段进入收尾。
			return _apply_decision()
		3:
			host.log_event(EventJournalScript.EVENT_PHASE_ENDED, {
				"seat_id": play_seat_id(),
				"phase_index": int(local.get("phase_index", F2Enums.Phase.PLAY)),
				"phase": F2Enums.Phase.PLAY,
			})
			done = true
			result_code = &"play_finished"
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 生成并发布 CHOOSE_ACTION 请求（候选每次重新生成，因为使用杀会改变次数限制）。
func _step_ask_action() -> RefCounted:
	var seat_id := play_seat_id()
	var player: RefCounted = host.store.player(seat_id)
	if player == null or not player.alive:
		step_cursor = 3
		return StepResultScript.make_ok()
	var actions: Array = host.action_validator().play_phase_actions(seat_id)
	var request: RefCounted = host.stack.top()
	var choice: RefCounted = host.make_choice_for_frame(request)
	choice.kind = F2Enums.ChoiceKind.CHOOSE_ACTION
	choice.seat_id = seat_id
	choice.actions = actions
	choice.card_candidates = _card_candidates_of(actions)
	choice.target_candidates = _target_candidates_of(actions)
	choice.min_targets = 0
	choice.max_targets = 1
	choice.can_pass = true
	choice.context = {
		"phase": "PLAY",
		"slash_used_this_turn": host.slash_used_this_turn(),
		"slash_limit": 1,
	}
	host.publish_request(self, choice)
	local["reask_required"] = false
	step_cursor = 2
	return StepResultScript.make_input(choice)


## 消费 CHOOSE_ACTION 答复；返回本步骤结果，并由本方法设置后续游标。
func _apply_decision() -> RefCounted:
	# 询问可能已被插入结算越过（见 on_request_overtaken）：重新发布候选，游标保持在「消费答复」。
	if needs_reask():
		return _step_ask_action()
	var decision: Dictionary = local.get("decision", {})
	var action_name := str(decision.get("action_kind", ""))
	if action_name == "" and bool(decision.get("pass", false)):
		action_name = "pass"
	if action_name == "pass":
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": play_seat_id(),
			"action": "end_play_phase",
		})
		step_cursor = 3
		return StepResultScript.make_ok()
	var card_id := int(decision.get("card_id", -1))
	var targets: Array = decision.get("targets", [])
	var card_frame: RefCounted = CardUseFrameScript.new()
	card_frame.source_seat_id = play_seat_id()
	card_frame.local["card_id"] = card_id
	card_frame.local["targets"] = Array(targets)
	host.push_frame(card_frame)
	host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
		"frame_id": card_frame.frame_id,
		"frame_kind": card_frame.kind_token(),
		"card_id": card_id,
		"targets": Array(targets),
		"depth_after": host.stack.resolution_depth(),
	})
	# 使用牌后回到「重新生成候选」：候选每次重新生成（使用杀会改变次数限制）。
	step_cursor = 1
	return StepResultScript.make_ok()


## 接收答复（由内核调用）。
func handle_decision(decision: Dictionary) -> RefCounted:
	local["decision"] = decision.duplicate(true)
	return StepResultScript.make_ok()


## 出牌询问被结算越过（例如回合内插入的濒死结算）：标记需要重新发布候选，
## 由「消费答复」步骤在不改变游标的前提下重新询问（保持父帧步骤与游标不变，B 第 6 章第 3 条）。
func on_request_overtaken() -> void:
	local.erase("decision")
	local["reask_required"] = true


## 是否应重新发布当前询问（越过标记未消费）。
func needs_reask() -> bool:
	return bool(local.get("reask_required", false))


func _card_candidates_of(actions: Array) -> Array:
	var result: Array = []
	for action in actions:
		if str(action.get("name", "")) == "use_card":
			var card_id := int(action.get("card_id", -1))
			if card_id >= 0 and not result.has(card_id):
				result.append(card_id)
	result.sort()
	return result


func _target_candidates_of(actions: Array) -> Array:
	var result: Array = []
	for action in actions:
		if str(action.get("name", "")) != "use_card":
			continue
		var targets: Variant = action.get("targets", [])
		if targets is Array:
			for target in targets:
				if not result.has(int(target)):
					result.append(int(target))
	result.sort()
	return result


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"seat_id": play_seat_id(),
		"target_seat_ids": Array(target_seat_ids),
		"slash_used_this_turn": host.slash_used_this_turn(),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
