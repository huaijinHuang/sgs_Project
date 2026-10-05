## F4-L01 / B 16.9：拥有关系、关闭、读档失败的回收与既有结果保留。
extends RefCounted

const Session = preload("res://src/rules/state/game_session.gd")
const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const ChainTests = preload("res://tests/unit/test_f4a_chain_conduction.gd")
const FrameCodec = preload("res://src/rules/settlement/frame_codec_registry.gd")
const Damage = preload("res://src/rules/settlement/damage_frame.gd")

const CYCLES := 20

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_session_lifecycle")
	_test_automatic_release(ctx)
	_test_terminal_release(ctx)
	_test_pending_close(ctx)
	_test_restore_replacement(ctx)
	_test_failed_restore(ctx)
	_test_rebuild(ctx)
	_test_non_owning_handles(ctx)

func _assert_released(ctx: RefCounted, watched: Dictionary, label: String) -> void:
	for name in watched:
		var observer: WeakRef = watched[name]
		ctx.check(observer.get_ref() == null, "%s：%s应已回收" % [label, str(name)])

func _observe(session: RefCounted) -> Dictionary:
	return {"session": weakref(session), "kernel": weakref(session.kernel),
		"state": weakref(session.state), "catalog": weakref(session.catalog),
		"journal": weakref(session.journal), "frame": weakref(session.state.frames[0])}

