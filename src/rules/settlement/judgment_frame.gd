## 判定帧（JudgmentFrame）—— A v1.8 2.10 判定流程与 3.6.6 宝物参与判定。
##
## 依据：A v1.8 2.10（判定流程五步：亮出主牌堆顶 1 张牌作为判定牌 → 「判定牌生效前」时机
##       （技能可弃置或获得判定牌并用新牌替换，替换产生新的判定牌后重新进入第 2 步）→
##       判定牌生效，按花色或点数决定结果；若最终判定牌为宝物牌，无论自然翻出还是改判置入，
##       均先按 3.6.6 由判定对象选择本次判定的花色及所需点数，再计算结果 →
##       「判定牌生效后」时机 → 判定牌进入弃牌堆（若已被技能获得则进入相应区域））、
##       3.6.6（宝物判定：判定对象自由选择花色；需要点数时点数也由同一判定对象一并选定；
##       选定后即为本次判定的最终结果；所选花色与点数只用于本次判定，不改变宝物本体的
##       无花色无点数属性）、B v1.2 第 7 章（BEFORE_JUDGMENT_EFFECTIVE /
##       AFTER_JUDGMENT_EFFECTIVE 时机）、第 6 章（判定：自然翻出和改判均走同一判定流程）。
##
## 步骤：
##   step 0：亮出主牌堆顶（自然翻出；主牌堆空先重洗弃牌堆）
##   step 1：最终判定牌为宝物 → 询问判定对象一并选定花色与点数（JUDGMENT_CHOICE）
##   step 2：判定牌生效（记录结果）
##   step 3：判定牌进入弃牌堆
##   step 4：完成
##
## 结果通过 judgment_result() 交回调用者：
##   suit / rank / final_card_id / judged_seat_id / chose_suit_rank / natural
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

const STEP_REVEAL := 0
const STEP_TREASURE_CHOICE := 1
const STEP_EFFECTIVE := 2
const STEP_DISCARD := 3
const STEP_DONE := 4

## 判定结果状态（A v1.9 2.10 P-008 / GAP-F3-007：无结果与「失败」「闪电未触发」分别建模）。
const STATUS_RESULT := &"RESULT"
const STATUS_NO_RESULT := &"NO_RESULT"
## 无结果的原因码（两堆耗尽；不是失败，也不是闪电未触发）。
const REASON_DECK_EXHAUSTED := &"DECK_EXHAUSTED"

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.JUDGMENT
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
	return "JUDGMENT"


func step_name() -> String:
	match step_cursor:
		STEP_REVEAL:
			return "JUDGMENT_REVEAL"
		STEP_TREASURE_CHOICE:
			return "JUDGMENT_TREASURE_CHOICE"
		STEP_EFFECTIVE:
			return "JUDGMENT_EFFECTIVE"
		STEP_DISCARD:
			return "JUDGMENT_DISCARD"
		_:
			return "JUDGMENT_DONE"


## 判定对象席位（承受该判定结果的角色；A 3.6.6 第 2 条）。
func judged_seat_id() -> int:
	if target_seat_ids.is_empty():
		return int(local.get("judged_seat_id", -1))
	return int(target_seat_ids[0])


## 判定结果（判定牌生效后可用）。
## F4-A（A v1.9 2.10 / B v1.3.2 15.1）：两堆耗尽时为显式 NO_RESULT，
## `status` 与 `reason` 是权威字段；无结果时不含虚构 card_id（-1）。
func judgment_result() -> Dictionary:
	return {
		"status": STATUS_NO_RESULT if bool(local.get("no_result", false)) else STATUS_RESULT,
		"reason": String(local.get("no_result_reason", "")),
		"suit": int(local.get("final_suit", CardEnums.SUIT_NONE)),
		"rank": int(local.get("final_rank", CardEnums.RANK_NONE)),
		"final_card_id": int(local.get("final_card_id", -1)),
		"original_card_id": int(local.get("judgment_card_id", -1)),
		"judged_seat_id": judged_seat_id(),
		"chose_suit_rank": bool(local.get("chose_suit_rank", false)),
		"natural": bool(local.get("natural", true)),
		"trick_card_id": int(local.get("card_id", -1)),
	}


