## F3 结算与跨机制测试 —— 延时锦囊锚点、酒的两模式额度（T39～T42）、非法作用域答复、
## 零牌主公惩罚摘要、终局收尾去重、帧恢复与内容版本（F-SPEC-001 S-01／S-02／S-04）。
##
## 依据：A v1.8 2.5（判定阶段结算延时锦囊）／2.6（逐目标窗口）／2.9（濒死救援与自救）／
##       2.12 T4（延时锦囊的无懈窗口时机）／3.2（酒）／3.4（闪电传递）／附录 E T39～T42；
##       B v1.2 14.1（延时锦囊原始使用者锚点）／14.2（酒的两模式独立额度）／14.3（主公惩罚摘要）／
##       14.4（终局技术收尾）；P-007 v1.1 变更 1、2、3、4；CONF-F3-002；F-SPEC-001 S-01／S-02／S-04。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const AdvanceResultScript = preload("res://src/rules/settlement/advance_result.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f3_resolution")
	_test_s01_lightning_transfer_and_cross_turn_anchor(ctx)
	_test_s01_lightning_anchor_after_origin_dead(ctx)
	_test_t39_t40_self_rescue_unlimited(ctx)
	_test_t41_self_rescue_keeps_boost_quota(ctx)
	_test_t42_self_rescue_insertion_resume(ctx)
	_test_s02_scope_guards_no_side_effect(ctx)
	_test_s02_one_effect_wordlist_and_content_version(ctx)
	_test_p007_delayed_trick_window_is_t4(ctx)
	_test_p007_supply_shortage_skips_draw_phase(ctx)
	_test_p007_lord_zero_card_punishment_summary(ctx)
	_test_p007_terminal_cleanup_dedup(ctx)
	_test_s04_frame_recovery_and_pending_state(ctx)


## S-01：闪电保留原始使用者无懈锚点；传递不视为重新使用，锚点不改写；
## 跨轮在受传入角色的判定阶段建立窗口时仍从原使用者起问（A 3.4 / B 14.1 / P-007 变更 4 第 5 条）。
## 覆盖牌名：shandian（闪电，正常＋跨轮嵌套）。
func _test_s01_lightning_transfer_and_cross_turn_anchor(ctx: RefCounted) -> void:
	ctx.begin_test("S-01：闪电传递不改写原使用者锚点，跨轮窗口仍从其起问（A 3.4 / B 14.1）")
	var session: RefCounted = Fixture.new_session(7801)
	if not Fixture.require_ready(session, ctx, "闪电传递用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_judgment(session, 1, Fixture.C_SHANDIAN, 1).ok,
		"测试置景：闪电置于席位 1 判定区，原使用者为席位 1")
	ctx.check(Fixture.set_deck_top_matching(session, "not_spade_2_9") >= 0,
		"测试置景：牌堆顶置一张不会触发闪电的判定牌")
	var first: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(first["stop_reason"]), "stop_at_turn", "回合 1 应正常结束")
	# 真实发布的无懈询问以 CHOICE_REQUESTED 日志为准（分段驱动不会重复计数同一请求）。
	var first_window: Array = Fixture.requests_where(
		Fixture.published_requests(session, "nullify_window"), "affected_seat_id", 1
	)
	ctx.eq(str(Fixture.request_seats(first_window)), str([1, 5, 4, 3, 2]),
		"闪电的无懈窗口应从原使用者起逆时针询问全部存活角色（P-007 变更 4 第 5 条）")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_SHANDIAN)),
		String(session.store.player(5).judgment_zone_id),
		"未触发的闪电应传递到逆时针下一名存活角色的判定区（A 3.4 / FAQ 6）")
	ctx.eq(int(session.kernel.effect_seat_id(Fixture.C_SHANDIAN)), 1,
		"传递不得改写原始使用者锚点（B 14.1）")
	var transferred: Array = Fixture.actions(session, "shandian_transferred")
	ctx.eq(transferred.size(), 1, "应记录一次闪电传递")
	if transferred.size() == 1:
		ctx.eq(int((transferred[0] as Dictionary).get("next_seat_id", -1)), 5,
			"传递目标应为逆时针下一名存活角色")
	# 跨轮：回合 2（席位 5）的判定阶段再次建立窗口，锚点仍为原使用者席位 1。
	ctx.check(Fixture.set_deck_top_matching(session, "not_spade_2_9") >= 0,
		"测试置景：为回合 2 的判定重新置顶不会触发闪电的判定牌")
	var second: Dictionary = Fixture.auto(session, {"stop_at_turn": 3})
	ctx.eq(str(second["stop_reason"]), "stop_at_turn", "驱动应停在回合 3 的第一个请求")
	var second_window: Array = Fixture.requests_where(
		Fixture.published_requests(session, "nullify_window"), "affected_seat_id", 5
	)
	ctx.eq(str(Fixture.request_seats(second_window)), str([1, 5, 4, 3, 2]),
		"回合 2 的判定阶段应从原使用者起逆时针询问全部存活角色（T4 / S-01）")
	ctx.check(not second_window.is_empty(), "回合 2 的判定阶段应再次建立闪电无懈窗口（T4）")
	if not second_window.is_empty():
		var context: Dictionary = ((second_window[0] as Dictionary).get("context", {}) as Dictionary)
		ctx.eq(int(context.get("affected_seat_id", -1)), 5, "窗口的受影响目标应为当前的持有者")
		ctx.eq(int(context.get("anchor_seat_id", -1)), 1, "窗口锚点仍应为原使用者席位 1")
		ctx.eq(int(context.get("source_seat_id", -1)), 1, "窗口来源仍应为原使用者席位 1")
	# 第二次未触发后传递到席位 5 的下家（逆时针为席位 4）；驱动停在回合 3 的第一个请求，
	# 此时席位 4 的判定阶段已为该闪电开启 T4 无懈窗口，判定本身尚未结算（A 3.4 / 2.12 T4）。
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_SHANDIAN)),
		String(session.store.player(4).judgment_zone_id),
		"第二次未触发后应继续传递到席位 5 的下家存活角色（A 3.4）")
	var third_pending: RefCounted = session.pending_request()
	ctx.check(third_pending != null
		and str(third_pending.context.get("reason", "")) == "nullify_window"
		and int(third_pending.context.get("card_id", -1)) == Fixture.C_SHANDIAN
		and int(third_pending.context.get("affected_seat_id", -1)) == 4,
		"席位 4 的判定阶段应已为该闪电开启 T4 无懈窗口（P-007 变更 4 第 3 条）")
	ctx.eq(int(session.kernel.effect_seat_id(Fixture.C_SHANDIAN)), 1,
		"第二次传递同样不得改写锚点")
	ctx.end_test()


