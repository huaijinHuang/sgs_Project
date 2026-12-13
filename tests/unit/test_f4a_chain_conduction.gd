## F4-A／P-009 铁索传导定向用例（A v1.10 2.11／2.12／附录 E T46／T47／T51～T57；
## P-009 v1.0 第 2／3／5 节；B v1.3.3 15.3 验证；HANDOVER-F4-A-CHAIN-IMPL-001 第 3 节）。
##
## 断言目标（新规则，全部按 task-2 冻结契约书写，不弱化、不保留旧 LIFO 期望）：
##   - 初始伤害在「实际扣血生效后、濒死之前」捕获传导资格；初始伤害、濒死、救援、死亡全部
##     完成后，未终局才启动传导批次；初始完全防止不启动，中途完全防止不中断也不重置。
##   - 起点 = 批次启动时的当前回合角色**原席位** anchor；检查环 = 完整逆时针座位环（含起点本人）。
##     五人 anchor=3 → [3,2,1,5,4]，anchor=1 → [1,5,4,3,2]；八人 anchor=3 → [3,2,1,8,7,6,5,4]。
##   - 逐席推进：到达时实时检查存活与连环状态；跳过最初目标、死者、非连环者；一次只分派一个
##     子伤害，该子伤害的伤害／救援／死亡奖惩／胜负检查完整结束后才检查下一席。
##   - 子伤害同来源、同属性，基数固定为最初目标最终实际伤害（applied_amount）；子目标独立修正、
##     不回写基数、不重复加来源酒增伤、不二次传导；cause 保持 chain_conduction。
##   - 非终局死亡继续；触发终局立即停止且仅一次 GAME_FINISHED。
##
## 权威事件／字段（冻结契约）：chain_conduction（planned_seat_ids=完整计划环、anchor_seat_id、
## origin_frame_id、origin_target_seat_id、scheduler_frame_id、chain_base_amount、source_seat_id、
## attribute、card_id；不含任何已完成列表）、chain_seat_checked（seat_id／ring_index／result）、
## chain_child_dispatched、chain_child_completed（applied_amount／prevented）、
## chain_conduction_closed（completed_seat_ids／checked_seat_ids／skipped_seat_ids）、
## chain_damaged_and_reset。旧字段 chained_targets／chain_processed／chain_pending 已按新契约
## 不复存在，本套件只断言其**不存在**，不依赖。
##
## 会话锚点与置景次序：所有会话都经阶段夹具用**真实入口**（advance／submit_decision 驱动的整回合
## 推进）建立有效 `turn.turn_seat_id`，不使用伤害来源或初始目标兜底（B v1.3.3 15.3）。
## 置景一律在建立锚点**之前**完成：锚点建立会发布出牌请求，而请求的过期令牌派生自席位的
## 存活／体力／手牌数（B 第 10 章），锚点之后改手牌／体力会让合法答复被真实判为过期。
##
## 阶段夹具／非正式牌集自然可达（必须显式标注）：
##   `tests/fixtures/f4a_chain_scheduler_stage.gd` 是本套件新增的阶段夹具。其中
##   `substitute_active_child_context` 只替换当前活动传导子帧的 cause／card_id，用于验证
##   「到达时仍横置的传导子伤害被完全防止」这一契约分支：内核把传导子伤害 cause 固定为
##   `chain_conduction`，而全部真实完全防止来源（藤甲免疫南蛮／万箭／普通杀、仁王盾黑色杀、
##   寒冰剑替代）都要求 cause ≠ chain_conduction，与 cause 无关的两条（target_dead、
##   chain_target_no_longer_chained）在新调度下已被「到达时实时检查」拦截。因此该组合在
##   **正式牌集端到端不可达**，只能在阶段夹具内替换该子帧的两个输入字段命中同一分支；
##   其余流程（真实 DamageFrame 步骤、真实帧栈、真实防具判定、真实事件日志、固定基数）
##   完全未经替换。T55 的「批次内部改变尚未到达席位的连环状态」同样属于阶段夹具：
##   当前无界面阶段没有任何正式牌效能落在调度器的两次真实结算之间。
##
## 用例清单（编号 → 函数名 → 断言要点）：
##   T46          _test_t46_new_ring_fixed_base_and_independent_modifiers
##                anchor=1 环 [1,5,4,3,2]；启动事件字段与计划环、无已完成列表；
##                真实伤害序列与数值 [1,5,4,3]=[2,1,2,3]；逐席 chain_seat_checked/ring_index；
##                dispatched=completed=[5,4,3]；每人恰一次重置；closed 三序列。
##   T47-A        _test_t47_initial_full_prevention_no_start
##                真实火焰杀+寒冰剑完全防止 → 不启动/不重置/无伤害；对照未防止时传导 [2,4]。
##   T47-A'       _test_t47_normal_damage_never_conducts：普通伤害不启动传导。
##   T47-B        _test_t47_middle_full_prevention_continues（阶段夹具）
##                中途完全防止不中断/不重置/无 AFTER_RECEIVE；后续仍按基数；完成记录 prevented/applied。
##   T47-C        _test_t47_terminal_stops_remaining_chain：中途终局立即停止、仅一次 GAME_FINISHED。
##   T51          _test_t51_five_player_ring_from_anchor / _test_t51_eight_player_cross_ring
##                三者互异、起点本人首先受伤、anchor=1 与 anchor=3、八人跨环、真实受伤序列。
##   T52          _test_t52_origin_death_nonterminal_continues：初始者阵亡未终局仍续传、上下文不漂移。
##   T53          _test_t53_mid_death_nonterminal_anchor_preserved：中途（=锚点）阵亡后续传、锚点不变。
##   T54          _test_t54_two_fixed_base_examples_and_baiyin / _test_t54_wine_not_reapplied_to_children
##                1→2→1 与藤甲原始1实际2→后续2；白银狮子独立修正；酒不重复增伤（真实出牌流程）。
##   T55          _test_t55_arrival_time_chain_state_check（阶段夹具）：新增/解除横置按到达时状态生效。
##   T56          _test_t56_restore_initial_rescue / _test_t56_restore_child_rescue_after_origin_death /
##                _test_t56_snapshot_tamper_rejected：真实 NEED_INPUT 导出恢复与对照一致；
##                初始者已死亡可恢复；环/游标/子帧归属/固定上下文/旧 schema 篡改原子拒绝。
##   T57          _test_t57_death_terminal_vs_nonterminal_matrix：初始/中途 × 终局/非终局四组合。
##   Q03          _test_q03_real_progress_not_plan：启动事件只记计划环、调度器只记真实进度。
##   T58          _test_t58_q04_child_snapshot_joint_validation /
##                _test_t58_q05_initial_qualification_validation /
##                _test_t58_q06_fixed_context_consistency：AUD-F4A-Q04／Q05／Q06 反例正式化。
##                Q04：范围内游标错位、活动子帧归属键删除、现存错误父引用一律原子拒绝；
##                合法非零游标（第二个传导子救援）仍可恢复。Q05：初始伤害帧删除已捕获资格、
##                类型错误、固定上下文缺失／不一致一律原子拒绝；合法资格 false（普通伤害）、
##                完全防止与初始者已死亡仍按各自语义恢复。Q06：固定上下文只改一个字段、
##                其余保存值与已提交事件不变时（初始固定属性火→雷、已成立资格 true→false、
##                固定牌引用 -1→现存实体 ID、调度帧属性火→雷、活动子帧实际来源 1→4）
##                必须在加载阶段原子拒绝；真实资格 false 与有效初始／子救援完整续跑对照
##                继续合法。每种拒绝逐项断言 ok=false、session=null、原会话完整指纹不变
##                且原待答请求仍可继续。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const Stage = preload("res://tests/fixtures/f4a_chain_scheduler_stage.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_chain_conduction")
	_test_t46_new_ring_fixed_base_and_independent_modifiers(ctx)
	_test_t47_initial_full_prevention_no_start(ctx)
	_test_t47_normal_damage_never_conducts(ctx)
	_test_t47_middle_full_prevention_continues(ctx)
	_test_t47_terminal_stops_remaining_chain(ctx)
	_test_t51_five_player_ring_from_anchor(ctx)
	_test_t51_eight_player_cross_ring(ctx)
	_test_t52_origin_death_nonterminal_continues(ctx)
	_test_t53_mid_death_nonterminal_anchor_preserved(ctx)
	_test_t54_two_fixed_base_examples_and_baiyin(ctx)
	_test_t54_wine_not_reapplied_to_children(ctx)
	_test_t55_arrival_time_chain_state_check(ctx)
	_test_t56_restore_initial_rescue(ctx)
	_test_t56_restore_child_rescue_after_origin_death(ctx)
	_test_t56_snapshot_tamper_rejected(ctx)
	_test_t57_death_terminal_vs_nonterminal_matrix(ctx)
	_test_q03_real_progress_not_plan(ctx)
	_test_t58_q04_child_snapshot_joint_validation(ctx)
	_test_t58_q05_initial_qualification_validation(ctx)
	_test_t58_q06_fixed_context_consistency(ctx)


# ============================================================
# 通用辅助（只读取权威日志与公开状态）
# ============================================================

## 建立有效回合锚点并断言；置景必须在此之前完成（见文件头说明）。
func _anchor(session: RefCounted, anchor_seat_id: int, ctx: RefCounted, label: String) -> bool:
	if not Stage.establish_turn_anchor(session, anchor_seat_id):
		ctx.check(false, "%s：应能建立有效回合锚点 %d（当前 %d）" % [
			label, anchor_seat_id, Stage.turn_anchor_of(session),
		])
		return false
	ctx.eq(Stage.turn_anchor_of(session), anchor_seat_id,
		"%s：turn.turn_seat_id 应为有效锚点 %d" % [label, anchor_seat_id])
	return true


func _int_array(values: Array) -> Array:
	var result: Array = []
	for value in values:
		result.append(int(value))
	return result


func _damage_targets(session: RefCounted) -> Array:
	return Stage.damage_targets(session)


func _damage_amounts(session: RefCounted) -> Array:
	return Stage.damage_amounts(session)


func _damage_index(session: RefCounted, seat_id: int) -> int:
	return Fixture.first_event_index_for_target(
		session, EventJournalScript.EVENT_DAMAGE_APPLIED, seat_id
	)


func _death_index(session: RefCounted, seat_id: int) -> int:
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) != String(EventJournalScript.EVENT_CHARACTER_DIED):
			continue
		if int(record.get("seat_id", -1)) == seat_id:
			return index
	return -1


func _max_health(session: RefCounted, seat_id: int) -> int:
	return int(session.store.player(seat_id).max_health)


## 某席位被记录的实际伤害条数（DAMAGE_APPLIED 的 target_seat_id）。
func _damage_count_for(session: RefCounted, seat_id: int) -> int:
	var count := 0
	for record in Stage.damage_records(session):
		if int((record as Dictionary).get("target_seat_id", -1)) == seat_id:
			count += 1
	return count


func _after_receive_count(session: RefCounted, seat_id: int) -> int:
	var count := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_DAMAGE_TIMING):
		if str(record.get("timing", "")) != "AFTER_RECEIVE_DAMAGE":
			continue
		if int(record.get("target_seat_id", -1)) == seat_id:
			count += 1
	return count


## 某席位被记录为「伤害被完全防止」的次数；prevent_reason 为空串时统计全部防止记录。
func _prevented_count(session: RefCounted, seat_id: int, prevent_reason: String = "") -> int:
	var count := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_DAMAGE_TIMING):
		if int(record.get("target_seat_id", -1)) != seat_id:
			continue
		var action := str(record.get("action", ""))
		if prevent_reason == "":
			if bool(record.get("prevented", false)) or action.begins_with("damage_prevented"):
				count += 1
			continue
		if bool(record.get("prevented", false)) and str(record.get("prevent_reason", "")) == prevent_reason:
			count += 1
		elif action == prevent_reason:
			count += 1
	return count


func _reset_count(session: RefCounted, seat_id: int) -> int:
	return Stage.records_for_seat(Stage.records_of(session, "chain_damaged_and_reset"), seat_id).size()


func _damage_frame_count(session: RefCounted) -> int:
	var count := 0
	for frame in session.state.frames:
		if str(frame.kind_token()) == "DAMAGE":
			count += 1
	return count


func _chain_start(session: RefCounted) -> Dictionary:
	return Stage.start_record(session)


func _chain_starts(session: RefCounted) -> Array:
	return Stage.records_of(session, "chain_conduction")


func _checked_records(session: RefCounted) -> Array:
	return Stage.check_records(session)


func _checked_seats(session: RefCounted) -> Array:
	return Stage.seats_of(_checked_records(session))


func _checked_results(session: RefCounted) -> Array:
	return Stage.results_of(_checked_records(session))


func _checked_ring_indexes(session: RefCounted) -> Array:
	var result: Array = []
	for record in _checked_records(session):
		result.append(int((record as Dictionary).get("ring_index", -1)))
	return result


func _dispatched_seats(session: RefCounted) -> Array:
	return Stage.seats_of(Stage.dispatched_records(session))


func _completed_seats(session: RefCounted) -> Array:
	return Stage.seats_of(Stage.completed_records(session))


func _chained(session: RefCounted, seat_id: int) -> bool:
	return session.store.player(seat_id).has_flag(F2Enums.StateFlag.CHAINED)


func _health(session: RefCounted, seat_id: int) -> int:
	return int(session.store.player(seat_id).health)


func _alive(session: RefCounted, seat_id: int) -> bool:
	return bool(session.store.player(seat_id).alive)


