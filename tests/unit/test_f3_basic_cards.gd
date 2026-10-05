## F3 基本牌测试（杀／火杀／雷杀／闪／桃／酒）—— 正常结算、边界、嵌套结算三类覆盖。
##
## 依据：A v1.8 3.2（杀／火杀／雷杀／闪／桃／酒全部基本牌）／2.6（使用与打出的严格区分：
##       闪只能被动打出）／2.7（距离与攻击范围）／2.8（伤害属性与结算流程）／
##       2.9（濒死救援：任何角色可用桃，本人可用桃或酒自救）／2.11（属性伤害铁索传导）／
##       2.12（插入结算与后进先出）；B v1.2 14.2（酒的两模式与额度）；
##       P-007 v1.1 变更 1／变更 3；CONF-F3-002（增伤每回合 1 次、自救不限次数）。
##
## 覆盖牌名（6 个基本牌名）：
##   正常：sha（杀）、shan（闪）、huosha（火杀）、leisha（雷杀）、tao（桃）、jiu（酒）
##   边界：sha（距离／次数／不能指定自己）、shan（不可主动使用）、tao（满体力非法／回复封顶）、
##         jiu（增伤每回合 1 次）、leisha（黑色雷杀被仁王盾免疫——仅作属性边界）
##   嵌套：sha（青龙偃月刀继续杀）、sha+tao（伤害→濒死→救援插入恢复）、huosha（铁索传导）
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f3_basic_cards")
	_test_sha_dodge_and_hit(ctx)
	_test_fire_and_thunder_slash(ctx)
	_test_fire_slash_chain_conduction(ctx)
	_test_thunder_slash_black_vs_renwangdun(ctx)
	_test_sha_boundary_distance_count_self(ctx)
	_test_shan_boundary_no_active_use(ctx)
	_test_tao_normal_and_boundary(ctx)
	_test_tao_play_self_only(ctx)
	_test_jiu_boost_normal_and_boundary(ctx)
	_test_jiu_boost_damage_increment(ctx)
	_test_sha_dodge_qinglong_nested(ctx)
	_test_sha_dying_rescue_nested(ctx)