## S-01：原使用者已阵亡时仍保留其原座位作为方向锚点，从该方向的下一名存活者起问（B 14.1）。
## 覆盖牌名：shandian（闪电，边界：原使用者阵亡）。
func _test_s01_lightning_anchor_after_origin_dead(ctx: RefCounted) -> void:
	ctx.begin_test("S-01：闪电原使用者阵亡后锚点保留、从其下家存活者起问（B 14.1）")
	var session: RefCounted = Fixture.new_session(7802)
	if not Fixture.require_ready(session, ctx, "闪电阵亡锚点用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	# 让席位 4（原使用者）先完成一次真实的阵亡结算。
	session.kernel.consume_pending_request()
	session.kernel.start_death(4, -1, &"test_death")
	session.advance()
	ctx.check(not session.store.player(4).alive, "用例前置：席位 4 应已阵亡")
	ctx.check(Fixture.place_judgment(session, 5, Fixture.C_SHANDIAN, 4).ok,
		"测试置景：闪电置于席位 5 判定区，原使用者为已阵亡的席位 4")
	ctx.check(Fixture.set_deck_top_matching(session, "not_spade_2_9") >= 0,
		"测试置景：牌堆顶置一张不会触发闪电的判定牌")
	var result: Dictionary = Fixture.auto(session, {"stop_at_turn": 3})
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "驱动应正常收敛")
	ctx.eq(int(session.kernel.effect_seat_id(Fixture.C_SHANDIAN)), 4,
		"原使用者阵亡不得清除锚点（S-01）")
	var contexts: Array = Fixture.ask_contexts(result["asks"], "nullify_window")
	var window_contexts: Array = []
	for entry in contexts:
		var item: Dictionary = entry
		if int(item.get("affected_seat_id", -1)) == 5:
			window_contexts.append(item)
	ctx.check(not window_contexts.is_empty(), "席位 5 的判定阶段应建立闪电窗口")
	if not window_contexts.is_empty():
		var context: Dictionary = window_contexts[0]
		ctx.eq(int(context.get("anchor_seat_id", -1)), 4, "锚点应保留为已阵亡的原使用者")
	ctx.eq(str(Fixture.asks_for_affected(result["asks"], 5)), str([3, 2, 1, 5]),
		"应从原座位方向的下一位存活者（席位 3）起问，并跳过已阵亡者")
	ctx.end_test()


## T39／T40：本人可用酒自救，回复 1 点且不限次数；负体力可连续自救直到体力为正；
## 自救不设置或改写增伤标记，也不计入增伤额度（A v1.8 2.9／3.2；B 14.2；P-007 变更 1）。
## 覆盖牌名：jiu（酒，自救模式；正常＋边界）。
func _test_t39_t40_self_rescue_unlimited(ctx: RefCounted) -> void:
	ctx.begin_test("T39/T40：负体力连续酒自救不限次数且不占增伤额度（A 3.2 / B 14.2）")
	var session: RefCounted = Fixture.new_session(7810)
	if not Fixture.require_ready(session, ctx, "连续自救用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIU_A, Fixture.C_JIU_B, 90, 108]),
		"测试置景：席位 1 持四张酒")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	Fixture.damage_into_dying(session, 1, 1, 5, 3)
	ctx.eq(int(session.store.player(1).health), -2, "用例前置：席位 1 体力应为 -2")
	var first_asks: Array = _drive_self_rescue(session, ctx, 1)
	ctx.eq(str(first_asks), str([1, 1, 1]),
		"体力 -2 需要连续三次回复，应连续询问同一救援者（A 2.9 第 3 条 / T40）")
	ctx.eq(int(session.store.player(1).health), 1, "连续自救后体力应回到 1 并停止询问")
	ctx.check(session.store.player(1).alive, "自救成功后席位 1 应存活")
	ctx.check(not session.store.player(1).dying, "脱离濒死后 dying 标记应清除")
	ctx.check(not session.kernel.jiu_boost_used(1), "濒死自救不得计入增伤额度（B 14.2）")
	ctx.check(not session.store.player(1).has_flag(F2Enums.StateFlag.JIU_BOOST_READY),
		"濒死自救不得设置增伤标记（P-007 变更 1 第 3 条）")
	ctx.eq(Fixture.hand_ids_of(session, 1, &"jiu").size(), 1, "四张酒应用掉三张")
	# 同一回合再次濒死仍可自救（无自救次数上限）。
	Fixture.damage_into_dying(session, 1, 1, 5, 1)
	ctx.eq(int(session.store.player(1).health), 0, "用例前置：席位 1 再次体力为 0")
	var second_asks: Array = _drive_self_rescue(session, ctx, 1)
	ctx.eq(str(second_asks), str([1]), "同一回合再次濒死仍可由本人用酒自救（T40）")
	ctx.eq(int(session.store.player(1).health), 1, "第二次自救后体力应回到 1")
	ctx.eq(Fixture.hand_ids_of(session, 1, &"jiu").size(), 0, "四张酒应全部用尽")
	ctx.check(not session.kernel.jiu_boost_used(1), "多次自救仍不得计入增伤额度")
	ctx.end_test()


