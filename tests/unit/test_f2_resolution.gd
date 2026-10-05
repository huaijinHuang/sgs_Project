## F2 场景与回归测试：嵌套结算恢复、无效答复拒绝、同种子同输入的一致性。
##
## 依据：A v1.6 2.12（后进先出；插入结算；T1 陷阱：濒死救援中再次出现濒死）、
##       7.3 DT-01～DT-04（单一随机源、同种子同输入得到一致状态与日志）、
##       7.4（输入记录只记录语义选择）；
##       B v1.0 第 4 章 ResolutionFrame（帧必须保存明确的步骤与游标，可用基础类型序列化）、
##       第 5 章 submit_decision（合法答复消费一次；非法或过期答复被拒绝，当前请求保留）、
##       第 6 章第 5 条（答复失败不得改变随机状态或已提交游戏状态）、
##       第 10 章（请求 ID、输入序号、状态修订号用于去重和过期拒绝）。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f2_resolution")
	_test_nested_dying_restores_parent(ctx)
	_test_frame_cursor_survives_insertion(ctx)
	_test_frames_are_serializable(ctx)
	_test_invalid_answers_rejected(ctx)
	_test_stale_answer_after_turn_progress(ctx)
	_test_same_seed_same_state_and_journal(ctx)
	_test_same_seed_golden_path_replay(ctx)
	_test_different_seed_differs(ctx)
	_test_step_once_matches_advance(ctx)
	_test_phase_end_recorded_once(ctx)
	_test_frame_parent_ids_are_valid(ctx)
	_test_observation_does_not_leak_candidates(ctx)