## 正常结算：杀被闪抵消不造成伤害；未打出闪则造成 1 点普通伤害（A 3.2 / 2.6）。
## 覆盖牌名：sha（杀，正常）、shan（闪，正常——只能作为响应打出并进入弃牌堆）。
func _test_sha_dodge_and_hit(ctx: RefCounted) -> void:
	ctx.begin_test("正常：杀→闪抵消无伤害；杀→未闪造成 1 点普通伤害（A 3.2 / 2.6）")
	var dodged: RefCounted = Fixture.new_session(7301)
	if not Fixture.require_ready(dodged, ctx, "杀闪用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(dodged, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(dodged, 2, [Fixture.C_SHAN_HEART]), "测试置景：席位 2 持闪")
	ctx.check(Fixture.advance_to_play(dodged), "应能推进到出牌阶段")
	var use: RefCounted = Fixture.use_card(dodged, 1, Fixture.C_SHA_BLACK, [2])
	ctx.check(use.accepted, "使用杀应被接受：%s" % use.message)
	dodged.advance()
	var request: RefCounted = dodged.pending_request()
	ctx.check(request != null and int(request.seat_id) == 2,
		"应询问席位 2 是否打出闪")
	ctx.check(request != null and str(request.context.get("reason", "")) == "slash_target_response",
		"闪响应询问的原因应为 slash_target_response（A 2.6）")
	ctx.check(Fixture.cards_request(dodged, 2, [Fixture.C_SHAN_HEART]).accepted, "打出闪应被接受")
	dodged.advance()
	ctx.eq(int(dodged.store.player(2).health), 4, "杀被闪抵消后席位 2 不应失去体力")
	ctx.eq(Fixture.event_count(dodged, EventJournalScript.EVENT_SLASH_DODGED), 1,
		"应记录一次杀被闪抵消")
	ctx.eq(Fixture.event_count(dodged, EventJournalScript.EVENT_DAMAGE_APPLIED), 0,
		"被闪抵消的杀不产生伤害事件")
	ctx.check(String(Fixture.zone_of(dodged, Fixture.C_SHAN_HEART)) == "zone:discard_pile",
		"打出的闪结算后应进入弃牌堆（A 2.6）")
	ctx.check(String(Fixture.zone_of(dodged, Fixture.C_SHA_BLACK)) == "zone:discard_pile",
		"被闪抵消的杀结算后应进入弃牌堆（A 2.6 第 6 步）")

	var hit: RefCounted = Fixture.new_session(7302)
	if not Fixture.require_ready(hit, ctx, "杀命中用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(hit, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.advance_to_play(hit), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(hit, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	hit.advance()
	ctx.check(Fixture.cards_request(hit, 2, []).accepted, "放弃打出闪应被接受")
	hit.advance()
	ctx.eq(int(hit.store.player(2).health), 3, "未打出闪应受到 1 点伤害")
	var applied: Array = Fixture.events(hit, EventJournalScript.EVENT_DAMAGE_APPLIED)
	ctx.eq(applied.size(), 1, "应恰好记录一次伤害结算")
	if applied.size() == 1:
		var record: Dictionary = applied[0]
		ctx.eq(int(record.get("amount", -1)), 1, "杀的基础伤害应为 1（A 3.2）")
		ctx.eq(int(record.get("attribute", -1)), CardEnums.DamageAttribute.NORMAL,
			"普通杀的伤害属性应为普通（A 2.8）")
		ctx.eq(int(record.get("source_seat_id", -1)), 1, "伤害来源应为使用者（A 2.8）")
	ctx.end_test()


## 正常结算：火杀造成火焰伤害、雷杀造成雷电伤害（A 3.2：属性由牌面决定）。
## 覆盖牌名：huosha（火杀，正常）、leisha（雷杀，正常）。
func _test_fire_and_thunder_slash(ctx: RefCounted) -> void:
	ctx.begin_test("正常：火杀／雷杀分别造成火焰／雷电伤害（A 3.2 / 2.8）")
	var cases := [
		{"seed": 7311, "card_id": 52, "attribute": CardEnums.DamageAttribute.FIRE, "label": "火杀"},
		{"seed": 7312, "card_id": 13, "attribute": CardEnums.DamageAttribute.THUNDER, "label": "雷杀"},
	]
	for entry in cases:
		var item: Dictionary = entry
		var session: RefCounted = Fixture.new_session(int(item["seed"]))
		if not Fixture.require_ready(session, ctx, "%s 用例" % str(item["label"])):
			continue
		ctx.check(Fixture.give(session, 1, [int(item["card_id"])]),
			"测试置景：%s 放入席位 1 手牌" % str(item["label"]))
		ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
		ctx.check(Fixture.use_card(session, 1, int(item["card_id"]), [2]).accepted,
			"%s 使用应被接受" % str(item["label"]))
		session.advance()
		ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
		session.advance()
		var applied: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED)
		ctx.eq(applied.size(), 1, "%s 应记录一次伤害" % str(item["label"]))
		if applied.size() == 1:
			ctx.eq(int((applied[0] as Dictionary).get("attribute", -1)), int(item["attribute"]),
				"%s 的伤害属性应与牌面一致（A 3.2）" % str(item["label"]))
		ctx.eq(int(session.store.player(2).health), 3, "%s 命中应造成 1 点伤害" % str(item["label"]))
	ctx.end_test()


## 嵌套结算：火焰属性伤害结算完毕后传导给其他横置角色并各自重置（A 2.11 / 2.13 第 14 问）。
## 覆盖牌名：huosha（火杀，嵌套：属性伤害→铁索传导的插入结算）。
func _test_fire_slash_chain_conduction(ctx: RefCounted) -> void:
	ctx.begin_test("嵌套：火杀的属性伤害传导给其他横置角色并各自重置（A 2.11 / T7）")
	var session: RefCounted = Fixture.new_session(7321)
	if not Fixture.require_ready(session, ctx, "铁索传导用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [52]), "测试置景：席位 1 持火杀")
	Fixture.set_chained(session, 2, true)
	Fixture.set_chained(session, 5, true)
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, 52, [2]).accepted, "对席位 2 使用火杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "席位 2 放弃闪应被接受")
	session.advance()
	ctx.eq(int(session.store.player(2).health), 3, "席位 2 应受到 1 点火焰伤害")
	ctx.eq(int(session.store.player(5).health), 3, "席位 5（横置）应被传导 1 点同属性伤害")
	ctx.check(not session.store.player(2).has_flag(F2Enums.StateFlag.CHAINED),
		"受到属性伤害的席位 2 应重置（A 2.11）")
	ctx.check(not session.store.player(5).has_flag(F2Enums.StateFlag.CHAINED),
		"被传导的席位 5 也应重置（A 2.11）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 2,
		"原伤害与传导伤害应各记录一次")
	var conduction: Array = Fixture.actions(session, "chain_conduction")
	ctx.eq(conduction.size(), 1, "应记录一次铁索传导")
	if conduction.size() == 1:
		# P-009 / B v1.3.3 15.3：批次启动事件只记录「批次 + 计划检查环」，不预报任何座位已完成；
		# 实际受传导席位由逐席的真实完成记录（chain_child_completed / chain_seat_checked）表达。
		ctx.eq(str((conduction[0] as Dictionary).get("planned_seat_ids", [])), str([1, 5, 4, 3, 2]),
			"计划检查环应为当前回合角色（席位 1）起的完整逆时针环 [1,5,4,3,2]")
		ctx.eq(int((conduction[0] as Dictionary).get("anchor_seat_id", -1)), 1,
			"批次锚点应为当前回合角色席位 1 的原席位")
		var damaged_seats: Array = []
		for record in Fixture.actions(session, "chain_seat_checked"):
			if str((record as Dictionary).get("result", "")) == "damaged":
				damaged_seats.append(int((record as Dictionary).get("seat_id", -1)))
		ctx.eq(str(damaged_seats), str([5]), "真实受到传导伤害的席位应恰为席位 5（与实际受伤记录一致）")
		ctx.eq(int((conduction[0] as Dictionary).get("amount", -1)), 1,
			"传导伤害数值应与原伤害相同（A 2.13 第 14 问）")
	ctx.end_test()


## 边界：黑色雷杀同样被仁王盾免疫（A 3.5.2：仁王盾对黑色的杀有效，与伤害属性无关）。
## 覆盖牌名：leisha（雷杀，边界：黑色杀被防具免疫）。
func _test_thunder_slash_black_vs_renwangdun(ctx: RefCounted) -> void:
	ctx.begin_test("边界：黑色雷杀被仁王盾免疫，不造成伤害（A 3.5.2）")
	var session: RefCounted = Fixture.new_session(7331)
	if not Fixture.require_ready(session, ctx, "雷杀防具边界用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [13]), "测试置景：席位 1 持黑桃 4 雷杀")
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_RENWANG).ok,
		"测试置景：席位 2 装备仁王盾")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, 13, [2]).accepted, "使用雷杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.eq(int(session.store.player(2).health), 4, "黑色杀被仁王盾完全防止，不应失去体力")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 0,
		"伤害被完全防止时不进入扣减体力步骤（A 2.8 / 2.13 第 13 问）")
	var timing: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_TIMING)
	var prevented := false
	for record in timing:
		if bool((record as Dictionary).get("prevented", false)):
			prevented = true
	ctx.check(prevented, "应记录伤害被防止的时机事件")
	ctx.end_test()