## T41：已使用增伤酒后仍可酒自救；自救不消耗、不改写增伤标记；第二次增伤仍被拒绝；
## 增伤标记由之后使用的杀消耗（A v1.8 3.2 / B 14.2 / CONF-F3-002）。
## 覆盖牌名：jiu（酒）与 sha（杀）的额度交互。
func _test_t41_self_rescue_keeps_boost_quota(ctx: RefCounted) -> void:
	ctx.begin_test("T41：已增伤后自救不改标记，第二次增伤仍被拒绝（B 14.2）")
	var session: RefCounted = Fixture.new_session(7815)
	if not Fixture.require_ready(session, ctx, "自救与增伤额度用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIU_A, Fixture.C_JIU_B, Fixture.C_SHA_BLACK]),
		"测试置景：席位 1 持两张酒与一张杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_JIU_A, [1]).accepted, "使用增伤酒应被接受")
	session.advance()
	ctx.check(session.kernel.jiu_boost_used(1), "本回合增伤额度应已被占用")
	ctx.check(session.kernel.jiu_boost_pending(1), "增伤标记应已生效")
	ctx.check(not Fixture.use_card(session, 1, Fixture.C_JIU_B, [1]).accepted,
		"第二次增伤酒应被拒绝（B 14.2）")
	Fixture.damage_into_dying(session, 1, 1, 5, 1)
	var asks: Array = _drive_self_rescue(session, ctx, 1)
	ctx.eq(str(asks), str([1]), "已增伤后本人濒死仍可用酒自救（T41）")
	ctx.eq(int(session.store.player(1).health), 1, "自救应回复 1 点体力")
	ctx.check(session.kernel.jiu_boost_pending(1), "自救不得消耗或改写增伤标记")
	ctx.check(session.kernel.jiu_boost_used(1), "自救不得重置增伤计数")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.check(not session.kernel.jiu_boost_pending(1), "增伤标记应由使用的杀消耗")
	ctx.check(session.kernel.jiu_boost_used(1), "增伤计数仍应保留本回合已使用的事实")
	ctx.end_test()


## T42：酒自救过程中插入结算后恢复同一救援上下文，不切换成增伤模式；
## 非法救他人（酒）被拒绝且不移牌、不计数（A 2.9 / 2.13 第 10 问；B 14.2；P-007 变更 1 第 5 条）。
## 覆盖牌名：jiu（酒，嵌套：自救插入恢复）、tao（桃，嵌套：他人自救）。
func _test_t42_self_rescue_insertion_resume(ctx: RefCounted) -> void:
	ctx.begin_test("T42：自救插入结算后恢复同一救援上下文；非法救他人被拒绝（B 14.2）")
	var session: RefCounted = Fixture.new_session(7820)
	if not Fixture.require_ready(session, ctx, "自救插入用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	# 把当前回合让给席位 3，使救援轮询从席位 3 开始。
	# 置景必须在席位 3 的出牌询问发布之前完成，否则请求令牌会因手牌变化而失效。
	session.kernel.consume_pending_request()
	session.kernel.start_turn(3)
	ctx.check(Fixture.give(session, 3, [Fixture.C_JIU_A, Fixture.C_JIU_B]),
		"测试置景：席位 3 持两张酒（自救与非法救他人）")
	ctx.check(Fixture.give(session, 5, [Fixture.C_TAO_HEART]), "测试置景：席位 5 持一张桃")
	ctx.check(Fixture.advance_to_play(session), "应能推进到席位 3 的出牌阶段")
	Fixture.damage_into_dying(session, 3, 1, 1, 1)
	var outer: RefCounted = session.pending_request()
	ctx.check(outer != null and int(outer.seat_id) == 3,
		"救援轮询应从当前回合角色（席位 3）开始，先问其本人（A 2.9 第 2 条）")
	if outer == null:
		ctx.end_test()
		return
	var outer_frame_id := int(outer.frame_id)
	ctx.eq(int(outer.context.get("dying_seat_id", -1)), 3, "外层濒死对象应为席位 3")
	# 在外层自救答复前插入席位 5 的濒死结算（嵌套）。
	Fixture.damage_into_dying(session, 5, 1, 3, 1)
	var illegal_tried := false
	var resumed: RefCounted = null
	var guard := 0
	while guard < 40:
		guard += 1
		var current: RefCounted = session.pending_request()
		if current == null:
			session.advance()
			continue
		var reason := str(current.context.get("reason", ""))
		if reason != "rescue_dying":
			ctx.check(false, "嵌套结算期间出现未预期请求：%s" % reason)
			break
		var dying := int(current.context.get("dying_seat_id", -1))
		var seat := int(current.seat_id)
		if dying == 3:
			resumed = current
			break
		if dying != 5:
			ctx.check(false, "救援询问的濒死对象异常：%d" % dying)
			break
		if seat == 3 and not illegal_tried:
			illegal_tried = true
			var illegal: RefCounted = session.submit_decision(3, {
				"request_id": String(current.request_id),
				"revision": int(session.state.revision),
				"kind": "CHOOSE_CARDS", "card_ids": [Fixture.C_JIU_B],
			})
			ctx.check(not illegal.accepted, "酒不可救他人，应被拒绝（A 2.13 第 10 问）")
			ctx.eq(String(Fixture.zone_of(session, Fixture.C_JIU_B)),
				String(session.store.player(3).hand_zone_id), "被拒绝的非法救援不得移动牌")
		if seat == 5:
			ctx.check(Fixture.cards_request(session, 5, [Fixture.C_TAO_HEART]).accepted,
				"席位 5 使用桃自救应被接受")
		else:
			ctx.check(Fixture.cards_request(session, seat, []).accepted, "放弃救援应被接受")
		session.advance()
	ctx.check(illegal_tried, "嵌套救援中应轮到非濒死者席位 3 并被询问")
	ctx.check(resumed != null, "嵌套结算完成后应恢复外层救援询问")
	if resumed == null:
		ctx.end_test()
		return
	ctx.eq(int(resumed.frame_id), outer_frame_id, "恢复的应是同一外层救援帧（B 第 6 章第 3 条）")
	ctx.eq(int(resumed.seat_id), 3, "恢复后仍应询问外层濒死者本人")
	ctx.eq(int(resumed.context.get("dying_seat_id", -1)), 3, "恢复的上下文仍指向外层濒死对象")
	ctx.check(Fixture.event_count(session, EventJournalScript.EVENT_REQUEST_OVERTAKEN) >= 1,
		"被插入结算越过的救援询问应留下越过记录")
	ctx.eq(int(session.store.player(5).health), 1, "嵌套濒死角色应被自己的桃救回")
	ctx.check(Fixture.cards_request(session, 3, [Fixture.C_JIU_A]).accepted,
		"恢复后外层自救使用酒应被接受")
	session.advance()
	ctx.eq(int(session.store.player(3).health), 1, "外层自救后席位 3 体力应为 1")
	ctx.check(not session.store.player(3).dying, "外层角色应脱离濒死")
	ctx.check(not session.kernel.jiu_boost_used(3), "自救与非法救他人均不得计入增伤额度")
	ctx.eq(Fixture.hand_ids_of(session, 3, &"jiu").size(), 1,
		"只有合法的自救酒被消耗，非法答复未移牌")
	ctx.end_test()


## S-02：作用域守卫——非法／过期／未来作用域答复无副作用；活动作用域在窗口关闭后归零
## （B 14.1 / P-007 变更 4 第 7 条；F-SPEC-001 S-02）。
## 覆盖牌名：wuxiekeji（无懈可击，边界：作用域守卫）与 nanmanruqin（南蛮入侵）。
func _test_s02_scope_guards_no_side_effect(ctx: RefCounted) -> void:
	ctx.begin_test("S-02：非法／未来作用域答复无副作用且候选与提交共用校验（B 14.1）")
	var session: RefCounted = Fixture.new_session(7830)
	if not Fixture.require_ready(session, ctx, "作用域守卫用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_NANMAN, Fixture.C_WUXIE_A, Fixture.C_SHAN_HEART]),
		"测试置景：席位 1 持南蛮、无懈与闪")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_NANMAN, [2, 3, 4, 5]).accepted, "使用南蛮应被接受")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and str(request.context.get("reason", "")) == "nullify_window",
		"应建立当前目标的无懈窗口")
	if request == null:
		ctx.end_test()
		return
	var scope_id := int(request.context.get("effect_scope_id", -1))
	ctx.check(scope_id > 0, "无懈询问应携带有效的作用域引用（B 14.1）")
	ctx.eq(session.kernel.active_scope_id(), scope_id, "窗口开放期间该作用域应为当前活动作用域")
	var candidates: Array = session.kernel.nullify_candidates(1, scope_id)
	ctx.check(candidates.has(Fixture.C_WUXIE_A), "无懈可击应是无懈窗口的合法候选")
	ctx.check(not candidates.has(Fixture.C_SHAN_HEART), "闪不是无懈窗口的合法候选")
	ctx.eq(session.kernel.nullify_problem(1, Fixture.C_WUXIE_A, scope_id), "",
		"手牌中的无懈可击对当前作用域应为合法")
	var future_scope := int(session.state.next_scope_id) + 5
	var revision := int(session.state.revision)
	var journal_size: int = session.journal.size()
	var signature: String = session.state_signature()
	ctx.check(session.kernel.nullify_problem(1, Fixture.C_WUXIE_A, future_scope) != "",
		"未来／不存在的作用域应被拒绝（S-02）")
	ctx.check(session.kernel.nullify_problem(1, Fixture.C_WUXIE_A, -1) != "",
		"缺失作用域引用应被拒绝")
	ctx.check(session.kernel.nullify_problem(99, Fixture.C_WUXIE_A, scope_id) != "",
		"不存在的席位应被拒绝")
	ctx.check(session.kernel.nullify_problem(1, Fixture.C_SHAN_HEART, scope_id) != "",
		"非无懈可击的牌应被拒绝")
	ctx.eq(int(session.state.revision), revision, "纯查询式守卫不得改变修订号")
	ctx.eq(session.journal.size(), journal_size, "纯查询式守卫不得写入事件日志")
	ctx.eq(session.state_signature(), signature, "纯查询式守卫不得改变状态签名")
	ctx.check(not session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": revision,
		"kind": "CHOOSE_CARDS", "card_ids": [Fixture.C_SHAN_HEART],
	}).accepted, "非候选牌的答复应被拒绝")
	ctx.check(not session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": revision + 4,
		"kind": "CHOOSE_CARDS", "card_ids": [Fixture.C_WUXIE_A],
	}).accepted, "来自未来的修订号应被拒绝")
	ctx.eq(int(session.state.revision), revision, "被拒绝的答复不得改变修订号")
	ctx.eq(session.journal.size(), journal_size, "被拒绝的答复不得写入事件日志")
	ctx.eq(session.state_signature(), signature, "被拒绝的答复不得改变状态签名")
	ctx.check(session.pending_request() != null, "被拒绝后无懈窗口的询问应保留")
	var result: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "窗口与牌效应正常收敛")
	ctx.eq(session.kernel.active_scope_id(), -1, "窗口关闭后活动作用域应归零")
	var scope: RefCounted = session.kernel.scope(scope_id)
	ctx.check(scope != null and not scope.window_open(), "窗口关闭后不得再视为开放")
	ctx.end_test()


