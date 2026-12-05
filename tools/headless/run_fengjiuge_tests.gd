extends "res://tools/headless/run_jiantian_tests.gd"

const PlayF = preload("res://src/rules/turns/play_frame.gd")
const PhaseF = preload("res://src/rules/turns/phase_frame.gd")
const DraftF = preload("res://src/presentation/ui/ui_session.gd")
const ContractF = preload("res://src/data/contract_skill_pool.gd")
const ModesF = preload("res://src/data/mode_repository.gd")


func _run() -> void:
	ctx.begin_suite("fengjiuge")
	_protection_and_levels()
	_removal()
	_chain_transfer()
	_future_and_auras()
	_mode_switches()
	_previous_mingge_identity()
	_draft_entry()
	_previous_catalog()
	_previous_mingge_level()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)


func _match(seat: int = 2, mode: StringName = &"classic_identity_5", extra: Array = []) -> RefCounted:
	var session := Session.new()
	var options := {"deal_starting_hands": false,
		"original_heroes": [{"seat_id": seat, "hero_id": "fengjiuge"}] + extra}
	var count := 5
	match mode:
		&"classic_identity_5":
			options["identity_of_seat"] = {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"}
		&"classic_identity_8":
			count = 8
			options["identity_of_seat"] = {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy", 6: "rebel", 7: "rebel", 8: "loyalist"}
		&"team_2v2", &"contract_2v2":
			count = 4
		&"landlord_3", &"landlord_contract_3":
			count = 3
			options["identity_of_seat"] = {1: "landlord", 2: "farmer", 3: "farmer"}
	if ModesF.is_contract_mode(mode):
		var catalog := Catalog.new()
		catalog.load_default()
		var pool := ContractF.available(catalog)
		var choices := {}
		for sid in range(1, count + 1):
			var hero := catalog.find("fengjiuge") if sid == seat else {}
			choices[sid] = ContractF.offer(pool, hero, 702, sid)[0].skill_id
		options["contract_skills"] = choices
	ctx.check(session.create_default_test_f2_session(702, count, mode, options), "bootstrap " + session.setup_error)
	session.state.frames.clear()
	session.state.pending_request = null
	return session


func _hit(session: RefCounted, seat: int, amount: int) -> void:
	session.kernel.start_damage(5, seat, amount, Cards.DamageAttribute.NORMAL, &"fixture", -1)


func _protection_and_levels() -> void:
	ctx.begin_test("3/3, lethal and optional transfers, upgrade and protection removal")
	var session := _match()
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(2)
	var ally: RefCounted = session.store.player(3)
	ctx.eq([feng.health, feng.max_health, feng.faction_id], [3, 3, &"tianting"], "catalogue state")
	ctx.eq([host.fengjiuge.level(host, 2), int(ally.hero_runtime.tianming)], [1, 1], "starts at level one with only the teammate marked")
	ctx.eq(host.wuyong.factions(host, 2), ["tianting"], "single current faction")
	_snapshot(session)
	_hit(session, 2, 8)
	_drain(session)
	ctx.eq(feng.health, 1, "Mingjia clamps damage at one HP")
	ctx.check(host.start_death(2, 4, &"fixture") == null, "Mingjia blocks direct death")

	_hit(session, 3, 1)
	if _until(session, "hudao"):
		_snapshot(session)
		_answer(session, {"pass": true})
		_drain(session)
	ctx.eq(ally.health, 3, "optional transfer can be declined")
	ctx.eq(host.fengjiuge.level(host, 2), 1, "decline does not level")

	_hit(session, 3, 1)
	if _until(session, "hudao"):
		_answer(session, {"option": "转移给凤九歌"})
		_drain(session)
	ctx.eq([feng.health, ally.health, host.hand_count(2), host.hand_count(3)], [1, 3, 2, 2], "both draw two cards with no recovery")
	ctx.eq(host.fengjiuge.level(host, 2), 2, "the first transfer reaches level two")

	ally.health = 2
	session.state.turn.begin_turn(3, 1)
	session.state.turn.enter_phase(Enums.Phase.PREPARE, 0)
	var prepare := PhaseF.new()
	prepare.local = {"seat_id": 3, "phase": Enums.Phase.PREPARE}
	host.push_frame(prepare)
	if _until(session, "mingge_prepare"):
		_answer(session, {"option": "发动命歌"})
		_drain(session)
	ctx.eq(host.hand_count(3), 6, "ally can draw their maximum HP")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 2), 6, "ally hand limit bonus")

	_hit(session, 3, 2)
	_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), feng.faction_id, feng.identity_id, feng.camp_id], [3, &"mingyun", &"loyalist", &"camp_lord"], "the second transfer is forced at lethal damage and changes faction and camp")
	ctx.eq([feng.health, ally.health, host.hand_count(2), host.hand_count(3)], [1, 2, 4, 8], "forced transfer also draws without recovery")
	ctx.check(not feng.hero_runtime.skills.has("hudao"), "Hudao lost")
	ctx.eq(host.fengjiuge.health_floor(host, 2), 0, "Mingjia lost")
	ctx.eq(host.wuyong.factions(host, 2), ["mingyun"], "previous faction excluded")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 10), 6, "enemy cap counts gains across level change")
	_snapshot(session)
	host.apply_health_loss(2, 1)
	ctx.check(host.start_dying_if_needed(2, -1), "one more HP loss triggers dying after Mingjia is gone")
	session.close()
	ctx.end_test()


