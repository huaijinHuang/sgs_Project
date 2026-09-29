## 规则内核（SessionKernel）—— 结算栈宿主与唯一规则推进者。
##
## 依据：A v1.6 2.5（六阶段）、2.6（使用与打出）、2.8（伤害与体力）、2.9（濒死与死亡）、
##       2.12（后进先出与插入结算）、2.3（胜负判定时机：每当有角色完成阵亡结算后立即判定）；
##       B v1.0 第 2 章（规则层是唯一合法状态写入者）、第 3 章（SettlementStack / ChoiceService /
##       TurnMachine / VictoryService / RuleQueryService 的职责边界）、第 5 章（create_session、
##       advance_until_boundary、submit_decision、get_observation 的统一入口）、第 6 章结算模型。
##
## 边界：本项目只做 F2「黄金路径」所需的通用机制；不实施 F3 的全量牌效、无懈可击、
##       借刀杀人、拼点、宝物判定与属性伤害传导，也不实施 F4 的 AI、存档回放
##       （F2 交接单「本批不扩展」）。区域移动一律经 ZoneService 校验并原子提交。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const SettlementStackScript = preload("res://src/rules/settlement/settlement_stack.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const AdvanceResultScript = preload("res://src/rules/settlement/advance_result.gd")
const ChoiceRequestScript = preload("res://src/rules/settlement/choice_request.gd")
const DecisionResultScript = preload("res://src/rules/settlement/decision_result.gd")
const VictoryResultScript = preload("res://src/rules/victory/victory_result.gd")
const DamageFrameScript = preload("res://src/rules/settlement/damage_frame.gd")
const DyingFrameScript = preload("res://src/rules/settlement/dying_frame.gd")
const DeathFrameScript = preload("res://src/rules/settlement/death_frame.gd")
const TurnFrameScript = preload("res://src/rules/turns/turn_frame.gd")
const ActionValidatorScript = preload("res://src/rules/actions/action_validator.gd")

## 默认单次推进的步骤预算（B v1.0 第 5 章：可配置的计算步数预算；预算耗尽只让出执行）。
const DEFAULT_STEP_BUDGET := 2000

## 权威状态。
var state: RefCounted
## 状态仓（唯一写入者）。
var store: RefCounted
## 区域服务。
var zones: RefCounted
## 内容清单。
var catalog: RefCounted
## 随机服务。
var rng: RefCounted
## 事件日志。
var journal: RefCounted
## 模式配置（ModeConfig）。
var mode: RefCounted
## 胜负策略（可插拔；B v1.0 第 3 章 VictoryService）。
var victory_strategy: RefCounted
## 结算栈。
var stack: RefCounted
## 是否已结束。
var finished: bool = false
## 待执行的回合交接来源席位（-1 表示无）。
## 回合帧在结束步骤里登记，由推进循环在移除该回合帧之后再启动下一回合，
## 保证新回合帧的父帧不会指向已经消失的旧帧（B 第 4 章：父帧 ID 必须可校验）。
var pending_next_turn_from_seat: int = -1

## 动作校验服务（延迟构造）。
var _action_validator: RefCounted = null


## 绑定会话依赖。
func _init(
	p_state: RefCounted,
	p_store: RefCounted,
	p_zones: RefCounted,
	p_catalog: RefCounted,
	p_rng: RefCounted,
	p_journal: RefCounted,
	p_mode: RefCounted,
	p_victory_strategy: RefCounted
) -> void:
	state = p_state
	store = p_store
	zones = p_zones
	catalog = p_catalog
	rng = p_rng
	journal = p_journal
	mode = p_mode
	victory_strategy = p_victory_strategy
	stack = SettlementStackScript.new(state)


# ============================================================
# 基础访问与派发
# ============================================================

## 当前状态修订号。
func state_revision() -> int:
	return int(state.revision)


## 压栈并初始化一个帧；返回帧对象。
func push_frame(frame: RefCounted) -> RefCounted:
	frame.initialize(self)
	stack.push(frame)
	return frame


## 移除指定的已结束帧。
## 必须按帧 ID 移除，不能用「弹出栈顶」：一个帧可以在它自己的最后一步里压入子帧
## （例如濒死帧压入死亡帧、回合帧安排下一回合），此时栈顶已经不是这个父帧。
## 若按栈顶弹出，会误删刚压入的子帧并让父帧被重复执行（F2 实施中实际发生过的缺陷）。
func pop_frame(frame_id: int) -> RefCounted:
	for index in range(state.frames.size() - 1, -1, -1):
		var candidate: RefCounted = state.frames[index]
		if int(candidate.frame_id) != frame_id:
			continue
		state.frames.remove_at(index)
		return candidate
	return null


## 取得模式配置。
func mode_config() -> RefCounted:
	return mode


## 席位数量。
func seat_count() -> int:
	return state.players.size()


## 顺时针座位环（座位号升序，从起始席位之后开始绕一圈）。
func seat_ring_clockwise(from_seat_id: int) -> Array:
	var result: Array = []
	var count := seat_count()
	if count <= 0:
		return result
	var seats: Array = state.seat_id_list()
	var values: Array = []
	for seat in seats:
		values.append(int(seat))
	if not values.has(from_seat_id):
		return _sorted_ints(values)
	var size := values.size()
	var start_index := values.find(from_seat_id)
	for offset in range(size):
		result.append(int(values[(start_index + offset) % size]))
	return result


