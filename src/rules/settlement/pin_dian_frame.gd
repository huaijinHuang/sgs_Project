## 拼点帧（PinDianFrame）—— A v1.8 2.11 / 3.6.7 与 B v1.2 14.6 的拼点契约。
##
## 依据：A v1.8 2.11（拼点：参与者各以一张手牌面朝下拼点；结果只有「赢」与「没赢」，
##       不存在「输」；点数严格最大者赢，最大点数并列则所有人都没赢；拼点牌进入弃牌堆；
##       拼点不是使用或打出）、3.6.7（宝物牌参与拼点：只有一人用宝物则该人赢；
##       两人及以上用宝物则所有人都没赢；无人用宝物则按常规比较点数；宝物无点数不参与比较）、
##       B v1.2 14.6（拼点帧保存参与者序列、待选／已提交状态、私有牌引用、揭示状态和结果；
##       发起者先提交，其余参与者按当前回合角色起逆时针过滤；顺序提交不提前透露选择；
##       合法选择从本人手牌进入处理区，面朝下暂存为该帧私有状态；全部提交前其他参与者、
##       AI 与公共观察者只见提交状态和数量，不见实体 ID、牌名、花色、点数、宝物类型或
##       可反推选牌的手牌索引；全部提交完成后一次性揭示；局部私有选择、揭示状态和游标须
##       可序列化，插入结算恢复不丢失提交、不重问已提交者、不提前揭示）、
##       TR-16（拼点结果类型必须只有「赢」与「没赢」两个取值，不得定义「输」）。
##
## 步骤：
##   step 0：确定参与者序列（发起者先提交，其余按当前回合角色起逆时针过滤）
##   step 1：逐位询问私有提交（CHOOSE_CARDS，候选 = 本人手牌）
##   step 2：消费答复：牌进入处理区并记入本帧私有状态
##   step 3：全部提交完成 → 公开一次性揭示并计算
##   step 4：拼点牌进入弃牌堆
##   step 5：完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")

## 拼点结果（TR-16：只有两个取值）。
const RESULT_WIN := &"WIN"
const RESULT_NOT_WIN := &"NOT_WIN"

const STEP_START := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_REVEAL := 3
const STEP_DISCARD := 4
const STEP_DONE := 5

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.PIN_DIAN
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
	return "PIN_DIAN"


func step_name() -> String:
	match step_cursor:
		STEP_START:
			return "PIN_DIAN_START"
		STEP_ASK:
			return "PIN_DIAN_ASK_SUBMIT"
		STEP_RESOLVE:
			return "PIN_DIAN_RESOLVE_SUBMIT"
		STEP_REVEAL:
			return "PIN_DIAN_REVEAL"
		STEP_DISCARD:
			return "PIN_DIAN_DISCARD"
		_:
			return "PIN_DIAN_DONE"


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_START:
			return _step_start()
		STEP_ASK:
			return _step_ask()
		STEP_RESOLVE:
			return _step_resolve()
		STEP_REVEAL:
			return _step_reveal()
		STEP_DISCARD:
			return _step_discard()
		_:
			done = true
			result_code = &"pin_dian_done"
			return StepResultScript.make_ok()


# ============================================================
# step 0：参与者序列（B 14.6：发起者先提交，其余按当前回合角色起逆时针过滤）
# ============================================================

