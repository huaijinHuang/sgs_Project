extends "res://tools/headless/run_longgong_tests.gd"
const Phase = preload("res://src/rules/turns/phase_frame.gd")
const Discard = preload("res://src/rules/turns/discard_frame.gd")
const CardUse = preload("res://src/rules/settlement/card_use_frame.gd")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/Wuyong"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("wuyong")
	_catalog()
	_borrow_return()
	_yinren_prepare()
	_yinren_awaken()
	_songyoufeng()
	_response_order()
	_response_fallback()
	_responses()
	_nullify_and_rescue()
	_collateral()
	_wind()
	_wind_surplus()
	_wind_duration()
	_wind_response()
	_lifecycle()
	_full_games()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("武庸规则验证", "铁腕响应、隐忍储枭、送友风与无限风", "run_wuyong_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _session(lord: bool = true) -> RefCounted:
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261014, 5, &"classic_identity_5", {"identity_of_seat": {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"}, "deal_starting_hands": false, "original_heroes": [{"seat_id": 1 if lord else 2, "hero_id": "wuyong"}]}), "create: " + session.setup_error)
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.turn.begin_turn(1, 1)
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5]}
	return session

func _ren(session: RefCounted, count: int) -> Array:
	var ids: Array = session.zones.cards_in(Zones.MAIN_DECK).slice(0, count)
	ctx.check(session.zones.move_cards(session.kernel.make_masked_move_request(Zones.MAIN_DECK, session.kernel.wuyong.ren_zone(1), ids, &"fixture_ren")).ok, "ren fixture")
	return ids

func _start_wind(session: RefCounted) -> void:
	_ren(session, 3)
	session.store.player(1).hero_runtime.qibing_awakened = true
	session.store.player(1).hero_runtime.skills.append_array(["songyoufeng", "wuxianfeng"])
	session.kernel.wuyong.push(session.kernel, "wuxianfeng", 1)
	_drain(session)

func _catalog() -> void:
	ctx.begin_test("formal catalog, separate chapters, dual factions and living faction count")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "catalog valid")
	var hero: Dictionary = catalog.find("wuyong")
	ctx.eq(hero.max_health, 4, "4/4 base")
	ctx.eq(hero.faction_ids, ["wujia", "nanmeng"], "dual factions")
	for chapter in ["gusha_rank_eight", "gusha_fate_war", "gusha_southern_border"]: ctx.check(catalog.heroes("gusha", chapter).any(func(row: Dictionary): return row.hero_id == "wuyong"), "membership " + chapter)
	var session := _session()
	ctx.eq(session.store.player(1).max_health, 5, "ordinary lord bonus")
	session.store.player(2).faction_id = &"wujia"
	session.store.player(3).faction_id = &"nanmeng"
	session.store.player(4).faction_id = &"tianting"
	session.store.player(5).faction_id = &"tianting"
	ctx.eq(session.kernel.wuyong.faction_count(session.kernel), 3, "distinct factions, dual membership included once each")
	ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 1), 8, "health plus three factions")
	session.store.player(4).alive = false
	session.store.player(5).alive = false
	ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 1), 7, "dead-only faction removed")
	session.close()
	var other := _session(false)
	ctx.check(not other.kernel.wuyong.lord_skill(other.kernel, 2), "lord skill disabled on rebel")
	ctx.check(other.kernel.longgong.hand_limit(other.kernel, 2) >= 6, "Xiongxin independent of identity")
	other.close()
	ctx.end_test()

