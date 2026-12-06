extends "res://tools/headless/run_jiantian_tests.gd"

const PlayF = preload("res://src/rules/turns/play_frame.gd")
const PhaseF = preload("res://src/rules/turns/phase_frame.gd")
const DraftF = preload("res://src/presentation/ui/ui_session.gd")
const ContractF = preload("res://src/data/contract_skill_pool.gd")
const ModesF = preload("res://src/data/mode_repository.gd")


func _run() -> void:
	ctx.begin_suite("fengjiuge")
	_protection_and_levels()
	_xunji_chained_prepare_upgrade()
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


func _push_prepare(session: RefCounted, seat: int, turn_number: int) -> void:
	session.state.turn.begin_turn(seat, turn_number)
	session.state.turn.enter_phase(Enums.Phase.PREPARE, 0)
	var prepare := PhaseF.new()
	prepare.local = {"seat_id": seat, "phase": Enums.Phase.PREPARE}
	session.kernel.push_frame(prepare)


func _protection_and_levels() -> void:
	ctx.begin_test("3/3, lethal and optional transfers, 0/3 charge cap expansion and 3/5 prepare-phase upgrades")
	var session := _match()
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(2)
	var ally: RefCounted = session.store.player(3)
	ctx.eq([feng.health, feng.max_health, feng.faction_id], [3, 3, &"tianting"], "catalogue state")
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2), int(ally.hero_runtime.tianming)], [1, 0, 3, 1], "starts at level one with 0/3 charges and teammate marked")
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
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [1, 0], "decline does not gain a charge point")

	for expected_charge in [1, 2]:
		_hit(session, 3, 1)
		if _until(session, "hudao"):
			_answer(session, {"option": "转移给凤九歌"})
			_drain(session)
		ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [1, expected_charge, 3], "transfer grants one charge point without immediate upgrade")
	ctx.eq([feng.health, ally.health, host.hand_count(2), host.hand_count(3)], [1, 3, 4, 4], "transfers draw two cards each without recovery")

	_push_prepare(session, 2, 1)
	_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [1, 2], "2/3 charges do not trigger Xunji in prepare phase")

	# Third transfer is forced at lethal damage, reaches 3/3, and immediately asks whether to expand cap.
	_hit(session, 3, 3)
	if _until(session, "xunji_expand"):
		ctx.eq([int(session.state.pending_request.context.charges), int(session.state.pending_request.context.charge_max), int(session.state.pending_request.context.next_max)], [3, 3, 4], "reaching 3/3 immediately offers cap expansion to 4")
		_snapshot(session)
		_answer(session, {"pass": true})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2), ally.health], [1, 3, 3, 3], "declining cap expansion keeps 3/3 charges")

	# Fourth transfer while already at 3/3 stays capped at 3/3 and still offers expansion to avoid soft-lock.
	_hit(session, 3, 1)
	if _until(session, "hudao"):
		_answer(session, {"option": "转移给凤九歌"})
		if _until(session, "xunji_expand"):
			_answer(session, {"pass": true})
			_drain(session)
	ctx.eq([host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [3, 3], "charges stay clamped at current cap 3/3")

	# Prepare phase with 3/3 charges: declining keeps level 1 and 3/3.
	_push_prepare(session, 2, 2)
	if _until(session, "xunji"):
		ctx.eq([int(session.state.pending_request.context.cost), int(session.state.pending_request.context.next_level), int(session.state.pending_request.context.charges), int(session.state.pending_request.context.charge_max)], [3, 2, 3, 3], "level 1->2 Xunji prompt shows cost 3 at 3/3")
		_snapshot(session)
		_answer(session, {"pass": true})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [1, 3], "declining Xunji preserves charges and level")

	# Next prepare phase: accepting spends 3 charges (0/3) and immediately offers level 2 prepare draw.
	var feng_hand_before: int = host.hand_count(2)
	_push_prepare(session, 2, 3)
	if _until(session, "xunji"):
		_answer(session, {"option": "发动寻己"})
		if _until(session, "mingge_prepare"):
			_answer(session, {"option": "发动命歌"})
			_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 0, 3], "level 1->2 spends 3 charges leaving 0/3")
	ctx.eq(host.hand_count(2), feng_hand_before + 3, "upgrading to level 2 in prepare phase enables level 2 prepare draw immediately")

	ally.health = 2
	var ally_hand_before: int = host.hand_count(3)
	_push_prepare(session, 3, 4)
	if _until(session, "mingge_prepare"):
		_answer(session, {"option": "发动命歌"})
		_drain(session)
	ctx.eq(host.hand_count(3), ally_hand_before + 4, "ally can draw their maximum HP at level two")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 2), 6, "ally hand limit bonus")

	# At level 2 (cap 3), expand cap 3 -> 4 -> 5 via full charges (without upgrading Mingge).
	for _i in range(2):
		_hit(session, 3, 2)
		_drain(session)
	_hit(session, 3, 2)
	if _until(session, "xunji_expand"):
		_answer(session, {"option": "消耗蓄力提升上限"})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 0, 4], "spending 3/3 expands cap to 4 without leveling Mingge")

	for _i in range(3):
		_hit(session, 3, 2)
		_drain(session)
	_hit(session, 3, 2)
	if _until(session, "xunji_expand"):
		_answer(session, {"option": "消耗蓄力提升上限"})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 0, 5], "spending 4/4 expands cap to 5 without leveling Mingge")

	# 4/5 charges at level 2 are still short of 5.
	for _i in range(4):
		_hit(session, 3, 2)
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 4, 5], "4/5 charges are not enough for level 2->3")
	_push_prepare(session, 2, 5)
	if _until(session, "mingge_prepare"):
		_answer(session, {"pass": true})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [2, 4], "prepare phase at 4/5 does not offer level 3 upgrade")

	# Fifth charge hits 5/5: decline cap expansion to keep 5/5 for prepare-phase level 3 upgrade.
	_hit(session, 3, 2)
	if _until(session, "xunji_expand"):
		_answer(session, {"pass": true})
		_drain(session)
	ctx.eq([host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [5, 5], "5/5 charges retained for upgrade")
	_push_prepare(session, 2, 6)
	if _until(session, "xunji"):
		ctx.eq([int(session.state.pending_request.context.cost), int(session.state.pending_request.context.next_level), int(session.state.pending_request.context.charges), int(session.state.pending_request.context.charge_max)], [5, 3, 5, 5], "level 2->3 Xunji prompt shows cost 5 at 5/5")
		_snapshot(session)
		_answer(session, {"option": "发动寻己"})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), feng.faction_id, feng.identity_id, feng.camp_id], [3, 0, &"mingyun", &"loyalist", &"camp_lord"], "spending 5 charges reaches level three and switches faction, identity and camp")
	ctx.check(not feng.hero_runtime.skills.has("hudao"), "Hudao lost")
	ctx.eq(host.fengjiuge.health_floor(host, 2), 0, "Mingjia lost")
	ctx.eq(host.wuyong.factions(host, 2), ["mingyun"], "previous faction excluded")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 10), 0, "enemy cap reflects their own turn gains only")
	_snapshot(session)
	host.apply_health_loss(2, 1)
	ctx.check(host.start_dying_if_needed(2, -1), "one more HP loss triggers dying after Mingjia is gone")
	session.close()
	ctx.end_test()


