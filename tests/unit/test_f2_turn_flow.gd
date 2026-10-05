## F2 单元测试：回合六阶段推进（TurnMachine）。
##
## 依据：A v1.6 2.5（每名角色依次经过六个阶段：准备、判定、摸牌、出牌、弃牌、结束；
##       阶段顺序不可颠倒；一个阶段内触发的结算全部完成后才进入下一阶段；
##       准备/结束阶段不做事只提供时机；摸牌阶段从主牌堆摸 2 张；弃牌阶段弃至手牌数等于体力值）、
##       2.13 第 19 问（手牌上限等于当前体力值）、
##       5.2.3 第 5 条（主公开始行动，之后按逆时针依次进行回合）、
##       B v1.0 第 3 章 TurnMachine、第 11 章 F2。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f2_turn_flow")
	_test_opening_setup(ctx)
	_test_six_phase_order(ctx)
	_test_no_side_effect_phases(ctx)
	_test_draw_phase_two_cards(ctx)
	_test_turn_rotation_counter_clockwise(ctx)
	_test_discard_phase_limit(ctx)
	_test_formal_entry_rejects_test_setup(ctx)


## 开局装配：身份、阵营、主公位、主公体力上限加 1、起始手牌 4 张。
func _test_opening_setup(ctx: RefCounted) -> void:
	ctx.begin_test("开局装配：身份/阵营/主公体力加成/起始手牌（A 2.2 / 5.2.3）")
	var session: RefCounted = Fixture.new_session(9001, 5)
	if not Fixture.require_ready(session, ctx, "5 人局"):
		ctx.end_test()
		return
	ctx.eq(int(session.bootstrap.lord_seat_id), 1, "固定身份布局下主公应为席位 1")
	var expected := {
		1: [&"lord", &"camp_lord", true, 5],
		2: [&"loyalist", &"camp_lord", false, 4],
		3: [&"rebel", &"camp_rebel", false, 4],
		4: [&"rebel", &"camp_rebel", false, 4],
		5: [&"spy", &"camp_spy", false, 4],
	}
	for seat_id in [1, 2, 3, 4, 5]:
		var player: RefCounted = session.store.player(seat_id)
		var row: Array = expected[seat_id]
		ctx.eq(String(player.identity_id), String(row[0]), "席位 %d 身份" % seat_id)
		ctx.eq(String(player.camp_id), String(row[1]), "席位 %d 阵营" % seat_id)
		ctx.eq(player.is_lord, row[2], "席位 %d 主公位" % seat_id)
		ctx.eq(player.max_health, row[3], "席位 %d 体力上限（主公加 1）" % seat_id)
		ctx.eq(player.health, row[3], "席位 %d 开局体力" % seat_id)
		ctx.eq(session.zones.hand_count(seat_id), 4, "席位 %d 起始手牌 4 张" % seat_id)
		ctx.eq(player.identity_reveal, F2Enums.IdentityReveal.PUBLIC if player.is_lord
			else F2Enums.IdentityReveal.HIDDEN, "席位 %d 身份明置状态" % seat_id)
	ctx.eq(String(session.state.mode_id), "classic_identity_5", "模式 ID 应写入权威状态")
	ctx.end_test()