func _test_automatic_release(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-A：20次丢弃会话，帧／服务／handler／技能实例不得保留内核")
	for index in range(CYCLES):
		_assert_released(ctx, _make_owned_graph(ctx, 9100 + index), "自然丢弃%d" % index)
	ctx.end_test()

func _make_owned_graph(ctx: RefCounted, seed_value: int) -> Dictionary:
	var session: RefCounted = Fixture.new_session(seed_value)
	if not Fixture.require_ready(session, ctx, "生命周期所有权"):
		return {}
	var watched := _observe(session)
	var validator: RefCounted = session.kernel.action_validator()
	watched["validator"] = weakref(validator)
	watched["query"] = weakref(validator.query())
	watched["target_evaluator"] = weakref(validator.target_rule_evaluator())
	var registry: RefCounted = session.kernel.skill_registry()
	ctx.check(registry.register_definition({"skill_id": "lifecycle_stub", "skill_type": "active", "test_only": true}),
		"生命周期技能桩应仅在测试入口登记")
	var skill: RefCounted = registry.grant(2, &"lifecycle_stub")
	ctx.check(skill != null, "技能实例应建立")
	watched["registry"] = weakref(registry)
	watched["skill"] = weakref(skill)
	var handler: RefCounted = session.kernel.effect_registry().create_handler_for_card(47, session.kernel,
		{"source_seat_id": 1, "target_seat_id": 2})
	ctx.check(handler != null, "真实牌效处理器应建立")
	var frame: RefCounted = FrameCodec.FRAME_SCRIPTS["EFFECT"].new()
	frame.local["handler"] = handler
	session.kernel.push_frame(frame)
	watched["handler"] = weakref(handler)
	watched["effect_frame"] = weakref(frame)
	# 真正进入拆牌询问，覆盖handler所组合的PickOneSupport返回宿主引用。
	var dismantle: RefCounted = session.kernel.effect_registry().create_handler_for_card(8, session.kernel,
		{"source_seat_id": 1, "target_seat_id": 2})
	var pending_effect: RefCounted = FrameCodec.FRAME_SCRIPTS["EFFECT"].new()
	pending_effect.local["handler"] = dismantle
	session.kernel.push_frame(pending_effect)
	dismantle.step()
	session.advance()
	ctx.check(dismantle._support != null, "拆牌询问应真实创建组合支持对象")
	ctx.check(session.pending_request() != null, "拆牌支持对象应挂起至真实玩家选择")
	watched["pick_support"] = weakref(dismantle._support)
	watched["pending_handler"] = weakref(dismantle)
	return watched

func _test_terminal_release(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-B：20次真实终局保留结果与日志，丢弃后自动回收")
	for index in range(CYCLES):
		_assert_released(ctx, _finish_game(ctx, 9200 + index), "终局丢弃%d" % index)
	ctx.end_test()

func _finish_game(ctx: RefCounted, seed_value: int) -> Dictionary:
	var session: RefCounted = Fixture.new_session(seed_value)
	if not Fixture.require_ready(session, ctx, "生命周期终局"):
		return {}
	var watched := _observe(session)
	var damage: RefCounted = Damage.new()
	damage.source_seat_id = 3
	damage.target_seat_ids = [1]
	damage.local = {"amount": 10, "attribute": 1, "card_id": -1, "cause": "lifecycle_test"}
	session.kernel.push_frame(damage)
	var helper: RefCounted = ChainTests.new()
	helper._drive_declining_rescue(session)
	ctx.check(session.kernel.finished, "死亡结算应触发真实终局")
	ctx.check(not session.is_closed(), "规则终局不得自动关闭仍供读取的会话")
	ctx.check(session.state.victory != null, "终局结果必须保留")
	ctx.check(session.journal.size() > 0, "终局事件日志必须保留")
	ctx.eq(String(session.advance().status), "FINISHED", "终局仍应返回FINISHED结果")
	ctx.eq(session.state.frames.size(), 0, "终局技术收尾应清空执行帧")
	return watched

func _test_pending_close(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-C：20次待答关闭幂等，旧请求／旧帧不得继续执行，牌区及日志保留")
	for index in range(CYCLES):
		_assert_released(ctx, _close_pending(ctx, 9300 + index), "待答关闭%d" % index)
	ctx.end_test()

func _close_pending(ctx: RefCounted, seed_value: int) -> Dictionary:
	var helper: RefCounted = ChainTests.new()
	var session: RefCounted = helper._build_child_rescue_session(seed_value)
	if not Fixture.require_ready(session, ctx, "生命周期关闭"):
		return {}
	var watched := _observe(session)
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "关闭前必须真实等待救援")
	var old_kernel: RefCounted = session.kernel
	var old_frame: RefCounted = old_kernel.stack.top()
	var events_before := str(session.journal.events)
	var zones_before: Dictionary = F4A.state_fingerprint(session)["zones"]
	var revision_before := int(session.state.revision)
	old_kernel.close()
	ctx.check(session.is_closed(), "直接关闭内核也应对外显示已关闭")
	ctx.check(session.export_rule_snapshot().is_empty(), "关闭的内核不得经外壳导出可执行快照")
	session.close()
	session.close()
	ctx.check(session.is_closed() and old_kernel.is_closed(), "会话与旧内核应关闭且允许重复关闭")
	ctx.check(session.pending_request() == null and session.state.pending_request == null, "待答请求应取消")
	ctx.eq(session.state.frames.size(), 0, "执行帧应解除")
	ctx.eq(str(session.journal.events), events_before, "关闭不得产生新游戏日志或删除原日志")
	ctx.eq(str(F4A.state_fingerprint(session)["zones"]), str(zones_before), "关闭不得改动牌区")
	ctx.eq(int(session.state.revision), revision_before, "关闭不得假造规则提交")
	ctx.eq(String(session.advance().error_code), "SESSION_CLOSED", "已关闭会话不能推进")
	ctx.eq(String(session.submit_decision(1, {}).error_code), "SESSION_CLOSED", "已关闭会话不能答复")
	ctx.eq(str(session.preview_decision("", {}).get("code")), "SESSION_CLOSED", "关闭后预览应明确拒绝")
	ctx.check(session.export_rule_snapshot().is_empty(), "关闭后不能导出可继续执行的快照")
	ctx.eq(String(old_kernel.advance_until_boundary().error_code), "SESSION_CLOSED", "外部保留的旧内核也不能推进")
	ctx.eq(String(old_kernel.submit_decision(1, {}).error_code), "SESSION_CLOSED", "旧内核不能消费旧答复")
	ctx.eq(String(old_kernel.step_once().error_code), "SESSION_CLOSED", "旧内核不能单步执行")
	ctx.eq(String(old_frame.step().error_code), "HOST_RELEASED", "外部保留的旧帧应明确停止")
	return watched

func _test_restore_replacement(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-D：20次真实待答快照恢复替换，旧对象回收且新对象可继续答复")
	for index in range(CYCLES):
		_assert_released(ctx, _replace_snapshot(ctx, 9400 + index), "读档替换%d" % index)
	ctx.end_test()

func _replace_snapshot(ctx: RefCounted, seed_value: int) -> Dictionary:
	var helper: RefCounted = ChainTests.new()
	var session: RefCounted = helper._build_initial_rescue_session(seed_value)
	var watched := _observe(session)
	var outcome: Dictionary = Session.restore_rule_snapshot(session.export_rule_snapshot())
	ctx.check(bool(outcome.get("ok", false)), "合法待答快照应恢复")
	if not bool(outcome.get("ok", false)):
		return watched
	var restored: RefCounted = outcome["session"]
	ctx.check(restored != session, "恢复必须建立独立会话")
	session.close()
	session = null
	_assert_released(ctx, watched, "读档旧会话立即释放")
	var restored_watched := _observe(restored)
	var request: RefCounted = restored.pending_request()
	ctx.check(request != null, "新会话保留原救援请求")
	if request != null:
		ctx.check(F4A.answer(restored, int(request.seat_id), {"kind": "CHOOSE_CARDS", "pass": true}).accepted,
			"新会话可真实答复，不因弱引用误停")
	return restored_watched

func _test_failed_restore(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-E：20轮早拒绝／重建后拒绝均无内部对象增长，原会话不变")
	var helper: RefCounted = ChainTests.new()
	var session: RefCounted = helper._build_child_rescue_session(9500)
	var snapshot: Dictionary = session.export_rule_snapshot()
	var before: Dictionary = F4A.state_fingerprint(session)
	# 预热实际恢复路径；不保存任何强引用至测量基线。
	_warm_restore(snapshot)
	var object_baseline := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for index in range(CYCLES):
		for variant in ["schema", "frame_type", "parent", "request", "chain"]:
			var damaged: Dictionary = snapshot.duplicate(true)
			match variant:
				"schema": damaged["schema"] = "bad"
				"frame_type": damaged["frames"][0]["frame_type"] = "MYSTERY"
				"parent": damaged["frames"][0]["parent_frame_id"] = 99999
				"request": damaged["pending_request"]["frame_id"] = 99999
				"chain":
					for row in damaged["frames"]:
						if row.get("frame_type", "") == "CHAIN_CONDUCTION":
							row["local"]["attribute"] = 3
			var outcome: Dictionary = Session.restore_rule_snapshot(damaged)
			ctx.check(not bool(outcome.get("ok", true)), "%s非法快照应拒绝" % variant)
			ctx.check(outcome.get("session") == null, "%s不得返回半载入会话" % variant)
			ctx.check(not Array(outcome.get("problems", [])).is_empty(), "%s应返回明确问题" % variant)
			ctx.eq(int(Performance.get_monitor(Performance.OBJECT_COUNT)), object_baseline,
				"%s拒绝后临时对象必须释放（第%d轮）" % [variant, index])
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "所有非法副本均不得污染原会话")
	ctx.check(session.pending_request() != null, "原救援请求仍保留")
	ctx.end_test()

func _warm_restore(snapshot: Dictionary) -> void:
	Session.restore_rule_snapshot(snapshot)

func _test_rebuild(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-F：20次同一会话外壳重新装配，旧内核／状态释放且新会话可推进")
	var session: RefCounted = Fixture.new_session(9600)
	for index in range(CYCLES):
		var watched := {"kernel": weakref(session.kernel), "state": weakref(session.state),
			"journal": weakref(session.journal), "catalog": weakref(session.catalog)}
		ctx.check(session.create_default_test_f2_session(9601 + index, 5, &"classic_identity_5",
			{"identity_of_seat": Fixture.FIXED_IDENTITIES_5}), "同一外壳应可重新装配")
		_assert_released(ctx, watched, "重新装配旧对象%d" % index)
		ctx.check(session.ready and session.started and not session.is_closed(), "新装配应拥有新活动内核")
		ctx.eq(String(session.advance().status), "NEED_INPUT", "新对局仍可正常推进到选择边界")
	ctx.end_test()

func _test_non_owning_handles(ctx: RefCounted) -> void:
	ctx.begin_test("F4-L01-G：外部持有全部帧／服务／技能句柄不得延长宿主寿命")
	var held := _make_external_handles(ctx)
	ctx.check(held["kernel"].get_ref() == null and held["state"].get_ref() == null,
		"所有返回引用必须为非拥有引用")
	for frame in held["frames"]:
		ctx.check(frame.host == null, "每种帧的已释放宿主应为null")
		ctx.eq(String(frame.step().error_code), "HOST_RELEASED", "已释放宿主帧不得执行")
		ctx.eq(String(frame.handle_decision({}).error_code), "HOST_RELEASED", "已释放宿主帧不得消费答复")
	ctx.check(held["validator"]._host == null, "校验器不得保留宿主")
	ctx.check(held["query"]._host == null, "查询器不得保留宿主")
	ctx.check(held["evaluator"]._host == null, "目标求值器不得保留宿主")
	ctx.check(held["registry"]._host == null, "技能注册表不得保留宿主")
	ctx.check(held["skill"].kernel == null, "技能实例不得保留宿主")
	ctx.check(held["handler"].host == null, "牌效handler不得保留宿主")
	ctx.check(not bool(held["handler"].resolve({}).get("ok", true)), "旧牌效handler不得执行")
	ctx.end_test()

func _make_external_handles(ctx: RefCounted) -> Dictionary:
	var session: RefCounted = Fixture.new_session(9700)
	var frames: Array = []
	for script in FrameCodec.FRAME_SCRIPTS.values():
		var frame: RefCounted = script.new()
		frame.initialize(session.kernel)
		frames.append(frame)
	var validator: RefCounted = session.kernel.action_validator()
	var registry: RefCounted = session.kernel.skill_registry()
	ctx.check(registry.register_definition({"skill_id": "external_stub", "skill_type": "active", "test_only": true}),
		"外部持有技能桩定义应合法")
	return {"kernel": weakref(session.kernel), "state": weakref(session.state), "frames": frames,
		"validator": validator, "query": validator.query(), "evaluator": validator.target_rule_evaluator(),
		"registry": registry, "skill": registry.grant(2, &"external_stub"),
		"handler": session.kernel.effect_registry().create_handler_for_card(47, session.kernel, {})}
