## Focused public-flow regressions for defects found in whole games.
extends RefCounted
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F5Fixture = preload("res://tests/fixtures/f5_fixture.gd")
const Regression = preload("res://src/ai/sessions/headless_regression.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Writer = preload("res://src/rules/records/record_writer.gd")
const Replay = preload("res://src/ai/controllers/compact_replay_controller.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Journal = preload("res://src/rules/records/event_journal.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f5_integration_fixes")
	ctx.begin_test("F5 fire attack to self with last hand card ends without impossible show or damage")
	var session: RefCounted = Fixture.new_session(505001)
	Fixture.give(session, 1, [Fixture.C_HUOGONG])
	Fixture.advance_to_play(session)
	var excess: Array = session.zones.cards_in(Zones.hand(1))
	excess.erase(Fixture.C_HUOGONG)
	if not excess.is_empty(): session.zones.move_cards(session.zones.make_request(Zones.hand(1), Zones.DISCARD_PILE, excess, &"test_setup"))
	# Reissue after test-only hand setup; do not submit against stale dependencies.
	session.kernel.consume_pending_request()
	session.advance()
	var health: int = session.state.player(1).health
	ctx.check(Fixture.use_card(session, 1, Fixture.C_HUOGONG, [1]).accepted, "self target legal before use")
	var result: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(result.stop_reason, "stop_at_turn", "effect finishes and next turn reached")
	ctx.eq(Fixture.ask_seats(result.asks, "huogong_show").size(), 0, "no impossible show request")
	ctx.eq(session.state.player(1).health, health, "no fabricated fire damage")
	ctx.check(session.zones.cards_in(Zones.DISCARD_PILE).has(Fixture.C_HUOGONG), "used fire attack discarded")
	session.close()
	ctx.end_test()

	ctx.begin_test("F5 nested event log text independent of dictionary insertion order")
	var journal_a := Journal.new()
	var journal_b := Journal.new()
	journal_a.append(&"TEST", {"context": {"z": [{"b": 2, "a": 1}], "a": 0}})
	journal_b.append(&"TEST", {"context": {"a": 0, "z": [{"a": 1, "b": 2}]}})
	ctx.eq(journal_a.to_lines(), journal_b.to_lines(), "nested log field order stable after save decode")
	ctx.end_test()

	ctx.begin_test("F5 cross-zone discard sorts textual zone IDs independently of StringName intern order")
	session = Fixture.new_session(505003)
	Fixture.give(session, 1, [Fixture.C_SHA_BLACK])
	Fixture.place_equipment(session, 1, Fixture.C_EQ_ZHANGBA)
	ctx.check(session.kernel.send_to_discard([Fixture.C_SHA_BLACK, Fixture.C_EQ_ZHANGBA], &"f5_order_control").ok, "both zones discarded through public kernel")
	var sources: Array = []
	for event in session.journal.by_type(&"ZONE_MOVE"):
		if event.get("reason") == "f5_order_control": sources.append(event.source_zone_id)
	ctx.eq(sources, [String(Zones.equipment(1)), String(Zones.hand(1))], "lexical equipment before hand despite input and intern order")
	session.close()
	ctx.end_test()

	ctx.begin_test("F5 vision candidates accepted; self target from other action union rejected with zero side effects")
	session = Fixture.new_session(505002)
	Fixture.give(session, 1, [Fixture.C_SHA_BLACK, Fixture.C_HUOGONG, Fixture.C_TIESUO])
	Fixture.place_equipment(session, 1, Fixture.C_EQ_ZHANGBA)
	ctx.check(Fixture.advance_to_play(session), "play reached")
	var request: RefCounted = session.pending_request()
	var target := -1
	for action in request.actions:
		if action.get("name") == "use_vision_slash":
			target = int(action.targets[0])
			ctx.check(request.target_candidates.has(target), "every vision candidate enters request")
	ctx.check(target > 0, "vision action exists")
	var before := Full.summaries(session)
	var invalid_recast: RefCounted = session.submit_decision(1, Fixture.answer(session, {"kind": "CHOOSE_ACTION", "action_kind": "recast", "card_id": Fixture.C_SHA_BLACK}))
	ctx.check(not invalid_recast.accepted, "other use-card candidates cannot become recast cards")
	ctx.eq(Full.summaries(session), before, "invalid recast no side effects")
	var invalid: RefCounted = session.submit_decision(1, Fixture.answer(session, {"kind": "CHOOSE_ACTION", "action_kind": "use_vision_slash", "targets": [1]}))
	ctx.check(not invalid.accepted, "self cannot bypass vision target rule through fire attack union")
	ctx.eq(Full.summaries(session), before, "invalid vision no side effects")
	var vision := {"kind": "CHOOSE_ACTION", "action_kind": "use_vision_slash", "targets": [target]}
	for materials in [[], [Fixture.C_SHA_BLACK], [Fixture.C_SHA_BLACK, Fixture.C_SHA_BLACK], [Fixture.C_SHA_BLACK, Fixture.C_EQ_ZHANGBA]]:
		var direct := vision.duplicate()
		direct["option"] = F2Enums.VISION_SLASH_CONFIRM_CARDS
		direct["card_ids"] = materials
		var answer: Dictionary = Fixture.answer(session, direct)
		ctx.check(not session.preview_decision(str(request.request_id), answer).ok, "preview rejects invalid materials: %s" % str(materials))
		ctx.check(not session.submit_decision(1, answer).accepted, "submit rejects invalid materials: %s" % str(materials))
	ctx.eq(Full.summaries(session), before, "invalid materials have no side effects")
	# Older UI records included material IDs in the declaration before answering the card request.
	vision["card_ids"] = [Fixture.C_HUOGONG, Fixture.C_TIESUO]
	ctx.check(session.submit_decision(1, Fixture.answer(session, vision)).accepted, "legacy vision declaration still accepted")
	session.advance()
	ctx.eq(session.pending_request().context.get("reason"), "vision_slash_cards", "cost requested through normal protocol")
	session.close()
	ctx.end_test()

	ctx.begin_test("F5 compact and default full recording execute identical rule inputs and events")
	var compact: RefCounted = F5Fixture.new_runner(500100, 5)
	var full: RefCounted = F5Fixture.new_runner(500100, 5)
	full.writer = Writer.new()
	full.writer.begin(full.session, full.registry.snapshot())
	for index in range(6):
		ctx.check(compact.tick().ok and full.tick().ok, "both legal tick %d" % index)
	ctx.eq(Full.summaries(compact.session), Full.summaries(full.session), "record mode cannot change rules")
	ctx.check(full.writer.requires_input_summaries, "full default retains per-input hashes")
	ctx.check(full.writer.record.inputs[0].has("before"), "full default still records intermediate state")
	compact.writer.seal(compact.session)
	var replay := Replay.replay(compact.export_record())
	ctx.check(replay.ok, "compact control replay")
	if replay.ok:
		ctx.eq(Full.summaries(replay.session), Full.summaries(full.session), "replay agrees with full mode")
		replay.session.close()
	compact.close()
	full.close()
	ctx.end_test()
