## Same seed, hero lineup and contract offers in both legs. Swap policies between
## two camps; the third identity camp always uses the comparison baseline.
extends SceneTree
const Modes = preload("res://src/data/mode_repository.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Contracts = preload("res://src/data/contract_skill_pool.gd")
const Draft = preload("res://src/ai/contract_draft.gd")
const Current = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Frozen = preload("res://src/ai/controllers/legacy/difficulty_ai_v9.gd")
const V10 = preload("res://src/ai/controllers/legacy/difficulty_ai_v10.gd")
const V11 = preload("res://src/ai/controllers/legacy/difficulty_ai_v11.gd")
const PublicV12 = preload("res://src/ai/controllers/difficulty_ai_public_v12.gd")
const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
var generation := 10
const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var modes := [StringName(args[0])] if args.size() > 0 else Modes.mode_ids()
	var pairs := int(args[1]) if args.size() > 1 else 6
	var first := int(args[2]) if args.size() > 2 else 0
	var level := str(args[3]) if args.size() > 3 else "hard"
	generation = int(args[4]) if args.size() > 4 else 10
	var catalog := Pool.Catalog.new()
	if not catalog.load_default() or pairs < 1 or first < 0 or level not in ["normal", "hard"] or generation not in [10, 11, 12]:
		quit(1)
		return
	var pool := Contracts.available(catalog)
	for mode in modes:
		var config: RefCounted = Modes.by_id(mode)
		if config == null:
			quit(1)
			return
		var totals := {"current": 0, "frozen": 0, "third_or_draw": 0}
		for index in range(first, first + pairs):
			var seed_value := 270000 + index
			var heroes := Pool.shuffled(seed_value, true, false).slice(0, config.max_players)
			var camps: Array = config.camp_ids()
			var rivals := [camps[index % camps.size()], camps[(index + 1) % camps.size()]]
			for leg in range(2):
				var result := _game(seed_value, mode, level, heroes, pool, rivals[leg])
				print("GAME ", JSON.stringify(result))
				if not result.get("ok", false):
					quit(1)
					return
				var winner := StringName(result.winner)
				if winner == rivals[leg]: totals.current += 1
				elif winner == rivals[1 - leg]: totals.frozen += 1
				else: totals.third_or_draw += 1
		print("TOTAL ", mode, " ", JSON.stringify(totals))
	quit(0)

func _game(seed_value: int, mode: StringName, level: String, heroes: Array, pool: Array, current_camp: StringName) -> Dictionary:
	var original: Array = []
	var choices := {}
	var public_camps := {}
	if generation == 10 and Modes.is_contract_mode(mode):
		var probe := Session.new()
		if not probe.create_default_test_f2_session(seed_value, heroes.size(), Modes.default_mode_id(heroes.size())):
			probe.close()
			return {"ok": false, "error": "PUBLIC_SEATS_UNAVAILABLE"}
		for seat in probe.state.seat_id_list():
			public_camps[seat] = probe.store.player(seat).camp_id
		probe.close()
	for index in range(heroes.size()):
		var seat := index + 1
		var hero: Dictionary = heroes[index]
		original.append({"seat_id": seat, "hero_id": hero.hero_id})
		if Modes.is_contract_mode(mode):
			var offer := Contracts.offer(pool, hero, seed_value, seat)
			choices[seat] = Draft.choose(offer, hero, mode, seat) if generation >= 11 or public_camps[seat] == current_camp else offer[0].skill_id
	var session := Session.new()
	if not session.create_default_test_f2_session(seed_value, heroes.size(), mode, {"original_heroes": original, "contract_skills": choices}):
		var message := session.setup_error
		session.close()
		return {"ok": false, "error": message}
	var runner := Runner.new()
	runner.writer = Compact.new()
	var use_v11_tactics := mode in Tactics.V11_TACTIC_MODES
	var challenger_script: GDScript = V10
	var baseline_script: GDScript = Frozen
	if generation == 11:
		challenger_script = V11
		baseline_script = V10
	elif generation == 12:
		challenger_script = Current if use_v11_tactics else PublicV12
		baseline_script = V11 if use_v11_tactics else V10
	for seat in session.state.seat_id_list():
		var challenger: bool = session.store.player(seat).camp_id == current_camp
		var bot: RefCounted = challenger_script.new() if challenger else baseline_script.new()
		bot.configure(level)
		runner.registry.register(seat, bot)
	runner.attach(session)
	var result := Lab.run(runner, 12000)
	var row := {"ok": result.ok and runner.diagnostics.is_empty(), "mode": mode, "seed": seed_value, "level": level,
		"challenger_version": generation, "baseline_version": 10 if generation == 12 and not use_v11_tactics else generation - 1,
		"current_camp": current_camp, "winner": result.get("victory", {}).get("winning_camp", ""),
		"diagnostics": runner.diagnostics.size(), "turns": result.get("turns", 0), "error": result.get("error", "")}
	runner.close()
	return row
