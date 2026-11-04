## F2 结算测试：死亡结算顺序、击杀奖惩与经典身份局胜负策略。
##
## 依据：A v1.6 2.9（死亡结算顺序六步：阵亡并翻开身份牌 → 阵亡时技能 → 击杀奖惩 →
##       弃置阵亡角色所有牌 → 检查胜负 → 继续未完成的结算）、
##       2.3（胜负判定时机：完成阵亡结算后立即判定一次；E1/E2 与四行判定表；
##       胜利结算输出：获胜阵营、存活成员、全员身份揭示、原因编号）、
##       2.2（身份牌在阵亡时翻开）、2.2a（引擎只认阵营）、
##       2.13 第 16、17 问（主公误杀忠臣弃置所有手牌、装备区与宝物区的牌；杀反贼摸 3 张）、
##       附录 T7（主公与最后一名反贼同时阵亡判反贼胜）、
##       B v1.0 第 3 章 VictoryService（可插拔胜负策略）。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ModeRepositoryScript = preload("res://src/data/mode_repository.gd")
const VictoryStrategyScript = preload("res://src/rules/victory/classic_identity_victory.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f2_death_victory")
	_test_death_settlement_order(ctx)
	_test_rebel_kill_reward(ctx)
	_test_lord_kill_loyalist_punish(ctx)
	_test_identity_revealed_on_death(ctx)
	_test_victory_lord_camp(ctx)
	_test_victory_spy_camp(ctx)
	_test_victory_rebel_camp(ctx)
	_test_victory_table_all_rows(ctx)
	_test_t7_lord_and_last_rebel(ctx)
	_test_victory_not_checked_before_death(ctx)
	_test_lord_death_no_insert_settlement(ctx)


