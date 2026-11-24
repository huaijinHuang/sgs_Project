extends RefCounted
const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const Session = preload("res://src/rules/state/game_session.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_seat_numbering")
	for seats in [5, 8]:
		_test_actual_turns(ctx, seats)
		_test_random_lords(ctx, seats)
		_test_death_and_restore(ctx, seats)
	_test_2v2_seat_numbering(ctx)
	_test_missing_lord(ctx)

func _test_2v2_seat_numbering(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 对抗模式座次唯一连续无重复且英雄唯一")
	var test_heroes := [
		{"seat_id": 1, "hero_id": &"hero_a", "label": "武将甲", "max_health": 4},
		{"seat_id": 2, "hero_id": &"hero_b", "label": "武将乙", "max_health": 4},
		{"seat_id": 3, "hero_id": &"hero_c", "label": "武将丙", "max_health": 4},
		{"seat_id": 4, "hero_id": &"hero_d", "label": "武将丁", "max_health": 4},
	]
	for seed_val in range(1, 21):
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(seed_val, 4, &"team_2v2", {"test_heroes": test_heroes}), "2v2 开局建立成功")
		session.advance()
		var observation := Observation.build(session.kernel, 1)
		var seat_numbers: Array = []
		var hero_ids: Array = []
		for p in observation.players:
			seat_numbers.append(p.seat_number)
			hero_ids.append(p.hero_id)
		seat_numbers.sort()
		ctx.eq(seat_numbers, [1, 2, 3, 4], "种子 %d: 2v2 席位次序必须为严格唯一的 [1, 2, 3, 4]" % seed_val)
		var unique_heroes := {}
		for hid in hero_ids: unique_heroes[hid] = true
		ctx.eq(unique_heroes.size(), 4, "种子 %d: 2v2 全员武将无重复" % seed_val)
		session.close()
	ctx.end_test()

func _test_actual_turns(ctx: RefCounted, seats: int) -> void:
	ctx.begin_test("%d 人实际回合事件从一号位开始按座次递增并绕回" % seats)
	var identities: Dictionary = (Fixture.FIXED_IDENTITIES_5 if seats == 5 else Fixture.FIXED_IDENTITIES_8).duplicate()
	identities[1] = identities[3]
	identities[3] = &"lord"
	var session := Fixture.new_session(20261005, seats, StringName("classic_identity_%d" % seats),
		{"identity_of_seat": identities})
	if not Fixture.require_ready(session, ctx, "座次用例"):
		ctx.end_test()
		return
	# 使用内部席位 3 为主公，确保没有把内部 ID 当成座次。
	for _tick in range(150):
		session.advance()
		var starts: Array = session.journal.by_type(&"TURN_STARTED")
		if starts.size() >= seats + 1: break
		var request: RefCounted = session.pending_request()
		if request == null: break
		var answer: Dictionary
		if request.kind_token() == "CHOOSE_ACTION":
			answer = Fixture.pass_answer(session)
		else:
			answer = Fixture.cards_answer(session, request.card_candidates.slice(0, request.min_count))
		ctx.check(session.submit_decision(request.seat_id, answer).accepted, "通过正常请求推进回合")
	var actual: Array = []
	for event in session.journal.by_type(&"TURN_STARTED"):
		actual.append(session.kernel.seat_number(int(event.seat_id)))
	var expected: Array = []
	for number in range(1, seats + 1): expected.append(number)
	expected.append(1)
	ctx.eq(actual, expected, "权威 TURN_STARTED 事件对应 1→2→…→N→1")
	session.close()
	ctx.end_test()

func _test_random_lords(ctx: RefCounted, seats: int) -> void:
	ctx.begin_test("%d 人多种子开局：主公固定一号位，真人身份仍随机且无隐私泄漏" % seats)
	var human_numbers := {}
	for seed_value in range(1, 17):
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(seed_value, seats,
			StringName("classic_identity_%d" % seats)), "随机开局建立")
		session.advance()
		var observation := Observation.build(session.kernel, 1)
		ctx.eq(observation.turn.turn_seat_number, 1, "首个真实回合属于一号位")
		var numbers: Array = []
		for player in observation.players:
			numbers.append(player.seat_number)
			if player.is_lord: ctx.eq(player.seat_number, 1, "主公总是一号位")
			elif player.seat_id != 1: ctx.eq(player.identity_id, "", "其余身份保密")
		numbers.sort()
		ctx.eq(numbers, range(1, seats + 1), "座次唯一且连续")
		human_numbers[int(observation.observer_seat_number)] = true
		session.close()
	ctx.check(human_numbers.size() > 1, "真人不被强制固定为主公")
	ctx.end_test()

func _test_death_and_restore(ctx: RefCounted, seats: int) -> void:
	ctx.begin_test("%d 人死亡跳位、濒死轮询与存档恢复保持座次" % seats)
	var session := Fixture.new_session(20261006, seats, StringName("classic_identity_%d" % seats))
	if not Fixture.require_ready(session, ctx, "死亡跳位用例"):
		ctx.end_test()
		return
	session.advance()
	var order: Array = session.kernel.numbered_seat_ids()
	Fixture.damage_into_dying(session, int(order[1]), 1)
	Fixture.drive_rescue(session, -1)
	ctx.check(not session.store.player(int(order[1])).alive, "二号位经完整伤害、濒死与死亡结算阵亡")
	ctx.eq(session.kernel.seat_number(session.kernel.next_alive_seat(int(order[0]))), 3,
		"二号位阵亡后下一存活回合为三号位")
	ctx.eq(session.kernel.numbered_seat_ids(), order, "阵亡不重排座次")
	ctx.eq(session.kernel.seat_ring_counter_clockwise(int(order[2])),
		order.slice(2) + order.slice(0, 2), "询问从当前角色开始沿同一座次环推进")
	var restored := Full.restore(Full.export_session(session))
	ctx.check(restored.ok, "当前存档恢复成功：" + str(restored.get("error", "")))
	if restored.ok:
		ctx.eq(restored.session.kernel.numbered_seat_ids(), order, "恢复后座次保持")
		restored.session.close()
	session.store.player(int(order[0])).alive = false
	ctx.eq(session.kernel.numbered_seat_ids(), order, "主公阵亡后仍保留原一号座次")
	session.close()
	ctx.end_test()

func _test_missing_lord(ctx: RefCounted) -> void:
	ctx.begin_test("无主公的非法开局不能任意选一个角色作为一号位")
	var session := Fixture.new_session()
	session.state.frames.clear()
	for player in session.state.players.values(): player.is_lord = false
	ctx.eq(session.kernel.numbered_seat_ids(), [], "没有主公则没有合法座次")
	ctx.check(not session.kernel.begin_first_turn(), "缺少主公时拒绝开始首回合")
	session.close()
	ctx.end_test()
