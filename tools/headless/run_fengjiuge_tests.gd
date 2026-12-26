extends "res://tools/headless/run_jiantian_tests.gd"

const PlayF = preload("res://src/rules/turns/play_frame.gd")
const PhaseF = preload("res://src/rules/turns/phase_frame.gd")
const DraftF = preload("res://src/presentation/ui/ui_session.gd")
const ContractF = preload("res://src/data/contract_skill_pool.gd")
const ModesF = preload("res://src/data/mode_repository.gd")
const PrototypeF = preload("res://src/presentation/prototype/prototype_session.gd")
const AiDraftF = preload("res://src/ai/contract_draft.gd")


func _run() -> void:
	ctx.begin_suite("fengjiuge")
	_tianming_visibility()
	_protection_and_levels()
	_xunji_legacy_prompts_and_cap()
	_removal()
	_chain_transfer()
	_future_and_auras()
	_mode_switches()
	_previous_mingge_identity()
	_draft_entry()
	_previous_catalog()
	_previous_mingge_level()
	_bot_mark_removal()
	_bot_transitions()
	_bot_level_three_aura()
	_bot_ready_for_level_three()
	_bot_declines_future_self()
	_bot_switch_uses_own_tianming()
	_bot_hudao_near_level_three()
	_bot_hudao_avoids_lethal_chain()
	_bot_contract_draft()
	_bot_counter_control()
	_bot_ally_defense()
	_bot_hudao_identity_evidence()
	_bot_floor_damage()
	_bot_floor_chain_and_weapon()
	_bot_floor_skill_and_payment()
	_bot_tianming_identification()
	_bot_tianming_spy_exception()
	_bot_tianming_chain_and_cleanup()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)


func _tianming_visibility() -> void:
	ctx.begin_test("Tianming state and grant log are private to the giver and recipient")
	var session := _match(2, &"classic_identity_8")
	var grants: Array = session.journal.events.filter(func(event: Dictionary): return event.get("action") == "hudao_mark")
	ctx.eq(grants.size(), 1, "one opening grant")
	if not grants.is_empty():
		var grant: Dictionary = grants[0]
		var holder := int(grant.seat_id)
		var snapshot := Full.export_session(session)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_PRIVATE_TIANMING_CATALOG_SHAS[0]
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "restore a save from before the visibility change")
		for current in [session, restored.get("session")]:
			if current == null: continue
			var history: Array = current.journal.events.slice(int(grant.seq) - 1, int(grant.seq))
			for viewer in current.state.seat_id_list() + [-2]:
				for kind in (["spectator"] if viewer < 0 else ["player", "ai"]):
					var allowed: bool = viewer in [2, holder]
					var view := Observe.build(current.kernel, viewer, kind)
					var row: Dictionary = view.players.filter(func(player: Dictionary): return player.seat_id == holder)[0]
					ctx.eq(row.hero_runtime.get("tianming"), 1 if allowed else null, "mark in %s view for seat %d" % [kind, viewer])
					if not allowed:
						ctx.check(not row.hero_runtime.has("bonus"), "mark initialization does not identify a test-hero holder")
					var event: Dictionary = Projector.project(current.kernel, history, viewer, kind).events[0]
					var expected := {"seat_id": holder, "phase": grant.phase, "action": "hudao_mark"} if allowed else {}
					ctx.eq(event.payload, expected, "grant details in %s history for seat %d" % [kind, viewer])
					ctx.eq(event.seq, grant.seq, "private history preserves the event cursor")
			ctx.eq(current.store.player(holder).hero_runtime.get("tianming"), 1, "projection preserves authoritative mark")
		if restored.ok: restored.session.close()
	session.close()
	ctx.end_test()


func _bot_reply(session: RefCounted, bot: RefCounted) -> Dictionary:
	var seat: int = session.state.pending_request.seat_id
	var view := Observe.build(session.kernel, seat, "ai")
	var choice: Dictionary = bot.choose(view, view.pending_request)
	ctx.check(choice.ok, "live Bot chooses from projected request")
	return choice.get("payload", {})


func _bot_mark_removal() -> void:
	ctx.begin_test("Bot removes the last enemy Fortune and leaves enemy 12 Shang alone")
	var mode := &"classic_identity_5"
	var session := _match(2, mode, [{"seat_id": 1, "hero_id": "longgong"}, {"seat_id": 4, "hero_id": "honglian_mozun"}])
	var host: RefCounted = session.kernel
	var bot := PrototypeF.new()
	bot.level = "hard"
	var controller: RefCounted = bot._ai(mode)
	var lotus: RefCounted = session.store.player(4)
	lotus.identity_reveal = Enums.IdentityReveal.PUBLIC
	host.fengjiuge.set_mark(host, 1, "shang_count", 12)
	host.fengjiuge.set_mark(host, 4, "fortune", 1)
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play := PlayF.new()
	play.local = {"seat_id": 2}
	host.push_frame(play)
	host.advance_until_boundary()
	var activation := _bot_reply(session, controller)
	ctx.eq(activation.get("action_kind"), "mingge", "opens level-one active skill for valuable removal")
	_answer(session, activation)
	if _until(session, "mingge"):
		var target := _bot_reply(session, controller)
		ctx.eq(target.get("targets"), [4], "targets the last revive instead of a fatal Shang threshold")
		_answer(session, target)
		if _until(session, "mingge_count"):
			var count := _bot_reply(session, controller)
			ctx.eq(count.get("option"), "移除1个气运", "pays only one HP")
			_answer(session, count)
			if _until(session, "mingge"):
				var finish := _bot_reply(session, controller)
				ctx.eq(finish.get("targets"), [], "stops with budget left")
				_answer(session, finish)
				host.advance_until_boundary()
	ctx.eq([int(lotus.hero_runtime.fortune), host.longgong.shang_count(host, 1), session.store.player(2).health], [0, 12, 2], "actual mark and health settlement")
	session.close()
	ctx.end_test()


