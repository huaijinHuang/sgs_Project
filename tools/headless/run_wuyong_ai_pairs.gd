## Same deal and opponents in both legs. Only Wu Yong changes policy.
extends "res://tools/headless/run_ai_policy_pairs.gd"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [4, 5] or args[3] not in Prototype.NEW_GAME_DIFFICULTIES or int(args[1]) < 1 or int(args[2]) < 0:
		quit(1)
		return
	var mode := StringName(args[0])
	var draft_only := args.size() == 5
	if draft_only and (args[4] != "draft" or not Modes.is_contract_mode(mode)):
		quit(1)
		return
	var config: RefCounted = Modes.by_id(mode)
	var catalog := Pool.Catalog.new()
	if config == null or not catalog.load_default():
		quit(1)
		return
	var pool := Contracts.available(catalog)
	var wu := catalog.find("wuyong")
	var totals := {"paired": 0, "unresolved": 0, "wins": [0, 0], "awakened": [0, 0], "refill": [0, 0], "sent": [0, 0]}
	for index in range(int(args[2]), int(args[2]) + int(args[1])):
		var seat := 1 + index % int(config.max_players)
		var picks := []
		if draft_only:
			# Trial only: prefer Wuliang over everything except Chunqiu.
			var offer := Contracts.offer(pool, wu, index, seat)
			var baseline := Draft.choose(offer, wu, mode, seat, Draft.Revision.FENGJIUGE)
			if baseline in ["wuliang", "chunqiu"] or not offer.any(func(skill: Dictionary): return skill.skill_id == "wuliang"): continue
			picks = [baseline, "wuliang"]
		var heroes := Pool.shuffled(index, true, false).filter(func(hero: Dictionary): return hero.hero_id != "wuyong")
		# The lord and landlord cannot select Feng Jiuge.
		var probe := Session.new()
		if not probe.create_default_test_f2_session(index, config.max_players, Modes.default_mode_id(config.max_players)):
			printerr(probe.setup_error)
			probe.close()
			quit(1)
			return
		heroes.insert(seat - 1, wu)
		var lineup := []
		var choices := {}
		for id in probe.state.seat_id_list():
			var player: RefCounted = probe.store.player(id)
			if player.is_lord and heroes[id - 1].hero_id == "fengjiuge":
				heroes[id - 1] = heroes.back()
			var hero: Dictionary = heroes[id - 1]
			lineup.append({"seat_id": id, "hero_id": hero.hero_id})
			if Modes.is_contract_mode(mode):
				choices[id] = Draft.choose(Contracts.offer(pool, hero, index, id), hero, mode, id, Draft.Revision.FENGJIUGE)
		probe.close()
		var pair := []
		for enabled in [false, true]:
			if draft_only: choices[seat] = picks[int(enabled)]
			var row := _play_pair_leg(mode, index, args[3], seat, lineup, choices, enabled or draft_only)
			row["revised"] = enabled
			row["draft_only"] = draft_only
			print("WU_GAME ", JSON.stringify(row))
			if not row.ok and (row.error != "TICK_LIMIT_EXCEEDED" or row.get("diagnostics", 0) > 0):
				quit(1)
				return
			pair.append(row)
		if pair[0].roles != pair[1].roles:
			quit(1)
			return
		if not pair[0].ok or not pair[1].ok:
			totals.unresolved += 1
			continue
		totals.paired += 1
		for leg in range(2):
			totals.wins[leg] += int(pair[leg].win)
			for key in ["awakened", "refill", "sent"]: totals[key][leg] += int(pair[leg][key])
	print("WU_TOTAL ", JSON.stringify(totals))
	quit(0)


func _play_pair_leg(mode: StringName, deal: int, tier: String, seat: int, lineup: Array, choices: Dictionary, enabled: bool) -> Dictionary:
	var session := Session.new()
	if not session.create_default_test_f2_session(deal, lineup.size(), mode, {"original_heroes": lineup, "contract_skills": choices}):
		var error := session.setup_error
		session.close()
		return {"ok": false, "error": error}
	var runner := Runner.new()
	runner.writer = Compact.new()
	var prototype := Prototype.new()
	prototype.level = tier
	prototype.delay_ms = 0
	var roles := []
	for id in session.state.seat_id_list():
		roles.append(session.store.player(id).identity_id)
		var bot: RefCounted = prototype._ai(mode)
		if id == seat: bot.wuyong_strategy_enabled = enabled
		runner.registry.register(id, bot)
	runner.attach(session)
	var result := Lab.run(runner, 3000)
	var winner := StringName(result.get("victory", {}).get("winning_camp", ""))
	var wu: RefCounted = session.store.player(seat)
	var row := {"ok": result.ok and runner.diagnostics.is_empty(), "error": result.get("error", ""),
		"mode": mode, "seed": deal, "level": tier, "seat": seat, "roles": roles,
		"heroes": lineup.map(func(hero: Dictionary): return hero.hero_id), "skills": choices,
		"win": winner != &"" and winner == wu.camp_id, "winner": winner,
		"turns": int(session.state.turn.turn_number), "diagnostics": runner.diagnostics.size(),
		"banked": 0, "awakened": false, "sent": 0, "refill": false}
	for event in session.journal.events:
		if event.type != "PHASE_ACTION" or int(event.get("seat_id", -1)) != seat: continue
		match event.get("action", ""):
			"yinren_added": row.banked += int(event.count)
			"qibing_awakened": row.awakened = true
			"songyoufeng_sent": row.sent += 1
			"wuxianfeng_activated": row.refill = true
	if not row.ok:
		row["alive"] = []
		for id in session.state.alive_seat_id_list():
			var player: RefCounted = session.store.player(id)
			row.alive.append([id, player.hero_id, player.health, session.kernel.hand_count(id)])
		row["last_event"] = session.journal.events.back().get("type", "")
	runner.close()
	return row
