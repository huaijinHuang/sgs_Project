## 视为技帧（VisionFrame）—— 丈八蛇矛：你可将两张手牌当一张杀使用或打出（A v1.8 3.5.1）。
##
## 依据：A v1.8 3.5.1（丈八蛇矛：你可将两张手牌当一张杀使用或打出）、
##       4.4（视为技：将某张牌当作另一张牌使用或打出；引擎必须支持拦截使用与打出入口、
##       返回替代牌数据）、4.5（玩家询问必须走统一请求通道）、
##       B v1.2 第 3 章 ActionValidator（生成与校验使用、打出、发动技能等合法动作）、
##       第 9 章（效果处理器只执行合法动作的效果）。
##
## 步骤：
##   step 0：校验（装备丈八蛇矛 + 至少两张手牌 + 目标合法）
##   step 1：尚未提交材料时，发布选两张手牌的请求（CHOOSE_CARDS，min=max=2）
##   step 2：使用已确认的两张手牌作为「视为的杀」的来源，压入标准杀结算帧
##   step 3：收尾：被使用／打出的两张牌进入弃牌堆（A 2.4）
##   step 4：完成
##
## 说明：视为的杀没有实体牌（`card_id = -1`），因此不参与「黑的杀」等按实体牌花色判定的效果；
## 丈八蛇矛本身不改变攻击范围以外的属性。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_VERIFY := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_FINISH := 3
const STEP_DONE := 4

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
	return "VISION"


func step_name() -> String:
	match step_cursor:
		STEP_VERIFY:
			return "VISION_VERIFY"
		STEP_ASK:
			return "VISION_ASK_CARDS"
		STEP_RESOLVE:
			return "VISION_RESOLVE"
		STEP_FINISH:
			return "VISION_FINISH"
		_:
			return "VISION_DONE"


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# B 14.4：终局后不再产生新的游戏效果。
	if host.is_finished_session():
		done = true
		result_code = &"vision_cancelled_after_finish"
		return StepResultScript.make_ok()
	match step_cursor:
		STEP_VERIFY:
			return _step_verify()
		STEP_ASK:
			return _step_ask()
		STEP_RESOLVE:
			return _step_resolve()
		STEP_FINISH:
			return _step_finish()
		_:
			done = true
			result_code = &"vision_finished"
			return StepResultScript.make_ok()


## step 0：校验（A 3.5.1：把两张手牌当一张杀使用）。
func _step_verify() -> RefCounted:
	if host.rules_query().weapon_definition_id(source_seat_id) != &"zhangbashemao":
		return StepResultScript.make_error(
			&"VISION_NOT_AVAILABLE", "未装备丈八蛇矛，不能把两张手牌当杀使用（A 3.5.1）"
		)
	var player: RefCounted = host.store.player(source_seat_id)
	if player == null or not player.alive:
		return StepResultScript.make_error(&"NO_ACTOR", "视为技的使用者不存在或已阵亡")
	var materials: Variant = local.get("decision", {}).get("card_ids")
	var problem: String = host.action_validator().validate_vision_slash(source_seat_id, target_seat_ids, materials)
	if problem != "":
		return StepResultScript.make_error(&"ILLEGAL_VISION_SLASH", problem)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "vision_slash_declared",
		"targets": Array(target_seat_ids),
		"weapon": "zhangbashemao",
	})
	step_cursor = STEP_ASK if materials == null else STEP_RESOLVE
	return StepResultScript.make_ok()


## step 1：发布「选两张手牌」的请求。
func _step_ask() -> RefCounted:
	var candidates: Array = host.action_validator().vision_materials(source_seat_id)
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = source_seat_id
	request.card_candidates = candidates
	request.min_count = 2
	request.max_count = 2
	request.can_pass = false
	request.context = {
		"reason": "vision_slash_cards",
		"weapon": "zhangbashemao",
		"targets": Array(target_seat_ids),
		"note": "把两张手牌当一张杀使用（A 3.5.1 视为技）",
	}
	host.publish_request(self, request)
	local["ask_seq"] = int(request.seq)
	step_cursor = STEP_RESOLVE
	return StepResultScript.make_input(request)


## step 2：两张牌进入处理区，压入标准杀结算帧（该杀没有实体牌）。
func _step_resolve() -> RefCounted:
	var decision: Dictionary = local.get("decision", {})
	local.erase("decision")
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.size() != 2:
		return StepResultScript.make_error(
			&"VISION_CARDS_INVALID", "视为技必须恰好提交两张手牌，收到 %d 张" % card_ids.size()
		)
	var player: RefCounted = host.store.player(source_seat_id)
	var hand: Array = host.zones.cards_in(player.hand_zone_id)
	for value in card_ids:
		if not hand.has(int(value)):
			return StepResultScript.make_error(
				&"VISION_CARD_NOT_IN_HAND", "牌 %d 不在使用者手牌区" % int(value)
			)
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		player.hand_zone_id, host.zone_processing(), card_ids, &"vision_slash",
		{"seat_id": source_seat_id, "frame_id": frame_id, "vision": "zhangbashemao"}
	))
	if not move.ok:
		return StepResultScript.make_error(move.error_code, move.message)
	processing_card_ids = []
	for value in move.moved_card_ids:
		processing_card_ids.append(int(value))
	host.wushuai.note_slash(host, source_seat_id, -1)
	for id in card_ids:
		if host.wushuai.marked(host, source_seat_id, id):
			step_cursor = STEP_FINISH
			return StepResultScript.make_ok()
	host.log_event(EventJournalScript.EVENT_CARD_USED, {
		"seat_id": source_seat_id,
		"card_id": -1,
		"definition_id": "sha",
		"targets": Array(target_seat_ids),
		"vision_weapon": "zhangbashemao",
		"source_card_ids": card_ids,
		"frame_step": "vision_declared",
	})
	# 视为的杀：没有实体牌（card_id = -1），走标准杀与闪响应（A 3.5.1）。
	host.consume_pending_request()
	var extra := {
		"definition_id": "sha",
		"cause": "vision_slash",
		"unrespondable": host.qinbaisheng.consume_use(host, source_seat_id),
	}
	# 耀威的酒可用于视为杀，保留其他角色原有的视为技结算。
	if host.fairy.has_skill(host, source_seat_id, "yaowei"):
		var wine_boost: int = host.consume_jiu_boost(source_seat_id)
		if wine_boost > 0:
			extra["wine_boost"] = wine_boost
	host.new_slash_frame(source_seat_id, Array(target_seat_ids), -1, extra)
	step_cursor = STEP_FINISH
	host.boqing.used_slash(host, source_seat_id)
	return StepResultScript.make_ok()


## step 3：收尾——被用来视为杀的两张牌进入弃牌堆（A 2.4）。
func _step_finish() -> RefCounted:
	# 等杀结算帧完整完成后再收尾（B 第 6 章第 3 条）。
	if not host.top_frame_is(self):
		return StepResultScript.make_ok()
	if not processing_card_ids.is_empty():
		host.send_to_discard(processing_card_ids, &"vision_slash_finished", {
			"seat_id": source_seat_id,
		})
		processing_card_ids = []
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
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
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