func _step_start() -> RefCounted:
	var participants: Array = []
	var initiator := int(local.get("initiator_seat_id", source_seat_id))
	participants.append(initiator)
	# 「当前回合角色」：回合尚未真正开始（turn_seat_id < 0）时以发起者为锚点。
	# 若直接传入未开始的 -1，座位环会退化为「座位号升序」，使顺序变成 [1,2,3]
	# 而不是 B v1.2 14.6 要求的「当前回合角色起逆时针」（[1,3,2]）。
	var turn_seat := initiator
	if host.state.turn != null:
		var current_turn_seat := int(host.state.turn.turn_seat_id)
		if current_turn_seat >= 0:
			turn_seat = current_turn_seat
	var requested: Array = local.get("participants", [])
	# 其余参与者按「当前回合角色起逆时针」的顺序过滤，只保留实际参与者且去重（不依赖对象地址）。
	var others: Array = []
	for seat_id in host.seat_ring_counter_clockwise(turn_seat):
		var value := int(seat_id)
		if value == initiator:
			continue
		if requested.has(value) or requested.is_empty():
			if not others.has(value):
				others.append(value)
	# requested 非空时严格按声明的参与者集合；为空时退化为「发起者 + 当前回合角色起逆时针的其他存活角色」。
	if not requested.is_empty():
		for value in requested:
			var seat_value := int(value)
			if seat_value != initiator and not others.has(seat_value):
				others.append(seat_value)
	participants.append_array(others)
	local["participant_order"] = participants
	local["submit_cursor"] = 0
	local["submitted"] = {}
	local["private_cards"] = {}
	local["revealed"] = false
	local["results"] = {}
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": initiator,
		"action": "pin_dian_start",
		"participants": participants,
		"reason": str(local.get("reason", "")),
		"initiator_seat_id": initiator,
		"turn_seat_id": turn_seat,
	})
	step_cursor = STEP_ASK
	return StepResultScript.make_ok()


# ============================================================
# step 1：逐位私有提交
# ============================================================

func _step_ask() -> RefCounted:
	var order: Array = local.get("participant_order", [])
	var cursor := int(local.get("submit_cursor", 0))
	while cursor < order.size():
		var seat_id := int(order[cursor])
		var player: RefCounted = host.store.player(seat_id)
		if player == null or not player.alive:
			local["submit_cursor"] = cursor + 1
			cursor += 1
			continue
		if (local.get("submitted", {}) as Dictionary).has(seat_id):
			local["submit_cursor"] = cursor + 1
			cursor += 1
			continue
		var candidates: Array = host.zones.cards_in(player.hand_zone_id)
		if candidates.is_empty():
			# 无手牌可提交：按「未提交」处理（A 2.11 参与者各以一张手牌拼点；无手牌者无法参与）。
			local["submit_cursor"] = cursor + 1
			cursor += 1
			continue
		local["current_submitter_seat_id"] = seat_id
		var request: RefCounted = host.make_choice_for_frame(self)
		request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
		request.seat_id = seat_id
		request.card_candidates = candidates
		request.min_count = 1
		request.max_count = 1
		request.can_pass = false
		request.context = {
			"reason": "pin_dian_submit",
			"participants": Array(order),
			"submitted_count": (local.get("submitted", {}) as Dictionary).size(),
			"note": "面朝下提交：全部提交前不得揭示实体 ID、牌名、花色、点数或宝物类型（B v1.2 14.6）",
		}
		host.publish_request(self, request)
		local["ask_seq"] = int(request.seq)
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": seat_id,
			"action": "pin_dian_ask_submit",
			"submitted_count": (local.get("submitted", {}) as Dictionary).size(),
			"participant_count": order.size(),
		})
		step_cursor = STEP_RESOLVE
		return StepResultScript.make_input(request)
	local["submit_cursor"] = cursor
	step_cursor = STEP_REVEAL
	return StepResultScript.make_ok()


# ============================================================
# step 2：消费答复（合法提交从本人手牌进入处理区，面朝下暂存为本帧私有状态）
# ============================================================

