## F3 普通锦囊测试（12 个牌名）—— 逐目标无懈、先无懈后目标响应、嵌套反无懈、
## 终局停止后续牌效与 A v1.8 附录 E 的 T31～T36／T38。
##
## 依据：A v1.8 2.6 第 4、5 步（每个目标的效果生效前分别建立无懈窗口；窗口从该锦囊使用者起
##       逆时针询问所有存活角色；先完整结算当前目标的无懈及嵌套，再询问其响应，随后牌效与
##       插入结算，才进入下一目标）／2.11（铁索连环）／2.12（后进先出）／3.3（全部普通锦囊）／
##       附录 E T31～T36、T38；B v1.2 14.1（效果作用域）／14.4（终局技术收尾）／14.5（借刀杀人）；
##       P-007 v1.1 变更 3、4、5；GAP-F3-005、GAP-F3-006。
##
## 覆盖牌名（12 个普通锦囊牌名）：
##   正常：wuxiekeji（无懈可击）、guohechaiqiao（过河拆桥）、tiesuolianhuan（铁索连环）、
##         shunshouqianyang（顺手牵羊）、wuzhongshengyou（无中生有）、juedou（决斗）、
##         nanmanruqin（南蛮入侵）、huogong（火攻）、jiedaosharen（借刀杀人）、
##         wugufengdeng（五谷丰登）、wanjianqifa（万箭齐发）、taoyuanjieyi（桃园结义）
##   边界：nanmanruqin（有效抵消跳过响应）、wanjianqifa（反无懈恢复窗口）、
##         guohechaiqiao（非目标角色保护当前目标）、jiedaosharen（被无懈后不出杀不交武器）、
##         tiesuolianhuan（双目标只抵消一个）、huogong（放弃同花色弃置无伤害）
##   嵌套：wanjianqifa（反无懈的嵌套窗口）、nanmanruqin（终局停止后续牌效）、
##         jiedaosharen（命令被抵消后的作用域恢复）
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const AdvanceResultScript = preload("res://src/rules/settlement/advance_result.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f3_tricks")
	_test_t31_t34_multitarget_windows_and_order(ctx)
	_test_aoe_response_cards_are_consumed(ctx)
	_test_t33_effective_nullify_skips_target_response(ctx)
	_test_t31_non_target_protects_current_target(ctx)
	_test_t32_counter_nullify_resumes_window(ctx)
	_test_t35_order_error_rejected(ctx)
	_test_t38_borrowed_sword_transfer_and_nullify(ctx)
	_test_borrowed_sword_forced_target(ctx)
	_test_borrowed_sword_slash_quota(ctx)
	_test_borrowed_sword_attacker_skills(ctx)
	_test_iron_chain_normal_and_single_nullify(ctx)
	_test_t36_terminal_stops_remaining_effects(ctx)
	_test_instant_tricks_draw_gain(ctx)
	_test_instant_tricks_heal_and_duel(ctx)
	_test_instant_tricks_fire_attack_and_harvest(ctx)
	_test_harvest_reveal_and_grant(ctx)
	_test_self_target_rule_restricted(ctx)


## T31／T34：多目标锦囊逐目标建立无懈窗口，每个原窗口从锦囊使用者起逆时针询问所有存活角色；
## 未轮到目标不提前处理；上一目标完整结算后才进入下一目标（A 2.6 / P-007 变更 4 第 1、2、5、6 条）。
## 覆盖牌名：nanmanruqin（南蛮入侵，正常：逐目标窗口＋出杀响应＋伤害）。
func _test_t31_t34_multitarget_windows_and_order(ctx: RefCounted) -> void:
	ctx.begin_test("T31/T34：南蛮逐目标无懈窗口从使用者起逆时针，且逐目标完整结算（A 2.6）")
	var session: RefCounted = Fixture.new_session(7501)
	if not Fixture.require_ready(session, ctx, "T31/T34 用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_NANMAN]), "测试置景：席位 1 持南蛮入侵")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_NANMAN, [2, 3, 4, 5]).accepted,
		"对全部其他角色使用南蛮入侵应被接受")
	var result: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	var asks: Array = result["asks"]
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "驱动应停在进入下一回合的第一个请求")
	# 每个目标各一轮：从使用者（席位 1）起逆时针 [1,5,4,3,2]。
	var expected_asks: Array = []
	for _target in [2, 3, 4, 5]:
		expected_asks.append_array([1, 5, 4, 3, 2])
	ctx.eq(str(Fixture.ask_seats(asks, "nullify_window")), str(expected_asks),
		"每个目标的窗口都应从锦囊使用者起逆时针询问全部存活角色（P-007 变更 4 第 5 条）")
	var contexts: Array = Fixture.ask_contexts(asks, "nullify_window")
	var anchors_ok := not contexts.is_empty()
	var affected_order: Array = []
	for context in contexts:
		var item: Dictionary = context
		if int(item.get("anchor_seat_id", -1)) != 1 or int(item.get("source_seat_id", -1)) != 1:
			anchors_ok = false
		if not bool(item.get("targets_empty", false)):
			anchors_ok = false
		if int(item.get("card_id", -1)) != Fixture.C_NANMAN:
			anchors_ok = false
		var affected := int(item.get("affected_seat_id", -1))
		if affected_order.is_empty() or int(affected_order[affected_order.size() - 1]) != affected:
			affected_order.append(affected)
	ctx.check(anchors_ok, "无懈询问的锚点与来源都应为原锦囊使用者，且角色目标列表为空（B 14.1）")
	ctx.eq(str(affected_order), str([5, 4, 3, 2]), "受影响目标应从使用者下家起逆时针逐个建立窗口")
	var begins: Array = Fixture.actions(session, "trick_target_begin")
	var begin_targets: Array = []
	for record in begins:
		begin_targets.append(int((record as Dictionary).get("target_seat_id", -1)))
	ctx.eq(str(begin_targets), str([5, 4, 3, 2]), "目标应按逆时针顺序逐个建立作用域")
	ctx.eq(str(Fixture.ask_seats(asks, "trick_target_response")), str([5, 4, 3, 2]),
		"未被有效抵消的目标都应收到出杀响应询问（P-007 变更 4 第 6 条）")
	# 每个目标：建立窗口 → 出杀响应 → 伤害，且上一目标伤害先于下一目标窗口。
	var order_ok := true
	var previous := -1
	for target in [5, 4, 3, 2]:
		var begin_index: int = Fixture.first_action_index_for_target(session, "trick_target_begin", int(target))
		var response_index: int = Fixture.first_request_index_for(session, "trick_target_response", int(target))
		var damage_index: int = Fixture.first_event_index_for_target(
			session, EventJournalScript.EVENT_DAMAGE_APPLIED, int(target)
		)
		if begin_index < 0 or response_index <= begin_index or damage_index <= response_index:
			order_ok = false
		if previous >= 0 and begin_index <= previous:
			order_ok = false
		previous = damage_index
	ctx.check(order_ok,
		"顺序应为 窗口 → 出杀响应 → 伤害，且上一目标完整结算后才进入下一目标")
	var first_window_5: int = Fixture.action_index_where(session, "nullify_ask", "affected_seat_id", 5)
	var first_window_4: int = Fixture.action_index_where(session, "nullify_ask", "affected_seat_id", 4)
	var damage_5: int = Fixture.first_event_index_for_target(
		session, EventJournalScript.EVENT_DAMAGE_APPLIED, 5
	)
	ctx.check(first_window_5 >= 0 and first_window_5 < damage_5 and damage_5 < first_window_4,
		"目标 4 的无懈窗口应在目标 5 完整结算之后才建立（未轮到目标不提前处理）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 4,
		"四名目标各应受到 1 点伤害")
	for target in [2, 3, 4, 5]:
		ctx.eq(int(session.store.player(int(target)).health), 3, "席位 %d 应失去 1 点体力" % int(target))
	ctx.end_test()


