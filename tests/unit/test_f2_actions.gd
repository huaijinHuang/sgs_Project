## F2 单元测试：合法动作生成与校验、杀／闪／桃的使用与响应。
##
## 依据：A v1.6 2.6（使用牌与打出的严格区分；合法性校验清单：次数限制、距离限制、
##       目标数量、目标状态；响应窗口内的牌不能凭空使用）、2.7（距离与攻击范围公式；
##       杀的合法目标必须存活且距离不大于攻击范围）、
##       2.13 第 1、2、3、22 问（满体力不可对自己使用桃；闪只能被动打出；杀每回合默认 1 张；
##       杀不能指定自己）、3.2（杀／闪／桃的效果）、
##       B v1.0 第 3 章 ActionValidator（目标条件来自数据化的 target_rule）。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f2_actions")
	_test_slash_generation_and_distance(ctx)
	_test_slash_self_target_rejected(ctx)
	_test_slash_once_per_turn(ctx)
	_test_attack_range_from_weapon(ctx)
	_test_tao_requires_wounded_target(ctx)
	_test_dodge_cannot_be_used_actively(ctx)
	_test_effect_implementation_boundary(ctx)
	_test_dodge_response_offsets_slash(ctx)
	_test_dead_target_not_legal(ctx)
	_test_distance_recomputed_after_death(ctx)
	_test_target_rule_range_consumed(ctx)
	_test_target_rule_count_consumed(ctx)
	_test_target_rule_kind_and_requires_consumed(ctx)
	_test_unsupported_target_rule_rejected(ctx)
	_test_rescue_candidates_follow_data(ctx)