func _removal() -> void:
	ctx.begin_test("normal play-phase entry removes multiple numeric marks")
	var session := _match(2, &"classic_identity_5", [{"seat_id": 4, "hero_id": "longgong"}])
	var host: RefCounted = session.kernel
	host.longgong.add_shang(host, 4, 3)
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play := PlayF.new()
	play.local = {"seat_id": 2}
	host.push_frame(play)
	host.advance_until_boundary()
	_answer(session, {"action_kind": "mingge"})
	if _until(session, "mingge"):
		ctx.eq(session.state.pending_request.target_candidates, [3, 4], "only marked other characters")
		_snapshot(session)
		_answer(session, {"targets": [3, 4]})
		host.advance_until_boundary()
	ctx.eq(host.longgong.shang_count(host, 4), 0, "Shang removed")
	ctx.eq(int(session.store.player(3).hero_runtime.tianming), 0, "Tianming removed")
	ctx.eq(session.store.player(2).health, 1, "marker HP loss respects Mingjia")
	_answer(session, {"action_kind": "pass"})
	_drain(session)
	host.reduce_max_health(2, 10, &"fixture")
	ctx.eq(session.store.player(2).max_health, 1, "Mingjia permits the maximum to fall to one")
	_snapshot(session)
	session.close()
	ctx.end_test()


