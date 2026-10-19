extends SceneTree
const Session = preload("res://src/rules/state/game_session.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Catalog = preload("res://src/data/hero_catalog.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Cards = preload("res://src/data/card_enums.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
var ctx := Context.new()
var output := "res://.local/FairyHero"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("first_original_hero")
	_catalog()
	var session := _session()
	if session.started:
		ctx.begin_test("initial resources and first round boundaries")
		ctx.eq(session.store.player(1).max_health, 4, "3 health plus identity lord bonus")
		ctx.eq(session.store.player(1).hero_runtime.energy, 3, "initial fairy energy")
		ctx.eq(session.kernel.hand_card_ids_of_definition(1, &"jinghun_xianqi").size(), 0, "no automatic opening qi")
		ctx.eq(session.kernel.fairy.cards_of(session.kernel, Zones.out_of_game(&"fairy_supply"), &"jinghun_xianqi").size(), 5, "five total qi")
		_wait_for(session, "fairy_liuli_gain")
		_answer(session, {"option": "获得净魂仙气"})
		_wait_for(session, "fairy_zunya")
		ctx.eq(session.kernel.hand_card_ids_of_definition(1, &"jinghun_xianqi").size(), 1, "one optional opening draw before round begins")
		_answer(session, {"option": "pass"})
		_wait_for(session, "fairy_qi_offer")
		_answer(session, {"option": "pass"})
		_wait_for(session, "fairy_fanghua")
		ctx.eq(session.state.story_runtime.round, 1, "first round entered once")
		ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "skill"), "other skills prevented")
		ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 1, "skill"), "own skill unaffected per corrected rule")
		ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 1, "card"), "aura preserves own card effects")
		_snapshot(session)
		ctx.end_test()
		session.close()
	_fanghua()
	_round_supply_and_single_qi()
	_xianling()
	_qi_and_treasure()
	_protection()
	_zunya_own_skills()
	_protected_installation()
	_bonus_and_guards()
	_countered_virtual()
	_legacy_save()
	_games()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("第一位原创武将规则验证", "芳菲仙子 初版", "run_fairy_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _catalog() -> void:
	ctx.begin_test("world chapter taxonomy and invalid references")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "formal catalog loads")
	ctx.eq(catalog.heroes("qunfang", "qunfang_fairies").size(), 1, "chapter membership")
	ctx.eq(catalog.heroes("", "", "仙灵").size(), 1, "skill search")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
	data.heroes[0].world_id = "missing"
	ctx.check(not catalog.load_data(data), "cross-world reference rejected")
	ctx.eq(catalog.heroes().size(), 0, "invalid load exposes no partial records")
	ctx.end_test()

func _session() -> RefCounted:
	var session := Session.new()
	var okay := session.create_default_test_f2_session(20261012, 5, &"classic_identity_5", {"identity_of_seat": {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"}, "deal_starting_hands": false, "original_heroes": [{"seat_id": 1, "hero_id": "fangfei_xianzi"}]})
	ctx.check(okay, "formal hero session bootstraps: " + session.setup_error)
	return session

func _answer(session: RefCounted, payload: Dictionary) -> void:
	var request: RefCounted = session.state.pending_request
	if request == null:
		ctx.check(false, "missing request for answer")
		return
	var observation := Observe.build(session.kernel, request.seat_id)
	ctx.check(session.submit_decision(request.seat_id, Codec.encode(observation.pending_request, payload)).accepted, "accept " + str(payload))

func _wait_for(session: RefCounted, reason: String) -> bool:
	for _i in range(200):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR":
			ctx.check(false, "advance error: " + result.message)
			return false
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.context.get("reason", "") == reason: return true
		if request.can_pass:
			_answer(session, {"action_kind": "pass"} if request.kind == Enums.ChoiceKind.CHOOSE_ACTION else {"pass": true} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
		elif not request.options.is_empty(): _answer(session, {"option": request.options[-1]})
		elif not request.card_candidates.is_empty(): _answer(session, {"card_ids": request.card_candidates.slice(0, maxi(1, request.min_count))})
	ctx.check(false, "request reached: " + reason)
	return false

func _isolated(operation: String, target: int = 1, extra: Dictionary = {}) -> RefCounted:
	var session := _session()
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5]}
	# Explicit isolated fixture: unlike a fresh match, these cases need a held Qi.
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 1, [10001], &"fairy_test_fixture"), "fixture qi")
	session.kernel.fairy.push(session.kernel, operation, 1, [target], extra)
	return session