## 杀的合法目标：攻击范围内、非自己、存活（A 2.7）。
func _test_slash_generation_and_distance(ctx: RefCounted) -> void:
	ctx.begin_test("杀的合法目标必须存活且距离不大于攻击范围（A 2.7 / 2.6）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9101, &"sha")
	var session: RefCounted = Fixture.new_session(9101, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "杀目标用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var query: RefCounted = session.kernel.rules_query()
	# 5 人环：席位 1 到 2 与到 5 的座位距离均为 1，到 3、4 为 2。
	ctx.eq(query.seat_distance(1, 2), 1, "座位距离(1,2) 应为 1")
	ctx.eq(query.seat_distance(1, 5), 1, "座位距离(1,5) 应为 1")
	ctx.eq(query.seat_distance(1, 3), 2, "座位距离(1,3) 应为 2")
	ctx.eq(query.seat_distance(1, 4), 2, "座位距离(1,4) 应为 2")
	ctx.eq(query.attack_range_of_seat(1), 1, "未装备武器时攻击范围应为 1")
	var targets: Array = session.kernel.action_validator().legal_targets(
		1, sha_ids[0], F2Enums.ActionKind.USE_CARD
	)
	ctx.eq(str(targets), str([2, 5]), "无武器时应只能指定距离 1 的席位 2 与 5")
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应存在出牌阶段请求")
	if request != null:
		# 目标并集覆盖完整候选动作；逐牌范围仍须用 legal_targets 校验。
		ctx.check(request.target_candidates.has(2) or request.target_candidates.has(5),
			"请求的目标候选应至少包含杀的一个合法目标（2 或 5），实际 %s" % str(request.target_candidates))
		ctx.check(not targets.has(3) and not targets.has(4),
			"距离 2 的席位 3 与 4 不应是杀的合法目标（逐牌合法目标 %s）" % str(targets))
		ctx.check(not targets.has(3) and not targets.has(4),
			"距离 2 的席位 3 与 4 不应是杀的合法目标（逐牌合法目标 %s）" % str(targets))
		ctx.check(request.card_candidates.has(sha_ids[0]), "杀应出现在候选牌中")
	# 超出攻击范围的目标必须被拒绝（不得由效果脚本放宽）。
	var out_of_range := Fixture.use_card_answer(session, sha_ids[0], [3])
	var rejected: RefCounted = session.submit_decision(1, out_of_range)
	ctx.check(not rejected.accepted, "距离 2 的目标应被拒绝（无武器攻击范围为 1）")
	ctx.end_test()


## 杀不能指定自己（A 2.13 第 22 问）。
func _test_slash_self_target_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("杀不能指定自己（A 2.13 第 22 问）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9102, &"sha")
	var session: RefCounted = Fixture.new_session(9102, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "杀自己用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var answer: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [1]))
	ctx.check(not answer.accepted, "指定自己的杀应被拒绝")
	ctx.check(String(answer.message).find("自己") >= 0 or String(answer.error_code) != "",
		"拒绝应给出可定位的原因")
	ctx.end_test()


## 杀每回合默认限 1 次（A 2.6 次数限制 / 2.13 第 3 问）。
func _test_slash_once_per_turn(ctx: RefCounted) -> void:
	ctx.begin_test("杀每回合默认限 1 次（A 2.6 / 2.13 第 3 问）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9103, &"sha")
	var session: RefCounted = Fixture.new_session(9103, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "杀次数用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.force_move_to_hand(session, 1, [sha_ids[0], sha_ids[1]]),
		"测试置景：应能把 2 张杀放入手牌")
	Fixture.advance_to_play(session)
	ctx.eq(int(session.state.turn.slash_used_this_turn), 0, "回合开始时杀次数应为 0")
	var first: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [2]))
	ctx.check(first.accepted, "第一次使用杀应被接受：%s" % first.message)
	# 使用代价在牌使用帧的后续步骤提交：推进一次后核对次数记录。
	session.advance()
	ctx.eq(int(session.state.turn.slash_used_this_turn), 1, "使用后本回合杀次数应为 1")
	var second: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[1], [2]))
	ctx.check(not second.accepted, "同一回合第二次使用杀应被拒绝")
	ctx.eq(int(session.state.turn.slash_used_this_turn), 1, "被拒绝的第二次杀不得改变次数记录")
	ctx.end_test()


## 攻击范围来自装备的武器（A 2.7：装备武器后攻击范围为其范围）。
func _test_attack_range_from_weapon(ctx: RefCounted) -> void:
	ctx.begin_test("攻击范围来自武器，距离上限取下限 1（A 2.7）")
	var weapon_ids := Fixture.deck_card_ids_by_definition(9104, &"qinglongyanyuedao")
	var session: RefCounted = Fixture.new_session(9104, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "攻击范围用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_in_equipment(session, 1, int(weapon_ids[0])),
		"测试置景：应能把青龙偃月刀放入装备区（本用例只验证攻击范围数据来源，武器效果另行覆盖）")
	var query: RefCounted = session.kernel.rules_query()
	ctx.eq(query.attack_range_of_seat(1), 3, "装备攻击范围 3 的武器后攻击范围应为 3")
	ctx.eq(query.weapon_card_id(1), int(weapon_ids[0]), "应取到当前武器实体牌")
	# 距离下限恒为 1：即使有减一马，座位距离 1 的目标距离仍为 1。
	var horse_ids := Fixture.deck_card_ids_by_definition(9104, &"chitu")
	ctx.check(Fixture.place_in_equipment(session, 1, int(horse_ids[0])),
		"测试置景：应能把减一马放入装备区")
	ctx.eq(query.distance_between(1, 2), 1, "距离下限恒为 1（减一马不得使其降到 0）")
	ctx.end_test()


## 桃：只能对已受伤角色使用，满体力不可（A 3.2 / 2.13 第 1 问）。
func _test_tao_requires_wounded_target(ctx: RefCounted) -> void:
	ctx.begin_test("桃只能对已受伤角色使用（A 3.2 / 2.13 第 1 问）")
	var tao_ids := Fixture.deck_card_ids_by_definition(9105, &"tao")
	var session: RefCounted = Fixture.new_session(9105, 5, &"classic_identity_5", {
		"hand_fill": [tao_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "桃用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	# 满体力时：桃没有合法目标，因此不应出现在动作候选里。
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应存在出牌阶段请求")
	if request != null:
		ctx.check(not request.card_candidates.has(tao_ids[0]),
			"满体力时桃不应产生合法动作（目标规则 requires=wounded）")
	var rejected: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, tao_ids[0], [1]))
	ctx.check(not rejected.accepted, "满体力时对自己使用桃应被拒绝")
	# 制造受伤角色后：桃可以对其使用并回复 1 点。
	# 先显式消费掉当前出牌询问（被规则越过），出牌阶段帧会按新状态重新生成候选。
	session.kernel.consume_pending_request()
	session.store.player(1).health = 2
	session.advance()
	var request2: RefCounted = session.pending_request()
	ctx.check(request2 != null, "受伤后应仍处于出牌阶段询问")
	if request2 != null:
		ctx.check(request2.card_candidates.has(tao_ids[0]), "受伤后桃应成为合法动作")
		var accepted: RefCounted = session.submit_decision(
			1, Fixture.use_card_answer(session, tao_ids[0], [1])
		)
		ctx.check(accepted.accepted, "对已受伤角色使用桃应被接受：%s" % accepted.message)
		session.advance()
		ctx.eq(session.store.player(1).health, 3, "使用桃后应回复 1 点体力")
		ctx.eq(Fixture.event_count(session, &"HEALTH_RECOVERED"), 1, "应记录 1 次回复")
	ctx.end_test()


## 闪只能被动打出，不能在出牌阶段主动使用（A 2.6 / 2.13 第 2 问）。
func _test_dodge_cannot_be_used_actively(ctx: RefCounted) -> void:
	ctx.begin_test("闪只能在被杀指定时打出，不能主动使用（A 2.6 / 2.13 第 2 问）")
	var shan_ids := Fixture.deck_card_ids_by_definition(9106, &"shan")
	var session: RefCounted = Fixture.new_session(9106, 5, &"classic_identity_5", {
		"hand_fill": [shan_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "闪用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应存在出牌阶段请求")
	if request != null:
		ctx.check(not request.card_candidates.has(shan_ids[0]),
			"闪不应出现在出牌阶段的合法动作候选里")
	var rejected: RefCounted = session.submit_decision(
		1, Fixture.use_card_answer(session, shan_ids[0], [2])
	)
	ctx.check(not rejected.accepted, "主动使用闪应被拒绝")
	ctx.end_test()


## F3 同步：F3 已实现全量牌效，F2 期间「锦囊／装备不产生动作」的断言不再成立。
## 本用例改为验证两面，合计仍覆盖 B 第 6 章的效果实现边界：
##   1) F3 已实现效果的牌（无中生有、装备牌）按数据化 target_rule 生成合法动作并可被接受；
##   2) 未注册效果处理器的牌仍不产生动作、提交被显式拒绝，且不留部分状态。
func _test_effect_implementation_boundary(ctx: RefCounted) -> void:
	ctx.begin_test("F3 同步：已实现效果生成合法动作；未注册效果处理器仍显式拒绝且不留部分状态（B 第 6 章）")
	var trick_ids := Fixture.deck_card_ids_by_definition(9107, &"wuzhongshengyou")
	var equip_ids := Fixture.deck_card_ids_by_definition(9107, &"zhugeliannu")
	var session: RefCounted = Fixture.new_session(9107, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "效果实现边界用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.force_move_to_hand(session, 1, [trick_ids[0], equip_ids[0]]),
		"测试置景：应能把无中生有与诸葛连弩放入手牌")
	Fixture.advance_to_play(session)
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应存在出牌阶段请求")
	if request != null:
		ctx.check(request.card_candidates.has(trick_ids[0]),
			"F3 同步：无中生有已实现效果，应产生动作候选")
		ctx.check(request.card_candidates.has(equip_ids[0]),
			"F3 同步：装备牌已实现效果，应产生动作候选")
	# 合成测试数据：把无中生有的 effect_id 改成一个未注册的处理
	# 器 ID，验证「未注册效果不产生动作、提交被拒绝」的纪律仍然成立。
	var trick_definition: RefCounted = session.catalog.definition(&"wuzhongshengyou")
	var saved_effect_id: StringName = trick_definition.effect_id
	trick_definition.effect_id = &"effect_unregistered_in_test"
	session.kernel.consume_pending_request()
	session.advance()
	var request2: RefCounted = session.pending_request()
	ctx.check(request2 != null and not request2.card_candidates.has(trick_ids[0]),
		"未注册效果处理器的牌不得出现在合法动作候选里")
	var revision_before: int = int(session.state.revision)
	var journal_before: int = session.journal.size()
	var hand_before: int = session.zones.hand_count(1)
	var rejected: RefCounted = session.submit_decision(
		1, Fixture.use_card_answer(session, trick_ids[0], [1])
	)
	ctx.check(not rejected.accepted, "使用未注册效果的牌应被拒绝，不得按默认行为结算")
	ctx.check(String(rejected.message) != "" or String(rejected.error_code) != "",
		"拒绝原因应可定位到「未实现／未注册」")
	ctx.eq(int(session.state.revision), revision_before, "被拒绝的答复不得改变状态修订号")
	ctx.eq(session.journal.size(), journal_before, "被拒绝的答复不得写事件日志")
	ctx.eq(session.zones.hand_count(1), hand_before, "被拒绝的答复不得移动牌")
	ctx.eq(session.store.card(int(trick_ids[0])).current_zone_id, session.store.player(1).hand_zone_id,
		"无中生有应仍留在席位 1 的手牌区")
	ctx.eq(Fixture.event_count(session, &"CARD_USED"), 0, "不得留下任何牌使用事件")
	# 恢复注册后，F3 语义下该牌应能正常生成动作并被接受。
	trick_definition.effect_id = saved_effect_id
	session.kernel.consume_pending_request()
	session.advance()
	ctx.check(session.pending_request() != null
		and session.pending_request().card_candidates.has(trick_ids[0]),
		"F3 同步：恢复已注册效果后，无中生有应重新产生动作候选")
	var accepted: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, trick_ids[0], [1]))
	ctx.check(accepted.accepted, "F3 同步：使用已实现的无中生有应被接受：%s" % accepted.message)
	ctx.end_test()


## 杀 → 打出闪 → 抵消，不产生伤害（A 3.2 / 2.6）。
func _test_dodge_response_offsets_slash(ctx: RefCounted) -> void:
	ctx.begin_test("杀被闪抵消后不产生伤害（A 3.2）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9108, &"sha")
	var shan_ids := Fixture.deck_card_ids_by_definition(9108, &"shan")
	var session: RefCounted = Fixture.new_session(9108, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "闪响应用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.force_move_to_hand(session, 2, [shan_ids[0]]), "测试置景：给席位 2 一张闪")
	Fixture.advance_to_play(session)
	ctx.check(session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [2])).accepted,
		"使用杀应被接受")
	session.advance()
	var response: RefCounted = session.pending_request()
	ctx.check(response != null, "应产生闪的响应窗口")
	if response == null:
		ctx.end_test()
		return
	ctx.eq(response.kind_token(), "CHOOSE_CARDS", "响应窗口应使用 CHOOSE_CARDS")
	ctx.eq(int(response.seat_id), 2, "应由被指定的角色响应")
	ctx.check(response.card_candidates.has(shan_ids[0]), "闪应出现在候选里")
	ctx.eq(response.can_pass, true, "响应窗口必须允许放弃")
	ctx.check(session.submit_decision(2, Fixture.cards_answer(session, [shan_ids[0]])).accepted,
		"打出闪应被接受")
	session.advance()
	ctx.eq(session.store.player(2).health, 4, "打出闪后不应受到伤害")
	ctx.eq(Fixture.event_count(session, &"DAMAGE_APPLIED"), 0, "被闪抵消的杀不应产生伤害事件")
	ctx.eq(Fixture.event_count(session, &"CARD_RESPONDED"), 1, "应记录 1 次打出事件")
	# 打出的闪进入弃牌堆（A 2.4：使用或打出的牌结算完成后进入相应区域）。
	ctx.eq(session.store.card(int(shan_ids[0])).current_zone_id, ZoneIds.DISCARD_PILE,
		"打出的闪应进入弃牌堆")
	ctx.eq(session.store.card(int(sha_ids[0])).current_zone_id, ZoneIds.DISCARD_PILE,
		"使用过的杀应进入弃牌堆")
	ctx.end_test()


## 已阵亡角色不是合法目标（A 2.6 目标状态）。
func _test_dead_target_not_legal(ctx: RefCounted) -> void:
	ctx.begin_test("已阵亡角色不是杀与桃的合法目标（A 2.6）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9109, &"sha")
	var tao_ids := Fixture.deck_card_ids_by_definition(9109, &"tao")
	var session: RefCounted = Fixture.new_session(9109, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "阵亡目标用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.force_move_to_hand(session, 1, [sha_ids[0], tao_ids[0]]),
		"测试置景：给席位 1 一张杀与一张桃")
	Fixture.advance_to_play(session)
	# 直接把席位 2 标记为阵亡（死亡结算的完整流程另有专项用例）。
	var victim: RefCounted = session.store.player(2)
	victim.alive = false
	victim.health = 0
	var targets: Array = session.kernel.action_validator().legal_targets(
		1, sha_ids[0], F2Enums.ActionKind.USE_CARD
	)
	ctx.check(not targets.has(2), "阵亡角色不应出现在杀的合法目标里")
	ctx.check(not targets.is_empty(), "存活且距离 1 的席位 5 仍应是合法目标")
	var rejected: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [2]))
	ctx.check(not rejected.accepted, "对已阵亡角色使用杀应被拒绝")
	ctx.end_test()


## HF-01 回归（F-CODE-002）：阵亡角色不再占用座位距离间隔（A v1.6 2.9）。
## 中间角色阵亡后，其两侧的存活角色在存活座位环中直接相邻，座位距离由 2 变为 1，
## 且该存活角色必须能合法成为杀的目标（生成候选与提交校验两条路径一致）。
func _test_distance_recomputed_after_death(ctx: RefCounted) -> void:
	ctx.begin_test("阵亡角色不占距离间隔：中间角色阵亡后两侧存活角色距离 2→1 且杀目标合法（A 2.9 / 2.7）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9110, &"sha")
	var session: RefCounted = Fixture.new_session(9110, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "阵亡距离用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var query: RefCounted = session.kernel.rules_query()
	var validator: RefCounted = session.kernel.action_validator()
	# 阵亡前：5 人存活环 [1,2,3,4,5]，1 与 3 之间隔着席位 2，座位距离为 2。
	ctx.eq(query.seat_distance(1, 3), 2, "阵亡前座位距离(1,3)应为 2")
	ctx.eq(query.distance_between(1, 3), 2, "阵亡前距离(1,3)应为 2")
	ctx.check(not validator.legal_targets(1, sha_ids[0], F2Enums.ActionKind.USE_CARD).has(3),
		"无武器攻击范围 1 时，距离 2 的席位 3 不应是杀的合法目标")
	# 让席位 3（反贼）击杀席位 2（忠臣）：走真实伤害→濒死→死亡结算，不直接改 alive 冒充阵亡。
	Fixture.damage_into_dying(session, 2, 1, 3)
	Fixture.drive_rescue(session, -1)
	session.advance()
	ctx.check(not session.store.player(2).alive, "席位 2 应经真实死亡结算阵亡")
	# 阵亡后：存活座位环缩减为 [1,3,4,5]，席位 1 与 3 直接相邻。
	ctx.eq(query.seat_distance(1, 3), 1, "中间角色阵亡后座位距离(1,3)应为 1")
	ctx.eq(query.seat_distance(1, 5), 1, "阵亡后座位距离(1,5)仍应为 1")
	ctx.eq(query.seat_distance(1, 4), 2, "阵亡后座位距离(1,4)应为 2")
	ctx.eq(query.seat_distance(1, 2), -1, "阵亡席位不参与距离计算，应返回 -1")
	ctx.eq(query.distance_between(1, 3), 1, "中间角色阵亡后距离(1,3)应为 1")
	var targets: Array = validator.legal_targets(1, sha_ids[0], F2Enums.ActionKind.USE_CARD)
	ctx.eq(str(targets), str([3, 5]), "阵亡后攻击范围 1 的杀应能指定席位 3 与 5")
	# 出牌询问已随死亡结算重新发布：提交「杀 → 席位 3」必须通过请求级与使用级两层校验。
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and request.target_candidates.has(3),
		"重发后的出牌请求应把席位 3 列为合法目标候选")
	var accepted: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [3]))
	ctx.check(accepted.accepted, "中间角色阵亡后，杀应能合法指定距离 1 的席位 3：%s" % accepted.message)
	ctx.end_test()