func _xunji_chained_prepare_upgrade() -> void:
	ctx.begin_test("expanded cap 8+ in prepare phase can chain 1->2->3 or stop at 2, and logs expand/upgrade")
	var session := _match()
	var host: RefCounted = session.kernel
	session.store.player(2).hero_runtime["xunji_charge_max"] = 8
	host.fengjiuge.add_charge(host, 2, 8, false)
	_push_prepare(session, 2, 1)
	if _until(session, "xunji"):
		ctx.eq(int(session.state.pending_request.context.cost), 3, "first step costs 3")
		_answer(session, {"option": "发动寻己"})
		if _until(session, "xunji"):
			ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), int(session.state.pending_request.context.cost)], [2, 5, 5], "second step immediately offers 2->3 for 5 charges")
			_snapshot(session)
			_answer(session, {"pass": true})
			if _until(session, "mingge_prepare"):
				_answer(session, {"option": "发动命歌"})
				_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.hand_count(2)], [2, 5, 3], "declining second step stays level 2 with 5/8 charges and still draws via level 2 Mingge")
	session.close()

	session = _match()
	host = session.kernel
	host.fengjiuge.add_charge(host, 2, 3, false)
	ctx.check(host.fengjiuge.expand_charge_max(host, 2), "expand cap 3 -> 4 logs xunji_expand")
	session.store.player(2).hero_runtime["xunji_charge_max"] = 9
	host.fengjiuge.add_charge(host, 2, 9, false)
	_push_prepare(session, 2, 1)
	if _until(session, "xunji"):
		_answer(session, {"option": "发动寻己"})
		if _until(session, "xunji"):
			_answer(session, {"option": "发动寻己"})
			_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.hand_count(2)], [3, 1, 0], "accepting both steps reaches level 3 with 1 remaining charge and skips level 2 prepare draw")
	var log_mod: Script = preload("res://src/presentation/ui/battle_log.gd")
	var event_proj: Script = preload("res://src/rules/observation/event_projector.gd")
	var projected_events: Array = event_proj.project(host, session.journal.events, 2).events
	var formatter: RefCounted = log_mod.new(Observe.build(host, 2), {})
	var lines: Array = projected_events.map(func(event: Dictionary): return formatter.line(event))
	ctx.check(lines.any(func(text: String): return text.contains("触发【寻己】") and text.contains("蓄力点")), "battle log formats Xunji charge gain")
	ctx.check(lines.any(func(text: String): return text.contains("蓄力上限提升至4")), "battle log formats Xunji cap expansion")
	ctx.check(lines.any(func(text: String): return text.contains("发动【寻己】") and text.contains("消耗3个蓄力点")), "battle log formats Xunji level 1->2 upgrade")
	ctx.check(lines.any(func(text: String): return text.contains("发动【寻己】") and text.contains("消耗5个蓄力点")), "battle log formats Xunji level 2->3 upgrade")
	session.close()
	ctx.end_test()