func _drain(session: RefCounted) -> void:
	for _i in range(500):
		if session.state.frames.is_empty(): return
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, "isolated settle: " + result.message); return
		var request: RefCounted = session.state.pending_request
		if request != null:
			if request.can_pass: _answer(session, {"pass": true} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
			elif not request.card_candidates.is_empty(): _answer(session, {"card_ids": request.card_candidates.slice(0, maxi(1, request.min_count))})
			else: _answer(session, {"option": request.options[-1]})
	ctx.check(false, "isolated settle bounded")

func _snapshot(session: RefCounted) -> void:
	var snapshot := Full.export_session(session)
	var restored := Full.restore(snapshot)
	ctx.check(restored.ok, "snapshot restores: " + str(restored.get("error", "")))
	if restored.ok:
		ctx.eq(Full.summaries(restored.session), Full.summaries(session), "restored state and runtime graph identical")
		restored.session.close()

func _fanghua() -> void:
	for suits in [[0, 0, 0, 0, 0], [0, 1, 0, 1, 0], [0, 1, 2, 0, 1], [0, 1, 2, 3, 0]]:
		ctx.begin_test("fanghua suits " + str(suits))
		var session := _isolated("fanghua")
		var deck: RefCounted = session.store.zone(Zones.MAIN_DECK)
		var chosen: Array = []
		for suit in suits:
			for id in deck.card_ids:
				if session.store.card(id).suit == suit and not chosen.has(id): chosen.append(id); break
		var tail: Array = deck.card_ids.filter(func(id: int): return not chosen.has(id))
		deck.card_ids.assign(chosen + tail)
		session.store.player(1).health = 2
		_wait_for(session, "fairy_fanghua")
		_answer(session, {"option": "发动芳华"})
		_wait_for(session, "fairy_fanghua_reveal")
		var reveal := Observe.build(session.kernel, 1)
		ctx.eq(reveal.pending_request.context.private_faces.size(), 5, "every branch retains all five private faces")
		ctx.check(not Observe.build(session.kernel, 2).pending_request.has("context"), "reveal private for other players")
		ctx.eq(session.kernel.hand_count(1), 1, "no gain before player confirms reveal")
		var paused := Full.summaries(session)
		for _i in range(3): session.advance()
		ctx.eq(Full.summaries(session), paused, "reveal remains indefinitely pending confirmation")
		_snapshot(session)
		_answer(session, {"option": "确定"})
		if suits.has(1) and not suits.has(2):
			_wait_for(session, "fairy_fanghua_pick")
			var private_view := Observe.build(session.kernel, 1)
			ctx.eq(private_view.pending_request.context.private_faces.size(), 5, "owner sees five cards")
			ctx.check(not Observe.build(session.kernel, 2).pending_request.has("context"), "opponent sees no peek faces")
			_snapshot(session)
		_drain(session)
		var expected := 10 if not suits.has(1) or suits.has(3) else 4 if not suits.has(2) else 5
		ctx.eq(session.kernel.hand_count(1), expected + 1, "gain branch plus starting qi")
		ctx.eq(session.store.player(1).hero_runtime.energy, 4 if suits.has(2) else 3, "energy recovery branch")
		ctx.eq(session.store.player(1).hero_runtime.xianling_level, 2 if suits.has(3) else 1, "upgrade branch")
		ctx.eq(session.store.player(1).health, 3 if suits.has(2) else 2, "health recovery branch")
		session.close()
		ctx.end_test()

func _round_supply_and_single_qi() -> void:
	ctx.begin_test("slipper draws once per later round until supply exhausted")
	var session := _session()
	_wait_for(session, "fairy_liuli_gain")
	_answer(session, {"option": "pass"})
	ctx.eq(session.kernel.hand_count(1), 0, "declining opening grants no qi")
	session.state.frames.clear()
	session.state.pending_request = null
	for number in range(2, 7):
		session.state.story_runtime = {"round": number - 1, "remaining": []}
		session.kernel.fairy.before_turn(session.kernel, 1)
		_wait_for(session, "fairy_liuli_gain")
		_snapshot(session)
		_answer(session, {"option": "获得净魂仙气"})
		_drain(session)
		ctx.eq(session.kernel.hand_count(1), number - 1, "one supply gain per round")
	ctx.eq(session.kernel.fairy.cards_of(session.kernel, Zones.out_of_game(&"fairy_supply"), &"jinghun_xianqi").size(), 0, "all five finite supply cards gained")
	session.state.story_runtime = {"round": 6, "remaining": []}
	session.kernel.fairy.before_turn(session.kernel, 1)
	session.advance()
	ctx.check(session.state.pending_request == null or session.state.pending_request.context.get("reason", "") != "fairy_liuli_gain", "exhausted supply never asks")
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 5, "supply exhaustion cannot create a sixth card")
	session.kernel.fairy.push(session.kernel, "qi_offer", 1, [2])
	_wait_for(session, "fairy_qi_offer")
	_answer(session, {"option": "使用净魂仙气"})
	_wait_for(session, "fairy_qi_region")
	_snapshot(session)
	_drain(session)
	ctx.eq(session.kernel.hand_card_ids_of_definition(1, &"jinghun_xianqi").size(), 4, "same timing uses exactly one despite holding five")
	var qi_count := 0
	for event in session.journal.events:
		if event.get("type", "") == "CARD_USED" and event.get("definition_id", "") == "jinghun_xianqi": qi_count += 1
	ctx.eq(qi_count, 1, "no duplicate qi offer after use")
	session.close()
	ctx.end_test()