## S-02：无懈可击的 one_effect 目标规则、词表与内容版本一致（B 14.1 / 交接单 S-02 证据要求）。
## 覆盖牌名：wuxiekeji（无懈可击，正常：数据契约）。
func _test_s02_one_effect_wordlist_and_content_version(ctx: RefCounted) -> void:
	ctx.begin_test("S-02：无懈 one_effect 词表与内容版本一致（B 14.1 / 交接单 S-02）")
	var session: RefCounted = Fixture.new_session(7835)
	if not Fixture.require_ready(session, ctx, "one_effect 契约用例"):
		ctx.end_test()
		return
	var definition: RefCounted = session.catalog.definition(&"wuxiekeji")
	ctx.check(definition != null, "无懈可击的牌定义应存在")
	if definition == null:
		ctx.end_test()
		return
	ctx.eq(str(definition.target_rule.get("kind", "")), "one_effect",
		"无懈的目标规则应为效果对象 one_effect（B 14.1）")
	ctx.check(CardEnums.TARGET_KIND_TOKENS.has("one_effect"),
		"目标规则词表应包含 one_effect（A 3.1 / 卡牌数据词表）")
	var evaluator: RefCounted = session.kernel.action_validator().target_rule_evaluator()
	var parsed: Dictionary = evaluator.parse(definition.target_rule)
	ctx.check(bool(parsed.get("supported", false)), "one_effect 应被求值器支持")
	ctx.check(evaluator.is_effect_object(parsed), "应判定为效果对象目标规则")
	ctx.eq(evaluator.legal_targets(parsed, 1).size(), 0,
		"效果对象目标不产生角色席位候选（B 14.1）")
	ctx.check(evaluator.validate_targets(parsed, 1, [1]) != "",
		"效果对象目标的角色目标列表必须为空（B 14.1）")
	# Current content includes the later target/settlement changes; legacy snapshots
	# using content-f3-1 remain explicitly rejected by test_f4b_snapshot.
	ctx.eq(VersionDeclaration.CONTENT_VERSION, "content-f3-2",
		"one_effect 契约应保留在当前内容版本 content-f3-2 中")
	ctx.eq(String(session.state.content_version), VersionDeclaration.CONTENT_VERSION,
		"会话内容版本应与版本声明一致")
	ctx.eq(String(session.state.batch), VersionDeclaration.BATCH, "会话批次应与当前版本声明一致")
	ctx.eq(String(session.state.ruleset_version), VersionDeclaration.RULESET_VERSION,
		"会话规则版本应与当前版本声明一致")
	ctx.eq(String(session.state.architecture_version), VersionDeclaration.ARCHITECTURE_VERSION,
		"会话架构版本应与当前版本声明一致")
	ctx.end_test()