## 逆时针座位环（从起始席位开始，按座位号递减方向绕一圈；
## A v1.6 2.2 第 5 条：由主公开始行动，之后按逆时针方向依次轮流进行回合）。
func seat_ring_counter_clockwise(from_seat_id: int) -> Array:
	var result: Array = []
	var count := seat_count()
	if count <= 0:
		return result
	var seats: Array = state.seat_id_list()
	var values: Array = []
	for seat in seats:
		values.append(int(seat))
	if not values.has(from_seat_id):
		return _sorted_ints(values)
	var size := values.size()
	var start_index := values.find(from_seat_id)
	for offset in range(size):
		result.append(int(values[(start_index - offset + size * size) % size]))
	return result


## 逆时针顺序的存活席位（含起始席位本人，若其存活）。
func alive_ring_counter_clockwise(from_seat_id: int) -> Array:
	var result: Array = []
	for seat_id in seat_ring_counter_clockwise(from_seat_id):
		var player: RefCounted = store.player(seat_id)
		if player != null and player.alive:
			result.append(seat_id)
	return result


## 从某席位开始的下一名存活角色（逆时针；用于回合交接）。
func next_alive_seat(from_seat_id: int) -> int:
	for seat_id in seat_ring_counter_clockwise(from_seat_id):
		if seat_id == from_seat_id:
			continue
		var player: RefCounted = store.player(seat_id)
		if player != null and player.alive:
			return seat_id
	return -1


func _sorted_ints(values: Array) -> Array:
	var result: Array = []
	result.assign(values)
	result.sort()
	return result


# ============================================================
# 区域与日志（全部经 ZoneService 校验并原子提交）
# ============================================================

## 统一的区域移动入口。
func move_cards(request: RefCounted) -> RefCounted:
	return zones.move_cards(request)


## 构造区域移动请求。
func make_move_request(
	source_zone_id: StringName,
	target_zone_id: StringName,
	card_ids: Array,
	reason: StringName = &"kernel",
	context: Dictionary = {}
) -> RefCounted:
	var request: RefCounted = zones.make_request(
		source_zone_id, target_zone_id, card_ids, reason, false
	)
	request.context = context.duplicate(true)
	return request


## 构造一个属于某帧的请求对象（只创建，不发布；发布请用 publish_request）。
func make_choice_for_frame(frame: RefCounted) -> RefCounted:
	var request: RefCounted = ChoiceRequestScript.new()
	request.frame_id = frame.frame_id
	request.revision = state_revision()
	return request


## 当前回合已使用杀的次数（A v1.6 2.6 次数限制）。
func slash_used_this_turn() -> int:
	if state.turn == null:
		return 0
	return int(state.turn.slash_used_this_turn)


## 记录一次杀的使用。
func note_slash_used() -> void:
	if state.turn != null:
		state.turn.slash_used_this_turn = int(state.turn.slash_used_this_turn) + 1


## 动作校验服务（ActionValidator；延迟构造，避免 preload 环）。
func action_validator() -> RefCounted:
	if _action_validator == null:
		_action_validator = ActionValidatorScript.new(self)
	return _action_validator


## 规则查询服务（RuleQueryService；延迟构造）。
func rules_query() -> RefCounted:
	return action_validator().query()


## 区域 ID 工具（供帧使用）。
func zone_main_deck() -> StringName:
	return ZoneIds.MAIN_DECK


func zone_discard_pile() -> StringName:
	return ZoneIds.DISCARD_PILE


func zone_processing() -> StringName:
	return ZoneIds.PROCESSING


## 手牌中的某个牌名定义 ID 列表（升序；不泄露给其他角色的观察者）。
func hand_card_ids_of_definition(seat_id: int, definition_id: StringName) -> Array:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return []
	var result: Array = []
	for card_id in zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = store.card(card_id)
		if instance != null and instance.definition_id == definition_id:
			result.append(card_id)
	result.sort()
	return result


## 手牌数量。
func hand_count(seat_id: int) -> int:
	return zones.hand_count(seat_id)


## 某角色的全部区域牌 ID（手牌、装备区、宝物区、判定区）。
func all_character_card_ids(seat_id: int) -> Array:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return []
	var result: Array = []
	for zone_id in player.character_zone_ids():
		for card_id in zones.cards_in(zone_id):
			result.append(card_id)
	result.sort()
	return result


## 追加一条事件（含回合、阶段、帧与父帧、结算深度；B 第 4 章 RuleEvent）。
func log_event(event_type: StringName, payload: Dictionary) -> Dictionary:
	var frame: RefCounted = stack.top()
	var record := payload.duplicate(true)
	record["turn_number"] = int(state.turn.turn_number) if state.turn != null else 0
	record["turn_seat_id"] = int(state.turn.turn_seat_id) if state.turn != null else -1
	record["phase"] = int(state.turn.phase) if state.turn != null else -1
	record["phase_label"] = F2Enums.phase_label(int(state.turn.phase)) if state.turn != null else ""
	record["frame_id"] = frame.frame_id if frame != null else -1
	record["parent_frame_id"] = frame.parent_frame_id if frame != null else -1
	record["frame_kind"] = frame.kind_token() if frame != null else ""
	record["frame_step"] = frame.step_name() if frame != null else ""
	record["resolution_depth"] = stack.resolution_depth()
	record["revision"] = state_revision()
	return journal.append(event_type, record)


# ============================================================
# 请求的发布、过期判定与令牌
# ============================================================