## 南蛮／万箭响应必须真实打出实体牌；仅记录 responded=true 会留下手牌并漏掉公共出牌事件。
func _test_aoe_response_cards_are_consumed(ctx: RefCounted) -> void:
	for seats in [5, 8]:
		for aoe in [Fixture.C_NANMAN, Fixture.C_WANJIAN]:
			ctx.begin_test("%d 人 AOE %d：响应消耗手牌并公开展示，未响应者受伤" % [seats, aoe])
			var session: RefCounted = Fixture.new_session(20261005, seats, StringName("classic_identity_%d" % seats))
			if not Fixture.require_ready(session, ctx, "AOE 实体响应"):
				ctx.end_test()
				continue
			ctx.check(Fixture.give(session, 1, [aoe]), "使用者持有 AOE")
			var responses: Array = []
			var response_ids: Array = []
			var variants := [&"sha", &"huosha", &"leisha"] if aoe == Fixture.C_NANMAN else [&"shan"]
			var used := {}
			for seat in range(2, seats):
				var ids: Array = Fixture.card_ids_of(variants[(seat - 2) % variants.size()])
				for id in ids:
					if used.has(id): continue
					used[id] = true
					ctx.check(Fixture.give(session, seat, [id]), "目标持有独立响应牌")
					responses.append({"seat": seat, "card_id": id})
					response_ids.append(id)
					break
			ctx.check(Fixture.advance_to_play(session), "进入出牌阶段")
			var targets: Array = []
			for seat in range(2, seats + 1): targets.append(seat)
			ctx.check(Fixture.use_card(session, 1, aoe, targets).accepted, "全体其他角色为目标")
			var expected_targets := targets.duplicate()
			expected_targets.reverse()
			responses.reverse()
			response_ids.reverse()
			var result := Fixture.auto(session, {"response_plan": responses, "stop_at_turn": 2})
			ctx.eq(result.stop_reason, "stop_at_turn", "AOE 完整结算后才能进入下一回合")
			ctx.eq(Fixture.ask_seats(result.asks, "trick_target_response"), expected_targets, "每位目标均有独立响应窗口")
			var events := Fixture.events(session, EventJournalScript.EVENT_CARD_RESPONDED)
			ctx.eq(events.size(), response_ids.size(), "每次出杀／出闪均生成一次公共响应事件")
			for index in range(response_ids.size()):
				var seat: int = int(seats) - 1 - index
				var id := int(response_ids[index])
				ctx.eq(session.store.card(id).current_zone_id, session.kernel.zone_discard_pile(), "响应牌经处理区进入弃牌堆")
				ctx.eq(session.kernel.hand_count(seat), 0, "响应者确实少一张手牌")
				ctx.eq(int(session.store.player(seat).health), 4, "已响应者不受伤")
				if index < events.size():
					ctx.eq(int(events[index].seat_id), seat, "公共响应标明出牌者")
					ctx.eq(int(events[index].card_id), id, "公共响应展示实际实体牌")
					ctx.eq(str(events[index].definition_id), str(session.store.card(id).definition_id), "保留普通／火／雷杀的实际牌名")
					ctx.eq(int(events[index].against_card_id), aoe, "响应关联原 AOE")
			ctx.eq(int(session.store.player(seats).health), 3, "最后一名无响应牌者受到一次伤害")
			ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 1, "仅未响应者受伤")
			ctx.check(session.zones.cards_in(session.kernel.zone_processing()).is_empty(), "完成后处理区无遗留牌")
			session.close()
			ctx.end_test()


## T33：当前目标的锦囊效果被有效无懈抵消后，不再要求其出杀，也不施加其牌效；
## 下一目标独立建立新的无懈窗口（A 2.6 / P-007 变更 4 第 6 条）。
## 覆盖牌名：nanmanruqin（南蛮入侵，边界：有效抵消跳过目标响应）。
func _test_t33_effective_nullify_skips_target_response(ctx: RefCounted) -> void:
	ctx.begin_test("T33：有效抵消只跳过当前目标的响应与牌效，下一目标独立开窗（A 2.6）")
	var session: RefCounted = Fixture.new_session(7502)
	if not Fixture.require_ready(session, ctx, "T33 用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_NANMAN, Fixture.C_WUXIE_A]),
		"测试置景：席位 1 持南蛮入侵与无懈可击")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_NANMAN, [2, 3, 4, 5]).accepted, "使用南蛮应被接受")
	var result: Dictionary = Fixture.auto(session, {
		"nullify_plan": [{"seat": 1, "card_id": Fixture.C_WUXIE_A}],
		"stop_at_turn": 2,
	})
	var asks: Array = result["asks"]
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "驱动应正常收敛")
	ctx.eq(str(Fixture.asks_for_affected(asks, 5)), str([1, 1, 5, 4, 3, 2]),
		"使用无懈后，反无懈子窗口应从该无懈使用者起逆时针询问全部存活角色")
	ctx.eq(str(Fixture.ask_seats(asks, "trick_target_response")), str([4, 3, 2]),
		"被有效抵消的目标 5 不应再收到出杀询问，后续目标照常（P-007 变更 4 第 6 条）")
	ctx.eq(int(session.store.player(5).health), 4, "被抵消的目标 5 不应受到伤害")
	ctx.eq(int(session.store.player(3).health), 3, "目标 3 应正常受到伤害")
	var effective: Array = Fixture.actions(session, "nullify_effective")
	ctx.eq(effective.size(), 1, "应记录一次无懈生效")
	if effective.size() == 1:
		ctx.eq(int((effective[0] as Dictionary).get("affected_seat_id", -1)), 5,
			"生效的无懈应只抵消当前目标（席位 5）")
	var target_scope: RefCounted = Fixture.scope_of_affected(session, 5)
	ctx.check(target_scope != null, "应存在目标 5 的原锦囊作用域")
	if target_scope != null:
		ctx.check(bool(target_scope.nullified), "目标 5 的作用域应被标记为已抵消（B 14.1）")
		ctx.eq(int(target_scope.source_seat_id), 1, "原作用域来源应为锦囊使用者")
		ctx.eq(str(target_scope.kind_token()), "TRICK_TARGET", "原作用域类型应为 TRICK_TARGET")
	ctx.end_test()


