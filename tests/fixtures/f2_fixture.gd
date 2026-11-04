## F2 测试夹具：为 F2 黄金路径测试提供一致的会话、开局与推进入口。
##
## 依据：A v1.6 7.8（L1/L2/L3/L4 分层测试）、B v1.0 第 9 章（测试入口与正式入口隔离；
##       测试占位角色只经专用测试入口）、第 11 章 F2（黄金路径的最低可核验闭环）。
##
## 测试一律经 create_default_test_f2_session（专用测试入口）建立会话：
## 它会加载显式标记的测试宝物数据、写入测试会话标识，并照常执行 160 张牌表与区域类型校验。
extends RefCounted

const ContentLoaderScript = preload("res://src/data/content_loader.gd")
const GameSessionScript = preload("res://src/rules/state/game_session.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const ModeRepositoryScript = preload("res://src/data/mode_repository.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

## F2 测试使用的默认种子。
const DEFAULT_SEED := 20260929
## F2 测试使用的默认席位数（经典身份局 5 人局；A v1.6 5.2.1）。
const DEFAULT_SEATS := 5

## 固定身份布局：席位 1 主公、席位 2 忠臣、席位 3/4 反贼、席位 5 内奸。
## 使用显式身份配置让测试不依赖身份洗牌顺序（洗牌顺序本身另有专门用例覆盖）。
const FIXED_IDENTITIES_5 := {
	1: &"lord",
	2: &"loyalist",
	3: &"rebel",
	4: &"rebel",
	5: &"spy",
}
## 固定身份布局：8 人局（席位 1 主公、2/3 忠臣、4-7 反贼、8 内奸）。
const FIXED_IDENTITIES_8 := {
	1: &"lord",
	2: &"loyalist",
	3: &"loyalist",
	4: &"rebel",
	5: &"rebel",
	6: &"rebel",
	7: &"rebel",
	8: &"spy",
}


## 断言会话已建立；未建立时记录失败并返回 false，调用方必须立即 ctx.end_test() 并 return。
static func require_ready(session: RefCounted, ctx: RefCounted, label: String) -> bool:
	if session != null and session.ready and session.started:
		return true
	var reason := "session 为 null"
	if session != null:
		reason = "%s / started=%s" % [String(session.setup_error), str(session.started)]
	ctx.check(false, "%s：F2 测试会话未建立（%s）" % [label, reason])
	return false


## 建立 F2 测试会话（专用测试入口）。
## p_options 会合并进 SessionFactory.bootstrap 的选项；默认使用固定 5 人身份布局。
static func new_session(
	seed_value: int = DEFAULT_SEED,
	seat_count: int = DEFAULT_SEATS,
	mode_id: StringName = &"classic_identity_5",
	options: Dictionary = {}
) -> RefCounted:
	var session: RefCounted = GameSessionScript.new()
	var merged: Dictionary = options.duplicate(true)
	if not merged.has("identity_of_seat") and mode_id != &"team_2v2":
		if seat_count == 5:
			merged["identity_of_seat"] = FIXED_IDENTITIES_5
		elif seat_count == 8:
			merged["identity_of_seat"] = FIXED_IDENTITIES_8
	session.create_default_test_f2_session(seed_value, seat_count, mode_id, merged)
	return session


## 建立 F2 正式会话（用于验证正式入口的行为：拒绝测试内容与测试置景参数）。
## 注意：正式入口不接受 identity_of_seat / hand_fill / deal_starting_hands 等测试置景参数，
## 因此这里不注入固定身份布局，身份由正式入口按统一随机源洗混分配。
static func new_formal_session(
	seed_value: int = DEFAULT_SEED,
	seat_count: int = DEFAULT_SEATS,
	mode_id: StringName = &"classic_identity_5",
	options: Dictionary = {}
) -> RefCounted:
	var session: RefCounted = GameSessionScript.new()
	session.create_f2_session(seed_value, seat_count, mode_id, options.duplicate(true))
	return session


## 在 160 张牌中按定义 ID 取实体牌 ID（升序；不受开局洗牌影响）。
static func deck_card_ids_by_definition(seed_value: int, definition_id: StringName) -> Array:
	var errors: Array = []
	var content := ContentLoaderScript.load_f1_content(true, errors)
	var instances: Array = content["deck_instances"]
	var result: Array = []
	for instance in instances:
		if instance.definition_id == definition_id:
			result.append(instance.instance_id)
	result.sort()
	return result


## 把指定实体牌从牌堆移入某席位的手牌（不产生规则效果，属开局装配）。
static func place_in_hand(session: RefCounted, seat_id: int, card_ids: Array) -> bool:
	var player: RefCounted = session.store.player(seat_id)
	if player == null:
		return false
	var movable: Array = []
	for card_id in card_ids:
		var instance: RefCounted = session.store.card(int(card_id))
		if instance == null:
			continue
		if instance.current_zone_id == ZoneIds.MAIN_DECK:
			movable.append(int(card_id))
	if movable.is_empty():
		return true
	var move: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, player.hand_zone_id, movable, &"test_setup", false
		)
	)
	return move.ok