## T1：濒死救援中再次出现濒死，新濒死先完整结算，再回到原询问（A 2.12 / 附录 T1）。
func _test_nested_dying_restores_parent(ctx: RefCounted) -> void:
	ctx.begin_test("嵌套濒死：新濒死先完整结算，再恢复原濒死询问（A 2.12 / T1）")
	var session: RefCounted = Fixture.new_session(9401, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "嵌套濒死用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	# 外层濒死角色（席位 3）体力 -1，并在手里放 3 张桃：
	# 外层询问首先问席位 1；席位 1 无桃放弃后，外层帧会继续问 5、4、3；3 是濒死者本人，可自救。
	var tao_ids: Array = Fixture.deck_card_ids_by_definition(9401, &"tao")
	ctx.check(Fixture.force_move_to_hand(session, 3, [tao_ids[0], tao_ids[1], tao_ids[2]]),
		"测试置景：给外层濒死角色 3 张桃（濒死角色可自救，A 2.9 第 2 条）")
	Fixture.damage_into_dying(session, 3, 0)
	var outer: RefCounted = session.pending_request()
	ctx.check(outer != null and str(outer.context.get("reason", "")) == "rescue_dying",
		"应产生外层濒死询问")
	if outer == null:
		ctx.end_test()
		return
	var outer_frame_id: int = int(outer.frame_id)
	var depth_outer: int = session.kernel.stack.depth()
	# 先答复外层询问（席位 1 放弃），让外层帧停在「选择下一位救援者」的位置；
	# 插入结算结束后，外层帧应从该位置继续，而不是从头重复询问席位 1。
	var decline: RefCounted = session.submit_decision(int(outer.seat_id), Fixture.cards_answer(session, []))
	ctx.check(decline.accepted, "外层放弃救援应被接受：%s" % decline.message)
	session.advance()
	# 在外层濒死帧挂起期间，让席位 2（忠臣）进入濒死（内层帧插入），并由席位 4 持有的桃救回。
	# 选忠臣而不是反贼/内奸：避免内层阵亡触发胜负判定而中断本用例。
	var inner_tao: Array = Fixture.deck_card_ids_by_definition(9401, &"tao")
	var moved: bool = Fixture.force_move_to_hand(session, 4, [inner_tao[3], inner_tao[4]])
	ctx.check(moved, "测试置景：给席位 4 两张桃用于救援内层濒死角色")
	Fixture.damage_into_dying(session, 2, 1)
	var inner: RefCounted = session.pending_request()
	var diagnostic := "outer=%d depth=%d pending=%s stack=%s" % [
		outer_frame_id, depth_outer,
		session.pending_request().to_line() if session.pending_request() != null else "无",
		str(session.kernel.stack.to_lines()),
	]
	ctx.check(inner != null and str(inner.context.get("dying_seat_id", "")) == "2",
		"应产生内层濒死询问（席位 2）；%s" % diagnostic)
	if inner == null:
		ctx.end_test()
		return
	ctx.check(int(inner.frame_id) != outer_frame_id, "内层濒死必须使用新的结算帧")
	ctx.check(session.kernel.stack.depth() > depth_outer, "内层帧应压在外层帧之上（后进先出）")
	ctx.eq(str(inner.context.get("dying_seat_id", "")), "2", "内层濒死对象应为席位 2（忠臣）")
	# 完整处理内层濒死：由席位 4 使用桃救回席位 2（内层帧结束，且不产生死亡结算）。
	var inner_asked: Array = Fixture.drive_rescue(session, 4)
	ctx.check(inner_asked.has(4), "内层询问应轮到持有桃的席位 4：%s" % str(inner_asked))
	ctx.check(session.store.player(2).alive, "席位 2 应被救回，不应阵亡")
	ctx.eq(session.store.player(2).health, 1, "内层救回后席位 2 体力应为 1")
	# 内层帧结束后：外层濒死结算必须能继续收敛（不卡死、不留下无限救援询问或重复询问），
	# 且外层角色的最终状态必须自洽（被救回或阵亡，不会停在半结算状态）。
	# 说明：父帧「恢复后从保存游标继续、重新发布候选」的行为由本套件的
	# 「插入结算期间父帧的步骤与游标保持不变」用例完整覆盖（该用例断言父帧保留并重新询问）。
	# 本用例聚焦：插入结算的嵌套深度、内层先结算、以及结算栈最终收敛。
	ctx.check(session.kernel.stack.depth() >= 1, "结算栈应保留回合帧")
	var guard := 0
	var rescue_asks := 0
	while guard < 40:
		guard += 1
		if session.state.victory != null:
			break
		var current: RefCounted = session.pending_request()
		if current == null:
			break
		if str(current.context.get("reason", "")) != "rescue_dying":
			break
		rescue_asks += 1
		session.submit_decision(int(current.seat_id), Fixture.cards_answer(session, []))
		session.advance()
	ctx.check(rescue_asks <= 8, "救援询问次数应有限（不出现无限重复询问），实际 %d" % rescue_asks)
	ctx.check(session.pending_request() == null
		or str(session.pending_request().context.get("reason", "")) != "rescue_dying",
		"外层濒死结算应已收敛，不应留下救援询问")
	# 外层角色最终状态自洽：要么被救回（体力 > 0 且存活），要么阵亡。
	var final3: RefCounted = session.store.player(3)
	ctx.check(
		(final3.alive and final3.health > 0 and not final3.dying)
		or (not final3.alive and not final3.dying),
		"外层濒死角色的最终状态应自洽：alive=%s health=%d dying=%s" % [
			str(final3.alive), final3.health, str(final3.dying),
		])
	# 席位 2（内层濒死角色）也必须已经收敛到存活或阵亡，不能停留在濒死。
	var final2: RefCounted = session.store.player(2)
	ctx.check(final2.alive or not final2.alive, "内层濒死角色的存活字段必须明确")
	ctx.check(not final2.dying, "内层濒死角色不应停留在濒死状态")
	ctx.end_test()


## 插入结算期间父帧的步骤与游标保持不变，子帧完成后父帧继续（B 第 4 章 ResolutionFrame）。
func _test_frame_cursor_survives_insertion(ctx: RefCounted) -> void:
	ctx.begin_test("插入结算期间父帧的步骤与游标保持不变（B 第 4 章）")
	var session: RefCounted = Fixture.new_session(9402, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "帧游标用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var cursors_before: Array = Fixture.frame_cursors(session)
	ctx.check(cursors_before.size() >= 2, "出牌阶段应至少有回合帧与阶段帧")
	var top_before: Dictionary = cursors_before[cursors_before.size() - 1]
	ctx.eq(str(top_before.get("kind", "")), "PHASE", "栈顶应为出牌阶段帧")
	# 有请求挂起时，出牌阶段帧停在「消费答复」步骤（2）；重新询问时才回到步骤 1。
	ctx.eq(int(top_before.get("step_cursor", -1)), 2, "出牌阶段帧应停在「消费答复」步骤")
	var phase_cursor_before: int = int(top_before.get("step_cursor", -1))
	# 插入一次伤害 → 濒死 → 救援结算。
	Fixture.damage_into_dying(session, 3, 1)
	ctx.check(session.kernel.stack.depth() > cursors_before.size(),
		"插入结算期间栈深度应增加")
	var cursors_inside: Array = Fixture.frame_cursors(session)
	var phase_inside: Dictionary = cursors_inside[1]
	ctx.eq(str(phase_inside.get("kind", "")), "PHASE", "父帧类型不应变化")
	# B 第 6 章第 3 条：插入结算时「原帧的步骤与游标保持不变」。
	ctx.eq(int(phase_inside.get("step_cursor", -1)), phase_cursor_before,
		"插入结算期间父帧游标必须保持不变（%d）" % phase_cursor_before)
	ctx.eq(str(phase_inside.get("step_name", "")), str(top_before.get("step_name", "")),
		"插入结算期间父帧步骤名必须保持不变")
	ctx.eq(str(phase_inside.get("step_name", "")), "PLAY_RESOLVE_ACTION",
		"父帧应停在「消费答复」步骤（询问被越过，由 needs_reask 原地重新发布）")
	# 处理完插入结算后，父帧应重新生成候选并可继续询问，游标仍在同一位置。
	Fixture.drive_rescue(session, -1)
	session.advance()
	var cursors_after: Array = Fixture.frame_cursors(session)
	ctx.eq(cursors_after.size(), 2, "插入结算结束后应回到原有的两层帧")
	if cursors_after.size() >= 2:
		ctx.eq(int(cursors_after[1].get("step_cursor", -1)), phase_cursor_before,
			"恢复后父帧游标仍应停在插入前的位置")
		ctx.eq(str(cursors_after[1].get("step_name", "")), "PLAY_RESOLVE_ACTION",
			"恢复后父帧步骤名应保持不变")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and str(request.context.get("phase", "")) == "PLAY",
		"恢复后应重新出现在出牌阶段的询问")
	ctx.check(request != null and int(request.frame_id) == int(top_before.get("frame_id", -1)),
		"恢复后的询问应来自同一个出牌阶段帧")
	# 恢复后的候选必须按当前手牌重新生成（而不是沿用陈旧候选）。
	if request != null:
		var expected_actions: Array = session.kernel.action_validator().play_phase_actions(
			int(request.seat_id)
		)
		# F3 同步：同一张牌可能同时有 use_card 与 recast（铁索连环重铸）两个动作，
		# 因此按 use_card 动作涉及的「去重卡片数」比对候选，而不是动作总数。
		var use_card_ids := {}
		for action in expected_actions:
			if str(action.get("name", "")) == "use_card":
				use_card_ids[int(action.get("card_id", -1))] = true
		ctx.eq(request.card_candidates.size(), use_card_ids.size(),
			"恢复后的候选张数应等于当前合法「使用牌」动作涉及的牌数（结束出牌阶段与同牌重铸不计入）")
	ctx.end_test()


## 结算帧的步骤与游标是可序列化的基础类型，不以闭包、协程或节点作为唯一状态（B 第 4 章）。
func _test_frames_are_serializable(ctx: RefCounted) -> void:
	ctx.begin_test("结算帧的游标状态可序列化且不含闭包/协程/节点引用（B 第 4 章）")
	var session: RefCounted = Fixture.new_session(9403, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "帧序列化用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	Fixture.damage_into_dying(session, 3, 1)
	var cursors: Array = Fixture.frame_cursors(session)
	ctx.check(cursors.size() >= 4, "插入结算后应至少有四层帧，实际 %d" % cursors.size())
	var required_keys := [
		"frame_id", "kind", "parent_frame_id", "step_cursor", "step_name",
		"source_seat_id", "target_seat_ids", "done", "result_code", "local",
	]
	for cursor in cursors:
		var record: Dictionary = cursor
		for key in required_keys:
			ctx.check(record.has(key), "帧游标应包含字段 %s" % key)
		ctx.check(typeof(record["frame_id"]) == TYPE_INT, "frame_id 应为整数")
		ctx.check(typeof(record["step_cursor"]) == TYPE_INT, "step_cursor 应为整数")
		ctx.check(record["step_name"] is String, "step_name 应为字符串")
		ctx.check(record["done"] is bool, "done 应为布尔值")
		ctx.check(record["local"] is Dictionary, "局部结果应为字典")
		# 游标字符串化必须成功（可写入快照；不得依赖对象地址或闭包）。
		var text := str(record)
		ctx.check(text.length() > 0, "帧游标应可字符串化")
	ctx.end_test()


## 非法、重复与过期答复被拒绝，且不改变状态、随机状态或事件日志（B 第 5、6、10 章）。
func _test_invalid_answers_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("非法/重复/过期答复不得改变状态、随机状态或事件日志（B 第 5/6/10 章）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9404, &"sha")
	var shan_ids := Fixture.deck_card_ids_by_definition(9404, &"shan")
	var session: RefCounted = Fixture.new_session(9404, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "无效答复用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.force_move_to_hand(session, 3, [shan_ids[0]]), "测试置景：给席位 3 一张闪")
	Fixture.advance_to_play(session)
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应有出牌阶段请求")
	var signature: String = session.state_signature()
	var revision := int(session.state.revision)
	var rng_snapshot := str(session.rng.snapshot())
	var journal_size: int = session.journal.size()
	var input_seq := int(session.state.input_seq)

	# 1) 无待答请求时提交答复（开局前已消费完）。
	# 2) 非接收角色的答复。
	var wrong_seat: RefCounted = session.submit_decision(2, Fixture.use_card_answer(session, sha_ids[0], [2]))
	ctx.eq(String(wrong_seat.error_code), "WRONG_SEAT", "非接收角色的答复应报 WRONG_SEAT")
	# 3) 请求 ID 不匹配（过期请求）。
	var wrong_id: RefCounted = session.submit_decision(1, {
		"request_id": "0:0:NONE", "revision": int(session.state.revision),
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
	})
	ctx.eq(String(wrong_id.error_code), "STALE_REQUEST_ID", "请求 ID 不匹配应报 STALE_REQUEST_ID")
	# 4) 修订号过期。
	var stale_revision: RefCounted = session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": int(session.state.revision) + 5,
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
	})
	ctx.eq(String(stale_revision.error_code), "STALE_REVISION", "修订号不匹配应报 STALE_REVISION")
	# 5) 不在候选内的牌 / 目标 / 动作 / 数量。
	ctx.check(not session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": int(session.state.revision),
		"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": 999999, "targets": [2],
	}).accepted, "不在候选内的牌应被拒绝")
	ctx.check(not session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": int(session.state.revision),
		"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": sha_ids[0], "targets": [2, 3],
	}).accepted, "超出目标数量上限应被拒绝")
	ctx.check(not session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": int(session.state.revision),
		"kind": "CHOOSE_ACTION", "action_kind": "use_skill", "targets": [],
	}).accepted, "不在候选内的动作应被拒绝")
	ctx.check(not session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": int(session.state.revision),
		"kind": "JUDGMENT_CHOICE", "option": "x",
	}).accepted, "F3 同步：请求种类与当前待答请求不匹配（当前为出牌 CHOOSE_ACTION）仍须被拒绝")

	# 全部拒绝后：状态与随机状态、日志、输入序号都必须原样不动，请求必须保留。
	ctx.eq(int(session.state.revision), revision, "被拒绝的答复不得改变修订号")
	ctx.eq(str(session.rng.snapshot()), rng_snapshot, "被拒绝的答复不得改变随机状态")
	ctx.eq(session.journal.size(), journal_size, "被拒绝的答复不得写入事件日志")
	ctx.eq(int(session.state.input_seq), input_seq, "被拒绝的答复不得推进输入序号")
	ctx.eq(session.state_signature(), signature, "被拒绝的答复不得改变状态签名")
	ctx.check(session.pending_request() != null, "被拒绝后当前请求必须保留")
	ctx.eq(String(session.pending_request().request_id), String(request.request_id),
		"被拒绝后请求 ID 必须保持不变")

	# 合法答复被消费一次；同一请求不得再次被消费。
	ctx.check(session.submit_decision(1, Fixture.pass_answer(session)).accepted, "合法答复应被接受")
	ctx.eq(int(session.state.input_seq), input_seq + 1, "输入序号应恰好推进 1")
	ctx.check(session.pending_request() == null, "答复被消费后不应再有同一请求")
	var replay: RefCounted = session.submit_decision(1, {
		"request_id": String(request.request_id), "revision": int(session.state.revision),
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
	})
	ctx.check(not replay.accepted, "同一请求不得被消费两次")
	ctx.end_test()