## T31：非目标角色可以保护当前目标；一张无懈只抵消该目标的作用域，
## 原效果与每层无懈各有独立、递增的作用域 ID（A 2.6 / B 14.1 / P-007 变更 4 第 2、4 条）。
## 覆盖牌名：guohechaiqiao（过河拆桥，边界：非目标角色为当前目标使用无懈）。
func _test_t31_non_target_protects_current_target(ctx: RefCounted) -> void:
	ctx.begin_test("T31：非目标角色用无懈保护当前目标，只抵消该目标（A 2.6 / B 14.1）")
	var session: RefCounted = Fixture.new_session(7503)
	if not Fixture.require_ready(session, ctx, "T31 保护用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_GUOHE]), "测试置景：席位 1 持过河拆桥")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHAN_HEART]), "测试置景：席位 2 持一张手牌")
	ctx.check(Fixture.give(session, 3, [Fixture.C_WUXIE_A]), "测试置景：席位 3（非目标）持无懈可击")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_GUOHE, [2]).accepted, "对席位 2 使用过河拆桥应被接受")
	var result: Dictionary = Fixture.auto(session, {
		"nullify_plan": [{"seat": 3, "card_id": Fixture.C_WUXIE_A}],
		"stop_at_turn": 2,
	})
	var asks: Array = result["asks"]
	# 席位 3 使用无懈后，新窗口以该张无懈使用者（席位 3）为起点，逆时针为 [3,2,1,5,4]；
	# 该层无懈未被反无懈抵消 → 原目标效果被抵消，原窗口结束（P-007 变更 4 第 4、5 条）。
	ctx.eq(str(Fixture.asks_for_affected(asks, 2)), str([1, 5, 4, 3, 3, 2, 1, 5, 4]),
		"非目标角色（席位 3）也能为当前目标使用无懈，且反无懈子窗口以其为锚点"
		+ "（P-007 变更 4 第 2、5 条）")
	var effective: Array = Fixture.actions(session, "nullify_effective")
	ctx.eq(effective.size(), 1, "应记录一次无懈生效")
	if effective.size() == 1:
		ctx.eq(int((effective[0] as Dictionary).get("seat_id", -1)), 3, "生效无懈的使用者应为席位 3")
	ctx.check(Fixture.hand_ids_of(session, 2, &"shan").size() == 1,
		"被抵消的过河拆桥不得弃置目标的手牌")
	ctx.eq(Fixture.actions(session, "trick_dismantle").size(), 0,
		"被抵消的目标不应产生拆桥弃置事件")
	# 父子作用域：原目标作用域 + 该层无懈子作用域，来源与锚点分别正确（B 14.1）。
	var target_scope: RefCounted = Fixture.scope_of_affected(session, 2)
	ctx.check(target_scope != null, "应存在原锦囊目标作用域")
	if target_scope != null:
		ctx.check(bool(target_scope.nullified), "原目标作用域应被标记为已抵消")
		var child: RefCounted = Fixture.scope_of_kind(session, "NULLIFY")
		ctx.check(child != null, "应存在一层无懈子作用域")
		if child != null:
			ctx.eq(int(child.parent_scope_id), int(target_scope.scope_id),
				"无懈子作用域的父级应为原目标作用域（B 14.1）")
			ctx.eq(int(child.source_seat_id), 3, "无懈子作用域的来源应为无懈使用者")
			ctx.eq(int(child.anchor_seat_id), 3, "无懈子作用域的锚点应为该张无懈使用者")
			ctx.eq(int(child.affected_seat_id), 2, "无懈层沿用其父的当前目标")
			ctx.check(int(child.scope_id) > int(target_scope.scope_id),
				"作用域 ID 应单调递增（B 14.1）")
	ctx.end_test()


## T32／T35：所有人放弃或使用的无懈最终被反无懈抵消时，当前目标仍收到出杀／出闪询问；
## 反无懈恢复的是同一张无懈自身的窗口，原窗口从保存的游标继续，不漏问尚未询问者
## （A 2.6 / 3.3 / P-007 变更 4 第 5、6 条）。
## 覆盖牌名：wanjianqifa（万箭齐发，嵌套：反无懈的嵌套窗口恢复）。
func _test_t32_counter_nullify_resumes_window(ctx: RefCounted) -> void:
	ctx.begin_test("T32/T35：反无懈抵消后原窗口续问且目标仍被询问出闪（A 2.6 / 3.3）")
	var session: RefCounted = Fixture.new_session(7504)
	if not Fixture.require_ready(session, ctx, "反无懈用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_WANJIAN, Fixture.C_WUXIE_A]),
		"测试置景：席位 1 持万箭齐发与反无懈用无懈")
	ctx.check(Fixture.give(session, 5, [Fixture.C_WUXIE_B]), "测试置景：席位 5 持无懈可击")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_WANJIAN, [2, 3, 4, 5]).accepted,
		"使用万箭齐发应被接受")
	var result: Dictionary = Fixture.auto(session, {
		"nullify_plan": [
			{"seat": 5, "card_id": Fixture.C_WUXIE_B},
			{"seat": 1, "card_id": Fixture.C_WUXIE_A},
		],
		"stop_at_turn": 2,
	})
	var asks: Array = result["asks"]
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "驱动应正常收敛")
	# 目标 5 的窗口询问序列：原窗口(1)→5 使用；子窗口(5,4,3,2,1)→1 使用反无懈；
	# 孙窗口(1,5,4,3,2)全放弃；原窗口从保存游标续问(4,3,2)。
	ctx.eq(str(Fixture.asks_for_affected(asks, 5)),
		str([1, 5, 5, 4, 3, 2, 1, 1, 5, 4, 3, 2, 4, 3, 2]),
		"反无懈抵消后原窗口应从未询问处继续，不漏问尚未询问者（P-007 变更 4 第 5 条）")
	ctx.eq(Fixture.actions(session, "nullify_countered").size(), 1, "应记录一次无懈被反无懈抵消")
	var target_scope: RefCounted = Fixture.scope_of_affected(session, 5)
	ctx.check(target_scope != null, "应存在目标 5 的原作用域")
	if target_scope != null:
		ctx.check(not bool(target_scope.nullified),
			"使用的无懈被反无懈抵消后，原目标效果不应被抵消")
	ctx.eq(str(Fixture.ask_seats(asks, "trick_target_response")), str([5, 4, 3, 2]),
		"无懈最终被抵消时，当前目标仍应收到出闪询问（T32）")
	ctx.eq(int(session.store.player(2).health), 3, "目标 2 未出闪应受到伤害")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 4,
		"四名目标都应受到万箭齐发的 1 点伤害")
	ctx.end_test()


## T35：先发出目标出杀／出闪询问，或无懈询问未有效抵消却直接处理下一目标，均判为顺序错误；
## 窗口内的非法／过期／未来作用域答复一律拒绝且无副作用（A 2.6 / B 第 6、10 章 / P-007 变更 4 第 7 条）。
## 覆盖牌名：nanmanruqin（南蛮入侵，边界：顺序与非法答复）。
func _test_t35_order_error_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("T35：顺序错误与非法／过期答复被拒绝且无副作用（A 2.6 / B 6、10）")
	var session: RefCounted = Fixture.new_session(7505)
	if not Fixture.require_ready(session, ctx, "顺序错误用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_NANMAN, Fixture.C_SHAN_HEART]),
		"测试置景：席位 1 持南蛮入侵与一张闪")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_NANMAN, [2, 3, 4, 5]).accepted, "使用南蛮应被接受")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and str(request.context.get("reason", "")) == "nullify_window",
		"应先建立当前目标（席位 5）的无懈窗口")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(Fixture.first_request_index_for(session, "trick_target_response", 5), -1,
		"无懈窗口未结束前不得先发出目标出杀询问（T35）")
	var signature: String = session.state_signature()
	var revision := int(session.state.revision)
	var journal_size: int = session.journal.size()
	var rng_snapshot := str(session.rng.snapshot())
	var request_id := String(request.request_id)
	# 1) 请求种类不匹配（用出牌动作答复无懈询问）。
	ctx.check(not session.submit_decision(1, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
	}).accepted, "用 CHOOSE_ACTION 答复无懈询问应被拒绝")
	# 2) 候选外的牌（闪不是无懈可击）。
	ctx.check(not session.submit_decision(1, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [Fixture.C_SHAN_HEART],
	}).accepted, "用闪答复无懈询问应被拒绝（候选与提交共用数据化校验）")
	# 3) 非接收角色的答复。
	ctx.eq(String(session.submit_decision(2, {
		"request_id": request_id, "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [],
	}).error_code), "WRONG_SEAT", "非接收角色的答复应报 WRONG_SEAT")
	# 4) 过期修订号与请求 ID。
	ctx.eq(String(session.submit_decision(1, {
		"request_id": request_id, "revision": revision + 3,
		"kind": "CHOOSE_CARDS", "card_ids": [],
	}).error_code), "STALE_REVISION", "来自未来的修订号应被拒绝")
	ctx.eq(String(session.submit_decision(1, {
		"request_id": "0:0:NONE", "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [],
	}).error_code), "STALE_REQUEST_ID", "不匹配的请求 ID 应被拒绝")
	# 5) 未来／不存在的效果作用域引用（提交校验必须显式拒绝）。
	ctx.check(session.kernel.nullify_problem(
		1, Fixture.C_SHAN_HEART, int(session.state.next_scope_id) + 3
	) != "", "未来作用域引用应被 nullify_problem 拒绝")
	ctx.check(session.kernel.nullify_problem(1, Fixture.C_SHAN_HEART, -1) != "",
		"不存在的效果作用域应被拒绝")
	ctx.eq(int(session.state.revision), revision, "被拒绝的答复不得改变修订号")
	ctx.eq(session.journal.size(), journal_size, "被拒绝的答复不得写入事件日志")
	ctx.eq(str(session.rng.snapshot()), rng_snapshot, "被拒绝的答复不得改变随机状态")
	ctx.eq(session.state_signature(), signature, "被拒绝的答复不得改变状态签名")
	ctx.check(session.pending_request() != null
		and String(session.pending_request().request_id) == request_id,
		"被拒绝后原无懈询问必须保留")
	# 合法放弃后顺序恢复：窗口继续，随后才询问当前目标出杀。
	var result: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	var asks: Array = result["asks"]
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "驱动应正常收敛")
	ctx.eq(str(Fixture.ask_seats(asks, "trick_target_response")), str([5, 4, 3, 2]),
		"窗口关闭后才按目标顺序询问出杀（T35 正确顺序）")
	ctx.end_test()