func _step_resolve() -> RefCounted:
	var seat_id := int(local.get("current_submitter_seat_id", -1))
	var decision: Dictionary = local.get("decision", {})
	local.erase("decision")
	var card_ids: Array = decision.get("card_ids", [])
	if card_ids.is_empty():
		# 未提交：非法（can_pass=false 已由提交校验拒绝）；此处按未提交跳过，不产生部分状态。
		local["submit_cursor"] = int(local.get("submit_cursor", 0)) + 1
		step_cursor = STEP_ASK
		return StepResultScript.make_ok()
	var card_id := int(card_ids[0])
	var player: RefCounted = host.store.player(seat_id)
	if player == null or not host.zones.cards_in(player.hand_zone_id).has(card_id):
		# 过期或伪造答复：拒绝且无副作用，重新询问同一提交者。
		host.log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
			"seat_id": seat_id,
			"reason": "拼点提交的牌不在本人手牌区",
			"error_code": "PIN_DIAN_SUBMIT_REJECTED",
		})
		step_cursor = STEP_ASK
		return StepResultScript.make_ok()
	var move: RefCounted = host.zones.move_cards(host.make_masked_move_request(
		player.hand_zone_id, host.zone_processing(), [card_id], &"pin_dian_submit",
		{
			"seat_id": seat_id,
			"frame_id": frame_id,
			"face_down": true,
			"projection": "private_until_all_submitted",
		}
	))
	if not move.ok:
		step_cursor = STEP_ASK
		return StepResultScript.make_ok()
	var submitted: Dictionary = local.get("submitted", {})
	submitted[seat_id] = card_id
	local["submitted"] = submitted
	var private_cards: Dictionary = local.get("private_cards", {})
	private_cards[seat_id] = card_id
	local["private_cards"] = private_cards
	processing_card_ids.append(card_id)
	local["submit_cursor"] = int(local.get("submit_cursor", 0)) + 1
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "pin_dian_submitted",
		"submitted_count": submitted.size(),
		"participant_count": (local.get("participant_order", []) as Array).size(),
		"projection": "only_submitted_state_and_count_visible",
	})
	step_cursor = STEP_ASK
	return StepResultScript.make_ok()


# ============================================================
# step 3：全部提交完成后一次性揭示并按 A 2.11 / 3.6.7 计算
# ============================================================

func _step_reveal() -> RefCounted:
	if bool(local.get("revealed", false)):
		step_cursor = STEP_DISCARD
		return StepResultScript.make_ok()
	var private_cards: Dictionary = local.get("private_cards", {})
	var order: Array = local.get("participant_order", [])
	var revealed: Array = []
	var treasure_seats: Array = []
	var ranks: Dictionary = {}
	for seat_id in order:
		var value := int(seat_id)
		if not private_cards.has(value):
			continue
		var card_id := int(private_cards[value])
		var instance: RefCounted = host.store.card(card_id)
		if instance == null:
			continue
		var is_treasure: bool = not instance.has_rank()
		var entry := {
			"seat_id": value,
			"card_id": card_id,
			"definition_id": String(instance.definition_id),
			"is_treasure": is_treasure,
			"suit": int(instance.suit),
			"rank": int(instance.rank),
		}
		revealed.append(entry)
		if is_treasure:
			treasure_seats.append(value)
		else:
			ranks[value] = int(instance.rank)
	var results: Dictionary = {}
	# 结果条目只覆盖「实际提交者」：阵亡、无手牌或未提交的参与者不参与比较，
	# 也不产生结果条目（A 2.9 / 2.11：参与者各以一张手牌拼点）。
	var submitters: Array = []
	for seat_id in order:
		if private_cards.has(int(seat_id)):
			submitters.append(int(seat_id))
	if treasure_seats.size() >= 2:
		# A 3.6.7 第 2 条：两人及以上使用宝物牌 → 所有人都没赢（含使用普通手牌的参与者）。
		for seat_id in submitters:
			results[int(seat_id)] = String(RESULT_NOT_WIN)
		local["result_reason"] = "two_or_more_treasures"
	elif treasure_seats.size() == 1:
		# A 3.6.7 第 1 条：只有一人使用宝物牌 → 该参与者直接判为赢，其余没赢。
		for seat_id in submitters:
			results[int(seat_id)] = String(RESULT_NOT_WIN)
		results[int(treasure_seats[0])] = String(RESULT_WIN)
		local["result_reason"] = "single_treasure"
	else:
		# A 2.11：点数严格最大者赢；最大点数并列则所有人都没赢。
		var max_rank := -1
		for seat_id in ranks.keys():
			max_rank = maxi(max_rank, int(ranks[seat_id]))
		var winners: Array = []
		if max_rank >= 0:
			for seat_id in ranks.keys():
				if int(ranks[seat_id]) == max_rank:
					winners.append(int(seat_id))
		for seat_id in submitters:
			var value := int(seat_id)
			results[value] = String(RESULT_WIN) if winners.size() == 1 and winners.has(value) \
				else String(RESULT_NOT_WIN)
		local["result_reason"] = "rank_compare"
	local["revealed"] = true
	local["reveal_entries"] = revealed
	local["results"] = results
	# 揭示事件只发生一次，且只在全部提交完成之后（B 14.6）。
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": int(local.get("initiator_seat_id", source_seat_id)),
		"action": "pin_dian_reveal",
		"revealed": revealed,
		"results": results.duplicate(true),
		"result_reason": str(local.get("result_reason", "")),
		"reveal_count": 1,
	})
	step_cursor = STEP_DISCARD
	return StepResultScript.make_ok()