func _removal() -> void:
	ctx.begin_test("level-1 Mingge excludes Tianming, limits count < HP, supports partial multi-target removal, and is once per play phase")
	var session := _match(2, &"classic_identity_5", [{"seat_id": 4, "hero_id": "longgong"}, {"seat_id": 5, "hero_id": "honglian_mozun"}])
	var host: RefCounted = session.kernel
	host.longgong.add_shang(host, 4, 3)
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play := PlayF.new()
	play.local = {"seat_id": 2}
	host.push_frame(play)
	host.advance_until_boundary()
	# Cancel before removing any mark does not consume once-per-play-phase use.
	_answer(session, {"action_kind": "mingge"})
	if _until(session, "mingge"):
		ctx.eq(session.state.pending_request.target_candidates, [4, 5], "Tianming-only teammate is excluded from Mingge targets")
		ctx.eq(int(session.state.pending_request.max_targets), 1, "selects one target at a time")
		_snapshot(session)
		_answer(session, {"targets": [4]})
		if _until(session, "mingge_count"):
			ctx.eq(session.state.pending_request.options, ["移除1个殇", "移除2个殇", "pass"], "at 3 HP, at most 2 marks can be removed (< 3)")
			_snapshot(session)
			_answer(session, {"pass": true})
			if _until(session, "mingge"):
				_answer(session, {"targets": []})
				host.advance_until_boundary()
	ctx.check(session.state.pending_request.actions.any(func(action: Dictionary): return action.name == "mingge"), "cancelling before removal keeps Mingge available this turn")

	# Remove 1 Shang from seat 4 and 1 Fortune from seat 5 (total 2 < 3 HP).
	_answer(session, {"action_kind": "mingge"})
	if _until(session, "mingge"):
		_answer(session, {"targets": [4]})
		if _until(session, "mingge_count"):
			_answer(session, {"option": "移除1个殇"})
			if _until(session, "mingge"):
				ctx.eq([int(session.state.pending_request.context.remaining_budget), int(session.state.pending_request.context.removed_total)], [1, 1], "remaining budget drops to 1 after removing 1 mark")
				_answer(session, {"targets": [5]})
				if _until(session, "mingge_count"):
					ctx.eq(session.state.pending_request.options, ["移除1个气运", "pass"], "only 1 mark remaining in budget")
					_answer(session, {"option": "移除1个气运"})
					host.advance_until_boundary()
	ctx.eq(host.longgong.shang_count(host, 4), 2, "only 1 Shang removed from Longgong")
	ctx.eq(int(session.store.player(5).hero_runtime.fortune), 8, "only 1 Fortune removed from Honglian")
	ctx.eq(int(session.store.player(3).hero_runtime.tianming), 1, "Tianming stays intact")
	ctx.eq(session.store.player(2).health, 1, "Fengjiuge loses 2 HP (3 -> 1)")
	ctx.check(not session.state.pending_request.actions.any(func(action: Dictionary): return action.name == "mingge"), "open play request no longer offers Mingge")
	_answer(session, {"action_kind": "pass"})
	_drain(session)
	# Even after healing back to 3 HP in the same turn, Mingge cannot be used a second time.
	host.heal(2, 2)
	ctx.eq(session.store.player(2).health, 3, "healed back to 3 HP in same turn")
	ctx.check(host.fengjiuge.play_actions(host, 2).is_empty(), "Mingge level 1 is once per play phase even after healing")

	# Next turn at 2 HP: budget is 1 (< 2); even if a character has both Tianming and Shang, Tianming is untouched.
	session.store.player(2).health = 2
	host.fengjiuge.set_mark(host, 4, "tianming", 1)
	session.state.turn.begin_turn(2, 2)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play2 := PlayF.new()
	play2.local = {"seat_id": 2}
	host.push_frame(play2)
	host.advance_until_boundary()
	_answer(session, {"action_kind": "mingge"})
	if _until(session, "mingge"):
		ctx.eq(session.state.pending_request.target_candidates, [4, 5], "seat 3 with only Tianming is still excluded; seat 4 eligible via Shang")
		_answer(session, {"targets": [4]})
		if _until(session, "mingge_count"):
			ctx.eq(session.state.pending_request.options, ["移除1个殇", "pass"], "at 2 HP only 1 Shang offered; Tianming cannot be chosen")
			_answer(session, {"option": "移除1个殇"})
			host.advance_until_boundary()
	ctx.eq([host.longgong.shang_count(host, 4), int(session.store.player(4).hero_runtime.tianming), session.store.player(2).health], [1, 1, 1], "1 Shang removed while Tianming preserved; HP 2 -> 1")
	_answer(session, {"action_kind": "pass"})
	_drain(session)

	# Next turn at 1 HP: budget is 0 (< 1 impossible), so Mingge level 1 cannot be activated.
	session.state.turn.begin_turn(2, 3)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	ctx.check(host.fengjiuge.play_actions(host, 2).is_empty(), "cannot activate Mingge level 1 at 1 HP")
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
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [1, 1], "chain transfer adds one charge point")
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
	for old_sha in Full.PRE_FENGJIUGE_CATALOG_SHAS + Full.PRE_HUDAO_DRAW_ONLY_CATALOG_SHAS + Full.PRE_MINGJIA_MIN_HEALTH_CATALOG_SHAS + Full.PRE_XUNJI_CHARGE_CATALOG_SHAS:
		var snapshot := Full.export_session(session)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = old_sha
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "restore previous catalogue: " + str(restored.get("error", "")))
		if restored.ok:
			ctx.eq(Full.summaries(restored.session), Full.summaries(session), "existing match is preserved")
			restored.session.close()
	session.close()
	var legacy_feng := _match()
	var legacy_snapshot := Full.export_session(legacy_feng)
	legacy_snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_XUNJI_CHARGE_CATALOG_SHAS[0]
	legacy_snapshot.rule.players["2"].hero_runtime.erase("xunji_charge")
	legacy_snapshot.rule.players["2"].hero_runtime.erase("xunji_charge_max")
	var legacy_restored := Full.restore(legacy_snapshot)
	ctx.check(legacy_restored.ok, "restore pre-charge Fengjiuge save: " + str(legacy_restored.get("error", "")))
	if legacy_restored.ok:
		var lhost: RefCounted = legacy_restored.session.kernel
		ctx.eq([lhost.fengjiuge.charges(lhost, 2), lhost.fengjiuge.charge_max(lhost, 2)], [0, 3], "legacy Fengjiuge defaults to 0/3 charges")
		legacy_restored.session.close()
	legacy_feng.close()
	ctx.end_test()


func _previous_mingge_level() -> void:
	ctx.begin_test("old level-zero saves gain level one and refresh an open play request")
	var session := _match(2, &"classic_identity_5", [{"seat_id": 4, "hero_id": "longgong"}])
	session.kernel.longgong.add_shang(session.kernel, 4, 2)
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