## 由帧发布一个请求：生成请求 ID、序号、过期令牌并写入权威状态。
## 接收角色（seat_id）由帧负责设置；帧若未设置（< 0），回退为帧的来源席位。
func publish_request(frame: RefCounted, request: RefCounted) -> RefCounted:
	if int(request.seat_id) < 0:
		request.seat_id = frame.source_seat_id
	state.request_seq = int(state.request_seq) + 1
	request.seq = int(state.request_seq)
	request.frame_id = frame.frame_id
	request.owner_frame_id = frame.frame_id
	request.request_id = StringName("%d:%d:%s" % [
		frame.frame_id, request.seq, request.kind_token(),
	])
	request.revision = state_revision()
	request.token = request_token(frame, request)
	state.pending_request = request
	log_event(EventJournalScript.EVENT_CHOICE_REQUESTED, {
		"request_id": String(request.request_id),
		"request_seq": request.seq,
		"seat_id": request.seat_id,
		"kind": request.kind_token(),
		"frame_id": frame.frame_id,
		"action_count": request.actions.size(),
		"card_candidate_count": request.card_candidates.size(),
		"target_candidate_count": request.target_candidates.size(),
		"options": Array(request.options),
		"can_pass": request.can_pass,
		"min_count": request.min_count,
		"max_count": request.max_count,
		"min_targets": request.min_targets,
		"max_targets": request.max_targets,
		"context": request.context.duplicate(true),
	})
	return request


## 请求的过期令牌：由「请求所依赖的卡牌当前区域」与「所依赖席位的存活/体力/手牌数」派生。
## 任何一项发生变化都使旧请求过期（B v1.0 第 10 章：状态修订号用于去重和过期拒绝）。
func request_token(frame: RefCounted, request: RefCounted) -> String:
	var parts := PackedStringArray()
	parts.append("frame=%d" % frame.frame_id)
	parts.append("kind=%s" % request.kind_token())
	var card_ids: Array = []
	card_ids.append_array(request.card_candidates)
	card_ids.append_array(frame.processing_card_ids)
	card_ids.sort()
	parts.append("cards=%s" % _card_facts(card_ids))
	var seat_ids: Array = []
	seat_ids.append(request.seat_id)
	seat_ids.append_array(frame.target_seat_ids)
	seat_ids.append_array(request.target_candidates)
	if request.context.has("dropping_seat_id"):
		seat_ids.append(int(request.context["dropping_seat_id"]))
	if request.context.has("killer_seat_id"):
		seat_ids.append(int(request.context["killer_seat_id"]))
	var unique_seats := {}
	for seat_id in seat_ids:
		if int(seat_id) >= 0:
			unique_seats[int(seat_id)] = true
	seat_ids = unique_seats.keys()
	seat_ids.sort()
	parts.append("seats=%s" % _seat_facts(seat_ids))
	return "|".join(parts)


func _card_facts(card_ids: Array) -> String:
	var parts := PackedStringArray()
	for card_id in card_ids:
		var instance: RefCounted = store.card(int(card_id))
		if instance == null:
			parts.append("%d:missing" % int(card_id))
		else:
			parts.append("%d:%s" % [int(card_id), String(instance.current_zone_id)])
	return ",".join(parts)


func _seat_facts(seat_ids: Array) -> String:
	var parts := PackedStringArray()
	for seat_id in seat_ids:
		var player: RefCounted = store.player(int(seat_id))
		if player == null:
			parts.append("%d:missing" % int(seat_id))
		else:
			parts.append("%d:%s:%d:%d:%d" % [
				int(seat_id), str(player.alive), player.health, player.max_health,
				hand_count(int(seat_id)),
			])
	return ",".join(parts)


# ============================================================
# 推进
# ============================================================

## 推进直到遇到边界：需要输入、已结束、预算耗尽或明确错误
## （B v1.0 第 5 章 advance_until_boundary）。
## p_budget < 0 表示使用默认预算。
func advance_until_boundary(p_budget: int = -1) -> RefCounted:
	var result: RefCounted = AdvanceResultScript.new()
	result.revision = state_revision()
	result.journal_seq = journal.size()
	if finished:
		result.status = AdvanceResultScript.STATUS_FINISHED
		result.victory = state.victory
		return result
	var budget := DEFAULT_STEP_BUDGET if p_budget < 0 else p_budget
	while true:
		if budget <= 0:
			result.status = AdvanceResultScript.STATUS_BUDGET_YIELD
			result.message = "步数预算耗尽，仅让出执行，不产生胜负"
			_finish_advance_result(result)
			return result
		budget -= 1
		if state.pending_request != null:
			result.status = AdvanceResultScript.STATUS_NEED_INPUT
			result.request = state.pending_request
			_finish_advance_result(result)
			return result
		if finished:
			result.status = AdvanceResultScript.STATUS_FINISHED
			result.victory = state.victory
			_finish_advance_result(result)
			return result
		var frame: RefCounted = stack.top()
		if frame == null:
			result.status = AdvanceResultScript.STATUS_ERROR
			result.error_code = &"NO_ACTIVE_FRAME"
			result.message = "结算栈为空：回合结算已全部完成，但没有产生待答请求或终局结果"
			_finish_advance_result(result)
			return result
		var stepping_frame_id: int = frame.frame_id
		var step_result: RefCounted = frame.step()
		result.steps += 1
		if step_result == null:
			result.status = AdvanceResultScript.STATUS_ERROR
			result.error_code = &"FRAME_STEP_FAILED"
			result.message = "结算帧 %d(%s) 的 step() 未返回结果（运行期异常）" % [
				stepping_frame_id, frame.kind_token(),
			]
			_finish_advance_result(result)
			return result
		if step_result.status == StepResultScript.STATUS_NEED_INPUT:
			result.status = AdvanceResultScript.STATUS_NEED_INPUT
			result.request = step_result.request
			_finish_advance_result(result)
			return result
		if step_result.status == StepResultScript.STATUS_SPEC_GAP:
			result.status = AdvanceResultScript.STATUS_SPEC_GAP
			result.error_code = step_result.error_code
			result.message = step_result.message
			_finish_advance_result(result)
			return result
		if step_result.status == StepResultScript.STATUS_ERROR:
			result.status = AdvanceResultScript.STATUS_ERROR
			result.error_code = step_result.error_code
			result.message = step_result.message
			_finish_advance_result(result)
			return result
		if frame.done:
			var popped: RefCounted = pop_frame(stepping_frame_id)
			if popped == null:
				result.status = AdvanceResultScript.STATUS_ERROR
				result.error_code = &"FRAME_NOT_FOUND"
				result.message = "已结束的结算帧 %d 不在栈内" % stepping_frame_id
				_finish_advance_result(result)
				return result
			log_event(EventJournalScript.EVENT_FRAME_POPPED, {
				"frame_id": popped.frame_id,
				"frame_kind": popped.kind_token(),
				"parent_frame_id": popped.parent_frame_id,
				"result_code": String(popped.result_code),
				"depth_after": stack.resolution_depth(),
			})
			# 回合交接在旧回合帧确实被移除之后执行：这样新回合帧的父帧会是仍然存在的帧。
			if pending_next_turn_from_seat >= 0:
				var from_seat: int = pending_next_turn_from_seat
				pending_next_turn_from_seat = -1
				begin_next_turn(from_seat)
	# 防御性收尾：循环只会在上述分支内返回；此处的返回保证函数在所有路径上都有返回值。
	result.status = AdvanceResultScript.STATUS_BUDGET_YIELD
	result.message = "步数预算耗尽，仅让出执行，不产生胜负"
	_finish_advance_result(result)
	return result


