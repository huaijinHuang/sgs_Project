extends SceneTree
## Comprehensive F6 Round 4 Bot Verification Probes
## Covers:
## 1. Version registry resolution: v2, v3, v4, v5, v6 without substitution
## 2. Real file save/load continuation: 5-player & 8-player across 30 ticks
## 3. Information isolation: hidden roles, hand cards, and draw deck mutations
## 4. Malformed snapshot rejection: cancelled_actions type safety

const Context = preload("res://tests/framework/test_context.gd")
const Registry = preload("res://src/ai/sessions/controller_registry.gd")
const CurrentAI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Fixture = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")

var ctx := Context.new()
var output_path := "res://.local/GeminiF6Round4_20261019/round4_probes.md"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		output_path = args[0]
	var dir := ProjectSettings.globalize_path(output_path).get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)

	ctx.begin_suite("f6_round4_verification_probes")

	_test_version_registry()
	_test_real_save_continuation()
	_test_information_isolation()
	_test_malformed_snapshot_rejection()

	var file := FileAccess.open(output_path, FileAccess.WRITE)
	if file != null:
		file.store_string(ctx.to_markdown("F6 Round 4 Bot Verification Probes", "Version registry v2-v6, Real save continuation, Information isolation, Malformed rejection", "run_f6_round4_probes.gd"))
		file.close()

	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _test_version_registry() -> void:
	ctx.begin_test("version registry resolution: v2, v3, v4, v5, v6")
	var paths := {
		"2": Registry.BASELINE_DIFFICULTY_PATH,
		"3": Registry.REWORK1_DIFFICULTY_PATH,
		"4": Registry.REWORK2_DIFFICULTY_PATH,
		"5": Registry.REWORK3_DIFFICULTY_PATH,
		"6": "res://src/ai/controllers/difficulty_ai_controller.gd"
	}
	for ver in ["2", "3", "4", "5", "6"]:
		var path: String = paths[ver]
		ctx.check(ResourceLoader.exists(path), "legacy/current script exists for v%s: %s" % [ver, path])
		var script: GDScript = load(path)
		var inst: RefCounted = script.new()
		inst.configure("hard")
		var saved: Dictionary = inst.snapshot()
		ctx.eq(str(saved.policy_version), ver, "snapshot policy_version equals %s" % ver)
		var res := Registry.from_snapshot({1: saved}, [1])
		ctx.check(res.ok, "from_snapshot succeeded for v%s" % ver)
		if res.ok:
			var restored: RefCounted = res.registry.controllers[1]
			var actual_path: String = restored.get_script().resource_path
			ctx.eq(actual_path, path, "v%s restored exact script %s without substitution" % [ver, path])
			ctx.eq(restored.snapshot(), saved, "v%s snapshot perfectly roundtripped" % ver)
	ctx.end_test()

func _test_real_save_continuation() -> void:
	for seats in [5, 8]:
		ctx.begin_test("%d seats v6 actual file save/load and next 30 ticks" % seats)
		var original := Fixture.new_runner(981001 + seats, seats, 1, "new_hard", "new_normal")
		for index in range(25): original.tick()
		var path := "res://.local/GeminiF6Round4_20261019/continuation_%d.json" % seats
		ctx.check(original.save_file(path).ok, "actual file written for %d seats" % seats)
		var restored := Runner.new()
		ctx.check(restored.load_file(path).ok, "actual file loaded for %d seats" % seats)
		ctx.eq(original.registry.snapshot(), restored.registry.snapshot(), "complete v6 controller state restored")
		for index in range(30):
			var a: Dictionary = original.tick()
			var b: Dictionary = restored.tick()
			ctx.eq(a, b, "same tick outcome %d" % index)
			ctx.eq(Full.summaries(original.session), Full.summaries(restored.session), "same rules/events/inputs %d" % index)
			ctx.eq(original.registry.snapshot(), restored.registry.snapshot(), "same policy state %d" % index)
		original.close()
		restored.close()
		ctx.end_test()

func _test_information_isolation() -> void:
	ctx.begin_test("information isolation: hidden roles, hand cards, and draw deck mutations")
	for seats in [5, 8]:
		for seed_val in [950001, 950002, 950003, 950004, 950005]:
			var runner := Fixture.new_runner(seed_val, seats, 1, "new_hard", "baseline_normal")
			runner.session.advance()
			var observer: int = runner.session.pending_request().seat_id
			var before: Dictionary = runner.projected_batch(observer, 0, "ai")
			var hidden: Array = []
			for p in runner.session.state.players.values():
				if p.seat_id != observer and not p.is_lord: hidden.append(p)
			var roles_swapped := false
			for i in range(hidden.size()):
				if roles_swapped: break
				for j in range(i + 1, hidden.size()):
					if hidden[i].identity_id == hidden[j].identity_id: continue
					var tmp_role: StringName = hidden[i].identity_id
					var tmp_camp: StringName = hidden[i].camp_id
					hidden[i].identity_id = hidden[j].identity_id
					hidden[i].camp_id = hidden[j].camp_id
					hidden[j].identity_id = tmp_role
					hidden[j].camp_id = tmp_camp
					roles_swapped = true
					break
			ctx.check(roles_swapped, "distinct hidden roles actually swapped (seats=%d, seed=%d)" % [seats, seed_val])
			var changed_hands := 0
			for p in runner.session.state.players.values():
				if p.seat_id == observer: continue
				for id in runner.session.zones.cards_in(p.hand_zone_id):
					var card: RefCounted = runner.session.state.cards[id]
					card.definition_id = &"sha" if card.definition_id == &"jiu" else &"jiu"
					changed_hands += 1
			ctx.check(changed_hands > 0, "opponents' hidden hand faces changed")
			var deck: RefCounted = runner.session.kernel.store.zone(Zones.MAIN_DECK)
			var top_before: int = deck.card_ids[0]
			deck.card_ids.reverse()
			ctx.check(deck.card_ids[0] != top_before, "draw deck order reversed")
			var after: Dictionary = runner.projected_batch(observer, 0, "ai")
			ctx.eq(Canonical.digest(before), Canonical.digest(after), "visible observations and projected history unchanged")
			for tier in ["easy", "normal", "hard"]:
				var a := CurrentAI.new()
				var b := CurrentAI.new()
				a.configure(tier)
				b.configure(tier)
				var obs_a: Dictionary = before.observation.duplicate(true)
				var obs_b: Dictionary = after.observation.duplicate(true)
				obs_a["public_events"] = before.events
				obs_b["public_events"] = after.events
				ctx.eq(a.choose(obs_a, obs_a.pending_request), b.choose(obs_b, obs_b.pending_request), "equal decisions %s" % tier)
			runner.close()
	ctx.end_test()

func _test_malformed_snapshot_rejection() -> void:
	ctx.begin_test("malformed snapshot rejection: cancelled_actions type safety")
	var ai := CurrentAI.new()
	var before := ai.snapshot()
	var malformed := before.duplicate(true)
	malformed.difficulty = "hard"
	malformed.decisions = 123
	malformed.cancelled_actions = "invalid_dictionary"
	var accepted: Variant = ai.restore(malformed)
	ctx.eq(accepted, false, "restore rejected malformed string cancelled_actions")
	ctx.eq(ai.snapshot(), before, "controller state unchanged after rejected restore")
	ctx.end_test()