## 反复推进，濒死救援一律放弃（救援请求 can_pass=true，可显式放弃），
## 直到终局 / 非救援请求 / 预算耗尽。
func _drive_declining_rescue(session: RefCounted, limit: int = 300) -> RefCounted:
	var last: RefCounted = null
	var guard := 0
	while guard < limit:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request != null:
			if str(request.context.get("reason", "")) != "rescue_dying":
				break
			var declined: RefCounted = F4A.answer(
				session, int(request.seat_id), {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
			)
			if not declined.accepted:
				break
			continue
		last = session.advance()
		if String(last.status) == "FINISHED" or String(last.status) == "ERROR":
			break
	return last


# ============================================================
# T46：新座次下的固定基数与独立修正
# ============================================================

func _test_t46_new_ring_fixed_base_and_independent_modifiers(ctx: RefCounted) -> void:
	ctx.begin_test("T46：新座次下固定基数、独立修正与真实事件先后（anchor=1 → [1,5,4,3,2]）")
	var session: RefCounted = Stage.new_session(7880)
	if not Fixture.require_ready(session, ctx, "T46 固定基数用例"):
		ctx.end_test()
		return
	# 置景：席位 5 白银狮子（中间减伤者）、席位 3 藤甲（后续加伤者）；来源席位 2 不横置。
	ctx.expect_ok(Fixture.place_equipment(session, 5, Fixture.C_EQ_BAIYIN), "置景：席位 5 白银狮子")
	ctx.expect_ok(Fixture.place_equipment(session, 3, Fixture.C_EQ_TENGJIA), "置景：席位 3 藤甲")
	for seat_id in [1, 5, 4, 3]:
		Fixture.set_chained(session, int(seat_id), true)
		ctx.check(_chained(session, int(seat_id)), "前置：席位 %d 已横置" % int(seat_id))
	Fixture.set_chained(session, 2, false)
	ctx.check(not _chained(session, 2), "前置：来源席位 2 未横置（避免来源自身成为传导子目标）")
	if not _anchor(session, 1, ctx, "T46 固定基数用例"):
		ctx.end_test()
		return

	var outcome: RefCounted = Fixture.deal_damage(
		session, 2, 1, 2, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(outcome), "初始 2 点火焰伤害应被受理（不产生引擎错误）")
	F4A.settle(session)

	var starts: Array = _chain_starts(session)
	ctx.eq(starts.size(), 1, "一次属性伤害只应启动一次传导（不二次传导）")
	if starts.size() == 1:
		var record: Dictionary = starts[0]
		ctx.eq(int(record.get("origin_target_seat_id", -1)), 1, "最初目标应为席位 1")
		ctx.eq(int(record.get("source_seat_id", -1)), 2, "传导来源应与原伤害相同（席位 2）")
		ctx.eq(int(record.get("anchor_seat_id", -1)), 1, "批次锚点应为启动时的当前回合角色席位 1")
		ctx.eq(int(record.get("chain_base_amount", -1)), 2, "基数应固定为初始实际伤害 2")
		ctx.eq(int(record.get("attribute", -1)), int(CardEnums.DamageAttribute.FIRE), "传导属性应为火焰")
		ctx.eq_int_array(_int_array(Array(record.get("planned_seat_ids", []))), [1, 5, 4, 3, 2],
			"启动事件只记录完整计划检查环（含起点本人）")
		ctx.check(int(record.get("origin_frame_id", -1)) >= 0, "启动事件应记录原伤害帧 ID")
		ctx.check(int(record.get("scheduler_frame_id", -1)) >= 0, "启动事件应记录调度帧 ID")
		ctx.check(not record.has("completed_seat_ids"), "启动事件不得包含已完成列表")
		ctx.check(not record.has("chain_processed"), "旧计划集合字段 chain_processed 不得再出现")
		ctx.check(not record.has("chained_targets"), "旧字段 chained_targets 不得再出现")

	# 真实事件顺序：初始 1（2 点）→ 白银狮子 5（1 点）→ 4（固定基数 2）→ 藤甲 3（2+1）。
	ctx.eq_int_array(_damage_targets(session), [1, 5, 4, 3],
		"真实伤害顺序应为 初始 1 → 5 → 4 → 3（锚点 1 起的逆时针环，来源 2 非连环被跳过）")
	ctx.eq_int_array(_damage_amounts(session), [2, 1, 2, 3], "伤害数值应按事件顺序为 2、1、2、3")
	ctx.check(_damage_index(session, 1) < _damage_index(session, 5),
		"初始伤害必须先于传导子伤害结算")
	ctx.check(_damage_index(session, 5) < _damage_index(session, 4),
		"中间减伤者必须早于后续目标结算（用于证明后续仍使用固定基数）")
	ctx.check(_damage_index(session, 4) < _damage_index(session, 3),
		"藤甲加伤目标在环上最后（按真实逆时针顺序）")
	ctx.eq(_health(session, 1), _max_health(session, 1) - 2, "初始触发者应实际受到 2 点（基数来源）")
	ctx.eq(_health(session, 5), 3, "中间白银狮子把 2 点减为 1 点（局部独立修正）")
	ctx.eq(_health(session, 4), 2, "中间减伤不回写基数：后续席位 4 仍按固定基数 2 结算")
	ctx.eq(_health(session, 3), 1, "藤甲火伤目标按固定基数 2 加 1 = 3 结算（基数未被回写）")
	ctx.eq(_health(session, 2), 4, "来源且非连环的席位 2 不得受伤")

	# 逐席到达的真实检查结果（含成功受伤席位的 result=damaged）。
	ctx.eq_int_array(_checked_seats(session), [1, 5, 4, 3, 2], "检查顺序应为完整逆时针环")
	ctx.eq_int_array(_int_array(_checked_ring_indexes(session)), [0, 1, 2, 3, 4], "ring_index 应为环上下标 0～4")
	ctx.eq(str(_checked_results(session)),
		str(["skip_origin_target", "damaged", "damaged", "damaged", "skip_not_chained"]),
		"逐席结果应为 跳过最初目标 / 三次受伤 / 跳过非连环者")
	ctx.eq_int_array(_dispatched_seats(session), [5, 4, 3], "一次只分派一个子伤害，顺序为环顺序")
	ctx.eq_int_array(_completed_seats(session), [5, 4, 3], "真实完成序列应为 5、4、3（不预填）")

	# 重置：只有实际受伤者重置，各一次；被跳过者不重置。
	for seat_id in [1, 5, 4, 3]:
		ctx.eq(_reset_count(session, int(seat_id)), 1, "席位 %d 实际受伤后应恰好重置一次" % int(seat_id))
		ctx.check(not _chained(session, int(seat_id)), "席位 %d 重置后不再横置" % int(seat_id))
	ctx.eq(_reset_count(session, 2), 0, "被跳过者不得伪造重置记录")
	ctx.check(not _chained(session, 2), "被跳过者保持未横置")

	var closed: Dictionary = Stage.closed_record(session)
	ctx.check(not closed.is_empty(), "整环检查完毕应记录一次 chain_conduction_closed")
	if not closed.is_empty():
		ctx.eq_int_array(_int_array(Array(closed.get("checked_seat_ids", []))), [1, 5, 4, 3, 2],
			"关闭事件应记录真实已检查序列")
		ctx.eq_int_array(_int_array(Array(closed.get("completed_seat_ids", []))), [5, 4, 3],
			"关闭事件应记录真实完成序列")
		ctx.eq_int_array(_int_array(Array(closed.get("skipped_seat_ids", []))), [1, 2],
			"关闭事件应记录真实跳过序列（含最初目标）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 4,
		"应分别记录初始与三次传导伤害")
	ctx.end_test()


# ============================================================
# T47：完全防止与终局截断
# ============================================================

## T47-A：真实属性伤害被完全防止 → 不启动传导、不重置；并提供未防止时会传导的对照。
func _test_t47_initial_full_prevention_no_start(ctx: RefCounted) -> void:
	ctx.begin_test("T47-A：真实属性伤害被完全防止时不启动传导也不重置（含未防止对照）")
	var fire_slash_ids: Array = Fixture.card_ids_of(&"huosha")
	ctx.check(not fire_slash_ids.is_empty(), "牌表中应存在火焰杀实体牌（真实属性伤害来源）")
	if fire_slash_ids.is_empty():
		ctx.end_test()
		return
	var fire_slash_id := int(fire_slash_ids[0])

	var session: RefCounted = Stage.new_session(7881)
	if not Fixture.require_ready(session, ctx, "T47 初始完全防止用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_HANBING), "置景：席位 1 寒冰剑")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_BLACK, Fixture.C_SHAN_HEART]),
		"置景：席位 2 持两张牌供寒冰剑弃置")
	Fixture.set_chained(session, 2, true)
	Fixture.set_chained(session, 4, true)
	if not _anchor(session, 1, ctx, "T47 初始完全防止用例"):
		ctx.end_test()
		return
	var outcome: RefCounted = Fixture.deal_damage(
		session, 1, 2, 2, CardEnums.DamageAttribute.FIRE, &"slash", fire_slash_id
	)
	ctx.check(F4A.advance_ok(outcome), "火焰杀伤害请求应被受理")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "寒冰剑应在造成伤害时提出替代效果询问")
	if request != null:
		ctx.eq(str(request.context.get("reason", "")), "weapon_damage_alternative",
			"寒冰剑询问应使用武器替代效果通道")
		ctx.check(F4A.choose_option(session, 1, "hanbingjian_discard_two").accepted,
			"选择「弃置目标两张牌」应被接受")
	_choose_hanbingjian_hand_cards(session, ctx)
	ctx.eq(_prevented_count(session, 2), 1, "应记录一次「伤害被完全防止」")
	ctx.eq(_prevented_count(session, 2, "damage_prevented_discard_two"), 1,
		"防止原因应为寒冰剑替代效果（damage_prevented_discard_two）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 0,
		"完全防止时不得产生任何伤害记录")
	ctx.eq(_after_receive_count(session, 2), 0, "完全防止不得触发「受到伤害后」")
	ctx.eq(_health(session, 2), 4, "完全防止时不得扣减体力")
	ctx.eq(_health(session, 4), 4, "初始伤害被防止时不得传导给其他横置角色")
	ctx.eq(_chain_starts(session).size(), 0, "初始属性伤害被完全防止时不得启动传导（B 15.3）")
	ctx.check(_chained(session, 2), "完全防止的初始伤害不重置横置角色（A v1.10 2.11）")
	ctx.check(_chained(session, 4), "未被传导的角色保持横置")
	ctx.eq(_reset_count(session, 2), 0, "完全防止时不得记录传导重置")
	ctx.eq(session.zones.cards_in(session.store.player(2).hand_zone_id).size(), 0,
		"寒冰剑应弃置目标两张牌（此时其手牌清空）")

	# 对照：同一属性伤害未被防止时会传导（证明该场景确为会传导的属性伤害，而非普通伤害）。
	var control: RefCounted = Stage.new_session(7884)
	if not Fixture.require_ready(control, ctx, "T47 属性伤害传导对照"):
		ctx.end_test()
		return
	Fixture.set_chained(control, 2, true)
	Fixture.set_chained(control, 4, true)
	if not _anchor(control, 1, ctx, "T47 属性伤害传导对照"):
		ctx.end_test()
		return
	var control_outcome: RefCounted = Fixture.deal_damage(
		control, 1, 2, 2, CardEnums.DamageAttribute.FIRE, &"slash", fire_slash_id
	)
	ctx.check(F4A.advance_ok(control_outcome), "对照场景的火焰伤害请求应被受理")
	F4A.settle(control)
	ctx.eq_int_array(_damage_targets(control), [2, 4], "未防止时初始伤害应传导给其他横置角色")
	ctx.eq_int_array(_checked_seats(control), [1, 5, 4, 3, 2], "对照场景检查环应从锚点 1 起逆时针")
	ctx.eq(_chain_starts(control).size(), 1, "未防止时应启动一次传导")
	ctx.eq(int(_chain_start(control).get("chain_base_amount", -1)), 2, "对照场景基数应为初始实际伤害 2")
	ctx.eq(_health(control, 2), 2, "对照场景初始触发者应实际受到 2 点")
	ctx.eq(_health(control, 4), 2, "对照场景传导目标应按固定基数受到 2 点")
	ctx.check(not _chained(control, 2), "对照场景初始放置者应被重置")
	ctx.check(not _chained(control, 4), "对照场景受传导者应被重置")
	ctx.eq(_reset_count(control, 4), 1, "对照场景受传导者应恰好重置一次")
	ctx.end_test()


## T47-A'：普通伤害根本不启动传导（保留原覆盖方向，明确不作为属性防止证据）。
func _choose_hanbingjian_hand_cards(session: RefCounted, ctx: RefCounted) -> void:
	for _index in range(2):
		var request: RefCounted = F4A.advance_until_reason(session, "hanbingjian_pick")
		ctx.check(request != null, "发动者应逐次收到寒冰剑选牌请求")
		if request == null:
			return
		ctx.check(F4A.choose_option(session, 1, "random_hand").accepted, "选择一张暗手牌")
	F4A.settle(session)


func _test_t47_normal_damage_never_conducts(ctx: RefCounted) -> void:
	ctx.begin_test("T47-A'：普通伤害（藤甲免疫普通杀）不启动传导——非属性防止证据")
	var session: RefCounted = Stage.new_session(7885)
	if not Fixture.require_ready(session, ctx, "普通伤害不传导用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 2, Fixture.C_EQ_TENGJIA), "置景：席位 2 藤甲")
	Fixture.set_chained(session, 2, true)
	Fixture.set_chained(session, 4, true)
	if not _anchor(session, 1, ctx, "普通伤害不传导用例"):
		ctx.end_test()
		return
	var outcome: RefCounted = Fixture.deal_damage(
		session, 1, 2, 1, CardEnums.DamageAttribute.NORMAL, &"slash"
	)
	ctx.check(F4A.advance_ok(outcome), "普通杀伤害请求应被受理")
	F4A.settle(session)
	ctx.eq(_health(session, 2), 4, "完全防止时不得扣减体力")
	ctx.eq(_health(session, 4), 4, "普通伤害不得传导给其他横置角色")
	ctx.eq(_chain_starts(session).size(), 0, "普通（非属性）伤害不启动传导")
	ctx.check(_chained(session, 2), "完全防止的伤害不重置横置角色")
	ctx.check(_chained(session, 4), "未被传导的角色保持横置")
	ctx.check(_prevented_count(session, 2) >= 1, "应记录一次伤害被完全防止")
	ctx.end_test()


## T47-B：中间目标被完全防止（阶段夹具／非正式牌集自然可达）→ 不重置且后续继续。
func _test_t47_middle_full_prevention_continues(ctx: RefCounted) -> void:
	ctx.begin_test("T47-B：传导中间目标被完全防止（阶段夹具契约验证）→ 不重置且后续继续")
	var session: RefCounted = Stage.new_session(7886)
	if not Fixture.require_ready(session, ctx, "传导中间完全防止用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 5, Fixture.C_EQ_RENWANG), "置景：席位 5 仁王盾")
	for seat_id in [1, 5, 4, 3]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 2, false)
	if not _anchor(session, 1, ctx, "传导中间完全防止用例"):
		ctx.end_test()
		return
	# 阶段夹具：只推进到「席位 5 的传导子帧刚被分派、尚未结算」的真实时刻。
	session.kernel.start_damage(2, 1, 2, CardEnums.DamageAttribute.FIRE, &"test_fire")
	ctx.check(Stage.advance_until_action(session, "chain_child_dispatched", 5),
		"阶段夹具应停在席位 5 的传导子帧刚被分派、尚未结算的时刻")
	ctx.eq_int_array(Stage.seats_of(Stage.dispatched_records(session)), [5],
		"此刻应恰好只分派了一个子帧（一次只分派一个）")
	# 依赖替身：把该活动子帧的 cause／card_id 替换为原伤害的 slash 与一张黑色杀，
	# 以命中正式防具「仁王盾」的真实完全防止分支（正式牌集端到端不可达，见文件头说明）。
	ctx.check(Stage.substitute_active_child_context(session, &"slash", Fixture.C_SHA_BLACK),
		"依赖替身应命中当前活动子帧（席位 5）")
	session.advance()

	ctx.eq_int_array(_damage_targets(session), [1, 4, 3],
		"被完全防止的中间目标不产生 DAMAGE_APPLIED，后续目标仍正常结算")
	ctx.eq_int_array(_damage_amounts(session), [2, 2, 2], "后续目标仍应按固定基数 2 结算")
	ctx.eq(_health(session, 5), 4, "被完全防止的中间目标不得扣血")
	ctx.eq(_after_receive_count(session, 5), 0, "被完全防止的子伤害不得触发「受到伤害后」")
	ctx.eq(_reset_count(session, 5), 0, "被完全防止的子伤害不得触发传导重置")
	ctx.check(_chained(session, 5), "被完全防止的目标仍应保持横置（不重置）")
	ctx.eq(_prevented_count(session, 5, "renwangdun_immune_black_slash"), 1,
		"应由仁王盾的真实免疫分支完全防止（黑色杀）")
	ctx.eq(_health(session, 4), 2, "完全防止不中断批次：后续席位 4 仍按基数 2 结算")
	ctx.eq(_health(session, 3), 2, "完全防止不中断批次：后续席位 3 仍按基数 2 结算")
	ctx.check(not _chained(session, 4), "实际受伤的后续目标应被重置")
	ctx.check(not _chained(session, 3), "实际受伤的后续目标应被重置")
	ctx.eq(_reset_count(session, 4), 1, "后续目标应恰好重置一次")
	ctx.eq(_reset_count(session, 3), 1, "后续目标应恰好重置一次")
	ctx.eq(_health(session, 1), _max_health(session, 1) - 2, "初始触发者应实际受到 2 点（基数来源）")
	ctx.eq(_chain_starts(session).size(), 1, "仍只启动一次传导")
	ctx.eq(int(_chain_start(session).get("chain_base_amount", -1)), 2, "基数仍固定为初始实际伤害 2")

	var completed: Array = Stage.completed_records(session)
	ctx.eq_int_array(Stage.seats_of(completed), [5, 4, 3], "真实完成序列应为 5、4、3")
	if completed.size() == 3:
		ctx.eq(bool((completed[0] as Dictionary).get("prevented", false)), true,
			"席位 5 的完成记录应标记 prevented=true")
		ctx.eq(int((completed[0] as Dictionary).get("applied_amount", -1)), 0,
			"被完全防止的子帧应记录实际伤害 0（不得使用哨兵值，也不得为正数）")
		ctx.eq(bool((completed[1] as Dictionary).get("prevented", false)), false,
			"席位 4 的完成记录应为实际受伤")
		ctx.eq(int((completed[1] as Dictionary).get("applied_amount", -1)), 2,
			"席位 4 的完成记录应记录实际伤害 2")
	# AUD-F4A-Q04-B：完成结果必须由子帧真实交接；完全防止者记录 0／prevented=true，
	# 成功受伤者记录实际值，两者都不得退化为 -1／result_captured=false。
	var raw_completed: Array = Stage.records_of(session, "chain_child_completed")
	ctx.eq(raw_completed.size(), 3, "完成记录应为 3 条（席位 5、4、3）")
	for record in raw_completed:
		ctx.eq(bool((record as Dictionary).get("result_captured", false)), true,
			"每条传导子完成结果都必须由子帧真实交接（result_captured=true）")
	ctx.eq_int_array(_checked_seats(session), [1, 5, 4, 3, 2], "检查顺序仍为完整逆时针环")
	ctx.eq(str(_checked_results(session)),
		str(["skip_origin_target", "damaged", "damaged", "damaged", "skip_not_chained"]),
		"到达并完整结束子伤害的席位（含被完全防止者）结果均记为 damaged，跳过类单独记录")
	ctx.eq(_damage_frame_count(session), 0, "批次结束后不得残留伤害结算帧")
	ctx.end_test()


## T47-C：传导过程中触发终局（中途目标阵亡）→ 立即停止后续传导并按既有技术收尾。
func _test_t47_terminal_stops_remaining_chain(ctx: RefCounted) -> void:
	ctx.begin_test("T47-C：传导中途阵亡触发终局 → 立即停止后续传导并完成技术收尾")
	var session: RefCounted = Stage.new_session(7883)
	if not Fixture.require_ready(session, ctx, "铁索终局用例"):
		ctx.end_test()
		return
	# anchor=3 → 环 [3,2,1,5,4]；最初目标 2；主公席位 1 体力 1（第 3 个被检查者）。
	for seat_id in [2, 3, 4, 5, 1]:
		Fixture.set_chained(session, int(seat_id), true)
	session.store.player(1).health = 1
	if not _anchor(session, 3, ctx, "铁索终局用例"):
		ctx.end_test()
		return
	var outcome: RefCounted = Fixture.deal_damage(
		session, 5, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(outcome), "初始伤害请求应被受理")
	var last: RefCounted = _drive_declining_rescue(session)
	ctx.check(last != null, "终局后应完成技术收尾（不返回 NEED_INPUT）")
	ctx.check(session.state.victory != null, "主公阵亡应产生终局结果")
	ctx.eq(int(session.state.termination_state), 2, "终局技术收尾应达到 FINISHED")
	ctx.check(session.state.frames.is_empty(), "技术收尾后不得残留结算帧")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"GAME_FINISHED 只应记录一次")
	ctx.eq(_chain_starts(session).size(), 1, "初始者实际受伤后应启动一次传导")
	ctx.eq_int_array(_damage_targets(session), [2, 3, 1],
		"实际伤害应到触发终局的席位 1 为止：初始 2 → 3 → 1")
	ctx.eq(_health(session, 5), 4, "终局时尚未检查的席位 5 不得受伤")
	ctx.eq(_health(session, 4), 4, "终局时尚未检查的席位 4 不得受伤")
	ctx.check(_chained(session, 5), "终局时尚未检查的席位 5 不得被重置")
	ctx.check(_chained(session, 4), "终局时尚未检查的席位 4 不得被重置")
	ctx.eq(_reset_count(session, 5), 0, "未到达席位不得产生传导重置记录")
	ctx.eq(_reset_count(session, 4), 0, "未到达席位不得产生传导重置记录")
	var checked: Array = _checked_seats(session)
	ctx.check(not checked.has(5) and not checked.has(4), "终局后不得再检查席位 5／4")
	# 终局后不再有新的伤害或请求。
	var damage_after: int = Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED)
	var advance: RefCounted = session.advance()
	ctx.eq(String(advance.status), "FINISHED", "终局后推进应直接返回 FINISHED")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), damage_after,
		"终局后不得再产生任何伤害")
	ctx.check(session.pending_request() == null, "终局后不得再产生待答请求")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"继续推进不得重复终局记录")
	ctx.end_test()


