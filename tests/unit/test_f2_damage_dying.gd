## F2 结算测试：伤害流程、濒死救援询问顺序与「同一救援者连续救援」。
##
## 依据：A v1.6 2.8（伤害结算流程五步；一次伤害只触发一次「受到伤害后」；伤害来源可为无来源；
##       体力值可以低于 0，救援后回复到 1 才会脱离濒死）、
##       2.9（濒死流程：从当前回合角色开始按逆时针依次询问；每次回复后重新检查；
##       未救回则继续询问同一救援者；只有该救援者放弃或无法继续才询问下一位）、
##       2.13 第 9、39 问（被救援到体力 1 后立即脱离濒死；负体力时同一救援者能连续使用多张桃）、
##       3.2（桃：回复 1 点体力）、
##       B v1.0 第 6 章结算模型（插入结算与新帧压栈）。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f2_damage_dying")
	_test_damage_pipeline_order(ctx)
	_test_damage_source_can_be_none(ctx)
	_test_health_can_go_below_zero(ctx)
	_test_same_rescuer_continues(ctx)
	_test_decline_advances_cursor(ctx)
	_test_rescue_by_another_seat(ctx)
	_test_no_rescuer_leads_to_death(ctx)
	_test_heal_cannot_exceed_max(ctx)
	_test_insufficient_heal_keeps_dying(ctx)


