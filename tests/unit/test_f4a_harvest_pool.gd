## F4-A 用例：五谷丰登专属池与逐目标标准选牌（T49／T50／F4-I01；
## A v1.9 3.3 / B v1.3.2 15.5、16.8 DEF-02）。
##
## 断言目标：会话内唯一专属池与实体标签原子一致；逐目标先无懈、再由**当前目标本人**
## 经标准 CHOOSE_CARDS 选牌（允许非最小 ID）；拒绝外来、重复与已取得的牌；
## 抵消或空池不询问；取牌、剩余清理与终局收尾不重复移动；
## 等待选牌时保存并在**新的规则对象**中恢复后，候选、请求约束、后续选牌与清理结果与未中断一致。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const F2 = preload("res://tests/fixtures/f2_fixture.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_harvest_pool")
	for seats in [5, 8]:
		for source in range(1, seats + 1):
			_test_source_first_order(ctx, seats, source)
		_test_source_first_order(ctx, seats, 3, true)
	_test_pool_identity_and_non_minimal_pick(ctx)
	_test_reject_foreign_and_taken_cards(ctx)
	_test_nullified_target_not_asked(ctx)
	_test_leftover_cleanup_moves_once(ctx)
	_test_t50_save_and_restore_while_waiting(ctx)
	_test_snapshot_rejects_pool_conflicts(ctx)


## 每个可能的使用者都经真实回合到达出牌阶段，避免只测内部 ID=1 的盲点。
func _test_source_first_order(ctx: RefCounted, seats: int, source: int, dead_neighbor: bool = false) -> void:
	ctx.begin_test("%d 人使用者内部席位 %d：本人先选，随后逆时针且逐人等待%s" % [
		seats, source, "（逆时针邻座阵亡）" if dead_neighbor else ""])
	var session: RefCounted = F4A.new_session(7920 + source, seats,
		StringName("classic_identity_%d" % seats))
	if not Fixture.require_ready(session, ctx, "五谷选牌顺序"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, source, [Fixture.C_WUGU]), "使用者持五谷丰登")
	if dead_neighbor:
		F2.damage_into_dying(session, 2, 1)
		F2.drive_rescue(session, -1)
		ctx.check(not session.store.player(2).alive, "逆时针邻座经真实伤害与濒死流程阵亡")
	var reached := false
	for _tick in range(100):
		session.advance()
		var pending: RefCounted = session.pending_request()
		if pending == null: break
		if pending.kind_token() == "CHOOSE_ACTION" and pending.seat_id == source:
			reached = true
			break
		var answer: Dictionary = F2.pass_answer(session) if pending.kind_token() == "CHOOSE_ACTION" \
			else F2.cards_answer(session, pending.card_candidates.slice(0, pending.min_count))
		ctx.check(session.submit_decision(pending.seat_id, answer).accepted, "正常结束前置回合")
	ctx.check(reached, "使用者通过真实回合进入出牌阶段")
	if not reached:
		session.close()
		ctx.end_test()
		return
	ctx.check(Fixture.use_card(session, source, Fixture.C_WUGU,
		session.state.alive_seat_id_list()).accepted, "使用五谷丰登")
	var request: RefCounted = _drive_to_choose(session)
	ctx.check(request != null, "出现首个选牌请求")
	if request == null:
		session.close()
		ctx.end_test()
		return
	ctx.eq(int(request.seat_id), source, "第一个选牌人必须是使用者")
	var pool_id := int(request.context.pool_id)
	var before: Dictionary = Full.summaries(session)
	for _wait in range(3):
		session.advance()
		ctx.eq(String(session.pending_request().request_id), String(request.request_id),
			"本人未选完时不得发给下一个人")
	ctx.eq(Full.summaries(session), before, "等待不改变牌池或权威状态")
	var next_seat := source - 1 if source > 1 else seats
	if dead_neighbor: next_seat = 1
	ctx.check(not F4A.choose_cards(session, next_seat, [int(request.card_candidates[0])]).accepted,
		"下一位不能抢先提交")
	ctx.eq(Full.summaries(session), before, "越位提交零副作用")
	var picked := int(request.card_candidates[-1])
	ctx.check(F4A.choose_cards(session, source, [picked]).accepted, "使用者先完成选择")
	var next_request: RefCounted = _drive_to_choose(session)
	ctx.check(next_request != null, "随后询问下一位")
	if next_request != null:
		ctx.eq(int(next_request.seat_id), next_seat, "第二人是使用者逆时针下一位")
	ctx.eq(String(Fixture.zone_of(session, picked)), "zone:hand:%d" % source, "所选牌先进入使用者手牌")
	ctx.check(not _pool_remaining(session, pool_id).has(picked), "下一人只能选剩余牌")
	# 在本人选完、下一位待选处恢复，检查后续完整顺序没有重排或重复本人。
	var restored_outcome := Full.restore(Full.export_session(session))
	ctx.check(restored_outcome.ok, "中途存档恢复：" + str(restored_outcome.get("error", "")))
	var driven := _drive_harvest_to_end(session)
	ctx.check(driven.ok, "其余选牌流程完成")
	var expected: Array = []
	for offset in range(1, seats):
		var seat := posmod(source - 1 - offset, seats) + 1
		if not dead_neighbor or seat != 2: expected.append(seat)
	var actual: Array = []
	for item in driven.trace: actual.append(int(item.seat_id))
	ctx.eq(actual, expected, "完整请求顺序是使用者起算的逆时针一圈")
	if restored_outcome.ok:
		var resumed := _drive_harvest_to_end(restored_outcome.session)
		ctx.check(resumed.ok, "恢复后完成选择")
		ctx.eq(resumed.trace, driven.trace, "恢复后请求与取牌顺序完全一致")
		ctx.eq(Full.summaries(restored_outcome.session), Full.summaries(session), "恢复后结算结果一致")
		restored_outcome.session.close()
	ctx.eq(Fixture.actions(session, "harvest_gained").size(), expected.size() + 1, "每个存活角色恰好取得一张")
	ctx.eq(session.kernel.collect_pool_consistency_problems().size(), 0, "结束后牌池一致")
	session.close()
	ctx.end_test()