func _borrow_return() -> void:
	ctx.begin_test("borrow all Wu hands regardless of camp, choose arbitrary cards to return")
	var session := _session()
	session.store.player(2).faction_id = &"wujia"
	session.store.player(3).faction_id = &"nanmeng"
	var borrowed := _give(session, 2, &"shan")
	var untouched := _give(session, 3, &"sha")
	var own := _give(session, 1, &"tao")
	session.kernel.wuyong.push(session.kernel, "tiewan", 1)
	_drain(session)
	ctx.eq(session.store.card(borrowed).current_zone_id, Zones.hand(1), "enemy camp Wu hand borrowed")
	ctx.eq(session.store.card(untouched).current_zone_id, Zones.hand(3), "Nan alliance alone not collected")
	_snapshot(session)
	session.kernel.wuyong.push(session.kernel, "turn_end", 1)
	ctx.check(_until(session, "wuyong_tiewan_return"), "return request")
	_snapshot(session)
	_answer(session, {"card_ids": [own]})
	_drain(session)
	ctx.eq(session.store.card(own).current_zone_id, Zones.hand(2), "may return own card rather than original")
	ctx.eq(session.store.card(borrowed).current_zone_id, Zones.hand(1), "may retain borrowed card")
	ctx.eq(session.store.player(1).hero_runtime.tiewan_borrowers, [], "debt closed")
	session.close()
	ctx.end_test()

func _yinren_prepare() -> void:
	ctx.begin_test("Yinren preparation draws current hand size only with no Slash")
	var session := _session()
	var prepare := Phase.new()
	prepare.local = {"phase": Enums.Phase.PREPARE}
	session.kernel.push_frame(prepare)
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 0, "empty hand draws zero")
	_give(session, 1, &"shan")
	_give(session, 1, &"tao")
	prepare = Phase.new()
	prepare.local = {"phase": Enums.Phase.PREPARE}
	session.kernel.push_frame(prepare)
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 4, "two non-Slash cards draw two more before draw phase")
	_give(session, 1, &"huosha")
	prepare = Phase.new()
	prepare.local = {"phase": Enums.Phase.PREPARE}
	session.kernel.push_frame(prepare)
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 5, "elemental Slash prevents prepare draw")
	session.close()
	ctx.end_test()

func _yinren_awaken() -> void:
	ctx.begin_test("only hand Slashes become facedown Xiao, five awaken, Slash use blocks storage")
	var session := _session()
	var basic := _give(session, 1, &"sha")
	var fire := _give(session, 1, &"huosha")
	var thunder := _give(session, 1, &"leisha")
	var kept := _give(session, 1, &"shan")
	session.kernel.wuyong.push(session.kernel, "turn_end", 1)
	_until(session, "wuyong_yinren_cards")
	ctx.eq(session.state.pending_request.card_candidates, [basic, fire, thunder], "normal, fire and thunder Slash are legal; Dodge is excluded")
	_snapshot(session)
	_answer(session, {"card_ids": [basic, fire]})
	_drain(session)
	var stored: Array = session.zones.cards_in(session.kernel.wuyong.ren_zone(1))
	ctx.check(stored.size() == 2 and stored.has(basic) and stored.has(fire), "chosen Slashes become Xiao")
	ctx.eq(session.zones.cards_in(Zones.hand(1)), [thunder, kept], "unselected cards remain in hand")
	var public_view := Observe.build(session.kernel, 2)
	ctx.eq(public_view.players[0].ren_count, 2, "public count only")
	var events := Projector.project(session.kernel, session.journal.events, 2)
	var storage_events: Array = events.events.filter(func(event: Dictionary): return event.type == "ZONE_MOVE" and event.payload.get("reason", "") == "yinren")
	ctx.eq(storage_events.size(), 1, "one masked storage event")
	for event in storage_events: ctx.check(not event.payload.has("card_ids"), "Xiao face and identity hidden")
	_ren(session, 3)
	ctx.check(session.kernel.wuyong.play_actions(session.kernel, 1).is_empty(), "locked skills unavailable before awakening")
	ctx.check(not session.kernel.fairy.has_skill(session.kernel, 1, "songyoufeng"), "Songyoufeng not owned before awakening")
	var phase := Phase.new()
	phase.local = {"phase": Enums.Phase.PREPARE}
	session.kernel.push_frame(phase)
	_drain(session)
	ctx.check(session.store.player(1).hero_runtime.qibing_awakened, "five Xiao awaken")
	ctx.check(session.kernel.fairy.has_skill(session.kernel, 1, "songyoufeng"), "Songyoufeng acquired on awakening")
	ctx.eq(session.store.player(1).max_health, 5, "no invented max HP penalty")
	ctx.eq(session.zones.cards_in(session.kernel.wuyong.ren_zone(1)).size(), 5, "awakening does not spend Ren")
	ctx.check(session.kernel.wuyong.play_actions(session.kernel, 1).any(func(a: Dictionary): return a.name == "wuxianfeng"), "unlocked skill")
	_snapshot(session)
	var spare_slash := _give(session, 1, &"sha")
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	session.kernel.new_card_use_frame(1, [2], thunder)
	_drain(session)
	ctx.eq(session.store.player(1).hero_runtime.yinren_slash_turn, session.state.turn.turn_number, "actual elemental Slash use is tracked")
	session.kernel.wuyong.push(session.kernel, "turn_end", 1)
	_drain(session)
	ctx.eq(session.zones.cards_in(session.kernel.wuyong.ren_zone(1)).size(), 5, "used elemental Slash suppresses new Xiao")
	ctx.check(session.zones.cards_in(Zones.hand(1)).has(spare_slash), "spare Slash remains in hand")
	session.close()
	ctx.end_test()

