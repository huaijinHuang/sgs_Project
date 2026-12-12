## 弃牌阶段帧（DiscardFrame）—— A v1.6 2.5 第 5 条。
##
## 依据：A v1.6 2.5：弃牌阶段「若手牌数大于当前体力值，必须弃置多余的牌，直到手牌数等于
##       体力值。选择权在玩家。手牌区的宝物牌计入手牌数与手牌上限，也可按普通手牌被选择弃置；
##       宝物区的牌不参与本阶段的手牌上限结算」；A 2.13 第 19 问：手牌上限等于当前体力值。
##       B v1.0 第 6 章：需要玩家选择时保存 ChoiceRequest 并返回 NEED_INPUT。
##
## 步骤：
##   step 0：计算需要弃置的张数
##   step 1：需要弃置则发布 CHOOSE_CARDS 请求（恰好等于需要弃置的张数）
##   step 2：消费答复并弃置
##   step 3：完成
##
## 手牌数量一律按手牌区实体牌计算（含宝物牌），不另设可与区域内容静默分叉的独立计数
## （B v1.0 第 4 章：不得再维护一个能与区域内容静默分叉的独立「宝物豁免手牌数」）。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_COMPUTE := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_DONE := 3

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.DISCARD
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
	if int(local.get("seat_id", -1)) < 0:
		local["seat_id"] = int(host.state.turn.turn_seat_id)


func kind_token() -> String:
	return F2Enums.frame_kind_token(F2Enums.FrameKind.DISCARD)


func step_name() -> String:
	match step_cursor:
		STEP_COMPUTE:
			return "DISCARD_COMPUTE"
		STEP_ASK:
			return "DISCARD_ASK"
		STEP_RESOLVE:
			return "DISCARD_RESOLVE"
		_:
			return "DISCARD_DONE"


func discard_seat_id() -> int:
	return int(local.get("seat_id", -1))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_COMPUTE:
			return _step_compute()
		STEP_ASK:
			return _step_ask()
		STEP_RESOLVE:
			return _step_resolve()
		STEP_DONE:
			# 阶段结束时时机：弃牌阶段由本帧负责记录（A 2.5：每个阶段恰好一次阶段结束时时机）。
			host.log_event(EventJournalScript.EVENT_PHASE_ENDED, {
				"seat_id": discard_seat_id(),
				"phase_index": int(local.get("phase_index", F2Enums.Phase.DISCARD)),
				"phase": F2Enums.Phase.DISCARD,
			})
			done = true
			result_code = &"discarded"
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：弃牌阶段开始时记录阶段时机，并计算手牌上限与需要弃置的张数。
func _step_compute() -> RefCounted:
	var seat_id := discard_seat_id()
	# 只有在首次进入本步骤（阶段开始时）才记录阶段开始时机；
	# _step_resolve 在弃置后仍超限时会回到本步骤重新计算，那时不应重复记录。
	if not bool(local.get("phase_started_logged", false)):
		local["phase_started_logged"] = true
		host.log_event(EventJournalScript.EVENT_PHASE_STARTED, {
			"seat_id": seat_id,
			"phase_index": int(local.get("phase_index", F2Enums.Phase.DISCARD)),
			"phase": F2Enums.Phase.DISCARD,
		})
	var player: RefCounted = host.store.player(seat_id)
	if player == null or not player.alive:
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	var hand_size: int = host.hand_count(seat_id)
	# A 2.13 第 19 问：手牌上限等于当前体力值；负体力按 0 处理（须弃光手牌）。
	var limit: int = host.fengjiuge.hand_limit(host, seat_id, host.longgong.hand_limit(host, seat_id))
	limit += player.hero_runtime.get("yizhi_ids", []).size()
	local["hand_size"] = hand_size
	local["hand_limit"] = limit
	local["required"] = mini(maxi(0, hand_size - limit), host.jiantian.discard_candidates(host, host.zones.cards_in(player.hand_zone_id)).size())
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "discard_phase_compute",
		"hand_size": hand_size,
		"hand_limit": limit,
		"required": int(local["required"]),
	})
	if int(local["required"]) == 0:
		step_cursor = STEP_DONE
		return StepResultScript.make_ok()
	step_cursor = STEP_ASK
	return StepResultScript.make_ok()


## step 1：发布弃牌请求（A 2.5：选择权在玩家）。
func _step_ask() -> RefCounted:
	var seat_id := discard_seat_id()
	var player: RefCounted = host.store.player(seat_id)
	var candidates: Array = host.zones.cards_in(player.hand_zone_id)
	candidates = host.jiantian.discard_candidates(host, candidates)
	candidates.sort()
	var required := int(local["required"])
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.seat_id = seat_id
	request.card_candidates = candidates
	request.min_count = required
	request.max_count = required
	request.can_pass = false
	request.context = {
		"reason": "discard_phase",
		"hand_size": int(local["hand_size"]),
		"hand_limit": int(local["hand_limit"]),
		"required": required,
	}
	host.publish_request(self, request)
	step_cursor = STEP_RESOLVE
	return StepResultScript.make_input(request)


## step 2：消费答复并弃置所选牌。
func _step_resolve() -> RefCounted:
	var seat_id := discard_seat_id()
	var decision: Dictionary = local.get("decision", {})
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		return StepResultScript.make_error(&"DISCARD_NOT_SELECTED", "弃牌阶段必须弃置指定数量的手牌")
	var player: RefCounted = host.store.player(seat_id)
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		player.hand_zone_id, host.zone_discard_pile(), card_ids, &"discard_phase",
		{"seat_id": seat_id, "frame_id": frame_id}
	))
	if not move.ok:
		return StepResultScript.make_error(move.error_code, move.message)
	local["discarded_card_ids"] = Array(move.moved_card_ids)
	host.log_event(EventJournalScript.EVENT_HAND_DISCARDED, {
		"seat_id": seat_id,
		"count": move.moved_card_ids.size(),
		"card_ids": Array(move.moved_card_ids),
		"hand_size_after": host.hand_count(seat_id),
		"hand_limit": int(local["hand_limit"]),
	})
	# 弃置后若仍超限（规范上不应发生），回到 step 0 重新计算一次，避免静默超限。
	if host.hand_count(seat_id) > int(local["hand_limit"]):
		step_cursor = STEP_COMPUTE
		return StepResultScript.make_ok()
	step_cursor = STEP_DONE
	result_code = &"discarded"
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	local["decision"] = decision.duplicate(true)
	return StepResultScript.make_ok()


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"seat_id": discard_seat_id(),
		"hand_size": int(local.get("hand_size", -1)),
		"hand_limit": int(local.get("hand_limit", -1)),
		"required": int(local.get("required", -1)),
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