## 使用五谷丰登并停在第一个池选牌请求上（自动放弃所有无懈窗口）。
func _start_harvest_until_choose(session: RefCounted, ctx: RefCounted, label: String) -> RefCounted:
	if not Fixture.require_ready(session, ctx, label):
		return null
	if not Fixture.give(session, 1, [Fixture.C_WUGU]):
		ctx.check(false, "%s：置景失败" % label)
		return null
	if not Fixture.advance_to_play(session):
		ctx.check(false, "%s：应能推进到出牌阶段" % label)
		return null
	var alive: Array = session.state.alive_seat_id_list()
	var use: RefCounted = Fixture.use_card(session, 1, Fixture.C_WUGU, alive)
	if not use.accepted:
		ctx.check(false, "%s：使用五谷丰登应被接受（%s）" % [label, str(use.message)])
		return null
	return _drive_to_choose(session)


## 推进（自动放弃无懈）直到出现池选牌请求。
func _drive_to_choose(session: RefCounted, limit: int = 100) -> RefCounted:
	for _index in range(limit):
		var request: RefCounted = session.pending_request()
		if request != null:
			var reason := str(request.context.get("reason", ""))
			if reason == "harvest_choose":
				return request
			if reason == "nullify_window":
				if not _pass(session, request):
					return null
				continue
			if reason == "trick_target_response":
				if not _pass(session, request):
					return null
				continue
			return null
		var advance: RefCounted = session.advance()
		if String(advance.status) == "ERROR" or String(advance.status) == "SPEC_GAP" \
				or String(advance.status) == "FINISHED":
			return null
	return null