## 本次判定是否为「无结果」（两堆皆空；A v1.9 2.10 P-008 / GAP-F3-007）。
func is_no_result() -> bool:
	return bool(local.get("no_result", false))


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_REVEAL:
			return _step_reveal()
		STEP_TREASURE_CHOICE:
			return _step_treasure_choice()
		STEP_EFFECTIVE:
			return _step_effective()
		STEP_DISCARD:
			return _step_discard()
		_:
			done = true
			result_code = &"judgment_done"
			var parent: RefCounted = host.stack.find(int(local.get("longgong_result_parent", -1)))
			if parent != null: parent.local["judgment_result"] = judgment_result()
			return StepResultScript.make_ok()


# ============================================================
# step 0：亮出判定牌（自然翻出；A 2.10 第 1 步）
# ============================================================

func _step_reveal() -> RefCounted:
	var deck: RefCounted = host.store.zone(host.zone_main_deck())
	if deck.size() == 0:
		# 主牌堆为空：先把弃牌堆洗混后重新置入主牌堆（A 3.0.2 第 3 条）。
		var reshuffle: RefCounted = host.zones.reshuffle_discard_into_main_deck(&"judgment")
		if not reshuffle.ok:
			return StepResultScript.make_error(reshuffle.error_code, reshuffle.message)
	deck = host.store.zone(host.zone_main_deck())
	if deck.size() == 0:
		# 两堆皆空：该次判定作废，结果为「无结果」（A v1.9 2.10 P-008 / GAP-F3-007）。
		# 既不是通过／失败，也不是闪电的「未触发」；不产生判定牌生效前／后时机，
		# 不询问宝物花色点数，不产生成功翻牌或虚假移牌事件，只写一次业务诊断事件。
		local["no_result"] = true
		local["no_result_reason"] = REASON_DECK_EXHAUSTED
		local["judgment_card_id"] = -1
		local["final_card_id"] = -1
		local["natural"] = false
		processing_card_ids = []
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": judged_seat_id(),
			"action": "judgment_no_result",
			"status": String(STATUS_NO_RESULT),
			"reason": String(REASON_DECK_EXHAUSTED),
			"judged_seat_id": judged_seat_id(),
			"initiator_frame_id": frame_id,
			"initiator_parent_frame_id": parent_frame_id,
			"reason_text": str(local.get("reason", "")),
			"trick_card_id": int(local.get("card_id", -1)),
			"timing": "JUDGMENT_NO_RESULT",
			"note": "主牌堆与弃牌堆同时为空：判定作废，不产生判定牌时机与任何依赖结果的效果（A v1.9 2.10）",
		})
		step_cursor = STEP_DONE
		result_code = &"judgment_no_result"
		return StepResultScript.make_ok()
	var revealed: int = int(deck.peek_top(1)[0])
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		host.zone_main_deck(), host.zone_processing(), [revealed], &"judgment_reveal",
		{"seat_id": judged_seat_id(), "reason": str(local.get("reason", ""))}
	))
	if not move.ok:
		return StepResultScript.make_error(move.error_code, move.message)
	local["judgment_card_id"] = revealed
	local["final_card_id"] = revealed
	local["natural"] = true
	processing_card_ids = [revealed]
	var instance: RefCounted = host.store.card(revealed)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": judged_seat_id(),
		"action": "judgment_revealed",
		"card_id": revealed,
		"definition_id": String(instance.definition_id) if instance != null else "",
		"suit": int(instance.suit) if instance != null else CardEnums.SUIT_NONE,
		"rank": int(instance.rank) if instance != null else CardEnums.RANK_NONE,
		"natural": true,
		"reason": str(local.get("reason", "")),
		"trick_card_id": int(local.get("card_id", -1)),
		"timing": "JUDGMENT_REVEALED",
	})
	# 最终判定牌为宝物牌 → 由判定对象一并选定花色与所需点数（A 3.6.6 / B 第 6 章）。
	if instance != null and not instance.has_suit() and not instance.has_rank():
		step_cursor = STEP_TREASURE_CHOICE
		return StepResultScript.make_ok()
	step_cursor = STEP_EFFECTIVE
	return StepResultScript.make_ok()


