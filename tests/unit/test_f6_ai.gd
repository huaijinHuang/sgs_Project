extends RefCounted
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Registry = preload("res://src/ai/sessions/controller_registry.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")

func _observation() -> Dictionary:
	return {"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"own_hand_card_ids": [1, 2, 3], "own_hand": [
			{"card_id": 1, "definition_id": "shan", "rank": 2},
			{"card_id": 2, "definition_id": "sha", "rank": 12},
			{"card_id": 3, "definition_id": "shandian", "rank": 7}], "processing": [],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "loyalist", "health": 3, "max_health": 4, "alive": true},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "health": 3, "max_health": 5, "alive": true},
			{"seat_id": 3, "camp_id": "", "identity_id": "", "health": 4, "max_health": 4, "alive": true, "hand_count": 2},
			{"seat_id": 4, "camp_id": "camp_rebel", "identity_id": "rebel", "health": 1, "max_health": 4, "alive": true, "hand_count": 0}]}

func _request(kind: String) -> Dictionary:
	return {"kind_token": kind, "candidates_visible": true, "session_id": "fixed", "seq": 1, "context": {}}

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f6_ai")
	ctx.begin_test("configuration rejects unknown difficulty and invalid delays")
	var ai := AI.new()
	ctx.check(not ai.configure("cheat"), "unknown rejected")
	ctx.check(not ai.configure("normal", -1), "negative delay rejected")
	ctx.check(not ai.configure("normal", 60001), "excess delay rejected")
	for level in AI.DIFFICULTIES: ctx.check(ai.configure(level), "supported " + level)
	ctx.end_test()

	ctx.begin_test("three tiers protect publicly known ally including group attacks")
	var obs := _observation()
	var req := _request("CHOOSE_ACTION")
	req.actions = [{"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [2]}, {"name": "use_card", "card_id": 3, "definition_id": "nanmanruqin", "targets": []}, {"name": "pass"}]
	for level in ["easy", "normal", "hard"]:
		ai = AI.new()
		ai.configure(level)
		ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "safe " + level)
	ctx.end_test()

	ctx.begin_test("normal chooses wounded enemy rather than lowest card or seat")
	ai = AI.new()
	req.actions = [{"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [3]}, {"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [4]}, {"name": "pass"}]
	ctx.eq(ai.choose(obs, req).payload.targets, [4], "focus revealed low-health enemy")
	ctx.end_test()

	ctx.begin_test("quality tiers retain defensive card during discard")
	req = _request("CHOOSE_CARDS")
	req.merge({"card_candidates": [1, 2, 3], "min_count": 1, "max_count": 1, "context": {"reason": "discard_phase"}}, true)
	ai = AI.new()
	ai.configure("easy")
	ctx.eq(ai.choose(obs, req).payload.card_ids, [1], "easy coarse choice")
	for level in ["normal", "hard"]:
		ai = AI.new()
		ai.configure(level)
		ctx.eq(ai.choose(obs, req).payload.card_ids, [3], "retain shan " + level)
	ctx.end_test()

	ctx.begin_test("public lord attacks infer tendency exactly once and persist")
	ai = AI.new()
	ai.configure("hard")
	obs.public_events = [{"seq": 4, "type": "DAMAGE_APPLIED", "payload": {"source_seat_id": 3, "target_seat_id": 2}}]
	ai.choose(obs, req)
	ctx.eq(ai.lord_tendency.get(3), 2, "public damage evidence")
	ai.choose(obs, req)
	ctx.eq(ai.lord_tendency.get(3), 2, "cursor prevents repeat")
	obs.public_events.append({"seq": 5, "type": "HEALTH_RECOVERED", "payload": {"source_seat_id": 3, "seat_id": 2}})
	ai.choose(obs, req)
	ctx.eq(ai.lord_tendency.get(3), 0, "public rescue counterevidence")
	var clone := AI.new()
	ctx.check(clone.restore(ai.snapshot()), "restore beliefs")
	ctx.eq(clone.snapshot(), ai.snapshot(), "all state preserved")
	ctx.end_test()

	ctx.begin_test("hard tendency changes target preference using only public evidence")
	obs = _observation()
	obs.players[3].camp_id = ""
	obs.players[3].identity_id = ""
	obs.players[3].health = 4
	req = _request("CHOOSE_ACTION")
	req.actions = [{"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [3]}, {"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [4]}, {"name": "pass"}]
	obs.public_events = [{"seq": 1, "type": "DAMAGE_APPLIED", "payload": {"source_seat_id": 3, "target_seat_id": 2}}, {"seq": 2, "type": "HEALTH_RECOVERED", "payload": {"source_seat_id": 4, "seat_id": 2}}]
	ai = AI.new()
	ai.configure("hard")
	ctx.eq(ai.choose(obs, req).payload.targets, [3], "attack inferred opponent")
	ctx.end_test()

	ctx.begin_test("own high-rank pin dian and public harvest value")
	ai = AI.new()
	req = _request("CHOOSE_CARDS")
	req.merge({"card_candidates": [1, 2, 3], "min_count": 1, "max_count": 1, "context": {"reason": "pin_dian_submit"}}, true)
	ctx.eq(ai.choose(obs, req).payload.card_ids, [2], "rank12 chosen")
	obs.processing = [{"card_id": 20, "definition_id": "shandian"}, {"card_id": 21, "definition_id": "tao"}]
	req.card_candidates = [20, 21]
	req.context.reason = "harvest_choose"
	ctx.eq(ai.choose(obs, req).payload.card_ids, [21], "public pool tao selected")
	ctx.end_test()

	ctx.begin_test("rescue friends and self, pass enemy or unknown rescue")
	req.card_candidates = [1]
	req.can_pass = true
	req.context = {"reason": "rescue_dying", "dying_seat_id": 2}
	ctx.eq(ai.choose(obs, req).payload.card_ids, [1], "save known lord")
	req.context.dying_seat_id = 1
	ctx.eq(ai.choose(obs, req).payload.card_ids, [1], "save self")
	req.context.dying_seat_id = 4
	ctx.check(ai.choose(obs, req).payload.get("pass", false), "do not save opponent")
	ctx.end_test()

	ctx.begin_test("unsupported mode, wrong observer and unknown request fail explicitly")
	req = _request("NEW_KIND")
	ctx.check(not ai.choose(obs, req).ok, "unknown request")
	req.candidates_visible = false
	ctx.check(not ai.choose(obs, req).ok, "not own request")
	req.candidates_visible = true
	obs.mode_id = "custom"
	ctx.check(not ai.choose(obs, req).ok, "unsupported mode")
	ctx.end_test()

	ctx.begin_test("controller snapshot tampering fails atomically")
	ai = AI.new()
	var original := ai.snapshot()
	for key in ["policy_id", "policy_version", "schema", "difficulty", "decisions", "event_cursor", "think_delay_ms", "lord_tendency"]:
		var bad := original.duplicate(true)
		bad[key] = "invalid"
		ctx.check(not ai.restore(bad), "reject " + key)
		ctx.eq(ai.snapshot(), original, "no partial mutation " + key)
	var bad := original.duplicate(true)
	bad.policy_version = "1"
	ctx.check(not ai.restore(bad), "preliminary F6 policy version explicitly rejected")
	bad = original.duplicate(true)
	bad.lord_tendency = {99: 2}
	ctx.check(not ai.restore(bad), "seat range")
	bad.lord_tendency = {2: 13}
	ctx.check(not ai.restore(bad), "belief range")
	ctx.end_test()

	ctx.begin_test("secret identity changes do not change visible decisions")
	var runner: RefCounted = Fixture.new_runner(61001, 5, "hard")
	ctx.check(runner != null, "fixture")
	if runner != null:
		runner.session.advance()
		var seat: int = runner.session.pending_request().seat_id
		var before: Dictionary = runner.observe(seat)
		var hidden: Array = []
		for player in runner.session.state.players.values():
			if player.seat_id != seat and not player.is_lord: hidden.append(player)
		if hidden.size() >= 2:
			var identity: StringName = hidden[0].identity_id
			var camp: StringName = hidden[0].camp_id
			hidden[0].identity_id = hidden[1].identity_id
			hidden[0].camp_id = hidden[1].camp_id
			hidden[1].identity_id = identity
			hidden[1].camp_id = camp
		var after: Dictionary = runner.observe(seat)
		ctx.eq(Canonical.digest(before), Canonical.digest(after), "no hidden identity crosses projection")
		var a := AI.new()
		var b := AI.new()
		a.configure("hard")
		b.configure("hard")
		ctx.eq(a.choose(before, before.pending_request), b.choose(after, after.pending_request), "same visible decision")
		runner.close()
	ctx.end_test()

	ctx.begin_test("registry preserves policy and rejects unknown AI")
	var registry := Registry.new()
	ai = AI.new()
	ai.configure("hard", 8)
	ctx.check(registry.register(1, ai), "register tier")
	var restored := Registry.from_snapshot(registry.snapshot(), [1, 2, 3, 4, 5])
	ctx.check(restored.ok, "registry restoration")
	if restored.ok: ctx.eq(restored.registry.snapshot(), registry.snapshot(), "policy restored")
	bad = registry.snapshot()
	bad[1].policy_id = "unknown"
	ctx.check(not Registry.from_snapshot(bad, [1, 2, 3, 4, 5]).ok, "unknown rejected")
	ctx.end_test()

	ctx.begin_test("nonblocking display delay leaves rules and input deterministic")
	var slow: RefCounted = Fixture.new_runner(61002, 5, "normal")
	var fast: RefCounted = Fixture.new_runner(61002, 5, "normal")
	for controller in slow.registry.controllers.values(): controller.think_delay_ms = 60
	ctx.eq(slow.tick().status, "NEED_INPUT", "waiting boundary")
	ctx.eq(slow.session.state.input_seq, 0, "no premature input")
	ctx.eq(fast.tick().status, "ACCEPTED", "zero delay")
	OS.delay_msec(65)
	ctx.eq(slow.tick().status, "ACCEPTED", "single delayed decision")
	ctx.eq(Full.summaries(slow.session), Full.summaries(fast.session), "display wallclock excluded")
	ctx.eq(slow.session.state.input_seq, 1, "exactly one input")
	slow.close()
	fast.close()
	ctx.end_test()

	ctx.begin_test("live wait snapshot resets wallclock and restores beliefs")
	runner = Fixture.new_runner(61003, 5, "hard")
	for controller in runner.registry.controllers.values(): controller.think_delay_ms = 60
	ctx.eq(runner.tick().status, "NEED_INPUT", "original waiting before decision")
	var copy := Runner.new()
	ctx.check(copy.load_snapshot(runner.snapshot()).ok, "complete runner restored")
	ctx.eq(copy.registry.snapshot(), runner.registry.snapshot(), "controller state")
	ctx.eq(copy.tick().status, "NEED_INPUT", "loaded clock restarts display wait")
	OS.delay_msec(65)
	ctx.eq(copy.tick().status, runner.tick().status, "next response status")
	ctx.eq(Full.summaries(copy.session), Full.summaries(runner.session), "next authoritative summaries")
	copy.close()
	runner.close()
	ctx.end_test()

	ctx.begin_test("saved AI cursor and belief seats are checked against the restored session")
	runner = Fixture.new_runner(61004, 5, "hard")
	runner.tick()
	var saved: Dictionary = runner.snapshot()
	var target_seat: int = saved.controllers.keys()[0]
	var loader := Runner.new()
	bad = saved.duplicate(true)
	bad.controllers[target_seat].event_cursor = runner.session.journal.size() + 1
	ctx.check(not loader.load_snapshot(bad).ok, "future event cursor rejected")
	bad = saved.duplicate(true)
	bad.controllers[target_seat].lord_tendency = {8: 2}
	ctx.check(not loader.load_snapshot(bad).ok, "nonexistent belief seat rejected")
	loader.close()
	runner.close()
	ctx.end_test()

	ctx.begin_test("chain flags use the actual public array and exact discard counts")
	obs = _observation()
	obs.players[1].flags = ["CHAINED"]
	ai = AI.new()
	ai.configure("hard")
	req = _request("CHOOSE_ACTION")
	req.actions = [{"name": "use_card", "definition_id": "tiesuolianhuan", "card_id": 3, "targets": [2]}, {"name": "pass"}]
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "unchain known ally")
	req = _request("CHOOSE_CARDS")
	req.merge({"card_candidates": [1, 2, 3], "min_count": 2, "max_count": 2, "context": {"reason": "discard_phase"}}, true)
	ctx.eq(ai.choose(obs, req).payload.card_ids, [3, 2], "exact two and retain defense")
	req.max_count = -1
	ctx.eq(ai.choose(obs, req).payload.card_ids.size(), 2, "unlimited maximum still minimum")
	ctx.end_test()

	ctx.begin_test("unknown opposing card faces cannot affect projected AI decisions")
	runner = Fixture.new_runner(61005, 5, "hard")
	runner.session.advance()
	var observer: int = runner.session.pending_request().seat_id
	var first: Dictionary = runner.observe(observer)
	var changed := 0
	for player in runner.session.state.players.values():
		if player.seat_id == observer: continue
		for card_id in runner.session.zones.cards_in(player.hand_zone_id):
			runner.session.state.cards[card_id].definition_id = &"tao"
			changed += 1
	var second: Dictionary = runner.observe(observer)
	ctx.check(changed > 0, "actual hidden hand perturbation")
	ctx.eq(Canonical.digest(first), Canonical.digest(second), "hidden faces remain absent")
	var ai_a := AI.new()
	var ai_b := AI.new()
	ai_a.configure("hard")
	ai_b.configure("hard")
	ctx.eq(ai_a.choose(first, first.pending_request), ai_b.choose(second, second.pending_request), "visible-only decision unchanged")
	runner.close()
	ctx.end_test()

	ctx.begin_test("target option confirmation and judgment stay within visible candidates")
	ai = AI.new()
	ai.configure("hard")
	obs = _observation()
	req = _request("CHOOSE_TARGETS")
	req.merge({"target_candidates": [2, 4], "min_targets": 1, "max_targets": 1}, true)
	ctx.eq(ai.choose(obs, req).payload.targets, [4], "enemy target from candidates")
	for kind in ["CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE"]:
		req = _request(kind)
		req.options = ["heart", "spade"]
		req.context = {"rank_min": 5, "rank_max": 9}
		var answer := ai.choose(obs, req)
		ctx.check(answer.ok and req.options.has(answer.payload.option), "candidate option " + kind)
		if kind == "JUDGMENT_CHOICE": ctx.eq(answer.payload.rank, 5, "rank boundary")
	ctx.end_test()

	ctx.begin_test("spy preserves the lord before duel and attacks lord in the final duel")
	ai = AI.new()
	ai.configure("hard")
	obs = _observation()
	obs.players[0].camp_id = "camp_spy"
	obs.players[0].identity_id = "spy"
	obs.players[1].health = 1
	req = _request("CHOOSE_ACTION")
	req.actions = [{"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [2]}, {"name": "use_card", "card_id": 2, "definition_id": "sha", "targets": [3]}, {"name": "pass"}]
	ctx.eq(ai.choose(obs, req).payload.targets, [3], "revealed lord still needed before duel")
	obs.players[2].alive = false
	obs.players[3].alive = false
	req.actions.remove_at(1)
	ctx.eq(ai.choose(obs, req).payload.targets, [2], "lord becomes final-duel target")
	ctx.end_test()