func _xianling() -> void:
	for cost in [1, 2, 3]:
		ctx.begin_test("xianling virtual card cost " + str(cost))
		var session := _isolated("xianling", 1, {"cost": cost})
		session.store.player(1).hero_runtime.xianling_level = 2
		for player in session.state.players.values(): player.health = 2
		_drain(session)
		ctx.eq(session.store.player(1).hero_runtime.energy, 3 - cost, "correct energy payment")
		if cost == 1: ctx.eq(session.kernel.hand_count(1), 3, "draw two virtual card")
		elif cost == 2:
			for player in session.state.players.values():
				ctx.eq(player.health, 3, "heal each target")
			ctx.eq(session.store.player(1).hero_runtime.bonus.size(), 5, "caster receives all actual restoration bonuses")
		else:
			ctx.eq(session.store.player(1).hero_runtime.bonus.size(), 5, "caster receives all actual harvest gain bonuses")
		if cost > 1:
			for seat in range(2, 6): ctx.check(session.store.player(seat).hero_runtime.get("bonus", []).is_empty(), "recipient does not receive caster's reward")
			var hand_before: int = session.kernel.hand_count(1)
			session.kernel.fairy.push(session.kernel, "bonus", 1, [1])
			_drain(session)
			ctx.eq(session.kernel.hand_count(1), hand_before + 5, "caster draws total bonus at finish")
			ctx.eq(session.store.player(1).hero_runtime.bonus, [], "bonus settles once")
		_snapshot(session)
		session.close()
		ctx.end_test()

