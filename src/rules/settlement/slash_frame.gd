## 杀结算帧（SlashFrame）—— 目标响应「闪」或受到伤害。
##
## 依据：A v1.6 3.2（杀：对攻击范围内一名角色使用；目标需打出一张闪，否则受到 1 点普通伤害；
##       伤害来源为使用者）、2.6（响应窗口与优先权：需要打出某张牌的场合，由被指定的角色响应；
##       闪只能在被杀指定时打出）、2.8（伤害流程与伤害属性）。
##
## 每个目标依次结算：先询问目标是否打出闪，再按结果分支。
## 步骤采用「按目标循环」的固定游标：跨目标推进时 target_cursor +1，子帧完成后回到本帧继续。
##
## 本批未实现：青龙偃月刀 / 贯石斧等「杀被闪抵消后」的插入处理（AFTER_SLASH_DODGED 属 F3 装备效果）、
## 防具与铁索传导；这些机制在 F3 实施前不得以默认行为代替。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_START := 0
const STEP_TARGET := 1
const STEP_RESOLVE_RESPONSE := 2
const STEP_NEXT_TARGET := 3
const STEP_DONE := 4

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.SLASH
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
	if processing_card_ids.is_empty():
		processing_card_ids = [int(local.get("card_id", -1))]


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_START:
			return "SLASH_START"
		STEP_TARGET:
			return "SLASH_ASK_DODGE"
		STEP_RESOLVE_RESPONSE:
			return "SLASH_RESOLVE_DODGE"
		STEP_NEXT_TARGET:
			return "SLASH_NEXT_TARGET"
		_:
			return "SLASH_DONE"


func slash_card_id() -> int:
	return int(local.get("card_id", -1))


## 当前结算的目标席位；越界返回 -1。
func current_target_seat_id() -> int:
	if target_cursor < 0 or target_cursor >= target_seat_ids.size():
		return -1
	return int(target_seat_ids[target_cursor])


func step() -> RefCounted:
	match step_cursor:
		STEP_START:
			return _step_start()
		STEP_TARGET:
			return _step_ask_dodge()
		STEP_RESOLVE_RESPONSE:
			return _step_resolve()
		STEP_NEXT_TARGET:
			target_cursor += 1
			step_cursor = STEP_TARGET
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 起始：记录杀伤属性（普通 / 火 / 雷；属性传导属 F3）。
func _step_start() -> RefCounted:
	var instance: RefCounted = host.store.card(slash_card_id())
	local["damage_attribute"] = CardEnums.DamageAttribute.NORMAL
	if instance != null:
		local["damage_attribute"] = int(host.catalog.definition(instance.definition_id).damage_attribute)
	host.log_event(EventJournalScript.EVENT_SLASH_STARTED, {
		"card_id": slash_card_id(),
		"source_seat_id": source_seat_id,
		"targets": Array(target_seat_ids),
		"damage_attribute": int(local["damage_attribute"]),
	})
	step_cursor = STEP_TARGET
	return StepResultScript.make_ok()


## 询问当前目标是否打出闪（需要打出闪的响应窗口；A 2.6）。
func _step_ask_dodge() -> RefCounted:
	var target_seat_id := current_target_seat_id()
	if target_seat_id < 0:
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	var target: RefCounted = host.store.player(target_seat_id)
	if target == null or not target.alive:
		# 已阵亡角色不再参与任何结算（A 2.9）。
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var candidates: Array = host.action_validator().response_card_candidates(target_seat_id, &"shan")
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = target_seat_id
	request.card_candidates = candidates
	request.min_count = 1
	request.max_count = 1
	request.can_pass = true
	request.context = {
		"need": "shan",
		"reason": "slash_target_response",
		"source_seat_id": source_seat_id,
		"card_id": slash_card_id(),
	}
	host.publish_request(self, request)
	step_cursor = STEP_RESOLVE_RESPONSE
	return StepResultScript.make_input(request)


## 按答复分支：打出闪 → 抵消该杀；放弃 → 受到 1 点伤害（A 3.2）。
func _step_resolve() -> RefCounted:
	var target_seat_id := current_target_seat_id()
	var decision: Dictionary = local.get("decision", {})
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		host.log_event(EventJournalScript.EVENT_SLASH_DECLINED, {
			"seat_id": target_seat_id,
			"source_seat_id": source_seat_id,
			"card_id": slash_card_id(),
		})
		host.start_damage(
			source_seat_id, target_seat_id, 1,
			int(local.get("damage_attribute", CardEnums.DamageAttribute.NORMAL)),
			&"slash", slash_card_id()
		)
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": host.stack.top().frame_id,
			"frame_kind": host.stack.top().kind_token(),
			"card_id": slash_card_id(),
			"targets": [target_seat_id],
			"depth_after": host.stack.resolution_depth(),
		})
		step_cursor = STEP_NEXT_TARGET
		return StepResultScript.make_ok()
	var dodge_card_id := int(card_ids[0])
	var target: RefCounted = host.store.player(target_seat_id)
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		target.hand_zone_id, host.zone_processing(), [dodge_card_id], &"card_play",
		{"seat_id": target_seat_id, "frame_id": frame_id, "need": "shan"}
	))
	if not move.ok:
		# 打出的牌不在手牌区：按未响应处理（不改变任何已提交状态）。
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": target_seat_id,
			"reason": move.message,
			"error_code": String(move.error_code),
		})
		step_cursor = STEP_RESOLVE_RESPONSE
		return StepResultScript.make_input(host.make_choice_for_frame(self))
	local["dodged_seat_ids"] = _append_unique(local.get("dodged_seat_ids", []), target_seat_id)
	host.log_event(EventJournalScript.EVENT_CARD_RESPONDED, {
		"seat_id": target_seat_id,
		"card_id": dodge_card_id,
		"definition_id": "shan",
		"need": "shan",
		"against_card_id": slash_card_id(),
		"source_seat_id": source_seat_id,
	})
	var discard_move: RefCounted = host.zones.move_cards(host.make_move_request(
		host.zone_processing(), host.zone_discard_pile(), [dodge_card_id], &"card_played_finished",
		{"seat_id": target_seat_id, "frame_id": frame_id}
	))
	if not discard_move.ok:
		return StepResultScript.make_error(discard_move.error_code, discard_move.message)
	host.log_event(EventJournalScript.EVENT_SLASH_DODGED, {
		"seat_id": target_seat_id,
		"source_seat_id": source_seat_id,
		"card_id": slash_card_id(),
		"dodge_card_id": dodge_card_id,
	})
	step_cursor = STEP_NEXT_TARGET
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	local["decision"] = decision.duplicate(true)
	return StepResultScript.make_ok()


func _append_unique(values: Array, value: int) -> Array:
	var result: Array = []
	result.assign(values)
	if not result.has(value):
		result.append(value)
	return result


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": slash_card_id(),
		"target_seat_ids": Array(target_seat_ids),
		"target_cursor": target_cursor,
		"current_target_seat_id": current_target_seat_id(),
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