func _songyoufeng() -> void:
	ctx.begin_test("Songyoufeng costs twice current HP and alternates on the recipient's turn ends")
	var session := _session()
	var ren := _ren(session, 6)
	session.store.player(2).health = 3
	session.store.player(3).health = 1
	session.store.player(1).hero_runtime.qibing_awakened = true
	session.store.player(1).hero_runtime.skills.append_array(["songyoufeng", "wuxianfeng"])
	ctx.eq(session.kernel.wuyong.song_targets(session.kernel, 1), [2], "excludes affordable seat at distance two and adjacent seat with four HP")
	session.kernel.wuyong.push(session.kernel, "songyoufeng", 1)
	_until(session, "wuyong_songyoufeng_target")
	_answer(session, {"targets": [2]})
	_until(session, "wuyong_songyoufeng_cards")
	ctx.eq(Observe.build(session.kernel, 2).pending_request.get("card_candidates", []), [], "opponent cannot see face-down choice")
	ctx.eq(session.state.pending_request.min_count, 6, "cost uses three current HP rather than four max HP")
	ctx.eq(session.state.pending_request.max_count, 6, "cost upper bound is exact")
	_snapshot(session)
	var request: Dictionary = Observe.build(session.kernel, 1).pending_request
	ctx.check(not session.submit_decision(1, Codec.encode(request, {"card_ids": ren.slice(0, 5)})).accepted, "insufficient selection rejected")
	_answer(session, {"card_ids": ren})
	_drain(session)
	var wind_zone: StringName = session.kernel.wuyong.wind_zone(2)
	ctx.eq(session.zones.cards_in(wind_zone).size(), 6, "chosen Xiao transferred")
	_finish_turn(session, 3)
	ctx.eq([session.store.player(2).health, session.store.player(2).max_health, session.zones.cards_in(wind_zone).size()], [3, 4, 6], "another character's turn leaves the recipient unchanged")
	_finish_turn(session, 2)
	ctx.eq([session.store.player(2).health, session.store.player(2).max_health, session.zones.cards_in(wind_zone).size()], [2, 4, 5], "first own turn loses one HP and one Xiao")
	var restored := Full.restore(Full.export_session(session))
	ctx.check(restored.ok, "restore between alternating effects: " + str(restored.get("error", "")))
	if restored.ok:
		session.close()
		session = restored.session
	var expected := [[2, 3, 4], [1, 3, 3], [2, 2, 2], [1, 2, 1], [1, 1, 0], [1, 1, 0]]
	for index in range(expected.size()):
		# Keep the recipient alive through the complete six-card cycle.
		if index == 2: ctx.eq(session.kernel.heal(2, 1), 1, "heal recipient before fourth turn")
		_finish_turn(session, 2)
		var player: RefCounted = session.store.player(2)
		ctx.eq([player.health, player.max_health, session.zones.cards_in(wind_zone).size()], expected[index], "HP, max HP and Xiao after own turn %d" % (index + 2))
	ctx.check(not session.journal.events.any(func(e: Dictionary): return e.type == "DAMAGE_APPLIED"), "HP loss not damage")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _finish_turn(session: RefCounted, seat: int) -> void:
	session.state.turn.begin_turn(seat, int(session.state.turn.turn_number) + 1)
	var turn := Turn.new()
	turn.local = {"seat_id": seat}
	turn.step_cursor = 2
	session.kernel.push_frame(turn)
	_drain(session)