# ============================================================
# T51：起点、方向与跨环
# ============================================================

func _test_t51_five_player_ring_from_anchor(ctx: RefCounted) -> void:
	ctx.begin_test("T51：回合／来源／最初目标互异，起点本人横置时首先检查本人（5 人 anchor=3）")
	# anchor=3、来源=1、最初目标=2：三者互异；席位 3（起点本人）横置 → 首先检查本人。
	var session: RefCounted = Stage.new_session(7891)
	if not Fixture.require_ready(session, ctx, "T51 五人环用例"):
		ctx.end_test()
		return
	for seat_id in [2, 3, 4, 5]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	if not _anchor(session, 3, ctx, "T51 五人环用例"):
		ctx.end_test()
		return
	var outcome: RefCounted = Fixture.deal_damage(
		session, 1, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(outcome), "初始 1 点火焰伤害应被受理")
	F4A.settle(session)

	var start: Dictionary = _chain_start(session)
	ctx.check(not start.is_empty(), "应启动一次传导")
	if not start.is_empty():
		ctx.eq(int(start.get("anchor_seat_id", -1)), 3, "锚点应为当前回合角色席位 3")
		ctx.eq(int(start.get("source_seat_id", -1)), 1, "来源应为席位 1")
		ctx.eq(int(start.get("origin_target_seat_id", -1)), 2, "最初目标应为席位 2")
		ctx.check(int(start.get("anchor_seat_id", -1)) != int(start.get("source_seat_id", -1))
			and int(start.get("anchor_seat_id", -1)) != int(start.get("origin_target_seat_id", -1))
			and int(start.get("source_seat_id", -1)) != int(start.get("origin_target_seat_id", -1)),
			"回合角色、来源与最初目标必须互不相同")
		ctx.eq_int_array(_int_array(Array(start.get("planned_seat_ids", []))), [3, 2, 1, 5, 4],
			"五人 anchor=3 的计划检查环应为 [3,2,1,5,4]")
	ctx.eq_int_array(_checked_seats(session), [3, 2, 1, 5, 4],
		"真实检查顺序应为 anchor=3 起的完整逆时针环")
	ctx.eq_int_array(_int_array(_checked_ring_indexes(session)), [0, 1, 2, 3, 4], "ring_index 应为 0～4")
	ctx.eq(str(_checked_results(session)),
		str(["damaged", "skip_origin_target", "skip_not_chained", "damaged", "damaged"]),
		"起点本人横置时应首先检查并传导给本人；最初目标不重复受伤")
	ctx.eq_int_array(_dispatched_seats(session), [3, 5, 4], "第一个被分派子伤害的席位必须是起点本人 3")
	ctx.eq_int_array(_damage_targets(session), [2, 3, 5, 4],
		"真实受伤事件序列应为 初始 2 → 3 → 5 → 4（不是数值降序，也不是从来源起算）")
	ctx.eq_int_array(_damage_amounts(session), [1, 1, 1, 1], "各次伤害均按固定基数 1 结算")
	ctx.eq(_health(session, 3), 3, "起点本人应按固定基数受到 1 点")
	ctx.eq(_health(session, 5), 3, "环上后续席位应按固定基数受到 1 点")
	ctx.eq(_health(session, 4), 3, "环上后续席位应按固定基数受到 1 点")
	ctx.eq(_health(session, 1), _max_health(session, 1), "来源且非连环的席位 1 不得受伤")
	ctx.eq(_reset_count(session, 2), 1, "最初目标在批次启动时按既有规则重置一次（已结算伤害不重复施加）")
	ctx.check(not _completed_seats(session).has(2), "最初目标不得计入传导完成序列")
	ctx.eq(_damage_count_for(session, 2), 1, "最初目标只应有初始伤害、不得重复受伤")

	# 对照：anchor=1 → [1,5,4,3,2]（非 1 起点与跨环的另一侧）。
	var control: RefCounted = Stage.new_session(7892)
	if not Fixture.require_ready(control, ctx, "T51 锚点 1 环对照"):
		ctx.end_test()
		return
	for seat_id in [2, 1, 5, 4]:
		Fixture.set_chained(control, int(seat_id), true)
	Fixture.set_chained(control, 3, false)
	if not _anchor(control, 1, ctx, "T51 锚点 1 环对照"):
		ctx.end_test()
		return
	var control_outcome: RefCounted = Fixture.deal_damage(
		control, 3, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(control_outcome), "对照场景初始伤害应被受理")
	F4A.settle(control)
	ctx.eq_int_array(_checked_seats(control), [1, 5, 4, 3, 2],
		"anchor=1 的检查环应为 [1,5,4,3,2]")
	ctx.eq_int_array(_damage_targets(control), [2, 1, 5, 4],
		"对照场景真实受伤序列应为 初始 2 → 1 → 5 → 4")
	ctx.eq_int_array(_int_array(Array(_chain_start(control).get("planned_seat_ids", []))),
		[1, 5, 4, 3, 2], "对照场景计划检查环应为 [1,5,4,3,2]")
	ctx.end_test()


func _test_t51_eight_player_cross_ring(ctx: RefCounted) -> void:
	ctx.begin_test("T51：八人跨环对照（anchor=3 → [3,2,1,8,7,6,5,4]）")
	var session: RefCounted = Stage.new_session(7893, 8, &"classic_identity_8")
	if not Fixture.require_ready(session, ctx, "T51 八人跨环用例"):
		ctx.end_test()
		return
	for seat_id in [2, 3, 4, 5, 6, 7, 8]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	if not _anchor(session, 3, ctx, "T51 八人跨环用例"):
		ctx.end_test()
		return
	var outcome: RefCounted = Fixture.deal_damage(
		session, 1, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(outcome), "初始 1 点火焰伤害应被受理")
	F4A.settle(session)
	ctx.eq_int_array(_int_array(Array(_chain_start(session).get("planned_seat_ids", []))),
		[3, 2, 1, 8, 7, 6, 5, 4], "八人 anchor=3 的计划检查环应为 [3,2,1,8,7,6,5,4]")
	ctx.eq_int_array(_checked_seats(session), [3, 2, 1, 8, 7, 6, 5, 4],
		"真实检查顺序应为完整逆时针跨环")
	ctx.eq_int_array(_damage_targets(session), [2, 3, 8, 7, 6, 5, 4],
		"真实受伤序列应为 初始 2 → 3 → 8 → 7 → 6 → 5 → 4")
	ctx.eq_int_array(_dispatched_seats(session), [3, 8, 7, 6, 5, 4], "完成序列同环顺序")
	ctx.eq(_health(session, 7), 3, "跨环中的席位 7 应按固定基数受到 1 点")
	ctx.eq(_health(session, 1), _max_health(session, 1), "来源且非连环的席位 1 不得受伤")
	ctx.eq(_reset_count(session, 7), 1, "跨环中的实际受伤者应恰好重置一次")
	ctx.end_test()


# ============================================================
# T52／T53：初始者与中途者阵亡（未终局）继续
# ============================================================

func _test_t52_origin_death_nonterminal_continues(ctx: RefCounted) -> void:
	ctx.begin_test("T52：初始目标实际受伤后救援失败阵亡且未终局 → 后续横置者仍按本批顺序受伤")
	var session: RefCounted = _build_death_case("initial", false, 7894)
	if not Fixture.require_ready(session, ctx, "T52 初始者阵亡用例"):
		ctx.end_test()
		return
	# F5 hands off the dead player's completed turn after the batch closes.
	ctx.eq(int(Stage.closed_record(session).get("anchor_seat_id", -1)), 3, "关闭前整个传导批次仍固定原锚点3")
	ctx.eq(Stage.turn_anchor_of(session), 2, "传导完成后正常交接下一存活角色2")
	ctx.check(not _alive(session, 3), "最初目标席位 3 应真实阵亡")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 0,
		"仅一名反贼阵亡、其余反贼存活 → 未终局")
	ctx.eq(_chain_starts(session).size(), 1, "初始者已阵亡仍应启动并完成本批传导")
	var start: Dictionary = _chain_start(session)
	ctx.eq(int(start.get("origin_target_seat_id", -1)), 3, "批次上下文应保留最初目标席位 3")
	ctx.eq(int(start.get("source_seat_id", -1)), 1, "批次上下文应保留原来源席位 1")
	ctx.eq(int(start.get("anchor_seat_id", -1)), 3, "批次上下文应保留回合锚点 3")
	ctx.eq(int(start.get("chain_base_amount", -1)), 1, "基数应为最初目标最终实际伤害 1（不因死亡重算）")
	ctx.eq_int_array(_damage_targets(session), [3, 2, 5, 4],
		"后续横置者仍应按本批顺序受伤：初始 3 → 2 → 5 → 4")
	ctx.eq_int_array(_damage_amounts(session), [1, 1, 1, 1], "所有传导子伤害均按固定基数 1 结算")
	ctx.eq(_health(session, 2), 3, "席位 2 应按固定基数受到 1 点")
	ctx.eq(_health(session, 5), 3, "席位 5 应按固定基数受到 1 点")
	ctx.eq(_health(session, 4), 3, "席位 4 应按固定基数受到 1 点")
	# 原始伤害、救援与死亡必须先完整结束，随后才开始传导。
	var death_index: int = _death_index(session, 3)
	ctx.check(death_index >= 0, "应记录最初目标席位 3 的阵亡事件")
	ctx.check(death_index < _damage_index(session, 2),
		"最初目标的濒死／救援／死亡必须先于后续传导子伤害（本批在死亡完成后才启动）")
	ctx.eq_int_array(_completed_seats(session), [2, 5, 4],
		"最初目标不计入传导完成序列（已结算的初始伤害不重复施加）")
	ctx.eq(_reset_count(session, 3), 1, "最初目标在批次启动时按既有规则重置一次（不因阵亡取消）")
	ctx.eq(_reset_count(session, 2), 1, "后续实际受伤者应恰好重置一次")
	ctx.eq(_reset_count(session, 5), 1, "后续实际受伤者应恰好重置一次")
	ctx.eq(_reset_count(session, 4), 1, "后续实际受伤者应恰好重置一次")
	ctx.eq_int_array(_checked_seats(session), [3, 2, 1, 5, 4], "检查环仍从锚点 3 起逆时针")
	ctx.eq(str(_checked_results(session)),
		str(["skip_origin_target", "damaged", "skip_not_chained", "damaged", "damaged"]),
		"最初目标已阵亡时仍按 skip_origin_target 跳过，不依赖其死亡后的存活或标记")
	ctx.end_test()


func _test_t53_mid_death_nonterminal_anchor_preserved(ctx: RefCounted) -> void:
	ctx.begin_test("T53：中途受传导者救援失败阵亡但未终局 → 完整结算后继续，且保留原回合席位锚点")
	var session: RefCounted = _build_death_case("mid", false, 7895)
	if not Fixture.require_ready(session, ctx, "T53 中途阵亡用例"):
		ctx.end_test()
		return
	ctx.check(not _alive(session, 3), "中途受传导者席位 3 应真实阵亡")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_GAME_FINISHED), 0,
		"仅一名反贼阵亡、其余反贼存活 → 未终局")
	ctx.eq(int(Stage.closed_record(session).get("anchor_seat_id", -1)), 3, "中途阵亡不改传导批次的固定原锚点3")
	ctx.eq(Stage.turn_anchor_of(session), 2, "本批关闭后才交接下一存活角色2")
	ctx.eq_int_array(_damage_targets(session), [2, 3, 5, 4],
		"中途阵亡完整结算后继续后续席位：初始 2 → 3 → 5 → 4")
	var death_index: int = _death_index(session, 3)
	ctx.check(death_index >= 0 and death_index < _damage_index(session, 5),
		"中途阵亡的完整救援／死亡必须先于下一个传导子伤害")
	ctx.eq_int_array(_checked_seats(session), [3, 2, 1, 5, 4],
		"锚点阵亡不改检查环：仍为 [3,2,1,5,4]")
	var start: Dictionary = _chain_start(session)
	ctx.eq(int(start.get("anchor_seat_id", -1)), 3, "启动事件应保留原回合席位锚点 3")
	ctx.eq(int(start.get("source_seat_id", -1)), 1, "来源不得因锚点阵亡而改为下一存活者")
	ctx.eq(int(start.get("chain_base_amount", -1)), 1, "基数不得重算")
	var closed: Dictionary = Stage.closed_record(session)
	ctx.check(not closed.is_empty(), "整环检查完毕应记录关闭事件")
	if not closed.is_empty():
		ctx.eq(int(closed.get("anchor_seat_id", -1)), 3, "关闭事件仍应保留原回合席位锚点 3")
		ctx.eq_int_array(_int_array(Array(closed.get("checked_seat_ids", []))), [3, 2, 1, 5, 4],
			"真实已检查序列应为 [3,2,1,5,4]（非数值降序、非来源起算）")
		ctx.eq_int_array(_int_array(Array(closed.get("completed_seat_ids", []))), [3, 5, 4],
			"真实完成序列应为 [3,5,4]（阵亡者仍算作已完成并重置）")
		ctx.eq_int_array(_int_array(Array(closed.get("skipped_seat_ids", []))), [2, 1],
			"真实跳过序列应为 [2,1]")
	ctx.eq_int_array(_damage_amounts(session), [1, 1, 1, 1], "不重算基数：后续伤害仍为 1")
	ctx.eq(_health(session, 5), 3, "后续席位 5 应按固定基数受到 1 点")
	ctx.eq(_health(session, 4), 3, "后续席位 4 应按固定基数受到 1 点")
	ctx.eq(_reset_count(session, 3), 1, "阵亡的中途受传导者仍应在受伤时重置一次")
	ctx.eq(_reset_count(session, 5), 1, "后续实际受伤者应恰好重置一次")
	ctx.eq(_reset_count(session, 4), 1, "后续实际受伤者应恰好重置一次")
	ctx.end_test()