func _bot_transitions() -> void:
	ctx.begin_test("Bot confirms Xunji choices and evaluates optional Future Self")
	var mode := &"team_2v2"
	var session := _match(1, mode)
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(1)
	var prototype := PrototypeF.new()
	var controller: RefCounted = prototype._ai(mode)
	var ally_seat := -1
	for seat in session.state.seat_id_list():
		if seat != 1 and session.store.player(seat).camp_id == feng.camp_id: ally_seat = seat
	ctx.check(ally_seat > 0, "two-versus-two ally exists")
	var ally: RefCounted = session.store.player(ally_seat)
	feng.health = 1
	_hit(session, ally_seat, 1)
	if _until(session, "hudao"):
		var transfer := _bot_reply(session, controller)
		ctx.eq(transfer.get("option"), "转移给凤九歌", "ally accepts cards and charge when Mingjia absorbs the HP loss")
		_answer(session, transfer)
		_drain(session)
	ctx.eq([feng.health, ally.health, host.fengjiuge.charges(host, 1)], [1, 4, 1], "transfer keeps both health totals and grants charge")
	host.fengjiuge.add_charge(host, 1, 2)
	_push_prepare(session, 1, 1)
	if _until(session, "xunji"):
		var upgrade := _bot_reply(session, controller)
		ctx.eq(upgrade.get("option"), "发动寻己", "takes level two at one health")
		_answer(session, upgrade)
		if _until(session, "mingge_prepare"):
			var draw := _bot_reply(session, controller)
			ctx.eq(draw.get("option"), "发动命歌", "takes the prepare-phase cards")
			_answer(session, draw)
			_drain(session)
	ctx.eq(host.fengjiuge.level(host, 1), 2, "actual level-two settlement")
	var reds: Array = session.zones.cards_in(Zones.MAIN_DECK).filter(
		func(id: int): return session.store.card(id).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]).slice(0, 9)
	ctx.check(Fixture.give(session, 1, reds), "deal nine red cards")
	host.fengjiuge.push(host, "weilaishen", 1)
	if _until(session, "weilaishen"):
		var decline := _bot_reply(session, controller)
		ctx.check(decline.get("pass", false), "keeps nine red cards when level three is unsafe")
		_answer(session, decline)
		_drain(session)
	ctx.check(reds.all(func(id: int): return session.zones.cards_in(feng.hand_zone_id).has(id)), "declining spends no red cards")
	host.start_death(ally_seat, -1, &"fixture")
	_drain(session)
	var old_camp: StringName = feng.camp_id
	var old_identity: StringName = feng.identity_id
	feng.hero_runtime["xunji_charge_max"] = 5
	host.fengjiuge.add_charge(host, 1, 5)
	host.fengjiuge.push(host, "weilaishen", 1)
	if _until(session, "weilaishen"):
		var keep_reds := _bot_reply(session, controller)
		ctx.check(keep_reds.get("pass", false), "keeps nine red cards because level three no longer wins by switching sides")
		_answer(session, keep_reds)
		_drain(session)
	ctx.check(reds.all(func(id: int): return session.zones.cards_in(feng.hand_zone_id).has(id)), "declining spends no red cards")
	_push_prepare(session, 1, 10)
	if _until(session, "xunji"):
		_answer(session, _bot_reply(session, controller))
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 1), feng.camp_id, feng.identity_id, feng.faction_id], [3, old_camp, old_identity, &"mingyun"],
		"Xunji reaches level three without switching camp")
	ctx.check(session.state.victory == null, "level three does not end the match")
	session.close()

	session = _match(1, mode)
	host = session.kernel
	host.fengjiuge.advance(host, 1, 2)
	for maximum in [3, 4, 5]:
		var expected := "发动寻己" if maximum == 5 else "消耗蓄力提升上限"
		host.fengjiuge.add_charge(host, 1, maximum)
		_push_prepare(session, 1, maximum)
		if _until(session, "xunji"):
			for specialized in [true, false]:
				controller.fengjiuge_strategy_enabled = specialized
				ctx.eq(_bot_reply(session, controller).get("option"), expected, "Bot confirms the only legal option at %d/%d" % [maximum, maximum])
			controller.fengjiuge_strategy_enabled = true
			_answer(session, _bot_reply(session, controller))
			_drain(session)
		ctx.eq([host.fengjiuge.charges(host, 1), host.fengjiuge.charge_max(host, 1)], [0, mini(maximum + 1, 5)], "actual Bot settlement")
	ctx.eq(host.fengjiuge.level(host, 1), 3, "Bot cannot decline upgrade at 5/5")
	session.close()
	ctx.end_test()


func _bot_level_three_aura() -> void:
	ctx.begin_test("Bot strategy follows level-three aura: opposing camp gains, same camp suffers")
	var mode := &"team_2v2"
	var session := _match(1, mode)
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(1)
	var ally := -1
	var enemy := -1
	for player in session.state.players.values():
		if int(player.seat_id) == 1: continue
		if player.camp_id == feng.camp_id: ally = int(player.seat_id)
		else: enemy = int(player.seat_id)
	ctx.check(ally > 0 and enemy > 0, "both camps exist")
	host.fengjiuge.advance(host, 1, 3)
	var prototype := PrototypeF.new()
	prototype.level = "hard"
	var tactics := preload("res://src/ai/controllers/fengjiuge_tactics.gd")
	for observer in [enemy, ally]:
		var view := Observe.build(host, observer, "ai")
		var bot: RefCounted = prototype._ai(mode)
		var own: Dictionary = bot._player(observer, view)
		own.health = 2
		ctx.eq(tactics.action_score(bot, {"definition_id": "wuzhongshengyou"}, view, 10.0),
			30.0 if observer == enemy else 10.0, "Wuzhongshengyou bonus applies only to the beneficiary camp")
		ctx.eq(tactics.action_score(bot, {"definition_id": "tao"}, view, 10.0),
			16.0 if observer == enemy else 10.0, "Peach bonus applies only to the beneficiary camp")
		var feng_row: Dictionary = view.players.filter(func(row: Dictionary): return int(row.seat_id) == 1)[0]
		ctx.eq(tactics.damage_adjustment(bot, feng_row, view, int(feng_row.health)),
			-16.0 if observer == enemy else 16.0, "lethal adjustment protects opposing camp and removes own-camp debuff")
	var feng_view := Observe.build(host, 1, "ai")
	var feng_bot: RefCounted = prototype._ai(mode)
	ctx.eq(tactics.action_score(feng_bot, {"definition_id": "wuzhongshengyou"}, feng_view, 10.0), 30.0, "the singer keeps her own level-three bonus")
	ctx.eq(tactics.action_score(feng_bot, {"definition_id": "guohechaiqiao"}, feng_view, 10.0), 10.0, "dismantle no longer exploits a level-three enemy penalty")
	session.close()
	ctx.end_test()


func _bot_ready_for_level_three() -> void:
	ctx.begin_test("Bot keeps nine red cards for an imminent free upgrade and heals before losing Mingjia")
	var mode := &"team_2v2"
	var session := _match(1, mode)
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(1)
	var prototype := PrototypeF.new()
	var bot: RefCounted = prototype._ai(mode)
	host.fengjiuge.advance(host, 1, 2)
	feng.hero_runtime["xunji_charge_max"] = 5
	host.fengjiuge.add_charge(host, 1, 5)
	for seat in session.state.alive_seat_id_list():
		var player: RefCounted = session.store.player(seat)
		if player == feng: continue
		if player.camp_id == feng.camp_id:
			player.health = 1
		else:
			ctx.check(Fixture.give(session, seat, session.zones.cards_in(Zones.MAIN_DECK).slice(0, 10)), "target camp has a strong board")
	var red: Array = session.zones.cards_in(Zones.MAIN_DECK).filter(
		func(id: int): return session.store.card(id).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]).slice(0, 9)
	ctx.check(Fixture.give(session, 1, red), "nine red hand cards available")
	var peach: int = _give(session, 1, &"tao")
	ctx.check(peach > 0, "also has a peach")
	feng.health = 1
	var tactics := preload("res://src/ai/controllers/fengjiuge_tactics.gd")
	var heal := {"name": "use_card", "definition_id": "tao", "card_id": peach}
	var view := Observe.build(host, 1, "ai")
	bot.fengjiuge_transition_enabled = false
	ctx.eq(tactics.action_score(bot, heal, view, 40.0), 18.0, "old heuristic discounts healing under Mingjia")
	bot.fengjiuge_transition_enabled = true
	ctx.eq(tactics.action_score(bot, heal, view, 40.0), 40.0, "keeps normal healing priority before mandatory switch")
	feng.health = feng.max_health
	host.fengjiuge.push(host, "weilaishen", 1)
	if _until(session, "weilaishen"):
		bot.fengjiuge_transition_enabled = false
		ctx.eq(_bot_reply(session, bot).get("card_ids", []).size(), 9, "old policy pays in a strong but nonterminal destination")
		bot.fengjiuge_transition_enabled = true
		var keep := _bot_reply(session, bot)
		ctx.check(keep.get("pass", false), "Bot waits for the ready Xunji instead")
		_answer(session, keep)
		_drain(session)
	_push_prepare(session, 1, 1)
	if _until(session, "xunji"):
		_answer(session, _bot_reply(session, bot))
		_drain(session)
	ctx.eq(host.fengjiuge.level(host, 1), 3, "Xunji reaches level three before Draw")
	ctx.check(red.all(func(id: int): return session.zones.cards_in(feng.hand_zone_id).has(id)), "same level with all nine red cards intact")
	session.close()
	ctx.end_test()