## 技能改判入口（B 第 7 章 BEFORE_JUDGMENT_EFFECTIVE 时机）：
## 弃置或获得原判定牌并用新牌替换；替换后重新进入判定牌生效前流程（A 2.10 第 2 步）。
## 调用者必须先经统一区域移动把 replacement_card_id 置入处理区。
func replace_final_card(replacement_card_id: int) -> String:
	var instance: RefCounted = host.store.card(replacement_card_id)
	if instance == null:
		return "改判用牌不存在：%d" % replacement_card_id
	if step_cursor != STEP_TREASURE_CHOICE and step_cursor != STEP_EFFECTIVE:
		return "当前判定步骤不接受改判：step=%d" % step_cursor
	var previous := int(local.get("final_card_id", -1))
	local["final_card_id"] = replacement_card_id
	local["natural"] = false
	processing_card_ids = [replacement_card_id]
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": judged_seat_id(),
		"action": "judgment_replaced",
		"previous_card_id": previous,
		"card_id": replacement_card_id,
		"reason": str(local.get("reason", "")),
		"timing": "BEFORE_JUDGMENT_EFFECTIVE",
	})
	# 替换后重新判定「最终判定牌是否为宝物」（A 3.6.6：自然翻出与改判置入均适用）。
	if not instance.has_suit() and not instance.has_rank():
		step_cursor = STEP_TREASURE_CHOICE
	else:
		step_cursor = STEP_EFFECTIVE
	return ""


# ============================================================
# step 1：宝物判定——判定对象一并选定花色与点数（A 3.6.6）
# ============================================================

func _step_treasure_choice() -> RefCounted:
	var judged := judged_seat_id()
	# 只需要花色时不额外索要点数（A 3.6.6 第 3 条）；由调用牌定义声明 need_rank。
	var need_rank: bool = bool(local.get("need_rank", false))
	var request: RefCounted = host.make_choice_for_frame(self)
	request.kind = F2Enums.ChoiceKind.JUDGMENT_CHOICE
	request.seat_id = judged
	request.options = _suit_options()
	request.min_count = 1
	request.max_count = 1
	request.can_pass = false
	request.context = {
		"reason": "treasure_judgment_choice",
		"judged_seat_id": judged,
		"final_card_id": int(local.get("final_card_id", -1)),
		"need_rank": need_rank,
		"rank_min": CardEnums.RANK_MIN,
		"rank_max": CardEnums.RANK_MAX,
		"note": "宝物牌无花色无点数；花色与点数由判定对象一次性选定，只用于本次判定（A 3.6.6）",
		"trick_card_id": int(local.get("card_id", -1)),
	}
	host.publish_request(self, request)
	step_cursor = STEP_EFFECTIVE
	return StepResultScript.make_input(request)


func _suit_options() -> Array:
	return ["spade", "heart", "club", "diamond"]


## 消费宝物判定的花色（与点数）选择。
func _apply_treasure_choice(decision: Dictionary) -> String:
	var option := str(decision.get("option", ""))
	var suit := _suit_from_token(option)
	if suit == CardEnums.SUIT_NONE:
		return "宝物判定的花色非法：%s" % option
	local["final_suit"] = suit
	local["chose_suit_rank"] = true
	var need_rank: bool = bool(local.get("need_rank", false))
	if need_rank:
		var rank := int(decision.get("rank", CardEnums.RANK_NONE))
		if not CardEnums.is_valid_rank(rank):
			return "宝物判定需要点数（1..13），收到非法点数：%d" % rank
		local["final_rank"] = rank
	else:
		local["final_rank"] = CardEnums.RANK_NONE
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": judged_seat_id(),
		"action": "treasure_judgment_chosen",
		"final_card_id": int(local.get("final_card_id", -1)),
		"suit": suit,
		"rank": int(local.get("final_rank", CardEnums.RANK_NONE)),
		"need_rank": need_rank,
		"timing": "JUDGMENT_CHOICE",
	})
	return ""