func _finish_advance_result(result: RefCounted) -> void:
	result.revision = state_revision()
	result.journal_seq = journal.size()


## 帧栈内容的紧凑描述（诊断输出用；不影响规则状态）。
func _stack_ids() -> String:
	var parts := PackedStringArray()
	for frame in state.frames:
		parts.append("%d:%s" % [int(frame.frame_id), frame.kind_token()])
	return ",".join(parts)


## 单步推进（调试与规则沙盒用；B v1.0 第 11 章「调试单步」接口）。
func step_once() -> RefCounted:
	var frame: RefCounted = stack.top()
	if finished or frame == null:
		return advance_until_boundary(0)
	var stepping_frame_id: int = frame.frame_id
	var step_result: RefCounted = frame.step()
	if frame.done:
		var popped: RefCounted = pop_frame(stepping_frame_id)
		if popped == null:
			return StepResultScript.make_error(
				&"FRAME_NOT_FOUND", "已结束的结算帧 %d 不在栈内" % stepping_frame_id
			)
		log_event(EventJournalScript.EVENT_FRAME_POPPED, {
			"frame_id": popped.frame_id,
			"frame_kind": popped.kind_token(),
			"parent_frame_id": popped.parent_frame_id,
			"result_code": String(popped.result_code),
			"depth_after": stack.resolution_depth(),
		})
	return step_result


# ============================================================
# 统一答复校验与消费
# ============================================================

## 校验并消费一次答复（B v1.0 第 5 章 submit_decision）。
## 非法、重复或过期的答复一律拒绝，且不改变状态、随机状态与事件日志。
func submit_decision(seat_id: int, raw: Dictionary) -> RefCounted:
	var result: RefCounted = DecisionResultScript.new()
	var revision := state_revision()
	result.revision_before = revision
	result.revision_after = revision
	var request: RefCounted = state.pending_request
	if request == null:
		result.reject(DecisionResultScript.ERROR_NO_PENDING_REQUEST, "当前没有待答请求", revision)
		return result
	if seat_id != int(request.seat_id):
		result.reject(
			DecisionResultScript.ERROR_WRONG_SEAT,
			"请求 %s 属于席位 %d，收到席位 %d 的答复" % [
				String(request.request_id), int(request.seat_id), seat_id,
			],
			revision
		)
		return result
	var request_id_value := String(raw.get("request_id", ""))
	if request_id_value != String(request.request_id):
		result.reject(
			DecisionResultScript.ERROR_STALE_REQUEST_ID,
			"请求 ID 不匹配：当前 %s，收到 %s" % [String(request.request_id), request_id_value],
			revision
		)
		return result
	var submitted_revision := int(raw.get("revision", revision))
	if submitted_revision != revision:
		result.reject(
			DecisionResultScript.ERROR_STALE_REVISION,
			"答复依据的修订号过期：当前 %d，收到 %d" % [revision, submitted_revision],
			revision
		)
		return result

	# 交由所属帧消费。语义选择里带上请求序号：帧据此判断答复是否属于当前询问
	# （询问被插入结算越过并重新发布时，必须拒绝陈旧答复）。
	var normalized := _normalize_decision(raw)
	normalized["request_seq"] = int(request.seq)
	var problem := _validate_decision(request, normalized)
	if problem != "":
		# 被拒绝的答复不得改变状态、随机状态或事件日志（B 第 6 章第 5 条）：
		# 因此这里只把原因写回结果对象，不写事件日志。
		result.reject(DecisionResultScript.ERROR_RULE_REJECTED, problem, revision)
		return result

	# 过期令牌：答复前重算一次，与请求发布时不一致即为过期答复。
	var frame: RefCounted = stack.find(request.frame_id)
	if frame == null:
		result.reject(
			DecisionResultScript.ERROR_NO_ACTIVE_FRAME,
			"请求所属帧 %d 已不在结算栈内" % request.frame_id,
			revision
		)
		return result
	var token := request_token(frame, request)
	if token != request.token:
		result.reject(
			DecisionResultScript.ERROR_STALE_TOKEN,
			"答复过期：请求所依赖的状态已变化（%s → %s）" % [request.token, token],
			revision
		)
		return result

	# 交由所属帧消费。
	var step_result: RefCounted = frame.handle_decision(normalized)
	if step_result.status == StepResultScript.STATUS_ERROR:
		result.reject(step_result.error_code, step_result.message, revision)
		return result
	if step_result.status == StepResultScript.STATUS_SPEC_GAP:
		result.reject(step_result.error_code, step_result.message, revision)
		return result

	# 消费成功：清空待答请求并推进输入序号与修订号。
	state.pending_request = null
	state.input_seq = int(state.input_seq) + 1
	state.revision = revision + 1
	result.accept(request.request_id, int(request.seq), seat_id)
	result.decision = normalized
	result.input_seq = int(state.input_seq)
	result.revision_after = state_revision()
	log_event(EventJournalScript.EVENT_DECISION_ACCEPTED, {
		"request_id": String(result.request_id),
		"request_seq": int(result.request_seq),
		"seat_id": seat_id,
		"kind": request.kind_token(),
		"decision": normalized.duplicate(true),
		"input_seq": result.input_seq,
	})
	return result