func _bot_hudao_near_level_three() -> void:
	ctx.begin_test("Bot refuses optional Hudao transfer at 4/5 charges to keep level two")
	for mode in [&"landlord_3", &"landlord_contract_3"]:
		var session := _match(2, mode)
		var host: RefCounted = session.kernel
		var bot: RefCounted = PrototypeF.new()._ai(mode)
		host.fengjiuge.advance(host, 2, 2)
		session.store.player(2).hero_runtime["xunji_charge_max"] = 5
		host.fengjiuge.add_charge(host, 2, 4)
		host.fengjiuge.set_mark(host, 3, "tianming", 1)
		session.store.player(1).health = 1
		session.store.player(3).health = 4
		host.start_damage(1, 3, 1, Cards.DamageAttribute.NORMAL, &"fixture", -1)
		if _until(session, "hudao"):
			bot.fengjiuge_transition_enabled = false
			ctx.eq(_bot_reply(session, bot).get("option"), "转移给凤九歌", "old Bot always takes this profitable transfer")
			bot.fengjiuge_transition_enabled = true
			var keep := _bot_reply(session, bot)
			ctx.eq(keep.get("option"), "pass", "healthy farmer keeps the ally aura against a weak landlord")
			_answer(session, keep)
			_drain(session)
		ctx.eq([session.store.player(3).health, host.fengjiuge.charges(host, 2)], [3, 4], "no fifth charge granted")
		host.start_damage(1, 3, 2, Cards.DamageAttribute.NORMAL, &"fixture", -1)
		if _until(session, "hudao"):
			var protect := _bot_reply(session, bot)
			ctx.eq(protect.get("option"), "转移给凤九歌", "accepts transfer rather than dropping to one HP")
			_answer(session, protect)
			_drain(session)
		ctx.eq(host.fengjiuge.charges(host, 2), 5, "greater damage is still worth the fifth charge")
		session.close()
		session = _match(2, mode)
		host = session.kernel
		bot = PrototypeF.new()._ai(mode)
		host.fengjiuge.advance(host, 2, 2)
		session.store.player(2).hero_runtime["xunji_charge_max"] = 5
		host.fengjiuge.add_charge(host, 2, 4)
		host.fengjiuge.set_mark(host, 3, "tianming", 1)
		session.store.player(1).health = 4
		ctx.check(Fixture.give(session, 1, session.zones.cards_in(Zones.MAIN_DECK).slice(0, 8)), "landlord becomes the stronger side")
		session.store.player(3).health = 3
		host.start_damage(1, 3, 1, Cards.DamageAttribute.NORMAL, &"fixture", -1)
		if _until(session, "hudao"):
			var keep_strong := _bot_reply(session, bot)
			ctx.eq(keep_strong.get("option"), "pass", "still keeps level two when the opposing camp is stronger")
			_answer(session, keep_strong)
			_drain(session)
		ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [2, 4], "level two is preserved against a stronger opponent")
		session.close()
	ctx.end_test()


func _bot_declines_future_self() -> void:
	ctx.begin_test("Bot declines Future Self even before a vulnerable lord dies")
	var mode := &"classic_identity_5"
	var session := _match(5, mode)
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(5)
	var bot: RefCounted = PrototypeF.new()._ai(mode)
	host.fengjiuge.advance(host, 5, 2)
	feng.hero_runtime["xunji_charge_max"] = 5
	host.fengjiuge.add_charge(host, 5, 5)
	session.store.player(1).health = 1
	for seat in [2, 3, 4]:
		session.store.player(seat).identity_reveal = Enums.IdentityReveal.PUBLIC
		if seat in [2, 3]:
			ctx.check(Fixture.give(session, seat, session.zones.cards_in(Zones.MAIN_DECK).slice(0, 8)), "visible rebels are poised to win")
	var reds: Array = session.zones.cards_in(Zones.MAIN_DECK).filter(
		func(id: int): return session.store.card(id).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]).slice(0, 9)
	ctx.check(Fixture.give(session, 5, reds), "nine red cards available")
	host.fengjiuge.push(host, "weilaishen", 5)
	if _until(session, "weilaishen"):
		var keep_reds := _bot_reply(session, bot)
		ctx.check(keep_reds.get("pass", false), "declines Future Self because level three no longer switches sides")
		_answer(session, keep_reds)
		_drain(session)
	ctx.eq([feng.identity_id, feng.camp_id, host.fengjiuge.level(host, 5)], [&"spy", &"camp_spy", 2], "keeps level two and the original camp")
	ctx.check(reds.all(func(id: int): return session.zones.cards_in(feng.hand_zone_id).has(id)), "keeps all nine red cards")
	session.close()
	ctx.end_test()


func _bot_switch_uses_own_tianming() -> void:
	ctx.begin_test("Fengjiuge values her own visible Tianming when weighing a camp switch")
	var mode := &"classic_identity_5"
	var tactics := preload("res://src/ai/controllers/fengjiuge_tactics.gd")
	for setup in [[2, 3], [5, 4]]:
		var seat: int = setup[0]
		var holder: int = setup[1]
		var session := _match(seat, mode)
		var host: RefCounted = session.kernel
		var bot: RefCounted = PrototypeF.new()._ai(mode)
		for other in session.state.seat_id_list():
			host.fengjiuge.set_mark(host, other, "tianming", 1 if other == holder else 0)
		var view := Observe.build(host, seat, "ai")
		var marked: Dictionary = bot._player(holder, view)
		ctx.eq(marked.camp_id, "", "Fengjiuge sees the mark without a revealed role")
		ctx.eq(marked.hero_runtime.get("tianming"), 1, "uses the mark visible to its giver")
		var own: Dictionary = bot._player(seat, view)
		bot.fengjiuge_transition_enabled = false
		var previous: float = tactics._switch_value(bot, own, view)
		bot.fengjiuge_transition_enabled = true
		ctx.check(tactics._switch_value(bot, own, view) < previous, "the known marked camp is not counted as a probable future ally")
		session.close()
	ctx.end_test()


func _bot_hudao_avoids_lethal_chain() -> void:
	ctx.begin_test("Bot refuses to reroute an elemental hit through a known teammate")
	var mode := &"classic_identity_5"
	var session := _match(5, mode)
	var host: RefCounted = session.kernel
	var bot: RefCounted = PrototypeF.new()._ai(mode)
	host.fengjiuge.set_mark(host, 1, "tianming", 1)
	for seat in [4, 5]:
		session.store.player(seat).identity_reveal = Enums.IdentityReveal.PUBLIC
		host.set_chained(seat, true)
	session.store.player(4).health = 2
	host.start_damage(2, 1, 2, Cards.DamageAttribute.FIRE, &"fixture", -1)
	if _until(session, "hudao"):
		bot.fengjiuge_transition_enabled = false
		ctx.eq(_bot_reply(session, bot).get("option"), "转移给凤九歌", "old hostility branch ignores chain collateral")
		bot.fengjiuge_transition_enabled = true
		var avoid := _bot_reply(session, bot)
		ctx.eq(avoid.get("option"), "pass", "takes the nonlethal damage without starting a chain")
		_answer(session, avoid)
		_drain(session)
	ctx.eq([session.store.player(4).health, host.fengjiuge.charges(host, 5)], [2, 0], "known ally takes no collateral")
	session.close()
	ctx.end_test()


func _bot_contract_draft() -> void:
	ctx.begin_test("Contract Bot gives priority to damage growth while Mingjia is active")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "load original heroes")
	var offers := [{"skill_id": "chunqiu"}, {"skill_id": "qizong"}, {"skill_id": "tongfeng"}]
	for mode in [&"contract_2v2", &"landlord_contract_3"]:
		var feng := catalog.find("fengjiuge")
		ctx.eq(AiDraftF.choose(offers, feng, mode, 2), "qizong", "Fengjiuge combines redirection and damage growth")
		ctx.eq(AiDraftF.choose(offers, feng, mode, 2, AiDraftF.Revision.TONGFENG), "chunqiu", "historical draft remains reproducible")
		ctx.eq(AiDraftF.choose(offers, catalog.find("boqing"), mode, 2), "chunqiu", "other heroes use their normal selection")
	ctx.end_test()