## 边界：杀的距离／次数限制与不能指定自己（A 2.7 / 2.6 次数限制 / 2.13 第 3、22 问）。
## 覆盖牌名：sha（杀，边界）。
func _test_sha_boundary_distance_count_self(ctx: RefCounted) -> void:
	ctx.begin_test("边界：杀受距离与每回合次数限制且不能指定自己（A 2.7 / 2.6 / 2.13）")
	var session: RefCounted = Fixture.new_session(7341)
	if not Fixture.require_ready(session, ctx, "杀边界用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK, 23]), "测试置景：席位 1 持两张杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var targets: Array = session.kernel.action_validator().legal_targets(
		1, Fixture.C_SHA_BLACK, F2Enums.ActionKind.USE_CARD
	)
	ctx.eq(str(targets), str([2, 5]), "无武器时杀只能指定距离 1 的席位 2 与 5（A 2.7）")
	var out_of_range: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [3])
	ctx.check(not out_of_range.accepted, "超出攻击范围的目标应被拒绝")
	var self_target: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [1])
	ctx.check(not self_target.accepted, "杀不能指定自己（A 2.13 第 22 问）")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "合法使用杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.eq(int(session.state.turn.slash_used_this_turn), 1, "使用一次杀后次数应为 1")
	var second: RefCounted = Fixture.use_card(session, 1, 23, [2])
	ctx.check(not second.accepted, "同一回合第二次使用杀应被拒绝（A 2.6 次数限制）")
	ctx.eq(int(session.state.turn.slash_used_this_turn), 1, "被拒绝的第二次杀不得改变次数")
	ctx.end_test()