## 把外部答复规范化为语义选择字典。
func _normalize_decision(raw: Dictionary) -> Dictionary:
	var decision := {
		"kind": str(raw.get("kind", "")),
		"action_kind": str(raw.get("action_kind", "")),
		"card_id": int(raw.get("card_id", -1)),
		"card_ids": [],
		"targets": [],
		"option": str(raw.get("option", "")),
		"pass": bool(raw.get("pass", false)),
	}
	var raw_cards: Variant = raw.get("card_ids", null)
	if raw_cards is Array:
		for card_id in raw_cards:
			decision["card_ids"].append(int(card_id))
		decision["card_ids"].sort()
	var raw_targets: Variant = raw.get("targets", null)
	if raw_targets is Array:
		for seat_id in raw_targets:
			decision["targets"].append(int(seat_id))
		decision["targets"].sort()
	if int(decision["card_id"]) >= 0 and decision["card_ids"].is_empty():
		decision["card_ids"].append(int(decision["card_id"]))
	return decision


## 校验语义选择是否落在请求的合法范围内（不合法一律拒绝，不产生任何副作用）。
## 返回空串表示合法；否则返回可定位的原因（所有分支都必须显式返回）。
func _validate_decision(request: RefCounted, decision: Dictionary) -> String:
	var problem := ""
	match request.kind:
		F2Enums.ChoiceKind.CHOOSE_ACTION:
			problem = _validate_choose_action(request, decision)
		F2Enums.ChoiceKind.CHOOSE_CARDS:
			problem = _validate_choose_cards(request, decision)
		F2Enums.ChoiceKind.CHOOSE_TARGETS:
			problem = _validate_choose_targets(request, decision)
		F2Enums.ChoiceKind.CHOOSE_OPTION:
			problem = _validate_choose_option(request, decision)
		_:
			problem = "F2 未实现的请求种类：%s（属 F3 机制，见 F2 交接单）" % request.kind_token()
	return problem


func _validate_choose_action(request: RefCounted, decision: Dictionary) -> String:
	var names: Array = []
	for action in request.actions:
		names.append(str(action.get("name", "")))
	var chosen := str(decision["action_kind"])
	if chosen == "" and bool(decision["pass"]):
		chosen = "pass"
	if not names.has(chosen):
		return "动作不在合法候选内：%s" % chosen
	if chosen == "pass" and not request.can_pass:
		return "本次询问不允许放弃"
	if chosen != "use_card":
		return ""
	var card_id := int(decision["card_id"])
	if not request.card_candidates.has(card_id):
		return "牌 %d 不在合法候选内" % card_id
	var targets: Array = decision["targets"]
	if targets.size() < request.min_targets or targets.size() > request.max_targets:
		return "目标数量不合法：%d（允许 %d..%d）" % [
			targets.size(), request.min_targets, request.max_targets,
		]
	for target in targets:
		if not request.target_candidates.has(int(target)):
			return "目标 %d 不在合法候选内" % int(target)
	return ""


func _validate_choose_cards(request: RefCounted, decision: Dictionary) -> String:
	var cards: Array = decision["card_ids"]
	var declared_pass: bool = bool(decision["pass"])
	# 允许放弃的询问（响应窗口、濒死救援）：空选择即「放弃 / 无法继续合法救援」
	# （A 2.9 第 3 条；A 2.6 响应窗口的优先权）。
	if declared_pass and request.can_pass:
		return ""
	if cards.size() < request.min_count:
		return "选择的牌不足：%d（至少 %d）" % [cards.size(), request.min_count]
	if request.max_count >= 0 and cards.size() > request.max_count:
		return "选择的牌过多：%d（最多 %d）" % [cards.size(), request.max_count]
	for card_id in cards:
		if not request.card_candidates.has(int(card_id)):
			return "牌 %d 不在合法候选内" % int(card_id)
	return ""


func _validate_choose_targets(request: RefCounted, decision: Dictionary) -> String:
	var targets: Array = decision["targets"]
	if targets.size() < request.min_targets or targets.size() > request.max_targets:
		return "目标数量不合法：%d（允许 %d..%d）" % [
			targets.size(), request.min_targets, request.max_targets,
		]
	for target in targets:
		if not request.target_candidates.has(int(target)):
			return "目标 %d 不在合法候选内" % int(target)
	return ""


