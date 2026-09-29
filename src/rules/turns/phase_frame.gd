## 阶段帧（PhaseFrame）—— 执行单个阶段的默认动作。
##
## 依据：A v1.6 2.5 各阶段细则：
##       准备阶段不做事，仅提供技能触发的时机；
##       判定阶段结算判定区中所有延时锦囊（延时锦囊属 F3 的全量牌效，本批不实施，
##         阶段本身照常按六阶段顺序经过并记录时机，不跳过、不伪造结算）；
##       摸牌阶段从主牌堆顶摸 2 张牌；
##       结束阶段不做事，仅提供时机。
##       跳过阶段时该阶段的开始时与结束时时机不产生（A 2.5 第 1 条）——本批未实现跳过机制。
##
## 步骤：
##   step 0：阶段开始时（PHASE_START 时机）
##   step 1：阶段默认动作
##   step 2：阶段结束时（PHASE_END 时机）
##   step 3：完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

## 摸牌阶段的默认摸牌数（A v1.6 2.5：从主牌堆摸 2 张牌）。
const DEFAULT_DRAW_COUNT := 2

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
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		0:
			return "PHASE_START"
		1:
			return "PHASE_DEFAULT_ACTION"
		2:
			return "PHASE_END"
		_:
			return "PHASE_DONE"


## 本帧负责的阶段（F2Enums.Phase）。
func phase() -> int:
	return int(local.get("phase", -1))


## 阶段所属席位（当前回合角色）。
func phase_seat_id() -> int:
	return int(host.state.turn.turn_seat_id)


func step() -> RefCounted:
	match step_cursor:
		0:
			host.log_event(EventJournalScript.EVENT_PHASE_STARTED, {
				"seat_id": phase_seat_id(),
				"phase_index": int(local.get("phase_index", -1)),
				"phase": phase(),
			})
			step_cursor = 1
			return StepResultScript.make_ok()
		1:
			_do_default_action()
			step_cursor = 2
			return StepResultScript.make_ok()
		2:
			host.log_event(EventJournalScript.EVENT_PHASE_ENDED, {
				"seat_id": phase_seat_id(),
				"phase_index": int(local.get("phase_index", -1)),
				"phase": phase(),
			})
			step_cursor = 3
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 阶段的默认动作。
func _do_default_action() -> void:
	var seat_id := phase_seat_id()
	match phase():
		F2Enums.Phase.PREPARE:
			# A 2.5：准备阶段不做事，仅提供技能触发的时机。
			pass
		F2Enums.Phase.JUDGMENT:
			# A 2.5：判定阶段结算判定区中所有延时锦囊。
			# 延时锦囊的具体效果（乐不思蜀 / 兵粮寸断 / 闪电）属 F3 的全量牌效，本批不实施。
			# 本阶段在本批只按六阶段顺序经过并记录时机，不做任何未定义的效果结算。
			pass
		F2Enums.Phase.DRAW:
			_draw_default_cards(seat_id)
		F2Enums.Phase.PLAY:
			# 出牌阶段的交互由 PlayFrame 负责；本帧不处理出牌阶段。
			pass
		F2Enums.Phase.DISCARD:
			# 弃牌阶段的交互由 DiscardFrame 负责；本帧不处理弃牌阶段。
			pass
		F2Enums.Phase.FINISH:
			# A 2.5：结束阶段不做事，仅提供时机。
			pass


## 摸牌阶段的默认摸牌。
func _draw_default_cards(seat_id: int) -> void:
	var draw: RefCounted = host.zones.draw_cards(seat_id, DEFAULT_DRAW_COUNT, &"phase_draw")
	host.log_event(EventJournalScript.EVENT_ON_DRAW, {
		"seat_id": seat_id,
		"requested": DEFAULT_DRAW_COUNT,
		"drawn": draw.drawn_card_ids.size(),
		"card_ids": Array(draw.drawn_card_ids),
		"reshuffle_count": draw.reshuffle_count,
		"empty_draw_count": draw.empty_draw_count,
	})


func handle_decision(decision: Dictionary) -> RefCounted:
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "阶段帧不接受答复")


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"phase": phase(),
		"phase_index": int(local.get("phase_index", -1)),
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