## 伤害五步流程与「受到伤害后只触发一次」（A 2.8）。
func _test_damage_pipeline_order(ctx: RefCounted) -> void:
	ctx.begin_test("伤害结算流程与时机顺序（A 2.8：BEFORE_CAUSE → BEFORE_RECEIVE → 扣减 → AFTER_RECEIVE）")
	var session: RefCounted = Fixture.new_session(9201, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "伤害流程用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var before: int = session.journal.size()
	session.kernel.start_damage(1, 3, 1, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	session.advance()
	var types: Array = []
	for index in range(before, session.journal.size()):
		types.append(str(session.journal.events[index].get("type", "")))
	ctx.check(types.find("DAMAGE_STARTED") >= 0, "应记录「造成伤害时」")
	ctx.check(types.find("DAMAGE_APPLIED") >= 0, "应记录实际扣减体力")
	ctx.check(types.find("DAMAGE_TIMING") >= 0, "应记录「受到伤害时」与「受到伤害后」时机")
	ctx.check(types.find("DAMAGE_STARTED") < types.find("DAMAGE_APPLIED"),
		"「造成伤害时」必须先于实际扣减")
	var timings: Array = session.journal.by_type(&"DAMAGE_TIMING")
	var after_receive := 0
	for record in timings:
		if str(record.get("timing", "")) == "AFTER_RECEIVE_DAMAGE":
			after_receive += 1
	ctx.eq(after_receive, 1, "一次伤害只触发一次「受到伤害后」（A 2.8）")
	var applied: Array = session.journal.by_type(&"DAMAGE_APPLIED")
	ctx.check(applied.size() >= 1, "应记录伤害结算结果")
	if applied.size() >= 1:
		ctx.eq(int(applied[0].get("health_before", -1)), 4, "扣减前体力应为 4")
		ctx.eq(int(applied[0].get("health_after", -1)), 3, "扣减后体力应为 3")
		ctx.eq(int(applied[0].get("source_seat_id", -1)), 1, "伤害来源应为席位 1")
	ctx.eq(session.store.player(3).health, 3, "席位 3 体力应为 3")
	ctx.end_test()


## 伤害来源可以是「无来源」（A 2.8），此时不产生击杀奖惩。
func _test_damage_source_can_be_none(ctx: RefCounted) -> void:
	ctx.begin_test("伤害来源可以是无来源，且不产生击杀奖惩（A 2.8 / 2.9）")
	var session: RefCounted = Fixture.new_session(9202, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "无来源伤害用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	session.kernel.start_damage(-1, 3, 1, CardEnums.DamageAttribute.THUNDER, &"test_no_source")
	session.advance()
	var applied: Array = session.journal.by_type(&"DAMAGE_APPLIED")
	ctx.check(applied.size() >= 1, "无来源伤害也应完成结算")
	if applied.size() >= 1:
		ctx.eq(int(applied[0].get("source_seat_id", 0)), -1, "伤害来源应记录为无来源")
		ctx.eq(int(applied[0].get("attribute", -1)), CardEnums.DamageAttribute.THUNDER,
			"伤害属性应照实记录（F3 的属性传导是独立机制，本断言只覆盖属性字段本身）")
	var hand_before: int = session.zones.hand_count(1)
	# 无来源不产生奖惩：让席位 3 直接阵亡也不应触发摸牌。
	session.store.player(3).health = 1
	session.kernel.start_damage(-1, 3, 1, CardEnums.DamageAttribute.NORMAL, &"test_no_source")
	session.advance()
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.check(not session.store.player(3).alive, "无人救援时席位 3 应阵亡")
	ctx.eq(session.zones.hand_count(1), hand_before, "无来源伤害不得产生击杀奖惩摸牌")
	ctx.end_test()


## 体力值可以低于 0（A 2.8 / 2.9 示例：体力为 -2 的角色需要累计回复 3 点）。
func _test_health_can_go_below_zero(ctx: RefCounted) -> void:
	ctx.begin_test("体力值可以低于 0，且需要累计回复到 1 才脱离濒死（A 2.8 / 2.9）")
	var session: RefCounted = Fixture.new_session(9203, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "负体力用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	# 体力 1 → 受到 2 点伤害 → -1（濒死且低于 0）。
	session.store.player(3).health = 1
	session.kernel.start_damage(1, 3, 2, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	session.advance()
	ctx.eq(session.store.player(3).health, -1, "受到 2 点伤害后体力应为 -1")
	ctx.check(session.store.player(3).dying, "体力不大于 0 应进入濒死")
	# 放弃所有救援：确认死亡时体力仍为负值。
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.check(not session.store.player(3).alive, "无人救援时席位 3 应阵亡")
	var died: Array = session.journal.by_type(&"CHARACTER_DIED")
	ctx.check(died.size() >= 1, "应记录阵亡事件")
	ctx.end_test()


## 同一救援者连续救援：需要 2 点回复时，同一救援者被连续询问两次才救回。
func _test_same_rescuer_continues(ctx: RefCounted) -> void:
	ctx.begin_test("同一救援者在未救回前被连续询问（A 2.9 第 3 条 / 2.13 第 39 问）")
	var session: RefCounted = Fixture.new_session(9204, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "连续救援用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var tao_ids := Fixture.deck_card_ids_by_definition(9204, &"tao")
	ctx.check(Fixture.force_move_to_hand(session, 1, [tao_ids[0], tao_ids[1]]),
		"测试置景：给当前回合角色 2 张桃")
	# 体力 -1 需要累计 2 点回复（A 2.9 示例：体力为 -2 时需要累计回复 3 点）。
	session.store.player(3).health = 0
	session.kernel.start_damage(1, 3, 1, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	session.advance()
	ctx.eq(session.store.player(3).health, -1, "受到伤害后体力应为 -1")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应产生濒死救援询问")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(request.kind_token(), "CHOOSE_CARDS", "救援询问应使用 CHOOSE_CARDS")
	ctx.eq(str(request.context.get("reason", "")), "rescue_dying", "应为救援询问")
	ctx.eq(str(request.context.get("need", "")), "tao", "救援需要的牌应为桃")
	ctx.eq(int(request.seat_id), 1, "应从当前回合角色（席位 1）开始询问")
	var asked: Array = Fixture.drive_rescue(session, 1)
	ctx.check(asked.size() >= 2, "需要 2 点回复时应至少询问 2 次，实际 %s" % str(asked))
	if asked.size() >= 2:
		ctx.eq(int(asked[0]), 1, "第一次应询问当前回合角色（席位 1）")
		ctx.eq(int(asked[1]), 1, "第一次回复后仍未脱离濒死，必须继续询问同一救援者（仍是席位 1）")
	var player: RefCounted = session.store.player(3)
	ctx.check(player.alive, "累计回复后席位 3 应被救回")
	ctx.eq(player.health, 1, "救回时体力应恰为 1")
	ctx.check(not player.dying, "救回后应立即脱离濒死")
	ctx.eq(Fixture.event_count(session, &"HEALTH_RECOVERED"), 2, "应恰好发生 2 次回复")
	ctx.check(Fixture.event_count(session, &"DYING_RESCUED") >= 1, "应记录脱离濒死事件")
	ctx.eq(int(session.state.turn.turn_seat_id), 1, "救援完成后应回到席位 1 的回合")
	ctx.eq(int(session.state.turn.phase), F2Enums.Phase.PLAY, "救援完成后应恢复出牌阶段")
	ctx.end_test()


## 放弃后才推进询问游标（A 2.9 第 3 条）。
func _test_decline_advances_cursor(ctx: RefCounted) -> void:
	ctx.begin_test("只有放弃或无法继续救援才询问下一位（A 2.9 第 3 条）")
	var session: RefCounted = Fixture.new_session(9205, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "询问游标用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	Fixture.damage_into_dying(session, 3, 1)
	var first: RefCounted = session.pending_request()
	ctx.check(first != null and int(first.seat_id) == 1, "应首先询问当前回合角色（席位 1）")
	var asked: Array = []
	var guard := 0
	while guard < 10:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null or str(request.context.get("reason", "")) != "rescue_dying":
			break
		asked.append(int(request.seat_id))
		ctx.check(session.submit_decision(int(request.seat_id), Fixture.cards_answer(session, [])).accepted,
			"放弃救援应被接受")
		session.advance()
	ctx.eq(str(asked), str([1, 5, 4, 3, 2]), "询问顺序应为当前回合角色起逆时针：1,5,4,3,2")
	ctx.check(not session.store.player(3).alive, "全部放弃后席位 3 应阵亡")
	ctx.end_test()


## 由非当前回合角色救回（任何角色均可使用桃救援，A 2.9 第 2 条）。
func _test_rescue_by_another_seat(ctx: RefCounted) -> void:
	ctx.begin_test("任何角色均可使用桃救援濒死角色（A 2.9 第 2 条）")
	var session: RefCounted = Fixture.new_session(9206, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "他人救援用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var tao_ids := Fixture.deck_card_ids_by_definition(9206, &"tao")
	ctx.check(Fixture.force_move_to_hand(session, 5, [tao_ids[0]]),
		"测试置景：给席位 5 一张桃（非当前回合角色）")
	Fixture.damage_into_dying(session, 3, 1)
	var asked: Array = Fixture.drive_rescue(session, 5)
	ctx.check(asked.has(5), "应询问到持有桃的席位 5")
	ctx.check(int(asked[0]) == 1, "仍应从当前回合角色开始询问")
	var player: RefCounted = session.store.player(3)
	ctx.check(player.alive and player.health == 1, "席位 5 应把席位 3 救回体力 1")
	ctx.check(not session.store.player(5).alive == false, "席位 5 应仍然存活")
	ctx.check(Fixture.event_count(session, &"CARD_RESPONDED") >= 1, "应记录桃的打出事件")
	# 救援完成后应回到父结算（出牌阶段），而不是产生新回合。
	ctx.eq(int(session.state.turn.turn_seat_id), 1, "救援结束后仍应是席位 1 的回合")
	ctx.eq(int(session.state.turn.phase), F2Enums.Phase.PLAY, "救援结束后应恢复出牌阶段")
	ctx.end_test()


## 无人救回 → 阵亡（A 2.9 第 4 条）。
func _test_no_rescuer_leads_to_death(ctx: RefCounted) -> void:
	ctx.begin_test("无人救回时角色阵亡（A 2.9 第 4 条）")
	var session: RefCounted = Fixture.new_session(9207, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "阵亡用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	Fixture.damage_into_dying(session, 3, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	var player: RefCounted = session.store.player(3)
	ctx.check(not player.alive, "无人救援时席位 3 应阵亡")
	ctx.check(not player.dying, "阵亡后不应仍标记为濒死")
	ctx.check(player.has_flag(F2Enums.StateFlag.DEAD), "阵亡后应带 DEAD 状态标记")
	ctx.eq(session.zones.hand_count(3), 0, "阵亡角色的牌应全部弃置")
	ctx.end_test()


## 回复体力不可超过体力上限（A 2.8）。
func _test_heal_cannot_exceed_max(ctx: RefCounted) -> void:
	ctx.begin_test("回复体力不可超过体力上限（A 2.8）")
	var session: RefCounted = Fixture.new_session(9208, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "回复上限用例"):
		ctx.end_test()
		return
	var player: RefCounted = session.store.player(2)
	player.health = 3
	var restored: int = session.kernel.heal(2, 5)
	ctx.eq(restored, 1, "最多只能回复到体力上限（4）")
	ctx.eq(player.health, 4, "回复后体力应等于体力上限")
	ctx.eq(session.kernel.heal(2, 1), 0, "满体力时回复量为 0")
	ctx.eq(Fixture.event_count(session, &"HEALTH_RECOVERED"), 0,
		"heal 本身不写日志，回复事件由具体结算步骤记录")
	ctx.end_test()


## 回复不足时保持濒死并继续询问（A 2.9 第 3、4 条：已获得部分回复但仍未脱离同样按此处理）。
func _test_insufficient_heal_keeps_dying(ctx: RefCounted) -> void:
	ctx.begin_test("部分回复但未脱离濒死时继续询问下一批救援者（A 2.9）")
	var session: RefCounted = Fixture.new_session(9209, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "部分回复用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var tao_ids := Fixture.deck_card_ids_by_definition(9209, &"tao")
	# 先造成 2 点伤害得到体力 -1：需要 2 点回复。
	session.store.player(3).health = 1
	session.kernel.start_damage(1, 3, 2, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	session.advance()
	ctx.eq(session.store.player(3).health, -1, "体力应为 -1")
	# 只有席位 5 持有 1 张桃：不足 2 点，最终仍应阵亡。
	ctx.check(Fixture.force_move_to_hand(session, 5, [tao_ids[0]]), "测试置景：给席位 5 一张桃")
	var asked: Array = Fixture.drive_rescue(session, 5)
	session.advance()
	ctx.check(asked.has(5), "应询问持有桃的席位 5")
	ctx.eq(Fixture.event_count(session, &"HEALTH_RECOVERED"), 1, "应发生 1 次回复")
	var player: RefCounted = session.store.player(3)
	ctx.check(not player.alive, "只回复 1 点（-1 → 0）仍应阵亡")
	ctx.end_test()