# ============================================================
# T54：两组固定基数例证 + 白银狮子 + 酒不重复增伤
# ============================================================

func _test_t54_two_fixed_base_examples_and_baiyin(ctx: RefCounted) -> void:
	ctx.begin_test("T54：A 1 火伤→B 藤甲 2→C 1；A 藤甲原始 1 实际 2→后续 2（含白银狮子）")
	# 例证一：A（席位 1）无修正受 1 火伤 → B（席位 5）藤甲受 2 → C（席位 4）无防具受 1。
	var first: RefCounted = Stage.new_session(7896)
	if not Fixture.require_ready(first, ctx, "T54 例证一"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(first, 5, Fixture.C_EQ_TENGJIA), "置景：席位 5 藤甲")
	for seat_id in [1, 5, 4]:
		Fixture.set_chained(first, int(seat_id), true)
	Fixture.set_chained(first, 2, false)
	if not _anchor(first, 1, ctx, "T54 例证一"):
		ctx.end_test()
		return
	var first_outcome: RefCounted = Fixture.deal_damage(
		first, 2, 1, 1, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(first_outcome), "例证一初始 1 点火焰伤害应被受理")
	F4A.settle(first)
	ctx.eq(int(_chain_start(first).get("chain_base_amount", -1)), 1, "例证一基数应为 1")
	ctx.eq(int(_chain_start(first).get("source_seat_id", -1)), 2, "例证一来源应为席位 2")
	ctx.eq(int(_chain_start(first).get("attribute", -1)), int(CardEnums.DamageAttribute.FIRE),
		"例证一属性应为火焰")
	ctx.eq_int_array(_damage_targets(first), [1, 5, 4], "例证一伤害序列应为 A(1) → B(5) → C(4)")
	ctx.eq_int_array(_damage_amounts(first), [1, 2, 1], "例证一数值应为 1 → 2 → 1")
	ctx.check(_damage_index(first, 1) < _damage_index(first, 5)
		and _damage_index(first, 5) < _damage_index(first, 4),
		"例证一必须断言真实事件先后：A → B → C")
	ctx.eq(_health(first, 1), _max_health(first, 1) - 1, "A 应实际受到 1 点")
	ctx.eq(_health(first, 5), 2, "B 藤甲应实际受到 2 点（1+1）")
	ctx.eq(_health(first, 4), 3, "C 无防具仍应按固定基数 1 结算（B 的局部 2 不回写基数）")

	# 例证二：A（席位 3）藤甲使原始 1 实际为 2 → 后续无防具席位仍受 2；含白银狮子独立修正。
	var second: RefCounted = Stage.new_session(7897)
	if not Fixture.require_ready(second, ctx, "T54 例证二"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(second, 3, Fixture.C_EQ_TENGJIA), "置景：席位 3 藤甲")
	ctx.expect_ok(Fixture.place_equipment(second, 5, Fixture.C_EQ_BAIYIN), "置景：席位 5 白银狮子")
	for seat_id in [3, 2, 5, 4]:
		Fixture.set_chained(second, int(seat_id), true)
	Fixture.set_chained(second, 1, false)
	if not _anchor(second, 3, ctx, "T54 例证二"):
		ctx.end_test()
		return
	var second_outcome: RefCounted = Fixture.deal_damage(
		second, 1, 3, 1, CardEnums.DamageAttribute.FIRE, &"test_fire"
	)
	ctx.check(F4A.advance_ok(second_outcome), "例证二初始 1 点火焰伤害应被受理")
	F4A.settle(second)
	ctx.eq(int(_chain_start(second).get("chain_base_amount", -1)), 2,
		"例证二基数应为最初目标最终实际伤害 2（不取修正前基础值）")
	ctx.eq_int_array(_damage_targets(second), [3, 2, 5, 4],
		"例证二伤害序列应为 初始 3 → 2 → 5 → 4")
	ctx.eq_int_array(_damage_amounts(second), [2, 2, 1, 2],
		"例证二数值应为 2 → 2 → 1（白银狮子）→ 2（基数未被回写）")
	ctx.eq(_health(second, 3), 2, "A 藤甲使原始 1 实际为 2")
	ctx.eq(_health(second, 2), 2, "后续无防具席位应按固定基数 2 结算")
	ctx.eq(_health(second, 5), 3, "白银狮子把 2 点减为 1 点（局部独立修正）")
	ctx.eq(_health(second, 4), 2, "白银狮子之后的席位仍按固定基数 2 结算（局部结果不回写）")
	ctx.check(_damage_index(second, 5) < _damage_index(second, 4),
		"白银狮子独立修正必须发生在后续席位之前，才能证明基数未被回写")
	ctx.eq(_reset_count(second, 5), 1, "被减伤的受传导者仍应重置一次")
	ctx.end_test()


func _test_t54_wine_not_reapplied_to_children(ctx: RefCounted) -> void:
	ctx.begin_test("T54：来源酒增伤只作用于初始伤害，传导子伤害不得再次加（真实出牌流程）")
	var huosha_ids: Array = Fixture.card_ids_of(&"huosha")
	ctx.check(not huosha_ids.is_empty(), "牌表中应存在火焰杀实体牌")
	if huosha_ids.is_empty():
		ctx.end_test()
		return
	var huosha_id := int(huosha_ids[0])
	var session: RefCounted = Stage.new_session(7898)
	if not Fixture.require_ready(session, ctx, "T54 酒增伤传导用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 4, Fixture.C_EQ_BAIYIN), "置景：席位 4 白银狮子")
	for seat_id in [2, 5, 4, 3]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIU_A, huosha_id]), "置景：席位 1 持酒与火杀")
	if not _anchor(session, 1, ctx, "T54 酒增伤传导用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.use_card(session, 1, Fixture.C_JIU_A, [1]).accepted, "出牌阶段使用酒应被接受")
	session.advance()
	ctx.check(session.kernel.jiu_boost_pending(1), "酒增伤标记应已生效")
	ctx.check(Fixture.use_card(session, 1, huosha_id, [2]).accepted, "对横置的席位 2 使用火杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "席位 2 放弃闪应被接受")
	session.advance()
	F4A.settle(session)

	ctx.eq(Fixture.actions(session, "wine_damage_boost").size(), 1,
		"酒增伤只应在初始伤害结算中生效一次，传导子伤害不得再次加")
	ctx.eq(int(_chain_start(session).get("chain_base_amount", -1)), 2,
		"基数应为含酒增伤的初始实际伤害 1+1=2")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 4,
		"初始伤害与三个实际传导子伤害应各记录一次")
	ctx.eq_int_array(_damage_targets(session), [2, 5, 4, 3],
		"传导顺序应为 初始 2 → 5 → 4 → 3（来源席位 1 非连环被跳过）")
	ctx.eq_int_array(_damage_amounts(session), [2, 2, 1, 2],
		"传导子伤害不得再次加酒：席位 5 应为 2（而非 3）；白银狮子席位 4 为 1")
	ctx.eq(_health(session, 2), 2, "初始目标应受到含酒增伤的 2 点")
	ctx.eq(_health(session, 5), 2, "传导子伤害不得再次加酒（应为 2，若重复加酒则更少）")
	ctx.eq(_health(session, 4), 3, "白银狮子把固定基数 2 减为 1 点")
	ctx.eq(_health(session, 3), 2, "白银狮子之后的席位仍按固定基数 2 结算")
	var child_causes: Array = []
	for record in Stage.damage_records(session):
		child_causes.append(str((record as Dictionary).get("cause", "")))
	ctx.eq(str(child_causes), str(["slash", "chain_conduction", "chain_conduction", "chain_conduction"]),
		"初始伤害保持原 cause，传导子伤害 cause 固定为 chain_conduction")
	ctx.eq(_reset_count(session, 5), 1, "酒增伤不影响受传导者的既有重置")
	ctx.end_test()


# ============================================================
# T55：到达时检查当前连环状态（阶段夹具）
# ============================================================

func _test_t55_arrival_time_chain_state_check(ctx: RefCounted) -> void:
	ctx.begin_test("T55：到达席位时检查当前连环状态（阶段夹具：启动后新增／解除横置均可验证）")
	var session: RefCounted = Stage.new_session(7899)
	if not Fixture.require_ready(session, ctx, "T55 到达时检查用例"):
		ctx.end_test()
		return
	# 启动时：席位 3（最初目标，起点本人）、2、5、4 横置；席位 1（来源）未横置。
	for seat_id in [3, 2, 5, 4]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	if not _anchor(session, 3, ctx, "T55 到达时检查用例"):
		ctx.end_test()
		return
	# 阶段夹具：只推进到「席位 2 的传导子伤害完整结束、调度器尚未检查下一席」的真实时刻。
	session.kernel.start_damage(5, 3, 1, CardEnums.DamageAttribute.FIRE, &"test_fire")
	ctx.check(Stage.advance_until_action(session, "chain_child_completed", 2),
		"阶段夹具应停在席位 2 子伤害完整结束、尚未检查下一席的时刻")
	ctx.eq_int_array(_completed_seats(session), [2], "此刻只应完成席位 2 的子伤害")
	ctx.eq_int_array(_damage_targets(session), [3, 2], "此刻只应有初始伤害与席位 2 的传导伤害")
	var scheduler: RefCounted = Stage.scheduler_frame(session)
	ctx.check(scheduler != null, "此刻批次调度帧应仍在栈内等待")
	if scheduler != null:
		ctx.eq(int(scheduler.local.get("check_cursor", -1)), 2,
			"检查游标应停在下一待检查席位（环下标 2 = 席位 1）")
	# 启动后改变尚未到达席位的连环状态：席位 1 新增横置、席位 5 解除横置。
	Fixture.set_chained(session, 1, true)
	Fixture.set_chained(session, 5, false)
	session.advance()

	ctx.eq_int_array(_checked_seats(session), [3, 2, 1, 5, 4],
		"仍按启动时的完整环逐席到达检查，已检查者不重新绕环")
	ctx.eq(str(_checked_results(session)),
		str(["skip_origin_target", "damaged", "damaged", "skip_not_chained", "damaged"]),
		"到达席位 1 时按当前状态受伤，到达席位 5 时按当前状态跳过")
	ctx.eq_int_array(_damage_targets(session), [3, 2, 1, 4],
		"启动后新增横置的席位 1 应受伤；启动后解除横置的席位 5 不受伤")
	ctx.eq(_health(session, 1), _max_health(session, 1) - 1, "启动后新增横置的席位 1 应按固定基数受到 1 点")
	ctx.eq(_health(session, 5), 4, "启动后解除横置的席位 5 不得受伤")
	ctx.check(not _chained(session, 5), "被跳过的席位保持解除横置状态")
	ctx.eq(_health(session, 4), 3, "后续仍横置的席位 4 应正常受伤")
	ctx.eq(_health(session, 3), 3, "最初目标只结算一次，不重复受伤")
	ctx.eq(_damage_count_for(session, 3), 1,
		"最初目标不得重复受伤（初始伤害已结算）")
	ctx.eq(Stage.records_for_seat(Stage.dispatched_records(session), 2).size(), 1,
		"已检查者不重新绕环（席位 2 只被分派一次）")
	ctx.check(Stage.records_of(session, "chain_conduction_closed").size() == 1,
		"整环检查完毕应关闭一次批次")
	ctx.eq(Stage.scheduler_frames(session).size(), 0, "批次结束后不得残留调度帧")
	ctx.end_test()


# ============================================================
# T56：真实 NEED_INPUT 中保存与独立恢复 + 篡改拒绝
# ============================================================

## 场景 A：初始救援 NEED_INPUT（初始者尚未死亡）。
func _build_initial_rescue_session(seed_value: int) -> RefCounted:
	var session: RefCounted = Stage.new_session(seed_value)
	if session == null or not session.ready or not session.started:
		return session
	for seat_id in [3, 2, 5, 4]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	session.store.player(3).health = 1
	if not Stage.establish_turn_anchor(session, 3):
		return session
	Fixture.deal_damage(session, 1, 3, 1, CardEnums.DamageAttribute.FIRE, &"test_fire")
	return session


## 场景 B：传导子救援 NEED_INPUT，且此刻最初目标已经死亡。
func _build_child_rescue_session(seed_value: int) -> RefCounted:
	var session: RefCounted = Stage.new_session(seed_value)
	if session == null or not session.ready or not session.started:
		return session
	for seat_id in [2, 3, 4, 5]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	session.store.player(2).health = 1
	session.store.player(3).health = 1
	if not Stage.establish_turn_anchor(session, 3):
		return session
	Fixture.deal_damage(session, 1, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire")
	_drive_to_child_rescue_after_origin_death(session)
	return session


## 推进到「最初目标已死亡之后的第一条传导子救援请求」。
func _drive_to_child_rescue_after_origin_death(session: RefCounted, limit: int = 300) -> bool:
	var guard := 0
	while guard < limit:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request != null:
			if str(request.context.get("reason", "")) != "rescue_dying":
				return false
			if not _alive(session, 2):
				return true
			var declined: RefCounted = F4A.answer(
				session, int(request.seat_id), {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
			)
			if not declined.accepted:
				return false
			continue
		var last: RefCounted = session.advance()
		if String(last.status) == "FINISHED" or String(last.status) == "ERROR":
			return false
	return false


func _test_t56_restore_initial_rescue(ctx: RefCounted) -> void:
	ctx.begin_test("T56-A：初始救援 NEED_INPUT 中导出并在新规则对象恢复，续跑与不中断对照一致")
	var session: RefCounted = _build_initial_rescue_session(7901)
	if not Fixture.require_ready(session, ctx, "T56 初始救援用例"):
		ctx.end_test()
		return
	ctx.eq(Stage.turn_anchor_of(session), 3, "回合锚点应为席位 3")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "初始伤害应把最初目标压入濒死并发布救援请求")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(str(request.context.get("reason", "")), "rescue_dying", "请求原因应为 rescue_dying")
	ctx.check(_alive(session, 3), "导出时最初目标仍在濒死中（尚未阵亡）")
	ctx.check(Stage.scheduler_frames(session).is_empty(), "初始救援阶段批次尚未启动，不得存在调度帧")

	var snapshot: Dictionary = session.export_rule_snapshot()
	ctx.check(not snapshot.is_empty(), "应能导出规则状态快照")
	ctx.check(snapshot.has("versions"), "快照应包含版本表")
	ctx.eq(int(snapshot["versions"].get("chain_scheduler_version", -1)), 1,
		"快照版本表应包含 chain_scheduler_version")
	var restored_outcome: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(restored_outcome.get("ok", false)),
		"初始救援中导出应可独立恢复：%s" % str(restored_outcome.get("problems", [])))
	if not bool(restored_outcome.get("ok", false)):
		ctx.end_test()
		return
	var restored: RefCounted = restored_outcome["session"]
	ctx.check(restored != session, "恢复必须建立新的规则对象，不得复用同一活对象")
	ctx.eq(Stage.turn_anchor_of(restored), 3, "恢复后应保留原回合锚点 3")
	var restored_request: RefCounted = restored.pending_request()
	ctx.check(restored_request != null, "恢复后应保留同一待答救援请求")
	if restored_request != null:
		ctx.eq(String(restored_request.request_id), String(request.request_id), "请求 ID 应一致")
		ctx.eq(str(restored_request.context.get("reason", "")), "rescue_dying", "请求语义应一致")

	var control: RefCounted = _build_initial_rescue_session(7901)
	ctx.check(Fixture.require_ready(control, ctx, "T56 初始救援对照"), "对照会话应可建立")
	_drive_declining_rescue(control)
	_drive_declining_rescue(restored)
	ctx.eq(str(Stage.authoritative_projection(restored)), str(Stage.authoritative_projection(control)),
		"恢复续跑后的权威状态与事件序列必须与不中断对照一致")
	ctx.eq(_damage_count_for(restored, 3), 1,
		"恢复后不得重复扣血：最初目标只应记录一次伤害")
	ctx.eq(_chain_starts(restored).size(), 1, "恢复后仍只启动一次传导")
	ctx.eq_int_array(_damage_targets(restored), [3, 2, 5, 4],
		"恢复后后续传导顺序应与对照一致：初始 3 → 2 → 5 → 4")
	ctx.end_test()


func _test_t56_restore_child_rescue_after_origin_death(ctx: RefCounted) -> void:
	ctx.begin_test("T56-B：传导子救援 NEED_INPUT（初始者已死亡）中导出并恢复，续跑与对照一致")
	var session: RefCounted = _build_child_rescue_session(7902)
	if not Fixture.require_ready(session, ctx, "T56 传导子救援用例"):
		ctx.end_test()
		return
	ctx.check(not _alive(session, 2), "导出时最初目标席位 2 应已真实阵亡")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "传导子伤害应把席位 3 压入濒死并发布救援请求")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(str(request.context.get("reason", "")), "rescue_dying", "请求原因应为救援请求")
	ctx.eq(int(request.seat_id), 3, "传导子救援应询问濒死的受传导者席位 3")
	var scheduler: RefCounted = Stage.scheduler_frame(session)
	ctx.check(scheduler != null, "批次调度帧应在等待活动子帧")
	if scheduler != null:
		ctx.eq(int(scheduler.local.get("active_child_seat_id", -1)), 3, "活动子帧席位应为 3")
		ctx.check(int(scheduler.local.get("current_child_frame_id", -1)) >= 0, "应记录活动子帧 ID")

	var snapshot: Dictionary = session.export_rule_snapshot()
	var restored_outcome: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(restored_outcome.get("ok", false)),
		"初始者已死亡的传导子救援快照必须可恢复（初始者已死亡是合法状态）：%s"
		% str(restored_outcome.get("problems", [])))
	if not bool(restored_outcome.get("ok", false)):
		ctx.end_test()
		return
	var restored: RefCounted = restored_outcome["session"]
	ctx.check(restored != session, "恢复必须建立新的规则对象")
	ctx.check(not _alive(restored, 2), "恢复后最初目标仍应保持阵亡")
	var restored_scheduler: RefCounted = Stage.scheduler_frame(restored)
	ctx.check(restored_scheduler != null, "恢复后应保留传导批次调度帧")
	if restored_scheduler != null:
		ctx.eq(int(restored_scheduler.local.get("origin_target_seat_id", -1)), 2,
			"恢复后应保留最初目标席位 2（即使其已阵亡）")
		ctx.eq(int(restored_scheduler.local.get("anchor_seat_id", -1)), 3, "恢复后应保留回合锚点 3")
		ctx.eq(int(restored_scheduler.local.get("chain_base_amount", -1)), 1, "恢复后应保留固定基数 1")
		ctx.eq(int(restored_scheduler.local.get("source_seat_id", -1)), 1, "恢复后应保留原来源 1")
		ctx.eq_int_array(_int_array(Array(restored_scheduler.local.get("seat_ring", []))), [3, 2, 1, 5, 4],
			"恢复后应保留完整检查环")
		ctx.eq_int_array(_int_array(Array(restored_scheduler.local.get("completed_seat_ids", []))), [],
			"恢复后真实完成序列应保持为空（不猜测补齐）")
		ctx.eq(int(restored_scheduler.local.get("active_child_seat_id", -1)), 3, "恢复后活动子帧席位应为 3")
		ctx.check(int(restored_scheduler.local.get("current_child_frame_id", -1)) >= 0,
			"恢复后活动子帧引用应重连")

	var control: RefCounted = _build_child_rescue_session(7902)
	ctx.check(Fixture.require_ready(control, ctx, "T56 传导子救援对照"), "对照会话应可建立")
	_drive_declining_rescue(control)
	_drive_declining_rescue(restored)
	ctx.eq(str(Stage.authoritative_projection(restored)), str(Stage.authoritative_projection(control)),
		"恢复续跑后的权威状态与事件序列必须与不中断对照一致")
	ctx.eq(_damage_count_for(restored, 2), 1,
		"恢复后最初目标不得重复扣血")
	ctx.eq(_damage_count_for(restored, 3), 1,
		"恢复后传导子目标不得重复扣血")
	ctx.eq(_reset_count(restored, 3), 1, "恢复后传导子目标应恰好重置一次")
	ctx.eq(Stage.records_for_seat(Stage.records_of(restored, "chain_conduction"), 2).size(), 1,
		"恢复后不得重复创建传导批次")
	ctx.end_test()