func _response_order() -> void:
	ctx.begin_test("forced counterclockwise same-camp responders and impossible pass/cancel")
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(14, 8, &"classic_identity_8", {"identity_of_seat": {1: "lord", 2: "loyalist", 3: "rebel", 4: "loyalist", 5: "spy", 6: "rebel", 7: "rebel", 8: "rebel"}, "deal_starting_hands": false, "original_heroes": [{"seat_id": 1, "hero_id": "wuyong"}]}), "eight seats")
	session.state.frames.clear()
	session.state.turn.begin_turn(3, 1)
	var first := _give(session, 4, &"shan")
	var second := _give(session, 2, &"shan")
	var enemy := _give(session, 3, &"shan")
	var slash := Slash.new()
	slash.source_seat_id = 3
	slash.target_seat_ids = [1]
	slash.local = {"definition_id": "sha"}
	session.kernel.push_frame(slash)
	_until(session, "wuyong_tiewan_response")
	_snapshot(session)
	_answer(session, {"option": "发动铁腕"})
	_until(session, "wuyong_tiewan_forced")
	ctx.eq(session.state.pending_request.seat_id, 4, "first ally counterclockwise: 1,8,7,6,5,4,3,2")
	ctx.eq(session.state.pending_request.card_candidates, [first], "only matching card")
	ctx.check(not session.state.pending_request.can_pass, "mandatory")
	var request: Dictionary = Observe.build(session.kernel, 4).pending_request
	var refused: RefCounted = session.submit_decision(4, Codec.encode(request, {"pass": true}))
	ctx.check(not refused.accepted, "forged pass rejected")
	var cancelled: RefCounted = session.submit_decision(4, Codec.encode(request, {"card_ids": []}))
	ctx.check(not cancelled.accepted, "empty selection rejected")
	_snapshot(session)
	_answer(session, {"card_ids": [first]})
	_drain(session)
	ctx.eq(session.store.card(first).current_zone_id, Zones.DISCARD_PILE, "supplier's own card consumed")
	ctx.eq(session.store.card(second).current_zone_id, Zones.hand(2), "stop after successful ally")
	ctx.eq(session.store.card(enemy).current_zone_id, Zones.hand(3), "enemy never consulted")
	ctx.eq(session.store.player(1).health, 5, "Slash dodged")
	session.close()
	ctx.end_test()

func _response_fallback() -> void:
	for decline in [true, false]:
		ctx.begin_test("self response restored when " + ("declined" if decline else "no matching ally cards"))
		var session := _session()
		session.state.turn.turn_seat_id = 2
		var own := _give(session, 1, &"shan")
		var slash := Slash.new()
		slash.source_seat_id = 2
		slash.target_seat_ids = [1]
		slash.local = {"definition_id": "sha"}
		session.kernel.push_frame(slash)
		_until(session, "wuyong_tiewan_response")
		_answer(session, {"option": "自行响应" if decline else "发动铁腕"})
		var result: RefCounted = session.advance()
		ctx.eq(result.status, &"NEED_INPUT", "original request restored")
		ctx.check(session.state.pending_request.context.get("tiewan_done", false), "no repeat interception")
		_answer(session, {"card_ids": [own]})
		_drain(session)
		ctx.eq(session.store.player(1).health, 5, "own dodge consumed")
		session.close()
		ctx.end_test()

