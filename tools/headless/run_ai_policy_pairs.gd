## Same seed, hero lineup and contract offers in both legs. Swap policies between
## two camps; the third identity camp always uses the comparison baseline.
## "draft" compares armor/reach with original picks. "tongfeng" and "tongfeng-trial"
## compare the live and experimental death-skill priorities against armor/reach.
## Both keep controllers fixed; append "changed" to run affected pairs only.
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
const TeamV13 = preload("res://src/ai/controllers/difficulty_ai_team_v13.gd")
const TeamV14 = preload("res://src/ai/controllers/difficulty_ai_team_v14.gd")
const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
var generation := 10
var compare_drafts := false
var draft_baseline := Draft.Revision.ORIGINAL
var draft_challenger := Draft.Revision.ARMOR_AND_REACH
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
	compare_drafts = args.size() > 4 and args[4] in ["draft", "tongfeng", "tongfeng-trial"]
	if compare_drafts and args[4] != "draft":
		draft_baseline = Draft.Revision.ARMOR_AND_REACH
		draft_challenger = Draft.Revision.TONGFENG if args[4] == "tongfeng" else Draft.Revision.TONGFENG_TRIAL
	generation = 12 if compare_drafts else (int(args[4]) if args.size() > 4 else 10)
	var changed_only := args.size() > 5
	if changed_only and (not compare_drafts or args[5] != "changed" or args.size() > 6):
		quit(1)
		return
	var catalog := Pool.Catalog.new()
	if not catalog.load_default() or pairs < 1 or first < 0 or level not in ["normal", "hard"] or generation not in [10, 11, 12, 13, 14]:
		quit(1)
		return
	var pool := Contracts.available(catalog)
	for mode in modes:
		var config: RefCounted = Modes.by_id(mode)
		if generation == 14 and mode != Modes.MODE_ID_2V2:
			quit(1)
			return
		if config == null or (compare_drafts and not Modes.is_contract_mode(mode)) or (generation == 13 and not Modes.is_team_mode(mode)):
			quit(1)
			return
		var totals := {"current": 0, "frozen": 0, "third_or_draw": 0}
		var played := 0
		for index in range(first, first + pairs):
			var seed_value := 270000 + index
			var heroes := Pool.shuffled(seed_value, true, false).slice(0, config.max_players)
			if changed_only and not _draft_changes(seed_value, heroes, pool, mode): continue
			played += 1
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
		if changed_only: print("PAIRS screened=", pairs, " changed=", played)
	quit(0)

func _draft_changes(seed_value: int, heroes: Array, pool: Array, mode: StringName) -> bool:
	for index in range(heroes.size()):
		var seat := index + 1
		var hero: Dictionary = heroes[index]
		var offer := Contracts.offer(pool, hero, seed_value, seat)
		if Draft.choose(offer, hero, mode, seat, draft_challenger) != Draft.choose(offer, hero, mode, seat, draft_baseline):
			return true
	return false

func _game(seed_value: int, mode: StringName, level: String, heroes: Array, pool: Array, current_camp: StringName) -> Dictionary:
	var original: Array = []
	var choices := {}
	var changed_seats := {}
	var public_camps := {}
	if (generation == 10 or compare_drafts) and Modes.is_contract_mode(mode):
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
			var revision := Draft.Revision.ARMOR_AND_REACH if generation == 13 else Draft.Revision.ORIGINAL
			if compare_drafts: revision = draft_baseline
			var original_choice := Draft.choose(offer, hero, mode, seat, revision)
			choices[seat] = original_choice
			if compare_drafts:
				var revised_choice := Draft.choose(offer, hero, mode, seat, draft_challenger)
				if revised_choice != original_choice:
					changed_seats[seat] = [hero.hero_id, original_choice, revised_choice]
				if public_camps[seat] == current_camp: choices[seat] = revised_choice
			elif generation == 10 and public_camps[seat] != current_camp:
				choices[seat] = offer[0].skill_id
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
	elif generation == 13:
		challenger_script = TeamV13
		baseline_script = PublicV12
	elif generation == 14:
		challenger_script = TeamV14
		baseline_script = TeamV13
	if compare_drafts: baseline_script = challenger_script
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
	if compare_drafts:
		row.baseline_version = generation
		row["changed_seats"] = changed_seats
		row["contract_skills"] = choices
		row["draft_revisions"] = [draft_challenger, draft_baseline]
		if draft_challenger >= Draft.Revision.TONGFENG_TRIAL:
			var activations := []
			for event in session.journal.events:
				if event.type == "PHASE_ACTION" and event.get("action") == "tongfeng_resolved":
					var owner := int(event.source_seat_id)
					if choices.get(owner) == "tongfeng":
						activations.append({"owner": owner, "killer": event.seat_id, "flipped": event.flipped})
			row["contract_tongfeng_resolved"] = activations
	if generation == 13:
		row["contract_skills"] = choices
		var counts := {"used": 0, "paid": 0, "peaches_paid": 0, "direct_damage": 0}
		var fire := {"current": counts, "frozen": counts.duplicate()}
		for event in session.journal.events:
			var seat: int
			var stat: String
			var amount := 1
			if event.type == "CARD_USED" and event.get("definition_id") == "huogong":
				stat = "used"
				seat = int(event.seat_id)
			elif event.type == "ZONE_MOVE" and event.get("reason") == "huogong_discard":
				stat = "paid"
				seat = int(event.context.seat_id)
			elif event.type == "DAMAGE_APPLIED" and event.get("cause") == "huogong":
				stat = "direct_damage"
				seat = int(event.source_seat_id)
				amount = int(event.amount)
			else: continue
			var side := "current" if session.store.player(seat).camp_id == current_camp else "frozen"
			fire[side][stat] += amount
			if stat == "paid" and session.kernel.instance_definition_id(int(event.card_ids[0])) == &"tao":
				fire[side].peaches_paid += 1
		row["fire_attack"] = fire
	if generation == 14:
		var counts := {"used": 0, "recast": 0, "enemy_chain_damage": 0, "allied_chain_damage": 0}
		var chain := {"current": counts, "frozen": counts.duplicate()}
		for event in session.journal.events:
			var actor: int
			var stat: String
			var amount := 1
			if event.type == "CARD_USED" and event.get("definition_id") == "tiesuolianhuan":
				stat = "used"
				actor = int(event.seat_id)
			elif event.type == "PHASE_ACTION" and event.get("action") == "recast" and session.kernel.instance_definition_id(int(event.card_id)) == &"tiesuolianhuan":
				stat = "recast"
				actor = int(event.seat_id)
			elif event.type == "DAMAGE_APPLIED" and event.get("cause") == "chain_conduction":
				actor = int(event.source_seat_id)
				if actor <= 0: continue
				stat = "allied_chain_damage" if session.store.player(actor).camp_id == session.store.player(int(event.target_seat_id)).camp_id else "enemy_chain_damage"
				amount = int(event.amount)
			else: continue
			var side := "current" if session.store.player(actor).camp_id == current_camp else "frozen"
			chain[side][stat] += amount
		row["chain"] = chain
	runner.close()
	return row