func _bot_counter_control() -> void:
	ctx.begin_test("enemy bots skip a false wine kill, strip at the Future Self threshold and avoid finishing level three")
	var mode := &"team_2v2"
	var session := _match(1, mode)
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(1)
	var source := _adjacent_enemy(session, 1)
	if source <= 0:
		ctx.check(false, "enemy is in range")
		session.close()
		ctx.end_test()
		return
	var red: Array = session.zones.cards_in(Zones.MAIN_DECK).filter(
		func(id: int): return session.store.card(id).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND] and \
			session.kernel.instance_definition_id(id) not in [&"sha", &"jiu", &"guohechaiqiao", &"lebusishu", &"baguazhen"]).slice(0, 9)
	ctx.check(Fixture.give(session, 1, red), "near-nine-red hand")
	var armor: int = Fixture.card_ids_of(&"baguazhen")[0]
	ctx.check(Fixture.place_equipment(session, 1, armor).ok, "visible removable armor")
	Fixture.give_definition(session, source, &"sha")
	Fixture.give_definition(session, source, &"jiu")
	var dismantle: int = Fixture.give_definition(session, source, &"guohechaiqiao")[0]
	Fixture.give_definition(session, source, &"lebusishu")
	feng.health = 2
	host.fengjiuge.advance(host, 1, 2)
	_open_bot_play(session, source)
	var prototype := PrototypeF.new()
	for level in ["normal", "hard"]:
		prototype.level = level
		var bot: RefCounted = prototype._ai(mode)
		var view := Observe.build(host, source, "ai")
		var only_feng: Dictionary = view.pending_request.duplicate(true)
		only_feng.actions = only_feng.actions.filter(func(action: Dictionary):
			return action.get("definition_id", "") == "jiu" or action.get("definition_id", "") == "sha" and action.get("targets", []) == [1])
		ctx.eq(only_feng.actions.size(), 2, "legal wine and slash are present")
		if only_feng.actions.size() != 2: continue
		var wine: Dictionary = only_feng.actions.filter(func(action: Dictionary): return action.get("definition_id", "") == "jiu")[0]
		ctx.check(bot._action_score(wine, view, only_feng) <= 0.0, "two-HP Mingjia does not justify wine")
		var lebu: Array = view.pending_request.actions.filter(func(action: Dictionary):
			return action.get("definition_id", "") == "lebusishu" and action.get("targets", []) == [1])
		ctx.eq(lebu.size(), 1, "Indulgence is legal against Fengjiuge")
		if not lebu.is_empty():
			var with_counter: float = bot._action_score(lebu[0], view, view.pending_request)
			bot.fengjiuge_counter_enabled = false
			ctx.check(with_counter > bot._action_score(lebu[0], view, view.pending_request), "prefer locking the play of a stocked level-two enemy")
	ctx.check(Fixture.use_card(session, source, dismantle, [1]).accepted, "use real dismantle action")
	if _until(session, "effect_dismantle_pick"):
		var pick := _bot_reply(session, prototype._ai(mode))
		ctx.eq(pick.get("option"), "random_hand", "blind hand removal beats armor at nine cards")
		_answer(session, pick)
		host.advance_until_boundary()
	ctx.eq(host.hand_count(1), 8, "dismantle leaves fewer than nine candidates")
	ctx.check(session.zones.cards_in(feng.equipment_zone_id).has(armor), "dismantle chose the hand")
	_answer(session, {"action_kind": "pass"})
	_drain(session)
	var former_ally := -1
	for player in session.state.players.values():
		if player.seat_id != 1 and player.camp_id == feng.camp_id: former_ally = int(player.seat_id)
	ctx.check(former_ally > 0, "same-camp teammate exists")
	host.fengjiuge.advance(host, 1, 3)
	ctx.check(host.fengjiuge.penalized_at_level_three(host, former_ally), "level three penalizes the same-camp teammate")
	feng.health = 1
	Fixture.give_definition(session, source, &"huosha")
	_open_bot_play(session, source)
	var after_switch := Observe.build(host, source, "ai")
	var attacks: Array = after_switch.pending_request.actions.filter(func(action: Dictionary):
		return action.get("definition_id", "") == "huosha" and action.get("targets", []) == [1])
	ctx.eq(attacks.size(), 1, "an opposing-camp character can target Fengjiuge at level three")
	if attacks.size() == 1:
		var bot: RefCounted = prototype._ai(mode)
		var finish: float = bot._action_score(attacks[0], after_switch, after_switch.pending_request)
		bot.fengjiuge_counter_enabled = false
		ctx.check(finish < bot._action_score(attacks[0], after_switch, after_switch.pending_request), "opposing-camp bots avoid finishing level three because her aura benefits them")
	session.close()
	ctx.end_test()


func _bot_ally_defense() -> void:
	ctx.begin_test("a one-HP Tianming ally keeps a dodge when a one-HP Fengjiuge safely takes the hit")
	var mode := &"team_2v2"
	var session := _match(1, mode)
	var host: RefCounted = session.kernel
	var marked := -1
	for player in session.state.players.values():
		if int(player.hero_runtime.get("tianming", 0)) > 0: marked = int(player.seat_id)
	var source := _adjacent_enemy(session, marked)
	if source <= 0:
		ctx.check(false, "enemy is in range of the marked ally")
		session.close()
		ctx.end_test()
		return
	session.store.player(1).health = 1
	session.store.player(marked).health = 1
	var dodge: int = Fixture.give_definition(session, marked, &"shan")[0]
	var slash: int = Fixture.give_definition(session, source, &"sha")[0]
	var arrows: int = Fixture.give_definition(session, source, &"wanjianqifa")[0]
	var nullify: int = Fixture.give_definition(session, marked, &"wuxiekeji")[0]
	_open_bot_play(session, source)
	ctx.check(Fixture.use_card(session, source, slash, [marked]).accepted, "declare a real Slash")
	if _until(session, "slash_target_response"):
		var prototype := PrototypeF.new()
		var bot: RefCounted = prototype._ai(mode)
		var choice := _bot_reply(session, bot)
		ctx.check(choice.get("pass", false), "saves the dodge at a guaranteed transfer")
		var view := Observe.build(host, marked, "ai")
		for row in view.players:
			if int(row.seat_id) == 1: row.flags.append("CHAINED")
		var linked: Dictionary = bot.choose(view, view.pending_request)
		ctx.eq(linked.get("payload", {}).get("card_ids", []), [dodge], "does not assume a chained protector is safe")
		_answer(session, choice)
		host.advance_until_boundary()
	ctx.eq([session.store.player(1).health, session.store.player(marked).health], [1, 1], "forced transfer hurts neither player")
	ctx.eq(host.fengjiuge.charges(host, 1), 1, "one charge from the forced transfer")
	ctx.check(session.zones.cards_in(session.store.player(marked).hand_zone_id).has(dodge), "dodge remains in hand")
	var area_actions: Array = session.state.pending_request.actions.filter(func(action: Dictionary): return action.get("card_id", -1) == arrows)
	ctx.eq(area_actions.size(), 1, "area damage is legal")
	if area_actions.is_empty():
		session.close()
		ctx.end_test()
		return
	_answer(session, {"action_kind": "use_card", "card_id": arrows, "targets": area_actions[0].targets})
	var saw_nullify := false
	for _i in range(20):
		if not _until(session, "nullify_window"): break
		var request: RefCounted = session.state.pending_request
		var view := Observe.build(host, int(request.seat_id), "ai")
		if int(request.seat_id) == marked and int(view.nullify_window.target_seat_id) == marked:
			saw_nullify = true
			var prototype := PrototypeF.new()
			var bot: RefCounted = prototype._ai(mode)
			var keep := _bot_reply(session, bot)
			ctx.check(keep.get("pass", false), "keeps nullify for another target's effect window")
			bot.fengjiuge_counter_enabled = false
			ctx.eq(_bot_reply(session, bot).get("card_ids", []), [nullify], "the standard policy would spend it")
			break
		_auto_answer(session)
	ctx.check(saw_nullify, "reached the real per-target nullify window")
	session.close()
	ctx.end_test()