func _responses() -> void:
	for definition in [&"juedou", &"nanmanruqin", &"wanjianqifa"]:
		ctx.begin_test("Tiewan responds to " + str(definition))
		var session := _session()
		session.state.turn.turn_seat_id = 2
		var id := _give(session, 2, definition)
		var help := _give(session, 4, &"shan" if definition == &"wanjianqifa" else &"sha")
		var trick := Trick.new()
		trick.source_seat_id = 2
		trick.target_seat_ids = [1]
		trick.local = {"card_id": id, "definition_id": String(definition)}
		session.kernel.push_frame(trick)
		_until(session, "wuyong_tiewan_response")
		_answer(session, {"option": "发动铁腕"})
		_until(session, "wuyong_tiewan_forced")
		ctx.eq(session.state.pending_request.seat_id, 4, "same camp different faction")
		_answer(session, {"card_ids": [help]})
		_drain(session)
		ctx.eq(session.store.card(help).current_zone_id, Zones.DISCARD_PILE, "helper response consumed")
		ctx.eq(session.store.player(1).health, 5, "incoming trick answered")
		session.close()
		ctx.end_test()

func _wind() -> void:
	ctx.begin_test("limited skill spends all Xiao and tracks max HP changes")
	var session := _session()
	session.store.player(1).max_health = 4
	session.store.player(1).health = 4
	_start_wind(session)
	ctx.eq(session.kernel.hand_count(1), 4, "empty hand instantly fills to max HP of four")
	ctx.eq(session.zones.cards_in(session.kernel.wuyong.ren_zone(1)).size(), 0, "all Ren discarded")
	ctx.eq(session.store.player(1).hero_runtime.wuxianfeng_remaining, 10, "ten own turns")
	ctx.check(session.store.player(1).hero_runtime.wuxianfeng_used, "limited committed")
	var card: int = session.zones.cards_in(Zones.hand(1))[0]
	session.state.turn.turn_seat_id = 3
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 3, [card], &"fixture_snatch"), "lose card during enemy turn")
	ctx.eq(session.kernel.hand_count(1), 4, "snatch replenishes immediately")
	ctx.check(session.zones.cards_in(Zones.hand(3)).has(card), "draw does not undo transfer")
	session.kernel.reduce_max_health(1, 1, &"fixture")
	session.kernel.wuyong.enforce(session.kernel)
	_until(session, "wuyong_wuxianfeng_discard")
	ctx.eq(session.state.pending_request.context.hand_limit, 3, "max HP reduction forces discard to the new limit")
	ctx.eq(session.state.pending_request.min_count, 1, "must discard one")
	_answer(session, {"card_ids": session.state.pending_request.card_candidates.slice(0, 1)})
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 3, "hand balanced after max HP reduction")
	session.store.player(1).max_health = 4
	session.kernel.wuyong.enforce(session.kernel)
	ctx.eq(session.kernel.hand_count(1), 4, "hand refills after max HP increase")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _nullify_and_rescue() -> void:
	for supplied in [true, false]:
		ctx.begin_test("Tiewan nullify " + ("supplied" if supplied else "fallback"))
		var session := _session()
		session.state.turn.turn_seat_id = 2
		var helper := _give(session, 4 if supplied else 1, &"wuxiekeji")
		var card := _give(session, 2, &"wuzhongshengyou")
		var trick := Trick.new()
		trick.source_seat_id = 2
		trick.target_seat_ids = [2]
		trick.local = {"card_id": card}
		session.kernel.push_frame(trick)
		_until(session, "wuyong_tiewan_response")
		_answer(session, {"option": "发动铁腕"})
		if supplied:
			_until(session, "wuyong_tiewan_forced")
		else:
			_until(session, "nullify_window")
		_snapshot(session)
		_answer(session, {"card_ids": [helper]})
		_drain(session)
		ctx.eq(session.store.card(helper).current_zone_id, Zones.DISCARD_PILE, "nullify physically consumed")
		ctx.eq(session.kernel.hand_count(2), 1, "draw-two nullified; fixture source retains original card")
		session.close()
		ctx.end_test()
	ctx.begin_test("Tiewan forced peach rescues Wu during other's turn")
	var session := _session()
	session.state.turn.turn_seat_id = 2
	var peach := _give(session, 4, &"tao")
	session.store.player(1).health = 0
	session.kernel.start_dying_if_needed(1, -1)
	_until(session, "wuyong_tiewan_response")
	_answer(session, {"option": "发动铁腕"})
	_until(session, "wuyong_tiewan_forced")
	_answer(session, {"card_ids": [peach]})
	_drain(session)
	ctx.eq(session.store.player(1).health, 1, "supplied peach heals")
	ctx.eq(session.store.card(peach).current_zone_id, Zones.DISCARD_PILE, "peach consumed")
	session.close()
	ctx.end_test()

