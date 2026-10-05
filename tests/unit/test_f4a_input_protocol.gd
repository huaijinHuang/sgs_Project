## F4-A 用例：统一输入协议（F4-I04／F4-I05；B v1.3.2 16.3～16.4）。
##
## 断言目标：请求与答复携带会话 ID、协议版本、请求 ID／序号、依赖令牌与依据修订；
## 固定校验次序下非法、重复、跨会话、跨作用域、未来修订与依赖已变的答复一律零副作用拒绝；
## 成功输入序号只由权威端分配；预览与最终提交复用同一无副作用核心。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_input_protocol")
	_test_request_carries_protocol_fields(ctx)
	_test_reject_cross_session_and_protocol(ctx)
	_test_reject_future_and_conflicting_revision(ctx)
	_test_reject_unknown_field_and_authority_field(ctx)
	_test_reject_duplicate_and_stale(ctx)
	_test_authority_input_seq_and_preview(ctx)
	_test_payload_whitelist_covers_all_kinds(ctx)


## 进入出牌阶段并取出牌询问。
func _play_scene(ctx: RefCounted, seed_value: int) -> RefCounted:
	var session: RefCounted = F4A.new_session(seed_value)
	if not Fixture.require_ready(session, ctx, "输入协议场景"):
		return null
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK, Fixture.C_TAO_HEART]), "置景：席位 1 持牌")
	if not Fixture.advance_to_play(session):
		ctx.check(false, "应能推进到出牌阶段")
		return null
	return session


func _test_request_carries_protocol_fields(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I04-A：请求携带会话 ID／协议版本／payload 白名单")
	var session: RefCounted = _play_scene(ctx, 7920)
	if session == null:
		ctx.end_test()
		return
	var request: RefCounted = Fixture.play_request(session)
	ctx.check(request != null, "应在出牌阶段收到请求")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(String(request.session_id), String(session.state.session_id), "请求应携带会话 ID（B 16.3）")
	ctx.eq(String(request.protocol_version), VersionDeclaration.PROTOCOL_VERSION,
		"请求应携带协议版本")
	ctx.check(not Array(request.payload_whitelist).is_empty(), "请求应携带 payload 白名单")
	ctx.check(Array(request.payload_whitelist).has("targets"), "CHOOSE_ACTION 白名单应含 targets")
	ctx.check(Array(request.payload_whitelist).has("card_ids"), "CHOOSE_ACTION 白名单应含 card_ids")
	ctx.check(not Array(request.payload_whitelist).has("probe_key"),
		"白名单不得包含未定义字段")
	var projected: Dictionary = request.to_dict(3)
	ctx.eq(String(projected.get("session_id", "")), String(session.state.session_id),
		"投影应包含会话 ID")
	ctx.check(not projected.has("token"), "投影不得暴露内部依赖令牌（B 16.3）")
	ctx.end_test()


func _test_reject_cross_session_and_protocol(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I04-B：跨会话与协议不匹配必须拒绝且零副作用")
	var session: RefCounted = _play_scene(ctx, 7921)
	if session == null:
		ctx.end_test()
		return
	var before: Dictionary = F4A.state_fingerprint(session)
	var cross: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"session_id": "session_other",
	})
	ctx.check(not cross.accepted, "跨会话答复必须被拒绝")
	ctx.eq(str(cross.error_code), "PROTOCOL_MISMATCH", "跨会话应给出协议／会话错误码")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "跨会话被拒绝后零副作用")
	var wrong_protocol: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"protocol_version": "f4a-proto-0",
	})
	ctx.check(not wrong_protocol.accepted, "协议版本不匹配必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "协议不匹配被拒绝后零副作用")
	ctx.end_test()


func _test_reject_future_and_conflicting_revision(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I04-C：未来修订与 based_on_revision／revision 冲突必须拒绝")
	var session: RefCounted = _play_scene(ctx, 7922)
	if session == null:
		ctx.end_test()
		return
	var request: RefCounted = Fixture.play_request(session)
	if request == null:
		ctx.check(false, "应存在出牌请求")
		ctx.end_test()
		return
	var request_id := String(request.request_id)
	var before: Dictionary = F4A.state_fingerprint(session)
	var future: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"request_id": request_id,
		"based_on_revision": int(session.state.revision) + 1,
	})
	ctx.check(not future.accepted, "未来修订必须被拒绝")
	ctx.eq(str(future.error_code), "STALE_REVISION", "未来修订应给出 STALE_REVISION")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "未来修订被拒绝后零副作用")
	var conflicting: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"request_id": request_id,
		"based_on_revision": int(session.state.revision),
		"revision": int(session.state.revision) - 1,
	})
	ctx.check(not conflicting.accepted, "两个修订字段冲突时必须拒绝（不得静默取其一）")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "冲突修订被拒绝后零副作用")
	# 合法旧修订（同一请求仍有效且依赖未变）应被接受。
	var older: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"request_id": request_id,
		"based_on_revision": int(session.state.revision) - 1,
	})
	ctx.check(older.accepted, "同一请求仍有效时较旧修订应被接受（不能因无关状态变化作废）")
	ctx.eq(int(older.based_on_revision), int(before["revision"]) - 1,
		"结果应显式记录映射后的依据修订号")
	ctx.end_test()