# ============================================================
# step 4：拼点牌进入弃牌堆（A 2.11：拼点牌进入弃牌堆；拼点不是使用或打出）
# ============================================================

func _step_discard() -> RefCounted:
	var to_discard: Array = []
	for card_id in processing_card_ids:
		var instance: RefCounted = host.store.card(int(card_id))
		if instance != null and instance.current_zone_id == host.zone_processing():
			to_discard.append(int(card_id))
	if not to_discard.is_empty():
		var discard: RefCounted = host.send_to_discard(to_discard, &"pin_dian_finished", {
			"initiator_seat_id": int(local.get("initiator_seat_id", source_seat_id)),
		})
		if not discard.ok:
			return StepResultScript.make_error(discard.error_code, discard.message)
	step_cursor = STEP_DONE
	return StepResultScript.make_ok()


# ============================================================
# 结果查询（供技能与测试消费）
# ============================================================

## 拼点结果：{seat_id: "WIN"/"NOT_WIN"}；未揭示时为空字典。
func results() -> Dictionary:
	return (local.get("results", {}) as Dictionary).duplicate(true)


## 某席位是否赢。
func is_winner(seat_id: int) -> bool:
	return str((local.get("results", {}) as Dictionary).get(seat_id, "")) == String(RESULT_WIN)


## 结果原因（single_treasure / two_or_more_treasures / rank_compare）。
func result_reason() -> String:
	return str(local.get("result_reason", ""))


## 公开可见的提交状态（B 14.6：全部提交前只见提交状态与数量，不见实体 ID 与牌面）。
## p_observer_seat_id 为本人时可见自己的提交；-1 表示权威视角。
func public_state(p_observer_seat_id: int = -1) -> Dictionary:
	var submitted: Dictionary = local.get("submitted", {})
	var revealed: bool = bool(local.get("revealed", false))
	var submitters: Array = []
	for seat_id in submitted.keys():
		submitters.append(int(seat_id))
	submitters.sort()
	var result := {
		"frame_id": frame_id,
		"participants": Array(local.get("participant_order", [])),
		"submitted_seat_ids": submitters,
		"submitted_count": submitters.size(),
		"revealed": revealed,
	}
	if revealed:
		result["reveal_entries"] = (local.get("reveal_entries", []) as Array).duplicate(true)
		result["results"] = results()
	else:
		# 未全部提交：不返回任何实体 ID、牌名、花色、点数或宝物类型。
		# 结果同样不得返回（B v1.2 14.6 第 3 条）：用空数组而非空字典，
		# 保证「未揭示」的公开投影不携带任何结果形状。
		result["reveal_entries"] = []
		result["results"] = []
		if p_observer_seat_id >= 0 and submitted.has(p_observer_seat_id):
			result["own_submitted_card_id"] = int(submitted[p_observer_seat_id])
	return result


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
	# 插入结算越过提交询问：作废局部答复但**保留已提交记录**，不重问已提交者（B 14.6）。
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
		"initiator_seat_id": int(local.get("initiator_seat_id", source_seat_id)),
		"participant_order": Array(local.get("participant_order", [])),
		"submit_cursor": int(local.get("submit_cursor", 0)),
		"submitted_seat_ids": (local.get("submitted", {}) as Dictionary).keys(),
		"revealed": bool(local.get("revealed", false)),
		"results": results(),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