## 强制把指定实体牌移入某席位手牌（无论它当前在牌堆还是别人手里）。
## 仅供测试置景：开局洗牌会随机发牌，测试若要保证某人持有某张牌，必须能把它从当前区域取出。
## p_keep_in_place 语义：牌已经在该席位手牌区时视为成功，不产生多余的移动事件
## （重复调用幂等，便于确定性比对）。
static func force_move_to_hand(session: RefCounted, seat_id: int, card_ids: Array) -> bool:
	var player: RefCounted = session.store.player(seat_id)
	if player == null:
		return false
	var ok := true
	for card_id in card_ids:
		var instance: RefCounted = session.store.card(int(card_id))
		if instance == null:
			ok = false
			continue
		if instance.current_zone_id == player.hand_zone_id:
			# 已在该席位手牌区：置景目标已满足，不重复移动（保证同种子同输入日志一致）。
			continue
		var move: RefCounted = session.zones.move_cards(
			session.zones.make_request(
				instance.current_zone_id, player.hand_zone_id, [int(card_id)], &"test_setup", false
			)
		)
		if not move.ok:
			ok = false
	return ok


## 把牌从牌堆移入某席位的装备区（用于距离与攻击范围用例；装备效果本身属 F3）。
static func place_in_equipment(session: RefCounted, seat_id: int, card_id: int) -> bool:
	var player: RefCounted = session.store.player(seat_id)
	if player == null:
		return false
	var move: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, player.equipment_zone_id, [card_id], &"test_setup", true
		)
	)
	return move.ok


## 取某席位手牌中某牌名的第一个实体牌 ID；没有返回 -1。
static func first_hand_card_of(session: RefCounted, seat_id: int, definition_id: StringName) -> int:
	var player: RefCounted = session.store.player(seat_id)
	if player == null:
		return -1
	for card_id in session.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = session.store.card(card_id)
		if instance != null and instance.definition_id == definition_id:
			return card_id
	return -1


## 取某席位手牌中全部某牌名的实体牌 ID（升序）。
static func hand_card_ids_of(session: RefCounted, seat_id: int, definition_id: StringName) -> Array:
	var player: RefCounted = session.store.player(seat_id)
	var result: Array = []
	if player == null:
		return result
	for card_id in session.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = session.store.card(card_id)
		if instance != null and instance.definition_id == definition_id:
			result.append(card_id)
	result.sort()
	return result


## 生成对当前待答请求的答复字典（request_id 与 revision 由当前请求填充）。
static func answer(session: RefCounted, payload: Dictionary) -> Dictionary:
	var request: RefCounted = session.pending_request()
	var result: Dictionary = payload.duplicate(true)
	if request != null:
		result["request_id"] = String(request.request_id)
		result["revision"] = int(session.state.revision)
	return result


## 在当前请求下选择「使用某张牌 + 目标」。
static func use_card_answer(session: RefCounted, card_id: int, targets: Array) -> Dictionary:
	return answer(session, {
		"kind": "CHOOSE_ACTION",
		"action_kind": "use_card",
		"card_id": card_id,
		"card_ids": [card_id],
		"targets": Array(targets),
	})