func _chain_transfer() -> void:
	ctx.begin_test("chain damage keeps its scheduled seat when redirected and restored")
	var session := _match()
	var host: RefCounted = session.kernel
	session.state.turn.begin_turn(5, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	host.set_chained(4, true)
	host.set_chained(3, true)
	host.start_damage(5, 4, 1, Cards.DamageAttribute.FIRE, &"fixture", -1)
	if _until(session, "hudao"):
		_snapshot(session)
		_answer(session, {"option": "转移给凤九歌"})
		for _step in range(4):
			host.step_once()
		var frame: RefCounted = host.stack.top()
		ctx.check(frame != null and frame.local.get("hudao_original_target") == 3,
			"snapshot taken after chain child's damage changed recipient")
		_snapshot(session)
		_drain(session)
	ctx.eq(session.store.player(3).health, 4, "scheduled teammate took no damage")
	ctx.eq(host.fengjiuge.level(host, 2), 2, "chain transfer increments once")
	session.close()
	ctx.end_test()


func _future_and_auras() -> void:
	ctx.begin_test("end-play Future Self, marks, doubling, recovery, hand limit and extra loss")
	var session := _match(2, &"classic_identity_5", [{"seat_id": 4, "hero_id": "longgong"}])
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(2)
	var red: Array = session.zones.cards_in(Zones.MAIN_DECK).filter(
		func(id: int): return session.store.card(id).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]).slice(0, 9)
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	ctx.check(session.zones.move_cards(host.make_move_request(Zones.MAIN_DECK, feng.hand_zone_id, red, &"fixture")).ok, "deal nine red cards")
	var play := PlayF.new()
	play.local = {"seat_id": 2}
	host.push_frame(play)
	host.advance_until_boundary()
	_answer(session, {"action_kind": "pass"})
	if _until(session, "weilaishen"):
		ctx.eq(session.state.pending_request.card_candidates, red, "exactly red hand cards offered")
		_snapshot(session)
		_answer(session, {"card_ids": red})
		_drain(session)
	ctx.eq(host.fengjiuge.level(host, 2), 3, "nine cards jump directly to level three")
	ctx.eq(feng.identity_id, &"loyalist", "Future Self also changes the identity card")
	ctx.eq(host.hand_count(2), 0, "cost paid in full")

	session.state.turn.begin_turn(1, 2)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	session.store.player(1).health = 1
	ctx.eq(host.heal(1, 1), 2, "own-turn allied recovery adds one")
	session.state.turn.begin_turn(4, 3)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	host.longgong.add_shang(host, 4, 1)
	ctx.eq(host.longgong.shang_count(host, 4), 2, "mark change gains one")
	session.zones.draw_cards(4, 2, &"fixture")
	ctx.eq(host.hand_count(4), 4, "bonus draw applies once")
	var drawn: Array = session.journal.events.filter(func(event: Dictionary): return event.type == "CARDS_DRAWN")
	ctx.eq(drawn[-2].reason, "mingge_bonus_draw", "bonus resolves before original draw")
	var deck: Array = session.zones.cards_in(Zones.MAIN_DECK)
	var reserved_card: int = deck.pop_front()
	ctx.check(session.zones.move_cards(host.make_move_request(Zones.MAIN_DECK, Zones.DISCARD_PILE, deck, &"fixture")).ok,
		"leave only the card promised by the original gain in the deck")
	ctx.check(session.zones.move_cards(host.make_move_request(Zones.MAIN_DECK, Zones.hand(4), [reserved_card], &"fixture")).ok,
		"bonus reshuffle leaves the promised card available")
	ctx.check(session.zones.cards_in(Zones.hand(4)).has(reserved_card), "original gain receives the reserved ID")
	ctx.eq(host.hand_count(4), 6, "one extra card drawn before gaining the reserved card")
	session.zones.draw_cards(2, 1, &"fixture")
	ctx.eq(host.hand_count(2), 1, "no bonus for allies outside their own turn")

	session.state.turn.begin_turn(3, 4)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	session.zones.draw_cards(3, 3, &"fixture")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 99), 3, "enemy cap resets for their next turn")
	var hand: Array = session.zones.cards_in(Zones.hand(3))
	host.send_to_discard([hand[0]], &"fixture", {"seat_id": 3})
	ctx.eq(host.hand_count(3), 1, "extra card lost before original discard")
	host.apply_health_loss(3, 1)
	ctx.eq(session.store.player(3).health, 2, "extra HP loss applies to enemy")
	_hit(session, 3, 1)
	_drain(session)
	ctx.eq(session.store.player(3).health, 1, "ordinary damage does not trigger extra HP loss")
	_snapshot(session)
	session.close()
	ctx.end_test()


