## F4-A 用例：独立 EFFECT_CHOICE 帧类型与帧持久化往返（F4-R01 的 F4-A 部分；
## B v1.3.2 16.8 DEF-04）。
##
## 断言目标：新增独立 FrameKind.EFFECT_CHOICE、稳定 token 与 schema，清除对 PHASE 的借用；
## 既有枚举序号不重排；帧导出／独立重建往返一致；未知类型、schema 冲突与含活对象状态
## 的帧一律拒绝，不按请求 token 猜测帧类型。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const FrameCodec = preload("res://src/rules/settlement/frame_codec_registry.gd")
const EffectChoiceFrameScript = preload("res://src/rules/settlement/effect_choice_frame.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_frame_codec")
	_test_effect_choice_enum_and_token(ctx)
	_test_frame_roundtrip(ctx)
	_test_type_and_schema_rejection(ctx)
	_test_live_state_rejection(ctx)
	_test_all_registered_types_have_schema(ctx)


func _test_effect_choice_enum_and_token(ctx: RefCounted) -> void:
	ctx.begin_test("DEF-04-A：EFFECT_CHOICE 为独立枚举且不再借用 PHASE，既有序号不变")
	ctx.eq(int(F2Enums.FrameKind.EFFECT_CHOICE), 12, "EFFECT_CHOICE 应为追加的第 13 个帧枚举（值 12）")
	ctx.eq(int(F2Enums.FrameKind.PIN_DIAN), 11, "既有 PIN_DIAN 序号不得重排")
	ctx.eq(int(F2Enums.FrameKind.TURN), 0, "既有 TURN 序号不得重排")
	ctx.eq(String(F2Enums.frame_kind_token(F2Enums.FrameKind.EFFECT_CHOICE)), "EFFECT_CHOICE",
		"应提供稳定字符串 token")
	ctx.eq(F2Enums.frame_schema_of("EFFECT_CHOICE"), "EFFECT_CHOICE.v1",
		"应提供稳定 schema 标识")
	ctx.eq(F2Enums.frame_kind_from_token("EFFECT_CHOICE"), 12, "token → 枚举映射应成立")
	ctx.eq(F2Enums.frame_kind_from_token("NOPE"), -1, "未知 token 必须返回 -1")
	ctx.check(F2Enums.is_known_frame_type("EFFECT_CHOICE"), "EFFECT_CHOICE 应进入类型白名单")
	ctx.check(not F2Enums.is_known_frame_type("PHASE_CHOICE"), "未登记类型不得进入白名单")
	var frame: RefCounted = EffectChoiceFrameScript.new()
	ctx.eq(int(frame.kind), int(F2Enums.FrameKind.EFFECT_CHOICE),
		"EffectChoiceFrame 必须使用独立帧类型（清除 PHASE 借用）")
	ctx.eq(String(frame.kind_token()), "EFFECT_CHOICE", "帧 token 应为 EFFECT_CHOICE")
	ctx.eq(String(frame.frame_type()), "EFFECT_CHOICE", "持久化类型应为 EFFECT_CHOICE")
	ctx.eq(String(frame.frame_schema()), "EFFECT_CHOICE.v1", "持久化 schema 应为 v1")
	var cursor: Dictionary = frame.cursor_state()
	ctx.eq(String(cursor.get("frame_type", "")), "EFFECT_CHOICE", "游标状态应含 frame_type")
	ctx.eq(String(cursor.get("frame_schema", "")), "EFFECT_CHOICE.v1", "游标状态应含 frame_schema")
	ctx.end_test()


func _test_frame_roundtrip(ctx: RefCounted) -> void:
	ctx.begin_test("DEF-04-B：EFFECT_CHOICE 帧导出／独立重建往返一致")
	var session: RefCounted = F4A.new_session(7930)
	if not Fixture.require_ready(session, ctx, "帧往返用例"):
		ctx.end_test()
		return
	var frame: RefCounted = EffectChoiceFrameScript.new()
	frame.initialize(session.kernel)
	frame.frame_id = 77
	frame.parent_frame_id = 12
	frame.step_cursor = 1
	frame.source_seat_id = 3
	frame.target_seat_ids = [4]
	frame.local = {
		"choice_kind": int(F2Enums.ChoiceKind.CHOOSE_CARDS),
		"seat_id": 4,
		"card_candidates": [11, 12, 13],
		"min_count": 1,
		"max_count": 1,
		"can_pass": false,
		"context": {"reason": "harvest_choose", "pool_id": 5},
		"request_published": true,
	}
	var record: Dictionary = FrameCodec.serialize(frame)
	ctx.eq(String(record.get("frame_type", "")), "EFFECT_CHOICE", "导出应写稳定帧类型")
	ctx.eq(String(record.get("frame_schema", "")), "EFFECT_CHOICE.v1", "导出应写 schema")
	ctx.eq(int(record.get("frame_schema_version", -1)), int(F2Enums.FRAME_SCHEMA_VERSION),
		"导出应写 schema 版本")
	ctx.eq_int_array(Array(record.get("target_seat_ids", [])), [4], "导出应保存目标席位")
	var outcome: Dictionary = FrameCodec.deserialize(record, session.kernel)
	ctx.check(bool(outcome.get("ok", false)), "同类型同 schema 的帧应可重建：%s" % str(outcome.get("error", "")))
	if not bool(outcome.get("ok", false)):
		ctx.end_test()
		return
	var rebuilt: RefCounted = outcome["frame"]
	ctx.eq(int(rebuilt.frame_id), 77, "帧 ID 应往返一致")
	ctx.eq(int(rebuilt.parent_frame_id), 12, "父帧 ID 应往返一致")
	ctx.eq(int(rebuilt.step_cursor), 1, "步骤游标应往返一致")
	ctx.eq(int(rebuilt.source_seat_id), 3, "来源席位应往返一致")
	ctx.eq_int_array(Array(rebuilt.target_seat_ids), [4], "目标席位应往返一致")
	ctx.eq(int(rebuilt.local.get("seat_id", -1)), 4, "局部字段应往返一致")
	ctx.eq_int_array(Array(rebuilt.local.get("card_candidates", [])), [11, 12, 13],
		"候选应往返一致")
	ctx.eq(str(rebuilt.local.get("context", {}).get("reason", "")), "harvest_choose",
		"语义上下文应往返一致")
	ctx.eq(String(rebuilt.frame_type()), "EFFECT_CHOICE", "重建对象应保持独立帧类型")
	ctx.eq(String(rebuilt.step_name()), String(frame.step_name()), "步骤名应往返一致")
	ctx.end_test()