func _test_t56_snapshot_tamper_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("T56-C：传导调度上下文与旧 schema 篡改一律原子拒绝，且原会话不变、不返回半载入对象")
	var session: RefCounted = _build_child_rescue_session(7903)
	if not Fixture.require_ready(session, ctx, "T56 篡改拒绝用例"):
		ctx.end_test()
		return
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应停在传导子救援请求上")
	if request == null:
		ctx.end_test()
		return
	var snapshot: Dictionary = session.export_rule_snapshot()
	var baseline: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(baseline.get("ok", false)), "未篡改快照应可恢复")
	var baseline_session: RefCounted = baseline.get("session", null)
	if baseline_session != null:
		ctx.check(baseline_session != session, "恢复必须建立新的规则对象")
	var fingerprint_before: Dictionary = F4A.state_fingerprint(session)
	var request_id_before := String(request.request_id)

	var row: Dictionary = Stage.snapshot_scheduler_row(snapshot)
	ctx.check(not row.is_empty(), "快照中应存在 CHAIN_CONDUCTION 调度帧记录")
	if row.is_empty():
		ctx.end_test()
		return

	# 1) 缺 chain_scheduler_version（旧 schema）必须拒绝。
	var missing_version: Dictionary = snapshot.duplicate(true)
	missing_version["versions"].erase("chain_scheduler_version")
	var missing_outcome: Dictionary = F4A.restore_snapshot(missing_version)
	ctx.check(not bool(missing_outcome.get("ok", true)), "缺少 chain_scheduler_version 的旧快照必须被拒绝")
	ctx.check(missing_outcome.get("session", null) == null, "拒绝时不得返回半载入会话")

	# 2) 非法 chain_scheduler_version 必须拒绝。
	var bad_version: Dictionary = snapshot.duplicate(true)
	bad_version["versions"]["chain_scheduler_version"] = 999
	ctx.check(not bool(F4A.restore_snapshot(bad_version).get("ok", true)),
		"非法 chain_scheduler_version 必须被拒绝")

	# 3) 检查环与锚点重算环不等价必须拒绝。
	var bad_ring: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_ring)["local"]["seat_ring"] = [2, 3, 1, 5, 4]
	ctx.check(not bool(F4A.restore_snapshot(bad_ring).get("ok", true)),
		"检查环与锚点重算环不等价必须被拒绝")

	# 4) 检查游标越界必须拒绝。
	var bad_cursor: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_cursor)["local"]["check_cursor"] = 9
	ctx.check(not bool(F4A.restore_snapshot(bad_cursor).get("ok", true)),
		"检查游标越界必须被拒绝")

	# 5) 活动子帧引用不存在必须拒绝。
	var bad_child: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_child)["local"]["current_child_frame_id"] = 99999
	ctx.check(not bool(F4A.restore_snapshot(bad_child).get("ok", true)),
		"活动子帧 ID 不存在必须被拒绝")

	# 6) 活动子帧席位与其目标席位不符必须拒绝。
	var bad_active_seat: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_active_seat)["local"]["active_child_seat_id"] = 4
	ctx.check(not bool(F4A.restore_snapshot(bad_active_seat).get("ok", true)),
		"活动子帧席位与子帧目标席位不符必须被拒绝")

	# 7) 固定上下文（基数）与子帧不一致必须拒绝。
	var bad_base: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_base)["local"]["chain_base_amount"] = 7
	ctx.check(not bool(F4A.restore_snapshot(bad_base).get("ok", true)),
		"固定基数被篡改（与子帧不一致）必须被拒绝")

	# 8) 锚点与检查环不一致必须拒绝。
	var bad_anchor: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_anchor)["local"]["anchor_seat_id"] = 1
	ctx.check(not bool(F4A.restore_snapshot(bad_anchor).get("ok", true)),
		"锚点被篡改（与检查环不一致）必须被拒绝")

	# 9) 原伤害帧引用不存在必须拒绝。
	var bad_origin: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(bad_origin)["local"]["origin_frame_id"] = 99999
	ctx.check(not bool(F4A.restore_snapshot(bad_origin).get("ok", true)),
		"原伤害帧引用不存在必须被拒绝")

	# 10) 活动子帧归属其它批次必须拒绝（子帧 chain_origin_frame_id 与调度帧不一致）。
	var bad_owner: Dictionary = snapshot.duplicate(true)
	var owner_patched := false
	for child_row in Stage.snapshot_frame_rows(bad_owner, "DAMAGE"):
		var child_local: Dictionary = (child_row as Dictionary).get("local", {})
		if child_local.has("chain_origin_frame_id"):
			child_local["chain_origin_frame_id"] = 99999
			owner_patched = true
	ctx.check(owner_patched, "快照中应存在带批次归属的传导子伤害帧")
	ctx.check(not bool(F4A.restore_snapshot(bad_owner).get("ok", true)),
		"活动子帧归属其它批次必须被拒绝")

	# 全部拒绝之后：原会话必须保持不变且仍可正常继续。
	ctx.eq(str(F4A.state_fingerprint(session)), str(fingerprint_before),
		"全部拒绝之后原会话状态必须逐项不变")
	ctx.check(session.pending_request() != null, "拒绝加载不得影响原会话的待答请求")
	ctx.eq(String(session.pending_request().request_id), request_id_before,
		"原会话的待答请求 ID 应保持不变")
	var control: RefCounted = _build_child_rescue_session(7903)
	if Fixture.require_ready(control, ctx, "T56 篡改拒绝对照"):
		_drive_declining_rescue(control)
		_drive_declining_rescue(session)
		ctx.eq(str(Stage.authoritative_projection(session)), str(Stage.authoritative_projection(control)),
			"被拒绝的篡改不得破坏原会话：原会话续跑结果应与对照一致")
	ctx.end_test()


# ============================================================
# T57：初始／中途死亡 × 终局／非终局矩阵
# ============================================================

## 构造死亡场景并驱动到收敛（濒死救援一律放弃）。
## kind ∈ {"initial", "mid"}；terminal 表示该次死亡是否触发终局。
func _build_death_case(kind: String, terminal: bool, seed_value: int) -> RefCounted:
	var anchor := 3
	var source := 1
	var origin := 3
	var chained: Array = [3, 2, 5, 4]
	var health_targets := {3: 1}
	if kind == "initial":
		if terminal:
			# 最初目标 = 主公（席位 1，体力 1），死亡即终局；其余横置者不得受伤。
			anchor = 1
			source = 3
			origin = 1
			chained = [1, 5, 4, 3, 2]
			health_targets = {1: 1}
		else:
			# 最初目标 = 反贼席位 3（体力 1），阵亡后另一反贼仍存活 → 未终局。
			anchor = 3
			source = 1
			origin = 3
			chained = [3, 2, 5, 4]
			health_targets = {3: 1}
	else:
		if terminal:
			# 中途受传导者 = 主公（席位 1，体力 1），在环上第 3 个被检查 → 终局。
			anchor = 3
			source = 5
			origin = 2
			chained = [2, 3, 4, 1]
			health_targets = {1: 1}
		else:
			# 中途受传导者 = 反贼席位 3（体力 1，且为回合锚点）→ 未终局且必须保留锚点。
			anchor = 3
			source = 1
			origin = 2
			chained = [2, 3, 4, 5]
			health_targets = {3: 1}
	var session: RefCounted = Stage.new_session(seed_value)
	if session == null or not session.ready or not session.started:
		return session
	for seat_id in chained:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, source, false)
	for key in health_targets.keys():
		session.store.player(int(key)).health = int(health_targets[key])
	if not Stage.establish_turn_anchor(session, anchor):
		return session
	Fixture.deal_damage(session, source, origin, 1, CardEnums.DamageAttribute.FIRE, &"test_fire")
	_drive_declining_rescue(session)
	return session


func _test_t57_death_terminal_vs_nonterminal_matrix(ctx: RefCounted) -> void:
	ctx.begin_test("T57：初始／中途死亡 × 终局／非终局对照；终局仅一次 GAME_FINISHED 且无后续伤害／询问")
	# (a) 初始死亡 · 非终局：继续本批。
	var a: RefCounted = _build_death_case("initial", false, 7911)
	if Fixture.require_ready(a, ctx, "T57-a 初始非终局"):
		ctx.check(not _alive(a, 3), "初始目标应阵亡")
		ctx.eq(Fixture.event_count(a, EventJournalScript.EVENT_GAME_FINISHED), 0, "非终局不得记录 GAME_FINISHED")
		ctx.check(_chain_starts(a).size() == 1, "非终局应继续本批传导")
		ctx.eq_int_array(_damage_targets(a), [3, 2, 5, 4], "后续横置者仍应按本批顺序受伤")
		ctx.eq(int(_chain_start(a).get("chain_base_amount", -1)), 1, "基数不因初始者死亡而改变")
		ctx.eq(_health(a, 2), 3, "后续席位 2 应受伤")
		ctx.eq(_reset_count(a, 4), 1, "后续实际受伤者应重置")

	# (b) 初始死亡 · 终局：批次根本不启动，其余横置者不受伤。
	var b: RefCounted = _build_death_case("initial", true, 7912)
	if Fixture.require_ready(b, ctx, "T57-b 初始终局"):
		ctx.eq(Stage.turn_anchor_of(b), 1, "初始终局场景的回合锚点应为席位 1")
		ctx.check(not _alive(b, 1), "主公（最初目标）应阵亡")
		ctx.eq(_chain_starts(b).size(), 0, "初始伤害触发终局时不得启动传导批次")
		ctx.eq_int_array(_damage_targets(b), [1], "终局时只应有初始伤害，不得创建任何后续伤害")
		for seat_id in [2, 3, 4, 5]:
			ctx.eq(_health(b, int(seat_id)), 4, "终局时后续横置者 %d 不得受伤" % int(seat_id))
		for seat_id in [2, 4, 5]:
			ctx.check(_chained(b, int(seat_id)), "终局时后续横置者 %d 不得被重置" % int(seat_id))
		ctx.check(not _chained(b, 3), "来源席位 3 本就未横置（场景来源不横置）")
		ctx.eq(_reset_count(b, 2), 0, "终局时不得为后续横置者记录传导重置")
		ctx.eq(Fixture.event_count(b, EventJournalScript.EVENT_GAME_FINISHED), 1,
			"终局只应记录一次 GAME_FINISHED")
		ctx.eq(int(b.state.termination_state), 2, "终局技术收尾应达到 FINISHED")
		ctx.check(b.state.frames.is_empty(), "技术收尾后不得残留结算帧")
		ctx.check(b.pending_request() == null, "终局后不得残留待答请求")
		ctx.check(b.state.victory != null, "应产生终局结果")

	# (c) 中途死亡 · 非终局：完整结算后继续，锚点保持原席位。
	var c: RefCounted = _build_death_case("mid", false, 7913)
	if Fixture.require_ready(c, ctx, "T57-c 中途非终局"):
		ctx.check(not _alive(c, 3), "中途受传导者应阵亡")
		ctx.eq(Fixture.event_count(c, EventJournalScript.EVENT_GAME_FINISHED), 0, "非终局不得记录 GAME_FINISHED")
		ctx.eq(int(Stage.closed_record(c).get("anchor_seat_id", -1)), 3, "本批关闭事件仍保留阵亡者原锚点3")
		ctx.eq(Stage.turn_anchor_of(c), 2, "本批完全关闭后才进入角色2回合")
		ctx.eq_int_array(_damage_targets(c), [2, 3, 5, 4], "中途阵亡后后续席位仍应受伤")
		ctx.eq(int(_chain_start(c).get("anchor_seat_id", -1)), 3, "启动事件应保留原锚点 3")

	# (d) 中途死亡 · 终局：立即停止，后续横置者不受伤、不再创建救援。
	var d: RefCounted = _build_death_case("mid", true, 7914)
	if Fixture.require_ready(d, ctx, "T57-d 中途终局"):
		ctx.check(not _alive(d, 1), "主公（中途受传导者）应阵亡")
		ctx.check(d.state.victory != null, "应产生终局结果")
		ctx.eq(_chain_starts(d).size(), 1, "中途终局前应已启动一次传导")
		ctx.eq_int_array(_damage_targets(d), [2, 3, 1], "伤害应到触发终局的席位 1 为止")
		ctx.eq(_health(d, 5), 4, "终局后尚未检查的席位 5 不得受伤")
		ctx.eq(_health(d, 4), 4, "终局后尚未检查的席位 4 不得受伤")
		ctx.check(_chained(d, 4), "终局后尚未检查的席位 4 不得被重置")
		ctx.eq(_reset_count(d, 5), 0, "终局后不得为未到达席位记录重置")
		ctx.eq(_reset_count(d, 4), 0, "终局后不得为未到达席位记录重置")
		ctx.check(not _checked_seats(d).has(5) and not _checked_seats(d).has(4),
			"终局后不得再检查席位 5／4（不再创建后续伤害或救援）")
		ctx.eq(Fixture.event_count(d, EventJournalScript.EVENT_GAME_FINISHED), 1,
			"每次终局只应有一个完成事件")
		ctx.eq(int(d.state.termination_state), 2, "终局技术收尾应达到 FINISHED")
		ctx.check(d.state.frames.is_empty(), "技术收尾后不得残留等待中的传导子帧")
		var damage_before: int = Fixture.event_count(d, EventJournalScript.EVENT_DAMAGE_APPLIED)
		var advance: RefCounted = d.advance()
		ctx.eq(String(advance.status), "FINISHED", "终局后继续推进应直接返回 FINISHED")
		ctx.eq(Fixture.event_count(d, EventJournalScript.EVENT_DAMAGE_APPLIED), damage_before,
			"终局后不得创建后续伤害")
		ctx.eq(Fixture.event_count(d, EventJournalScript.EVENT_GAME_FINISHED), 1,
			"继续推进不得重复终局记录")
		ctx.check(d.pending_request() == null, "终局后不得再创建后续救援请求")
	ctx.end_test()


