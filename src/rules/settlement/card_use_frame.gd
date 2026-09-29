## 牌使用帧（CardUseFrame）—— 使用牌的标准流程。
##
## 依据：A v1.6 2.6「使用牌的标准流程」六步：
##       1 声明 → 2 指定目标 → 3 合法性校验 → 4 响应窗口（锦囊的无懈窗口属 F3）→
##       5 结算（按目标顺序依次结算）→ 6 收尾（牌从处理区进入弃牌堆，触发使用结算结束后类技能）；
##       2.4（使用或打出的牌从原区域移入处理区，结算完成后按其效果移入目标区域；
##       没有另行保留或转移效果的牌进入弃牌堆）。
##
## 步骤：
##   step 0：声明与逐项合法性校验（失败即拒绝，不留任何状态修改）
##   step 1：手牌 → 处理区（原子提交）
##   step 2：记录使用次数等使用代价（杀：本回合次数 +1）
##   然后为目标压入效果结算帧（杀：SlashFrame；桃：HealFrame 语义在本帧内完成）
##   最后一步：结算收尾，处理区 → 弃牌堆
##
## 本批只实现「杀 / 闪 / 桃」的效果；其他牌的效果属 F3，validate_use 会明确拒绝。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const SlashFrameScript = preload("res://src/rules/settlement/slash_frame.gd")

## 步骤编号（可读常量，与 step_cursor 对应）。
const STEP_DECLARE := 0
const STEP_TO_PROCESSING := 1
const STEP_PAY_COST := 2
const STEP_EFFECT := 3
const STEP_FINISH := 4
const STEP_DONE := 5

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.CARD_USE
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
	target_seat_ids.assign(local.get("targets", []))


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_DECLARE:
			return "USE_DECLARE"
		STEP_TO_PROCESSING:
			return "USE_TO_PROCESSING"
		STEP_PAY_COST:
			return "USE_PAY_COST"
		STEP_EFFECT:
			return "USE_EFFECT"
		STEP_FINISH:
			return "USE_FINISH"
		_:
			return "USE_DONE"


func used_card_id() -> int:
	return int(local.get("card_id", -1))


func step() -> RefCounted:
	match step_cursor:
		STEP_DECLARE:
			return _step_declare()
		STEP_TO_PROCESSING:
			return _step_to_processing()
		STEP_PAY_COST:
			return _step_pay_cost()
		STEP_EFFECT:
			return _step_effect()
		STEP_FINISH:
			return _step_finish()
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：声明与合法性校验（A 2.6 第 1、3 步）。
func _step_declare() -> RefCounted:
	var card_id := used_card_id()
	if card_id < 0:
		return StepResultScript.make_error(&"CARD_NOT_FOUND", "使用牌帧缺少实体牌 ID")
	var problem: String = host.action_validator().validate_use(
		source_seat_id, card_id, target_seat_ids
	)
	if problem != "":
		return StepResultScript.make_error(&"ILLEGAL_USE", problem)
	var instance: RefCounted = host.store.card(card_id)
	host.log_event(EventJournalScript.EVENT_CARD_USED, {
		"seat_id": source_seat_id,
		"card_id": card_id,
		"definition_id": String(instance.definition_id),
		"card_class": CardEnums.card_class_label(host.catalog.card_class_of(instance.definition_id)),
		"targets": Array(target_seat_ids),
		"frame_step": "declared",
	})
	step_cursor = STEP_TO_PROCESSING
	return StepResultScript.make_ok()


## step 1：手牌 → 处理区（原子提交；A 2.4）。
func _step_to_processing() -> RefCounted:
	var card_id := used_card_id()
	var player: RefCounted = host.store.player(source_seat_id)
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		player.hand_zone_id, host.zone_processing(), [card_id], &"card_use",
		{"seat_id": source_seat_id, "frame_id": frame_id}
	))
	if not move.ok:
		return StepResultScript.make_error(move.error_code, move.message)
	processing_card_ids = [card_id]
	step_cursor = STEP_PAY_COST
	return StepResultScript.make_ok()


## step 2：使用代价（杀的每回合次数限制；其余牌本批无代价）。
func _step_pay_cost() -> RefCounted:
	var instance: RefCounted = host.store.card(used_card_id())
	if instance != null and host.action_validator().is_slash_definition(instance.definition_id):
		host.note_slash_used()
	step_cursor = STEP_EFFECT
	return StepResultScript.make_ok()


## step 3：为目标压入效果结算帧（A 2.6 第 5 步：按目标顺序依次结算）。
func _step_effect() -> RefCounted:
	var instance: RefCounted = host.store.card(used_card_id())
	if instance == null:
		return StepResultScript.make_error(&"CARD_NOT_FOUND", "处理区中的实体牌不存在")
	if host.action_validator().is_slash_definition(instance.definition_id):
		var slash_frame: RefCounted = SlashFrameScript.new()
		slash_frame.source_seat_id = source_seat_id
		slash_frame.target_seat_ids = Array(target_seat_ids)
		slash_frame.processing_card_ids = [used_card_id()]
		slash_frame.local["card_id"] = used_card_id()
		host.push_frame(slash_frame)
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": slash_frame.frame_id,
			"frame_kind": slash_frame.kind_token(),
			"card_id": used_card_id(),
			"targets": Array(target_seat_ids),
			"depth_after": host.stack.resolution_depth(),
		})
		step_cursor = STEP_FINISH
		return StepResultScript.make_ok()
	if host.action_validator().is_heal_definition(instance.definition_id):
		_apply_heal(instance)
		step_cursor = STEP_FINISH
		return StepResultScript.make_ok()
	return StepResultScript.make_error(
		&"EFFECT_NOT_IMPLEMENTED",
		"牌「%s」的效果未在本批实现（属 F3 全量牌效）" % String(instance.definition_id)
	)


## 桃的效果：回复 1 点体力（A 2.8：回复体力不可超过体力上限）。
func _apply_heal(instance: RefCounted) -> void:
	for target_seat_id in target_seat_ids:
		var target: RefCounted = host.store.player(int(target_seat_id))
		if target == null or not target.alive:
			continue
		var before: int = target.health
		var restored: int = host.heal(int(target_seat_id), 1)
		host.log_event(EventJournalScript.EVENT_HEALTH_RECOVERED, {
			"seat_id": int(target_seat_id),
			"before": before,
			"after": target.health,
			"amount": restored,
			"source_seat_id": source_seat_id,
			"cause": "card_tao",
		})


## step 4：收尾（处理区 → 弃牌堆；A 2.6 第 6 步）。
func _step_finish() -> RefCounted:
	var card_id := used_card_id()
	var instance: RefCounted = host.store.card(card_id)
	if instance != null and instance.current_zone_id == host.zone_processing():
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			host.zone_processing(), host.zone_discard_pile(), [card_id], &"card_use_finished",
			{"seat_id": source_seat_id, "frame_id": frame_id}
		))
		if not move.ok:
			return StepResultScript.make_error(move.error_code, move.message)
	if instance != null:
		host.log_event(EventJournalScript.EVENT_CARD_USE_FINISHED, {
			"seat_id": source_seat_id,
			"card_id": card_id,
			"definition_id": String(instance.definition_id),
			"targets": Array(target_seat_ids),
		})
	step_cursor = STEP_DONE
	done = true
	result_code = &"card_use_finished"
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "牌使用帧不接受答复")


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": used_card_id(),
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
