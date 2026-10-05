extends RefCounted
const AI = preload("res://src/ai/controllers/uniform_ai_controller.gd")
const Rng = preload("res://src/rules/randomness/rng_service.gd")
const Fixture = preload("res://tests/fixtures/f6_random_fixture.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Replay = preload("res://src/ai/controllers/random_replay_controller.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
var root: String = "res://.local/F6Random/tests"

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f6_uniform_ai")
	ctx.begin_test("exact uniform actions and stable visible candidates, no identity heuristic")
	var request := {"candidates_visible": true, "kind_token": "CHOOSE_ACTION", "actions": [{"name": "pass"}, {"name": "use_card", "card_id": 1, "targets": [2]}, {"name": "use_card", "card_id": 1, "targets": [2]}]}
	var stable := AI.stable(request.actions)
	ctx.eq(stable.size(), 2, "duplicate semantic action removed")
	for index in range(2):
		var result := AI.new().choose({"ok": true}, request, [{"low": 0, "high": 1, "value": index}])
		ctx.check(result.ok and result.has("payload"), "each legal branch accepted")
		ctx.eq(result.payload.action_kind, stable[index].name, "one ticket per action, including pass")
		request.actions.reverse()
		ctx.eq(AI.new().choose({"ok": true, "hidden_identity": "irrelevant"}, request, [{"low": 0, "high": 1, "value": index}]).payload, result.payload, "order and extraneous identity do not influence choice")
	ctx.end_test()
	ctx.begin_test("exact subset uniformity and independent pass/count branches")
	var counts := {}
	for first in range(3):
		for second in range(1, 3):
			var req := {"candidates_visible": true, "kind_token": "CHOOSE_CARDS", "card_candidates": [1, 2, 3], "min_count": 2, "max_count": 2}
			var choice := AI.new().choose({"ok": true}, req, [{"low": 0, "high": 0, "value": 0}, {"low": 0, "high": 2, "value": first}, {"low": 1, "high": 2, "value": second}])
			var values: Array = choice.payload.card_ids
			var key := str(values)
			counts[key] = int(counts.get(key, 0)) + 1
	ctx.eq(counts.size(), 3, "all three unordered subsets")
	for value in counts.values(): ctx.eq(value, 2, "each subset has exactly two equally likely ordered paths")
	for kind in ["CHOOSE_CARDS", "CHOOSE_TARGETS"]:
		var req := {"candidates_visible": true, "kind_token": kind, "card_candidates": [1, 2], "target_candidates": [1, 2], "min_count": 0, "max_count": 2, "min_targets": 0, "max_targets": 2, "can_pass": true}
		var branch_high: int = 3 if kind == "CHOOSE_CARDS" else 2
		if kind == "CHOOSE_CARDS":
			var choice := AI.new().choose({"ok": true}, req, [{"low": 0, "high": 3, "value": 3}])
			ctx.check(choice.ok and choice.payload.get("pass", false), "explicit card pass is fourth branch")
		var zero := AI.new().choose({"ok": true}, req, [{"low": 0, "high": branch_high, "value": 0}])
		ctx.eq(zero.payload.get("card_ids", zero.payload.get("targets")), [], "zero-selection branch preserved separately")
	ctx.end_test()
	ctx.begin_test("options confirmations judgment ranges and vision cost")
	for kind in ["CHOOSE_OPTION", "CONFIRM_SKILL"]:
		var req := {"candidates_visible": true, "kind_token": kind, "options": ["a", "b", "pass"], "can_pass": true, "context": {}}
		ctx.eq(AI.new().choose({"ok": true}, req, [{"low": 0, "high": 2, "value": 2}]).payload.option, "pass", "enumerated pass equal branch")
		var no_pass := {"candidates_visible": true, "kind_token": kind, "options": ["a"], "can_pass": true}
		ctx.eq(AI.new().choose({"ok": true}, no_pass, [{"low": 0, "high": 0, "value": 0}]).payload.option, "a", "can_pass alone does not invent an option")
	var judgment := {"candidates_visible": true, "kind_token": "JUDGMENT_CHOICE", "options": ["spade"], "context": {"need_rank": true, "rank_min": 1, "rank_max": 13}}
	for rank in range(1, 14):
		ctx.eq(AI.new().choose({"ok": true}, judgment, [{"low": 0, "high": 0, "value": 0}, {"low": 1, "high": 13, "value": rank}]).payload.rank, rank, "every rank reachable")
	judgment.context.need_rank = false
	ctx.check(not AI.new().choose({"ok": true}, judgment, [{"low": 0, "high": 0, "value": 0}]).payload.has("rank"), "no unsolicited rank")
	var vision := {"candidates_visible": true, "kind_token": "CHOOSE_ACTION", "actions": [{"name": "use_vision_slash", "targets": [2]}]}
	var result := AI.new().choose({"ok": true, "own_hand_card_ids": [1, 2, 3]}, vision, [{"low": 0, "high": 0, "value": 0}, {"low": 0, "high": 2, "value": 2}, {"low": 1, "high": 2, "value": 1}])
	ctx.eq(result.payload.card_ids, [2, 3], "vision conditional two-card cost")
	ctx.end_test()
	ctx.begin_test("reject invisible unknown empty ranges bad tickets and versions")
	ctx.check(not AI.new().choose({"ok": true}, {"candidates_visible": false}).ok, "invisible rejected")
	ctx.check(not AI.new().choose({"ok": true}, {"candidates_visible": true, "kind_token": "UNKNOWN"}).ok, "unknown rejected")
	ctx.check(not AI.new().choose({"ok": true}, {"candidates_visible": true, "kind_token": "CHOOSE_ACTION", "actions": []}).ok, "empty rejected")
	var req := {"candidates_visible": true, "kind_token": "CHOOSE_OPTION", "options": ["a", "b"]}
	for ticket in [{"low": 0, "high": 1, "value": 2}, {"low": 0, "high": 2, "value": 1}, {"low": 0, "high": 1, "value": "1"}]: ctx.check(not AI.new().choose({"ok": true}, req, [ticket]).ok, "invalid ticket rejected")
	ctx.check(not AI.new().restore({"policy_id": "uniform-visible", "policy_version": "2", "decisions": 0}), "unknown version rejected")
	ctx.end_test()
	ctx.begin_test("32 fixed seed frequency evidence for candidate lengths 2 3 7")
	var evidence: Array = []
	for size in [2, 3, 7]:
		for kind in ["CHOOSE_ACTION", "CHOOSE_CARDS", "CHOOSE_TARGETS", "CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE"]:
			var data := _frequency(size, kind)
			ctx.check(data.get("ok", false), "all declared samples produce complete legal-form payloads: " + kind)
			evidence.append(data)
	var file := FileAccess.open(root + "/frequencies.json", FileAccess.WRITE)
	ctx.check(file != null, "frequency evidence persisted")
	if file != null:
		file.store_string(JSON.stringify(evidence, "\t"))
		file.close()
	ctx.end_test()
	for seats in [5, 8]: _four_paths(ctx, seats)

func _frequency(size: int, kind: String) -> Dictionary:
	var candidates: Array = []
	var options: Array = []
	var actions: Array = []
	for index in range(size):
		candidates.append(index)
		options.append(str(index))
		actions.append({"name": "use_card", "card_id": index})
	var request := {"candidates_visible": true, "kind_token": kind, "card_candidates": candidates,
		"target_candidates": candidates, "min_count": 1, "max_count": 1, "min_targets": 1,
		"max_targets": 1, "options": options, "actions": actions, "context": {"need_rank": false}}
	var frequencies: Array = []
	frequencies.resize(size)
	frequencies.fill(0)
	var per_seed: Array = []
	for seed_value in range(11000, 11032):
		var rng := Rng.new()
		rng.initialize(seed_value)
		var controller := AI.new()
		var row: Array = []
		for draw in range(128):
			var tickets: Array = []
			var choice: Dictionary = {}
			for attempt in range(10):
				choice = controller.choose({"ok": true}, request, tickets)
				if not choice.get("ok", false): return {"ok": false, "error": choice.get("error")}
				if choice.has("payload"): break
				var needed: Dictionary = choice.needs_random
				tickets.append({"low": needed.low, "high": needed.high, "value": rng.next_int_in_range(needed.low, needed.high)})
			if not choice.has("payload"): return {"ok": false, "error": "INCOMPLETE_SAMPLING"}
			var payload: Dictionary = choice.payload
			var picked: int = int(payload.get("card_id", payload.get("option", -1)))
			if kind == "CHOOSE_CARDS": picked = int(payload.card_ids[0])
			if kind == "CHOOSE_TARGETS": picked = int(payload.targets[0])
			if picked < 0 or picked >= size: return {"ok": false, "error": "OUT_OF_RANGE"}
			frequencies[picked] += 1
			row.append(picked)
		per_seed.append({"seed": seed_value, "choices": row})
	return {"ok": true, "request_kind": kind, "candidate_count": size, "n": 4096, "frequencies": frequencies, "per_seed": per_seed}

func _four_paths(ctx: RefCounted, seats: int) -> void:
	ctx.begin_test("%d seats uniform repeat real pending save continuation replay and tamper" % seats)
	var runner: RefCounted = Fixture.new_runner(660010 + seats, seats, 1, "hard")
	ctx.check(runner != null, "ordinary opening")
	if runner == null:
		ctx.end_test()
		return
	ctx.check(runner.tick().ok, "one completed tick")
	var boundary: RefCounted = runner.session.advance()
	runner.writer.note_advance(runner.session, -1, String(boundary.status))
	ctx.eq(String(boundary.status), "NEED_INPUT", "real pending save boundary")
	var stem := "%s/%d" % [root, seats]
	ctx.check(runner.save_file(stem + "_save.json").ok, "save real file")
	var result := Lab.run(runner)
	ctx.check(result.ok, "complete game " + str(result.get("error", "")))
	ctx.eq(runner.diagnostics, [], "no illegal input")
	ctx.check(runner.save_record(stem + "_record.json").ok, "record real file")
	if result.ok:
		var lines: Array = Array(runner.session.journal.to_lines())
		var rng: Dictionary = runner.session.rng.snapshot()
		var policies: Dictionary = runner.registry.snapshot()
		var repeated: RefCounted = Fixture.new_runner(660010 + seats, seats, 1, "hard")
		var repeated_result := Lab.run(repeated)
		ctx.check(repeated_result.ok, "repeat complete")
		ctx.eq(repeated_result.get("summaries"), result.summaries, "repeat three summaries")
		ctx.eq(repeated.session.rng.snapshot(), rng, "repeat RNG state/count")
		ctx.eq(Array(repeated.session.journal.to_lines()), lines, "repeat every event line")
		ctx.eq(repeated.registry.snapshot(), policies, "repeat policy state")
		repeated.close()
		var resumed := Runner.new()
		ctx.check(resumed.load_file(stem + "_save.json").ok, "snapshot file loaded and random writer selected")
		var resumed_result := Lab.run(resumed)
		ctx.check(resumed_result.ok, "continued complete")
		ctx.eq(resumed_result.get("summaries"), result.summaries, "continued three summaries")
		ctx.eq(resumed.session.rng.snapshot(), rng, "continued RNG state/count")
		ctx.eq(Array(resumed.session.journal.to_lines()), lines, "continued every event line")
		ctx.eq(resumed.registry.snapshot(), policies, "continued policy state")
		resumed.close()
		var replay := Replay.replay_file(stem + "_record.json")
		ctx.check(replay.ok, "file replay " + str(replay.get("error", "")))
		if replay.ok:
			ctx.eq(Full.summaries(replay.session), result.summaries, "replay three summaries")
			ctx.eq(replay.session.rng.snapshot(), rng, "replay RNG state/count")
			ctx.eq(Array(replay.session.journal.to_lines()), lines, "replay every event line")
			ctx.eq(replay.ai_calls, 0, "no AI replay")
			replay.session.close()
		var record: Dictionary = runner.export_record()
		var random_index := -1
		for index in range(record.operations.size()):
			if record.operations[index].op == "random":
				random_index = index
				break
		ctx.check(random_index >= 0, "random evidence present")
		if random_index >= 0:
			for mutation in ["delete", "value", "request", "count", "reorder", "version"]:
				var bad: Dictionary = record.duplicate(true)
				match mutation:
					"delete": bad.operations.remove_at(random_index)
					"value": bad.operations[random_index].value = bad.operations[random_index].high + 1
					"request": bad.operations[random_index].request_id = "wrong"
					"count": bad.operations[random_index].before.calls += 1
					"reorder": bad.operations[random_index].draw_index += 1
					"version": bad.controllers[1].policy_version = "999"
				bad.erase("digest")
				bad["digest"] = Canonical.digest(bad)
				ctx.check(not Replay.replay(bad).ok, "resigned tampering refused: " + mutation)
	runner.close()
	ctx.end_test()