func _mode_switches() -> void:
	for mode in [&"classic_identity_5", &"classic_identity_8"]:
		ctx.begin_test("classic identity card and camp both change in " + String(mode))
		for pair in [[2, &"rebel", &"loyalist", &"camp_lord", 1],
				[4, &"loyalist", &"rebel", &"camp_rebel", 2],
				[5, &"spy", &"rebel", &"camp_rebel", 2]]:
			var seat: int = pair[0]
			var session := _match(seat, mode)
			var player: RefCounted = session.store.player(seat)
			ctx.eq(player.identity_id, pair[1], "starting role")
			session.kernel.fengjiuge.advance(session.kernel, seat, 3)
			_expect_switched_role(session, seat, pair[2], pair[3], pair[4])
			var other_view := Observe.build(session.kernel, pair[4])
			var public_row: Dictionary = other_view.players.filter(func(row: Dictionary): return row.seat_id == seat)[0]
			ctx.eq(public_row.identity_id, "", "hidden identities stay hidden from other seats")
			_snapshot(session)
			session.close()
		ctx.end_test()

	for mode in [&"team_2v2", &"contract_2v2"]:
		ctx.begin_test("both team directions and victory in " + String(mode))
		for pair in [[1, &"team_a", &"team_b", &"camp_team_b", 3, 2],
				[3, &"team_b", &"team_a", &"camp_team_a", 1, 4]]:
			var seat: int = pair[0]
			var session := _match(seat, mode)
			ctx.eq(session.store.player(seat).identity_id, pair[1], "starting team")
			session.kernel.fengjiuge.advance(session.kernel, seat, 3)
			_expect_switched_role(session, seat, pair[2], pair[3], pair[4])
			session.kernel.start_death(int(pair[5]), -1, &"fixture")
			_drain(session)
			_expect_winner(session, seat, pair[2], pair[3])
			_snapshot(session)
			session.close()
		ctx.end_test()

	for mode in [&"landlord_3", &"landlord_contract_3"]:
		ctx.begin_test("both landlord directions and group victory in " + String(mode))
		var session := _match(2, mode)
		session.kernel.fengjiuge.advance(session.kernel, 2, 3)
		_expect_switched_role(session, 2, &"landlord", &"camp_landlord", 1)
		ctx.check(session.kernel.landlord.owns_skills(session.kernel, 2), "a new landlord gains landlord skills")
		session.kernel.start_death(1, -1, &"fixture")
		_drain(session)
		ctx.check(session.state.victory == null, "death of one landlord does not end the match")
		ctx.check(not session.kernel.is_lord_dead(), "the other landlord keeps the match running")
		ctx.eq(session.kernel.numbered_seat_ids().size(), 3, "original seating remains valid")
		session.kernel.start_death(2, -1, &"fixture")
		_drain(session)
		_expect_winner(session, 3, &"farmer", &"camp_farmer")
		session.close()

		session = _match(1, mode)
		session.kernel.fengjiuge.advance(session.kernel, 1, 3)
		_expect_switched_role(session, 1, &"farmer", &"camp_farmer", 2)
		ctx.check(not session.kernel.landlord.owns_skills(session.kernel, 1), "former landlord loses landlord skills")
		_expect_winner(session, 1, &"farmer", &"camp_farmer")
		_snapshot(session)
		session.close()
		ctx.end_test()


func _expect_switched_role(session: RefCounted, seat: int, identity: StringName, camp: StringName, teammate: int) -> void:
	var player: RefCounted = session.store.player(seat)
	ctx.eq([player.identity_id, player.camp_id, player.faction_id], [identity, camp, &"mingyun"], "identity, camp and faction agree")
	var projected := Observe.build(session.kernel, seat)
	var row: Dictionary = projected.players.filter(func(entry: Dictionary): return entry.seat_id == seat)[0]
	ctx.eq([row.identity_id, row.camp_id], [String(identity), String(camp)], "player sees the new identity and camp")
	ctx.check(session.kernel.rules_query().same_camp(seat, teammate), "skills use the new camp")


func _expect_winner(session: RefCounted, seat: int, identity: StringName, camp: StringName) -> void:
	var result: RefCounted = session.state.victory
	ctx.check(result != null, "mode evaluates victory")
	if result == null:
		return
	ctx.eq(result.winning_camp, camp, "correct side wins")
	ctx.check(result.surviving_members.has(seat), "winner includes the switched seat")
	var row: Dictionary = result.revealed_identities.filter(func(entry: Dictionary): return entry.seat_id == seat)[0]
	ctx.eq([StringName(row.identity_id), StringName(row.camp_id)], [identity, camp], "results show the current identity")


