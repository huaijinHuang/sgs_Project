extends RefCounted
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_chain_across_card_uses")
	for seats in [5, 8]:
		for definition in [&"huosha", &"leisha"]:
			for origin in [2, 5]:
				_test_real_uses(ctx, seats, definition, origin)

func _test_real_uses(ctx: RefCounted, seats: int, definition: StringName, origin: int) -> void:
	ctx.begin_test("%d seats %s on %d conducts across separate chain cards" % [seats, definition, origin])
	var session: RefCounted = Fixture.new_session(20261007, seats, StringName("classic_identity_%d" % seats))
	if not Fixture.require_ready(session, ctx, "separate chain uses"):
		ctx.end_test()
		return
	var ids: Array = Fixture.card_ids_of(&"tiesuolianhuan")
	var slash := int(Fixture.card_ids_of(definition)[0])
	var groups: Array = [[2, 3], [4, 5]] if seats == 5 else [[2, 3], [4, 5], [6, 7], [1]]
	var hand: Array = ids.slice(0, groups.size())
	hand.append(slash)
	ctx.check(Fixture.give(session, 1, hand), "own separate chain cards and elemental slash")
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_QILIN).ok, "long weapon makes both group origins legal slash targets")
	ctx.check(Fixture.advance_to_play(session), "human play phase reached")
	var expected_chained: Array = []
	for index in range(groups.size()):
		ctx.check(Fixture.use_card(session, 1, int(ids[index]), groups[index]).accepted, "actually use a different iron-chain card")
		_settle(session, ctx)
		expected_chained.append_array(groups[index])
		for seat in expected_chained:
			ctx.check(session.store.player(int(seat)).has_flag(Enums.StateFlag.CHAINED), "previous chain use stays active for seat %d" % int(seat))
	ctx.eq(Fixture.actions(session, "chain_toggle").size(), expected_chained.size(), "every target was chained through real card resolution")
	var hp := {}
	for seat in session.state.seat_id_list(): hp[int(seat)] = int(session.store.player(int(seat)).health)
	# The full save must preserve flags from all separate uses and their history.
	var snapshot := Full.export_session(session)
	var restored := Full.restore(snapshot)
	ctx.check(restored.get("ok", false), "restore mixed chain origins")
	if not restored.get("ok", false):
		session.close()
		ctx.end_test()
		return
	for candidate in [session, restored.session]:
		ctx.check(Fixture.use_card(candidate, 1, slash, [origin]).accepted, "actual elemental slash hits chosen group")
		_settle(candidate, ctx)
		var damage: Array = candidate.journal.by_type(&"DAMAGE_APPLIED")
		var actual: Array = []
		for event in damage:
			actual.append(int(event.target_seat_id))
			ctx.eq(int(event.amount), 1, "each target receives original fixed damage once")
			ctx.eq(int(event.source_seat_id), 1, "same damage source for every group")
			ctx.eq(int(event.attribute), Cards.DamageAttribute.FIRE if definition == &"huosha" else Cards.DamageAttribute.THUNDER, "same elemental attribute for every group")
		var expected: Array = [origin]
		for seat in candidate.kernel.seat_ring_counter_clockwise(1):
			if int(seat) != origin and expected_chained.has(int(seat)): expected.append(int(seat))
		ctx.eq(actual, expected, "all chained groups conduct in the rule's seating order")
		ctx.eq(Fixture.actions(candidate, "chain_conduction").size(), 1, "only one global conduction batch")
		for seat in candidate.state.seat_id_list():
			var player: RefCounted = candidate.store.player(int(seat))
			ctx.eq(player.health, hp[int(seat)] - (1 if expected_chained.has(int(seat)) else 0), "health changes according to global chained state")
			ctx.check(not player.has_flag(Enums.StateFlag.CHAINED), "every damaged chained character resets")
	ctx.eq(Full.summaries(session), Full.summaries(restored.session), "restored conduction identical to original")
	session.close()
	restored.session.close()
	ctx.end_test()

func _settle(session: RefCounted, ctx: RefCounted) -> void:
	for step in range(200):
		var advanced: RefCounted = session.advance()
		if str(advanced.status) in ["ERROR", "SPEC_GAP", "FINISHED"]:
			ctx.check(false, "unexpected settlement stop: " + advanced.to_line())
			return
		var request: RefCounted = session.pending_request()
		if request == null: continue
		if request.context.get("phase", "") == "PLAY": return
		if request.kind_token() == "CHOOSE_CARDS" and request.can_pass:
			ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass intervening nullify or dodge")
		else:
			ctx.check(false, "unexpected response: " + str(request.context))
			return
	ctx.check(false, "settlement budget exceeded")