## 边界：闪只能被动打出，不产生主动使用动作（A 2.6 / 2.13 第 2 问）。
## 覆盖牌名：shan（闪，边界）。
func _test_shan_boundary_no_active_use(ctx: RefCounted) -> void:
	ctx.begin_test("边界：闪只能被动打出，不产生主动使用动作（A 2.6 / 2.13 第 2 问）")
	var session: RefCounted = Fixture.new_session(7351)
	if not Fixture.require_ready(session, ctx, "闪边界用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHAN_HEART]), "测试置景：席位 1 持闪")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var request: RefCounted = Fixture.play_request(session)
	ctx.check(request != null, "应存在出牌阶段请求")
	if request != null:
		ctx.check(not request.card_candidates.has(Fixture.C_SHAN_HEART),
			"闪不应出现在出牌阶段的候选牌中（无主动使用动作）")
	var targets: Array = session.kernel.action_validator().legal_targets(
		1, Fixture.C_SHAN_HEART, F2Enums.ActionKind.USE_CARD
	)
	ctx.eq(targets.size(), 0, "闪的 target_rule.kind=none，不产生合法使用目标")
	var rejected: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHAN_HEART, [])
	ctx.check(not rejected.accepted, "主动使用闪应被拒绝")
	ctx.end_test()


