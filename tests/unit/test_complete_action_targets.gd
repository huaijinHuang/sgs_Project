extends RefCounted
const F3 = preload("res://tests/fixtures/f3_fixture.gd")
const F2 = preload("res://tests/fixtures/f2_fixture.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Decision = preload("res://src/presentation/controllers/decision_codec.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

static func scene(seats: int, card_id: int, weapon: int = -1) -> RefCounted:
	var session: RefCounted = F3.new_session(20261005, seats, StringName("classic_identity_%d" % seats))
	F3.give(session, 1, [card_id])
	if weapon > 0: F3.place_equipment(session, 1, weapon)
	if weapon == F3.C_EQ_FANGTIAN: session.kernel.add_skipped_phase(1, Enums.Phase.DRAW)
	for seat in range(2, seats + 1):
		F3.give(session, seat, [50 + seat])
	F3.advance_to_play(session)
	return session

static func actions_of(session: RefCounted, card_id: int) -> Array:
	var result: Array = []
	for action in session.pending_request().actions:
		if action.name == "use_card" and int(action.get("card_id", -1)) == card_id: result.append(action)
	return result

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_complete_action_targets")
	for seats in [5, 8]:
		for card_id in [F3.C_SHA_BLACK, F3.C_JUEDOU, F3.C_GUOHE, F3.C_LEBUSISHU, F3.C_SHUNSHOU, F3.C_HUOGONG]:
			ctx.begin_test("%d 人单目标牌 %d：所有合法目标均有可见动作且可提交" % [seats, card_id])
			var session := scene(seats, card_id)
			var legal: Array = session.kernel.action_validator().legal_targets(1, card_id, Enums.ActionKind.USE_CARD)
			var actual: Array = []
			var observation := Observation.build(session.kernel, 1)
			var before := Full.summaries(session)
			for action in actions_of(session, card_id):
				actual.append(int(action.targets[0]))
				var payload := {"action_kind": "use_card", "card_id": card_id, "targets": action.targets}
				ctx.check(session.preview_decision(str(observation.pending_request.request_id),
					Decision.encode(observation.pending_request, payload)).ok, "每个显示动作通过权威预览")
			ctx.eq(actual, legal, "候选覆盖全部合法目标，没有重复或非法目标")
			ctx.eq(Full.summaries(session), before, "生成与预览零副作用")
			ctx.check(legal.size() >= 2, "测试覆盖多个可选目标")
			ctx.check(F3.use_card(session, 1, card_id, [int(legal[-1])]).accepted, "最后一个合法目标也能正常出牌")
			session.close()
			ctx.end_test()
		_test_combinations(ctx, seats, F3.C_TIESUO, -1, 2)
		_test_combinations(ctx, seats, F3.C_SHA_BLACK, F3.C_EQ_FANGTIAN, 3)
		_test_borrowed(ctx, seats)
	_test_fixed_targets(ctx)
	_test_whole_hand_catalog(ctx)

func _test_whole_hand_catalog(ctx: RefCounted) -> void:
	ctx.begin_test("全牌堆逐牌检查：每种可选择目标的牌均覆盖所有合法目标")
	var session: RefCounted = F3.new_session(20261005, 8, &"classic_identity_8")
	var cards: Array = session.zones.cards_in(session.kernel.zone_main_deck())
	F3.give(session, 1, cards)
	for seat in range(2, 9): F3.give(session, seat, [50 + seat])
	F3.place_equipment(session, 2, F3.C_EQ_QINGGANG)
	F3.place_equipment(session, 8, F3.C_EQ_GUDING)
	F3.set_health(session, 1, 2)
	session.kernel.add_skipped_phase(1, Enums.Phase.DRAW)
	F3.advance_to_play(session)
	var validator: RefCounted = session.kernel.action_validator()
	var seen := {}
	for card_id in session.zones.cards_in(session.store.player(1).hand_zone_id):
		var definition: RefCounted = session.catalog.definition(session.store.card(card_id).definition_id)
		var kind: String = str(definition.target_rule.get("kind", ""))
		if kind not in ["one", "one_other", "one_or_two"]: continue
		var legal: Array = validator.legal_targets(1, card_id, Enums.ActionKind.USE_CARD)
		var covered: Array = []
		for action in actions_of(session, card_id):
			for target in action.targets:
				ctx.check(legal.has(target), "候选不含非法目标：" + str(definition.definition_id))
				if not covered.has(target): covered.append(target)
		covered.sort()
		ctx.eq(covered, legal, "该实体牌覆盖全部合法目标：" + str(definition.definition_id))
		seen[str(definition.definition_id)] = true
	ctx.check(seen.size() >= 10, "覆盖基础牌、锦囊、延时锦囊等至少十个不同牌名")
	session.close()
	ctx.end_test()

func _test_combinations(ctx: RefCounted, seats: int, card_id: int, weapon: int, maximum: int) -> void:
	ctx.begin_test("%d 人牌 %d：完整多目标组合，最多 %d 人" % [seats, card_id, maximum])
	var session := scene(seats, card_id, weapon)
	var legal: Array = session.kernel.action_validator().legal_targets(1, card_id, Enums.ActionKind.USE_CARD)
	var expected: Array = []
	# 独立位掩码枚举期望组合，避免测试复制生产递归。
	for mask in range(1, 1 << legal.size()):
		var targets: Array = []
		for index in range(legal.size()):
			if mask & (1 << index): targets.append(legal[index])
		if targets.size() <= maximum: expected.append(str(targets))
	var actual: Array = []
	var request: Dictionary = Observation.build(session.kernel, 1).pending_request
	for action in actions_of(session, card_id):
		actual.append(str(action.targets))
		ctx.check(session.preview_decision(str(request.request_id), Decision.encode(request,
			{"action_kind": "use_card", "card_id": card_id, "targets": action.targets})).ok, "多目标候选可预览")
	expected.sort()
	actual.sort()
	ctx.eq(actual, expected, "所有合法单人及多目标组合恰好出现一次")
	session.close()
	ctx.end_test()

func _test_borrowed(ctx: RefCounted, seats: int) -> void:
	ctx.begin_test("%d 人借刀：全部被借刀者与辅助杀目标组合" % seats)
	var session: RefCounted = F3.new_session(20261005, seats, StringName("classic_identity_%d" % seats))
	F3.give(session, 1, [F3.C_JIEDAO])
	F3.place_equipment(session, 2, F3.C_EQ_QINGGANG)
	F3.place_equipment(session, seats, F3.C_EQ_GUDING)
	F3.advance_to_play(session)
	var validator: RefCounted = session.kernel.action_validator()
	var expected: Array = []
	for borrowed in [2, seats]:
		for forced in validator.forced_slash_targets(borrowed): expected.append("%d/%d" % [borrowed, forced])
	var actual: Array = []
	var request: Dictionary = Observation.build(session.kernel, 1).pending_request
	for action in actions_of(session, F3.C_JIEDAO):
		actual.append("%d/%d" % [action.targets[0], action.forced_slash_target_seat_id])
		ctx.check(session.preview_decision(str(request.request_id), Decision.encode(request,
			{"action_kind": "use_card", "card_id": F3.C_JIEDAO, "targets": action.targets,
			"forced_slash_target_seat_id": action.forced_slash_target_seat_id})).ok, "每个借刀组合可预览")
	ctx.eq(actual, expected, "第二个持武器者也可被选择")
	var last: Dictionary = actions_of(session, F3.C_JIEDAO)[-1]
	ctx.check(session.submit_decision(1, Decision.encode(request, {"action_kind": "use_card",
		"card_id": F3.C_JIEDAO, "targets": last.targets,
		"forced_slash_target_seat_id": last.forced_slash_target_seat_id})).accepted, "明确选择最后一个借刀组合可提交")
	session.advance()
	var retained := false
	for frame in session.state.frames:
		if int(frame.local.get("forced_slash_target_seat_id", -1)) == int(last.forced_slash_target_seat_id): retained = true
	ctx.check(retained, "实际牌效保留使用者明确选择的辅助杀目标")
	session.close()
	ctx.end_test()

func _test_fixed_targets(ctx: RefCounted) -> void:
	ctx.begin_test("自身与全体目标牌不会展开为任意目标")
	for card_id in [F3.C_TAO_HEART, F3.C_WUGU, F3.C_NANMAN, F3.C_WUZHONG, F3.C_EQ_QINGGANG]:
		var session: RefCounted = F3.new_session()
		F3.set_health(session, 1, 2)
		F3.give(session, 1, [card_id])
		F3.advance_to_play(session)
		var actions := actions_of(session, card_id)
		ctx.eq(actions.size(), 1, "固定目标牌只有一个使用动作")
		if not actions.is_empty():
			ctx.eq(actions[0].targets, session.kernel.action_validator().declared_targets_for_card(1, card_id), "固定目标集合保持")
		session.close()
	ctx.end_test()