func _bot_hudao_identity_evidence() -> void:
	ctx.begin_test("identity bots credit attack intent to the original target of Hudao")
	var mode := &"classic_identity_5"
	var session := _match(5, mode)
	var host: RefCounted = session.kernel
	for player in session.state.players.values():
		host.fengjiuge.set_mark(host, int(player.seat_id), "tianming", 1 if int(player.seat_id) == 1 else 0)
	var before: int = session.journal.size()
	host.start_damage(3, 1, 8, Cards.DamageAttribute.NORMAL, &"slash", -1)
	_drain(session)
	var view := Observe.build(host, 4, "ai")
	view["public_events"] = Projector.project(host, session.journal.events.slice(before), 4, "ai").events
	var hits: Array = view.public_events.filter(func(event: Dictionary): return event.type == "DAMAGE_APPLIED")
	ctx.eq(hits.size(), 1, "one applied hit in public history")
	if hits.size() == 1:
		ctx.eq([hits[0].payload.target_seat_id, hits[0].payload.get("original_target_seat_id", -1)], [5, 1], "public history keeps both recipients")
	var before_switch: int = session.journal.size()
	host.fengjiuge.advance(host, 5, 3)
	var after_switch := Observe.build(host, 4, "ai")
	after_switch["public_events"] = Projector.project(host, session.journal.events.slice(before_switch), 4, "ai").events
	var prototype := PrototypeF.new()
	for level in ["normal", "hard"]:
		prototype.level = level
		var bot: RefCounted = prototype._ai(mode)
		bot._learn(view)
		ctx.eq(int(bot.lord_tendency.get(3, 0)), 2, "aggression against the lord is credited to the attacker")
		bot.lord_tendency[5] = -6
		bot._learn(after_switch)
		ctx.eq(int(bot.lord_tendency.get(5, 0)), -6, "level three keeps old alignment evidence because camp does not change")
	session.close()
	ctx.end_test()


func _adjacent_enemy(session: RefCounted, seat: int) -> int:
	for player in session.state.players.values():
		if player.camp_id != session.store.player(seat).camp_id and session.kernel.rules_query().distance_between(int(player.seat_id), seat) == 1:
			return int(player.seat_id)
	return -1


func _bot_floor_damage() -> void:
	ctx.begin_test("Bot holds pure damage against a stocked one-HP Mingjia")
	for mode in [&"team_2v2", &"classic_identity_5"]:
		var seat := 1 if mode == &"team_2v2" else 2
		var session := _match(seat, mode)
		var source := _adjacent_enemy(session, seat)
		var feng: RefCounted = session.store.player(seat)
		feng.health = 1
		feng.identity_reveal = Enums.IdentityReveal.PUBLIC
		Fixture.give_definition(session, seat, &"tao", 3)
		for definition in [&"sha", &"huogong", &"juedou", &"jiu"]:
			Fixture.give_definition(session, source, definition)
		_open_bot_play(session, source)
		var view := Observe.build(session.kernel, source, "ai")
		var request: Dictionary = view.pending_request.duplicate(true)
		request.actions = request.actions.filter(func(action: Dictionary):
			return action.get("targets", []) == [seat] or action.get("name", "") == "pass" or action.get("definition_id", "") == "jiu")
		ctx.eq(request.actions.size(), 5, "Slash, Fire Attack, Duel, Wine and pass are all legal")
		var prototype := PrototypeF.new()
		for level in ["normal", "hard"]:
			prototype.level = level
			var bot: RefCounted = prototype._ai(mode)
			var chosen: Dictionary = bot.choose(view, request)
			ctx.eq(chosen.get("payload", {}).get("action_kind"), "pass", "beats stock and low-health bonuses")
			if mode == &"team_2v2":
				bot.fengjiuge_floor_enabled = false
				var old: Dictionary = bot.choose(view, request)
				ctx.eq(old.get("payload", {}).get("targets"), [seat], "old policy attacks the armored seat")
		session.close()
	ctx.end_test()


func _bot_floor_chain_and_weapon() -> void:
	ctx.begin_test("Bot values actual chain damage and weapon stripping at Mingjia's floor")
	var mode := &"team_2v2"
	var session := _match(1, mode)
	var source := _adjacent_enemy(session, 1)
	var host: RefCounted = session.kernel
	var feng: RefCounted = session.store.player(1)
	feng.health = 1
	var chained := -1
	for player in session.state.players.values():
		if int(player.seat_id) != 1 and player.camp_id == feng.camp_id: chained = int(player.seat_id)
	host.set_chained(1, true)
	host.set_chained(chained, true)
	var thunder: int = Fixture.give_definition(session, source, &"leisha")[0]
	_open_bot_play(session, source)
	var prototype := PrototypeF.new()
	var view := Observe.build(host, source, "ai")
	var request: Dictionary = view.pending_request.duplicate(true)
	request.actions = request.actions.filter(func(action: Dictionary): return action.get("name", "") == "pass" or action.get("targets", []) == [1])
	var choice: Dictionary = prototype._ai(mode).choose(view, request).payload
	ctx.eq(choice.get("card_id"), thunder, "plans an elemental Slash to reach the other enemy")
	_answer(session, choice)
	host.advance_until_boundary()
	if session.state.pending_request.context.get("reason", "") == "hudao": _answer(session, {"option": "pass"})
	_drain(session)
	ctx.eq(feng.health, 1, "direct hit does not lower Fengjiuge's HP")
	ctx.eq(session.store.player(chained).health, 3, "the chained enemy took real damage")
	session.close()

	session = _match(1, mode)
	source = _adjacent_enemy(session, 1)
	session.store.player(1).health = 1
	Fixture.give_definition(session, 1, &"tao", 3)
	var blade: int = Fixture.card_ids_of(&"hanbingjian")[0]
	ctx.check(Fixture.place_equipment(session, source, blade).ok, "equip Ice Sword")
	var slash: int = Fixture.give_definition(session, source, &"sha")[0]
	_open_bot_play(session, source)
	ctx.check(Fixture.use_card(session, source, slash, [1]).accepted, "declare an ordinary Slash with Ice Sword")
	if _until(session, "weapon_damage_alternative"):
		var alternative := _bot_reply(session, prototype._ai(mode))
		ctx.eq(alternative.get("option"), "hanbingjian_discard_two", "chooses the card-removal effect")
		_answer(session, alternative)
		_drain(session)
	ctx.eq(session.kernel.hand_count(1), 1, "the weapon removed two cards")
	session.close()
	ctx.end_test()


func _bot_floor_skill_and_payment() -> void:
	ctx.begin_test("limited skill targets and follow-up costs ignore damage to Mingjia's floor")
	var mode := &"classic_identity_5"
	var session := _match(2, mode, [{"seat_id": 1, "hero_id": "qinbaisheng"}])
	var prototype := PrototypeF.new()
	prototype.level = "hard"
	for seat in [2, 3]:
		session.store.player(seat).health = 1
		session.store.player(seat).identity_reveal = Enums.IdentityReveal.PUBLIC
	_open_bot_play(session, 1)
	_answer(session, {"action_kind": "quanjian"})
	if _until(session, "qinbaisheng_quanjian"):
		var target := _bot_reply(session, prototype._ai(mode))
		ctx.eq(target.get("targets"), [3], "commits the limited attack to a mortal enemy")
		_answer(session, target)
	session.close()

	session = _match(2, &"landlord_3", [{"seat_id": 1, "hero_id": "qihai_laozu"}])
	for seat in [2, 3]: session.store.player(seat).health = 1
	_open_bot_play(session, 1)
	var view := Observe.build(session.kernel, 1, "ai")
	var actions: Array = view.pending_request.actions.filter(func(action: Dictionary): return action.get("name", "") == "jueji")
	ctx.eq(actions.size(), 1, "Jueji is still a legal action")
	if actions.size() == 1:
		var bot: RefCounted = prototype._ai(&"landlord_3")
		ctx.check(bot._action_score(actions[0], view, view.pending_request) < 0.0, "Jueji cannot eliminate the protected side")
		bot.fengjiuge_floor_enabled = false
		ctx.check(bot._action_score(actions[0], view, view.pending_request) > 0.0, "old Jueji scoring treats Mingjia as a lethal target")
	session.close()

	session = _match(1, &"team_2v2")
	var source := _adjacent_enemy(session, 1)
	session.store.player(1).health = 1
	var weapon: int = Fixture.card_ids_of(&"guanshifu")[0]
	ctx.check(Fixture.place_equipment(session, source, weapon).ok, "equip Axe")
	var dodge: int = Fixture.give_definition(session, 1, &"shan")[0]
	var slashes := Fixture.give_definition(session, source, &"sha", 3)
	_open_bot_play(session, source)
	ctx.check(Fixture.use_card(session, source, int(slashes[0]), [1]).accepted, "declare a Slash for the follow-up fixture")
	if _until(session, "slash_target_response"):
		_answer(session, {"card_ids": [dodge]})
		if _until(session, "guanshifu_discard_two"):
			var follow := _bot_reply(session, prototype._ai(&"team_2v2"))
			ctx.check(follow.get("pass", false), "does not pay twice for a zero-damage hit")
			_answer(session, follow)
			session.kernel.advance_until_boundary()
	ctx.eq(session.kernel.hand_count(source), 2, "both follow-up cards remain in hand")
	session.close()
	ctx.end_test()