## 花色记号 → CardEnums.Suit。
func _suit_from_token(token: String) -> int:
	match token:
		"spade":
			return CardEnums.Suit.SPADE
		"heart":
			return CardEnums.Suit.HEART
		"club":
			return CardEnums.Suit.CLUB
		"diamond":
			return CardEnums.Suit.DIAMOND
		_:
			return CardEnums.SUIT_NONE


# ============================================================
# step 2：判定牌生效（A 2.10 第 3 步）
# ============================================================

func _step_effective() -> RefCounted:
	var final_card_id := int(local.get("final_card_id", -1))
	var instance: RefCounted = host.store.card(final_card_id)
	if instance == null:
		return StepResultScript.make_error(&"NO_JUDGMENT_CARD", "最终判定牌不存在：%d" % final_card_id)
	if bool(local.get("chose_suit_rank", false)):
		# 宝物判定：花色与点数已在选择步骤确定；不改变宝物本体属性（A 3.6.6 第 3 条）。
		pass
	else:
		local["final_suit"] = int(instance.suit)
		local["final_rank"] = int(instance.rank)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": judged_seat_id(),
		"action": "judgment_effective",
		"card_id": final_card_id,
		"definition_id": String(instance.definition_id),
		"suit": int(local.get("final_suit", CardEnums.SUIT_NONE)),
		"rank": int(local.get("final_rank", CardEnums.RANK_NONE)),
		"chose_suit_rank": bool(local.get("chose_suit_rank", false)),
		"natural": bool(local.get("natural", true)),
		"reason": str(local.get("reason", "")),
		"trick_card_id": int(local.get("card_id", -1)),
		"timing": "AFTER_JUDGMENT_EFFECTIVE",
	})
	step_cursor = STEP_DISCARD
	return StepResultScript.make_ok()


# ============================================================
# step 3：判定牌进入弃牌堆（A 2.10 第 5 步）
# ============================================================

func _judgment_destination() -> StringName:
	return host.store.player(judged_seat_id()).hand_zone_id if local.get("honglian_gain", false) else host.zone_discard_pile()

func _step_discard() -> RefCounted:
	var final_card_id := int(local.get("final_card_id", -1))
	var instance: RefCounted = host.store.card(final_card_id)
	if instance != null and instance.current_zone_id == host.zone_processing():
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			host.zone_processing(), _judgment_destination(), [final_card_id],
			&"judgment_finished",
			{"seat_id": judged_seat_id(), "reason": str(local.get("reason", ""))}
		))
		if not move.ok:
			return StepResultScript.make_error(move.error_code, move.message)
	# 改判替换掉的原判定牌同样进入弃牌堆（A 2.10 第 5 步 / FAQ 27）。
	var original_card_id := int(local.get("judgment_card_id", -1))
	if original_card_id >= 0 and original_card_id != final_card_id:
		var original: RefCounted = host.store.card(original_card_id)
		if original != null and original.current_zone_id == host.zone_processing():
			host.send_to_discard([original_card_id], &"judgment_replaced_finished", {
				"seat_id": judged_seat_id(),
			})
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


func handle_decision(decision_input: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	# JUDGMENT_CHOICE：宝物判定的花色（与点数）由判定对象一次性提交（A 3.6.6 / B 第 5 章）。
	if step_cursor != STEP_EFFECTIVE:
		return StepResultScript.make_error(
			&"FRAME_REJECTS_DECISION", "判定帧当前步骤不接受答复：step=%d" % step_cursor
		)
	var problem: String = _apply_treasure_choice(decision_input)
	if problem != "":
		return StepResultScript.make_error(&"JUDGMENT_CHOICE_REJECTED", problem)
	return StepResultScript.make_ok()


func on_request_overtaken() -> void:
	local.erase("treasure_choice_decision")


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"judged_seat_id": judged_seat_id(),
		"judgment_card_id": int(local.get("judgment_card_id", -1)),
		"final_card_id": int(local.get("final_card_id", -1)),
		"final_suit": int(local.get("final_suit", CardEnums.SUIT_NONE)),
		"final_rank": int(local.get("final_rank", CardEnums.RANK_NONE)),
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