## T38：借刀命令被无懈抵消时，被借刀者既不出杀也不交武器；未被抵消时不出杀只转移实际武器
## （A 3.3 / B 14.5 / P-007 变更 5）。
## 覆盖牌名：jiedaosharen（借刀杀人，正常＋边界）。
func _test_t38_borrowed_sword_transfer_and_nullify(ctx: RefCounted) -> void:
	ctx.begin_test("T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）")
	var normal: RefCounted = Fixture.new_session(7506)
	if not Fixture.require_ready(normal, ctx, "借刀正常用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(normal, 1, [Fixture.C_JIEDAO]), "测试置景：席位 1 持借刀杀人")
	ctx.check(Fixture.place_equipment(normal, 2, Fixture.C_EQ_GUDING).ok,
		"测试置景：席位 2 装备古锭刀")
	ctx.check(Fixture.advance_to_play(normal), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(normal, 1, Fixture.C_JIEDAO, [2]).accepted, "对席位 2 使用借刀应被接受")
	var normal_result: Dictionary = Fixture.auto(normal, {"stop_at_turn": 2})
	ctx.eq(str(normal_result["stop_reason"]), "stop_at_turn", "借刀正常路径应收敛")
	ctx.eq(str(Fixture.ask_seats(normal_result["asks"], "jiedaosharen_command")), str([2]),
		"命令生效后应询问被借刀者是否对已声明目标使用杀（P-007 变更 5 第 3 条）")
	ctx.eq(Fixture.actions(normal, "jiedaosharen_weapon_transferred").size(), 1,
		"未使用杀应把其武器交给借刀使用者")
	ctx.check(Fixture.hand_ids_of(normal, 1, &"gudingdao").size() == 1,
		"被借刀者的武器应进入借刀使用者手牌")
	ctx.eq(String(Fixture.zone_of(normal, Fixture.C_EQ_GUDING)),
		String(normal.store.player(1).hand_zone_id), "武器实体应移动到借刀使用者手牌区")
	ctx.eq(Fixture.event_count(normal, EventJournalScript.EVENT_SLASH_STARTED), 0,
		"未使用杀时不应产生杀结算")

	var nullified: RefCounted = Fixture.new_session(7507)
	if not Fixture.require_ready(nullified, ctx, "借刀被无懈用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(nullified, 1, [Fixture.C_JIEDAO]), "测试置景：席位 1 持借刀杀人")
	ctx.check(Fixture.place_equipment(nullified, 2, Fixture.C_EQ_GUDING).ok,
		"测试置景：席位 2 装备古锭刀")
	ctx.check(Fixture.give(nullified, 5, [Fixture.C_WUXIE_A]), "测试置景：席位 5 持无懈可击")
	ctx.check(Fixture.advance_to_play(nullified), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(nullified, 1, Fixture.C_JIEDAO, [2]).accepted, "使用借刀应被接受")
	var blocked_result: Dictionary = Fixture.auto(nullified, {
		"nullify_plan": [{"seat": 5, "card_id": Fixture.C_WUXIE_A}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(blocked_result["stop_reason"]), "stop_at_turn", "借刀被抵消路径应收敛")
	ctx.eq(str(Fixture.ask_seats(blocked_result["asks"], "jiedaosharen_command")), str([]),
		"命令被抵消后不得再询问被借刀者出杀（B 14.5）")
	ctx.eq(Fixture.actions(nullified, "jiedaosharen_weapon_transferred").size(), 0,
		"命令被抵消后不得转移武器")
	ctx.eq(String(Fixture.zone_of(nullified, Fixture.C_EQ_GUDING)),
		String(nullified.store.player(2).equipment_zone_id), "被抵消后武器应留在原装备区")
	ctx.eq(Fixture.event_count(nullified, EventJournalScript.EVENT_SLASH_STARTED), 0,
		"被抵消后不得产生杀结算")
	var blocked_scope: RefCounted = Fixture.scope_of_affected(nullified, 2)
	ctx.check(blocked_scope != null and bool(blocked_scope.nullified),
		"借刀命令的单一作用域应被标记为已抵消（P-007 变更 5 第 2 条）")
	# 每个原窗口起点仍为锦囊使用者（席位 1）。
	var blocked_asks: Array = blocked_result["asks"]
	var first_nullify_seat: int = Fixture.ask_seat(blocked_asks, "nullify_window", 0)
	ctx.eq(first_nullify_seat, 1, "借刀的无懈窗口应从其使用者起问（P-007 变更 4 第 5 条）")
	ctx.end_test()


## 规范断言：借刀命令实际生效后，被借刀者使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5 第 3 条、
## 验收用例「有效出杀可被闪」）。
## 覆盖牌名：jiedaosharen（借刀杀人，嵌套：命令→使用杀→闪响应）。
## 本用例守护该条文（引擎已实现）：借刀命令下使用杀必须走标准杀与闪响应。
func _test_borrowed_sword_forced_target(ctx: RefCounted) -> void:
	ctx.begin_test("规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5）")
	var session: RefCounted = Fixture.new_session(7508)
	if not Fixture.require_ready(session, ctx, "借刀出杀用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIEDAO]), "测试置景：席位 1 持借刀杀人")
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_GUDING).ok,
		"测试置景：席位 2 装备古锭刀")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_BLACK]), "测试置景：席位 2 持一张杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_JIEDAO, [2]).accepted, "使用借刀应被接受")
	var result: Dictionary = Fixture.auto(session, {
		"response_plan": [{"seat": 2, "card_id": Fixture.C_SHA_BLACK}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(Fixture.ask_seats(result["asks"], "jiedaosharen_command")), str([2]),
		"应询问被借刀者是否使用杀")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_SLASH_STARTED), 1,
		"被借刀者使用杀后应产生标准杀结算帧（A 3.3 / P-007 变更 5 第 3 条）")
	ctx.eq(Fixture.ask_seats(result["asks"], "slash_target_response").size(), 1,
		"该杀应产生闪响应询问（验收用例「有效出杀可被闪」）")
	ctx.eq(Fixture.actions(session, "jiedaosharen_weapon_transferred").size(), 0,
		"有效使用杀后不应再转移武器")
	ctx.end_test()


func _test_borrowed_sword_slash_quota(ctx: RefCounted) -> void:
	ctx.begin_test("借刀后的杀和青龙追杀均不占用锦囊使用者的出杀次数")
	var session: RefCounted = Fixture.new_session(7508)
	if not Fixture.require_ready(session, ctx, "借刀出杀次数用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIEDAO, Fixture.C_SHA_RED]), "席位 1 持借刀和杀")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_BLACK, 23]), "席位 2 持两张杀")
	ctx.check(Fixture.give(session, 3, [Fixture.C_SHAN_HEART]), "席位 3 持闪")
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_QINGLONG).ok, "席位 2 装备青龙偃月刀")
	ctx.check(Fixture.advance_to_play(session), "进入出牌阶段")
	ctx.check(session.submit_decision(1, Fixture.answer(session, {
		"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": Fixture.C_JIEDAO,
		"targets": [2], "forced_slash_target_seat_id": 3,
	})).accepted, "席位 1 借席位 2 的刀杀席位 3")
	var outcome: Dictionary = Fixture.auto(session, {
		"response_plan": [{"seat": 2, "card_id": Fixture.C_SHA_BLACK}, {"seat": 3, "card_id": Fixture.C_SHAN_HEART}],
		"stop_at_reason": "qinglong_continue_slash",
	})
	ctx.eq(outcome.stop_reason, "stop_at_reason", "第一张杀被闪抵消后可追杀")
	ctx.eq(session.kernel.slash_used_this_turn(), 0, "借刀出杀后本回合用杀计数仍为零")
	ctx.check(Fixture.cards_request(session, 2, [23]).accepted, "席位 2 发动青龙追杀")
	session.advance()
	ctx.check(Fixture.cards_request(session, 3, []).accepted, "席位 3 放弃响应追杀")
	session.advance()
	ctx.eq(session.kernel.slash_used_this_turn(), 0, "青龙追杀也不占用席位 1 的出杀次数")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_RED, [2]).accepted, "席位 1 仍可主动使用自己的杀")
	session.advance()
	ctx.eq(session.kernel.slash_used_this_turn(), 1, "只有席位 1 主动出杀计入其额度")
	session.close()
	ctx.end_test()