# ============================================================
# Q03：真实进度 vs 计划检查环（旧 LIFO 语义已按新规则重写）
# ============================================================

func _test_q03_real_progress_not_plan(ctx: RefCounted) -> void:
	ctx.begin_test("Q03：启动事件只记录计划检查环，调度器只记录真实进度（不再有预填完成集合）")
	var session: RefCounted = Stage.new_session(7915)
	if not Fixture.require_ready(session, ctx, "传导调度语义用例"):
		ctx.end_test()
		return
	for seat_id in [2, 3, 4, 5]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	if not _anchor(session, 3, ctx, "传导调度语义用例"):
		ctx.end_test()
		return
	# 只压入初始伤害帧，不用 advance 一次跑完，以便观察启动瞬间与逐席推进的真实状态。
	session.kernel.start_damage(1, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire")
	ctx.check(Stage.advance_until_action(session, "chain_conduction"),
		"应能在批次启动事件被记录后立即停住（阶段夹具单步）")

	var start: Dictionary = _chain_start(session)
	ctx.check(not start.is_empty(), "应记录一次 chain_conduction")
	ctx.eq_int_array(_int_array(Array(start.get("planned_seat_ids", []))), [3, 2, 1, 5, 4],
		"启动事件只记录计划检查环（完整环，含起点本人）")
	ctx.check(not start.has("completed_seat_ids"), "启动事件不得预报任何已完成序列")
	ctx.check(not start.has("chain_processed"), "旧 chain_processed 预填字段不得再存在")
	ctx.check(not start.has("chained_targets"), "旧 chained_targets 字段不得再存在")

	var scheduler: RefCounted = Stage.scheduler_frame(session)
	ctx.check(scheduler != null, "启动瞬间批次调度帧应在栈内且尚未结束")
	if scheduler != null:
		var local: Dictionary = scheduler.local
		ctx.eq(int(local.get("check_cursor", -1)), 0, "启动时检查游标应为 0（尚未检查任何席位）")
		ctx.eq_int_array(_int_array(Array(local.get("completed_seat_ids", []))), [],
			"启动时真实完成序列应为空（不预填）")
		ctx.eq_int_array(_int_array(Array(local.get("checked_seat_ids", []))), [],
			"启动时真实已检查序列应为空（不预填）")
		ctx.eq_int_array(_int_array(Array(local.get("skipped_seat_ids", []))), [],
			"启动时真实跳过序列应为空（不预填）")
		ctx.eq(int(local.get("current_child_frame_id", -1)), -1, "启动时不得已有活动子帧")
		ctx.eq(int(local.get("active_child_seat_id", -1)), -1, "启动时不得已有活动子帧席位")
		ctx.eq_int_array(_int_array(Array(local.get("seat_ring", []))), [3, 2, 1, 5, 4],
			"调度帧应保存完整逆时针检查环")
		ctx.eq_int_array(_int_array(Array(local.get("planned_seat_ids", []))), [3, 2, 1, 5, 4],
			"计划序列与检查环分别建模但同为完整环")
		ctx.eq(int(local.get("anchor_seat_id", -1)), 3, "调度帧应保存回合锚点 3")
		ctx.eq(int(local.get("origin_target_seat_id", -1)), 2, "调度帧应保存最初目标席位 2")
		ctx.eq(int(local.get("source_seat_id", -1)), 1, "调度帧应保存原来源席位 1")
		ctx.eq(int(local.get("chain_base_amount", -1)), 1, "调度帧应保存固定基数 1")
		ctx.eq(int(local.get("attribute", -1)), int(CardEnums.DamageAttribute.FIRE), "调度帧应保存属性")
		ctx.check(int(local.get("origin_frame_id", -1)) >= 0, "调度帧应保存原伤害帧 ID")

	# 真实推进到整环结束。
	session.advance()
	ctx.eq_int_array(_dispatched_seats(session), [3, 5, 4],
		"真实分派顺序应为环顺序 [3,5,4]（非一次压栈后 LIFO 反序）")
	ctx.eq_int_array(_completed_seats(session), [3, 5, 4], "真实完成序列应与分派顺序一致")
	ctx.eq_int_array(_checked_seats(session), [3, 2, 1, 5, 4], "真实检查序列应为完整环")
	ctx.eq(str(_checked_results(session)),
		str(["damaged", "skip_origin_target", "skip_not_chained", "damaged", "damaged"]),
		"逐席结果按真实到达顺序记录")
	ctx.eq_int_array(_damage_targets(session), [2, 3, 5, 4],
		"权威伤害事件顺序应为 初始 2 → 3 → 5 → 4")
	var closed: Dictionary = Stage.closed_record(session)
	ctx.check(not closed.is_empty(), "整环结束后应记录关闭事件")
	if not closed.is_empty():
		ctx.eq_int_array(_int_array(Array(closed.get("checked_seat_ids", []))), [3, 2, 1, 5, 4],
			"关闭事件的已检查序列应为真实进度")
		ctx.eq_int_array(_int_array(Array(closed.get("completed_seat_ids", []))), [3, 5, 4],
			"关闭事件的完成序列应为真实受伤席位")
		ctx.eq_int_array(_int_array(Array(closed.get("skipped_seat_ids", []))), [2, 1],
			"关闭事件的跳过序列应为 [2,1]")
	ctx.eq(Stage.scheduler_frames(session).size(), 0, "批次结束后调度帧应已出栈")
	# 启动事件保持不可变：不因真实完成而被回溯改写。
	ctx.eq_int_array(_int_array(Array(_chain_start(session).get("planned_seat_ids", []))),
		[3, 2, 1, 5, 4], "启动事件在批次结束后仍只记录计划检查环")
	ctx.check(not _chain_start(session).has("completed_seat_ids"),
		"启动事件不得被回溯改写为完成序列")
	ctx.end_test()


# ============================================================
# T58：AUD-F4A-Q04／Q05 最小快照校验反例的正式化
# （HANDOVER-F4-A-CHAIN-FIX-001；B v1.3.3 15.3 最小恢复与兼容）
# ============================================================

## 原子拒绝的完整逐项断言（每种非法快照都必须各自满足，不是全部操作结束后只查一次）：
## ok=false、session=null、可定位原因、原会话完整指纹逐项不变、原待答请求仍可继续。
## 「仍可继续」在「原会话当前状态」的独立恢复副本上真实答复同一救援请求来证明，
## 避免为了断言而改动原会话本身。
func _assert_atomic_rejection(
	ctx: RefCounted, label: String, session: RefCounted, tampered: Dictionary,
	fingerprint_before: Dictionary, request_id_before: String, token_before: String
) -> void:
	var outcome: Dictionary = F4A.restore_snapshot(tampered)
	ctx.check(not bool(outcome.get("ok", true)), "%s：非法快照必须被拒绝（ok=false）" % label)
	ctx.check(outcome.get("session", null) == null, "%s：拒绝时必须 session=null（不得半载入）" % label)
	var problems: Array = Array(outcome.get("problems", []))
	ctx.check(not problems.is_empty(), "%s：拒绝必须给出可定位原因" % label)
	ctx.eq(str(F4A.state_fingerprint(session)), str(fingerprint_before),
		"%s：拒绝之后原会话完整指纹必须逐项不变" % label)
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "%s：拒绝不得影响原会话的待答请求" % label)
	if request == null:
		return
	ctx.eq(String(request.request_id), request_id_before, "%s：原待答请求 ID 应保持不变" % label)
	ctx.eq(String(request.token), token_before, "%s：原待答请求令牌应保持不变" % label)
	var probe_outcome: Dictionary = F4A.restore_snapshot(session.export_rule_snapshot())
	ctx.check(bool(probe_outcome.get("ok", false)),
		"%s：原会话状态仍应可独立恢复（待答请求可继续）：%s"
		% [label, str(probe_outcome.get("problems", []))])
	if not bool(probe_outcome.get("ok", false)):
		return
	var probe: RefCounted = probe_outcome["session"]
	var probe_request: RefCounted = probe.pending_request()
	ctx.check(probe_request != null, "%s：独立恢复副本仍应保留待答请求" % label)
	if probe_request == null:
		return
	ctx.eq(str(probe_request.context.get("reason", "")), "rescue_dying",
		"%s：原待答请求语义应保持不变" % label)
	var answered: RefCounted = F4A.answer(
		probe, int(probe_request.seat_id), {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
	)
	ctx.check(answered.accepted, "%s：原待答救援请求仍应可被继续答复" % label)


## 拒绝原因可定位性断言（AUD-F4A-Q06）：独立重放同一非法快照，要求 `problems` 文本命中
## 期望的缺陷描述片段之一（多种实现落点均可，但不得只给空泛的「加载失败」）。
func _assert_rejection_reason(
	ctx: RefCounted, label: String, tampered: Dictionary, fragments: Array
) -> void:
	var outcome: Dictionary = F4A.restore_snapshot(tampered)
	var text := ""
	for item in Array(outcome.get("problems", [])):
		text += str(item) + "\n"
	var located := false
	for fragment in fragments:
		if text.contains(str(fragment)):
			located = true
			break
	ctx.check(located, "%s：拒绝原因应可定位到固定上下文冲突（期望片段 %s，实际：%s）"
		% [label, str(fragments), text.strip_edges()])


## 快照中某帧 ID 对应的 DAMAGE 记录（返回记录本身，供修改 parent_frame_id 等通用字段）。
func _snapshot_damage_row(snapshot: Dictionary, frame_id: int) -> Dictionary:
	for row in Stage.snapshot_frame_rows(snapshot, "DAMAGE"):
		if int((row as Dictionary).get("frame_id", -1)) == frame_id:
			return row as Dictionary
	return {}


## 快照中的初始伤害帧记录（非传导子帧；初始救援阶段尚无调度帧）。
func _snapshot_initial_damage_row(snapshot: Dictionary) -> Dictionary:
	for row in Stage.snapshot_frame_rows(snapshot, "DAMAGE"):
		var row_local: Dictionary = (row as Dictionary).get("local", {})
		if not row_local.has("chain_origin_frame_id"):
			return row as Dictionary
	return {}


## 场景：第一个传导子救援（席位 3）之后的第二个传导子救援（席位 5）。
## 用于证明「合法的非零游标＋真实已检查前缀」仍可恢复，与范围内错位区分开。
func _build_second_child_rescue_session(seed_value: int) -> RefCounted:
	var session: RefCounted = Stage.new_session(seed_value)
	if session == null or not session.ready or not session.started:
		return session
	for seat_id in [2, 3, 4, 5]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	session.store.player(2).health = 1
	session.store.player(3).health = 1
	session.store.player(5).health = 1
	if not Stage.establish_turn_anchor(session, 3):
		return session
	Fixture.deal_damage(session, 1, 2, 1, CardEnums.DamageAttribute.FIRE, &"test_fire")
	var guard := 0
	while guard < 400:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request != null:
			if str(request.context.get("reason", "")) != "rescue_dying":
				return session
			# 席位 3 已真实阵亡之后出现的救援请求即下一个传导子目标（席位 5）的救援。
			if not _alive(session, 3):
				return session
			var declined: RefCounted = F4A.answer(
				session, int(request.seat_id), {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
			)
			if not declined.accepted:
				return session
			continue
		var last: RefCounted = session.advance()
		if String(last.status) == "FINISHED" or String(last.status) == "ERROR":
			return session
	return session


## 场景：普通（非属性）伤害触发濒死救援 → 合法 `chain_qualified=false` 的初始伤害快照。
func _build_normal_damage_rescue_session(seed_value: int) -> RefCounted:
	var session: RefCounted = Stage.new_session(seed_value)
	if session == null or not session.ready or not session.started:
		return session
	for seat_id in [3, 2, 5, 4]:
		Fixture.set_chained(session, int(seat_id), true)
	Fixture.set_chained(session, 1, false)
	session.store.player(3).health = 1
	if not Stage.establish_turn_anchor(session, 3):
		return session
	Fixture.deal_damage(session, 1, 3, 1, CardEnums.DamageAttribute.NORMAL, &"test_normal")
	return session


## 场景：寒冰剑完全防止路径。停在武器替代效果询问（造成伤害时、资格尚未捕获的步骤）。
func _build_prevention_weapon_choice_session(seed_value: int) -> RefCounted:
	var session: RefCounted = Stage.new_session(seed_value)
	if session == null or not session.ready or not session.started:
		return session
	if not Fixture.place_equipment(session, 1, Fixture.C_EQ_HANBING):
		return session
	Fixture.give(session, 2, [Fixture.C_SHA_BLACK, Fixture.C_SHAN_HEART])
	Fixture.set_chained(session, 2, true)
	Fixture.set_chained(session, 4, true)
	if not Stage.establish_turn_anchor(session, 1):
		return session
	var fire_slash_ids: Array = Fixture.card_ids_of(&"huosha")
	var fire_slash_id := int(fire_slash_ids[0]) if not fire_slash_ids.is_empty() else -1
	Fixture.deal_damage(session, 1, 2, 2, CardEnums.DamageAttribute.FIRE, &"slash", fire_slash_id)
	return session


## T58-A：AUD-F4A-Q04——子救援快照的游标／真实进度／父子归属联合校验与原子拒绝。
func _test_t58_q04_child_snapshot_joint_validation(ctx: RefCounted) -> void:
	ctx.begin_test("T58-A：Q04 子救援快照的范围内错位游标、归属键删除、现存错误父引用必须原子拒绝")
	var session: RefCounted = _build_child_rescue_session(7903)
	if not Fixture.require_ready(session, ctx, "T58-A 子救援用例"):
		ctx.end_test()
		return
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应停在传导子救援请求上")
	if request == null:
		ctx.end_test()
		return
	var snapshot: Dictionary = session.export_rule_snapshot()
	var request_id_before := String(request.request_id)
	var token_before := String(request.token)

	# 有效对照：新对象独立恢复，续跑伤害序列 [2,3,5,4]，完成结果 captured=true／实际 1。
	var baseline: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(baseline.get("ok", false)),
		"未篡改的子救援快照必须可恢复：%s" % str(baseline.get("problems", [])))
	if bool(baseline.get("ok", false)):
		var restored: RefCounted = baseline["session"]
		ctx.check(restored != session, "恢复必须建立新的规则对象，不得复用同一活对象")
		_drive_declining_rescue(restored)
		ctx.eq_int_array(_damage_targets(restored), [2, 3, 5, 4],
			"有效子救援快照恢复后续跑伤害序列应为 [2,3,5,4]")
		var completions: Array = Stage.records_of(restored, "chain_child_completed")
		ctx.eq(completions.size(), 3, "有效恢复后应有 3 条传导子完成记录（席位 3、5、4）")
		for record in completions:
			ctx.eq(bool((record as Dictionary).get("result_captured", false)), true,
				"有效恢复后的完成结果必须由子帧真实交接（result_captured=true）")
			ctx.eq(int((record as Dictionary).get("applied_amount", -1)), 1,
				"有效恢复后的实际伤害应为 1（不得退化为 -1）")
		ctx.eq(_chain_starts(restored).size(), 1, "有效恢复后仍只启动一次传导")
		# 快照必须与活会话解耦：恢复副本续跑不得反过来改写原会话的调度进度。
		var original_row: Dictionary = Stage.snapshot_scheduler_row(session.export_rule_snapshot())
		var original_local: Dictionary = original_row.get("local", {})
		ctx.eq_int_array(_int_array(Array(original_local.get("checked_seat_ids", []))), [],
			"恢复副本续跑后原会话的已检查进度必须仍为空（快照与活会话不得共享可变数组）")
		ctx.eq(int(original_local.get("check_cursor", -1)), 0,
			"恢复副本续跑后原会话的检查游标必须仍为 0（独立恢复不得反向污染原会话）")
	ctx.check(session.pending_request() != null, "有效对照不得影响原会话的待答请求")
	var fingerprint_before: Dictionary = F4A.state_fingerprint(session)

	var row: Dictionary = Stage.snapshot_scheduler_row(snapshot)
	ctx.check(not row.is_empty(), "快照中应存在 CHAIN_CONDUCTION 调度帧记录")
	if row.is_empty():
		ctx.end_test()
		return
	var row_local: Dictionary = row.get("local", {})
	var child_id := int(row_local.get("current_child_frame_id", -1))
	var origin_frame_id := int(row_local.get("origin_frame_id", -1))
	ctx.check(child_id >= 0, "调度帧应记录活动子帧 ID")
	ctx.check(origin_frame_id >= 0, "调度帧应记录批次原伤害帧 ID")

	# Q04-A：游标仍在合法范围内的错位（0 → 4）必须拒绝，不能接受后漏掉席位 5、4。
	var in_range: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(in_range)["local"]["check_cursor"] = 4
	_assert_atomic_rejection(ctx, "Q04-A 范围内错位游标 0→4", session, in_range,
		fingerprint_before, request_id_before, token_before)

	# Q04-A'：相邻范围内错位（0 → 1，真实已检查前缀仍为空）同样必须拒绝。
	var adjacent: Dictionary = snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(adjacent)["local"]["check_cursor"] = 1
	_assert_atomic_rejection(ctx, "Q04-A 相邻范围内错位游标 0→1（无已提交进度）", session, adjacent,
		fingerprint_before, request_id_before, token_before)

	# Q04-B：删除活动子帧的必需批次归属键必须拒绝（不得「有键才检查」而跳过）。
	var missing_owner: Dictionary = snapshot.duplicate(true)
	var missing_owner_local: Dictionary = _snapshot_damage_row(missing_owner, child_id).get("local", {})
	ctx.check(missing_owner_local.has("chain_origin_frame_id"),
		"快照中活动子帧应记录批次归属 chain_origin_frame_id")
	missing_owner_local.erase("chain_origin_frame_id")
	_assert_atomic_rejection(ctx, "Q04-B 删除活动子帧批次归属键", session, missing_owner,
		fingerprint_before, request_id_before, token_before)

	# Q04-B'：归属值指向其它批次必须拒绝。
	var wrong_owner: Dictionary = snapshot.duplicate(true)
	var wrong_owner_local: Dictionary = _snapshot_damage_row(wrong_owner, child_id).get("local", {})
	wrong_owner_local["chain_origin_frame_id"] = 99999
	_assert_atomic_rejection(ctx, "Q04-B 归属指向其它批次", session, wrong_owner,
		fingerprint_before, request_id_before, token_before)

	# Q04-B''：归属字段类型非法（字符串）必须拒绝，不得按整数强转后接受。
	var bad_owner_type: Dictionary = snapshot.duplicate(true)
	var bad_owner_type_local: Dictionary = _snapshot_damage_row(bad_owner_type, child_id).get("local", {})
	bad_owner_type_local["chain_origin_frame_id"] = "99999"
	_assert_atomic_rejection(ctx, "Q04-B 归属字段类型非法", session, bad_owner_type,
		fingerprint_before, request_id_before, token_before)

	# Q04-C：把子帧父帧改成现存但错误的原伤害帧必须拒绝（引用对象存在不等于归属正确）。
	var wrong_parent: Dictionary = snapshot.duplicate(true)
	var wrong_parent_row: Dictionary = _snapshot_damage_row(wrong_parent, child_id)
	wrong_parent_row["parent_frame_id"] = origin_frame_id
	_assert_atomic_rejection(ctx, "Q04-C 子帧父帧指向现存的原伤害帧", session, wrong_parent,
		fingerprint_before, request_id_before, token_before)

	# Q04-C'：子帧父帧指向不存在的帧同样必须拒绝。
	var missing_parent: Dictionary = snapshot.duplicate(true)
	var missing_parent_row: Dictionary = _snapshot_damage_row(missing_parent, child_id)
	missing_parent_row["parent_frame_id"] = 99999
	_assert_atomic_rejection(ctx, "Q04-C 子帧父帧不存在", session, missing_parent,
		fingerprint_before, request_id_before, token_before)

	# 相邻合法进度的区分：真实推进到第二个传导子救援（合法游标 3）仍必须可恢复；
	# 同一快照把游标改为仍在范围内的 4 必须拒绝（范围合法 ≠ 与真实进度一致）。
	var second: RefCounted = _build_second_child_rescue_session(7904)
	if Fixture.require_ready(second, ctx, "T58-A 第二个传导子救援对照"):
		var second_request: RefCounted = second.pending_request()
		ctx.check(second_request != null, "第二个传导子救援会话应停在待答救援请求上")
		var second_snapshot: Dictionary = second.export_rule_snapshot()
		var second_local: Dictionary = Stage.snapshot_scheduler_row(second_snapshot).get("local", {})
		ctx.eq(int(second_local.get("check_cursor", -1)), 3,
			"第二个传导子救援时刻的真实检查游标应为 3")
		ctx.eq_int_array(_int_array(Array(second_local.get("checked_seat_ids", []))), [3, 2, 1],
			"非零游标的真实已检查前缀应为 [3,2,1]")
		ctx.eq(int(second_local.get("active_child_seat_id", -1)), 5,
			"第二个传导子救援的活动子帧席位应为 5")
		var second_valid: Dictionary = F4A.restore_snapshot(second_snapshot)
		ctx.check(bool(second_valid.get("ok", false)),
			"合法非零游标（3）的子救援快照必须可恢复：%s" % str(second_valid.get("problems", [])))
		if bool(second_valid.get("ok", false)):
			var second_restored: RefCounted = second_valid["session"]
			ctx.check(second_restored != second, "第二个子救援恢复必须建立新的规则对象")
			_drive_declining_rescue(second_restored)
			ctx.eq_int_array(_damage_targets(second_restored), [2, 3, 5, 4],
				"合法非零游标恢复后续跑仍应完成整环伤害序列 [2,3,5,4]")
		if second_request != null:
			var second_fingerprint: Dictionary = F4A.state_fingerprint(second)
			var second_tampered: Dictionary = second_snapshot.duplicate(true)
			Stage.snapshot_scheduler_row(second_tampered)["local"]["check_cursor"] = 4
			_assert_atomic_rejection(ctx, "Q04-A 非零合法游标 3→4 错位", second, second_tampered,
				second_fingerprint, String(second_request.request_id), String(second_request.token))
	ctx.end_test()


## T58-B：AUD-F4A-Q05——初始救援快照已捕获资格与固定上下文的校验与原子拒绝。
func _test_t58_q05_initial_qualification_validation(ctx: RefCounted) -> void:
	ctx.begin_test("T58-B：Q05 初始救援快照的资格字段删除／类型错误／上下文不一致必须原子拒绝")
	var session: RefCounted = _build_initial_rescue_session(7901)
	if not Fixture.require_ready(session, ctx, "T58-B 初始救援用例"):
		ctx.end_test()
		return
	ctx.eq(Stage.turn_anchor_of(session), 3, "回合锚点应为席位 3")
	ctx.check(Stage.scheduler_frames(session).is_empty(),
		"初始救援阶段批次尚未启动，不得存在调度帧（Q05 不能被调度帧校验掩盖）")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "初始伤害应发布濒死救援请求")
	if request == null:
		ctx.end_test()
		return
	var snapshot: Dictionary = session.export_rule_snapshot()
	var request_id_before := String(request.request_id)
	var token_before := String(request.token)

	# 有效对照：初始救援快照恢复后续跑伤害序列 [3,2,5,4]，与不中断对照逐项一致。
	var control: RefCounted = _build_initial_rescue_session(7901)
	var baseline: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(baseline.get("ok", false)),
		"有效初始救援快照必须可恢复：%s" % str(baseline.get("problems", [])))
	if bool(baseline.get("ok", false)):
		var restored: RefCounted = baseline["session"]
		ctx.check(restored != session, "恢复必须建立新的规则对象")
		if Fixture.require_ready(control, ctx, "T58-B 初始救援对照"):
			_drive_declining_rescue(control)
			_drive_declining_rescue(restored)
			ctx.eq_int_array(_damage_targets(restored), [3, 2, 5, 4],
				"有效初始救援快照恢复后续跑伤害序列应为 [3,2,5,4]")
			ctx.eq(str(Stage.authoritative_projection(restored)),
				str(Stage.authoritative_projection(control)),
				"恢复续跑与不中断对照的权威状态／事件序列必须一致")
			ctx.eq(_chain_starts(restored).size(), 1, "恢复后仍应只启动一次传导")
	ctx.check(session.pending_request() != null, "有效对照不得影响原会话的待答请求")
	var fingerprint_before: Dictionary = F4A.state_fingerprint(session)

	var initial_row: Dictionary = _snapshot_initial_damage_row(snapshot)
	ctx.check(not initial_row.is_empty(), "快照中应存在初始伤害帧记录")
	if initial_row.is_empty():
		ctx.end_test()
		return
	var initial_local: Dictionary = initial_row.get("local", {})
	ctx.eq(bool(initial_local.get("chain_qualified", false)), true,
		"有效初始救援快照的已捕获资格应为 true")
	ctx.eq(int(initial_row.get("step_cursor", -1)), 7,
		"初始伤害帧应处于实际扣血之后的传导阶段步骤（7）")
	for required_key in ["chain_origin_target_seat_id", "chain_source_seat_id", "chain_attribute",
			"chain_card_id", "chain_base_amount", "applied_amount"]:
		ctx.check(initial_local.has(required_key),
			"有效初始救援快照应保存条件必需上下文 %s" % required_key)

	# Q05-1：删除已捕获资格必须拒绝，不能默认成 false 而把传导改成 [3]。
	var missing_qualified: Dictionary = snapshot.duplicate(true)
	var missing_qualified_local: Dictionary = _snapshot_initial_damage_row(missing_qualified).get("local", {})
	missing_qualified_local.erase("chain_qualified")
	_assert_atomic_rejection(ctx, "Q05 删除初始伤害帧 chain_qualified", session, missing_qualified,
		fingerprint_before, request_id_before, token_before)

	# Q05-2：资格字段类型非法（字符串）必须拒绝。
	var wrong_type: Dictionary = snapshot.duplicate(true)
	var wrong_type_local: Dictionary = _snapshot_initial_damage_row(wrong_type).get("local", {})
	wrong_type_local["chain_qualified"] = "true"
	_assert_atomic_rejection(ctx, "Q05 资格字段类型非法", session, wrong_type,
		fingerprint_before, request_id_before, token_before)

	# Q05-3：固定基数与已提交实际伤害不一致必须拒绝。
	var base_mismatch: Dictionary = snapshot.duplicate(true)
	var base_mismatch_local: Dictionary = _snapshot_initial_damage_row(base_mismatch).get("local", {})
	base_mismatch_local["chain_base_amount"] = 7
	_assert_atomic_rejection(ctx, "Q05 固定基数与已提交伤害不一致", session, base_mismatch,
		fingerprint_before, request_id_before, token_before)

	# Q05-4：删除条件必需的原目标席位必须拒绝（不能只校验存在的键）。
	var missing_target: Dictionary = snapshot.duplicate(true)
	var missing_target_local: Dictionary = _snapshot_initial_damage_row(missing_target).get("local", {})
	missing_target_local.erase("chain_origin_target_seat_id")
	_assert_atomic_rejection(ctx, "Q05 删除原目标席位", session, missing_target,
		fingerprint_before, request_id_before, token_before)

	# Q05-5：来源席位与已提交伤害上下文不一致必须拒绝。
	var source_mismatch: Dictionary = snapshot.duplicate(true)
	var source_mismatch_local: Dictionary = _snapshot_initial_damage_row(source_mismatch).get("local", {})
	source_mismatch_local["chain_source_seat_id"] = 5
	_assert_atomic_rejection(ctx, "Q05 原来源席位与本批不一致", session, source_mismatch,
		fingerprint_before, request_id_before, token_before)

	# Q05-6：资格成立但属性被改成非传导属性必须拒绝。
	var attribute_mismatch: Dictionary = snapshot.duplicate(true)
	var attribute_mismatch_local: Dictionary = _snapshot_initial_damage_row(attribute_mismatch).get("local", {})
	attribute_mismatch_local["chain_attribute"] = int(CardEnums.DamageAttribute.NORMAL)
	_assert_atomic_rejection(ctx, "Q05 资格成立但属性非火雷", session, attribute_mismatch,
		fingerprint_before, request_id_before, token_before)

	# 合法资格 false（普通非属性伤害）必须可恢复：不得强制要求固定上下文，不得误拒。
	var normal: RefCounted = _build_normal_damage_rescue_session(7905)
	if Fixture.require_ready(normal, ctx, "T58-B 合法资格 false 对照"):
		var normal_snapshot: Dictionary = normal.export_rule_snapshot()
		var normal_row: Dictionary = _snapshot_initial_damage_row(normal_snapshot)
		ctx.eq(bool((normal_row.get("local", {}) as Dictionary).get("chain_qualified", true)), false,
			"普通（非属性）伤害的已捕获资格应为 false（合法语义）")
		var normal_outcome: Dictionary = F4A.restore_snapshot(normal_snapshot)
		ctx.check(bool(normal_outcome.get("ok", false)),
			"合法资格 false 的初始伤害快照必须可恢复，不得误拒：%s"
			% str(normal_outcome.get("problems", [])))
		if bool(normal_outcome.get("ok", false)):
			var normal_restored: RefCounted = normal_outcome["session"]
			ctx.check(normal_restored != normal, "合法 false 恢复必须建立新的规则对象")
			var normal_control: RefCounted = _build_normal_damage_rescue_session(7905)
			if Fixture.require_ready(normal_control, ctx, "T58-B 合法 false 续跑对照"):
				_drive_declining_rescue(normal_control)
				_drive_declining_rescue(normal_restored)
				ctx.eq(_chain_starts(normal_restored).size(), 0,
					"普通伤害恢复后仍不得启动传导")
				ctx.eq_int_array(_damage_targets(normal_restored), [3],
					"普通伤害恢复后续跑不得产生任何传导伤害")
				ctx.eq(str(Stage.authoritative_projection(normal_restored)),
					str(Stage.authoritative_projection(normal_control)),
					"合法 false 恢复续跑应与不中断对照一致")

	# 完全防止路径：资格尚未捕获阶段（武器替代询问）的快照必须可恢复，不得被误拒；
	# 恢复后继续选择完全防止，仍不启动传导、不扣血、不重置。
	var prevention: RefCounted = _build_prevention_weapon_choice_session(7906)
	if Fixture.require_ready(prevention, ctx, "T58-B 完全防止对照"):
		var prevention_request: RefCounted = prevention.pending_request()
		ctx.check(prevention_request != null, "寒冰剑应在造成伤害时提出替代效果询问")
		var prevention_outcome: Dictionary = F4A.restore_snapshot(prevention.export_rule_snapshot())
		ctx.check(bool(prevention_outcome.get("ok", false)),
			"完全防止路径（资格尚未捕获）的快照必须可恢复：%s"
			% str(prevention_outcome.get("problems", [])))
		if bool(prevention_outcome.get("ok", false)):
			var prevention_restored: RefCounted = prevention_outcome["session"]
			var restored_request: RefCounted = prevention_restored.pending_request()
			ctx.check(restored_request != null, "恢复后应保留武器替代效果请求")
			if restored_request != null and prevention_request != null:
				ctx.eq(String(restored_request.request_id), String(prevention_request.request_id),
					"完全防止路径恢复后的请求 ID 应一致")
				ctx.check(F4A.choose_option(
					prevention_restored, 1, "hanbingjian_discard_two").accepted,
					"恢复后选择寒冰剑替代效果应被接受")
			_choose_hanbingjian_hand_cards(prevention_restored, ctx)
			ctx.eq(_chain_starts(prevention_restored).size(), 0,
				"完全防止恢复后仍不得启动传导（B 15.3）")
			ctx.eq(_health(prevention_restored, 2), 4, "完全防止恢复后不得扣减体力")
			ctx.eq(_prevented_count(prevention_restored, 2, "damage_prevented_discard_two"), 1,
				"完全防止恢复后应记录寒冰剑的防止原因")
			ctx.check(_chained(prevention_restored, 2), "完全防止恢复后仍应保持横置（不重置）")

	# 初始者已死亡仍是合法状态：传导子救援快照（最初目标 2 已阵亡）必须保持可恢复。
	var child: RefCounted = _build_child_rescue_session(7902)
	if Fixture.require_ready(child, ctx, "T58-B 初始者已死亡对照"):
		ctx.check(not _alive(child, 2), "该对照中最初目标 2 应已真实阵亡")
		var child_outcome: Dictionary = F4A.restore_snapshot(child.export_rule_snapshot())
		ctx.check(bool(child_outcome.get("ok", false)),
			"初始者已死亡的传导子救援快照必须可恢复（不得以其不存活拒绝）：%s"
			% str(child_outcome.get("problems", [])))
		if bool(child_outcome.get("ok", false)):
			var child_restored: RefCounted = child_outcome["session"]
			ctx.check(not _alive(child_restored, 2), "恢复后最初目标仍应保持阵亡")
			var child_scheduler: RefCounted = Stage.scheduler_frame(child_restored)
			ctx.check(child_scheduler != null, "恢复后应保留传导批次调度帧")
			if child_scheduler != null:
				ctx.eq(int(child_scheduler.local.get("origin_target_seat_id", -1)), 2,
					"恢复后应保留最初目标席位 2（已阵亡是合法状态）")
	ctx.end_test()


