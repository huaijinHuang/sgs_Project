## 南蛮／万箭：从使用者下家起逆时针逐目标响应；提交目标集合的排列不决定结算顺序。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F2 = preload("res://tests/fixtures/f2_fixture.gd")
const Events = preload("res://src/rules/records/event_journal.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_aoe_response_order")
	var cases := [
		{"seats": 5, "source": 1, "order": [5, 4, 3, 2]},
		{"seats": 5, "source": 3, "order": [2, 1, 5, 4]},
		{"seats": 5, "source": 5, "order": [4, 3, 2, 1]},
		{"seats": 5, "source": 3, "dead": 2, "order": [1, 5, 4]},
		{"seats": 8, "source": 1, "order": [8, 7, 6, 5, 4, 3, 2]},
		{"seats": 8, "source": 3, "order": [2, 1, 8, 7, 6, 5, 4]},
		{"seats": 8, "source": 8, "order": [7, 6, 5, 4, 3, 2, 1]},
		{"seats": 8, "source": 3, "dead": 2, "order": [1, 8, 7, 6, 5, 4]},
	]
	for scenario in cases:
		for card_id in [Fixture.C_NANMAN, Fixture.C_WANJIAN]:
			_test_order(ctx, scenario, card_id)

func _test_order(ctx: RefCounted, scenario: Dictionary, card_id: int) -> void:
	var source := int(scenario.source)
	var seats := int(scenario.seats)
	var expected: Array = scenario.order
	ctx.begin_test("%d 人 AOE %d：使用者 %d，响应顺序 %s" % [seats, card_id, source, expected])
	var session: RefCounted = Fixture.new_session(20261013, seats, StringName("classic_identity_%d" % seats))
	if not Fixture.require_ready(session, ctx, "AOE 响应顺序"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, source, [card_id]), "使用者持有 AOE")
	if scenario.has("dead"):
		F2.damage_into_dying(session, int(scenario.dead), 1)
		F2.drive_rescue(session, -1)
		ctx.check(not session.store.player(int(scenario.dead)).alive, "下家经伤害、濒死和死亡流程阵亡")
	var reached := false
	for _tick in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: break
		if request.kind_token() == "CHOOSE_ACTION" and int(request.seat_id) == source:
			reached = true
			break
		var answer: Dictionary = F2.pass_answer(session) if request.kind_token() == "CHOOSE_ACTION" \
			else F2.cards_answer(session, request.card_candidates.slice(0, request.min_count))
		ctx.check(session.submit_decision(request.seat_id, answer).accepted, "完成前置回合")
	ctx.check(reached, "使用者经正常回合进入出牌阶段")
	if not reached:
		session.close()
		ctx.end_test()
		return
	# 故意提交升序集合，证明结算顺序来自座位环。
	var declared := expected.duplicate()
	declared.sort()
	var damage_before := Fixture.event_count(session, Events.EVENT_DAMAGE_APPLIED)
	var source_health := int(session.store.player(source).health)
	var stop_turn := int(session.state.turn.turn_number) + 1
	ctx.check(Fixture.use_card(session, source, card_id, declared).accepted, "升序目标集合合法")
	var driven := Fixture.auto(session, {"stop_at_turn": stop_turn})
	ctx.eq(driven.stop_reason, "stop_at_turn", "完整结算后进入下一回合")
	ctx.eq(Fixture.ask_seats(driven.asks, "trick_target_response"), expected, "出杀／出闪从下家起逆时针且每人一次")
	var begins := []
	for event in Fixture.actions(session, "trick_target_begin"):
		begins.append(int(event.target_seat_id))
	ctx.eq(begins, expected, "逐目标无懈窗口沿同一结算顺序建立")
	var damage_order := []
	for event in Fixture.events(session, Events.EVENT_DAMAGE_APPLIED).slice(damage_before):
		damage_order.append(int(event.target_seat_id))
	ctx.eq(damage_order, expected, "放弃响应后的实际伤害沿同一顺序结算")
	var previous_damage := -1
	for target in expected:
		var begin_index := Fixture.first_action_index_for_target(session, "trick_target_begin", int(target))
		var response_index := Fixture.first_request_index_for(session, "trick_target_response", int(target))
		var damage_index := Fixture.first_event_index_for_target(session, Events.EVENT_DAMAGE_APPLIED, int(target))
		ctx.check(begin_index > previous_damage and response_index > begin_index and damage_index > response_index,
			"前一目标完整结算后才建立下一窗口、询问响应并结算伤害")
		previous_damage = damage_index
	ctx.eq(int(session.store.player(source).health), source_health, "使用者不响应自己的 AOE，也不受伤")
	session.close()
	ctx.end_test()