func _test_type_and_schema_rejection(ctx: RefCounted) -> void:
	ctx.begin_test("DEF-04-C：未知类型与 schema 冲突必须拒绝")
	var session: RefCounted = F4A.new_session(7931)
	if not Fixture.require_ready(session, ctx, "帧拒绝用例"):
		ctx.end_test()
		return
	var unknown: Dictionary = FrameCodec.deserialize({
		"frame_type": "MYSTERY", "frame_schema": "MYSTERY.v1", "frame_schema_version": 1,
	}, session.kernel)
	ctx.check(not bool(unknown.get("ok", true)), "未知帧类型必须拒绝")
	ctx.check(unknown.get("frame", null) == null, "拒绝时不得返回帧对象")
	var bad_schema: Dictionary = FrameCodec.deserialize({
		"frame_type": "EFFECT_CHOICE", "frame_schema": "PHASE.v1", "frame_schema_version": 1,
	}, session.kernel)
	ctx.check(not bool(bad_schema.get("ok", true)), "schema 与类型冲突必须拒绝")
	var bad_version: Dictionary = FrameCodec.deserialize({
		"frame_type": "EFFECT_CHOICE", "frame_schema": "EFFECT_CHOICE.v1",
		"frame_schema_version": 99,
	}, session.kernel)
	ctx.check(not bool(bad_version.get("ok", true)), "未支持的 schema 版本必须拒绝")
	ctx.check(FrameCodec.validate_type("EFFECT_CHOICE", "EFFECT_CHOICE.v1") == "",
		"正确组合应通过校验")
	ctx.check(FrameCodec.validate_type("", "") != "", "空类型必须被拒绝")
	ctx.end_test()


func _test_live_state_rejection(ctx: RefCounted) -> void:
	ctx.begin_test("DEF-04-D：含无法重建的活对象状态的帧必须明确拒绝（不伪造状态）")
	var session: RefCounted = F4A.new_session(7932)
	if not Fixture.require_ready(session, ctx, "活对象拒绝用例"):
		ctx.end_test()
		return
	var frame: RefCounted = EffectChoiceFrameScript.new()
	frame.initialize(session.kernel)
	frame.local = {"handler": session.kernel, "note": "live state"}
	var record: Dictionary = FrameCodec.serialize(frame)
	var dropped: Array = Array(record.get("dropped_live_local_keys", []))
	ctx.check(dropped.has("handler"), "导出应显式记录被丢弃的活对象字段")
	ctx.check(not record["local"].has("handler"), "导出不得包含活对象引用")
	var outcome: Dictionary = FrameCodec.deserialize(record, session.kernel)
	ctx.check(not bool(outcome.get("ok", true)), "含活对象状态的帧必须明确拒绝加载")
	ctx.check(outcome.get("frame", null) == null, "拒绝时不得返回半成品帧")
	ctx.end_test()


func _test_all_registered_types_have_schema(ctx: RefCounted) -> void:
	ctx.begin_test("DEF-04-E：白名单内每个帧类型都有 schema 与重建脚本")
	var missing: Array = []
	for token in F2Enums.FRAME_KIND_TOKENS:
		var text := String(token)
		if F2Enums.frame_schema_of(text) == "":
			missing.append("%s:schema" % text)
		if not FrameCodec.FRAME_SCRIPTS.has(text):
			missing.append("%s:script" % text)
	ctx.eq(str(missing), str([]), "所有已登记帧类型都应有 schema 与重建脚本")
	ctx.eq(F2Enums.FRAME_KIND_TOKENS.size(), 14,
		"帧类型 token 表应为 14 项（EFFECT_CHOICE 与 P-009 新增 CHAIN_CONDUCTION）")
	# PLAY 作为出牌阶段帧的独立持久化类型必须存在（否则恢复会把出牌阶段帧当成通用阶段帧）。
	ctx.eq(F2Enums.frame_schema_of("PLAY"), "PLAY.v1", "出牌阶段帧应有独立持久化类型")
	# P-009 / B v1.3.3 15.3：铁索传导批次调度帧为独立持久化类型，追加在既有类型之后。
	ctx.eq(int(F2Enums.FrameKind.CHAIN_CONDUCTION), 13,
		"CHAIN_CONDUCTION 应为追加的第 14 个帧枚举（值 13，不得重排既有 0..12）")
	ctx.eq(F2Enums.frame_schema_of("CHAIN_CONDUCTION"), "CHAIN_CONDUCTION.v1",
		"传导调度帧应有稳定 schema 标识")
	ctx.eq(F2Enums.frame_kind_from_token("CHAIN_CONDUCTION"), 13,
		"CHAIN_CONDUCTION 的 token → 枚举映射应成立")
	ctx.check(FrameCodec.FRAME_SCRIPTS.has("CHAIN_CONDUCTION"),
		"传导调度帧应登记重建脚本")
	ctx.end_test()