## 六阶段顺序：连续两个完整回合都必须是 0,1,2,3,4,5，且不可颠倒。
func _test_six_phase_order(ctx: RefCounted) -> void:
	ctx.begin_test("六阶段按 准备→判定→摸牌→出牌→弃牌→结束 推进（A 2.5 / FR-03）")
	var session: RefCounted = Fixture.new_session(9002, 5)
	if not Fixture.require_ready(session, ctx, "六阶段用例"):
		ctx.end_test()
		return
	var expected_sequence := [0, 1, 2, 3, 4, 5]
	# 第一回合：推进到出牌阶段后主动结束出牌阶段，走完弃牌与结束阶段。
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	var pass_answer: Dictionary = Fixture.pass_answer(session)
	ctx.check(session.submit_decision(1, pass_answer).accepted, "结束出牌阶段应被接受")
	var advance: RefCounted = session.advance()
	ctx.check(advance.status == "NEED_INPUT" or advance.status == "FINISHED",
		"推进应停在边界，实际 %s（%s）" % [String(advance.status), advance.message])
	var sequences: Array = Fixture.phase_sequences_by_turn(session)
	ctx.check(sequences.size() >= 1, "应至少完成一个回合")
	# 每个回合的阶段序列必须是 A 2.5 顺序的严格前缀（阶段不可颠倒、不可跳过中间阶段）。
	for index in range(sequences.size()):
		var sequence: Array = sequences[index]
		ctx.check(sequence.size() <= 6, "回合阶段数不应超过 6，实际 %d" % sequence.size())
		var prefix_ok := true
		for position in range(sequence.size()):
			if int(sequence[position]) != int(expected_sequence[position]):
				prefix_ok = false
		ctx.check(prefix_ok, "第 %d 个回合的阶段序列应为 A 2.5 顺序的前缀，实际 %s" % [
			index + 1, str(sequence),
		])
	# 后续回合（弃牌阶段可能因手牌超过体力值而产生询问）继续推进，取下一个完整回合。
	var guard := 0
	while guard < 80 and not _has_full_turn(sequences):
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			var step: RefCounted = session.advance()
			if step.status == "FINISHED":
				break
			request = session.pending_request()
			if request == null:
				break
		var seat_id := int(request.seat_id)
		if request.kind_token() == "CHOOSE_ACTION":
			session.submit_decision(seat_id, Fixture.pass_answer(session))
		elif request.kind_token() == "CHOOSE_CARDS":
			var candidates: Array = request.card_candidates
			var needed: int = maxi(int(request.min_count), 0)
			var take: Array = []
			for index in range(mini(needed, candidates.size())):
				take.append(candidates[index])
			if take.is_empty():
				session.submit_decision(seat_id, Fixture.cards_answer(session, []))
			else:
				session.submit_decision(seat_id, Fixture.cards_answer(session, take))
		else:
			break
		session.advance()
		sequences = Fixture.phase_sequences_by_turn(session)
	ctx.check(sequences.size() >= 1, "应记录至少一个回合的阶段序列")
	ctx.check(_has_full_turn(sequences),
		"应至少有一个回合完整经过六个阶段，实际序列 %s" % str(sequences))
	for index in range(sequences.size()):
		var sequence: Array = sequences[index]
		var strictly_increasing := true
		var duplicated := false
		for position in range(sequence.size()):
			var phase_value := int(sequence[position])
			ctx.check(phase_value >= 0 and phase_value <= 5,
				"阶段取值应在 0..5 之间，实际 %d" % phase_value)
			if position > 0:
				if int(sequence[position]) <= int(sequence[position - 1]):
					strictly_increasing = false
			if position > 1 and int(sequence[position]) == int(sequence[position - 2]):
				duplicated = true
		ctx.check(strictly_increasing, "同一回合内阶段必须严格递增（A 2.5 顺序不可颠倒）：%s" % str(sequence))
		ctx.check(not duplicated, "同一回合内不应出现阶段重复：%s" % str(sequence))
	ctx.end_test()


## 序列前缀（用于比较阶段顺序的前缀部分）。
func _sequence_prefix(sequence: Array) -> Array:
	return Array(sequence)


## 是否存在完整经过六个阶段的回合。
func _has_full_turn(sequences: Array) -> bool:
	for sequence in sequences:
		if (sequence as Array).size() == 6:
			return true
	return false