func _test_borrowed_sword_attacker_skills(ctx: RefCounted) -> void:
	for hero in ["honglian_mozun", "boqing", "longgong"]:
		ctx.begin_test("借刀出杀按出杀者结算技能：" + hero)
		var session: RefCounted = Fixture.new_session(7508, 5, &"classic_identity_5", {
			"original_heroes": [{"seat_id": 2, "hero_id": hero}],
		})
		if not Fixture.require_ready(session, ctx, "借刀出杀技能用例"):
			ctx.end_test()
			continue
		if hero == "longgong":
			session.kernel.longgong.add_shang(session.kernel, 2, 1)
		if hero == "honglian_mozun":
			session.state.story_runtime = {"round": 9, "remaining": []}
		ctx.check(Fixture.give(session, 1, [Fixture.C_JIEDAO]), "席位 1 持借刀")
		ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_BLACK]), "席位 2 持杀")
		ctx.check(Fixture.give(session, 3, [Fixture.C_SHAN_HEART]), "席位 3 持闪")
		ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_QINGGANG).ok, "席位 2 装备青釭剑")
		ctx.check(Fixture.advance_to_play(session), "进入出牌阶段")
		ctx.check(session.submit_decision(1, Fixture.answer(session, {
			"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": Fixture.C_JIEDAO,
			"targets": [2], "forced_slash_target_seat_id": 3,
		})).accepted, "席位 1 借席位 2 的刀杀席位 3")
		var plan: Array = [{"seat": 2, "card_id": Fixture.C_SHA_BLACK}]
		if hero == "boqing":
			plan.append({"seat": 3, "card_id": Fixture.C_SHAN_HEART})
		var outcome: Dictionary = Fixture.auto(session, {"response_plan": plan, "stop_at_turn": 2})
		ctx.eq(outcome.stop_reason, "stop_at_turn", "借刀结算后正常进入下一回合")
		var expected_asks: Array = {"honglian_mozun": [], "boqing": [3, 3], "longgong": [3]}[hero]
		ctx.eq(Fixture.ask_seats(outcome.asks, "slash_target_response"), expected_asks,
			"独尊禁止响应，无双要求两张闪，气宗按常规询问闪")
		var damage: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED)
		ctx.eq(damage.size(), 1, "被杀目标受到一次伤害")
		if damage.size() == 1:
			ctx.eq(damage[0].source_seat_id, 2, "伤害来源为被借刀的出杀者")
			ctx.eq(damage[0].target_seat_id, 3, "伤害落在声明的被杀目标")
			ctx.eq(damage[0].amount, 2 if hero == "longgong" else 1, "气宗按出杀者的殇标记加伤")
		session.close()
		ctx.end_test()