## P-007／T4：延时锦囊在使用时不建立无懈窗口，而在其判定阶段开始结算该效果时建立；
## 判定未通过时跳过对应阶段且不产生该阶段时机（A 2.5 / 2.12 T4）。
## 覆盖牌名：lebusishu（乐不思蜀，正常＋跨轮边界）。
func _test_p007_delayed_trick_window_is_t4(ctx: RefCounted) -> void:
	ctx.begin_test("P-007/T4：乐不思蜀的无懈窗口在判定阶段建立并跳过出牌阶段（A 2.5 / 2.12 T4）")
	var session: RefCounted = Fixture.new_session(7840)
	if not Fixture.require_ready(session, ctx, "延时窗口 T4 用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_LEBUSISHU]), "测试置景：席位 1 持乐不思蜀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_LEBUSISHU, [2]).accepted,
		"对席位 2 使用乐不思蜀应被接受")
	var first: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(first["stop_reason"]), "stop_at_turn", "回合 1 应正常结束")
	ctx.eq(str(Fixture.ask_seats(first["asks"], "nullify_window")), str([]),
		"使用延时锦囊时不得立即建立无懈窗口（T4）")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_LEBUSISHU)),
		String(session.store.player(2).judgment_zone_id), "乐不思蜀应置入目标判定区")
	ctx.eq(int(session.kernel.effect_seat_id(Fixture.C_LEBUSISHU)), 1,
		"延时锦囊应登记原使用者锚点（B 14.1）")
	var placed: Array = Fixture.actions(session, "delayed_trick_placed")
	ctx.eq(placed.size(), 1, "应记录一次延时锦囊置入")
	if placed.size() == 1:
		ctx.eq(str((placed[0] as Dictionary).get("nullify_window", "")), "judgment_phase_T4",
			"置入时应声明无懈窗口在判定阶段 T4（P-007 变更 4 第 3 条）")
	# 判定阶段结算：先停在回合 5（席位 2）判定阶段建立的无懈窗口，再把判定牌置为黑桃 A，
	# 然后继续——这样判定自然翻出的牌是受控的（判定阶段早于该回合的摸牌阶段）。
	var later: Dictionary = Fixture.auto(session, {"stop_at_turn": 5})
	ctx.eq(str(later["stop_reason"]), "stop_at_turn", "应停在回合 5 的第一个请求")
	var pending: RefCounted = session.pending_request()
	ctx.check(pending != null
		and str(pending.context.get("reason", "")) == "nullify_window"
		and int(pending.context.get("card_id", -1)) == Fixture.C_LEBUSISHU,
		"回合 5 判定阶段应先建立乐不思蜀的无懈窗口（T4）")
	ctx.check(Fixture.set_deck_top_matching(session, "not_heart") >= 0,
		"测试置景：在判定牌生效前把牌堆顶置为判定非红桃的牌")
	var tail: Dictionary = Fixture.auto(session, {"stop_at_turn": 6})
	ctx.eq(str(tail["stop_reason"]), "stop_at_turn", "驱动应到达回合 6 的第一个请求")
	# 无懈窗口的询问次数以 CHOICE_REQUESTED 日志为准：分段驱动不会把同一请求重复计数。
	var window: Array = Fixture.requests_where(
		Fixture.published_requests(session, "nullify_window"), "card_id", Fixture.C_LEBUSISHU
	)
	ctx.eq(str(Fixture.request_seats(window)), str([1, 5, 4, 3, 2]),
		"判定阶段应为该延时锦囊建立完整的一轮无懈窗口（T4 / P-007 变更 4 第 5 条）")
	var window_anchor_ok := not window.is_empty()
	for record in window:
		var context: Dictionary = ((record as Dictionary).get("context", {}) as Dictionary)
		if int(context.get("anchor_seat_id", -1)) != 1 \
				or int(context.get("affected_seat_id", -1)) != 2 \
				or int(context.get("source_seat_id", -1)) != 1:
			window_anchor_ok = false
	ctx.check(window_anchor_ok, "延时窗口应从原使用者起问并作用于判定区持有者（B 14.1）")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_LEBUSISHU)), "zone:discard_pile",
		"结算完成的延时锦囊应进入弃牌堆（A 2.5）")
	var play_started_for_target := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_PHASE_STARTED):
		var item: Dictionary = record
		if int(item.get("turn_number", -1)) == 5 and int(item.get("phase", -1)) == F2Enums.Phase.PLAY:
			play_started_for_target += 1
	ctx.eq(play_started_for_target, 0, "判定未通过时不得产生被跳过阶段的开始时时机（A 2.5）")
	var skip_recorded := false
	for record in Fixture.actions(session, "phase_skipped"):
		var item: Dictionary = record
		if int(item.get("turn_number", -1)) == 5 \
				and int(item.get("skipped_phase", -1)) == F2Enums.Phase.PLAY:
			skip_recorded = true
	ctx.check(skip_recorded, "应记录一次出牌阶段被跳过（乐不思蜀）")
	ctx.end_test()