## 正常＋边界：桃回复 1 点体力且不超过体力上限；满体力时不是合法目标（A 3.2 / 2.13 第 1 问）。
## 覆盖牌名：tao（桃，正常＋边界）。
func _test_tao_normal_and_boundary(ctx: RefCounted) -> void:
	ctx.begin_test("正常＋边界：桃回复 1 点且封顶；满体力不可使用（A 3.2 / 2.13 第 1 问）")
	var session: RefCounted = Fixture.new_session(7361)
	if not Fixture.require_ready(session, ctx, "桃正常用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_TAO_HEART]), "测试置景：席位 1 持桃")
	Fixture.set_health(session, 1, 3)
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_TAO_HEART, [1]).accepted, "对已受伤的自己使用桃应被接受")
	session.advance()
	ctx.eq(int(session.store.player(1).health), 4, "桃应回复 1 点体力")
	var recovered: Array = Fixture.events(session, EventJournalScript.EVENT_HEALTH_RECOVERED)
	ctx.check(recovered.size() >= 1, "应记录体力回复事件")
	if recovered.size() >= 1:
		ctx.eq(str((recovered[0] as Dictionary).get("cause", "")), "card_tao",
			"回复来源应标记为桃")

	var capped: RefCounted = Fixture.new_session(7362)
	if not Fixture.require_ready(capped, ctx, "桃封顶用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(capped, 1, [Fixture.C_TAO_HEART]), "测试置景：席位 1 持桃")
	Fixture.set_health(capped, 1, 4)
	ctx.check(Fixture.advance_to_play(capped), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(capped, 1, Fixture.C_TAO_HEART, [1]).accepted, "桃使用应被接受")
	capped.advance()
	ctx.eq(int(capped.store.player(1).health), 5, "体力上限为 5 时桃应回复到 5 且不溢出")
	var full: RefCounted = Fixture.new_session(7363)
	if not Fixture.require_ready(full, ctx, "满体力桃用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(full, 1, [Fixture.C_TAO_HEART]), "测试置景：席位 1 持桃")
	ctx.check(Fixture.advance_to_play(full), "应能推进到出牌阶段")
	var legal: Array = full.kernel.action_validator().legal_targets(
		1, Fixture.C_TAO_HEART, F2Enums.ActionKind.USE_CARD
	)
	ctx.eq(legal.size(), 0, "满体力角色不是桃的合法目标（target_rule.requires=wounded）")
	ctx.check(not Fixture.use_card(full, 1, Fixture.C_TAO_HEART, [1]).accepted,
		"对满体力角色使用桃应被拒绝")
	ctx.end_test()


## P-010：正常出牌只能对受伤的自己使用桃，拒绝他人目标时保持状态原子性。
func _test_tao_play_self_only(ctx: RefCounted) -> void:
	ctx.begin_test("桃出牌仅限自己：他人受伤不生成目标，非法提交不改变状态（P-010）")
	var session: RefCounted = Fixture.new_session(7364)
	if not Fixture.require_ready(session, ctx, "桃仅限自己用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_TAO_HEART]), "测试置景：席位 1 持桃")
	Fixture.set_health(session, 1, 3)
	Fixture.set_health(session, 2, 2)
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var validator: RefCounted = session.kernel.action_validator()
	ctx.eq(validator.legal_targets(1, Fixture.C_TAO_HEART, F2Enums.ActionKind.USE_CARD),
		[1], "自己与他人均受伤时，桃的唯一合法目标是自己")
	var request: RefCounted = session.pending_request()
	var revision_before: int = int(session.state.revision)
	var journal_before: int = session.journal.size()
	ctx.check(not Fixture.use_card(session, 1, Fixture.C_TAO_HEART, [2]).accepted,
		"出牌阶段向受伤他人使用桃必须被拒绝")
	ctx.eq(int(session.state.revision), revision_before, "非法桃不改变状态修订号")
	ctx.eq(session.journal.size(), journal_before, "非法桃不写入事件日志")
	ctx.check(session.pending_request() == request, "非法提交保留原请求，可继续选择")
	ctx.eq(session.store.card(Fixture.C_TAO_HEART).current_zone_id,
		session.store.player(1).hand_zone_id, "非法桃仍留在使用者手牌中")
	ctx.eq(int(session.store.player(2).health), 2, "非法桃不回复他人体力")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_TAO_HEART, [1]).accepted,
		"拒绝后仍可向受伤的自己使用桃")
	session.advance()
	ctx.eq(int(session.store.player(1).health), 4, "自己使用桃回复 1 点体力")
	ctx.eq(int(session.store.player(2).health), 2, "自用桃不影响他人")
	var full: RefCounted = Fixture.new_session(7365)
	if not Fixture.require_ready(full, ctx, "自己满体力他人受伤用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(full, 1, [Fixture.C_TAO_HEART]), "测试置景：满体力席位 1 持桃")
	Fixture.set_health(full, 2, 2)
	ctx.check(Fixture.advance_to_play(full), "应能推进到出牌阶段")
	ctx.eq(full.kernel.action_validator().legal_targets(
		1, Fixture.C_TAO_HEART, F2Enums.ActionKind.USE_CARD), [],
		"自己满体力时，即使他人受伤也没有桃目标")
	ctx.check(not full.pending_request().card_candidates.has(Fixture.C_TAO_HEART),
		"自己满体力时，桃不得出现在出牌候选中")
	ctx.end_test()


## 正常＋边界：出牌阶段的酒只设置增伤标记、不回复体力，且每回合限 1 次。
## （A v1.8 3.2 / B v1.2 14.2 / P-007 v1.1 变更 1）。
func _test_jiu_boost_normal_and_boundary(ctx: RefCounted) -> void:
	ctx.begin_test("正常＋边界：酒增伤不回复体力且每回合限 1 次（A 3.2 / B 14.2）")
	var session: RefCounted = Fixture.new_session(7371)
	if not Fixture.require_ready(session, ctx, "酒增伤用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIU_A, Fixture.C_JIU_B]),
		"测试置景：席位 1 持两张酒")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var before: int = session.store.player(1).health
	ctx.check(Fixture.use_card(session, 1, Fixture.C_JIU_A, [1]).accepted, "出牌阶段使用酒应被接受")
	session.advance()
	ctx.eq(int(session.store.player(1).health), before, "出牌阶段的酒不回复体力（P-007 变更 1 第 3 条）")
	ctx.check(session.kernel.jiu_boost_used(1), "应记录本回合已使用增伤酒")
	ctx.check(session.kernel.jiu_boost_pending(1), "应设置增伤标记等待下一张杀消耗")
	ctx.check(Fixture.actions(session, "wine_damage_boost").size() >= 1, "应记录增伤酒事件")
	var second: RefCounted = Fixture.use_card(session, 1, Fixture.C_JIU_B, [1])
	ctx.check(not second.accepted, "同一回合第二次增伤酒应被拒绝（B 14.2）")
	ctx.check(session.kernel.jiu_boost_used(1), "被拒绝的第二次增伤酒不得改变计数")
	ctx.end_test()


## 规范断言：增伤的下一张杀伤害 +1（A v1.8 3.2 / B v1.2 14.2 / CONF-F3-002）。
## 覆盖牌名：jiu（酒，与杀联动的正常路径）。
## 本用例守护该条文（引擎已实现）：增伤标记必须换算进下一张杀的伤害数值。
func _test_jiu_boost_damage_increment(ctx: RefCounted) -> void:
	ctx.begin_test("正常：增伤酒后下一张杀的伤害 +1（A 3.2 / B 14.2 / CONF-F3-002）")
	var session: RefCounted = Fixture.new_session(7381)
	if not Fixture.require_ready(session, ctx, "酒增伤数值用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIU_A, Fixture.C_SHA_BLACK]),
		"测试置景：席位 1 持酒与杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_JIU_A, [1]).accepted, "使用增伤酒应被接受")
	session.advance()
	ctx.check(session.kernel.jiu_boost_pending(1), "增伤标记应已生效")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.check(not session.kernel.jiu_boost_pending(1), "使用杀后增伤标记应被消耗")
	var applied: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED)
	ctx.eq(applied.size(), 1, "应记录一次伤害")
	if applied.size() == 1:
		ctx.eq(int((applied[0] as Dictionary).get("amount", -1)), 2,
			"增伤标记生效时杀的伤害应为 1+1=2（A 3.2 / B 14.2）")
	ctx.eq(int(session.store.player(2).health), 2, "席位 2 应失去 2 点体力")
	ctx.end_test()


## 嵌套结算：杀被闪抵消后青龙偃月刀可继续使用一张杀，内层杀先完整结算（A 3.5.1 / 2.12）。
## 覆盖牌名：sha（杀，嵌套）、（同时覆盖装备牌 qinglongyanyuedao 的时机效果）。
func _test_sha_dodge_qinglong_nested(ctx: RefCounted) -> void:
	ctx.begin_test("嵌套：闪抵消后青龙偃月刀继续使用杀，内层杀先完整结算（A 3.5.1 / 2.12）")
	var session: RefCounted = Fixture.new_session(7391)
	if not Fixture.require_ready(session, ctx, "青龙偃月刀嵌套用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK, 23]), "测试置景：席位 1 持两张杀")
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_QINGLONG).ok,
		"测试置景：席位 1 装备青龙偃月刀")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHAN_HEART]), "测试置景：席位 2 持闪")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHAN_HEART]).accepted, "打出闪应被接受")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and str(request.context.get("reason", "")) == "qinglong_continue_slash",
		"闪抵消后应询问是否继续使用杀（A 3.5.1）")
	if request == null:
		ctx.end_test()
		return
	ctx.check(Fixture.cards_request(session, 1, [23]).accepted, "继续使用第二张杀应被接受")
	session.advance()
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_SLASH_STARTED), 2,
		"内层杀应作为新的杀结算帧开始（A 2.12 后进先出）")
	var inner: RefCounted = session.pending_request()
	ctx.check(inner != null and int(inner.seat_id) == 2, "内层杀应重新询问席位 2 打出闪")
	if inner != null:
		ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.eq(int(session.store.player(2).health), 3, "内层杀未被闪抵消应造成 1 点伤害")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_SLASH_DODGED), 1,
		"只有第一张杀被闪抵消")
	ctx.end_test()


