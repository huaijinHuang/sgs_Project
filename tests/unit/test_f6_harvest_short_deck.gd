extends RefCounted
const F3 = preload("res://tests/fixtures/f3_fixture.gd")
const F4 = preload("res://tests/fixtures/f4a_fixture.gd")
const Helpers = preload("res://tests/unit/test_f4a_harvest_pool.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Session = preload("res://src/rules/state/game_session.gd")

func _setup(ctx: RefCounted, keep: int, discard_count: int, seed_value: int) -> RefCounted:
	var session: RefCounted = F4.new_session(seed_value)
	ctx.check(F3.give(session, 1, [F3.C_WUGU]), "own harvest card")
	ctx.check(F3.advance_to_play(session), "real play boundary")
	var deck: Array = session.zones.cards_in(Zones.MAIN_DECK)
	var discarded: Array = deck.slice(keep, keep + discard_count)
	if not discarded.is_empty(): ctx.check(session.zones.move_cards(session.zones.make_request(Zones.MAIN_DECK, Zones.DISCARD_PILE, discarded, &"test_short_deck")).ok, "controlled discard")
	var rest: Array = deck.slice(keep + discard_count)
	var outside: StringName = Zones.out_of_game(Session.TEST_OUT_OF_GAME_SOURCE)
	if not rest.is_empty(): ctx.check(session.zones.move_cards(session.zones.make_request(Zones.MAIN_DECK, outside, rest, &"test_short_deck")).ok, "controlled short deck")
	ctx.check(F3.use_card(session, 1, F3.C_WUGU, session.state.alive_seat_id_list()).accepted, "ordinary legal harvest")
	return session

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f6_harvest_short_deck")
	var helpers := Helpers.new()
	ctx.begin_test("partial main deck then reshuffle extends one pool atomically and survives snapshot")
	var session: RefCounted = _setup(ctx, 1, 6, 670001)
	var request: RefCounted = helpers._drive_to_choose(session)
	ctx.check(request != null, "real pool choice exists")
	if request != null:
		var pool_id := int(request.context.pool_id)
		ctx.eq(request.card_candidates.size(), 5, "full unique target-count reveal")
		ctx.eq(session.zones.collect_invariant_violations().size(), 0, "one-card-one-zone")
		ctx.eq(session.kernel.collect_pool_consistency_problems().size(), 0, "member, zone, tag consistency")
		var original := Full.summaries(session)
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "full waiting snapshot validates extended pool: " + str(restored))
		if restored.ok:
			ctx.eq(Full.summaries(restored.session), original, "restore summaries")
			ctx.eq(helpers._drive_harvest_to_end(restored.session).gained, 5, "restored gain count")
			ctx.eq(helpers._drive_harvest_to_end(session).gained, 5, "original gain count")
			ctx.eq(Full.summaries(restored.session), Full.summaries(session), "continued summaries")
			restored.session.close()
		else:
			helpers._drive_harvest_to_end(session)
		ctx.check(session.kernel.transient_pool(pool_id).closed, "pool closed normally")
	session.close()
	ctx.end_test()

	ctx.begin_test("partial main with empty discard reveals fewer cards without duplicate or forced empty choice")
	session = _setup(ctx, 1, 0, 670002)
	request = helpers._drive_to_choose(session)
	ctx.check(request != null, "one actual card may be selected")
	if request != null:
		ctx.eq(request.card_candidates.size(), 1, "one candidate")
		ctx.eq(request.seat_id, 1, "short pool still offers the only card to the source first")
		var result := helpers._drive_harvest_to_end(session)
		ctx.check(result.ok, "remaining empty targets skip")
		ctx.eq(result.gained, 1, "one gain only")
		ctx.eq(session.kernel.collect_pool_consistency_problems().size(), 0, "clean tags")
	session.close()
	ctx.end_test()

	ctx.begin_test("both decks empty creates no pool and no empty mandatory request")
	session = _setup(ctx, 0, 0, 670003)
	var result := helpers._drive_harvest_to_end(session)
	ctx.check(result.ok, "no prepare error")
	ctx.eq(result.gained, 0, "no invented card")
	ctx.eq(session.state.next_pool_id, 0, "no pool allocated")
	session.close()
	ctx.end_test()

	ctx.begin_test("extension rejects foreign owner and extension after taking with no partial mutation")
	session = _setup(ctx, 1, 6, 670004)
	request = helpers._drive_to_choose(session)
	ctx.check(request != null, "real extended pool")
	if request != null:
		var pool: RefCounted = session.kernel.transient_pool(int(request.context.pool_id))
		var extra: int = session.zones.cards_in(Zones.MAIN_DECK)[0]
		var move: RefCounted = session.zones.make_request(Zones.MAIN_DECK, Zones.PROCESSING, [extra], &"invalid_extend")
		move.transient_pool_id = pool.pool_id
		move.transient_pool_mode = &"extend"
		move.pool_initial_card_ids = [extra]
		move.pool_owner_frame_id = pool.owner_frame_id + 1
		move.pool_source_card_id = pool.source_card_id
		move.pool_source_seat_id = pool.source_seat_id
		move.pool_scope_id = pool.scope_id
		var before := Full.summaries(session)
		ctx.check(not session.zones.move_cards(move).ok, "foreign owner rejected")
		ctx.eq(Full.summaries(session), before, "rejection leaves authority unchanged")
		ctx.check(session.kernel.take_pool_card(pool.pool_id, int(pool.remaining_card_ids[0]), 1, &"test_take").ok, "real take")
		move.pool_owner_frame_id = pool.owner_frame_id
		before = Full.summaries(session)
		ctx.check(not session.zones.move_cards(move).ok, "no extension after take")
		ctx.eq(Full.summaries(session), before, "no post-take partial mutation")
	session.close()
	ctx.end_test()