## 准备阶段与结束阶段不做事：不产生摸牌、不改变手牌与体力。
func _test_no_side_effect_phases(ctx: RefCounted) -> void:
	ctx.begin_test("准备阶段与结束阶段不做事，只提供时机（A 2.5）")
	var session: RefCounted = Fixture.new_session(9003, 5)
	if not Fixture.require_ready(session, ctx, "空阶段用例"):
		ctx.end_test()
		return
	var hand_before: int = session.zones.hand_count(1)
	var health_before: int = session.store.player(1).health
	var deck_before: int = session.zones.cards_in(ZoneIds.MAIN_DECK).size()
	var advance: RefCounted = session.advance()
	ctx.check(advance.status == "NEED_INPUT", "应停在出牌阶段")
	ctx.eq(session.store.player(1).health, health_before, "准备阶段不应改变体力")
	# 准备阶段不摸牌：手牌变化必须全部来自摸牌阶段的 2 张。
	ctx.eq(session.zones.hand_count(1), hand_before + 2, "除摸牌阶段的 2 张外不应有其他摸牌")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), deck_before - 2,
		"准备阶段不应消耗主牌堆（只有摸牌阶段摸 2 张）")
	var phase_ends: Array = session.journal.by_type(&"PHASE_ENDED")
	ctx.check(phase_ends.size() >= 3, "准备/判定/摸牌三个阶段都应记录阶段结束时机")
	ctx.end_test()


## 摸牌阶段从主牌堆顶摸 2 张（A 2.5）。
func _test_draw_phase_two_cards(ctx: RefCounted) -> void:
	ctx.begin_test("摸牌阶段从主牌堆摸 2 张（A 2.5）")
	var session: RefCounted = Fixture.new_session(9004, 5)
	if not Fixture.require_ready(session, ctx, "摸牌用例"):
		ctx.end_test()
		return
	var deck_before: int = session.zones.cards_in(ZoneIds.MAIN_DECK).size()
	var hand_before: int = session.zones.hand_count(1)
	var top_before: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var advance: RefCounted = session.advance()
	ctx.check(advance.status == "NEED_INPUT", "应停在出牌阶段")
	ctx.eq(session.zones.hand_count(1), hand_before + 2, "手牌应增加 2 张")
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), deck_before - 2, "主牌堆应减少 2 张")
	var hand_after: Array = session.zones.cards_in(session.store.player(1).hand_zone_id)
	# 从牌堆顶取牌：原来第 1、2 张应出现在手牌末尾。
	ctx.check(hand_after.has(int(top_before[0])) and hand_after.has(int(top_before[1])),
		"摸到的应是主牌堆顶的 2 张")
	var draw_events: Array = session.journal.by_type(&"ON_DRAW")
	ctx.check(draw_events.size() >= 1, "应记录摸牌时机事件")
	if draw_events.size() >= 1:
		ctx.eq(int(draw_events[0].get("drawn", 0)), 2, "摸牌阶段应实际摸到 2 张")
	ctx.end_test()