func _qi_and_treasure() -> void:
	ctx.begin_test("qi all zones and negative states with no nullify")
	var session := _isolated("qi", 2, {"card_id": 10001})
	Fixture.give(session, 2, [Fixture.C_SHA_BLACK])
	Fixture.place_equipment(session, 2, Fixture.C_EQ_BAGUA)
	Fixture.place_treasure(session, 2, 9001)
	Fixture.place_judgment(session, 2, Fixture.C_LEBUSISHU, 1)
	session.kernel.set_chained(2, true)
	session.kernel.set_flipped(2, true)
	for zone in ["手牌区", "装备区", "宝物区", "判定区"]:
		_wait_for(session, "fairy_qi_region")
		_snapshot(session)
		_answer(session, {"option": "清空" + zone})
	_wait_for(session, "fairy_qi_states")
	_answer(session, {"option": "消除横置与翻面"})
	_drain(session)
	for zone in session.store.player(2).character_zone_ids(): ctx.eq(session.zones.cards_in(zone), [], "all regions cleared")
	ctx.check(not session.store.player(2).has_flag(Enums.StateFlag.CHAINED) and not session.store.player(2).has_flag(Enums.StateFlag.FLIPPED), "negative states cleared")
	ctx.eq(session.store.card(10001).current_zone_id, Zones.DISCARD_PILE, "qi discarded after use")
	ctx.end_test()
	ctx.begin_test("white jade slipper payment and exhausted discard")
	var move: RefCounted = session.kernel.send_to_discard([10006], &"test_loss")
	ctx.check(move.ok and move.moved_card_ids.is_empty(), "loss prevented with available qi")
	ctx.eq(session.store.card(10001).current_zone_id, Zones.out_of_game(&"fairy_removed"), "qi removed from game")
	ctx.eq(session.store.card(10006).current_zone_id, Zones.treasure(1), "treasure remains")
	move = session.kernel.send_to_discard([10006], &"test_loss")
	ctx.check(move.ok and move.moved_card_ids.has(10006), "loss allowed when no qi in discard")
	ctx.end_test()
	session.close()

func _protection() -> void:
	ctx.begin_test("protection before real slash response and expiry")
	var session := _isolated("bonus")
	session.state.frames.clear()
	session.state.story_runtime.round = 1
	Fixture.give(session, 2, [Fixture.C_SHA_BLACK])
	var before: int = session.store.player(1).health
	session.kernel.new_slash_frame(2, [1], Fixture.C_SHA_BLACK)
	_drain(session)
	ctx.eq(session.store.player(1).health, before, "immune slash cannot damage")
	ctx.eq(session.state.request_seq, 0, "immune slash produces no dodge request")
	session.state.story_runtime.round = 2
	ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 2), "aura expires after first round")
	session.store.player(1).hero_runtime.zunya_used = false
	session.kernel.fairy.push(session.kernel, "zunya", 1, [1])
	_wait_for(session, "fairy_zunya")
	_answer(session, {"option": "发动尊雅"})
	_drain(session)
	ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 1, "skill"), "zunya must preserve own skills")
	ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "skill"), "zunya still prevents other characters' skills")
	ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 1, "card"), "zunya preserves own card effects")
	session.state.story_runtime.round = 3
	ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 2), "zunya expires next round")
	ctx.check(session.store.player(1).hero_runtime.zunya_used, "limited usage persists")
	session.close()
	ctx.end_test()

func _activate_zunya(session: RefCounted) -> void:
	session.kernel.fairy.push(session.kernel, "zunya", 1, [1])
	_wait_for(session, "fairy_zunya")
	_answer(session, {"option": "发动尊雅"})
	_drain(session)
	ctx.check(session.store.player(1).hero_runtime.zunya_used, "zunya actually activated")
	ctx.eq(session.store.player(1).hero_runtime.zunya_round, 2, "protection lasts this round")