## HF-02 回归（F-CODE-002）：合法目标完全由卡牌定义里数据化的 target_rule 决定
## （A v1.6 3.1 / 3.9 第 2 条；B v1.0 第 3 章）。“使用牌”的目标生成与提交校验共用同一求值器。
## 以下用例只改内存中的 target_rule 数据、不改任何代码，用于证明字段真正被消费。
##
## target_rule.range：把杀的范围由 attack_range 改为 none 后，超出攻击范围的目标变为合法。
func _test_target_rule_range_consumed(ctx: RefCounted) -> void:
	ctx.begin_test("target_rule.range 被消费：范围改为 none 后超出攻击范围的目标变为合法（A 3.1 / 2.7）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9111, &"sha")
	var session: RefCounted = Fixture.new_session(9111, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "target_rule 范围用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var validator: RefCounted = session.kernel.action_validator()
	var definition: RefCounted = session.catalog.definition(&"sha")
	ctx.eq(str(definition.target_rule.get("range", "")), "attack_range",
		"数据基线：杀的目标范围为 attack_range")
	ctx.eq(str(validator.legal_targets(1, sha_ids[0], F2Enums.ActionKind.USE_CARD)), str([2, 5]),
		"数据基线：无武器攻击范围 1 时只能指定距离 1 的席位")
	ctx.check(validator.validate_use(1, sha_ids[0], [3]) != "", "数据基线：距离 2 的席位 3 不合法")
	# 只改数据：把杀的目标范围改为 none（合成测试数据，用于证明 range 真正被消费）。
	definition.target_rule = {
		"kind": "one_other", "count_min": 1, "count_max": 1,
		"range": "none", "requires": ["alive"],
	}
	ctx.eq(str(validator.legal_targets(1, sha_ids[0], F2Enums.ActionKind.USE_CARD)), str([2, 3, 4, 5]),
		"range=none 后不再受攻击范围限制，全部其他存活角色都成为合法候选")
	ctx.eq(validator.validate_use(1, sha_ids[0], [3]), "", "range=none 后提交距离 2 的席位 3 应合法")
	ctx.end_test()


## target_rule.count_min / count_max：目标数量区间被消费（A 2.6「目标数量」）。
func _test_target_rule_count_consumed(ctx: RefCounted) -> void:
	ctx.begin_test("target_rule 数量区间被消费：count_max/count_min 改变目标数量合法性（A 2.6 / 3.1）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9112, &"sha")
	var session: RefCounted = Fixture.new_session(9112, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "target_rule 数量用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var validator: RefCounted = session.kernel.action_validator()
	var definition: RefCounted = session.catalog.definition(&"sha")
	var baseline: String = validator.validate_use(1, sha_ids[0], [2, 5])
	ctx.check(baseline != "" and baseline.find("数量") >= 0,
		"数据基线：数量 1/1 时两个目标必须被拒绝，且原因指向目标数量：%s" % baseline)
	definition.target_rule = {
		"kind": "one_other", "count_min": 1, "count_max": 2,
		"range": "attack_range", "requires": ["alive"],
	}
	ctx.eq(validator.validate_use(1, sha_ids[0], [2, 5]), "",
		"count_max=2 后两个目标应合法（数量来自数据）")
	ctx.eq(validator.validate_use(1, sha_ids[0], [2]), "", "count_min=1 时单个目标仍合法")
	definition.target_rule = {
		"kind": "one_other", "count_min": 2, "count_max": 2,
		"range": "attack_range", "requires": ["alive"],
	}
	ctx.check(validator.validate_use(1, sha_ids[0], [2]) != "", "count_min=2 后单个目标不合法")
	ctx.check(validator.validate_use(1, sha_ids[0], [2, 2]) != "", "重复目标不得靠数量校验蒙混过关")
	ctx.end_test()


## target_rule.kind 与 requires：目标种类（能否指定自己）与目标状态要求都被消费。
func _test_target_rule_kind_and_requires_consumed(ctx: RefCounted) -> void:
	ctx.begin_test("target_rule.kind/requires 被消费：kind 与 wounded 要求改变桃的合法性（A 3.1 / 3.2）")
	var tao_ids := Fixture.deck_card_ids_by_definition(9113, &"tao")
	var session: RefCounted = Fixture.new_session(9113, 5, &"classic_identity_5", {
		"hand_fill": [tao_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "target_rule 种类与状态用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var validator: RefCounted = session.kernel.action_validator()
	var definition: RefCounted = session.catalog.definition(&"tao")
	ctx.eq(str(validator.legal_targets(1, tao_ids[0], F2Enums.ActionKind.USE_CARD)), str([]),
		"数据基线：满体力时桃没有合法目标（requires=wounded）")
	ctx.check(validator.validate_use(1, tao_ids[0], [1]) != "", "数据基线：满体力对自己使用桃不合法")
	definition.target_rule = {
		"kind": "one", "count_min": 1, "count_max": 1,
		"range": "none", "requires": [],
	}
	ctx.eq(str(validator.legal_targets(1, tao_ids[0], F2Enums.ActionKind.USE_CARD)),
		str([1, 2, 3, 4, 5]), "requires=[] 后全部存活角色（含自己）都成为合法候选")
	ctx.eq(validator.validate_use(1, tao_ids[0], [1]), "",
		"requires 清空后满体力对自己使用桃应合法（要求来自数据）")
	definition.target_rule = {
		"kind": "one_other", "count_min": 1, "count_max": 1,
		"range": "none", "requires": [],
	}
	ctx.check(validator.validate_use(1, tao_ids[0], [1]) != "",
		"kind=one_other 时不能指定自己（目标种类来自数据）")
	ctx.end_test()


## 目标规则词表的接受与显式拒绝边界（B 第 6 章 / A 3.1）：
## F2 原本用 all_others 断言「属 F3 未支持」；F3 已把该词表落地，
## 因此本用例先验证词表内规则被接受（all_others 解析为受支持并给出牌效目标），
## 再用未登记到词表的 token 验证拒绝边界仍然存在，且被拒绝的答复不留部分状态。
func _test_unsupported_target_rule_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("F3 同步：词表内 all_others 被接受；未登记词表 token 仍被显式拒绝且不留部分状态（B 第 6 章 / A 3.1）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9114, &"sha")
	var session: RefCounted = Fixture.new_session(9114, 5, &"classic_identity_5", {
		"hand_fill": [sha_ids[0]], "hand_fill_seat_id": 1, "deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "目标规则词表用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	var validator: RefCounted = session.kernel.action_validator()
	var evaluator: RefCounted = validator.target_rule_evaluator()
	var definition: RefCounted = session.catalog.definition(&"sha")
	# F3 同步：all_others 已进入实现词表，应被接受并给出「除使用者外全部存活角色」的牌效目标。
	var parsed_all_others: Dictionary = evaluator.parse({
		"kind": "all_others", "count_min": 1, "count_max": 1,
		"range": "none", "requires": ["alive"],
	})
	ctx.check(bool(parsed_all_others.get("supported", false)),
		"F3 同步：all_others 应在实现词表内被接受")
	ctx.eq(str(evaluator.resolve_targets(parsed_all_others, 1, [])), str([5, 4, 3, 2]),
		"all_others 的牌效目标应从使用者下家起逆时针遍历全部其他存活角色")
	# 真实数据基线：AOE 锦囊（南蛮入侵等）用 count_min/max = -1 表示「数量由规则决定」，
	# 该约定也必须被 F3 词表接受，否则 AOE 无法进入出牌通道。
	var nanman: RefCounted = session.catalog.definition(&"nanmanruqin")
	var parsed_nanman: Dictionary = evaluator.parse(nanman.target_rule)
	ctx.check(bool(parsed_nanman.get("supported", false)),
		"F3 同步：真实 AOE 数据（数量由规则决定）应被词表接受：%s" % str(parsed_nanman.get("reason", "")))
	# 未登记到 CardEnums.TARGET_KIND_TOKENS 的 token：显式拒绝，不做近似判定。
	definition.target_rule = {
		"kind": "nearest_enemy", "count_min": 1, "count_max": 1,
		"range": "none", "requires": ["alive"],
	}
	ctx.eq(str(validator.legal_targets(1, sha_ids[0], F2Enums.ActionKind.USE_CARD)), str([]),
		"未登记词表的目标规则不得生成任何动作")
	var problem: String = validator.validate_use(1, sha_ids[0], [2])
	ctx.check(problem != "", "提交校验必须显式说明该目标规则不可用：%s" % problem)
	# 重新生成候选：该牌必须从合法动作候选中消失。
	session.kernel.consume_pending_request()
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and not request.card_candidates.has(sha_ids[0]),
		"未登记词表的目标规则不得出现在合法动作候选里")
	var revision_before: int = int(session.state.revision)
	var journal_before: int = session.journal.size()
	var hand_before: int = session.zones.hand_count(1)
	var rejected: RefCounted = session.submit_decision(1, Fixture.use_card_answer(session, sha_ids[0], [2]))
	ctx.check(not rejected.accepted, "对未登记词表目标规则的牌提交使用必须被拒绝：%s" % rejected.message)
	ctx.eq(int(session.state.revision), revision_before, "被拒绝的答复不得改变状态修订号")
	ctx.eq(session.journal.size(), journal_before, "被拒绝的答复不得写事件日志")
	ctx.eq(session.zones.hand_count(1), hand_before, "被拒绝的答复不得移动牌")
	ctx.eq(session.store.card(int(sha_ids[0])).current_zone_id, session.store.player(1).hand_zone_id,
		"杀应仍留在席位 1 的手牌区")
	ctx.eq(Fixture.event_count(session, &"CARD_USED"), 0, "不得留下任何牌使用事件")
	ctx.end_test()


## 濒死救援通道同样按数据判定：救援标签决定「哪些牌能救援」，target_rule 决定「该目标是否合法」。
func _test_rescue_candidates_follow_data(ctx: RefCounted) -> void:
	ctx.begin_test("救援候选由数据化标签与 target_rule 决定：杀不得因目标合法而成为救援牌（A 2.9 / 3.1）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9115, &"sha")
	var tao_ids := Fixture.deck_card_ids_by_definition(9115, &"tao")
	var session: RefCounted = Fixture.new_session(9115, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "救援候选数据用例"):
		ctx.end_test()
		return
	Fixture.advance_to_play(session)
	ctx.check(Fixture.force_move_to_hand(session, 1, [sha_ids[0]]),
		"测试置景：给席位 1 一张杀")
	ctx.check(Fixture.force_move_to_hand(session, 2, [tao_ids[0]]),
		"测试置景：给席位 2 一张桃")
	var validator: RefCounted = session.kernel.action_validator()
	# 席位 2 处于体力 0：对杀而言在攻击范围内（距离 1），对桃而言满足 requires=wounded。
	session.store.player(2).health = 0
	ctx.check(validator.legal_targets(1, sha_ids[0], F2Enums.ActionKind.USE_CARD).has(2),
		"前提：杀的 target_rule 允许指定席位 2（距离 1 在攻击范围内）")
	ctx.eq(str(validator.rescue_card_candidates(1, 2)), str([]),
		"席位 1 手里只有杀：杀不带救援标签，不得成为救援候选")
	ctx.eq(str(validator.rescue_card_candidates(2, 2)), str([tao_ids[0]]),
		"席位 2 持有桃：kind=self 允许自救，桃应成为救援候选")
	ctx.check(Fixture.force_move_to_hand(session, 1, [tao_ids[0]]), "测试置景：将桃交给他人救援者")
	ctx.eq(validator.rescue_card_candidates(1, 2), [tao_ids[0]],
		"P-010：rescue 标签允许他人向当前濒死者使用桃")
	ctx.eq(str(session.catalog.definition(&"tao").target_rule.kind), "self",
		"救援候选不得改写桃的共享出牌目标规则")
	session.store.player(2).health = 1
	ctx.eq(validator.rescue_card_candidates(1, 2), [], "非濒死受伤角色不能进入救援候选")
	session.store.player(2).health = 0
	session.store.player(2).alive = false
	ctx.eq(validator.rescue_card_candidates(1, 2), [], "已阵亡角色不能成为救援目标")
	session.store.player(2).alive = true
	ctx.check(Fixture.force_move_to_hand(session, 2, [tao_ids[0]]), "测试置景：恢复本人持桃")
	# 自我救援也要走目标规则：kind 改为 one_other 后不能再指定自己。
	var tao_definition: RefCounted = session.catalog.definition(&"tao")
	tao_definition.target_rule = {
		"kind": "one_other", "count_min": 1, "count_max": 1,
		"range": "none", "requires": ["wounded"],
	}
	ctx.eq(str(validator.rescue_card_candidates(2, 2)), str([]),
		"kind=one_other 时濒死者不能用该牌自救（目标规则来自数据）")
	# F3 同步：has_cards 已进入实现词表（B 14.1／A 3.1 的目标规则通道）。
	# 席位 2 手里持有那张桃（1 张牌），因此在 kind=one 且 requires=has_cards 时，
	# 该桃应成为自救候选，而不是被当作「未在本批支持」拒绝。
	tao_definition.target_rule = {
		"kind": "one", "count_min": 1, "count_max": 1,
		"range": "none", "requires": ["has_cards"],
	}
	ctx.eq(str(validator.rescue_card_candidates(2, 2)), str([tao_ids[0]]),
		"F3 同步：requires=has_cards 被消费，持牌的自救者应能用该桃自救")
	# 未登记到 requires 词表的 token：救援通道同样显式拒绝，不做近似判定。
	tao_definition.target_rule = {
		"kind": "one", "count_min": 1, "count_max": 1,
		"range": "none", "requires": ["unregistered_condition"],
	}
	ctx.eq(str(validator.rescue_card_candidates(2, 2)), str([]),
		"未登记词表的 requires 标签不得产生救援候选")
	ctx.end_test()