func _open_bot_play(session: RefCounted, seat: int) -> void:
	session.state.turn.begin_turn(seat, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play := PlayF.new()
	play.local = {"seat_id": seat}
	session.kernel.push_frame(play)
	session.kernel.advance_until_boundary()


func _bot_tianming_identification() -> void:
	ctx.begin_test("a marked rebel recognizes the hidden singer despite misleading public tendencies")
	for mode in [&"classic_identity_5", &"classic_identity_8"]:
		var session := _match(2, mode)
		var host: RefCounted = session.kernel
		# Use adjacent rebels in both fixtures. The authorized observation still masks identities.
		for player in session.state.players.values():
			host.fengjiuge.set_mark(host, int(player.seat_id), "tianming", 1 if int(player.seat_id) == 3 else 0)
		Fixture.give_definition(session, 3, &"sha")
		Fixture.give_definition(session, 3, &"wanjianqifa")
		_open_bot_play(session, 3)
		var view := Observe.build(host, 3, "ai")
		var singer: Dictionary = view.players.filter(func(row: Dictionary): return row.seat_id == 2)[0]
		var holder: Dictionary = view.players.filter(func(row: Dictionary): return row.seat_id == 3)[0]
		ctx.eq([singer.camp_id, int(holder.hero_runtime.get("tianming", 0))], ["", 1], "Bot sees its own mark and a hidden singer")
		var request: Dictionary = view.pending_request.duplicate(true)
		request.actions = request.actions.filter(func(action: Dictionary):
			return action.get("name", "") == "pass" or action.get("definition_id", "") == "wanjianqifa" \
				or action.get("definition_id", "") == "sha" and action.get("targets", []) == [2])
		ctx.eq(request.actions.size(), 3, "the hostile play options are legal under the rules")
		var prototype := PrototypeF.new()
		for level in ["normal", "hard"]:
			prototype.level = level
			var bot: RefCounted = prototype._ai(mode)
			bot.lord_tendency[2] = -8
			ctx.check(bot._known_friend(2, view), "the mark overrides old behavior scoring")
			ctx.eq(bot._relation(2, view), -1.0, "the marked rebel can determine the singer's camp")
			var choice: Dictionary = bot.choose(view, request)
			ctx.eq(choice.get("payload", {}).get("action_kind"), "pass", "neither Slash nor an area attack harms the singer")
		_answer(session, {"action_kind": "pass"})
		_drain(session)
		host.fengjiuge.advance(host, 2, 3)
		view = Observe.build(host, 3, "ai")
		var after: RefCounted = prototype._ai(mode)
		ctx.check(after._known_friend(2, view), "old Tianming still identifies the singer after level three")
		ctx.eq(after._relation(2, view), -1.0, "level three keeps the hidden singer's camp inferred from the own mark")
		session.close()
	ctx.end_test()


func _bot_tianming_spy_exception() -> void:
	ctx.begin_test("the lord protects an ambiguous Tianming singer until visible roles establish a spy")
	var mode := &"classic_identity_5"
	var session := _match(5, mode)
	var host: RefCounted = session.kernel
	for player in session.state.players.values():
		host.fengjiuge.set_mark(host, int(player.seat_id), "tianming", 1 if int(player.seat_id) == 1 else 0)
	Fixture.give_definition(session, 1, &"sha")
	_open_bot_play(session, 1)
	var prototype := PrototypeF.new()
	prototype.level = "hard"
	var bot: RefCounted = prototype._ai(mode)
	bot.lord_tendency[5] = 8
	var view := Observe.build(host, 1, "ai")
	var request: Dictionary = view.pending_request.duplicate(true)
	request.actions = request.actions.filter(func(action: Dictionary): return action.get("name", "") == "pass" or action.get("targets", []) == [5])
	ctx.eq(request.actions.size(), 2, "a valid Slash against the hidden singer is offered")
	ctx.check(bot._known_friend(5, view), "the uncertain protector is shielded from hostile actions")
	ctx.eq(bot._relation(5, view), 0.0, "the mark alone does not establish a loyalist identity")
	ctx.eq(bot.choose(view, request).get("payload", {}).get("action_kind"), "pass", "does not attack the uncertain protector")
	var outsider := Observe.build(host, 2, "ai")
	bot.lord_tendency[5] = -8
	ctx.check(not bot._known_friend(5, outsider) and bot._relation(5, outsider) > 0.0, "an unmarked observer cannot use the private pact")
	var duel := view.duplicate(true)
	for player in duel.players:
		if player.seat_id not in [1, 5]: player.alive = false
	ctx.eq(bot._relation(5, duel), 1.0, "a surviving one-on-one opponent remains hostile")
	ctx.check(not bot._known_friend(5, duel), "the private pact does not stall a duel")
	session.store.player(4).identity_reveal = Enums.IdentityReveal.PUBLIC
	view = Observe.build(host, 1, "ai")
	ctx.check(not bot._known_friend(5, view), "the sole loyalist is visible, so the singer is a spy")
	ctx.eq(bot._relation(5, view), 1.0, "positive evidence wins over the ambiguous pact")
	ctx.eq(bot.choose(view, request).get("payload", {}).get("targets"), [5], "the Bot can attack after the identity is established")
	session.close()
	ctx.end_test()


func _bot_tianming_chain_and_cleanup() -> void:
	ctx.begin_test("a marked lord avoids damage through chains and uses dismantle to help the singer")
	var mode := &"classic_identity_8"
	var session := _match(8, mode, [{"seat_id": 1, "hero_id": "qihai_laozu"}])
	var host: RefCounted = session.kernel
	for player in session.state.players.values():
		host.fengjiuge.set_mark(host, int(player.seat_id), "tianming", 1 if int(player.seat_id) == 1 else 0)
	var enemy := _adjacent_enemy(session, 1)
	ctx.check(enemy > 0, "external opponent is in range")
	if enemy <= 0:
		session.close()
		ctx.end_test()
		return
	session.store.player(enemy).identity_reveal = Enums.IdentityReveal.PUBLIC
	host.set_chained(enemy, true)
	host.set_chained(8, true)
	host.fengjiuge.advance(host, 8, 2)
	var normal: int = Fixture.give_definition(session, 1, &"sha")[0]
	Fixture.give_definition(session, 1, &"leisha")
	var dismantle: int = Fixture.give_definition(session, 1, &"guohechaiqiao")[0]
	Fixture.give_definition(session, 8, &"tao", 3)
	var delay: int = Fixture.card_ids_of(&"lebusishu")[0]
	ctx.check(Fixture.place_judgment(session, 8, delay, enemy).ok, "place a harmful delayed trick on the singer")
	_open_bot_play(session, 1)
	var prototype := PrototypeF.new()
	prototype.level = "hard"
	var bot: RefCounted = prototype._ai(mode)
	var view := Observe.build(host, 1, "ai")
	ctx.eq(bot._relation(8, view), 0.0, "identity remains ambiguous during level two")
	var request: Dictionary = view.pending_request.duplicate(true)
	request.actions = request.actions.filter(func(action: Dictionary):
		return action.get("name", "") in ["pass", "jueji"] or action.get("targets", []) == [enemy] \
			and action.get("definition_id", "") in ["sha", "leisha"])
	ctx.eq(request.actions.size(), 4, "ordinary Slash, elemental Slash, Jueji and pass are legal")
	var attacks: Array = request.actions.filter(func(action: Dictionary): return bot._harms_known_friend(action, view))
	ctx.eq(attacks.size(), 2, "Jueji and propagated damage both expose the guardian")
	ctx.eq(bot.choose(view, request).get("payload", {}).get("card_id"), normal, "can still direct a safe Slash at the enemy")
	ctx.check(Fixture.use_card(session, 1, dismantle, [8]).accepted, "remove the singer's delayed trick")
	if _until(session, "effect_dismantle_pick"):
		var pick := _bot_reply(session, bot)
		ctx.eq(pick.get("option"), "card:%d" % delay, "the pact protects hand cards and enables judgment cleanup")
		_answer(session, pick)
		host.advance_until_boundary()
	ctx.eq([host.hand_count(8), session.zones.cards_in(session.store.player(8).judgment_zone_id).size()], [3, 0], "the hand survives and the delayed trick is gone")
	session.store.player(5).identity_reveal = Enums.IdentityReveal.PUBLIC
	view = Observe.build(host, 1, "ai")
	ctx.eq(bot._relation(8, view), -1.0, "a revealed spy elsewhere confirms the singer is loyal")
	session.close()
	ctx.end_test()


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

	# Third transfer is forced at lethal damage and reaches 3/3.
	session.state.turn.begin_turn(3, 2)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	_hit(session, 3, 3)
	session.advance()
	ctx.check(session.state.pending_request == null, "filling charges during transfer opens no spending request")
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2), ally.health], [1, 3, 3, 3], "forced transfer keeps the charge pool full")

	_hit(session, 3, 1)
	if _until(session, "hudao"):
		_answer(session, {"option": "转移给凤九歌"})
		session.advance()
	ctx.check(session.state.pending_request == null, "transfer at full charge also opens no spending request")
	ctx.eq([host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [3, 3], "charges stay clamped at current cap 3/3")
	ctx.check(not host.fengjiuge.spend_upgrade(host, 2) and not host.fengjiuge.expand_charge_max(host, 2), "spending is forbidden outside own prepare phase")
	_push_prepare(session, 3, 3)
	session.advance()
	ctx.check(session.state.pending_request == null, "another player's prepare phase cannot spend Fengjiuge's charges")

	var feng_hand_before: int = host.hand_count(2)
	_push_prepare(session, 2, 4)
	if _expect_xunji(session, ["发动寻己", "消耗蓄力提升上限"]):
		ctx.eq([int(session.state.pending_request.context.cost), int(session.state.pending_request.context.next_level), int(session.state.pending_request.context.charges), int(session.state.pending_request.context.charge_max)], [3, 2, 3, 3], "level 1->2 Xunji prompt shows cost 3 at 3/3")
		_snapshot(session)
		_answer(session, {"option": "发动寻己"})
		if _until(session, "mingge_prepare"):
			_answer(session, {"option": "发动命歌"})
			_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 0, 3], "level 1->2 spends 3 charges leaving 0/3")
	ctx.eq(host.hand_count(2), feng_hand_before + 3, "upgrading to level 2 in prepare phase enables level 2 prepare draw immediately")

	ally.health = 2
	var ally_hand_before: int = host.hand_count(3)
	_push_prepare(session, 3, 5)
	if _until(session, "mingge_prepare"):
		_answer(session, {"option": "发动命歌"})
		_drain(session)
	ctx.eq(host.hand_count(3), ally_hand_before + 4, "ally can draw their maximum HP at level two")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 2), 6, "ally hand limit bonus")

	for maximum in [3, 4]:
		for _i in range(maximum):
			_hit(session, 3, 2)
			_drain(session)
		_push_prepare(session, 2, maximum + 3)
		if _expect_xunji(session, ["消耗蓄力提升上限"]):
			ctx.eq(host.fengjiuge.charges(host, 2), maximum, "the only effect awaits confirmation")
			_answer(session, {"option": "消耗蓄力提升上限"})
			_drain(session)
		ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 0, maximum + 1], "spending full charges expands cap by one")

	# 4/5 charges at level 2 are still short of 5.
	for _i in range(4):
		_hit(session, 3, 2)
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [2, 4, 5], "4/5 charges are not enough for level 2->3")
	_push_prepare(session, 2, 8)
	if _until(session, "mingge_prepare"):
		_answer(session, {"pass": true})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2)], [2, 4], "prepare phase at 4/5 does not offer level 3 upgrade")

	_hit(session, 3, 2)
	_drain(session)
	ctx.eq([host.fengjiuge.charges(host, 2), host.fengjiuge.charge_max(host, 2)], [5, 5], "5/5 charges retained for upgrade")
	_push_prepare(session, 2, 9)
	if _expect_xunji(session, ["发动寻己"]):
		ctx.eq([int(session.state.pending_request.context.cost), int(session.state.pending_request.context.next_level), int(session.state.pending_request.context.charges), int(session.state.pending_request.context.charge_max)], [5, 3, 5, 5], "level 2->3 Xunji prompt shows cost 5 at 5/5")
		_snapshot(session)
		_answer(session, {"option": "发动寻己"})
		_drain(session)
	ctx.eq([host.fengjiuge.level(host, 2), host.fengjiuge.charges(host, 2), feng.faction_id, feng.identity_id, feng.camp_id], [3, 0, &"mingyun", &"rebel", &"camp_rebel"], "spending 5 charges reaches level three and changes only the faction")
	ctx.check(not feng.hero_runtime.skills.has("hudao"), "Hudao lost")
	ctx.eq(host.fengjiuge.health_floor(host, 2), 0, "Mingjia lost")
	ctx.eq(host.wuyong.factions(host, 2), ["mingyun"], "previous faction excluded")
	ctx.eq(host.fengjiuge.hand_limit(host, 3, 10), 0, "enemy cap reflects their own turn gains only")
	_snapshot(session)
	_push_prepare(session, 2, 10)
	host.fengjiuge.add_charge(host, 2, 5)
	session.advance()
	ctx.check(session.state.pending_request == null and host.fengjiuge.charges(host, 2) == 0, "level three has no further Xunji trigger")
	var formatter: RefCounted = preload("res://src/presentation/ui/battle_log.gd").new(Observe.build(host, 2), {})
	var projected_events: Array = Projector.project(host, session.journal.events, 2).events
	var lines: Array = projected_events.map(func(event: Dictionary): return formatter.line(event))
	for part in ["获得1个蓄力点", "蓄力上限提升至4", "蓄力上限提升至5", "消耗3个蓄力点", "消耗5个蓄力点"]:
		ctx.check(lines.any(func(line: String): return line.contains("【寻己】") and line.contains(part)), "combat log records Xunji: " + part)
	host.apply_health_loss(2, 1)
	ctx.check(host.start_dying_if_needed(2, -1), "one more HP loss triggers dying after Mingjia is gone")
	session.close()
	ctx.end_test()


