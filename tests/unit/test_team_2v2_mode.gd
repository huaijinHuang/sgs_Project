extends RefCounted
const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const Session = preload("res://src/rules/state/game_session.gd")
const ModeRepository = preload("res://src/data/mode_repository.gd")
const Team2v2Victory = preload("res://src/rules/victory/team_2v2_victory.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_team_2v2_mode")
	_test_mode_definition(ctx)
	_test_team_seating_and_turns(ctx)
	_test_victory_evaluator(ctx)
	_test_in_game_death_and_victory(ctx)
	_test_snapshot_restore(ctx)

func _test_mode_definition(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 模式配置定义正确且符合两队对抗规则")
	var mode: RefCounted = ModeRepository.by_id(ModeRepository.MODE_ID_2V2)
	ctx.check(mode != null, "2v2 模式成功通过 by_id 解析")
	ctx.eq(mode.mode_id, ModeRepository.MODE_ID_2V2, "mode_id 为 team_2v2")
	ctx.eq(mode.min_players, 4, "最小人数为 4")
	ctx.eq(mode.max_players, 4, "最大人数为 4")
	ctx.eq(mode.starting_hand_size, 4, "起始手牌为 4")
	ctx.eq(mode.lord_max_health_bonus, 0, "无主公体力加成")
	ctx.eq(mode.lord_identity_id, &"", "无主公身份")
	ctx.check(mode.supports_player_count(4), "支持 4 人局")
	ctx.check(not mode.supports_player_count(3), "不支持 3 人局")
	ctx.check(not mode.supports_player_count(5), "不支持 5 人局")
	var counts: Dictionary = mode.identity_count(4)
	ctx.eq(counts[ModeRepository.IDENTITY_TEAM_A], 2, "队伍一占 2 人")
	ctx.eq(counts[ModeRepository.IDENTITY_TEAM_B], 2, "队伍二占 2 人")
	ctx.eq(mode.camp_of_identity(ModeRepository.IDENTITY_TEAM_A), ModeRepository.CAMP_TEAM_A, "队伍一映射至队伍一阵营")
	ctx.eq(mode.camp_of_identity(ModeRepository.IDENTITY_TEAM_B), ModeRepository.CAMP_TEAM_B, "队伍二映射至队伍二阵营")
	ctx.check(ModeRepository.mode_ids().has(ModeRepository.MODE_ID_2V2), "mode_ids 包含 team_2v2")
	ctx.end_test()

func _test_team_seating_and_turns(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 座次与队伍绑定：1/4 号位队伍一，2/3 号位队伍二，全员明置")
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261101, 4, ModeRepository.MODE_ID_2V2), "2v2 开局建立成功")
	var kernel: RefCounted = session.kernel
	var order: Array = kernel.numbered_seat_ids()
	ctx.eq(order.size(), 4, "对局座次包含 4 个席位")
	
	# 验证 1/4 号位为队伍一，2/3 号位为队伍二
	var seat_1: int = int(order[0]) # 1 号位
	var seat_2: int = int(order[1]) # 2 号位
	var seat_3: int = int(order[2]) # 3 号位
	var seat_4: int = int(order[3]) # 4 号位

	ctx.eq(kernel.seat_number(seat_1), 1, "首位对应 1 号位")
	ctx.eq(kernel.seat_number(seat_2), 2, "次位对应 2 号位")
	ctx.eq(kernel.seat_number(seat_3), 3, "第三位对应 3 号位")
	ctx.eq(kernel.seat_number(seat_4), 4, "第四位对应 4 号位")

	var p1: RefCounted = session.store.player(seat_1)
	var p2: RefCounted = session.store.player(seat_2)
	var p3: RefCounted = session.store.player(seat_3)
	var p4: RefCounted = session.store.player(seat_4)

	ctx.eq(p1.identity_id, ModeRepository.IDENTITY_TEAM_A, "1 号位身份为队伍一")
	ctx.eq(p1.camp_id, ModeRepository.CAMP_TEAM_A, "1 号位阵营为队伍一阵营")
	ctx.eq(p4.identity_id, ModeRepository.IDENTITY_TEAM_A, "4 号位身份为队伍一")
	ctx.eq(p4.camp_id, ModeRepository.CAMP_TEAM_A, "4 号位阵营为队伍一阵营")

	ctx.eq(p2.identity_id, ModeRepository.IDENTITY_TEAM_B, "2 号位身份为队伍二")
	ctx.eq(p2.camp_id, ModeRepository.CAMP_TEAM_B, "2 号位阵营为队伍二阵营")
	ctx.eq(p3.identity_id, ModeRepository.IDENTITY_TEAM_B, "3 号位身份为队伍二")
	ctx.eq(p3.camp_id, ModeRepository.CAMP_TEAM_B, "3 号位阵营为队伍二阵营")

	for seat_id in order:
		var p: RefCounted = session.store.player(int(seat_id))
		ctx.check(not p.is_lord, "2v2 模式无主公身份")
		ctx.eq(p.identity_reveal, F2Enums.IdentityReveal.PUBLIC, "2v2 全员身份自始明置")
		ctx.eq(p.max_health, 4, "无主公体力上限加成，全员体力上限为基础值 4")

	# 验证回合轮转为 1 -> 2 -> 3 -> 4 -> 1
	for _tick in range(120):
		session.advance()
		var starts: Array = session.journal.by_type(&"TURN_STARTED")
		if starts.size() >= 5: break
		var request: RefCounted = session.pending_request()
		if request == null: break
		var answer: Dictionary
		if request.kind_token() == "CHOOSE_ACTION":
			answer = Fixture.pass_answer(session)
		else:
			answer = Fixture.cards_answer(session, request.card_candidates.slice(0, request.min_count))
		session.submit_decision(request.seat_id, answer)

	var actual: Array = []
	for event in session.journal.by_type(&"TURN_STARTED"):
		actual.append(kernel.seat_number(int(event.seat_id)))
	ctx.eq(actual, [1, 2, 3, 4, 1], "权威回合推进顺序为 1→2→3→4→1（两队交替：队1→队2→队2→队1）")

	session.close()
	ctx.end_test()