func _collateral() -> void:
	ctx.begin_test("Tiewan supplied Slash follows commanded collateral target")
	var session := _session()
	session.state.turn.turn_seat_id = 2
	var help := _give(session, 4, &"sha")
	var card := _give(session, 2, &"jiedaosharen")
	var trick := Trick.new()
	trick.source_seat_id = 2
	trick.target_seat_ids = [1]
	trick.local = {"card_id": card, "forced_slash_target_seat_id": 3}
	session.kernel.push_frame(trick)
	for _i in range(5):
		if not _until(session, "wuyong_tiewan_response"): break
		if session.kernel.stack.top().local.original_request.context.get("need", "") == "sha": break
		_answer(session, {"option": "自行响应"})
		_until(session, "nullify_window")
		_answer(session, {"pass": true})
	_answer(session, {"option": "发动铁腕"})
	_until(session, "wuyong_tiewan_forced")
	_answer(session, {"card_ids": [help]})
	_drain(session)
	ctx.eq(session.store.card(help).current_zone_id, Zones.DISCARD_PILE, "helper Slash consumed")
	ctx.eq(session.store.player(3).health, 3, "commanded target damaged")
	session.close()
	ctx.end_test()

func _wind_surplus() -> void:
	ctx.begin_test("draw surplus suspends other settlement for mandatory chosen discard; discard phase no loop")
	var session := _session()
	_start_wind(session)
	session.state.turn.turn_seat_id = 2
	session.zones.draw_cards(1, 3, &"fixture_extra_draw")
	ctx.eq(session.kernel.hand_count(1), 8, "transaction gains three before required choice")
	session.kernel.wuyong.enforce(session.kernel)
	_until(session, "wuyong_wuxianfeng_discard")
	ctx.eq(session.state.pending_request.min_count, 3, "discard exact surplus")
	ctx.check(not session.state.pending_request.can_pass, "discard cannot cancel")
	_snapshot(session)
	var chosen: Array = session.state.pending_request.card_candidates.slice(0, 3)
	_answer(session, {"card_ids": chosen})
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 5, "chosen discard resolves to5")
	for id in chosen: ctx.eq(session.store.card(id).current_zone_id, Zones.DISCARD_PILE, "chosen cost")
	session.store.player(1).health = 1
	session.state.turn.turn_seat_id = 1
	session.state.turn.phase = Enums.Phase.DISCARD
	var discard := Discard.new()
	discard.local = {"seat_id": 1}
	session.kernel.push_frame(discard)
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 5, "hand cap5 avoids perpetual discard/refill loop")
	session.close()
	ctx.end_test()