## P-007／T4：兵粮寸断的判定未通过（非梅花）时跳过摸牌阶段，且不产生该阶段时机
## （A 2.5 / 2.12 T4；延时锦囊的窗口在其判定阶段建立）。
## 覆盖牌名：bingliangcunduan（兵粮寸断，正常＋边界）。
func _test_p007_supply_shortage_skips_draw_phase(ctx: RefCounted) -> void:
	ctx.begin_test("P-007/T4：兵粮寸断判定未通过时跳过摸牌阶段（A 2.5 / 3.4）")
	var session: RefCounted = Fixture.new_session(7845)
	if not Fixture.require_ready(session, ctx, "兵粮寸断用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_BINGLIANG]), "测试置景：席位 1 持兵粮寸断")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_BINGLIANG, [2]).accepted,
		"对距离 1 的席位 2 使用兵粮寸断应被接受")
	var first: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(first["stop_reason"]), "stop_at_turn", "回合 1 应正常结束")
	ctx.eq(str(Fixture.ask_seats(first["asks"], "nullify_window")), str([]),
		"使用延时锦囊时不得立即建立无懈窗口（T4）")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_BINGLIANG)),
		String(session.store.player(2).judgment_zone_id), "兵粮寸断应置入目标判定区")
	ctx.eq(int(session.kernel.effect_seat_id(Fixture.C_BINGLIANG)), 1, "应登记原使用者锚点")
	# 回合 5 = 席位 2：先停在判定阶段的无懈窗口，再置非梅花判定牌并继续。
	var later: Dictionary = Fixture.auto(session, {"stop_at_turn": 5})
	ctx.eq(str(later["stop_reason"]), "stop_at_turn", "应停在回合 5 的第一个请求")
	var pending: RefCounted = session.pending_request()
	ctx.check(pending != null
		and str(pending.context.get("reason", "")) == "nullify_window"
		and int(pending.context.get("card_id", -1)) == Fixture.C_BINGLIANG,
		"回合 5 判定阶段应先建立兵粮寸断的无懈窗口（T4）")
	ctx.check(Fixture.set_deck_top_matching(session, "not_club") >= 0,
		"测试置景：把牌堆顶置为判定非梅花的牌")
	var tail: Dictionary = Fixture.auto(session, {"stop_at_turn": 6})
	ctx.eq(str(tail["stop_reason"]), "stop_at_turn", "驱动应到达回合 6 的第一个请求")
	var window: Array = Fixture.requests_where(
		Fixture.published_requests(session, "nullify_window"), "card_id", Fixture.C_BINGLIANG
	)
	ctx.eq(str(Fixture.request_seats(window)), str([1, 5, 4, 3, 2]),
		"判定阶段的无懈窗口应从原使用者起逆时针询问全部存活角色"
		+ "（T4 / P-007 变更 4 第 5 条）")
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_BINGLIANG)), "zone:discard_pile",
		"结算完成的兵粮寸断应进入弃牌堆（A 2.5）")
	var draw_started_for_target := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_PHASE_STARTED):
		var item: Dictionary = record
		if int(item.get("turn_number", -1)) == 5 and int(item.get("phase", -1)) == F2Enums.Phase.DRAW:
			draw_started_for_target += 1
	ctx.eq(draw_started_for_target, 0, "判定未通过时不得产生被跳过的摸牌阶段时机（A 2.5）")
	var control_draw := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_PHASE_STARTED):
		var item: Dictionary = record
		if int(item.get("turn_number", -1)) == 4 and int(item.get("phase", -1)) == F2Enums.Phase.DRAW:
			control_draw += 1
	ctx.eq(control_draw, 1, "对照：上一回合的摸牌阶段照常产生时机")
	ctx.eq(session.zones.hand_count(2), 0, "被跳过摸牌阶段的角色不应获得手牌")
	var skip_recorded := false
	for record in Fixture.actions(session, "phase_skipped"):
		var item: Dictionary = record
		if int(item.get("turn_number", -1)) == 5 \
				and int(item.get("skipped_phase", -1)) == F2Enums.Phase.DRAW:
			skip_recorded = true
	ctx.check(skip_recorded, "应记录一次摸牌阶段被跳过（兵粮寸断）")
	ctx.end_test()