## P-007：铁索连环逐目标结算，一张无懈只抵消当前目标的横置／重置（A 2.11 / 3.3 / B 14.1）。
## 覆盖牌名：tiesuolianhuan（铁索连环，正常＋边界：双目标只抵消一个）。
func _test_iron_chain_normal_and_single_nullify(ctx: RefCounted) -> void:
	ctx.begin_test("铁索连环：正常横置两个目标；一张无懈只抵消其中一个（A 2.11 / B 14.1）")
	var normal: RefCounted = Fixture.new_session(7511)
	if not Fixture.require_ready(normal, ctx, "铁索正常用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(normal, 1, [Fixture.C_TIESUO]), "测试置景：席位 1 持铁索连环")
	ctx.check(Fixture.advance_to_play(normal), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(normal, 1, Fixture.C_TIESUO, [2, 3]).accepted,
		"对席位 2、3 使用铁索连环应被接受")
	var normal_result: Dictionary = Fixture.auto(normal, {"stop_at_turn": 2})
	ctx.eq(str(normal_result["stop_reason"]), "stop_at_turn", "铁索正常路径应收敛")
	ctx.check(normal.store.player(2).has_flag(F2Enums.StateFlag.CHAINED), "席位 2 应被横置")
	ctx.check(normal.store.player(3).has_flag(F2Enums.StateFlag.CHAINED), "席位 3 应被横置")
	ctx.eq(Fixture.actions(normal, "chain_toggle").size(), 2, "两个目标各应产生一次横置切换")

	var blocked: RefCounted = Fixture.new_session(7512)
	if not Fixture.require_ready(blocked, ctx, "铁索抵消用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(blocked, 1, [Fixture.C_TIESUO, Fixture.C_WUXIE_A]),
		"测试置景：席位 1 持铁索连环与无懈可击")
	ctx.check(Fixture.advance_to_play(blocked), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(blocked, 1, Fixture.C_TIESUO, [2, 3]).accepted, "使用铁索应被接受")
	var blocked_result: Dictionary = Fixture.auto(blocked, {
		"nullify_plan": [{"seat": 1, "card_id": Fixture.C_WUXIE_A}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(blocked_result["stop_reason"]), "stop_at_turn", "铁索抵消路径应收敛")
	ctx.check(not blocked.store.player(2).has_flag(F2Enums.StateFlag.CHAINED),
		"被抵消的目标 2 不应被横置")
	ctx.check(blocked.store.player(3).has_flag(F2Enums.StateFlag.CHAINED),
		"目标 3 应独立建立窗口并正常横置（一张无懈只抵消当前目标）")
	var toggles: Array = Fixture.actions(blocked, "chain_toggle")
	ctx.eq(toggles.size(), 1, "只应有一个目标产生横置切换")
	if toggles.size() == 1:
		ctx.eq(int((toggles[0] as Dictionary).get("seat_id", -1)), 3, "被切换的目标应为席位 3")
	ctx.end_test()


## T36：AOE 的前一目标阵亡结算已触发终局时，后续目标无响应、伤害、濒死或奖惩；
## 只有一条终局收尾，胜负不再改写（A 2.3 / 2.9 / B 14.4 / P-007 变更 3 第 4 条）。
## 覆盖牌名：nanmanruqin（南蛮入侵，嵌套：终局停止后续牌效）。
func _test_t36_terminal_stops_remaining_effects(ctx: RefCounted) -> void:
	ctx.begin_test("T36：主公在首个目标结算中阵亡后，后续 AOE 目标无新牌效（A 2.3 / B 14.4）")
	var session: RefCounted = Fixture.new_session(7513)
	if not Fixture.require_ready(session, ctx, "终局停止用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	# 席位 2 的逆时针下家是主公席位 1，使主公成为首个 AOE 目标。
	# 置景必须在席位 2 的出牌询问发布之前完成，否则请求令牌会因手牌/体力变化而失效。
	session.kernel.consume_pending_request()
	session.kernel.start_turn(2)
	ctx.check(Fixture.give(session, 2, [Fixture.C_NANMAN]), "测试置景：席位 2 持南蛮入侵")
	Fixture.set_health(session, 1, 1)
	ctx.check(Fixture.advance_to_play(session), "应能推进到席位 2 的出牌阶段")
	ctx.check(Fixture.use_card(session, 2, Fixture.C_NANMAN, [1, 3, 4, 5]).accepted, "使用南蛮应被接受")
	var result: Dictionary = Fixture.auto(session)
	ctx.eq(str(result["stop_reason"]), "no_request:FINISHED", "终局后应完成技术收尾并返回 FINISHED")
	ctx.check(session.state.victory != null, "主公阵亡后应立即产生终局结果（A 2.3 判定表第 4 行）")
	if session.state.victory != null:
		ctx.eq(String(session.state.victory.winning_camp), "camp_rebel", "主公阵亡应由反贼阵营获胜")
	var begins: Array = Fixture.actions(session, "trick_target_begin")
	ctx.eq(begins.size(), 1, "终局后不得再为后续目标建立作用域")
	if begins.size() == 1:
		ctx.eq(int((begins[0] as Dictionary).get("target_seat_id", -1)), 1,
			"只有首个目标（主公）完成了目标建立")
	for target in [3, 4, 5]:
		ctx.check(session.store.player(int(target)).alive, "席位 %d 不应受影响" % int(target))
		ctx.eq(int(session.store.player(int(target)).health), 4, "席位 %d 不应受到伤害" % int(target))
	ctx.eq(Fixture.first_event_index_for_target(
		session, EventJournalScript.EVENT_DAMAGE_APPLIED, 3
	), -1, "后续目标 3 不得再受到伤害")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 1,
		"只应有首个目标的伤害结算")
	ctx.check(Fixture.ask_seats(result["asks"], "trick_target_response").size() == 1,
		"终局后只应有首个目标收到出杀询问，后续目标不得再被询问")
	ctx.eq(str(Fixture.ask_seats(result["asks"], "trick_target_response")), str([1]),
		"唯一被询问出杀的目标应为首个目标（主公）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"终局收尾应只记录一次 GAME_FINISHED（B 14.4）")
	ctx.eq(int(session.state.termination_state), 2, "终局状态应为 FINISHED")
	ctx.check(session.kernel.finished, "内核应标记为已结束")
	ctx.eq(session.zones.cards_in(Fixture.ZoneIds.PROCESSING).size(), 0,
		"技术收尾后处理区应为空")
	ctx.eq(session.kernel.stack.depth(), 0, "技术收尾后结算栈应已清理")
	ctx.check(session.pending_request() == null, "终局后不应残留待答请求")
	var again: RefCounted = session.advance()
	ctx.eq(String(again.status), String(AdvanceResultScript.STATUS_FINISHED),
		"重复推进应稳定返回 FINISHED 且不重复记录终局")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"重复推进不得重复记录 GAME_FINISHED")
	ctx.end_test()


## 正常结算：无中生有摸两张、顺手牵羊获得目标一张可见牌、过河拆桥弃置目标一张可见牌
## （A 3.3；过河拆桥手牌随机、装备区与判定区可见，B 第 5 章）。
## 覆盖牌名：wuzhongshengyou（无中生有）、shunshouqianyang（顺手牵羊）、guohechaiqiao（过河拆桥）。
func _test_instant_tricks_draw_gain(ctx: RefCounted) -> void:
	ctx.begin_test("正常：无中生有摸 2；顺手牵羊获得；过河拆桥弃置（A 3.3）")
	var draw: RefCounted = Fixture.new_session(7520)
	if not Fixture.require_ready(draw, ctx, "无中生有用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(draw, 1, [Fixture.C_WUZHONG]), "测试置景：席位 1 持无中生有")
	ctx.check(Fixture.advance_to_play(draw), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(draw, 1, Fixture.C_WUZHONG, [1]).accepted, "使用无中生有应被接受")
	var draw_result: Dictionary = Fixture.auto(draw, {"stop_at_turn": 2})
	ctx.eq(str(draw_result["stop_reason"]), "stop_at_turn", "无中生有应收敛")
	# 手牌总数还包含该回合摸牌阶段摸到的 2 张（A 2.5），因此只断言「牌效造成的净增」：
	# 使用过的实体牌进入弃牌堆，并由 CARDS_DRAWN(reason=trick_wuzhongshengyou) 给出摸牌数。
	ctx.eq(String(Fixture.zone_of(draw, Fixture.C_WUZHONG)), "zone:discard_pile",
		"无中生有结算后应离开手牌并进入弃牌堆")
	var drawn_events: Array = []
	var drawn_by_effect := 0
	for record in Fixture.events(draw, EventJournalScript.EVENT_CARDS_DRAWN):
		if str((record as Dictionary).get("reason", "")) == "trick_wuzhongshengyou":
			drawn_events.append(record)
			drawn_by_effect += int((record as Dictionary).get("count", 0))
	ctx.eq(drawn_events.size(), 1, "应记录一次无中生有摸牌")
	ctx.eq(drawn_by_effect, 2, "无中生有造成的净增应为 2 张（A 3.3）")
	if drawn_events.size() == 1:
		ctx.eq(int((drawn_events[0] as Dictionary).get("count", -1)), 2, "无中生有应摸 2 张")

	var snatch: RefCounted = Fixture.new_session(7521)
	if not Fixture.require_ready(snatch, ctx, "顺手牵羊用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(snatch, 1, [Fixture.C_SHUNSHOU]), "测试置景：席位 1 持顺手牵羊")
	ctx.check(Fixture.place_equipment(snatch, 2, Fixture.C_EQ_BAGUA).ok,
		"测试置景：席位 2 装备八卦阵（可见候选）")
	ctx.check(Fixture.advance_to_play(snatch), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(snatch, 1, Fixture.C_SHUNSHOU, [2]).accepted, "对距离 1 的目标使用应被接受")
	var snatch_result: Dictionary = Fixture.auto(snatch, {
		"option_plan": [{"seat": 1, "option": "card:%d" % Fixture.C_EQ_BAGUA}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(snatch_result["stop_reason"]), "stop_at_turn", "顺手牵羊应收敛")
	ctx.check(Fixture.hand_ids_of(snatch, 1, &"baguazhen").size() == 1,
		"顺手牵羊应把目标装备区的可见牌加入使用者手牌")
	ctx.eq(snatch.zones.cards_in(snatch.store.player(2).equipment_zone_id).size(), 0,
		"目标的装备区应失去该牌")

	var dismantle: RefCounted = Fixture.new_session(7522)
	if not Fixture.require_ready(dismantle, ctx, "过河拆桥用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(dismantle, 1, [Fixture.C_GUOHE]), "测试置景：席位 1 持过河拆桥")
	ctx.check(Fixture.place_equipment(dismantle, 2, Fixture.C_EQ_RENWANG).ok,
		"测试置景：席位 2 装备仁王盾")
	ctx.check(Fixture.advance_to_play(dismantle), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(dismantle, 1, Fixture.C_GUOHE, [2]).accepted, "使用过河拆桥应被接受")
	var dismantle_result: Dictionary = Fixture.auto(dismantle, {
		"option_plan": [{"seat": 1, "option": "card:%d" % Fixture.C_EQ_RENWANG}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(dismantle_result["stop_reason"]), "stop_at_turn", "过河拆桥应收敛")
	ctx.eq(String(Fixture.zone_of(dismantle, Fixture.C_EQ_RENWANG)), "zone:discard_pile",
		"过河拆桥应把目标的可见装备置入弃牌堆")
	ctx.eq(Fixture.actions(dismantle, "trick_dismantle").size(), 1, "应记录一次拆桥弃置事件")
	ctx.end_test()


## 正常＋边界：桃园结义使所有角色各回复 1 点（满体力无效果）；决斗由目标开始轮流打出杀，
## 首先未打出者受到 1 点伤害且伤害来源为对方（A 3.3）。
## 覆盖牌名：taoyuanjieyi（桃园结义）、juedou（决斗）。
func _test_instant_tricks_heal_and_duel(ctx: RefCounted) -> void:
	ctx.begin_test("正常：桃园结义全体回复；决斗轮流出杀且未打出者受伤（A 3.3）")
	var garden: RefCounted = Fixture.new_session(7530)
	if not Fixture.require_ready(garden, ctx, "桃园结义用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(garden, 1, [Fixture.C_TAOYUAN]), "测试置景：席位 1 持桃园结义")
	Fixture.set_health(garden, 2, 2)
	Fixture.set_health(garden, 3, 3)
	ctx.check(Fixture.advance_to_play(garden), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(garden, 1, Fixture.C_TAOYUAN, [1, 2, 3, 4, 5]).accepted,
		"使用桃园结义应被接受")
	var garden_result: Dictionary = Fixture.auto(garden, {"stop_at_turn": 2})
	ctx.eq(str(garden_result["stop_reason"]), "stop_at_turn", "桃园结义应收敛")
	ctx.eq(int(garden.store.player(2).health), 3, "席位 2 应回复 1 点")
	ctx.eq(int(garden.store.player(3).health), 4, "席位 3 应回复 1 点")
	ctx.eq(int(garden.store.player(1).health), 5, "满体力的席位 1 不应超过体力上限")
	var recovered_amount := 0
	var recovered_positive := 0
	for record in Fixture.events(garden, EventJournalScript.EVENT_HEALTH_RECOVERED):
		var amount := int((record as Dictionary).get("amount", 0))
		recovered_amount += amount
		if amount > 0:
			recovered_positive += 1
	ctx.eq(recovered_positive, 2, "只有两名已受伤角色实际回复")
	ctx.eq(recovered_amount, 2, "桃园结义的实际回复总量应为 2 点")

	var duel: RefCounted = Fixture.new_session(7531)
	if not Fixture.require_ready(duel, ctx, "决斗用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(duel, 1, [Fixture.C_JUEDOU]), "测试置景：席位 1 持决斗")
	ctx.check(Fixture.give(duel, 2, [Fixture.C_SHA_BLACK]), "测试置景：席位 2 持一张杀")
	ctx.check(Fixture.advance_to_play(duel), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(duel, 1, Fixture.C_JUEDOU, [2]).accepted, "对决斗目标使用应被接受")
	var duel_result: Dictionary = Fixture.auto(duel, {
		"response_plan": [{"seat": 2, "card_id": Fixture.C_SHA_BLACK}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(duel_result["stop_reason"]), "stop_at_turn", "决斗应收敛")
	ctx.eq(str(Fixture.ask_seats(duel_result["asks"], "duel_response")), str([2, 1]),
		"决斗应由目标开始双方轮流打出杀（A 3.3）")
	var applied: Array = Fixture.events(duel, EventJournalScript.EVENT_DAMAGE_APPLIED)
	ctx.eq(applied.size(), 1, "首先未打出杀的席位 1 应受到 1 点伤害")
	if applied.size() == 1:
		ctx.eq(int((applied[0] as Dictionary).get("target_seat_id", -1)), 1, "受伤者应为席位 1")
		ctx.eq(int((applied[0] as Dictionary).get("source_seat_id", -1)), 2,
			"伤害来源应为对方（席位 2，A 3.3）")
	ctx.eq(int(duel.store.player(1).health), 4, "席位 1 应失去 1 点体力")

	var declined: RefCounted = Fixture.new_session(7532)
	if not Fixture.require_ready(declined, ctx, "决斗放弃用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(declined, 1, [Fixture.C_JUEDOU]), "测试置景：席位 1 持决斗")
	ctx.check(Fixture.advance_to_play(declined), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(declined, 1, Fixture.C_JUEDOU, [2]).accepted, "使用决斗应被接受")
	var declined_result: Dictionary = Fixture.auto(declined, {"stop_at_turn": 2})
	ctx.eq(str(declined_result["stop_reason"]), "stop_at_turn", "决斗放弃路径应收敛")
	ctx.eq(int(declined.store.player(2).health), 3, "未打出杀的目标应受到 1 点伤害")
	var declined_applied: Array = Fixture.events(declined, EventJournalScript.EVENT_DAMAGE_APPLIED)
	if declined_applied.size() == 1:
		ctx.eq(int((declined_applied[0] as Dictionary).get("source_seat_id", -1)), 1,
			"目标未打出杀时伤害来源应为使用者")
	ctx.end_test()


## 正常＋边界＋结构：火攻展示与同花色弃置（正常造成火焰伤害；放弃无伤害）；
## 五谷丰登逐目标建立窗口并结算（全局资源准备属该牌效果，A 3.3 / B 14.1）。
## 覆盖牌名：huogong（火攻，正常＋边界）、wugufengdeng（五谷丰登，正常结构）。
func _test_instant_tricks_fire_attack_and_harvest(ctx: RefCounted) -> void:
	ctx.begin_test("火攻展示与同花色弃置；五谷丰登逐目标窗口（A 3.3 / B 14.1）")
	var fire: RefCounted = Fixture.new_session(7540)
	if not Fixture.require_ready(fire, ctx, "火攻用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(fire, 1, [Fixture.C_HUOGONG, Fixture.C_TAO_HEART]),
		"测试置景：席位 1 持火攻与一张红桃手牌")
	ctx.check(Fixture.give(fire, 2, [Fixture.C_SHAN_HEART]), "测试置景：席位 2 持一张红桃手牌")
	ctx.check(Fixture.advance_to_play(fire), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(fire, 1, Fixture.C_HUOGONG, [2]).accepted, "对有手牌目标使用火攻应被接受")
	# A 2.6 第 4 步（锦囊无懈窗口）先于第 5 步（逐目标牌效）：必须先把当前目标的无懈窗口
	# 及嵌套驱动完毕，才会出现「目标展示一张手牌」的询问（P-007 变更 4 第 5、6 条）。
	var to_show: Dictionary = Fixture.auto(fire, {"stop_at_reason": "huogong_show"})
	ctx.eq(str(to_show["stop_reason"]), "stop_at_reason",
		"应先完成当前目标的无懈窗口，再进入火攻的目标展示（A 2.6 第 4、5 步）")
	var show: RefCounted = fire.pending_request()
	ctx.check(show != null and str(show.context.get("reason", "")) == "huogong_show",
		"火攻应询问目标展示一张手牌（A 3.3）")
	ctx.check(show != null and int(show.seat_id) == 2, "展示手牌的应是火攻目标（席位 2）")
	if show == null:
		ctx.end_test()
		return
	ctx.check(Fixture.cards_request(fire, 2, [Fixture.C_SHAN_HEART]).accepted, "目标展示手牌应被接受")
	fire.advance()
	var discard_request: RefCounted = fire.pending_request()
	ctx.check(discard_request != null
		and str(discard_request.context.get("reason", "")) == "huogong_discard",
		"展示后应询问使用者是否弃置同花色手牌")
	if discard_request == null:
		ctx.end_test()
		return
	ctx.check(discard_request.card_candidates.has(Fixture.C_TAO_HEART),
		"同花色的手牌应出现在候选内")
	ctx.check(Fixture.cards_request(fire, 1, [Fixture.C_TAO_HEART]).accepted, "弃置同花色手牌应被接受")
	fire.advance()
	ctx.eq(int(fire.store.player(2).health), 3, "弃置同花色手牌后应造成 1 点火焰伤害")
	var fire_applied: Array = Fixture.events(fire, EventJournalScript.EVENT_DAMAGE_APPLIED)
	ctx.eq(fire_applied.size(), 1, "火攻应造成一次伤害")
	if fire_applied.size() == 1:
		ctx.eq(int((fire_applied[0] as Dictionary).get("attribute", -1)),
			CardEnums.DamageAttribute.FIRE, "火攻伤害属性应为火焰（A 3.3）")
	ctx.check(Fixture.actions(fire, "huogong_reveal").size() == 1, "应记录一次火攻展示")

	var decline: RefCounted = Fixture.new_session(7541)
	if not Fixture.require_ready(decline, ctx, "火攻放弃用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(decline, 1, [Fixture.C_HUOGONG, Fixture.C_TAO_HEART]),
		"测试置景：席位 1 持火攻与红桃手牌")
	ctx.check(Fixture.give(decline, 2, [Fixture.C_SHAN_HEART]), "测试置景：席位 2 持红桃手牌")
	ctx.check(Fixture.advance_to_play(decline), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(decline, 1, Fixture.C_HUOGONG, [2]).accepted, "使用火攻应被接受")
	var decline_to_show: Dictionary = Fixture.auto(decline, {"stop_at_reason": "huogong_show"})
	ctx.eq(str(decline_to_show["stop_reason"]), "stop_at_reason", "放弃用例同样先走完无懈窗口")
	ctx.check(Fixture.cards_request(decline, 2, [Fixture.C_SHAN_HEART]).accepted, "目标展示手牌应被接受")
	decline.advance()
	ctx.check(Fixture.cards_request(decline, 1, []).accepted, "放弃弃置同花色手牌应被接受")
	decline.advance()
	ctx.eq(int(decline.store.player(2).health), 4, "放弃弃置同花色手牌时火攻不造成伤害")

	var harvest: RefCounted = Fixture.new_session(7542)
	if not Fixture.require_ready(harvest, ctx, "五谷丰登结构用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(harvest, 1, [Fixture.C_WUGU]), "测试置景：席位 1 持五谷丰登")
	ctx.check(Fixture.advance_to_play(harvest), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(harvest, 1, Fixture.C_WUGU, [1, 2, 3, 4, 5]).accepted,
		"对全体使用五谷丰登应被接受")
	var harvest_result: Dictionary = Fixture.auto(harvest, {"stop_at_turn": 2})
	ctx.eq(str(harvest_result["stop_reason"]), "stop_at_turn", "五谷丰登应收敛")
	var affected: Array = []
	for context in Fixture.ask_contexts(harvest_result["asks"], "nullify_window"):
		var value := int((context as Dictionary).get("affected_seat_id", -1))
		if not affected.has(value):
			affected.append(value)
	ctx.eq(str(affected), str([1, 5, 4, 3, 2]), "五谷丰登从使用者开始逆时针为各目标建立独立无懈窗口")
	ctx.eq(String(Fixture.zone_of(harvest, Fixture.C_WUGU)), "zone:discard_pile",
		"五谷丰登结算后应进入弃牌堆")
	ctx.end_test()


## 规范断言：五谷丰登应亮出与存活角色数相同的牌，从使用者开始依次选择并获得一张，剩余进弃牌堆
## （A v1.8 3.3）。
## 覆盖牌名：wugufengdeng（五谷丰登，正常结算的规范要求）。
## 本用例守护该条文（引擎已实现）：牌效开始时必须亮出存活角色数张牌并各发一张。
func _test_harvest_reveal_and_grant(ctx: RefCounted) -> void:
	ctx.begin_test("规范：五谷丰登亮出存活数张牌且每名角色各获得一张（A 3.3）")
	var session: RefCounted = Fixture.new_session(7543)
	if not Fixture.require_ready(session, ctx, "五谷丰登规范用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUGU]), "测试置景：席位 1 持五谷丰登")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_WUGU, [1, 2, 3, 4, 5]).accepted,
		"使用五谷丰登应被接受")
	Fixture.auto(session, {"stop_at_turn": 2})
	var reveal_events: Array = Fixture.actions(session, "harvest_reveal")
	ctx.eq(reveal_events.size(), 1, "五谷丰登应在牌效开始时亮出一次牌（A 3.3）")
	if reveal_events.size() == 1:
		var revealed: Array = (reveal_events[0] as Dictionary).get("revealed_card_ids", [])
		ctx.eq(revealed.size(), 5, "亮出的牌数应等于存活角色数（A 3.3）")
	# 「每名角色各得一张」用手牌区收到的移牌事件断言：手牌总数还包含各回合摸牌阶段的 2 张
	# （A 2.5），不能用手牌总数代替牌效净增。
	var gains: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_ZONE_MOVE):
		var item: Dictionary = record
		if str(item.get("reason", "")) == "harvest_gain":
			gains.append(item)
	ctx.eq(gains.size(), 5, "每名存活角色应各从五谷丰登取得一张牌（A 3.3）")
	var target_zones := {}
	var moved_cards := {}
	for item in gains:
		var record: Dictionary = item
		target_zones[str(record.get("target_zone_id", ""))] = true
		for value in record.get("card_ids", []):
			moved_cards[int(value)] = true
	ctx.eq(target_zones.size(), 5, "取得的牌应分别进入五名角色的手牌区")
	ctx.eq(moved_cards.size(), 5, "亮出的五张牌应被五名角色各取一张（互不重复）")
	ctx.end_test()


## 规范断言：target_rule.kind=self 的牌只能以本人为目标（A 3.1 / 3.9 第 2 条：目标合法性数据化）。
## 覆盖牌名：wuzhongshengyou（无中生有，边界：自指目标规则）。
## 本用例守护该条文（引擎已实现）：kind=self 的合法目标必须收窄为使用者本人。
func _test_self_target_rule_restricted(ctx: RefCounted) -> void:
	ctx.begin_test("规范：kind=self 的牌只能指定自己（A 3.1 / 3.9 第 2 条）")
	var session: RefCounted = Fixture.new_session(7544)
	if not Fixture.require_ready(session, ctx, "自指目标规则用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUZHONG]),
		"测试置景：席位 1 持无中生有")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var targets: Array = session.kernel.action_validator().legal_targets(
		1, Fixture.C_WUZHONG, F2Enums.ActionKind.USE_CARD
	)
	ctx.eq(str(targets), str([1]), "kind=self 的合法目标应只有使用者本人（A 3.1）")
	var illegal: RefCounted = Fixture.use_card(session, 1, Fixture.C_WUZHONG, [2])
	ctx.check(not illegal.accepted, "对他人声明 kind=self 的牌应被拒绝（A 3.9 第 2 条）")
	ctx.end_test()
