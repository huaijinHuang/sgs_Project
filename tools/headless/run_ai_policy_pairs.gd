## Same seed, hero lineup and contract offers in both legs. Swap policies between
## two camps; the third identity camp always uses the comparison baseline.
## "draft" compares armor/reach with original picks. "tongfeng" and "tongfeng-trial"
## compare the live and experimental death-skill priorities against armor/reach.
## Both keep controllers fixed; append "changed" to run affected pairs only.
## "fengjiuge" compares both policies on the same hero lineup and starting roles.
## "fengjiuge-draft" holds the controllers fixed and runs changed draft picks only.
## "fengjiuge-counter" holds the hero and draft policies fixed and compares the encounter tactics.
## "fengjiuge-floor" compares avoidance of attacks at the Mingjia health floor.
## "fengjiuge-transition" compares the choices around mandatory level three.
## "wushuai" compares Wu Shuai hero + table counterplay tactics on the same lineup and starting roles.
## "wushuai-hero" / "wushuai-counter" isolate Wu Shuai's own tactics or table counterplay respectively.
## "wushuai-draft" holds controllers fixed and runs changed Wu Shuai contract draft picks only.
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
const Prototype = preload("res://src/presentation/prototype/prototype_session.gd")
const Cards = preload("res://src/data/card_enums.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var modes := [StringName(args[0])] if args.size() > 0 else Modes.mode_ids()
	var pairs := int(args[1]) if args.size() > 1 else 6
	var first := int(args[2]) if args.size() > 2 else 0
	var level := str(args[3]) if args.size() > 3 else "hard"
	if args.size() == 5 and args[4] in ["fengjiuge", "fengjiuge-draft", "fengjiuge-counter", "fengjiuge-floor", "fengjiuge-transition"]:
		quit(_fengjiuge_pairs(modes, pairs, first, level, args[4]))
		return
	if args.size() == 5 and args[4] in ["wushuai", "wushuai-hero", "wushuai-counter", "wushuai-draft"]:
		quit(_wushuai_pairs(modes, pairs, first, level, args[4]))
		return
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

func _fengjiuge_pairs(modes: Array, pairs: int, first: int, level: String, comparison: String) -> int:
	var catalog := Pool.Catalog.new()
	if not catalog.load_default() or pairs < 1 or first < 0 or level not in Prototype.NEW_GAME_DIFFICULTIES:
		return 1
	var pool := Contracts.available(catalog)
	var feng := catalog.find("fengjiuge")
	var draft_only := comparison == "fengjiuge-draft"
	var counter_only := comparison == "fengjiuge-counter"
	var floor_only := comparison == "fengjiuge-floor"
	var transition_only := comparison == "fengjiuge-transition"
	for mode in modes:
		var config: RefCounted = Modes.by_id(mode)
		if config == null or draft_only and not Modes.is_contract_mode(mode): return 1
		var totals := {"both": 0, "new_only": 0, "old_only": 0, "neither": 0, "unresolved": 0}
		for index in range(first, first + pairs):
			var seed_value := 270000 + index
			var probe := Session.new()
			if not probe.create_default_test_f2_session(seed_value, config.max_players, Modes.default_mode_id(config.max_players)):
				probe.close()
				return 1
			var eligible := []
			for seat in probe.state.seat_id_list():
				if not probe.store.player(seat).is_lord: eligible.append(seat)
			probe.close()
			var feng_seat: int = eligible[index % eligible.size()]
			var heroes := Pool.shuffled(seed_value, true, false).filter(func(hero: Dictionary): return hero.hero_id != "fengjiuge")
			heroes = heroes.slice(0, config.max_players - 1)
			heroes.insert(feng_seat - 1, feng)
			var original := []
			var choices := {}
			var new_draft := ""
			for i in range(heroes.size()):
				original.append({"seat_id": i + 1, "hero_id": heroes[i].hero_id})
				if Modes.is_contract_mode(mode):
					var offer := Contracts.offer(pool, heroes[i], seed_value, i + 1)
					var revision := Draft.Revision.FENGJIUGE if counter_only or floor_only or transition_only else Draft.Revision.TONGFENG
					choices[i + 1] = Draft.choose(offer, heroes[i], mode, i + 1, revision)
					if draft_only and i + 1 == feng_seat:
						new_draft = Draft.choose(offer, heroes[i], mode, feng_seat)
			if draft_only and new_draft == choices.get(feng_seat): continue
			var wins := []
			for enabled in [false, true]:
				if draft_only and enabled: choices[feng_seat] = new_draft
				var policy := {"hero": draft_only or counter_only or floor_only or transition_only or enabled,
					"counter": floor_only or transition_only or counter_only and enabled,
					"floor": transition_only or floor_only and enabled, "transition": transition_only and enabled or draft_only}
				var row := _fengjiuge_game(mode, seed_value, level, feng_seat, original, choices, policy)
				row.revised = enabled
				row["contract_pick"] = choices.get(feng_seat, "")
				print("FENG_GAME ", JSON.stringify(row))
				if not row.ok and row.error != "TICK_LIMIT_EXCEEDED": return 1
				if row.ok: wins.append(row.feng_win)
			if wins.size() != 2: totals.unresolved += 1
			elif wins[0] and wins[1]: totals.both += 1
			elif wins[1]: totals.new_only += 1
			elif wins[0]: totals.old_only += 1
			else: totals.neither += 1
		print("FENG_TOTAL ", mode, " ", level, " ", JSON.stringify(totals))
	return 0

func _fengjiuge_game(mode: StringName, seed_value: int, level: String, feng_seat: int, heroes: Array, choices: Dictionary, policy: Dictionary) -> Dictionary:
	var session := Session.new()
	if not session.create_default_test_f2_session(seed_value, heroes.size(), mode, {"original_heroes": heroes, "contract_skills": choices}):
		var error := session.setup_error
		session.close()
		return {"ok": false, "error": error}
	var runner := Runner.new()
	runner.writer = Compact.new()
	var prototype := Prototype.new()
	prototype.level = level
	prototype.delay_ms = 0
	for seat in session.state.seat_id_list():
		var bot: RefCounted = prototype._ai(mode)
		bot.fengjiuge_strategy_enabled = policy.hero
		bot.fengjiuge_counter_enabled = policy.counter
		bot.fengjiuge_floor_enabled = policy.floor
		bot.fengjiuge_transition_enabled = policy.transition
		runner.registry.register(seat, bot)
	var feng: RefCounted = session.store.player(feng_seat)
	var starting_role: StringName = feng.identity_id
	runner.attach(session)
	var result := Lab.run(runner, 6000)
	var winner := StringName(result.get("victory", {}).get("winning_camp", ""))
	var row := {"ok": result.ok and runner.diagnostics.is_empty(), "error": result.get("error", ""),
		"mode": mode, "seed": seed_value, "level": level, "feng_seat": feng_seat,
		"starting_role": starting_role, "final_role": feng.identity_id, "feng_win": winner != &"" and winner == feng.camp_id,
		"winner": winner, "mingge_level": int(feng.hero_runtime.get("mingge_level", 0)),
		"turns": int(session.state.turn.turn_number), "diagnostics": runner.diagnostics.size()}
	row["floor_direct_hits"] = 0
	row["level_three_path"] = ""
	var redirected := false
	for event in session.journal.events:
		if event.type == "PHASE_ACTION" and int(event.get("seat_id", -1)) == feng_seat:
			if event.get("action", "") == "xunji_upgrade" and event.get("level", 0) == 3:
				row.level_three_path = "xunji"
			elif event.get("action", "") == "mingge_level" and event.get("level", 0) == 3 and row.level_three_path == "":
				row.level_three_path = "weilaishen"
		if event.type == "DAMAGE_APPLIED" and not redirected and int(event.target_seat_id) == feng_seat \
				and event.get("cause", "") in ["slash", "duel", "juedou", "jueji"] and int(event.get("attribute", -1)) == Cards.DamageAttribute.NORMAL \
				and int(event.health_before) == 1 and int(event.health_after) == 1:
			row.floor_direct_hits += 1
		redirected = event.type == "DAMAGE_TIMING" and event.get("timing", "") == "HUDAO_TRANSFERRED"
	if not result.ok:
		row["alive"] = []
		for seat in session.state.alive_seat_id_list():
			var player: RefCounted = session.store.player(seat)
			row.alive.append([seat, player.hero_id, player.identity_id, player.health, session.kernel.hand_count(seat)])
		row["feng_charge"] = [feng.hero_runtime.get("xunji_charge", 0), feng.hero_runtime.get("xunji_charge_max", 0)]
	runner.close()
	return row

func _wushuai_pairs(modes: Array, pairs: int, first: int, level: String, comparison: String) -> int:
	var catalog := Pool.Catalog.new()
	if not catalog.load_default() or pairs < 1 or first < 0 or level not in Prototype.NEW_GAME_DIFFICULTIES:
		return 1
	var pool := Contracts.available(catalog)
	var wu := catalog.find("wushuai")
	var draft_only := comparison == "wushuai-draft"
	var hero_only := comparison == "wushuai-hero"
	var counter_only := comparison == "wushuai-counter"
	for mode in modes:
		var config: RefCounted = Modes.by_id(mode)
		if config == null or draft_only and not Modes.is_contract_mode(mode): return 1
		var totals := {"both": 0, "new_only": 0, "old_only": 0, "neither": 0, "unresolved": 0,
			"old_invalids": 0, "new_invalids": 0, "old_loots": 0, "new_loots": 0, "old_redundant_wine": 0, "new_redundant_wine": 0}
		var played := 0
		for index in range(first, first + pairs):
			var seed_value := 270000 + index
			var probe := Session.new()
			if not probe.create_default_test_f2_session(seed_value, config.max_players, Modes.default_mode_id(config.max_players)):
				probe.close()
				return 1
			var lord_seat := -1
			for seat in probe.state.seat_id_list():
				if probe.store.player(seat).is_lord: lord_seat = seat
			probe.close()
			var wu_seat: int = (index % config.max_players) + 1
			var heroes := Pool.shuffled(seed_value, true, false).filter(func(hero: Dictionary): return hero.hero_id != "wushuai")
			heroes = heroes.slice(0, config.max_players - 1)
			heroes.insert(wu_seat - 1, wu)
			# Ensure Feng Jiuge does not land on the actual Lord seat when Wu Shuai takes another seat.
			if lord_seat > 0 and heroes[lord_seat - 1].hero_id == "fengjiuge":
				for candidate_idx in range(heroes.size()):
					if candidate_idx + 1 != lord_seat and candidate_idx + 1 != wu_seat:
						var tmp: Dictionary = heroes[lord_seat - 1]
						heroes[lord_seat - 1] = heroes[candidate_idx]
						heroes[candidate_idx] = tmp
						break
			var original := []
			var choices := {}
			var base_draft := ""
			var new_draft := ""
			for i in range(heroes.size()):
				original.append({"seat_id": i + 1, "hero_id": heroes[i].hero_id})
				if Modes.is_contract_mode(mode):
					var offer := Contracts.offer(pool, heroes[i], seed_value, i + 1)
					var revision := Draft.Revision.FENGJIUGE if draft_only else Draft.Revision.WUSHUAI
					choices[i + 1] = Draft.choose(offer, heroes[i], mode, i + 1, revision)
					if draft_only and i + 1 == wu_seat:
						base_draft = choices[wu_seat]
						new_draft = Draft.choose(offer, heroes[i], mode, wu_seat, Draft.Revision.WUSHUAI)
			if draft_only and new_draft == base_draft: continue
			played += 1
			var wins := []
			var rows := []
			for enabled in [false, true]:
				if draft_only: choices[wu_seat] = new_draft if enabled else base_draft
				var policy := {
					"strategy": true if (draft_only or counter_only) else enabled,
					"counter": false if hero_only else (true if draft_only else enabled),
				}
				var row := _wushuai_game(mode, seed_value, level, wu_seat, original, choices, policy)
				row["revised"] = enabled
				row["contract_pick"] = choices.get(wu_seat, "")
				print("WU_GAME ", JSON.stringify(row))
				if not row.ok and row.error != "TICK_LIMIT_EXCEEDED": return 1
				if row.ok:
					wins.append(row.wu_win)
					rows.append(row)
			if wins.size() != 2: totals.unresolved += 1
			else:
				if wins[0] and wins[1]: totals.both += 1
				elif wins[1]: totals.new_only += 1
				elif wins[0]: totals.old_only += 1
				else: totals.neither += 1
				totals.old_invalids += int(rows[0].marked_invalids)
				totals.new_invalids += int(rows[1].marked_invalids)
				totals.old_loots += int(rows[0].yaowei_loots)
				totals.new_loots += int(rows[1].yaowei_loots)
				totals.old_redundant_wine += int(rows[0].redundant_wine)
				totals.new_redundant_wine += int(rows[1].redundant_wine)
		if draft_only: totals["changed_pairs"] = played
		print("WU_TOTAL ", mode, " ", level, " ", JSON.stringify(totals))
	return 0

func _wushuai_game(mode: StringName, seed_value: int, level: String, wu_seat: int, heroes: Array, choices: Dictionary, policy: Dictionary) -> Dictionary:
	var session := Session.new()
	if not session.create_default_test_f2_session(seed_value, heroes.size(), mode, {"original_heroes": heroes, "contract_skills": choices}):
		var error := session.setup_error
		session.close()
		return {"ok": false, "error": error}
	var runner := Runner.new()
	runner.writer = Compact.new()
	var prototype := Prototype.new()
	prototype.level = level
	prototype.delay_ms = 0
	for seat in session.state.seat_id_list():
		var bot: RefCounted = prototype._ai(mode)
		bot.wushuai_strategy_enabled = policy.strategy
		bot.wushuai_counter_enabled = policy.counter
		runner.registry.register(seat, bot)
	var wu: RefCounted = session.store.player(wu_seat)
	var starting_role: StringName = wu.identity_id
	runner.attach(session)
	var result := Lab.run(runner, 6000)
	var winner := StringName(result.get("victory", {}).get("winning_camp", ""))
	var row := {"ok": result.ok and runner.diagnostics.is_empty(), "error": result.get("error", ""),
		"mode": mode, "seed": seed_value, "level": level, "wu_seat": wu_seat,
		"starting_role": starting_role, "final_role": wu.identity_id,
		"wu_win": winner != &"" and winner == wu.camp_id,
		"winner": winner, "daoxin": int(wu.hero_runtime.get("daoxin", 0)),
		"turns": int(session.state.turn.turn_number), "diagnostics": runner.diagnostics.size(),
		"marked_invalids": 0, "yaowei_loots": 0, "palace_blocks": 0, "redundant_wine": 0}
	var wine_ready := {}
	for event in session.journal.events:
		if event.type == "TURN_STARTED":
			wine_ready.clear()
		elif event.type == "CARD_USED" and event.get("definition_id", "") == "jiu":
			var actor := int(event.get("seat_id", -1))
			if wine_ready.get(actor, false):
				row.redundant_wine += 1
			wine_ready[actor] = true
		elif event.type == "PHASE_ACTION":
			var act := str(event.get("action", ""))
			if act == "wine_boost_consumed":
				wine_ready[int(event.get("seat_id", -1))] = false
			elif act == "wu_invalid":
				row.marked_invalids += 1
			elif act == "wu_palace":
				row.palace_blocks += 1
			elif act == "wu_used" and event.get("skill", "") == "耀威":
				row.yaowei_loots += 1
	if not result.ok:
		row["alive"] = []
		for seat in session.state.alive_seat_id_list():
			var p: RefCounted = session.store.player(seat)
			row.alive.append([seat, p.hero_id, p.identity_id, p.health, session.kernel.hand_count(seat), p.hero_runtime.get("nu", 0)])
	runner.close()
	return row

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