## P-007 变更 2：主公杀死忠臣且三个区域皆空时，只产生一条惩罚业务摘要且总数为 0，
## 不产生虚假的区域移动（B 14.3）。
## 覆盖牌名：（死亡奖惩机制；与卡牌无关的规则摘要）。
func _test_p007_lord_zero_card_punishment_summary(ctx: RefCounted) -> void:
	ctx.begin_test("P-007：零牌主公惩罚只有一条摘要且总数为 0（B 14.3）")
	var session: RefCounted = Fixture.new_session(7850)
	if not Fixture.require_ready(session, ctx, "零牌主公惩罚用例"):
		ctx.end_test()
		return
	ctx.eq(session.zones.hand_count(1), 0, "用例前置：主公手牌为空")
	ctx.eq(session.zones.equipment_count(1), 0, "用例前置：主公装备区为空")
	ctx.eq(session.zones.treasure_count(1), 0, "用例前置：主公宝物区为空")
	session.kernel.start_death(2, 1, &"test_lord_kill_loyalist")
	session.advance()
	ctx.check(not session.store.player(2).alive, "席位 2 应已阵亡")
	ctx.check(session.store.player(2).camp_id == &"camp_lord",
		"用例前置：席位 2 应为忠臣（主公阵营）")
	var rewards: Array = Fixture.events(session, EventJournalScript.EVENT_DEATH_REWARD)
	ctx.eq(rewards.size(), 1, "三个区域皆空时也只应产生一条惩罚摘要（B 14.3 第 2 条）")
	if rewards.size() == 1:
		var summary: Dictionary = rewards[0]
		ctx.eq(str(summary.get("rule", "")), "lord_kill_loyalist_discard_all",
			"摘要的业务规则标记应为 lord_kill_loyalist_discard_all")
		ctx.eq(int(summary.get("discarded", -1)), 0, "空区域时摘要总数应为 0")
		ctx.eq(str(summary.get("discarded_card_ids", [])), str([]), "摘要的牌列表应为空")
	var punishment_moves := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_ZONE_MOVE):
		if str((record as Dictionary).get("reason", "")) == "lord_punish":
			punishment_moves += 1
	ctx.eq(punishment_moves, 0, "空区域不得产生虚假的惩罚区域移动")
	ctx.check(session.state.victory == null, "仅阵亡一名忠臣时游戏应继续（A 2.3 判定表第 2 行）")
	ctx.end_test()


## P-007 变更 3：终局后只做技术收尾，记录一次 GAME_FINISHED，重复推进不再改写结果
## （B 14.4；A 2.3）。
## 覆盖牌名：（终局收尾机制）。
func _test_p007_terminal_cleanup_dedup(ctx: RefCounted) -> void:
	ctx.begin_test("P-007：终局收尾只记录一次 GAME_FINISHED 且幂等（B 14.4）")
	var session: RefCounted = Fixture.new_session(7860)
	if not Fixture.require_ready(session, ctx, "终局收尾用例"):
		ctx.end_test()
		return
	session.kernel.start_death(1, 3, &"test_lord_death")
	var first: RefCounted = session.advance()
	ctx.check(session.state.victory != null, "主公阵亡应立即产生终局结果（A 2.3 判定表第 4 行）")
	if session.state.victory != null:
		ctx.eq(String(session.state.victory.winning_camp), "camp_rebel", "主公阵亡应由反贼阵营获胜")
	ctx.eq(String(first.status), String(AdvanceResultScript.STATUS_FINISHED), "首次推进应返回 FINISHED")
	ctx.eq(int(session.state.termination_state), 2, "终局状态应为 FINISHED")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"应恰好记录一次 GAME_FINISHED")
	ctx.eq(session.zones.cards_in(ZoneIds.PROCESSING).size(), 0, "技术收尾后处理区应为空")
	ctx.eq(session.kernel.stack.depth(), 0, "技术收尾后结算栈应清空")
	ctx.check(session.pending_request() == null, "终局后不得残留待答请求")
	var second: RefCounted = session.advance()
	ctx.eq(String(second.status), String(AdvanceResultScript.STATUS_FINISHED), "重复推进仍应返回 FINISHED")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"重复推进不得重复记录 GAME_FINISHED")
	ctx.eq(int(session.state.termination_state), 2, "重复推进不得改变终局状态")
	ctx.eq(session.kernel.stack.depth(), 0, "重复推进不得重新压入结算帧")
	ctx.end_test()