func _zunya_own_skills() -> void:
	for suit_count in range(1, 5):
		ctx.begin_test("zunya preserves fanghua branch " + str(suit_count))
		var session := _isolated("bonus")
		session.state.frames.clear()
		_activate_zunya(session)
		var deck: RefCounted = session.store.zone(Zones.MAIN_DECK)
		var top: Array = []
		for index in range(5):
			for id in deck.card_ids:
				if session.store.card(id).suit == index % suit_count and not top.has(id): top.append(id); break
		deck.card_ids.assign(top + Array(deck.card_ids).filter(func(id: int): return not top.has(id)))
		session.store.player(1).health = 2
		session.kernel.fairy.push(session.kernel, "fanghua", 1, [1])
		ctx.check(_wait_for(session, "fairy_fanghua"), "own fanghua still offered under zunya")
		_answer(session, {"option": "发动芳华"})
		ctx.check(_wait_for(session, "fairy_fanghua_reveal"), "own reveal remains reachable")
		_snapshot(session)
		_answer(session, {"option": "确定"})
		_drain(session)
		ctx.eq(session.kernel.hand_count(1), [0, 11, 5, 6, 11][suit_count], "own skill gains cards normally")
		ctx.eq(session.store.player(1).health, 3 if suit_count >= 3 else 2, "own skill healing survives protection")
		ctx.eq(session.store.player(1).hero_runtime.energy, 4 if suit_count >= 3 else 3, "own energy recovery survives protection")
		ctx.eq(session.store.player(1).hero_runtime.xianling_level, 2 if suit_count == 4 else 1, "own skill upgrade survives protection")
		ctx.eq(Fixture.actions(session, "fairy_effect_prevented").size(), 0, "own fanghua never prevented")
		_snapshot(session)
		session.close()
		ctx.end_test()
	ctx.begin_test("zunya preserves lianbu acquisition")
	var session := _isolated("bonus")
	session.state.frames.clear()
	_activate_zunya(session)
	var before: int = session.kernel.hand_count(1)
	session.kernel.fairy.push(session.kernel, "lianbu", 1, [1])
	ctx.check(_wait_for(session, "fairy_lianbu"), "own lotus skill offers acquisition")
	_snapshot(session)
	_answer(session, {"option": "获得无懈可击"})
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), before + 1, "lotus skill gains a card under protection")
	session.close()
	ctx.end_test()
	for cost in [1, 2, 3]:
		ctx.begin_test("zunya preserves xianling cost and own finish bonus " + str(cost))
		session = _isolated("bonus")
		session.state.frames.clear()
		_activate_zunya(session)
		session.store.player(1).hero_runtime.xianling_level = 2
		for player in session.state.players.values(): player.health = 2
		session.kernel.fairy.push(session.kernel, "xianling", 1, [1], {"cost": cost})
		_drain(session)
		ctx.eq(session.store.player(1).hero_runtime.energy, 3 - cost, "own skill executes and pays cost")
		var hand := 3 if cost == 1 else 2 if cost == 3 else 1
		ctx.eq(session.kernel.hand_count(1), hand, "own virtual card gain resolves")
		ctx.eq(session.store.player(1).health, 3 if cost == 2 else 2, "own virtual healing resolves")
		var rewards := 5 if cost > 1 else 0
		ctx.eq(session.store.player(1).hero_runtime.bonus.size(), rewards, "reward counts actual effects including self")
		var prevention: Array = Fixture.actions(session, "fairy_effect_prevented")
		ctx.eq(prevention.size(), 0, "own skill and own virtual card are never prevented")
		session.kernel.fairy.push(session.kernel, "bonus", 1, [1])
		_drain(session)
		ctx.eq(session.kernel.hand_count(1), hand + rewards, "own finish reward survives protection")
		session.kernel.fairy.push(session.kernel, "bonus", 1, [1])
		_drain(session)
		ctx.eq(session.kernel.hand_count(1), hand + rewards, "reward claimed only once")
		_snapshot(session)
		session.close()
		ctx.end_test()