func _validate_choose_option(request: RefCounted, decision: Dictionary) -> String:
	var option := str(decision["option"])
	if option == "" and bool(decision["pass"]):
		option = "pass"
	if not request.options.has(option):
		return "选项不在合法候选内：%s" % option
	if option == "pass" and not request.can_pass:
		return "本次询问不允许放弃"
	decision["option"] = option
	return ""


## 取当前待答请求。
func pending_request() -> RefCounted:
	return state.pending_request


# ============================================================
# 请求候选的构造辅助
# ============================================================

## 构造「使用牌」动作候选。
func make_use_card_action(card_id: int, targets: Array = []) -> Dictionary:
	return {
		"name": "use_card",
		"kind": F2Enums.ActionKind.USE_CARD,
		"card_id": card_id,
		"definition_id": String(_definition_of(card_id)),
		"display_name": _display_name_of(card_id),
		"targets": Array(targets),
	}


## 构造「放弃 / 结束出牌阶段」动作候选。
func make_pass_action(label: String = "结束出牌阶段") -> Dictionary:
	return {"name": "pass", "kind": F2Enums.ActionKind.PASS, "label": label}


## 牌的定义 ID；牌不存在返回空。
func _definition_of(card_id: int) -> StringName:
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return &""
	return instance.definition_id


## 牌的显示名（文案外置；A v1.6 TC-12 / 7.6）。
func _display_name_of(card_id: int) -> String:
	var definition_id := _definition_of(card_id)
	if definition_id == &"":
		return ""
	return catalog.display_name(definition_id)


# ============================================================
# 伤害、治疗、濒死与死亡（规则步骤；写入只能经这里）
# ============================================================

## 造成伤害（A v1.6 2.8）：压入伤害结算帧，由其完成五步流程。
## p_attribute 取 CardEnums.DamageAttribute；p_amount 为伤害数值。
##
## 注意：伤害是「结算中触发的即时效果」，不是对当前询问的答复。
## 若此刻仍存在待答请求（例如刚询问完目标是否打出闪），说明该请求已被规则绕开
## （目标放弃响应），必须显式清除它，否则 advance 会先返回这个陈旧请求而不结算伤害。
## 清除待答请求不改变已提交的游戏状态、随机状态与事件日志；
## 非法答复仍由 submit_decision 的令牌校验拒绝（该请求已不在 state.pending_request 上）。
func start_damage(
	source_seat_id: int,
	target_seat_id: int,
	amount: int,
	attribute: int,
	cause: StringName,
	card_id: int = -1
) -> RefCounted:
	consume_pending_request()
	var frame: RefCounted = DamageFrameScript.new()
	frame.source_seat_id = source_seat_id
	frame.target_seat_ids = [target_seat_id]
	frame.local["amount"] = amount
	frame.local["attribute"] = attribute
	frame.local["cause"] = String(cause)
	frame.local["card_id"] = card_id
	frame.local["prevented"] = false
	return push_frame(frame)


## 显式清空待答请求（规则已经越过该请求时调用；不改变已提交状态）。
## 只通知「发布该请求的那一个帧」回到重新询问的步骤：
## 其它帧即使游标也停在等待答复的位置，它们的请求并没有被越过，
## 若一并重置会让已经消费过答复的父帧被重复执行（F2 实施中实际发生过的缺陷）。
func consume_pending_request() -> void:
	if state.pending_request == null:
		return
	var request: RefCounted = state.pending_request
	var owner_frame_id: int = int(request.owner_frame_id) if int(request.owner_frame_id) >= 0 \
		else int(request.frame_id)
	var frame: RefCounted = stack.find(owner_frame_id)
	if frame != null:
		frame.on_request_overtaken()
	else:
		log_event(EventJournalScript.EVENT_REQUEST_OVERTAKEN, {
			"request_id": String(request.request_id),
			"request_seq": int(request.seq),
			"seat_id": int(request.seat_id),
			"owner_frame_id": owner_frame_id,
			"reason": "resolution_continued_without_answer",
			"note": "发布请求的帧已不在栈内，只清空请求",
		})
		state.pending_request = null
		return
	log_event(EventJournalScript.EVENT_REQUEST_OVERTAKEN, {
		"request_id": String(request.request_id),
		"request_seq": int(request.seq),
		"seat_id": int(request.seat_id),
		"owner_frame_id": owner_frame_id,
		"reason": "resolution_continued_without_answer",
	})
	state.pending_request = null


## 直接提交体力扣减（只允许由伤害帧或失去体力步骤调用；回复体力请用 heal）。
func apply_health_loss(seat_id: int, amount: int) -> bool:
	var player: RefCounted = store.player(seat_id)
	if player == null or not player.alive:
		return false
	player.health -= amount
	return true


## 回复体力（A v1.6 2.8：回复体力不触发伤害类技能，且不可超过体力上限）。
## 濒死期间回复后可能使体力回到 1 以上，由濒死帧负责检查是否脱离。
func heal(seat_id: int, amount: int) -> int:
	var player: RefCounted = store.player(seat_id)
	if player == null or not player.alive:
		return 0
	if amount <= 0:
		return 0
	var before: int = player.health
	player.health = mini(player.max_health, player.health + amount)
	return player.health - before