## 在当前请求下结束出牌阶段 / 放弃响应。
static func pass_answer(session: RefCounted) -> Dictionary:
	return answer(session, {"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true})


## 在当前请求下打出 / 使用一批牌；空数组表示放弃（响应窗口或濒死救援的放弃）。
static func cards_answer(session: RefCounted, card_ids: Array) -> Dictionary:
	var payload := {"kind": "CHOOSE_CARDS", "card_ids": Array(card_ids)}
	if card_ids.is_empty():
		payload["pass"] = true
	return answer(session, payload)


## 连续推进直到出现待答请求或对局结束；返回最后一次推进结果。
static func run_to_boundary(session: RefCounted, budget: int = -1) -> RefCounted:
	return session.advance(budget)


## 回合阶段的文本序列（从事件日志提取，用于断言六阶段顺序）。
## 同时以 TURN_STARTED 与 TURN_ENDED 为边界，保证每个回合的序列在回合结束时即封口。
static func phase_sequences_by_turn(session: RefCounted) -> Array:
	var turns: Array = []
	var current: Array = []
	var open := false
	for record in session.journal.events:
		var event_type := str(record.get("type", ""))
		if event_type == String(EventJournalScript.EVENT_TURN_STARTED):
			if open and not current.is_empty():
				turns.append(current)
			current = []
			open = true
		elif event_type == String(EventJournalScript.EVENT_PHASE_STARTED):
			current.append(int(record.get("phase", -1)))
		elif event_type == String(EventJournalScript.EVENT_TURN_ENDED):
			if not current.is_empty():
				turns.append(current)
			current = []
			open = false
	if not current.is_empty():
		turns.append(current)
	return turns


## 推进到边界；返回推进结果（不在此处判定失败，由调用方断言）。
static func resolve(session: RefCounted, budget: int = -1) -> RefCounted:
	return session.advance(budget)


## 把对局推进到当前回合角色的出牌阶段（保证存在进行中的回合）。
## 返回是否成功（true 表示当前待答请求是出牌阶段的 CHOOSE_ACTION）。
static func advance_to_play(session: RefCounted) -> bool:
	var advance: RefCounted = session.advance()
	var request: RefCounted = session.pending_request()
	if request == null:
		return false
	return str(request.context.get("phase", "")) == "PLAY"


## 经内核伤害帧造成伤害（测试置景：不适合经出牌阶段到达的场景）。
## p_health 为伤害前把目标压到的体力（用于精确构造濒死）。
static func damage_into_dying(
	session: RefCounted, dying_seat: int, p_health: int, source_seat_id: int = 1,
	amount: int = 1
) -> RefCounted:
	session.store.player(dying_seat).health = p_health
	session.kernel.start_damage(
		source_seat_id, dying_seat, amount, CardEnums.DamageAttribute.NORMAL, &"test_damage"
	)
	return session.advance()


## 自动处理连续的濒死救援询问：
## prefer_seat 若持有桃则使用，否则放弃；遇到非濒死请求立即返回。
## 返回被询问过的席位序列（按实际询问顺序）。
static func drive_rescue(session: RefCounted, prefer_seat: int, limit: int = 20) -> Array:
	var asked: Array = []
	var guard := 0
	while guard < limit:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			break
		if request.kind_token() != "CHOOSE_CARDS":
			break
		if str(request.context.get("reason", "")) != "rescue_dying":
			break
		asked.append(int(request.seat_id))
		var candidates: Array = request.card_candidates
		var payload: Dictionary
		if int(request.seat_id) == prefer_seat and not candidates.is_empty():
			payload = cards_answer(session, [candidates[0]])
		else:
			payload = cards_answer(session, [])
		session.submit_decision(int(request.seat_id), payload)
		session.advance()
	return asked


## 当前帧栈的游标清单（自栈底到栈顶；用于断言插入结算后父帧游标保持不变）。
static func frame_cursors(session: RefCounted) -> Array:
	if session.kernel == null:
		return []
	return session.kernel.stack.cursor_list()


## 事件类型序列（按提交顺序）。
static func event_types(session: RefCounted) -> Array:
	var result: Array = []
	for record in session.journal.events:
		result.append(str(record.get("type", "")))
	return result


## 某个事件类型在日志中的出现次数。
static func event_count(session: RefCounted, event_type: StringName) -> int:
	return session.journal.by_type(event_type).size()


const CardEnums = preload("res://src/data/card_enums.gd")