func _test_reject_unknown_field_and_authority_field(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I04-D：白名单外字段与客户端指定权威序号必须拒绝")
	var session: RefCounted = _play_scene(ctx, 7923)
	if session == null:
		ctx.end_test()
		return
	var before: Dictionary = F4A.state_fingerprint(session)
	var unknown: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"effect_scope_id": 1,
	})
	ctx.check(not unknown.accepted, "常规请求混入无懈作用域参数必须被拒绝（B 16.3）")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "非法字段被拒绝后零副作用")
	var authority: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true, "input_seq": 99,
	})
	ctx.check(not authority.accepted, "客户端不得指定权威输入序号")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "权威序号被拒绝后零副作用")
	ctx.check(session.pending_request() != null, "被拒绝后原请求应保持待答")
	ctx.end_test()


func _test_reject_duplicate_and_stale(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I04-E：重复提交、旧请求 ID、错误席位与依赖已变必须零副作用拒绝")
	var session: RefCounted = _play_scene(ctx, 7924)
	if session == null:
		ctx.end_test()
		return
	var request: RefCounted = Fixture.play_request(session)
	if request == null:
		ctx.check(false, "应存在出牌请求")
		ctx.end_test()
		return
	var old_request_id := String(request.request_id)
	var before: Dictionary = F4A.state_fingerprint(session)
	var wrong_seat: RefCounted = session.submit_decision(2, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
	})
	ctx.check(not wrong_seat.accepted, "错误席位的答复必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "错误席位被拒绝后零副作用")
	var stale: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"request_id": "1:1:CHOOSE_ACTION",
	})
	ctx.check(not stale.accepted, "旧请求 ID 必须被拒绝")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "旧请求被拒绝后零副作用")
	# 合法提交一次。
	var accepted: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"request_id": old_request_id,
	})
	ctx.check(accepted.accepted, "合法放弃应被接受")
	var accepted_seq := int(accepted.input_seq)
	var after: Dictionary = F4A.state_fingerprint(session)
	# 重复提交同一答复：不得再次执行。
	var repeat: RefCounted = session.submit_decision(1, {
		"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
		"request_id": old_request_id,
	})
	ctx.check(not repeat.accepted, "重复提交必须被拒绝")
	ctx.eq(int(session.state.input_seq), accepted_seq, "重复提交不得再次推进输入序号")
	# 依赖已变：请求发布后改变依赖状态，再提交必须因令牌不符被拒绝。
	var next_request: RefCounted = Fixture.play_request(session)
	if next_request != null:
		var token_before := String(next_request.token)
		Fixture.give(session, 1, [Fixture.C_SHAN_HEART])
		session.state.revision = int(session.state.revision) + 1
		var token_after := String(session.kernel.request_token(
			session.kernel.stack.find(int(next_request.frame_id)), next_request
		))
		ctx.check(token_before != token_after, "依赖变化后重算令牌必须不同")
		var stale_token: RefCounted = session.submit_decision(1, {
			"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true,
			"request_id": String(next_request.request_id),
		})
		ctx.check(not stale_token.accepted, "依赖已变的答复必须被拒绝")
		ctx.eq(str(stale_token.error_code), "STALE_TOKEN", "依赖已变应给出 STALE_TOKEN")
	ctx.check(int(after["input_seq"]) == accepted_seq, "输入游标应只由权威端推进一次")
	ctx.end_test()