func _protected_installation() -> void:
	for protection in ["qinggui_guanghuan", "zunya"]:
		ctx.begin_test("equipment and treasure installation through " + protection)
		var session := _isolated("bonus")
		session.state.frames.clear()
		session.state.story_runtime.round = 1 if protection == "qinggui_guanghuan" else 2
		if protection == "zunya":
			session.store.player(1).hero_runtime.zunya_used = true
			session.store.player(1).hero_runtime.zunya_round = 2
		ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 1, "card"), "protection preserves own card effects")
		ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "card"), "other character card effects remain protected")
		session.state.turn.begin_turn(1, 1)
		session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
		var ids: Array = []
		for entry in Fixture.EQUIPMENT_CASES: ids.append(int(entry.instance_id))
		ids.append(10007)
		ctx.check(Fixture.give(session, 1, ids), "equipment and treasure in hand before action request")
		var play: RefCounted = load("res://src/rules/turns/play_frame.gd").new()
		play.local["seat_id"] = 1
		session.kernel.push_frame(play)
		session.advance()
		var occupants := {}
		for entry in Fixture.EQUIPMENT_CASES:
			var id := int(entry.instance_id)
			var slot := int(entry.slot)
			ctx.check(Fixture.use_card(session, 1, id, [1]).accepted, "use " + str(entry.definition_id))
			var result: RefCounted = session.advance()
			ctx.check(result.status != &"ERROR", "installation settles without error")
			ctx.eq(session.store.card(id).current_zone_id, Zones.equipment(1), "used equipment installed through protection")
			if occupants.has(slot):
				ctx.eq(session.store.card(int(occupants[slot])).current_zone_id, Zones.DISCARD_PILE, "only replaced equipment discarded")
			occupants[slot] = id
			if slot == Cards.EquipSlot.WEAPON:
				ctx.eq(String(session.kernel.rules_query().weapon_definition_id(1)), str(entry.definition_id), "installed weapon queried correctly")
				ctx.eq(Fixture.attack_range_of(session, 1), int(entry.range), "installed weapon range active")
		ctx.check(Fixture.use_card(session, 1, 10007, [1]).accepted, "use treasure from hand")
		session.advance()
		ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(1), "treasure installation also has no independent card effect")
		ctx.eq(session.store.card(10006).current_zone_id, Zones.treasure(1), "starting slipper retained")
		ctx.eq(Fixture.actions(session, "fairy_effect_prevented").size(), 0, "installation never generates a prevented card effect")
		_snapshot(session)
		session.close()
		ctx.end_test()

func _bonus_and_guards() -> void:
	ctx.begin_test("first-round own fanghua and own virtual card remain active")
	var session := _isolated("xianling", 1, {"cost": 1})
	session.state.story_runtime.round = 1
	var before: int = session.kernel.hand_count(1)
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), before + 2, "aura preserves virtual draw-two's card effect")
	ctx.eq(session.store.player(1).hero_runtime.energy, 2, "own skill can spend energy and declare virtual card")
	session.kernel.fairy.push(session.kernel, "fanghua", 1, [1])
	ctx.check(_wait_for(session, "fairy_fanghua"), "own preparation skill is offered in first round")
	_answer(session, {"option": "发动芳华"})
	_drain(session)
	ctx.check(session.kernel.hand_count(1) > before, "own skill actually gains cards through aura")
	ctx.end_test()
	ctx.begin_test("deferred bonus is once only; forged energy snapshot rejected")
	session.state.story_runtime.round = 2
	session.kernel.fairy.note_bonus(session.kernel, 2, 1, 2)
	session.kernel.fairy.note_bonus(session.kernel, 3, 1, 1)
	var before_bonus: int = session.kernel.hand_count(1)
	session.kernel.fairy.push(session.kernel, "bonus", 1, [1])
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), before_bonus + 3, "caster accumulates actual healing and card gains")
	session.kernel.fairy.push(session.kernel, "bonus", 1, [1])
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), before_bonus + 3, "same bonus never draws twice")
	var snapshot := Full.export_session(session)
	snapshot.rule.players["1"].hero_runtime.energy = 99
	ctx.check(not Full.restore(snapshot).ok, "invalid energy rejected on load")
	session.close()
	ctx.end_test()
	ctx.begin_test("white jade slipper actual judgment insertion offers optional discard recovery")
	session = _isolated("bonus")
	session.state.frames.clear()
	var qi: RefCounted = session.store.card(10001)
	session.kernel.send_to_discard([qi.instance_id], &"test_qi_discard")
	ctx.check(Fixture.place_judgment(session, 1, Fixture.C_LEBUSISHU, 2).ok, "insert actual delayed card")
	_wait_for(session, "fairy_liuli_gain")
	_answer(session, {"option": "获得净魂仙气"})
	_drain(session)
	ctx.eq(session.store.card(10001).current_zone_id, Zones.hand(1), "judgment trigger retrieves discarded qi")
	session.close()
	ctx.end_test()