## 检查是否进入濒死并压入濒死帧（A v1.6 2.9 第 1 条：体力值不大于 0 立即暂停当前结算）。
## 返回是否压入了濒死帧。已处于濒死结算中的角色不重复压入。
func start_dying_if_needed(target_seat_id: int, source_seat_id: int) -> bool:
	var player: RefCounted = store.player(target_seat_id)
	if player == null or not player.alive:
		return false
	if player.health > 0:
		return false
	if player.dying:
		return false
	player.dying = true
	player.set_flag(F2Enums.StateFlag.DYING, true)
	var frame: RefCounted = DyingFrameScript.new()
	frame.target_seat_ids = [target_seat_id]
	frame.source_seat_id = source_seat_id
	push_frame(frame)
	return true


## 压入死亡结算帧（A v1.6 2.9 死亡结算顺序六步）。
func start_death(seat_id: int, killer_seat_id: int, cause: StringName) -> RefCounted:
	var frame: RefCounted = DeathFrameScript.new()
	frame.target_seat_ids = [seat_id]
	frame.source_seat_id = killer_seat_id
	frame.local["killer_seat_id"] = killer_seat_id
	frame.local["cause"] = String(cause)
	return push_frame(frame)


## 击杀奖惩（A v1.6 2.9 第 3 条 / 2.13 第 16、17 问）。
## 返回奖惩行为的描述数组（供日志与测试断言）。
func apply_death_rewards(victim_seat_id: int, killer_seat_id: int) -> Array:
	var deeds: Array = []
	var victim: RefCounted = store.player(victim_seat_id)
	if victim == null:
		return deeds
	var killer: RefCounted = store.player(killer_seat_id)
	if killer == null or not killer.alive:
		# 无来源或来源已阵亡：不产生奖惩（A 2.8「伤害来源可以是无来源」；阵亡者不参与结算）。
		return deeds
	if killer_seat_id == victim_seat_id:
		return deeds
	var victim_camp: StringName = victim.camp_id
	if victim_camp == &"camp_rebel":
		# 任何角色杀死反贼，击杀者摸 3 张牌。
		var draw: RefCounted = zones.draw_cards(killer_seat_id, 3, &"rebel_reward")
		deeds.append({
			"kind": "rebel_reward",
			"killer_seat_id": killer_seat_id,
			"drawn_card_ids": Array(draw.drawn_card_ids),
			"requested": 3,
		})
		log_event(EventJournalScript.EVENT_DEATH_REWARD, {
			"victim_seat_id": victim_seat_id,
			"killer_seat_id": killer_seat_id,
			"rule": "kill_rebel_draw_3",
			"requested": 3,
			"drawn": draw.drawn_card_ids.size(),
			"drawn_card_ids": Array(draw.drawn_card_ids),
			"empty_draw_count": draw.empty_draw_count,
		})
	elif victim_camp == &"camp_lord" and killer.is_lord:
		# 主公杀死忠臣：主公弃置所有手牌、装备区与宝物区的牌（A 2.13 第 16 问）。
		var to_discard: Array = []
		for zone_id in [killer.hand_zone_id, killer.equipment_zone_id, killer.treasure_zone_id]:
			for card_id in zones.cards_in(zone_id):
				to_discard.append(card_id)
		to_discard.sort()
		if not to_discard.is_empty():
			var request := make_move_request(
				&"", ZoneIds.DISCARD_PILE, to_discard, &"lord_punish", {}
			)
			# 主公惩罚涉及三个不同区域，逐区域原子提交，且不产生部分修改。
			var moved: Array = []
			var failed := false
			for zone_id in [killer.hand_zone_id, killer.equipment_zone_id, killer.treasure_zone_id]:
				var batch: Array = []
				for card_id in zones.cards_in(zone_id):
					batch.append(card_id)
				if batch.is_empty():
					continue
				var move: RefCounted = zones.move_cards(
					make_move_request(zone_id, ZoneIds.DISCARD_PILE, batch, &"lord_punish", {})
				)
				if not move.ok:
					failed = true
					break
				for card_id in move.moved_card_ids:
					moved.append(card_id)
			if not failed:
				deeds.append({
					"kind": "lord_kill_loyalist",
					"killer_seat_id": killer_seat_id,
					"discarded_card_ids": moved,
				})
				log_event(EventJournalScript.EVENT_DEATH_REWARD, {
					"victim_seat_id": victim_seat_id,
					"killer_seat_id": killer_seat_id,
					"rule": "lord_kill_loyalist_discard_all",
					"discarded": moved.size(),
					"discarded_card_ids": moved,
				})
	return deeds


## 弃置阵亡角色的所有牌（手牌、装备区、宝物区、判定区，以及仍在处理区的其牌）。
func discard_all_cards_of(seat_id: int, reason: StringName) -> Array:
	var player: RefCounted = store.player(seat_id)
	var moved: Array = []
	if player == null:
		return moved
	for zone_id in player.character_zone_ids():
		var batch: Array = []
		for card_id in zones.cards_in(zone_id):
			batch.append(card_id)
		if batch.is_empty():
			continue
		var move: RefCounted = zones.move_cards(
			make_move_request(zone_id, ZoneIds.DISCARD_PILE, batch, reason, {"seat_id": seat_id})
		)
		if move.ok:
			for card_id in move.moved_card_ids:
				moved.append(card_id)
	moved.sort()
	if not moved.is_empty():
		log_event(EventJournalScript.EVENT_DEATH_DISCARD, {
			"seat_id": seat_id,
			"count": moved.size(),
			"card_ids": moved,
			"reason": String(reason),
		})
	return moved


# ============================================================
# 胜负判定（只在阵亡结算完成后调用：A v1.6 2.3 判定触发时机）
# ============================================================

