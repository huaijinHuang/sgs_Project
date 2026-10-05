## F4-A 测试夹具：为 T43～T50 / F4-I01～I05 提供真实状态的置景与驱动助手。
##
## 约束（与 F3 夹具一致）：
##   - 只用公开规则入口驱动（submit_decision / advance），不让牌效脚本代替玩家选择；
##   - 置景通过真实区域移动完成，不直接改写区域列表以外的权威状态；
##   - 空牌堆场景用真实移牌把主牌堆与弃牌堆都清空（两堆皆空），不使用「跳过」开关。
extends RefCounted

const F3Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

## 场外承接区来源标识（测试专用；只用于把牌移出两堆，不参与任何规则）。
const SINK_SOURCE := &"f4a_pile_sink"


## 建立测试会话（转发 F3 夹具：固定身份布局、不发起始手牌）。
static func new_session(
	seed_value: int, seat_count: int = 5, mode_id: StringName = &"classic_identity_5"
) -> RefCounted:
	return F3Fixture.new_session(seed_value, seat_count, mode_id)


## 一次批量移动某区域的全部牌到目标区域（真实区域提交；返回移动结果）。
static func move_zone_contents(
	session: RefCounted, from_zone_id: StringName, to_zone_id: StringName, reason: StringName
) -> RefCounted:
	var batch: Array = []
	for card_id in session.zones.cards_in(from_zone_id):
		batch.append(int(card_id))
	if batch.is_empty():
		return session.zones.make_empty_success(from_zone_id, reason)
	return session.zones.move_cards(session.zones.make_request(
		from_zone_id, to_zone_id, batch, reason, false
	))


## 把主牌堆与弃牌堆全部移入场外承接区，制造「两堆皆空」（T43／T44 的前置）。
## 返回承接区 ID。已存在的承接区复用。
static func empty_both_piles(session: RefCounted) -> StringName:
	var sink_id: StringName = ZoneIds.out_of_game(SINK_SOURCE)
	if session.store.zone(sink_id) == null:
		session.store.create_out_of_game_zone(SINK_SOURCE)
	move_zone_contents(session, ZoneIds.MAIN_DECK, sink_id, &"f4a_empty_deck")
	move_zone_contents(session, ZoneIds.DISCARD_PILE, sink_id, &"f4a_empty_discard")
	return sink_id


## 把主牌堆全部移入弃牌堆（主牌堆空、弃牌堆非空：用于「先重洗再正常判定」的对照）。
static func drain_main_deck_to_discard(session: RefCounted) -> RefCounted:
	return move_zone_contents(
		session, ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, &"f4a_drain_to_discard"
	)


## 两堆是否皆空（断言前置用）。
static func both_piles_empty(session: RefCounted) -> bool:
	return session.store.zone(ZoneIds.MAIN_DECK).size() == 0 \
		and session.store.zone(ZoneIds.DISCARD_PILE).size() == 0


## 对当前待答请求提交语义答复；返回 DecisionResult。
static func answer(session: RefCounted, seat_id: int, payload: Dictionary) -> RefCounted:
	return session.submit_decision(seat_id, F2Fixture.answer(session, payload))


## 在某席位的池选牌请求下提交指定实体牌（CHOOSE_CARDS）。
static func choose_cards(session: RefCounted, seat_id: int, card_ids: Array) -> RefCounted:
	return answer(session, seat_id, {"kind": "CHOOSE_CARDS", "card_ids": Array(card_ids)})


## 在某席位的选项请求下提交选项（CHOOSE_OPTION / CONFIRM_SKILL）。
static func choose_option(
	session: RefCounted, seat_id: int, option: String, kind: String = "CHOOSE_OPTION"
) -> RefCounted:
	return answer(session, seat_id, {"kind": kind, "option": option})


## 推进直到出现指定 reason 的请求（最多 limit 步）；返回该请求或 null。
static func advance_until_reason(
	session: RefCounted, reason: String, limit: int = 200
) -> RefCounted:
	var guard := 0
	while guard < limit:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request != null and str(request.context.get("reason", "")) == reason:
			return request
		var advance: RefCounted = session.advance()
		if String(advance.status) == "FINISHED" or String(advance.status) == "ERROR" \
				or String(advance.status) == "SPEC_GAP":
			return null
		request = session.pending_request()
		if request != null and str(request.context.get("reason", "")) == reason:
			return request
	return null


## 在**没有待答请求**的前提下持续推进，直到出现待答请求或终局／错误（最多 limit 次）。
## 返回最后一次推进结果；出现待答请求时返回 null（交给调用方答复）。
static func settle(session: RefCounted, limit: int = 100) -> RefCounted:
	var last: RefCounted = null
	for _index in range(limit):
		if session.pending_request() != null:
			return null
		last = session.advance()
		if String(last.status) == "FINISHED" or String(last.status) == "ERROR" \
				or String(last.status) == "SPEC_GAP" or String(last.status) == "NEED_INPUT":
			return last
	return last


## 进入某席位出牌阶段（跳过其摸牌阶段，保证手牌可预期）。
static func enter_play_phase(session: RefCounted, seat_id: int) -> bool:
	return F3Fixture.advance_to_play(session)


## 事件动作计数（PHASE_ACTION 的 action 字段）。
static func action_count(session: RefCounted, action: String) -> int:
	return F3Fixture.actions(session, action).size()


## 某席位当前是否被标记跳过某阶段。
static func phase_skipped(session: RefCounted, seat_id: int, phase: int) -> bool:
	return session.kernel.phase_skipped(seat_id, phase)


## 池成员（用于断言池与处理区、标签三者一致）。
static func pool_of(session: RefCounted, pool_id: int) -> RefCounted:
	return session.kernel.transient_pool(pool_id)


## 处理区内某实体牌的池标签。
static func pool_tag_of(session: RefCounted, card_id: int) -> int:
	var instance: RefCounted = session.store.card(card_id)
	if instance == null:
		return -1
	return int(instance.transient_pool_id)


## 导入快照时的辅助：断言推进结果不是引擎错误／规格缺口。
static func advance_ok(result: RefCounted) -> bool:
	if result == null:
		return false
	var status := String(result.status)
	return status != "ERROR" and status != "SPEC_GAP"


## 快照导出／导入转发（T50）。
static func export_snapshot(session: RefCounted) -> Dictionary:
	return session.export_rule_snapshot()


static func restore_snapshot(snapshot: Dictionary) -> Dictionary:
	var session_script: GDScript = load("res://src/rules/state/game_session.gd")
	return session_script.restore_rule_snapshot(snapshot)


## 状态指纹（区域分布 + 修订号 + 待答请求 ID）：用于「零副作用」比对。
static func state_fingerprint(session: RefCounted) -> Dictionary:
	var zone_map := {}
	for zone_id in session.state.zone_id_list():
		zone_map[String(zone_id)] = Array(session.state.zone(StringName(zone_id)).card_ids)
	var request: RefCounted = session.pending_request()
	return {
		"revision": int(session.state.revision),
		"input_seq": int(session.state.input_seq),
		"request_seq": int(session.state.request_seq),
		"journal_size": session.journal.size(),
		"zones": zone_map,
		"pending_request_id": String(request.request_id) if request != null else "",
		"rng_state": int(session.rng.get_state()),
		"rng_calls": int(session.rng.get_call_count()),
	}