func _test_victory_evaluator(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 胜负判定策略单元测试（纯判定无副作用）")
	var mode: RefCounted = ModeRepository.by_id(ModeRepository.MODE_ID_2V2)
	var strategy: RefCounted = Team2v2Victory.new()
	strategy.setup(mode)
	
	# 席位 1, 2 为队伍一；席位 3, 4 为队伍二
	var identities := {
		1: ModeRepository.IDENTITY_TEAM_A,
		2: ModeRepository.IDENTITY_TEAM_A,
		3: ModeRepository.IDENTITY_TEAM_B,
		4: ModeRepository.IDENTITY_TEAM_B,
	}

	# 1. 全部存活 -> 继续
	var res1: Dictionary = strategy.evaluate([1, 2, 3, 4], identities)
	ctx.check(not bool(res1["finished"]), "全员存活游戏继续")
	ctx.eq(int(res1["reason_code"]), 0, "继续 reason_code 为 0")

	# 2. 队伍一存活 [1, 2]，队伍二死一人存活 [3] -> 继续
	var res2: Dictionary = strategy.evaluate([1, 2, 3], identities)
	ctx.check(not bool(res2["finished"]), "队伍二尚存 1 人，游戏继续")

	# 3. 队伍二全部阵亡，队伍一存活 [1] -> 队伍一获胜
	var res3: Dictionary = strategy.evaluate([1], identities)
	ctx.check(bool(res3["finished"]), "队伍二全员阵亡，游戏结束")
	ctx.eq(StringName(res3["winning_camp"]), ModeRepository.CAMP_TEAM_A, "队伍一阵营胜")
	ctx.eq(int(res3["reason_code"]), 1, "队伍一获胜 reason_code 为 1")
	ctx.eq(res3["surviving_members"], [1], "存活成员为席位 1")

	# 4. 队伍一全部阵亡，队伍二存活 [3, 4] -> 队伍二获胜
	var res4: Dictionary = strategy.evaluate([3, 4], identities)
	ctx.check(bool(res4["finished"]), "队伍一全员阵亡，游戏结束")
	ctx.eq(StringName(res4["winning_camp"]), ModeRepository.CAMP_TEAM_B, "队伍二阵营胜")
	ctx.eq(int(res4["reason_code"]), 2, "队伍二获胜 reason_code 为 2")
	ctx.eq(res4["surviving_members"], [3, 4], "存活成员为席位 3, 4")

	# 5. 全员阵亡 -> 平局
	var res5: Dictionary = strategy.evaluate([], identities)
	ctx.check(bool(res5["finished"]), "全员阵亡游戏结束")
	ctx.eq(StringName(res5["winning_camp"]), &"", "平局无获胜阵营")
	ctx.eq(int(res5["reason_code"]), 3, "平局 reason_code 为 3")

	ctx.end_test()

func _test_in_game_death_and_victory(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 对局内实机伤害、濒死与灭队获胜结算")
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261102, 4, ModeRepository.MODE_ID_2V2), "建立 2v2 对局")
	var order: Array = session.kernel.numbered_seat_ids()
	var seat_1 := int(order[0]) # 队一
	var seat_2 := int(order[1]) # 队二
	var seat_3 := int(order[2]) # 队二
	var seat_4 := int(order[3]) # 队一

	session.advance()

	# 击杀队伍二的 2 号位角色（设体力为 1，受 1 点伤害进入濒死）
	Fixture.damage_into_dying(session, seat_2, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.check(not session.store.player(seat_2).alive, "队伍二 2 号位角色阵亡")
	ctx.check(not session.kernel.finished, "队伍二仍有 3 号位存活，对局继续")

	# 击杀队伍二的 3 号位角色 -> 队伍二灭队
	Fixture.damage_into_dying(session, seat_3, 1)
	Fixture.drive_rescue(session, -1)
	for _i in range(10):
		session.advance()
		if session.kernel.finished: break
	ctx.check(not session.store.player(seat_3).alive, "队伍二 3 号位角色阵亡")
	ctx.check(session.kernel.finished, "队伍二全员阵亡，内核状态标记终局")
	ctx.check(session.state.victory != null, "权威胜负结果已生成")
	ctx.eq(session.state.victory.winning_camp, ModeRepository.CAMP_TEAM_A, "队伍一阵营获胜")
	ctx.eq(session.state.victory.surviving_members, [seat_1, seat_4], "获胜阵营存活成员为 1 号位与 4 号位")

	session.close()
	ctx.end_test()

func _test_snapshot_restore(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 存档导出与恢复保留模式与胜负策略")
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261103, 4, ModeRepository.MODE_ID_2V2), "建立 2v2 对局")
	session.advance()
	var order: Array = session.kernel.numbered_seat_ids()
	var dumped: Dictionary = Full.export_session(session)
	var restored: Dictionary = Full.restore(dumped)
	ctx.check(restored.ok, "2v2 存档恢复成功：" + str(restored.get("error", "")))
	if restored.ok:
		var r_kernel: RefCounted = restored.session.kernel
		ctx.eq(r_kernel.state.mode_id, ModeRepository.MODE_ID_2V2, "恢复后 mode_id 保持 team_2v2")
		ctx.eq(r_kernel.numbered_seat_ids(), order, "恢复后座次保持")
		ctx.eq(r_kernel.victory_strategy.strategy_id, &"team_2v2", "恢复后使用 team_2v2 胜负策略")
		restored.session.close()
	session.close()
	ctx.end_test()