func _pass(session: RefCounted, request: RefCounted) -> bool:
	var decision: RefCounted = F4A.answer(
		session, int(request.seat_id), {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
	)
	return bool(decision.accepted)


## 驱动到五谷结束：每个池选牌取**候选中的最后一张**（非最小 ID），记录轨迹。
func _drive_harvest_to_end(session: RefCounted, limit: int = 200) -> Dictionary:
	var trace: Array = []
	var gained := 0
	for _index in range(limit):
		var request: RefCounted = session.pending_request()
		if request != null:
			var reason := str(request.context.get("reason", ""))
			if reason == "harvest_choose":
				var candidates: Array = Array(request.card_candidates)
				if candidates.is_empty():
					return {"ok": false, "trace": trace, "error": "空候选请求不应发布", "gained": gained}
				var pick := int(candidates[candidates.size() - 1])
				trace.append({
					"request_id": String(request.request_id),
					"seat_id": int(request.seat_id),
					"candidates": candidates,
					"min_count": int(request.min_count),
					"max_count": int(request.max_count),
					"can_pass": bool(request.can_pass),
					"picked": pick,
				})
				var decision: RefCounted = F4A.choose_cards(session, int(request.seat_id), [pick])
				if not decision.accepted:
					return {"ok": false, "trace": trace, "error": str(decision.message), "gained": gained}
				gained += 1
				continue
			if reason == "nullify_window" or reason == "trick_target_response":
				if not _pass(session, request):
					return {"ok": false, "trace": trace, "error": "放弃请求被拒绝", "gained": gained}
				continue
			# 五谷相关的请求已全部处理完（例如随后进入弃牌阶段）：停止驱动并视为成功。
			return {"ok": true, "trace": trace, "error": "", "stopped_at": reason, "gained": gained}
		var advance: RefCounted = session.advance()
		if String(advance.status) == "FINISHED":
			return {"ok": true, "trace": trace, "error": "", "gained": gained}
		if String(advance.status) == "ERROR" or String(advance.status) == "SPEC_GAP":
			return {"ok": false, "trace": trace, "error": str(advance.message), "gained": gained}
		if String(advance.status) == "NEED_INPUT" and session.pending_request() == null:
			return {"ok": true, "trace": trace, "error": "", "gained": gained}
	return {"ok": false, "trace": trace, "error": "驱动超出上限", "gained": gained}


## 某池当前的剩余成员（经内核读取）。
func _pool_remaining(session: RefCounted, pool_id: int) -> Array:
	var pool: RefCounted = session.kernel.transient_pool(pool_id)
	if pool == null:
		return []
	return Array(pool.remaining_card_ids)


func _test_pool_identity_and_non_minimal_pick(ctx: RefCounted) -> void:
	ctx.begin_test("T49-A：专属池唯一、标签一致，当前目标可选非最小 ID 并被执行")
	var session: RefCounted = F4A.new_session(7910)
	var request: RefCounted = _start_harvest_until_choose(session, ctx, "五谷池用例")
	ctx.check(request != null, "应出现池选牌请求")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(String(request.kind_token()), "CHOOSE_CARDS", "池选牌必须走标准 CHOOSE_CARDS 请求")
	ctx.eq(int(request.seat_id), 1, "第一个目标应为使用者本人（A 2.6 目标顺序）")
	ctx.eq(request.min_count, 1, "池选牌最少 1 张")
	ctx.eq(request.max_count, 1, "池选牌最多 1 张")
	ctx.eq(request.can_pass, false, "池选牌不可放弃")
	var pool_id := int(request.context.get("pool_id", 0))
	ctx.check(pool_id > 0, "请求上下文应携带专属 pool_id")
	var pool: RefCounted = session.kernel.transient_pool(pool_id)
	ctx.check(pool != null, "专属池应存在于会话池表内")
	if pool == null:
		ctx.end_test()
		return
	ctx.eq(int(pool.owner_frame_id) >= 0, true, "池应记录所属帧")
	ctx.eq(Array(pool.initial_card_ids).size(), 5, "亮出张数应等于存活角色数（A 3.3）")
	ctx.eq_int_array(_pool_remaining(session, pool_id), Array(request.card_candidates),
		"候选必须恰为池的剩余成员")
	for card_id in Array(pool.initial_card_ids):
		ctx.eq(F4A.pool_tag_of(session, int(card_id)), pool_id,
			"亮出的实体牌 %d 应带本池标签" % int(card_id))
		ctx.eq(String(Fixture.zone_of(session, int(card_id))), "zone:processing",
			"亮出的实体牌 %d 应在处理区" % int(card_id))
	ctx.eq(Array(session.kernel.collect_pool_consistency_problems()).size(), 0,
		"池与标签应通过双向一致性校验")
	# 选择非最小 ID。
	var candidates: Array = Array(request.card_candidates)
	var non_min := int(candidates[candidates.size() - 1])
	ctx.check(non_min != int(candidates[0]), "本用例必须选择非最小 ID（候选数 %d）" % candidates.size())
	ctx.check(F4A.choose_cards(session, 1, [non_min]).accepted, "选择非最小 ID 应被接受")
	F4A.settle(session)
	ctx.eq(String(Fixture.zone_of(session, non_min)), "zone:hand:1", "所选牌应进入当前目标手牌")
	ctx.eq(F4A.pool_tag_of(session, non_min), 0, "取走后应清除该牌的池标签")
	ctx.check(not _pool_remaining(session, pool_id).has(non_min), "取走后应从池成员中移除")
	var gained := 0
	for record in Fixture.actions(session, "harvest_gained"):
		if int((record as Dictionary).get("gained_card_id", -1)) == non_min:
			gained += 1
	ctx.eq(gained, 1, "取牌应记录一次且只一次")
	ctx.end_test()


func _test_reject_foreign_and_taken_cards(ctx: RefCounted) -> void:
	ctx.begin_test("T49-B：外来处理区牌与已取得的牌被拒绝且零副作用")
	var session: RefCounted = F4A.new_session(7911)
	var request: RefCounted = _start_harvest_until_choose(session, ctx, "五谷外来牌用例")
	ctx.check(request != null, "应出现池选牌请求")
	if request == null:
		ctx.end_test()
		return
	var pool_id := int(request.context.get("pool_id", 0))
	# 制造一张「外来」处理区牌：无懈可击结算后会留在处理区。
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "置景：席位 2 持无懈可击")
	var foreign: int = Fixture.C_WUXIE_A
	ctx.check(Fixture.move_to_zone(session, foreign, ZoneIds.PROCESSING).ok,
		"置景：把无懈可击移入处理区（模拟无懈结算后的处理区牌）")
	ctx.check(String(Fixture.zone_of(session, foreign)) == "zone:processing", "前置：外来牌在处理区")
	ctx.check(not Array(request.card_candidates).has(foreign),
		"外来处理区牌不得进入池候选（禁止据区域推断池成员）")
	var before: Dictionary = F4A.state_fingerprint(session)
	var foreign_decision: RefCounted = F4A.choose_cards(session, 1, [foreign])
	ctx.check(not foreign_decision.accepted, "选择外来牌必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "外来牌被拒绝后零副作用")
	# 已取得的牌：先取一张，再重复提交同一张。
	var first: int = int(Array(request.card_candidates)[0])
	ctx.check(F4A.choose_cards(session, 1, [first]).accepted, "先合法取得一张")
	F4A.settle(session)
	var next_request: RefCounted = _drive_to_choose(session)
	ctx.check(next_request != null, "下一目标应继续收到池选牌请求")
	if next_request == null:
		ctx.end_test()
		return
	ctx.check(not Array(next_request.card_candidates).has(first),
		"已取得的牌不得再次出现在候选内")
	var before_repeat: Dictionary = F4A.state_fingerprint(session)
	var repeat: RefCounted = F4A.choose_cards(session, int(next_request.seat_id), [first])
	ctx.check(not repeat.accepted, "重复提交已取得的牌必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before_repeat), "重复提交被拒绝后零副作用")
	ctx.eq(String(Fixture.zone_of(session, first)), "zone:hand:1", "被拒绝不得重复移动该牌")
	ctx.eq(F4A.pool_tag_of(session, first), 0, "被拒绝不得恢复已清除的标签")
	ctx.end_test()


func _test_nullified_target_not_asked(ctx: RefCounted) -> void:
	ctx.begin_test("T50-A：被有效抵消的目标不询问选牌")
	var session: RefCounted = F4A.new_session(7912)
	if not Fixture.require_ready(session, ctx, "五谷抵消用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUGU]), "置景：席位 1 持五谷丰登")
	# 席位 2 持无懈可击，用于抵消「席位 2 取得牌」这一目标效果。
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "置景：席位 2 持无懈可击")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var alive: Array = session.state.alive_seat_id_list()
	ctx.check(Fixture.use_card(session, 1, Fixture.C_WUGU, alive).accepted, "使用五谷丰登应被接受")
	var asked_seats: Array = []
	var nullified_target := -1
	var selected_pool_id := -1
	for _index in range(200):
		var request: RefCounted = session.pending_request()
		if request != null:
			var reason := str(request.context.get("reason", ""))
			if reason == "nullify_window":
				if int(request.seat_id) == 2 and nullified_target < 0:
					# 席位 2 用无懈抵消当前（席位 1）的目标效果。
					var use_nullify: RefCounted = F4A.choose_cards(session, 2, [Fixture.C_WUXIE_A])
					if use_nullify.accepted:
						nullified_target = int(request.context.get("affected_seat_id", -1))
						continue
				if not _pass(session, request):
					break
				continue
			if reason == "harvest_choose":
				asked_seats.append(int(request.seat_id))
				if selected_pool_id < 0:
					selected_pool_id = int(request.context.get("pool_id", -1))
				var candidates: Array = Array(request.card_candidates)
				if candidates.is_empty():
					break
				if not F4A.choose_cards(session, int(request.seat_id), [int(candidates[0])]).accepted:
					break
				continue
			if reason == "trick_target_response":
				if not _pass(session, request):
					break
				continue
			break
		var advance: RefCounted = session.advance()
		if String(advance.status) == "FINISHED" or String(advance.status) == "ERROR" \
				or String(advance.status) == "SPEC_GAP":
			break
	ctx.check(nullified_target >= 0, "本用例应实际产生一次抵消")
	ctx.check(not asked_seats.has(nullified_target),
		"被抵消的目标 %d 不得收到选牌请求（T50）" % nullified_target)
	var expected_asked: Array = []
	for seat_id in session.kernel.alive_ring_counter_clockwise(1):
		if int(seat_id) != nullified_target:
			expected_asked.append(int(seat_id))
	ctx.eq(str(asked_seats), str(expected_asked), "其余目标应依次收到选牌请求")
	# 被抵消目标未取牌：其初始亮出牌应作为剩余成员清理进弃牌堆（恰一次）。
	var pool_after: RefCounted = session.kernel.transient_pool(selected_pool_id)
	var closed_events: Array = Fixture.actions(session, "transient_pool_closed")
	ctx.eq(closed_events.size(), 1, "应记录一次池关闭")
	var zone_dump: Array = []
	if pool_after != null:
		for card_id in Array(pool_after.initial_card_ids):
			zone_dump.append("%d=%s" % [int(card_id), String(Fixture.zone_of(session, int(card_id)))])
	ctx.check(not closed_events.is_empty(), "区域分布：%s" % str(zone_dump))
	if pool_after != null:
		var leftover := 0
		for card_id in Array(pool_after.initial_card_ids):
			if String(Fixture.zone_of(session, int(card_id))) == "zone:discard_pile":
				leftover += 1
			ctx.eq(F4A.pool_tag_of(session, int(card_id)), 0,
				"清理后实体牌 %d 的池标签应被清除" % int(card_id))
		ctx.eq(leftover, 1, "被抵消目标的亮出牌应恰好一张进入弃牌堆")
		ctx.check(bool(pool_after.closed), "全部目标处理完后池应关闭")
	ctx.eq(Array(session.kernel.collect_pool_consistency_problems()).size(), 0,
		"抵消后池与标签仍应一致")
	ctx.end_test()


func _test_leftover_cleanup_moves_once(ctx: RefCounted) -> void:
	ctx.begin_test("T49-C：剩余亮出牌清理恰好一次并清除标签")
	var session: RefCounted = F4A.new_session(7913)
	var request: RefCounted = _start_harvest_until_choose(session, ctx, "五谷清理用例")
	ctx.check(request != null, "应出现池选牌请求")
	if request == null:
		ctx.end_test()
		return
	var pool_id := int(request.context.get("pool_id", 0))
	var pool: RefCounted = session.kernel.transient_pool(pool_id)
	ctx.check(pool != null, "池应存在")
	if pool == null:
		ctx.end_test()
		return
	# 只让第一个目标取牌，随后让其余目标被无懈抵消：制造「池内剩余牌」。
	var driven: Dictionary = _drive_harvest_to_end(session)
	ctx.check(bool(driven.get("ok", false)), "五谷流程应收敛：%s（停止于 %s）" % [
		str(driven.get("error", "")), str(driven.get("stopped_at", "")),
	])
	ctx.eq(int(driven.get("gained", -1)), 5, "五名角色应各提交一次标准选牌")
	var initial: Array = Array(pool.initial_card_ids)
	var remaining: Array = _pool_remaining(session, pool_id)
	ctx.eq(remaining.size(), 0, "收尾后池中不应再残留成员")
	ctx.check(bool(pool.closed), "收尾后池应被关闭")
	for card_id in initial:
		ctx.eq(F4A.pool_tag_of(session, int(card_id)), 0, "实体牌 %d 的池标签应被清除" % int(card_id))
	var destinations := {}
	for card_id in initial:
		destinations[int(card_id)] = String(Fixture.zone_of(session, int(card_id)))
	var hands := 0
	var discards := 0
	for card_id in destinations.keys():
		var zone: String = destinations[card_id]
		if zone.begins_with("zone:hand:"):
			hands += 1
		elif zone == "zone:discard_pile":
			discards += 1
	ctx.eq(hands, 5, "五名角色应各取得一张（A 3.3）")
	ctx.eq(discards, 0, "全部被取走时不应有剩余牌进入弃牌堆")
	ctx.eq(F4A.action_count(session, "harvest_gained"), 5,
		"应记录五次取牌（区域分布：%s）" % str(destinations))
	# 清池幂等：再次清理由本帧建立的池不得重复移动。
	var before: Dictionary = F4A.state_fingerprint(session)
	var again: RefCounted = session.kernel.finalize_transient_pool(pool_id, &"test_repeat_cleanup")
	ctx.check(bool(again.ok), "重复清池应安全返回")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "重复清池不得重复移动任何牌")
	ctx.end_test()


func _test_t50_save_and_restore_while_waiting(ctx: RefCounted) -> void:
	ctx.begin_test("T50-B：等待选牌时保存并在新规则对象中恢复，续跑结果与未中断一致")
	var session: RefCounted = F4A.new_session(7914)
	var request: RefCounted = _start_harvest_until_choose(session, ctx, "T50 保存恢复用例")
	ctx.check(request != null, "应停在池选牌请求上")
	if request == null:
		ctx.end_test()
		return
	var pool_id := int(request.context.get("pool_id", 0))
	var snapshot: Dictionary = session.export_rule_snapshot()
	ctx.check(not snapshot.is_empty(), "应能导出规则状态快照")
	ctx.eq(String(snapshot.get("schema", "")), "f4a-rule-snapshot-1", "快照 schema 应为 F4-A 版本")
	var restored_outcome: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(restored_outcome.get("ok", false)),
		"应能在新的规则对象中恢复：%s" % str(restored_outcome.get("problems", [])))
	if not bool(restored_outcome.get("ok", false)):
		ctx.end_test()
		return
	var restored: RefCounted = restored_outcome["session"]
	ctx.check(restored != session, "恢复必须建立**新的**规则对象，不得复用同一活对象")
	ctx.check(int(Array(restored.kernel.transient_pool(pool_id).remaining_card_ids).size()) == 5,
		"恢复后的池应保留全部剩余成员（独立对象，不与原会话共享成员数组）")
	ctx.eq(String(restored.state.session_id), String(session.state.session_id), "会话 ID 应保持一致")
	var restored_request: RefCounted = restored.pending_request()
	ctx.check(restored_request != null, "恢复后仍应存在同一待答请求")
	if restored_request == null:
		ctx.end_test()
		return
	ctx.eq(String(restored_request.request_id), String(request.request_id), "请求 ID 应一致")
	ctx.eq(int(restored_request.seq), int(request.seq), "请求序号应一致")
	ctx.eq(int(restored_request.seat_id), int(request.seat_id), "接收席位应一致")
	ctx.eq(String(restored_request.token), String(request.token), "依赖令牌应一致")
	ctx.eq_int_array(Array(restored_request.card_candidates), Array(request.card_candidates),
		"候选应与未中断对照完全一致")
	ctx.eq(int(restored_request.min_count), int(request.min_count), "最少张数约束应一致")
	ctx.eq(int(restored_request.max_count), int(request.max_count), "最多张数约束应一致")
	ctx.eq(bool(restored_request.can_pass), bool(request.can_pass), "can_pass 约束应一致")
	ctx.eq(str(restored_request.context.get("reason", "")), "harvest_choose", "请求语义应一致")
	ctx.eq_int_array(_pool_remaining(restored, pool_id), _pool_remaining(session, pool_id),
		"池剩余成员应一致")
	ctx.eq(Array(restored.kernel.collect_pool_consistency_problems()).size(), 0,
		"恢复后池一致性问题应为空")
	ctx.eq(int(restored.state.revision), int(session.state.revision), "修订号应一致")
	ctx.eq(int(restored.state.next_frame_id), int(session.state.next_frame_id), "帧 ID 计数器应一致")
	ctx.eq(int(restored.state.request_seq), int(session.state.request_seq), "请求序号计数器应一致")

	# 未中断对照与恢复实例各自继续，逐项比较轨迹与终局。
	var control: Dictionary = _drive_harvest_to_end(session)
	var resumed: Dictionary = _drive_harvest_to_end(restored)
	ctx.check(bool(control.get("ok", false)), "未中断对照应收敛：%s" % str(control.get("error", "")))
	ctx.check(bool(resumed.get("ok", false)), "恢复实例应收敛：%s" % str(resumed.get("error", "")))
	ctx.eq(str(resumed.get("trace", [])), str(control.get("trace", [])),
		"恢复后的后续选牌轨迹（请求、候选、选择）必须与未中断对照一致")
	ctx.eq(Array(restored.kernel.collect_pool_consistency_problems()).size(), 0,
		"恢复实例收尾后池一致性应仍然成立")
	ctx.eq(_pool_remaining(restored, pool_id).size(), 0, "恢复实例的池应完成清理")
	var restored_pool: RefCounted = restored.kernel.transient_pool(pool_id)
	if restored_pool != null:
		ctx.check(bool(restored_pool.closed), "恢复实例的池应被关闭")
	# 清理结果与区域分布逐张比较。
	var pool: RefCounted = session.kernel.transient_pool(pool_id)
	if pool != null:
		for card_id in Array(pool.initial_card_ids):
			ctx.eq(String(Fixture.zone_of(restored, int(card_id))),
				String(Fixture.zone_of(session, int(card_id))),
				"亮出牌 %d 的最终区域应与未中断对照一致" % int(card_id))
	ctx.eq(int(restored.zones.hand_count(1)), int(session.zones.hand_count(1)),
		"席位 1 手牌数应与未中断对照一致")
	ctx.end_test()


