## 重铸帧（RecastFrame）—— A v1.8 2.11「重铸：弃置此牌并摸一张牌，不产生任何效果结算」。
##
## 依据：A v1.8 2.11（重铸）、3.3（铁索连环亦可重铸）、B v1.2 第 9 章（效果处理器只执行
##       合法动作的效果；重铸不是「使用」，不产生锦囊无懈窗口，也不触发使用类技能）、
##       B 第 5 章（统一询问：数量上下限、可否取消）。
##
## 步骤：
##   step 0：校验重铸合法性（本人出牌阶段 + 手牌 + 牌面允许重铸）
##   step 1：弃置该牌（手牌 → 弃牌堆；不进入处理区的使用流程）
##   step 2：摸一张牌
##   step 3：完成
##
## 边界：主牌堆与弃牌堆同时为空时，摸牌不产生牌且不报错（A 3.0.2 第 4 条 / DK-06）。
##       重铸把牌置入弃牌堆后再摸牌，因此最坏情况下摸到的是刚弃置的这张牌本身——
##       这是「弃置后重洗」的正常结果，不另设特例。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_VERIFY := 0
const STEP_DISCARD := 1
const STEP_DRAW := 2
const STEP_DONE := 3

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
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


func initialize(p_host: RefCounted) -> void:
	host = p_host


func kind_token() -> String:
	return "RECAST"


func step_name() -> String:
	match step_cursor:
		STEP_VERIFY:
			return "RECAST_VERIFY"
		STEP_DISCARD:
			return "RECAST_DISCARD"
		STEP_DRAW:
			return "RECAST_DRAW"
		_:
			return "RECAST_DONE"


func recast_card_id() -> int:
	return int(local.get("card_id", -1))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_VERIFY:
			var problem: String = host.action_validator().validate_recast(
				source_seat_id, recast_card_id()
			)
			if problem != "":
				return StepResultScript.make_error(&"ILLEGAL_RECAST", problem)
			step_cursor = STEP_DISCARD
			return StepResultScript.make_ok()
		STEP_DISCARD:
			var player: RefCounted = host.store.player(source_seat_id)
			var move: RefCounted = host.zones.move_cards(host.make_move_request(
				player.hand_zone_id, host.zone_discard_pile(), [recast_card_id()],
				&"recast_discard", {"seat_id": source_seat_id, "frame_id": frame_id}
			))
			if not move.ok:
				return StepResultScript.make_error(move.error_code, move.message)
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": source_seat_id,
				"action": "recast",
				"card_id": recast_card_id(),
				"note": "重铸不产生任何效果结算（A 2.11）",
			})
			step_cursor = STEP_DRAW
			return StepResultScript.make_ok()
		STEP_DRAW:
			var draw: RefCounted = host.zones.draw_cards(source_seat_id, 1, &"recast_draw")
			local["drawn_card_ids"] = Array(draw.drawn_card_ids)
			local["empty_draw_count"] = int(draw.empty_draw_count)
			host.log_event(EventJournalScript.EVENT_CARDS_DRAWN, {
				"seat_id": source_seat_id,
				"requested": 1,
				"count": draw.drawn_card_ids.size(),
				"card_ids": Array(draw.drawn_card_ids),
				"reshuffle_count": draw.reshuffle_count,
				"empty_draw_count": draw.empty_draw_count,
				"reason": "recast_draw",
				"draw_summary": true,
			})
			step_cursor = STEP_DONE
			return StepResultScript.make_ok()
		_:
			done = true
			result_code = &"recast_finished"
			return StepResultScript.make_ok()


func handle_decision(_decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "重铸帧不接受答复")


func on_request_overtaken() -> void:
	pass


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": recast_card_id(),
		"drawn_card_ids": Array(local.get("drawn_card_ids", [])),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