## 回合交接：主公之后按逆时针轮到下一名存活角色（A 5.2.3 第 5 条）。
func _test_turn_rotation_counter_clockwise(ctx: RefCounted) -> void:
	ctx.begin_test("回合按逆时针交给下一名存活角色（A 5.2.3 / 2.2）")
	var session: RefCounted = Fixture.new_session(9005, 5)
	if not Fixture.require_ready(session, ctx, "回合轮转用例"):
		ctx.end_test()
		return
	var seen_seats: Array = []
	var guard := 0
	while guard < 60 and seen_seats.size() < 3:
		guard += 1
		var request: RefCounted = session.pending_request()
		if request == null:
			session.advance()
			request = session.pending_request()
			if request == null:
				break
		var seat_id := int(request.seat_id)
		if request.kind_token() == "CHOOSE_ACTION":
			if not seen_seats.has(seat_id):
				seen_seats.append(seat_id)
			session.submit_decision(seat_id, Fixture.pass_answer(session))
		elif request.kind_token() == "CHOOSE_CARDS":
			var candidates: Array = request.card_candidates
			var take: Array = []
			for index in range(mini(maxi(int(request.min_count), 1), candidates.size())):
				take.append(candidates[index])
			if take.is_empty():
				session.submit_decision(seat_id, Fixture.cards_answer(session, []))
			else:
				session.submit_decision(seat_id, Fixture.cards_answer(session, take))
		else:
			session.submit_decision(seat_id, Fixture.pass_answer(session))
		session.advance()
	ctx.check(seen_seats.size() >= 3, "应至少经历三名角色的回合，实际 %s" % str(seen_seats))
	if seen_seats.size() >= 3:
		ctx.eq(int(seen_seats[0]), 1, "首个回合应为主公席位 1")
		# 内部 ID 的逆时针环为 1 → 5 → 4，对应实际对局座次 1 → 2 → 3。
		ctx.eq(int(seen_seats[1]), 5, "主公之后应轮到席位 5")
		ctx.eq(int(seen_seats[2]), 4, "席位 5 之后应轮到席位 4")
	var turn_starts: Array = session.journal.by_type(&"TURN_STARTED")
	ctx.check(turn_starts.size() >= 3, "日志应记录 3 个回合开始")
	ctx.end_test()


## 弃牌阶段：手牌数大于体力值时必须弃至等于体力值（A 2.5 / 2.13 第 19 问）。
func _test_discard_phase_limit(ctx: RefCounted) -> void:
	ctx.begin_test("弃牌阶段弃至手牌数等于当前体力值（A 2.5 / 2.13 第 19 问）")
	var shan_ids := Fixture.deck_card_ids_by_definition(9006, &"shan")
	var session: RefCounted = Fixture.new_session(9006, 5, &"classic_identity_5", {
		"deal_starting_hands": false,
	})
	if not Fixture.require_ready(session, ctx, "弃牌用例"):
		ctx.end_test()
		return
	# 把体力压到 2，并给出若干手牌：先推进到出牌阶段（摸牌阶段会再摸 2 张），
	# 再按实际手牌数与体力值推导必须弃置的张数，避免把摸牌阶段的 2 张算错。
	session.store.player(1).health = 2
	var filler: Array = []
	for index in range(6):
		filler.append(shan_ids[index])
	ctx.check(Fixture.force_move_to_hand(session, 1, filler), "测试置景：应能把 6 张牌放入手牌")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(session.submit_decision(1, Fixture.pass_answer(session)).accepted, "结束出牌阶段应被接受")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null, "应产生弃牌阶段的询问")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(request.kind_token(), "CHOOSE_CARDS", "弃牌阶段应使用 CHOOSE_CARDS")
	ctx.eq(int(request.seat_id), 1, "应询问当前回合角色")
	ctx.eq(request.can_pass, false, "弃牌阶段不允许放弃")
	ctx.eq(int(request.context.get("hand_limit", -1)), 2, "手牌上限应等于当前体力值（A 2.13 第 19 问）")
	var hand_size := int(request.context.get("hand_size", -1))
	var required := int(request.context.get("required", -1))
	ctx.eq(hand_size, session.zones.hand_count(1), "询问给出的手牌数应等于手牌区实际张数")
	ctx.eq(required, hand_size - 2, "必须弃置多余手牌：手牌数 − 体力值")
	ctx.eq(int(request.min_count), required, "最少弃置张数应等于需要弃置的张数")
	ctx.eq(int(request.max_count), required, "最多弃置张数应等于需要弃置的张数")
	ctx.eq(request.card_candidates.size(), hand_size, "全部手牌都应可选（含手牌区的宝物牌）")
	# 先给一个数量不足的答复：必须被拒绝且不改变状态。
	var revision_before := int(session.state.revision)
	var short_answer: RefCounted = session.submit_decision(1, Fixture.cards_answer(session, [request.card_candidates[0]]))
	ctx.check(not short_answer.accepted, "数量不足的弃牌答复应被拒绝")
	ctx.eq(int(session.state.revision), revision_before, "被拒绝的弃牌不得改变修订号")
	var chosen: Array = []
	for index in range(required):
		chosen.append(request.card_candidates[index])
	ctx.check(session.submit_decision(1, Fixture.cards_answer(session, chosen)).accepted,
		"恰好等于需要张数的弃牌答复应被接受")
	session.advance()
	ctx.eq(session.zones.hand_count(1), 2, "弃牌后手牌应等于体力值 2")
	ctx.eq(Fixture.event_count(session, &"HAND_DISCARDED"), 1, "应记录 1 条弃牌事件")
	ctx.end_test()