func _wind_duration() -> void:
	ctx.begin_test("other turns never decrement, expires after exactly ten own endings")
	var session := _session()
	_start_wind(session)
	for number in range(10):
		for other in [2, 3, 4, 5]:
			session.kernel.wuyong.push(session.kernel, "turn_end", other)
			_drain(session)
		ctx.eq(session.store.player(1).hero_runtime.wuxianfeng_remaining, 10 - number, "other turn does not count")
		session.state.turn.turn_number += 1
		session.kernel.wuyong.push(session.kernel, "turn_end", 1)
		_drain(session)
		ctx.eq(session.store.player(1).hero_runtime.wuxianfeng_remaining, 9 - number, "own ending counts once")
	ctx.check(not session.kernel.wuyong.active(session.kernel, 1), "expired")
	var card: int = session.zones.cards_in(Zones.hand(1))[0]
	session.kernel.fairy.move_to_hand(session.kernel, 2, [card], &"fixture_after_expiry")
	ctx.eq(session.kernel.hand_count(1), 4, "no refill after expiry")
	var ren := _ren(session, 3)
	session.kernel.wuyong.push(session.kernel, "wuxianfeng", 1)
	_drain(session)
	ctx.eq(session.store.player(1).hero_runtime.wuxianfeng_remaining, 0, "limited skill cannot reactivate")
	ctx.eq(session.zones.cards_in(session.kernel.wuyong.ren_zone(1)), ren, "failed second activation spends nothing")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _wind_response() -> void:
	ctx.begin_test("Tiewan under Wind consumes ally card without artificial own gain or discard")
	var session := _session()
	_start_wind(session)
	session.state.turn.turn_seat_id = 2
	var ids: Array = session.zones.cards_in(Zones.hand(1)).duplicate()
	var help := _give(session, 4, &"shan")
	var slash := Slash.new()
	slash.source_seat_id = 2
	slash.target_seat_ids = [1]
	slash.local = {"definition_id": "sha"}
	session.kernel.push_frame(slash)
	_until(session, "wuyong_tiewan_response")
	_answer(session, {"option": "发动铁腕"})
	_until(session, "wuyong_tiewan_forced")
	_answer(session, {"card_ids": [help]})
	_drain(session)
	ctx.eq(session.zones.cards_in(Zones.hand(1)), ids, "Wu hand untouched by supplier")
	ctx.eq(session.store.card(help).current_zone_id, Zones.DISCARD_PILE, "helper consumed")
	ctx.eq(session.store.player(1).health, 5, "dodged")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _lifecycle() -> void:
	ctx.begin_test("skill frames reject answers after close")
	var session := _session()
	var frame: RefCounted = session.kernel.wuyong.push(session.kernel, "tiewan", 1)
	session.close()
	ctx.eq(frame.handle_decision({}).error_code, &"HOST_RELEASED", "closed host guard")
	ctx.end_test()

func _full_games() -> void:
	for seats in [5, 8]:
		ctx.begin_test("AI completes actual Wu match " + str(seats))
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(20261014 + seats, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 1, "hero_id": "wuyong"}]}), "opening deal")
		var ai := AI.new()
		ai.configure("normal")
		var finished := false
		for _i in range(5000):
			var result: RefCounted = session.advance()
			if result.status == &"FINISHED": finished = true; break
			if result.status == &"ERROR": ctx.check(false, "full game " + result.message); break
			if session.state.pending_request != null:
				var view := Observe.build(session.kernel, session.state.pending_request.seat_id)
				var answer: Dictionary = ai.choose(view, view.pending_request)
				if not answer.ok: ctx.check(false, "AI choice " + str(answer)); break
				_answer(session, answer.payload)
		ctx.check(finished, "bounded actual terminal")
		session.close()
		ctx.end_test()