func _legacy_save() -> void:
	ctx.begin_test("legacy vanilla snapshots remain compatible")
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(1234), "vanilla game")
	session.advance()
	var snapshot := Full.export_session(session)
	for path in Full.CONTENT_FILES:
		if not Full.LEGACY_CONTENT_FILES.has(path): snapshot.content_fingerprint.erase(path)
	snapshot.rule.erase("story_runtime")
	for row in snapshot.rule.players.values(): row.erase("hero_runtime")
	var result := Full.restore(snapshot)
	ctx.check(result.ok, "explicit prior-content snapshot migrates")
	if result.ok: result.session.close()
	session.close()
	ctx.end_test()

func _countered_virtual() -> void:
	ctx.begin_test("virtual trick is counterable and resumes identically from pending save")
	var session := _isolated("xianling", 1, {"cost": 1})
	Fixture.give(session, 2, [Fixture.C_WUXIE_A])
	for _i in range(10):
		_wait_for(session, "nullify_window")
		if int(session.state.pending_request.seat_id) == 2: break
		_answer(session, {"pass": true})
	ctx.eq(Observe.build(session.kernel, 2).nullify_window.trick_face.definition_id, "wuzhongshengyou", "virtual trick named in response window")
	var restored := Full.restore(Full.export_session(session))
	ctx.check(restored.ok, "pending virtual nullify save restores")
	_answer(session, {"card_ids": [Fixture.C_WUXIE_A]})
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 1, "effective counter skips virtual draw-two")
	ctx.eq(session.store.card(Fixture.C_WUXIE_A).current_zone_id, Zones.DISCARD_PILE, "nullify pays physical card")
	if restored.ok:
		_answer(restored.session, {"card_ids": [Fixture.C_WUXIE_A]})
		_drain(restored.session)
		ctx.eq(Full.summaries(restored.session), Full.summaries(session), "restored reply produces same final state events and inputs")
		restored.session.close()
	session.close()
	ctx.end_test()

func _games() -> void:
	for seats in [5, 8]:
		ctx.begin_test("actual full match with original hero %d seats" % seats)
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(20261012 + seats, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 1, "hero_id": "fangfei_xianzi"}]}), "normal opening deal with original hero")
		var controllers := {}
		for seat in range(1, seats + 1):
			var controller := AI.new()
			controller.configure("normal")
			controllers[seat] = controller
		var completed := false
		var choices := 0
		for _i in range(5000):
			var advance: RefCounted = session.advance()
			if advance.status == &"FINISHED": completed = true; break
			if advance.status == &"ERROR" or advance.status == &"SPEC_GAP": ctx.check(false, "full match advances: " + advance.message); break
			var request: RefCounted = session.state.pending_request
			if request == null: continue
			var observation := Observe.build(session.kernel, request.seat_id)
			var choice: Dictionary = controllers[request.seat_id].choose(observation, observation.pending_request)
			if not choice.get("ok", false): ctx.check(false, "AI handles formal skill request"); break
			var result: RefCounted = session.submit_decision(request.seat_id, Codec.encode(observation.pending_request, choice.payload))
			if not result.accepted: ctx.check(false, "full match choice accepted: " + result.message); break
			choices += 1
			if choices in [20, 100]: _snapshot(session)
		ctx.check(completed, "complete original hero match within decision budget")
		print("FAIRY_FULL_MATCH seats=", seats, " choices=", choices, " turns=", session.state.turn.turn_number, " finished=", completed)
		session.close()
		ctx.end_test()