# ============================================================
# T58-C：AUD-F4A-Q06 固定上下文一致性（合法类型／枚举但上下文冲突）的正式反例
# （HANDOVER-F4-A-CHAIN-FIX-001 v1.1；B v1.3.3 15.3 最小恢复与兼容）
# ============================================================

## T58-C：AUD-F4A-Q06-A～E——只改一个字段、其余保存值与已提交事件不变时，必须在加载阶段
## 原子拒绝。反例的共同特征是「类型／枚举本身合法」（雷仍是火／雷之一、false 仍是布尔、
## 实体 ID 确实存在、来源席位确实存在），只有与**已保存捕获事实／原伤害／调度器／活动子帧**
## 相互对照才能发现冲突。每个拒绝都由 `_assert_atomic_rejection` 逐项断言。
##
## 同时保留合法语义：真实资格 false（普通伤害，无成立上下文）必须继续可恢复；有效初始／
## 子救援对照必须在**新对象中完整续跑**（非只推进到下一个请求），并与不中断对照的权威
## 状态与事件序列逐项一致（`Stage.authoritative_projection`）。
func _test_t58_q06_fixed_context_consistency(ctx: RefCounted) -> void:
	ctx.begin_test("T58-C：Q06 固定上下文一致性——合法类型／枚举但上下文冲突必须原子拒绝")
	# ---------- 场景一：初始救援（尚无调度帧，原伤害帧仍在传导阶段步骤 7）----------
	var session: RefCounted = _build_initial_rescue_session(7901)
	if not Fixture.require_ready(session, ctx, "T58-C 初始救援用例"):
		ctx.end_test()
		return
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "初始伤害应发布濒死救援请求")
	if request == null:
		ctx.end_test()
		return
	var snapshot: Dictionary = session.export_rule_snapshot()
	var request_id_before := String(request.request_id)
	var token_before := String(request.token)
	var initial_row: Dictionary = _snapshot_initial_damage_row(snapshot)
	ctx.check(not initial_row.is_empty(), "快照中应存在初始伤害帧记录")
	if initial_row.is_empty():
		ctx.end_test()
		return
	var initial_local: Dictionary = initial_row.get("local", {})
	ctx.check(Stage.scheduler_frames(session).is_empty(),
		"初始救援阶段批次尚未启动，不得存在调度帧（Q06-A／B／C 不能被调度帧校验掩盖）")
	ctx.eq(int(initial_local.get("chain_attribute", -1)), int(CardEnums.DamageAttribute.FIRE),
		"该初始对照的固定属性应为火")
	ctx.eq(int(initial_local.get("attribute", -1)), int(CardEnums.DamageAttribute.FIRE),
		"该初始对照的原伤害属性应为火")
	ctx.eq(int(initial_local.get("chain_card_id", -2)), -1,
		"该初始对照的固定牌引用应为合法的无实体引用 -1")
	ctx.eq(int(initial_local.get("card_id", -2)), -1, "该初始对照的原牌引用应为 -1")

	# 有效初始对照：固定上下文自洽，恢复后完整续跑并与不中断对照逐项一致。
	var control: RefCounted = _build_initial_rescue_session(7901)
	var baseline: Dictionary = F4A.restore_snapshot(snapshot)
	ctx.check(bool(baseline.get("ok", false)),
		"有效初始救援快照必须可恢复（Q06 不得误拒）：%s" % str(baseline.get("problems", [])))
	if bool(baseline.get("ok", false)):
		var restored: RefCounted = baseline["session"]
		ctx.check(restored != session, "恢复必须建立新的规则对象")
		ctx.eq(int(initial_local.get("chain_attribute", -1)), int(initial_local.get("attribute", -2)),
			"有效初始快照的固定属性应与本帧已提交伤害属性一致")
		ctx.eq(int(initial_local.get("chain_card_id", -99)), int(initial_local.get("card_id", -98)),
			"有效初始快照的固定牌引用应与本帧已提交牌引用一致")
		if Fixture.require_ready(control, ctx, "T58-C 初始救援对照"):
			_drive_declining_rescue(control)
			_drive_declining_rescue(restored)
			ctx.eq_int_array(_damage_targets(restored), [3, 2, 5, 4],
				"有效初始救援快照恢复后续跑伤害序列应为 [3,2,5,4]")
			ctx.eq(str(Stage.authoritative_projection(restored)),
				str(Stage.authoritative_projection(control)),
				"初始恢复续跑与不中断对照的权威状态／事件序列必须一致（完整续跑，非只到下一请求）")
	ctx.check(session.pending_request() != null, "有效对照不得影响原会话的待答请求")
	var fingerprint_before: Dictionary = F4A.state_fingerprint(session)

	# Q06-A：初始 DAMAGE 的 chain_attribute 火→雷（合法枚举），原伤害属性仍为火。
	var attribute_swap: Dictionary = snapshot.duplicate(true)
	var attribute_swap_local: Dictionary = _snapshot_initial_damage_row(attribute_swap).get("local", {})
	attribute_swap_local["chain_attribute"] = int(CardEnums.DamageAttribute.THUNDER)
	_assert_atomic_rejection(ctx, "Q06-A 初始固定属性 火→雷（原伤害仍为火）", session, attribute_swap,
		fingerprint_before, request_id_before, token_before)
	_assert_rejection_reason(ctx, "Q06-A 初始固定属性 火→雷（原伤害仍为火）", attribute_swap,
		["与本帧已提交伤害属性"])

	# Q06-B：已成立 chain_qualified true→false（合法布尔），成立时保存的固定上下文仍在。
	var qualification_false: Dictionary = snapshot.duplicate(true)
	var qualification_false_local: Dictionary = _snapshot_initial_damage_row(qualification_false).get("local", {})
	ctx.eq(bool(qualification_false_local.get("chain_qualified", false)), true,
		"该副本改前应为已成立资格 true")
	ctx.check(qualification_false_local.has("chain_origin_target_seat_id"),
		"成立时应保存固定上下文（该单字段篡改副本保留它们）")
	qualification_false_local["chain_qualified"] = false
	_assert_atomic_rejection(ctx, "Q06-B 已成立资格 true→false（成立上下文仍在）", session, qualification_false,
		fingerprint_before, request_id_before, token_before)
	_assert_rejection_reason(ctx, "Q06-B 已成立资格 true→false（成立上下文仍在）", qualification_false,
		["但仍保留资格成立时的固定上下文"])

	# Q06-C：chain_card_id 由合法无实体引用 -1 改为现存实体 ID，原 card_id 与捕获记录仍为 -1。
	var entity_card_id := int(session.state.card_id_list()[0])
	ctx.check(entity_card_id >= 0, "应存在可供引用的现存实体牌 ID")
	var card_swap: Dictionary = snapshot.duplicate(true)
	var card_swap_local: Dictionary = _snapshot_initial_damage_row(card_swap).get("local", {})
	card_swap_local["chain_card_id"] = entity_card_id
	_assert_atomic_rejection(ctx, "Q06-C 固定牌引用 -1→现存实体 ID（原 card_id 仍为 -1）", session, card_swap,
		fingerprint_before, request_id_before, token_before)
	_assert_rejection_reason(ctx, "Q06-C 固定牌引用 -1→现存实体 ID（原 card_id 仍为 -1）", card_swap,
		["与本帧已提交牌引用"])

	# 真实资格 false 的区分（不得因 Q06-B 误拒）：普通非属性伤害只有 chain_qualified=false 与
	# 不成立原因，没有资格成立专属上下文，必须继续可恢复。
	var normal: RefCounted = _build_normal_damage_rescue_session(7907)
	if Fixture.require_ready(normal, ctx, "T58-C 真实资格 false 对照"):
		var normal_snapshot: Dictionary = normal.export_rule_snapshot()
		var normal_local: Dictionary = _snapshot_initial_damage_row(normal_snapshot).get("local", {})
		ctx.eq(bool(normal_local.get("chain_qualified", true)), false,
			"普通（非属性）伤害的已捕获资格应为 false（合法语义）")
		for context_key in ["chain_origin_target_seat_id", "chain_source_seat_id", "chain_attribute",
				"chain_card_id", "chain_base_amount"]:
			ctx.check(not normal_local.has(context_key),
				"真实资格 false 不得保留资格成立专属上下文 %s" % str(context_key))
		var normal_outcome: Dictionary = F4A.restore_snapshot(normal_snapshot)
		ctx.check(bool(normal_outcome.get("ok", false)),
			"真实资格 false（无成立上下文）仍必须可恢复，不得误拒：%s"
			% str(normal_outcome.get("problems", [])))

	# ---------- 场景二：传导子救援（已存在调度帧与活动子帧）----------
	var child: RefCounted = _build_child_rescue_session(7903)
	if not Fixture.require_ready(child, ctx, "T58-C 传导子救援用例"):
		ctx.end_test()
		return
	var child_request: RefCounted = child.pending_request()
	ctx.check(child_request != null, "传导子伤害应发布濒死救援请求")
	if child_request == null:
		ctx.end_test()
		return
	var child_snapshot: Dictionary = child.export_rule_snapshot()
	var child_request_id := String(child_request.request_id)
	var child_token := String(child_request.token)
	var scheduler_row: Dictionary = Stage.snapshot_scheduler_row(child_snapshot)
	ctx.check(not scheduler_row.is_empty(), "快照中应存在 CHAIN_CONDUCTION 调度帧记录")
	if scheduler_row.is_empty():
		ctx.end_test()
		return
	var scheduler_local: Dictionary = scheduler_row.get("local", {})
	var child_id := int(scheduler_local.get("current_child_frame_id", -1))
	var origin_id := int(scheduler_local.get("origin_frame_id", -1))
	ctx.check(child_id >= 0, "调度帧应记录活动子帧 ID")
	ctx.check(origin_id >= 0, "调度帧应记录批次原伤害帧 ID")
	var child_row: Dictionary = _snapshot_damage_row(child_snapshot, child_id)
	var origin_row: Dictionary = _snapshot_damage_row(child_snapshot, origin_id)
	ctx.check(not child_row.is_empty(), "快照中应存在活动子帧记录")
	ctx.check(not origin_row.is_empty(), "快照中应存在批次原伤害帧记录")
	if child_row.is_empty() or origin_row.is_empty():
		ctx.end_test()
		return
	ctx.eq(int(scheduler_local.get("attribute", -1)), int(CardEnums.DamageAttribute.FIRE),
		"该子救援对照的调度帧属性应为火")
	ctx.eq(int(scheduler_local.get("card_id", -2)), -1,
		"该子救援对照的调度帧牌引用应为 -1")
	ctx.eq(int(child_row.get("source_seat_id", -1)), int(scheduler_local.get("source_seat_id", -2)),
		"该子救援对照的活动子帧实际来源应与调度帧来源一致")
	ctx.eq(int((child_row.get("local", {}) as Dictionary).get("attribute", -1)),
		int(scheduler_local.get("attribute", -2)),
		"该子救援对照的活动子帧属性应与调度帧属性一致")

	# 有效子救援对照：恢复后完整续跑并与不中断对照逐项一致。
	var child_control: RefCounted = _build_child_rescue_session(7903)
	var child_baseline: Dictionary = F4A.restore_snapshot(child_snapshot)
	ctx.check(bool(child_baseline.get("ok", false)),
		"有效子救援快照必须可恢复（Q06 不得误拒）：%s" % str(child_baseline.get("problems", [])))
	if bool(child_baseline.get("ok", false)):
		var child_restored: RefCounted = child_baseline["session"]
		ctx.check(child_restored != child, "子救援恢复必须建立新的规则对象")
		if Fixture.require_ready(child_control, ctx, "T58-C 子救援对照"):
			_drive_declining_rescue(child_control)
			_drive_declining_rescue(child_restored)
			ctx.eq_int_array(_damage_targets(child_restored), [2, 3, 5, 4],
				"有效子救援快照恢复后续跑伤害序列应为 [2,3,5,4]")
			ctx.eq(str(Stage.authoritative_projection(child_restored)),
				str(Stage.authoritative_projection(child_control)),
				"子救援恢复续跑与不中断对照的权威状态／事件序列必须一致（完整续跑，非只到下一请求）")
	ctx.check(child.pending_request() != null, "有效对照不得影响原会话的待答请求")
	var child_fingerprint: Dictionary = F4A.state_fingerprint(child)

	# Q06-D：调度帧 attribute 火→雷（合法枚举），原伤害与当前活动子帧仍为火。
	var scheduler_attribute: Dictionary = child_snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(scheduler_attribute)["local"]["attribute"] = int(CardEnums.DamageAttribute.THUNDER)
	_assert_atomic_rejection(ctx, "Q06-D 调度帧属性 火→雷（原伤害／活动子帧仍为火）", child, scheduler_attribute,
		child_fingerprint, child_request_id, child_token)
	_assert_rejection_reason(ctx, "Q06-D 调度帧属性 火→雷（原伤害／活动子帧仍为火）", scheduler_attribute,
		["与原伤害帧", "与本批固定值"])

	# Q06-E：活动子帧通用 source_seat_id 1→4（席位存在），其 chain_origin_source_seat_id 与
	# 调度帧来源仍为 1。
	var child_source: Dictionary = child_snapshot.duplicate(true)
	_snapshot_damage_row(child_source, child_id)["source_seat_id"] = 4
	_assert_atomic_rejection(ctx, "Q06-E 活动子帧实际来源 1→4（记录来源仍为 1）", child, child_source,
		child_fingerprint, child_request_id, child_token)
	_assert_rejection_reason(ctx, "Q06-E 活动子帧实际来源 1→4（记录来源仍为 1）", child_source,
		["实际来源席位"])

	# 同一联合校验的其余一侧（原伤害→调度器→活动子帧三方互为参照，不能只查单侧）：
	# Q06-C'：调度帧牌引用 -1→现存实体 ID，批次原伤害仍为 -1。
	var scheduler_card: Dictionary = child_snapshot.duplicate(true)
	Stage.snapshot_scheduler_row(scheduler_card)["local"]["card_id"] = entity_card_id
	_assert_atomic_rejection(ctx, "Q06-C' 调度帧牌引用 -1→现存实体 ID（原伤害仍为 -1）", child, scheduler_card,
		child_fingerprint, child_request_id, child_token)

	# Q06-D'：活动子帧属性 火→雷（合法枚举），调度帧与原伤害仍为火。
	var child_attribute: Dictionary = child_snapshot.duplicate(true)
	_snapshot_damage_row(child_attribute, child_id)["local"]["attribute"] = int(CardEnums.DamageAttribute.THUNDER)
	_assert_atomic_rejection(ctx, "Q06-D' 活动子帧属性 火→雷（调度帧仍为火）", child, child_attribute,
		child_fingerprint, child_request_id, child_token)

	# Q06-C''：批次原伤害帧固定牌引用 -1→现存实体 ID，调度帧仍为 -1。
	var origin_card: Dictionary = child_snapshot.duplicate(true)
	_snapshot_damage_row(origin_card, origin_id)["local"]["chain_card_id"] = entity_card_id
	_assert_atomic_rejection(ctx, "Q06-C'' 原伤害固定牌引用 -1→现存实体 ID（调度帧仍为 -1）", child, origin_card,
		child_fingerprint, child_request_id, child_token)

	# Q06-A'：批次原伤害固定属性 火→雷，调度帧仍为火。
	var origin_attribute: Dictionary = child_snapshot.duplicate(true)
	_snapshot_damage_row(origin_attribute, origin_id)["local"]["chain_attribute"] = int(CardEnums.DamageAttribute.THUNDER)
	_assert_atomic_rejection(ctx, "Q06-A' 原伤害固定属性 火→雷（调度帧仍为火）", child, origin_attribute,
		child_fingerprint, child_request_id, child_token)
	ctx.end_test()