## 判定胜负；未结束返回 null。已结束后不再重复判定。
func evaluate_victory(trigger_seat_id: int) -> RefCounted:
	if state.victory != null:
		return state.victory
	if victory_strategy == null:
		return null
	var identity_of_seat := {}
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		identity_of_seat[int(seat_id)] = player.identity_id if player != null else &""
	var raw: Dictionary = victory_strategy.evaluate(state.alive_seat_id_list(), identity_of_seat)
	if not bool(raw.get("finished", false)):
		return null
	var result: RefCounted = VictoryResultScript.new()
	result.finished = true
	result.winning_camp = StringName(str(raw.get("winning_camp", "")))
	var members: Variant = raw.get("surviving_members", [])
	if members is Array:
		result.surviving_members.assign(members)
	var revealed: Variant = raw.get("revealed_identities", [])
	if revealed is Array:
		result.revealed_identities = (revealed as Array).duplicate(true)
	result.reason_code = int(raw.get("reason_code", 0))
	result.reason_text = str(raw.get("reason_text", ""))
	result.strategy_id = StringName(str(raw.get("strategy_id", ""))) if raw.has("strategy_id") \
		else victory_strategy.strategy_id
	result.trigger_seat_id = trigger_seat_id
	# 终局结果由统一出口产生。
	state.victory = result
	consume_pending_request()
	finished = true
	log_event(EventJournalScript.EVENT_GAME_FINISHED, {
		"winning_camp": String(result.winning_camp),
		"surviving_members": Array(result.surviving_members),
		"reason_code": result.reason_code,
		"reason_text": result.reason_text,
		"trigger_seat_id": trigger_seat_id,
		"revealed_identities": result.revealed_identities.duplicate(true),
	})
	return result


# ============================================================
# 回合推进
# ============================================================

## 开始首个回合（主公开始行动；A v1.6 5.2.3 第 5 条）。
## 返回是否成功压入回合帧。
func begin_first_turn() -> bool:
	if stack.top() != null:
		return false
	var lord_seat_id := -1
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		if player != null and player.is_lord:
			lord_seat_id = int(seat_id)
			break
	if lord_seat_id < 0:
		lord_seat_id = _first_alive_seat()
	if lord_seat_id < 0:
		return false
	start_turn(lord_seat_id)
	return true


## 压入一个回合帧。
func start_turn(seat_id: int) -> RefCounted:
	var frame: RefCounted = TurnFrameScript.new()
	frame.source_seat_id = seat_id
	frame.local["seat_id"] = seat_id
	state.ensure_turn_state()
	return push_frame(frame)


## 安排下一名存活角色的回合（A v1.6 2.5：回合结束后轮到下一名存活角色；
## 2.2 第 5 条：按逆时针方向依次轮流进行回合）。
## 若已无存活角色，不再安排回合，由死亡结算的胜负判定收尾。
func schedule_next_turn(from_seat_id: int) -> int:
	if finished:
		return -1
	var next_seat_id := next_alive_seat(from_seat_id)
	if next_seat_id < 0:
		return -1
	start_turn(next_seat_id)
	return next_seat_id


## 回合交接：开始下一名存活角色的回合。
## 由回合帧在自己的结束步骤里调用；已结束的回合帧由推进循环按帧 ID 精确移除
## （不能用「清空整个栈」：新压入的回合帧会被旧帧的移除操作连带清掉）。
func begin_next_turn(from_seat_id: int) -> int:
	return schedule_next_turn(from_seat_id)


func _first_alive_seat() -> int:
	var seats: Array = state.alive_seat_id_list()
	if seats.is_empty():
		return -1
	return int(seats[0])


# ============================================================
# 观察（只读）
# ============================================================

## 输出某个观察者允许查看的信息（B v1.0 第 5 章 get_observation；F2 简化实现）。
## 只返回公开信息与该观察者自己的手牌；不返回其他角色的手牌、身份或牌堆顺序。
func get_observation(observer_seat_id: int) -> Dictionary:
	var players_public: Array = []
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		if player == null:
			continue
		var identity_visible: bool = (
			player.identity_reveal != F2Enums.IdentityReveal.HIDDEN
			or int(seat_id) == observer_seat_id
		)
		var entry := {
			"seat_id": int(seat_id),
			"label": String(player.label),
			"hero_id": String(player.hero_id),
			"health": player.health,
			"max_health": player.max_health,
			"alive": player.alive,
			"dying": player.dying,
			"hand_count": hand_count(int(seat_id)),
			"equipment_count": zones.cards_in(player.equipment_zone_id).size(),
			"treasure_count": zones.cards_in(player.treasure_zone_id).size(),
			"judgment_count": zones.cards_in(player.judgment_zone_id).size(),
			"is_lord": player.is_lord,
			"identity_reveal": player.identity_reveal,
			"identity_id": String(player.identity_id) if identity_visible else "",
			"camp_id": String(player.camp_id) if identity_visible else "",
		}
		players_public.append(entry)
	var own_hand: Array = []
	var observer: RefCounted = store.player(observer_seat_id)
	if observer != null:
		own_hand = zones.cards_in(observer.hand_zone_id)
	var observation := {
		"observer_seat_id": observer_seat_id,
		"revision": state_revision(),
		"mode_id": String(state.mode_id),
		"turn": state.turn.to_dict() if state.turn != null else {},
		"players": players_public,
		"own_hand_card_ids": Array(own_hand),
		"main_deck_count": zones.cards_in(ZoneIds.MAIN_DECK).size(),
		"discard_pile_count": zones.cards_in(ZoneIds.DISCARD_PILE).size(),
		"pending_request": state.pending_request.to_dict(observer_seat_id) if state.pending_request != null else {},
		"victory": state.victory.to_dict() if state.victory != null else {},
	}
	return observation