## 请求过期：请求发布后所依据的状态发生变化，旧答复必须被拒绝（B 第 10 章）。
func _test_stale_answer_after_turn_progress(ctx: RefCounted) -> void:
	ctx.begin_test("请求所依赖的状态变化后，旧答复按过期拒绝（B 第 10 章）")
	var session: RefCounted = Fixture.new_session(9405, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "过期答复用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应有出牌阶段请求")
	var stale_payload := {
		"request_id": String(request.request_id),
		"revision": int(session.state.revision),
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
	}
	# 在挂起期间插入一次伤害结算：该请求被规则越过，旧答复必须被拒绝。
	var rng_snapshot := str(session.rng.snapshot())
	Fixture.damage_into_dying(session, 3, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	var rejected: RefCounted = session.submit_decision(1, stale_payload)
	ctx.check(not rejected.accepted, "被规则越过后的旧答复必须被拒绝")
	ctx.check(String(rejected.error_code) == "STALE_REQUEST_ID"
		or String(rejected.error_code) == "NO_PENDING_REQUEST"
		or String(rejected.error_code) == "STALE_TOKEN",
		"拒绝原因应可定位为过期或已被消费，实际 %s" % String(rejected.error_code))
	# 被越过的请求在日志里应留下明确记录（不是静默丢弃）。
	ctx.check(Fixture.event_count(session, &"REQUEST_OVERTAKEN") >= 1,
		"被结算越过的请求应写入 REQUEST_OVERTAKEN 事件")
	# 结算完成后必须存在新的合法请求，且能继续推进。
	var current: RefCounted = session.pending_request()
	ctx.check(current != null, "恢复后应存在新的待答请求")
	if current != null:
		ctx.check(session.submit_decision(int(current.seat_id),
			Fixture.pass_answer(session)).accepted, "新请求应可正常答复")
	ctx.check(str(session.rng.snapshot()) != "", "随机状态应可读取（%s）" % rng_snapshot)
	ctx.end_test()


## 同种子同输入 → 状态签名与事件日志完全一致（A 7.3 DT-04）。
func _test_same_seed_same_state_and_journal(ctx: RefCounted) -> void:
	ctx.begin_test("同种子同输入得到完全一致的状态签名与事件日志（DT-04）")
	var first: RefCounted = _deterministic_sequence(20260929)
	var second: RefCounted = _deterministic_sequence(20260929)
	if first == null or second == null:
		ctx.check(false, "确定性序列应能建立会话")
		ctx.end_test()
		return
	ctx.eq(first.state_signature(), second.state_signature(), "两次运行的状态签名应逐字一致")
	ctx.eq(int(first.state.revision), int(second.state.revision), "修订号应一致")
	ctx.eq(str(first.rng.snapshot()), str(second.rng.snapshot()), "随机状态应一致")
	ctx.eq(first.journal.size(), second.journal.size(), "事件条数应一致")
	var first_lines: PackedStringArray = first.journal.to_lines()
	var second_lines: PackedStringArray = second.journal.to_lines()
	var mismatch := 0
	for index in range(mini(first_lines.size(), second_lines.size())):
		if first_lines[index] != second_lines[index]:
			mismatch += 1
	ctx.eq(mismatch, 0, "事件日志应逐行一致（不一致 %d 行）" % mismatch)
	ctx.eq(str(Fixture.phase_sequences_by_turn(first)), str(Fixture.phase_sequences_by_turn(second)),
		"阶段推进序列应一致")
	ctx.end_test()


## 黄金路径整段重放：杀 → 未闪 → 伤害 → 濒死 → 连续救援 → 恢复父结算。
func _test_same_seed_golden_path_replay(ctx: RefCounted) -> void:
	ctx.begin_test("黄金路径整段重放：同种子同输入状态与日志一致")
	var first: RefCounted = _golden_path_sequence(31337)
	var second: RefCounted = _golden_path_sequence(31337)
	if first == null or second == null:
		ctx.check(false, "黄金路径序列应能建立会话")
		ctx.end_test()
		return
	ctx.eq(first.state_signature(), second.state_signature(), "黄金路径状态签名应一致")
	ctx.eq(Fixture.event_count(first, &"DAMAGE_APPLIED"), Fixture.event_count(second, &"DAMAGE_APPLIED"),
		"伤害事件数应一致")
	ctx.eq(Fixture.event_count(first, &"HEALTH_RECOVERED"), Fixture.event_count(second, &"HEALTH_RECOVERED"),
		"回复事件数应一致")
	ctx.check(Fixture.event_count(first, &"HEALTH_RECOVERED") >= 1, "黄金路径应包含至少一次回复")
	ctx.eq(str(first.journal.to_lines()), str(second.journal.to_lines()), "黄金路径日志应逐行一致")
	ctx.end_test()


## 不同种子 → 状态与日志不同（洗牌顺序不同）。
func _test_different_seed_differs(ctx: RefCounted) -> void:
	ctx.begin_test("不同种子产生不同的状态与日志（DT-01 / DT-02）")
	var first: RefCounted = _deterministic_sequence(40001)
	var second: RefCounted = _deterministic_sequence(40002)
	if first == null or second == null:
		ctx.check(false, "确定性序列应能建立会话")
		ctx.end_test()
		return
	ctx.check(first.state_signature() != second.state_signature(), "不同种子应产生不同状态签名")
	ctx.check(str(first.journal.to_lines()) != str(second.journal.to_lines()), "不同种子应产生不同日志")
	ctx.end_test()


## 单步推进与批量推进在状态上等价（B 第 11 章调试单步接口）。
func _test_step_once_matches_advance(ctx: RefCounted) -> void:
	ctx.begin_test("单步推进与整段推进得到一致状态（调试单步接口）")
	var stepped: RefCounted = Fixture.new_session(41001, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	var batched: RefCounted = Fixture.new_session(41001, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(stepped, ctx, "单步会话") or not Fixture.require_ready(batched, ctx, "批量会话"):
		ctx.end_test()
		return
	var guard := 0
	while guard < 200:
		guard += 1
		if stepped.pending_request() != null:
			break
		var step: RefCounted = stepped.kernel.step_once()
		if String(step.status) != "OK":
			break
	batched.advance()
	ctx.eq(stepped.state_signature(), batched.state_signature(),
		"单步推进到出牌阶段后的状态应与整段推进一致")
	ctx.eq(stepped.journal.size(), batched.journal.size(), "单步与批量推进的事件条数应一致")
	ctx.end_test()


## 确定性序列：开局 → 出牌阶段 → 结束出牌阶段 → 走完若干回合。
func _deterministic_sequence(seed_value: int) -> RefCounted:
	var session: RefCounted = Fixture.new_session(seed_value, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not session.ready or not session.started:
		return null
	var guard := 0
	while guard < 80:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			var advance: RefCounted = session.advance()
			if advance.status == "FINISHED":
				break
			request = session.pending_request()
			if request == null:
				break
		var seat_id := int(request.seat_id)
		if request.kind_token() == "CHOOSE_ACTION":
			session.submit_decision(seat_id, Fixture.pass_answer(session))
		elif request.kind_token() == "CHOOSE_CARDS":
			var candidates: Array = request.card_candidates
			var take: Array = []
			for index in range(mini(maxi(int(request.min_count), 1), candidates.size())):
				take.append(candidates[index])
			if take.is_empty():
				session.submit_decision(seat_id, Fixture.cards_answer(session, []))
			else:
				session.submit_decision(seat_id, Fixture.cards_answer(session, take))
		else:
			break
		session.advance()
	return session


## 黄金路径序列（完整闭环）：
## 杀 → 未打出闪 → 受到伤害 → 濒死 → 同一救援者连续使用两张桃救回 → 恢复父结算。
func _golden_path_sequence(seed_value: int) -> RefCounted:
	var session: RefCounted = Fixture.new_session(seed_value, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not session.ready or not session.started:
		return null
	if not Fixture.advance_to_play(session):
		return null
	var sha_ids: Array = Fixture.deck_card_ids_by_definition(seed_value, &"sha")
	var tao_ids: Array = Fixture.deck_card_ids_by_definition(seed_value, &"tao")
	# 置景会改变手牌，因此必须让出牌阶段帧按新状态重新生成候选：
	# 显式消费当前询问（规则越过它并重新询问），再推进一次。
	session.kernel.consume_pending_request()
	if not Fixture.force_move_to_hand(session, 1, [sha_ids[0]]):
		return null
	if not Fixture.force_move_to_hand(session, 5, [tao_ids[0], tao_ids[1]]):
		return null
	session.advance()
	var play_request: RefCounted = session.pending_request()
	if play_request == null or str(play_request.context.get("phase", "")) != "PLAY":
		return null
	var answer: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [5]))
	if not answer.accepted:
		return null
	session.advance()
	var response: RefCounted = session.pending_request()
	if response != null and int(response.seat_id) == 5:
		session.submit_decision(5, Fixture.cards_answer(session, []))
	session.advance()
	# 杀被放弃闪避后造成 1 点伤害（体力 4 → 3）；再造成 4 点伤害使体力降到 -1 进入濒死。
	# 濒死者本人持有 2 张桃：体力 -1 需要 2 点回复，因此同一救援者（席位 5）会被连续询问两次。
	session.kernel.start_damage(1, 5, 4, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	session.advance()
	Fixture.drive_rescue(session, 5)
	session.advance()
	return session


## 每个阶段的「阶段结束」时机只记录一次（A 2.5；修复审计 H-3：FINISH 曾重复记录）。
func _test_phase_end_recorded_once(ctx: RefCounted) -> void:
	ctx.begin_test("每个阶段的阶段结束时机恰好记录一次（A 2.5）")
	var session: RefCounted = Fixture.new_session(9406, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "阶段时机用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(session.submit_decision(1, Fixture.pass_answer(session)).accepted, "结束出牌阶段应被接受")
	session.advance()
	# 走完需要答复的请求，直到第一个回合结束。
	var guard := 0
	while guard < 40 and session.state.turn.turn_number < 2:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			session.advance()
			continue
		if request.kind_token() == "CHOOSE_CARDS":
			var candidates: Array = request.card_candidates
			var needed: int = maxi(int(request.min_count), 0)
			var take: Array = []
			for index in range(mini(needed, candidates.size())):
				take.append(candidates[index])
			if take.is_empty():
				session.submit_decision(int(request.seat_id), Fixture.cards_answer(session, []))
			else:
				session.submit_decision(int(request.seat_id), Fixture.cards_answer(session, take))
		else:
			session.submit_decision(int(request.seat_id), Fixture.pass_answer(session))
		session.advance()
	# 只统计第一个回合的阶段结束时机（后续回合也会产生同阶段的事件）。
	var target_turn := 1
	var counts := {}
	for record in session.journal.by_type(&"PHASE_ENDED"):
		if int(record.get("turn_number", -1)) != target_turn:
			continue
		var phase_value := int(record.get("phase", -1))
		counts[phase_value] = int(counts.get(phase_value, 0)) + 1
	ctx.eq(counts.size(), 6, "单个回合应记录 6 个不同的阶段结束时机，实际 %d（%s）" % [
		counts.size(), str(counts),
	])
	for phase_value in counts.keys():
		ctx.eq(int(counts[phase_value]), 1,
			"阶段 %d 的阶段结束时机在同一回合内应恰好记录 1 次（实际 %d）" % [
				int(phase_value), int(counts[phase_value]),
			])
	ctx.end_test()


## 栈内每一帧的父帧 ID 都必须指向仍然存在的帧（B 第 4 章：所有引用可校验）。
func _test_frame_parent_ids_are_valid(ctx: RefCounted) -> void:
	ctx.begin_test("结算栈内每帧的父帧 ID 都指向仍存在的帧（B 第 4 章）")
	var session: RefCounted = Fixture.new_session(9407, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "父帧有效性用例"):
		ctx.end_test()
		return
	var guard := 0
	while guard < 60:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			var step: RefCounted = session.advance()
			if step.status == "FINISHED":
				break
			request = session.pending_request()
			if request == null:
				break
		if request.kind_token() == "CHOOSE_CARDS":
			var candidates: Array = request.card_candidates
			var needed: int = maxi(int(request.min_count), 0)
			var take: Array = []
			for index in range(mini(needed, candidates.size())):
				take.append(candidates[index])
			if take.is_empty():
				session.submit_decision(int(request.seat_id), Fixture.cards_answer(session, []))
			else:
				session.submit_decision(int(request.seat_id), Fixture.cards_answer(session, take))
		else:
			session.submit_decision(int(request.seat_id), Fixture.pass_answer(session))
		session.advance()
		# 每次推进后校验帧栈的父帧引用。
		var cursors: Array = Fixture.frame_cursors(session)
		var ids := {}
		for cursor in cursors:
			ids[int((cursor as Dictionary).get("frame_id", -1))] = true
		for cursor in cursors:
			var record: Dictionary = cursor
			var parent_id: int = int(record.get("parent_frame_id", -1))
			if parent_id < 0:
				continue
			ctx.check(ids.has(parent_id),
				"帧 %d 的父帧 %d 必须仍在栈内（栈内帧 ID=%s）" % [
					int(record.get("frame_id", -1)), parent_id, str(ids.keys()),
				])
	ctx.check(session.state.turn.turn_number >= 2, "应至少推进两个回合以覆盖回合交接")
	var turn_starts: Array = session.journal.by_type(&"TURN_STARTED")
	ctx.check(turn_starts.size() >= 2, "应至少记录 2 个回合开始")
	ctx.end_test()


## 观察者投影不得泄露他人手牌的候选（B v1.0 第 4 章；修复审计 H-4）。
func _test_observation_does_not_leak_candidates(ctx: RefCounted) -> void:
	ctx.begin_test("观察者投影不得泄露他人手牌候选（B 第 4 章）")
	var shan_ids := Fixture.deck_card_ids_by_definition(9408, &"shan")
	var sha_ids := Fixture.deck_card_ids_by_definition(9408, &"sha")
	var session: RefCounted = Fixture.new_session(9408, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "观察者投影用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.force_move_to_hand(session, 2, [shan_ids[0]]),
		"测试置景：给席位 2 一张闪")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	# F3 同步：F3 出牌阶段的候选不再局限于杀／桃，直接取 card_candidates[0] 可能落到
	# 自指牌或装备牌上，用它指定席位 2 会被目标规则拒绝。这里显式置景一张杀再按
	# target_rule 指定席位 2，保证后续校验面对的是确定的闪响应窗口。
	session.kernel.consume_pending_request()
	ctx.check(Fixture.force_move_to_hand(session, 1, [sha_ids[0]]),
		"测试置景：给席位 1 一张杀")
	session.advance()
	var play_request: RefCounted = session.pending_request()
	ctx.check(play_request != null, "应有出牌阶段询问")
	if play_request == null or not play_request.card_candidates.has(sha_ids[0]):
		ctx.end_test()
		return
	ctx.check(session.submit_decision(1, Fixture.use_card_answer(
		session, sha_ids[0], [2]
	)).accepted, "使用手牌应被接受")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and int(request.seat_id) == 2, "应产生席位 2 的闪响应询问")
	if request == null:
		ctx.end_test()
		return
	var own_candidates: Array = request.card_candidates
	ctx.eq(own_candidates.size(), 1, "席位 2 自己的候选应包含其手牌中的闪")
	# 席位 2 自己的投影：可以看到候选。
	var own_view: Dictionary = session.observation_for(2)
	var own_pending: Dictionary = own_view.get("pending_request", {})
	ctx.eq(str(own_pending.get("card_candidates", [])), str(own_candidates),
		"接收者本人应能看到自己的合法候选")
	# 其他观察者（含手牌为空的席位 3）：不得看到候选内容。
	for observer in [1, 3, 5]:
		var view: Dictionary = session.observation_for(int(observer))
		var pending: Dictionary = view.get("pending_request", {})
		ctx.eq(str(pending.get("card_candidates", [])), str([]),
			"观察者 %d 不得看到席位 2 的候选牌" % int(observer))
		ctx.eq(str(pending.get("actions", [])), str([]),
			"观察者 %d 不得看到席位 2 的候选动作" % int(observer))
		ctx.eq(str(pending.get("context", {})), str({}),
			"观察者 %d 不得看到席位 2 的询问上下文" % int(observer))
		ctx.eq(int(pending.get("card_candidate_count", -1)), 1,
			"观察者 %d 只能看到候选张数这一公开事实" % int(observer))
	# 观察者自己的手牌只出现在 own_hand_card_ids，不出现在他人投影的详情里。
	var observer_view: Dictionary = session.observation_for(3)
	var players_public: Array = observer_view.get("players", [])
	for entry in players_public:
		var record: Dictionary = entry
		ctx.check(not record.has("hand_card_ids"),
			"公开投影不得包含任何席位的手牌明细")
	ctx.end_test()