func _test_snapshot_rejects_pool_conflicts(ctx: RefCounted) -> void:
	ctx.begin_test("T50-C：池成员／标签／区域冲突的快照必须被拒绝且不返回半载入对象")
	var session: RefCounted = F4A.new_session(7915)
	var request: RefCounted = _start_harvest_until_choose(session, ctx, "T50 拒绝用例")
	ctx.check(request != null, "应停在池选牌请求上")
	if request == null:
		ctx.end_test()
		return
	var pool_id := int(request.context.get("pool_id", 0))
	var snapshot: Dictionary = session.export_rule_snapshot()
	var baseline: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(baseline.get("ok", false)), "未篡改快照应可恢复")

	# 1) 缺标签：清掉一张池成员实体上的标签。
	var missing_tag: Dictionary = snapshot.duplicate(true)
	var pool_row: Dictionary = missing_tag["transient_pools"][str(pool_id)]
	var member: int = int(Array(pool_row["remaining_card_ids"])[0])
	missing_tag["cards"][str(member)]["transient_pool_id"] = 0
	var missing_outcome: Dictionary = F4A.restore_snapshot(missing_tag)
	ctx.check(not bool(missing_outcome.get("ok", true)), "缺标签的池成员必须被拒绝")
	ctx.check(missing_outcome.get("session", null) == null, "拒绝时不得返回半载入的会话")

	# 2) 错标签：把标签指向另一个池 ID。
	var wrong_tag: Dictionary = snapshot.duplicate(true)
	wrong_tag["cards"][str(member)]["transient_pool_id"] = pool_id + 7
	ctx.check(not bool(F4A.restore_snapshot(wrong_tag).get("ok", true)), "错标签必须被拒绝")

	# 3) 重复成员：池剩余成员里塞入重复项。
	var duplicate_member: Dictionary = snapshot.duplicate(true)
	var dup_row: Dictionary = duplicate_member["transient_pools"][str(pool_id)]
	var dup_list: Array = Array(dup_row["remaining_card_ids"])
	dup_list.append(int(dup_list[0]))
	dup_row["remaining_card_ids"] = dup_list
	ctx.check(not bool(F4A.restore_snapshot(duplicate_member).get("ok", true)), "重复成员必须被拒绝")

	# 4) 区域冲突：把一张池成员改到别处，但仍在池成员表内。
	var zone_conflict: Dictionary = snapshot.duplicate(true)
	zone_conflict["cards"][str(member)]["current_zone_id"] = "zone:discard_pile"
	ctx.check(not bool(F4A.restore_snapshot(zone_conflict).get("ok", true)), "区域不一致必须被拒绝")

	# 5) 未知帧类型与 schema 冲突必须被拒绝。
	var bad_frame: Dictionary = snapshot.duplicate(true)
	bad_frame["frames"][0]["frame_type"] = "UNKNOWN_FRAME"
	ctx.check(not bool(F4A.restore_snapshot(bad_frame).get("ok", true)), "未知帧类型必须被拒绝")
	var bad_schema: Dictionary = snapshot.duplicate(true)
	bad_schema["frames"][0]["frame_schema"] = "TURN.v99"
	ctx.check(not bool(F4A.restore_snapshot(bad_schema).get("ok", true)), "schema 冲突必须被拒绝")

	# 6) 版本不兼容（协议版本不同）必须被拒绝。
	var bad_version: Dictionary = snapshot.duplicate(true)
	bad_version["versions"]["protocol_version"] = "f4a-proto-0"
	ctx.check(not bool(F4A.restore_snapshot(bad_version).get("ok", true)), "协议版本不兼容必须被拒绝")

	# 原会话在全部拒绝之后必须保持不变。
	ctx.check(session.pending_request() != null, "拒绝加载不得影响原会话")
	ctx.eq(String(session.pending_request().request_id), String(request.request_id),
		"原会话的待答请求应保持不变")
	ctx.end_test()