## S-04：插入结算期间父帧步骤与游标保持不变；越过后的普通响应询问重新发布并可继续答复
## （B 第 4、6 章；P-007 变更 4 第 6 条；F-SPEC-001 S-04）。
## 覆盖牌名：nanmanruqin（南蛮入侵，嵌套：目标响应期间插入结算）。
func _test_s04_frame_recovery_and_pending_state(ctx: RefCounted) -> void:
	ctx.begin_test("S-04：目标响应期间插入结算后父帧游标不变且重新询问（B 第 4、6 章）")
	var session: RefCounted = Fixture.new_session(7870)
	if not Fixture.require_ready(session, ctx, "帧恢复用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_NANMAN]), "测试置景：席位 1 持南蛮入侵")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_NANMAN, [2, 3, 4, 5]).accepted, "使用南蛮应被接受")
	var stopped: Dictionary = Fixture.auto(session, {"stop_at_reason": "trick_target_response"})
	ctx.eq(str(stopped["stop_reason"]), "stop_at_reason", "应停在当前目标的出杀响应询问")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and int(request.seat_id) == 5
		and str(request.context.get("reason", "")) == "trick_target_response",
		"当前目标（使用者逆时针下家席位 5）应收到出杀响应询问")
	if request == null:
		ctx.end_test()
		return
	var trick_frame_id := int(request.frame_id)
	var before: Dictionary = Fixture.cursor_of(session, trick_frame_id)
	ctx.eq(str(before.get("step_name", "")), "TARGET_RESPONSE", "询问应来自 TARGET_RESPONSE 步骤")
	# 在响应答复前插入一次伤害→濒死结算（新帧压栈，父帧游标不变）。
	Fixture.damage_into_dying(session, 3, 1, 1, 1)
	var inside: Dictionary = Fixture.cursor_of(session, trick_frame_id)
	ctx.eq(int(inside.get("step_cursor", -1)), int(before.get("step_cursor", -2)),
		"插入结算期间父帧步骤游标必须保持不变（B 第 6 章第 3 条）")
	ctx.eq(str(inside.get("step_name", "")), str(before.get("step_name", "")),
		"插入结算期间父帧步骤名必须保持不变")
	ctx.eq(int(inside.get("current_target_seat_id", -1)), 5, "父帧当前目标不应改变")
	ctx.check(session.kernel.stack.top() != null
		and session.kernel.stack.top().kind_token() == "DYING",
		"栈顶应为插入的濒死帧（后进先出）")
	var inserted: RefCounted = session.pending_request()
	ctx.check(inserted != null and str(inserted.context.get("reason", "")) == "rescue_dying",
		"插入结算应接管待答请求（濒死救援）")
	var resumed: Dictionary = Fixture.auto(session, {"stop_at_reason": "trick_target_response"})
	ctx.eq(str(resumed["stop_reason"]), "stop_at_reason", "插入结算后应重新发布出杀响应询问")
	var again: RefCounted = session.pending_request()
	ctx.check(again != null and int(again.frame_id) == trick_frame_id
		and int(again.seat_id) == 5 and str(again.context.get("reason", "")) == "trick_target_response",
		"重新发布的询问应来自同一父帧与同一目标")
	ctx.check(Fixture.event_count(session, EventJournalScript.EVENT_REQUEST_OVERTAKEN) >= 1,
		"被越过的询问应留下越过记录（B 第 10 章）")
	var after: Dictionary = Fixture.cursor_of(session, trick_frame_id)
	ctx.eq(int(after.get("step_cursor", -1)), int(before.get("step_cursor", -2)),
		"恢复后父帧游标应回到插入前的位置")
	ctx.eq(int(after.get("target_cursor", -1)), int(before.get("target_cursor", -2)),
		"恢复后原牌目标游标不应改变")
	ctx.check(Fixture.cards_request(session, 5, []).accepted, "恢复后放弃出杀应被接受")
	# 当前目标结算后才进入下一目标；下一目标同样先建立自己的无懈窗口，再发出出杀响应询问
	# （P-007 变更 4 第 5、6 条），因此用带原因标记的驱动推进到该响应询问再断言。
	var next_target: Dictionary = Fixture.auto(session, {"stop_at_reason": "trick_target_response"})
	ctx.eq(str(next_target["stop_reason"]), "stop_at_reason", "应停在下一目标的出杀响应询问")
	ctx.eq(int(session.store.player(5).health), 3, "当前目标未出杀应受到 1 点伤害")
	ctx.eq(int(session.store.player(4).health), 4,
		"下一目标尚未结算，不应受伤（P-007 变更 3 第 1 条）")
	var following: RefCounted = session.pending_request()
	ctx.check(following != null and int(following.seat_id) == 4
		and str(following.context.get("reason", "")) == "trick_target_response",
		"当前目标完整结算后才进入下一目标（P-007 变更 4 第 6 条）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 2,
		"此时应只有插入濒死的伤害与当前目标的南蛮伤害各一次")
	ctx.end_test()


## 驱动一次「本人自救」：轮到指定席位时使用其手牌中的酒，其余救援者一律放弃。
## 返回实际被询问的席位序列（按询问顺序）。
func _drive_self_rescue(
	session: RefCounted, ctx: RefCounted, seat_id: int, limit: int = 20
) -> Array:
	var asked: Array = []
	var guard := 0
	while guard < limit:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			break
		if str(request.context.get("reason", "")) != "rescue_dying":
			break
		asked.append(int(request.seat_id))
		if int(request.seat_id) == seat_id:
			var jiu_ids: Array = Fixture.hand_ids_of(session, seat_id, &"jiu")
			if jiu_ids.is_empty():
				ctx.check(false, "自救者应持有酒（测试置景不足）")
				break
			ctx.check(Fixture.cards_request(session, seat_id, [int(jiu_ids[0])]).accepted,
				"濒死自救使用酒应被接受（P-007 变更 1 第 1 条）")
		else:
			ctx.check(Fixture.cards_request(session, int(request.seat_id), []).accepted,
				"放弃救援应被接受")
		session.advance()
	return asked