func _previous_mingge_identity() -> void:
	ctx.begin_test("older level-three saves repair identity without converting camp again")
	for scenario in [[2, &"classic_identity_5", "rebel", &"loyalist", &"camp_lord", 1],
			[1, &"landlord_3", "landlord", &"farmer", &"camp_farmer", 2]]:
		var seat: int = scenario[0]
		var session := _match(seat, scenario[1])
		session.kernel.fengjiuge.advance(session.kernel, seat, 3)
		var snapshot := Full.export_session(session)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_MINGGE_IDENTITY_CATALOG_SHAS[0]
		snapshot.rule.players[str(seat)].identity_id = scenario[2]
		for row in snapshot.victory.get("revealed_identities", []):
			if row.seat_id == seat:
				row.identity_id = scenario[2]
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "restore old identity " + str(restored.get("error", "")))
		if restored.ok:
			_expect_switched_role(restored.session, seat, scenario[3], scenario[4], scenario[5])
			if restored.session.state.victory != null:
				_expect_winner(restored.session, seat, scenario[3], scenario[4])
			restored.session.close()
		session.close()
	ctx.end_test()


func _draft_entry() -> void:
	ctx.begin_test("manual selection is available; solo bots get another hero")
	var model := DraftF.new()
	model.dev_heroes_enabled = false
	model.slot = "res://.local/FengjiugeTest/draft.json"
	ctx.check(model.prepare(67, 3, "normal", 1), "prepare solo player")
	ctx.check(model.candidates[0].hero_id != "fengjiuge", "solo seat does not recommend Fengjiuge first")
	ctx.check(model.choose_hero("fengjiuge") and model.confirm_hero(), "solo player can still select Fengjiuge")
	ctx.eq(model.runner.session.store.player(1).hero_id, &"fengjiuge", "manual selection enters actual match")
	model.close()
	ctx.check(model.prepare(67, 3, "normal", 2), "prepare with solo bot")
	var other: Dictionary = model.candidates.filter(func(hero: Dictionary): return hero.hero_id != "fengjiuge")[0]
	ctx.check(model.choose_hero(other.hero_id) and model.confirm_hero(), "start with automatic solo bot pick")
	ctx.check(model.runner.session.store.player(1).hero_id != &"fengjiuge", "solo bot is assigned another hero")
	model.close()
	ctx.end_test()


func _previous_catalog() -> void:
	ctx.begin_test("existing saves survive the addition of Fengjiuge")
	var session := _make("longgong", 2)
	for old_sha in Full.PRE_FENGJIUGE_CATALOG_SHAS + Full.PRE_HUDAO_DRAW_ONLY_CATALOG_SHAS + Full.PRE_MINGJIA_MIN_HEALTH_CATALOG_SHAS:
		var snapshot := Full.export_session(session)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = old_sha
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "restore previous catalogue: " + str(restored.get("error", "")))
		if restored.ok:
			ctx.eq(Full.summaries(restored.session), Full.summaries(session), "existing match is preserved")
			restored.session.close()
	session.close()
	ctx.end_test()


func _previous_mingge_level() -> void:
	ctx.begin_test("old level-zero saves gain level one and refresh an open play request")
	var session := _match()
	session.store.player(2).hero_runtime.mingge_level = 0
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play := PlayF.new()
	play.local = {"seat_id": 2}
	session.kernel.push_frame(play)
	session.advance()
	var snapshot := Full.export_session(session)
	snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.ZERO_LEVEL_MINGGE_CATALOG_SHAS[0]
	var restored := Full.restore(snapshot)
	ctx.check(restored.ok, "restore initial level: " + str(restored.get("error", "")))
	if restored.ok:
		var host: RefCounted = restored.session.kernel
		ctx.eq(host.fengjiuge.level(host, 2), 1, "legacy starting level corrected")
		var request: RefCounted = restored.session.state.pending_request
		ctx.check(request != null and request.actions.any(func(action: Dictionary): return action.name == "mingge"),
			"ongoing play phase now offers level-one Mingge")
		restored.session.close()
	session.close()
	ctx.end_test()