func _test_authority_input_seq_and_preview(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I04-F：输入序号由权威端分配，预览无副作用且与提交同源")
	var session: RefCounted = _play_scene(ctx, 7925)
	if session == null:
		ctx.end_test()
		return
	var seq_before: int = int(session.state.input_seq)
	var request: RefCounted = Fixture.play_request(session)
	if request == null:
		ctx.check(false, "应存在出牌请求")
		ctx.end_test()
		return
	var preview: Dictionary = session.preview_decision(String(request.request_id), {
		"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": Fixture.C_SHA_BLACK,
		"targets": [2],
	})
	ctx.check(bool(preview.get("ok", false)), "合法预览应成功")
	ctx.eq(int(session.state.input_seq), seq_before, "预览不得推进输入序号")
	var accepted: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2])
	ctx.check(accepted.accepted, "预览为合法的动作提交应被接受")
	ctx.eq(int(accepted.input_seq), seq_before + 1, "成功提交后输入序号应由权威端 +1")
	ctx.eq(int(session.state.input_seq), seq_before + 1, "权威输入游标应同步推进")
	ctx.check(int(preview.get("revision", -1)) >= 0, "预览应返回所依据的修订号")
	ctx.end_test()


func _test_payload_whitelist_covers_all_kinds(ctx: RefCounted) -> void:
	ctx.begin_test("F4-I05：请求种类覆盖（选将未实现不计）与白名单完整性")
	var session: RefCounted = F4A.new_session(7926)
	if not Fixture.require_ready(session, ctx, "白名单用例"):
		ctx.end_test()
		return
	var kind_count: int = F2Enums.CHOICE_KIND_TOKENS.size()
	ctx.eq(kind_count, 6, "F4-A 的请求种类应为 6 个（F3 已有种类，不新增枚举）")
	var covered := 0
	for index in range(kind_count):
		var token: String = String(F2Enums.CHOICE_KIND_TOKENS[index])
		var whitelist: Array = session.kernel.payload_whitelist_for(index)
		if not whitelist.is_empty():
			covered += 1
		ctx.check(not whitelist.has("probe_key"), "%s 的白名单不应包含未定义字段" % token)
	ctx.eq(covered, kind_count, "每个请求种类都必须有显式 payload 白名单")
	# 实际可达种类：出牌（CHOOSE_ACTION）、响应／弃牌（CHOOSE_CARDS）、
	# 选项（CHOOSE_OPTION）、技能确认（CONFIRM_SKILL）、判定选择（JUDGMENT_CHOICE）。
	ctx.check(session.kernel.payload_whitelist_for(F2Enums.ChoiceKind.CHOOSE_ACTION).has("targets"),
		"出牌请求应允许 targets")
	ctx.check(session.kernel.payload_whitelist_for(F2Enums.ChoiceKind.CHOOSE_CARDS).has("card_ids"),
		"选牌请求应允许 card_ids")
	ctx.check(session.kernel.payload_whitelist_for(F2Enums.ChoiceKind.CHOOSE_OPTION).has("option"),
		"选项请求应允许 option")
	ctx.check(session.kernel.payload_whitelist_for(F2Enums.ChoiceKind.CONFIRM_SKILL).has("option"),
		"技能确认应允许 option")
	ctx.check(session.kernel.payload_whitelist_for(F2Enums.ChoiceKind.JUDGMENT_CHOICE).has("rank"),
		"判定选择应允许 rank（宝物判定需要点数时）")
	ctx.end_test()