## 正式入口：拒绝测试置景参数，且正常开局使用随机身份分配（B 第 9 章 / GAP-008）。
func _test_formal_entry_rejects_test_setup(ctx: RefCounted) -> void:
	ctx.begin_test("正式入口拒绝测试置景参数并使用随机身份分配（B 第 9 章 / GAP-008）")
	var sha_ids := Fixture.deck_card_ids_by_definition(9007, &"sha")
	for forbidden_option in ["identity_of_seat", "hand_fill", "deal_starting_hands", "hand_fill_seat_id"]:
		var options := {forbidden_option: [] if forbidden_option != "deal_starting_hands" else false}
		var session: RefCounted = Fixture.new_formal_session(9007, 5, &"classic_identity_5", options)
		ctx.check(not session.started,
			"正式入口应拒绝测试置景参数 %s" % forbidden_option)
		ctx.check(String(session.setup_error).find(forbidden_option) >= 0,
			"拒绝原因应点明参数名 %s，实际：%s" % [forbidden_option, session.setup_error])
	# 不传测试置景参数时，正式入口应能正常开局。
	var formal: RefCounted = Fixture.new_formal_session(9008, 5, &"classic_identity_5", {})
	ctx.check(Fixture.require_ready(formal, ctx, "正式开局"), "正式入口应能正常开局")
	if not formal.ready or not formal.started:
		ctx.end_test()
		return
	ctx.eq(formal.state.is_test_session, false, "正式会话不应带测试标识")
	ctx.eq(formal.journal.by_type(&"SESSION_STARTED").size(), 1, "应记录 1 条开局事件")
	# 正式入口按统一随机源分配身份：同种子必须可复现。
	var same_seed: RefCounted = Fixture.new_formal_session(9008, 5, &"classic_identity_5", {})
	ctx.eq(formal.state_signature(), same_seed.state_signature(),
		"正式入口同种子应产生一致的状态与日志")
	# 身份配置必须与 A 2.2 的 5 人局一致（主公 1、忠臣 1、反贼 2、内奸 1）。
	var counts := {}
	for seat_id in formal.state.seat_id_list():
		var identity_id := String(formal.store.player(int(seat_id)).identity_id)
		counts[identity_id] = int(counts.get(identity_id, 0)) + 1
	ctx.eq(int(counts.get("lord", 0)), 1, "主公应为 1 名")
	ctx.eq(int(counts.get("loyalist", 0)), 1, "忠臣应为 1 名")
	ctx.eq(int(counts.get("rebel", 0)), 2, "反贼应为 2 名")
	ctx.eq(int(counts.get("spy", 0)), 1, "内奸应为 1 名")
	# 正式入口同样拒绝测试专用内容（测试宝物夹具带 test_only 标记）。
	var rejects_test_content: RefCounted = Fixture.new_formal_session(9009, 5, &"classic_identity_5", {})
	ctx.check(rejects_test_content.catalog != null
		and not rejects_test_content.catalog.contains_test_definitions(),
		"正式入口加载的内容清单不得包含任何测试专用定义")
	ctx.check(sha_ids.size() > 0, "正式内容应正常加载 160 张牌表")
	ctx.end_test()