## 死亡结算顺序：翻开身份 → 阵亡时时机 → 奖惩 → 弃牌 → 胜负判定（A 2.9）。
func _test_death_settlement_order(ctx: RefCounted) -> void:
	ctx.begin_test("死亡结算顺序与事件次序（A 2.9 六步）")
	var session: RefCounted = Fixture.new_session(9301, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "死亡顺序用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var before: int = session.journal.size()
	Fixture.damage_into_dying(session, 3, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	var types: Array = []
	for index in range(before, session.journal.size()):
		types.append(str(session.journal.events[index].get("type", "")))
	var died_index := types.find("CHARACTER_DIED")
	var reveal_index := types.find("IDENTITY_REVEALED")
	var reward_index := types.find("DEATH_REWARD")
	var discard_index := types.find("DEATH_DISCARD")
	var finish_index := types.find("GAME_FINISHED")
	var victory_check_index := types.find("VICTORY_CHECK")
	ctx.check(died_index >= 0, "应记录阵亡事件")
	ctx.check(reveal_index >= 0, "应记录身份翻开事件")
	ctx.check(reward_index >= 0, "应记录击杀奖惩事件")
	ctx.check(discard_index >= 0, "应记录弃置阵亡角色牌的事件")
	ctx.check(died_index < reveal_index, "阵亡应先于身份翻开")
	ctx.check(reveal_index < reward_index, "身份翻开应先于击杀奖惩")
	ctx.check(reward_index < discard_index, "击杀奖惩应先于弃置阵亡角色的牌")
	ctx.check(discard_index < maxi(victory_check_index, finish_index),
		"胜负判定必须在弃置阵亡角色的牌之后（A 2.9 第 4、5 步）")
	ctx.check(Fixture.event_count(session, &"ON_DEATH") == 1, "应记录 1 次阵亡时时机")
	ctx.eq(Fixture.event_count(session, &"CHARACTER_DIED"), 1, "应恰好阵亡 1 名角色")
	ctx.end_test()


## 杀死反贼：击杀者摸 3 张（A 2.9 第 3 条 / 2.13 第 17 问）。
func _test_rebel_kill_reward(ctx: RefCounted) -> void:
	ctx.begin_test("任何角色杀死反贼，击杀者摸 3 张牌（A 2.9 / 2.13 第 17 问）")
	var session: RefCounted = Fixture.new_session(9302, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "反贼奖励用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var hand_before: int = session.zones.hand_count(1)
	var deck_before: int = session.zones.cards_in(ZoneIds.MAIN_DECK).size()
	Fixture.damage_into_dying(session, 3, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.check(not session.store.player(3).alive, "席位 3（反贼）应阵亡")
	ctx.eq(session.zones.hand_count(1), hand_before + 3, "击杀者应摸 3 张牌")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), deck_before - 3, "主牌堆应减少 3 张")
	var rewards: Array = session.journal.by_type(&"DEATH_REWARD")
	ctx.check(rewards.size() >= 1, "应记录击杀奖惩")
	if rewards.size() >= 1:
		ctx.eq(str(rewards[0].get("rule", "")), "kill_rebel_draw_3", "奖惩规则应为杀反贼摸 3 张")
		ctx.eq(int(rewards[0].get("drawn", 0)), 3, "实际应摸到 3 张")
	ctx.check(session.state.victory == null, "仍有反贼与内奸存活，游戏应继续")
	ctx.end_test()


## 主公杀死忠臣：弃置所有手牌、装备区与宝物区的牌（A 2.9 / 2.13 第 16 问）。
func _test_lord_kill_loyalist_punish(ctx: RefCounted) -> void:
	ctx.begin_test("主公杀死忠臣：弃置所有手牌、装备区与宝物区的牌（A 2.13 第 16 问）")
	var session: RefCounted = Fixture.new_session(9303, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "主公惩罚用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var shan_ids := Fixture.deck_card_ids_by_definition(9303, &"shan")
	var equip_ids := Fixture.deck_card_ids_by_definition(9303, &"qinglongyanyuedao")
	ctx.check(Fixture.force_move_to_hand(session, 1, [shan_ids[0], shan_ids[1]]),
		"测试置景：给主公补手牌")
	ctx.check(Fixture.place_in_equipment(session, 1, int(equip_ids[0])),
		"测试置景：给主公装备一把武器")
	var hand_before: int = session.zones.hand_count(1)
	var equip_before: int = session.zones.cards_in(session.store.player(1).equipment_zone_id).size()
	ctx.check(hand_before > 0 and equip_before > 0, "主公应同时持有手牌与装备")
	Fixture.damage_into_dying(session, 2, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.check(not session.store.player(2).alive, "席位 2（忠臣）应阵亡")
	ctx.eq(session.zones.hand_count(1), 0, "主公应弃置全部手牌")
	ctx.eq(session.zones.cards_in(session.store.player(1).equipment_zone_id).size(), 0,
		"主公应弃置装备区的牌")
	ctx.eq(session.zones.cards_in(session.store.player(1).treasure_zone_id).size(), 0,
		"主公应弃置宝物区的牌")
	var rewards: Array = session.journal.by_type(&"DEATH_REWARD")
	var found := false
	for record in rewards:
		if str(record.get("rule", "")) == "lord_kill_loyalist_discard_all":
			found = true
	ctx.check(found, "应记录主公误杀忠臣的惩罚")
	ctx.check(session.state.victory == null, "仅忠臣阵亡、仍有多阵营存活时应继续")
	ctx.end_test()


## 阵亡时翻开身份牌（A 2.2 第 2 条）。
func _test_identity_revealed_on_death(ctx: RefCounted) -> void:
	ctx.begin_test("身份牌在阵亡时翻开（A 2.2）")
	var session: RefCounted = Fixture.new_session(9304, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "身份翻启用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	ctx.eq(session.store.player(3).identity_reveal, F2Enums.IdentityReveal.HIDDEN,
		"非主公身份开局应为暗置")
	Fixture.damage_into_dying(session, 3, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.eq(session.store.player(3).identity_reveal, F2Enums.IdentityReveal.REVEALED,
		"阵亡后身份牌应翻开")
	var reveal: Array = session.journal.by_type(&"IDENTITY_REVEALED")
	ctx.check(reveal.size() >= 1, "应记录身份翻开事件")
	if reveal.size() >= 1:
		ctx.eq(String(reveal[0].get("reason", "")), "death", "翻开原因应为阵亡")
	ctx.end_test()


## 反贼与内奸全部阵亡 → 主公阵营胜（判定表第 1 行）。
func _test_victory_lord_camp(ctx: RefCounted) -> void:
	ctx.begin_test("存活阵营集合仅主公阵营 → 主公阵营胜（A 2.3 判定表第 1 行）")
	var session: RefCounted = Fixture.new_session(9305, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "主公阵营胜用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	for target_seat in [3, 4, 5]:
		if session.state.victory != null:
			break
		Fixture.damage_into_dying(session, int(target_seat), 1)
		Fixture.drive_rescue(session, -1)
		session.advance()
	var victory: RefCounted = session.state.victory
	ctx.check(victory != null, "反贼与内奸全部阵亡后应结束游戏")
	if victory == null:
		ctx.end_test()
		return
	ctx.eq(String(victory.winning_camp), "camp_lord", "获胜阵营应为主公阵营")
	ctx.eq(victory.reason_code, 1, "原因编号应为 1")
	ctx.eq(str(victory.surviving_members), str([1, 2]), "获胜阵营存活成员应为主公与忠臣")
	ctx.eq(victory.revealed_identities.size(), 5, "身份揭示应覆盖全部 5 名角色")
	ctx.check(String(victory.reason_text) != "", "应输出面向玩家的原因文案")
	ctx.eq(Fixture.event_count(session, &"GAME_FINISHED"), 1, "应恰好产生 1 条终局事件")
	ctx.end_test()


## 主公阵亡且内奸为唯一存活者 → 内奸阵营胜（判定表第 3 行）。
func _test_victory_spy_camp(ctx: RefCounted) -> void:
	ctx.begin_test("主公阵亡且存活阵营恰为内奸阵营 → 内奸阵营胜（A 2.3 判定表第 3 行）")
	var session: RefCounted = Fixture.new_session(9306, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "内奸胜用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	# 先让忠臣与两名反贼阵亡：此时主公与内奸存活（两个阵营），游戏继续。
	for target_seat in [2, 3, 4]:
		Fixture.damage_into_dying(session, int(target_seat), 1)
		Fixture.drive_rescue(session, -1)
		session.advance()
	ctx.check(session.state.victory == null, "主公与内奸同时存活时应继续")
	# 主公阵亡：存活阵营集合此时恰为内奸阵营（席位 5）。
	Fixture.damage_into_dying(session, 1, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	var victory: RefCounted = session.state.victory
	ctx.check(victory != null, "主公阵亡后应结束游戏")
	if victory == null:
		ctx.end_test()
		return
	ctx.eq(String(victory.winning_camp), "camp_spy", "存活阵营仅内奸时应判内奸阵营胜")
	ctx.eq(victory.reason_code, 3, "原因编号应为 3")
	ctx.eq(str(victory.surviving_members), str([5]), "获胜阵营存活成员应为席位 5")
	ctx.end_test()


## 主公阵亡的其余情形 → 反贼阵营胜（判定表第 4 行）。
func _test_victory_rebel_camp(ctx: RefCounted) -> void:
	ctx.begin_test("主公阵亡的其余情形 → 反贼阵营胜（A 2.3 判定表第 4 行）")
	var session: RefCounted = Fixture.new_session(9307, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "反贼胜用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	# 让内奸与忠臣先阵亡，保留主公与两名反贼，再让主公阵亡。
	for target_seat in [5, 2]:
		Fixture.damage_into_dying(session, int(target_seat), 1)
		Fixture.drive_rescue(session, -1)
		session.advance()
	ctx.check(session.state.victory == null, "主公与反贼同时存活时应继续")
	Fixture.damage_into_dying(session, 1, 1)
	Fixture.drive_rescue(session, -1)
	session.advance()
	var victory: RefCounted = session.state.victory
	ctx.check(victory != null, "主公阵亡后应结束游戏")
	if victory == null:
		ctx.end_test()
		return
	ctx.eq(String(victory.winning_camp), "camp_rebel", "主公阵亡且仍有反贼存活应判反贼阵营胜")
	ctx.eq(victory.reason_code, 4, "原因编号应为 4")
	ctx.check(victory.surviving_members.has(3) and victory.surviving_members.has(4),
		"获胜阵营存活成员应包含两名反贼")
	ctx.end_test()


## 胜负策略的判定表四行 + 全员阵亡（直接对策略做只读校验）。
func _test_victory_table_all_rows(ctx: RefCounted) -> void:
	ctx.begin_test("经典身份局判定表四行与全员阵亡（A 2.3；5 人与 8 人）")
	var mode5: RefCounted = ModeRepositoryScript.classic_identity_5()
	var strategy: RefCounted = VictoryStrategyScript.new()
	strategy.setup(mode5)
	var five := {1: &"lord", 2: &"loyalist", 3: &"rebel", 4: &"rebel", 5: &"spy"}
	# 第 1 行：主公存活、仅主公阵营。
	var row1: Dictionary = strategy.evaluate([1, 2], five)
	ctx.eq(bool(row1["finished"]), true, "判定表第 1 行应结束")
	ctx.eq(String(row1["winning_camp"]), "camp_lord", "第 1 行应判主公阵营胜")
	ctx.eq(int(row1["reason_code"]), 1, "第 1 行原因编号")
	# 第 2 行：主公存活、两个及以上阵营。
	var row2: Dictionary = strategy.evaluate([1, 3], five)
	ctx.eq(bool(row2["finished"]), false, "判定表第 2 行应继续")
	ctx.eq(int(row2["reason_code"]), 0, "未结束时原因编号应为 0")
	# 第 3 行：主公阵亡、存活阵营恰为内奸阵营。
	var row3: Dictionary = strategy.evaluate([5], five)
	ctx.eq(bool(row3["finished"]), true, "判定表第 3 行应结束")
	ctx.eq(String(row3["winning_camp"]), "camp_spy", "第 3 行应判内奸阵营胜")
	ctx.eq(int(row3["reason_code"]), 3, "第 3 行原因编号")
	# 第 4 行：主公阵亡的其余一切情况。
	var row4a: Dictionary = strategy.evaluate([3], five)
	ctx.eq(String(row4a["winning_camp"]), "camp_rebel", "仅反贼存活也应判反贼阵营胜")
	var row4b: Dictionary = strategy.evaluate([], five)
	ctx.eq(bool(row4b["finished"]), true, "全员阵亡应结束")
	ctx.eq(int(row4b["reason_code"]), 4, "全员阵亡按判定表第 4 行")
	ctx.eq(str(row4b["surviving_members"]), str([]), "全员阵亡时获胜阵营存活成员为空")
	ctx.eq(row4b["revealed_identities"].size(), 5, "全员阵亡仍应输出全员身份揭示")
	# 8 人局：同一策略、不同模式配置。
	var mode8: RefCounted = ModeRepositoryScript.classic_identity_8()
	strategy.setup(mode8)
	var eight := {
		1: &"lord", 2: &"loyalist", 3: &"loyalist",
		4: &"rebel", 5: &"rebel", 6: &"rebel", 7: &"rebel", 8: &"spy",
	}
	ctx.eq(int(strategy.evaluate([1, 2, 3], eight)["reason_code"]), 1, "8 人局第 1 行")
	ctx.eq(bool(strategy.evaluate([1, 4], eight)["finished"]), false, "8 人局第 2 行")
	ctx.eq(int(strategy.evaluate([8], eight)["reason_code"]), 3, "8 人局第 3 行")
	ctx.eq(int(strategy.evaluate([4], eight)["reason_code"]), 4, "8 人局第 4 行")
	ctx.check(String(strategy.victory_condition_text()) != "", "应输出面向玩家的胜利条件文案")
	ctx.end_test()


## T7：主公与最后一名反贼同时阵亡 → 反贼阵营胜（A 附录 T7 / 2.3 第 4 行）。
func _test_t7_lord_and_last_rebel(ctx: RefCounted) -> void:
	ctx.begin_test("T7 主公与最后一名反贼同时阵亡判反贼胜（A 附录 T7）")
	var mode: RefCounted = ModeRepositoryScript.classic_identity_5()
	var strategy: RefCounted = VictoryStrategyScript.new()
	strategy.setup(mode)
	# 主公、忠臣、内奸与最后一名反贼全部阵亡：存活集合为空。
	var identities := {1: &"lord", 2: &"loyalist", 3: &"rebel", 4: &"rebel", 5: &"spy"}
	var all_dead: Dictionary = strategy.evaluate([], identities)
	ctx.eq(bool(all_dead["finished"]), true, "全员阵亡应结束")
	ctx.eq(String(all_dead["winning_camp"]), "camp_rebel", "T7 情形应判反贼阵营胜")
	ctx.eq(int(all_dead["reason_code"]), 4, "T7 情形原因编号应为 4")
	# 主公与最后一名反贼同时阵亡、内奸也已阵亡：仍为反贼胜。
	var none_alive: Dictionary = strategy.evaluate([], {1: &"lord", 3: &"rebel", 5: &"spy"})
	ctx.eq(String(none_alive["winning_camp"]), "camp_rebel", "主公与反贼同时阵亡应判反贼胜")
	ctx.end_test()


## 胜负只在阵亡结算完成后判定：开局不判定（A 2.3 判定触发时机）。
func _test_victory_not_checked_before_death(ctx: RefCounted) -> void:
	ctx.begin_test("游戏开始时不判定胜负，只有完成阵亡结算后才判定（A 2.3）")
	var session: RefCounted = Fixture.new_session(9308, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "判定时机用例"):
		ctx.end_test()
		return
	ctx.check(session.state.victory == null, "开局不应有终局结果")
	ctx.eq(Fixture.event_count(session, &"GAME_FINISHED"), 0, "开局不应有终局事件")
	Fixture.advance_to_play(session)
	ctx.check(session.state.victory == null, "进入出牌阶段不应产生终局结果")
	ctx.eq(Fixture.event_count(session, &"VICTORY_CHECK"), 0, "未发生阵亡时不应执行胜负判定")
	# 一次非致命的伤害也不应触发判定。
	session.kernel.start_damage(1, 3, 1, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	session.advance()
	ctx.check(session.state.victory == null, "未阵亡的伤害不应触发胜负判定")
	ctx.eq(Fixture.event_count(session, &"VICTORY_CHECK"), 0, "未阵亡时仍不应执行胜负判定")
	ctx.end_test()


## 主公阵亡立即终局通道：确保主公阵亡后自动结束对局进入结算，不被武将技能或奖惩插入干扰。
func _test_lord_death_no_insert_settlement(ctx: RefCounted) -> void:
	ctx.begin_test("主公阵亡立即终局且无插入结算干扰")
	var session: RefCounted = Fixture.new_session(9309, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "主公终局通道用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	# 赋予主公秦百胜技能 tongfeng（同风）以模拟新武将插入结算的场景
	var lord: RefCounted = session.store.player(1)
	lord.hero_runtime["skills"] = ["tongfeng"]
	var killer: RefCounted = session.store.player(3)
	var killer_health_before: int = killer.health
	# 击杀主公：将主公体力置为 1，受席位 3 的 1 点伤害进入濒死
	Fixture.damage_into_dying(session, 1, 1, 3)
	Fixture.drive_rescue(session, -1)
	var advance_res: RefCounted = session.advance()
	# 断言：对局已终局，进入结算
	ctx.check(session.state.victory != null, "主公阵亡后应立刻产生终局胜负结果")
	if session.state.victory != null:
		ctx.check(session.state.victory.finished, "终局状态必须为 finished")
		ctx.eq(String(session.state.victory.winning_camp), "camp_rebel", "主公阵亡且有反贼存活判反贼胜")
	ctx.check(session.state.frames.is_empty(), "终局后结算帧栈必须清空（无残留帧）")
	ctx.check(session.zones.cards_in(ZoneIds.PROCESSING).is_empty(), "终局后处理区必须清空")
	ctx.check(session.pending_request() == null, "终局后不得有未完成的待答请求")
	# 断言：击杀者没有被同风扣血，也没有被翻面，主公阵亡未触发技能插入
	ctx.eq(killer.health, killer_health_before, "主公阵亡绝不触发技能插入导致击杀者扣血")
	ctx.check(not killer.has_flag(F2Enums.StateFlag.FLIPPED), "主公阵亡绝不触发技能插入导致击杀者翻面")
	# 断言：主公阵亡不执行击杀奖惩
	ctx.eq(session.journal.by_type(&"DEATH_REWARD").size(), 0, "主公阵亡不产生击杀奖惩")
	ctx.end_test()