## 嵌套结算：杀→伤害→濒死→救援插入→恢复父结算（A 2.9 / 2.12 T1）。
## 覆盖牌名：sha（杀，嵌套）、tao（桃，嵌套：救援插入结算中使用桃）。
func _test_sha_dying_rescue_nested(ctx: RefCounted) -> void:
	ctx.begin_test("嵌套：杀造成濒死后桃救援插入并恢复父结算（A 2.9 / 2.12）")
	var session: RefCounted = Fixture.new_session(7401)
	if not Fixture.require_ready(session, ctx, "濒死救援嵌套用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(session, 2, [Fixture.C_TAO_HEART]), "测试置景：席位 2 持桃（自救）")
	Fixture.set_health(session, 2, 1)
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	var result: Dictionary = Fixture.auto(session, {
		"rescue_plan": [{"seat": 2, "card_id": Fixture.C_TAO_HEART}],
		"stop_at_turn": 2,
	})
	var asks: Array = result["asks"]
	ctx.eq(str(Fixture.ask_seats(asks, "rescue_dying")), str([1, 5, 4, 3, 2]),
		"救援应从当前回合角色起逆时针依次询问（A 2.9 第 2 条）")
	ctx.check(session.store.player(2).alive, "席位 2 应被救回")
	ctx.eq(int(session.store.player(2).health), 1, "使用桃后席位 2 的体力应为 1")
	ctx.check(not session.store.player(2).dying, "脱离濒死后 dying 标记应清除")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DYING_STARTED), 1,
		"应记录一次濒死开始")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DYING_RESCUED), 1,
		"应记录一次濒死被救回")
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "驱动应停在进入下一回合的第一个请求")
	ctx.end_test()