func _expect_xunji(session: RefCounted, options: Array) -> bool:
	if not _until(session, "xunji"):
		return false
	var request: RefCounted = session.state.pending_request
	var view := Observe.build(session.kernel, request.seat_id)
	ctx.eq(request.options, options, "only legal Xunji options")
	ctx.check(not request.can_pass, "Xunji must be confirmed even with only one option")
	for payload in [{"pass": true}, {"option": "pass"}]:
		var result: RefCounted = session.submit_decision(request.seat_id, Codec.encode(view.pending_request, payload))
		ctx.check(not result.accepted and session.state.pending_request == request, "cannot skip Xunji with " + str(payload))
	return true


func _xunji_legacy_prompts_and_cap() -> void:
	ctx.begin_test("old Xunji saves refresh prepare choices and retire immediate expansion")
	var session := _match()
	var host: RefCounted = session.kernel
	var old_catalog: String = Full.PRE_XUNJI_PREPARE_CATALOG_SHAS[0]
	host.fengjiuge.add_charge(host, 2, 3)
	_push_prepare(session, 2, 1)
	if _until(session, "xunji"):
		var snapshot := Full.export_session(session)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = old_catalog
		snapshot.rule.pending_request.options = ["发动寻己", "pass"]
		snapshot.rule.pending_request.can_pass = true
		for previous_max in [3, 8]:
			snapshot.rule.players["2"].hero_runtime.merge({"xunji_charge_max": previous_max, "xunji_charge": previous_max}, true)
			var restored := Full.restore(snapshot)
			ctx.check(restored.ok, "open old optional prepare prompt: " + str(restored.get("error", "")))
			if restored.ok:
				var loaded: RefCounted = restored.session
				var loaded_host: RefCounted = loaded.kernel
				var expected_cap := mini(previous_max, 5)
				ctx.eq([loaded_host.fengjiuge.charges(loaded_host, 2), loaded_host.fengjiuge.charge_max(loaded_host, 2)], [expected_cap, expected_cap], "old capacity is capped at five")
				var options := ["发动寻己", "消耗蓄力提升上限"] if previous_max == 3 else ["发动寻己"]
				if _expect_xunji(loaded, options):
					_answer(loaded, {"option": options[-1]})
					_drain(loaded)
					var expected := [1, 0, 4] if previous_max == 3 else [2, 2, 5]
					ctx.eq([loaded_host.fengjiuge.level(loaded_host, 2), loaded_host.fengjiuge.charges(loaded_host, 2), loaded_host.fengjiuge.charge_max(loaded_host, 2)], expected, "restored prompt spends only the chosen charge cost")
				loaded.close()
	session.close()

	session = _match()
	host = session.kernel
	session.state.turn.begin_turn(3, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	host.fengjiuge.add_charge(host, 2, 3)
	host.fengjiuge.push(host, "xunji_expand", 2)
	var frame: RefCounted = host.stack.top()
	var request: RefCounted = host.make_choice_for_frame(frame)
	request.seat_id = 2
	request.kind = Enums.ChoiceKind.CHOOSE_OPTION
	request.options = ["消耗蓄力提升上限", "pass"]
	request.can_pass = true
	request.context = {"reason": "xunji_expand", "charges": 3, "charge_max": 3, "next_max": 4}
	host.publish_request(frame, request)
	var snapshot := Full.export_session(session)
	snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = old_catalog
	var restored := Full.restore(snapshot)
	ctx.check(restored.ok, "open old immediate expansion prompt: " + str(restored.get("error", "")))
	if restored.ok:
		var loaded: RefCounted = restored.session
		ctx.check(loaded.state.pending_request == null, "old immediate prompt is cleared")
		_push_prepare(loaded, 2, 2)
		if _expect_xunji(loaded, ["发动寻己", "消耗蓄力提升上限"]):
			ctx.eq(loaded.state.pending_request.context.charges, 3, "full charges wait for own prepare phase")
		loaded.close()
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
	ctx.eq([feng.identity_id, feng.camp_id, feng.faction_id], [&"rebel", &"camp_rebel", &"mingyun"], "Future Self changes only the faction")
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
	session.state.turn.begin_turn(2, 5)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	session.zones.draw_cards(2, 1, &"fixture")
	ctx.eq(host.hand_count(2), 3, "the singer gains the level-three bonus on her own turn")
	_snapshot(session)
	session.close()
	ctx.end_test()


func _mode_switches() -> void:
	for mode in [&"classic_identity_5", &"classic_identity_8"]:
		ctx.begin_test("level three changes only the faction in " + String(mode))
		for seat in [2, 4, 5]:
			var session := _match(seat, mode)
			var player: RefCounted = session.store.player(seat)
			var identity: StringName = player.identity_id
			var camp: StringName = player.camp_id
			if identity == ModesF.IDENTITY_SPY:
				var marked: Array = session.state.players.values().filter(
					func(member: RefCounted): return int(member.hero_runtime.get("tianming", 0)) > 0)
				ctx.eq(marked.size(), 1, "spy Fengjiuge gives one starting Tianming mark")
				if marked.size() == 1:
					ctx.eq(marked[0].camp_id, ModesF.CAMP_LORD, "spy Fengjiuge marks a lord camp member")
					ctx.eq(int(marked[0].hero_runtime.tianming), 1, "the protected player starts with one mark")
					ctx.eq(session.kernel.fengjiuge.protect_owner(session.kernel, marked[0].seat_id, 1), seat,
						"the starting mark enables Hudao for spy Fengjiuge")
			session.kernel.fengjiuge.advance(session.kernel, seat, 3)
			_expect_role(session, seat, identity, camp, seat)
			var observer := 1 if seat != 1 else 2
			var other_view := Observe.build(session.kernel, observer)
			var public_row: Dictionary = other_view.players.filter(func(row: Dictionary): return row.seat_id == seat)[0]
			ctx.eq(public_row.identity_id, "", "hidden identities stay hidden from other seats")
			ctx.check(session.state.victory == null, "level three does not end the match")
			_snapshot(session)
			session.close()
		ctx.end_test()

	for mode in [&"team_2v2", &"contract_2v2"]:
		ctx.begin_test("level three keeps both teams in " + String(mode))
		for seat in [1, 3]:
			var session := _match(seat, mode)
			var player: RefCounted = session.store.player(seat)
			var identity: StringName = player.identity_id
			var camp: StringName = player.camp_id
			session.kernel.fengjiuge.advance(session.kernel, seat, 3)
			_expect_role(session, seat, identity, camp, seat)
			ctx.check(session.state.victory == null, "level three does not end the match")
			_snapshot(session)
			session.close()
		ctx.end_test()

	for mode in [&"landlord_3", &"landlord_contract_3"]:
		ctx.begin_test("level three keeps both landlord roles in " + String(mode))
		for seat in [1, 2]:
			var session := _match(seat, mode)
			var player: RefCounted = session.store.player(seat)
			var identity: StringName = player.identity_id
			var camp: StringName = player.camp_id
			var owns_before: bool = session.kernel.landlord.owns_skills(session.kernel, seat)
			session.kernel.fengjiuge.advance(session.kernel, seat, 3)
			_expect_role(session, seat, identity, camp, seat)
			ctx.eq(session.kernel.landlord.owns_skills(session.kernel, seat), owns_before, "landlord skills are unchanged")
			ctx.check(session.state.victory == null, "level three does not end the match")
			_snapshot(session)
			session.close()
		ctx.end_test()


func _expect_role(session: RefCounted, seat: int, identity: StringName, camp: StringName, teammate: int, shared_camp: bool = true) -> void:
	var player: RefCounted = session.store.player(seat)
	ctx.eq([player.identity_id, player.camp_id, player.faction_id], [identity, camp, &"mingyun"], "identity, camp and faction agree")
	ctx.check(not player.hero_runtime.skills.has("hudao"), "Hudao lost")
	ctx.eq(session.kernel.fengjiuge.health_floor(session.kernel, seat), 0, "Mingjia lost")
	var projected := Observe.build(session.kernel, seat)
	var row: Dictionary = projected.players.filter(func(entry: Dictionary): return entry.seat_id == seat)[0]
	ctx.eq([row.identity_id, row.camp_id], [String(identity), String(camp)], "player sees the current identity and camp")
	ctx.eq(session.kernel.rules_query().same_camp(seat, teammate), shared_camp, "skills use the current camp")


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
		snapshot.rule.players[str(seat)].camp_id = scenario[4]
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "restore old identity " + str(restored.get("error", "")))
		if restored.ok:
			_expect_role(restored.session, seat, scenario[3], scenario[4], scenario[5])
			restored.session.close()
		session.close()
	ctx.end_test()


func _draft_entry() -> void:
	ctx.begin_test("farmers can select Fengjiuge; landlords get another hero")
	var model := DraftF.new()
	model.dev_heroes_enabled = false
	model.slot = "res://.local/FengjiugeTest/draft.json"
	ctx.check(model.prepare(67, 3, "normal", 1), "prepare human landlord")
	ctx.check(not model.choose_hero("fengjiuge"), "landlord cannot select Fengjiuge")
	ctx.check(model.prepare(67, 3, "normal", 2), "prepare human farmer")
	var started := model.choose_hero("fengjiuge") and model.confirm_hero()
	ctx.check(started, "farmer can select Fengjiuge and start")
	if started:
		ctx.eq(model.runner.session.store.player(2).hero_id, &"fengjiuge", "manual selection enters actual match")
		ctx.check(model.runner.session.store.player(1).hero_id != &"fengjiuge", "landlord bot is assigned another hero")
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
