## 阶段帧（PhaseFrame）—— 执行单个阶段的默认动作。
##
## 依据：A v1.8 2.5 各阶段细则：
##       准备阶段不做事，仅提供技能触发的时机；
##       判定阶段结算判定区中所有延时锦囊（按后进先出顺序，即最后放置的先结算；
##         每张延时锦囊在「该延时效果开始结算时」建立无懈窗口，见 2.12 T4），
##         因此本帧按后进先出逐个压入 DelayedTrickFrame，一张完整结算完再处理下一张；
##       摸牌阶段从主牌堆顶摸 2 张牌；
##       结束阶段不做事，仅提供时机。
##       跳过阶段时该阶段的开始时与结束时时机不产生（A 2.5 第 1 条）——跳过判定在 TurnFrame 完成：
##       被跳过的阶段不会压入本帧，因此本帧的 PHASE_STARTED / PHASE_ENDED 天然不产生。
##
## 步骤：
##   step 0：阶段开始时（PHASE_START 时机）
##   step 1：阶段默认动作（判定阶段为逐张延时锦囊；可压入子帧并原地等待）
##   step 2：阶段结束时（PHASE_END 时机）
##   step 3：完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const DelayedTrickFrameScript = preload("res://src/rules/settlement/delayed_trick_frame.gd")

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
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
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
			return _step_default_action()
		2:
			host.log_event(EventJournalScript.EVENT_PHASE_ENDED, {
				"seat_id": phase_seat_id(),
				"phase_index": int(local.get("phase_index", -1)),
				"phase": phase(),
			})
			step_cursor = 3
			if phase() == F2Enums.Phase.PREPARE:
				host.landlord.offer_feiyang(host, phase_seat_id())
			return StepResultScript.make_ok()
		_:
			done = true
			return StepResultScript.make_ok()


## 阶段的默认动作；判定阶段可能压入延时锦囊子帧，压入后本帧原地等待。
func _step_default_action() -> RefCounted:
	var seat_id := phase_seat_id()
	match phase():
		F2Enums.Phase.PREPARE:
			if not local.get("xunji_checked", false) and (host.fengjiuge.can_upgrade(host, seat_id) or host.fengjiuge.can_expand(host, seat_id)):
				local["xunji_checked"] = true
				host.fengjiuge.push(host, "xunji", seat_id)
				return StepResultScript.make_ok()
			step_cursor = 2
			if host.fengjiuge.affects_ally(host, seat_id, 2):
				host.fengjiuge.push(host, "mingge_prepare", seat_id)
			host.landlord.prepare_bahu(host, seat_id)
			if host.fairy.has_skill(host, seat_id, "shilian") and int(host.state.story_runtime.get("round", 0)) < 10: host.honglian.push(host, "shilian", seat_id)
			host.wuyong.prepare(host, seat_id)
			if host.fairy.has_skill(host, seat_id, "fanghua"): host.fairy.push(host, "fanghua", seat_id, [seat_id])
			if host.longgong.sanqi_available(host, seat_id): host.longgong.push(host, "sanqi", seat_id, [seat_id])
			return StepResultScript.make_ok()
		F2Enums.Phase.JUDGMENT:
			return _step_judgment_phase()
		F2Enums.Phase.DRAW:
			_draw_default_cards(seat_id)
			step_cursor = 2
			return StepResultScript.make_ok()
		F2Enums.Phase.PLAY:
			# 出牌阶段的交互由 PlayFrame 负责；本帧不处理出牌阶段。
			step_cursor = 2
			return StepResultScript.make_ok()
		F2Enums.Phase.DISCARD:
			# 弃牌阶段的交互由 DiscardFrame 负责；本帧不处理弃牌阶段。
			step_cursor = 2
			return StepResultScript.make_ok()
		F2Enums.Phase.FINISH:
			step_cursor = 2
			var player: RefCounted = host.store.player(seat_id)
			if not player.hero_runtime.get("bonus", []).is_empty(): host.fairy.push(host, "bonus", seat_id, [seat_id])
			return StepResultScript.make_ok()
	step_cursor = 2
	return StepResultScript.make_ok()


# ============================================================
# 判定阶段：逐张结算判定区的延时锦囊（后进先出）
# ============================================================

## 一张延时锦囊完整结算（含无懈窗口、判定、牌效、插入结算）之后才处理下一张。
## 每次调用至多压入一张延时锦囊帧；结算栈会在下一轮先完成该子帧。
func _step_judgment_phase() -> RefCounted:
	var seat_id := phase_seat_id()
	# 已有延时锦囊帧未完成：原地等待（本帧游标不变；B 第 6 章第 3 条）。
	var pending: RefCounted = host.stack.find(int(local.get("pending_delayed_frame_id", -1)))
	if pending != null and not pending.done:
		return StepResultScript.make_ok()
	var player: RefCounted = host.store.player(seat_id)
	if player == null or not player.alive:
		step_cursor = 2
		return StepResultScript.make_ok()
	var zone: Array = host.zones.cards_in(player.judgment_zone_id)
	if zone.is_empty():
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "judgment_phase_completed",
			"resolved_count": int(local.get("judgment_resolved_count", 0)),
		})
		step_cursor = 2
		return StepResultScript.make_ok()
	# 后进先出：最后放置的先结算（A 2.5 / FAQ 5）。
	var card_id := int(zone[zone.size() - 1])
	var instance: RefCounted = host.store.card(card_id)
	if instance == null:
		return StepResultScript.make_error(&"UNKNOWN_CARD", "判定区引用了不存在的实体牌 %d" % card_id)
	var definition: RefCounted = host.catalog.definition(instance.definition_id)
	if definition == null or not definition.is_delayed_trick():
		return StepResultScript.make_error(
			&"NOT_DELAYED_TRICK",
			"判定区含非延时锦囊实体 %d（%s）：区域类型校验本应拒绝" % [
				card_id, String(instance.definition_id),
			]
		)
	local["judgment_resolved_count"] = int(local.get("judgment_resolved_count", 0)) + 1
	var delayed_frame: RefCounted = DelayedTrickFrameScript.new()
	delayed_frame.source_seat_id = seat_id
	delayed_frame.target_seat_ids = [seat_id]
	delayed_frame.processing_card_ids = [card_id]
	delayed_frame.local["card_id"] = card_id
	delayed_frame.local["judged_seat_id"] = seat_id
	host.push_frame(delayed_frame)
	local["pending_delayed_frame_id"] = int(delayed_frame.frame_id)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "judgment_phase_resolve_delayed_trick",
		"card_id": card_id,
		"definition_id": String(instance.definition_id),
		"order": "lifo",
		"judgment_zone_size_before": zone.size(),
	})
	return StepResultScript.make_ok()


## 摸牌阶段的默认摸牌。
func _draw_default_cards(seat_id: int) -> void:
	var count: int = host.qihai.draw_count(host, seat_id, DEFAULT_DRAW_COUNT)
	var draw: RefCounted = host.zones.draw_cards(seat_id, count, &"phase_draw")
	host.log_event(EventJournalScript.EVENT_ON_DRAW, {
		"seat_id": seat_id,
		"requested": count,
		"drawn": draw.drawn_card_ids.size(),
		"card_ids": Array(draw.drawn_card_ids),
		"reshuffle_count": draw.reshuffle_count,
		"empty_draw_count": draw.empty_draw_count,
	})


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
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
