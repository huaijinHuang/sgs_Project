extends SceneTree
const Session = preload("res://src/rules/state/game_session.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Catalog = preload("res://src/data/hero_catalog.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const Projector = preload("res://src/rules/observation/event_projector.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Slash = preload("res://src/rules/settlement/slash_frame.gd")
const Trick = preload("res://src/rules/settlement/trick_frame.gd")
const Turn = preload("res://src/rules/turns/turn_frame.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
var ctx := Context.new()
var output := "res://.local/Longgong"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("longgong")
	_catalog_and_distances()
	_hp_loss_damage()
	_armor()
	_sanqi()
	_sanqi_consistency()
	_match_rounds()
	_rescue()
	_sangong()
	_sangong_other_responses()
	_exhaustion_and_disabled_rescue()
	_longzu()
	_longzu_wine_rescue()
	_thirteen()
	_marker_saves()
	_turn_end()
	_games()
	_dead_turn()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("龙公规则验证", "2/2 · 蛊杀 · 亚仙尊篇、宿命大战篇", "run_longgong_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _session(lord: bool = true) -> RefCounted:
	var session := Session.new()
	var seat := 1 if lord else 2
	ctx.check(session.create_default_test_f2_session(20261013, 5, &"classic_identity_5", {"identity_of_seat": {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"}, "deal_starting_hands": false, "original_heroes": [{"seat_id": seat, "hero_id": "longgong"}]}), "session: " + session.setup_error)
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5]}
	return session

func _answer(session: RefCounted, payload: Dictionary) -> void:
	var request: RefCounted = session.state.pending_request
	if request == null: ctx.check(false, "missing answer request"); return
	var view := Observe.build(session.kernel, request.seat_id)
	var result: RefCounted = session.submit_decision(request.seat_id, Codec.encode(view.pending_request, payload))
	ctx.check(result.accepted, "accept " + str(payload) + ": " + result.message)

func _auto_answer(session: RefCounted) -> void:
	var request: RefCounted = session.state.pending_request
	if request == null: return
	if request.kind == Enums.ChoiceKind.CHOOSE_ACTION: _answer(session, {"action_kind": "pass"})
	elif request.kind == Enums.ChoiceKind.CHOOSE_CARDS: _answer(session, {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)})
	elif request.kind == Enums.ChoiceKind.CHOOSE_TARGETS: _answer(session, {"targets": request.target_candidates.slice(0, request.min_targets)})
	else: _answer(session, {"option": "pass" if request.can_pass else request.options[0]})

func _until(session: RefCounted, reason: String) -> bool:
	for _i in range(800):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.advance()
		if result.status == &"ERROR": ctx.check(false, "advance: " + result.message); return false
		if result.status == &"FINISHED": break
		var request: RefCounted = session.state.pending_request
		if request != null and request.context.get("reason", "") == reason: return true
		_auto_answer(session)
	ctx.check(false, "reach " + reason)
	return false

func _drain(session: RefCounted) -> void:
	for _i in range(1000):
		if session.state.frames.is_empty(): return
		if session.state.pending_request != null: _auto_answer(session); continue
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, "drain: " + result.message); return
	ctx.check(false, "bounded drain")

func _snapshot(session: RefCounted) -> void:
	var restored := Full.restore(Full.export_session(session))
	ctx.check(restored.ok, "restore: " + str(restored.get("error", "")))
	if restored.ok:
		ctx.eq(Full.summaries(restored.session), Full.summaries(session), "same snapshot")
		restored.session.close()

func _give(session: RefCounted, seat: int, definition: StringName, suit: int = -1) -> int:
	for id in session.zones.cards_in(Zones.MAIN_DECK):
		var card: RefCounted = session.store.card(int(id))
		if card.definition_id == definition and (suit < 0 or int(card.suit) == suit):
			ctx.check(session.kernel.fairy.move_to_hand(session.kernel, seat, [id], &"longgong_fixture"), "give card")
			return int(id)
	ctx.check(false, "fixture missing " + str(definition))
	return -1

func _top(session: RefCounted, suits: Array) -> void:
	var deck: RefCounted = session.store.zone(Zones.MAIN_DECK)
	var chosen: Array = []
	for suit in suits:
		for id in deck.card_ids:
			if int(session.store.card(id).suit) == int(suit) and not chosen.has(id): chosen.append(id); break
	deck.card_ids.assign(chosen + deck.card_ids.filter(func(id: int): return not chosen.has(id)))

func _catalog_and_distances() -> void:
	ctx.begin_test("separate chapters, lord hand limit, directed qi wall and slash targets")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "catalog")
	ctx.eq(catalog.chapters("gusha").size(), 9, "nine independent chapters including Fangyuan and demon venerables")
	for chapter in ["gusha_pseudo_venerables", "gusha_fate_war"]: ctx.check(catalog.heroes("gusha", chapter).any(func(hero: Dictionary): return hero.hero_id == "longgong"), "membership " + chapter)
	var session := _session()
	ctx.eq(session.store.player(1).max_health, 3, "base2 plus mode lord bonus1")
	session.store.player(2).faction_id = &"tianting"
	ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 1), 5, "x excludes self")
	ctx.eq(session.kernel.rules_query().distance_between(3, 2), 2, "incoming same-faction qi wall")
	ctx.eq(session.kernel.rules_query().distance_between(2, 3), 1, "outgoing distance unchanged")
	ctx.eq(session.kernel.rules_query().distance_between(2, 1), 2, "incoming lord wall")
	var mount := _give(session, 2, &"dilu")
	if mount > 0: ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(2), Zones.equipment(2), [mount], &"fixture_equip")).ok, "equip defense mount")
	ctx.eq(session.kernel.rules_query().distance_between(3, 2), 3, "mount and qi wall stack")
	session.state.turn.turn_seat_id = 1
	session.state.turn.phase = Enums.Phase.PLAY
	var slash := _give(session, 1, &"sha")
	ctx.eq(session.kernel.action_validator().validate_use(1, slash, [3]), "", "longya permits distant slash")
	session.close()
	var nonlord := _session(false)
	ctx.eq(nonlord.kernel.longgong.hand_limit(nonlord.kernel, 2), 2, "lord skill inactive outside lord seat")
	nonlord.close()
	ctx.end_test()

func _hp_loss_damage() -> void:
	ctx.begin_test("HP loss per point versus damage per event and outgoing boost")
	var session := _session()
	session.store.player(1).health = 8
	var zones_before: Dictionary = Full.export_session(session).rule.zones
	var rng_before: Dictionary = session.rng.snapshot()
	session.kernel.longgong.push(session.kernel, "lose_hp", 1, [1], {"amount": 2})
	_drain(session)
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 2, "two HP loss points give two shang")
	ctx.eq(Full.export_session(session).rule.zones, zones_before, "HP loss marks never take or move physical cards")
	ctx.eq(session.rng.snapshot(), rng_before, "mark gain never consumes RNG")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") == "DAMAGE_TIMING").size(), 0, "no damage timing or longjia for loss")
	session.kernel.start_damage(2, 1, 3, Cards.DamageAttribute.NORMAL, &"fixture", -1)
	_until(session, "longgong_longjia")
	_answer(session, {"option": "pass"})
	_drain(session)
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 3, "three damage in one event gives one shang")
	session.store.player(3).health = 10
	session.kernel.start_damage(1, 3, 1, Cards.DamageAttribute.NORMAL, &"fixture", -1)
	_drain(session)
	ctx.eq(session.store.player(3).health, 6, "one plus three shang damage")
	var public_view := Observe.build(session.kernel, 2)
	ctx.eq(public_view.players[0].hero_runtime.shang_count, 3, "mark value is public")
	var projected := Projector.project(session.kernel, session.journal.events, 2)
	for event in projected.events:
		if event.type == "ZONE_MOVE": ctx.check(event.payload.get("target_zone_id", "") != String(session.kernel.longgong.shang_zone(1)), "no physical shang movement")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _armor() -> void:
	for suit in [Cards.Suit.SPADE, Cards.Suit.HEART]:
		ctx.begin_test("longjia judgment " + str(suit))
		var session := _session()
		_top(session, [suit])
		session.kernel.start_damage(2, 1, 1, Cards.DamageAttribute.NORMAL, &"fixture", -1)
		_until(session, "longgong_longjia")
		_snapshot(session)
		_answer(session, {"option": "发动龙甲"})
		_drain(session)
		ctx.eq(session.store.player(1).health, 3 if suit == Cards.Suit.SPADE else 2, "black prevents; red takes damage")
		ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 0 if suit == Cards.Suit.SPADE else 1, "prevented damage gives no shang")
		session.close()
		ctx.end_test()
	ctx.begin_test("longya bypasses armor and does not bypass skill longjia")
	var session := _session()
	var armor := _give(session, 3, &"tengjia")
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(3), Zones.equipment(3), [armor], &"fixture_equip")).ok, "tengjia equip")
	var frame := Slash.new()
	frame.source_seat_id = 1
	frame.target_seat_ids = [3]
	frame.local = {"card_id": _give(session, 1, &"sha")}
	session.kernel.push_frame(frame)
	_drain(session)
	ctx.eq(session.store.player(3).health, 3, "ordinary slash passes tengjia")
	session.close()
	ctx.end_test()

func _sanqi() -> void:
	for suits in [[0, 0, 0], [0, 1, 0], [0, 1, 2]]:
		ctx.begin_test("sanqi suit branch " + str(suits))
		var session := _session()
		session.store.player(1).health = 1
		var held := _give(session, 2, &"sha", Cards.Suit.SPADE)
		_top(session, suits)
		session.kernel.longgong.push(session.kernel, "sanqi", 1)
		_until(session, "longgong_sanqi")
		_answer(session, {"option": "发动三气归来"})
		_until(session, "longgong_sanqi_result")
		_snapshot(session)
		ctx.eq(session.state.pending_request.context.suit_count, 1 if suits[1] == 0 else 2 if suits[2] == 0 else 3, "suit count")
		_answer(session, {"option": "确定"})
		if suits[2] == 2:
			_until(session, "longgong_sanqi_targets")
			ctx.check(not session.state.pending_request.target_candidates.has(1), "self excluded")
			ctx.check(not session.preview_decision("", {"targets": [1, 2, 3]}).ok, "self rejected")
			ctx.check(not session.preview_decision("", {"targets": [2, 2, 3]}).ok, "duplicates rejected")
			_answer(session, {"targets": [2, 3, 4]})
			_until(session, "longgong_sanqi_suit")
			_snapshot(session)
			_answer(session, {"option": "黑桃"})
		_drain(session)
		if suits[1] == 0:
			ctx.check(not session.kernel.longgong.sanqi_available(session.kernel, 1), "disabled this round including rescue")
			session.state.story_runtime.round = 3
			ctx.check(session.kernel.longgong.sanqi_available(session.kernel, 1), "next round recovers")
		elif suits[2] == 0:
			ctx.eq(session.store.player(1).health, 2, "heal1")
			ctx.eq(session.kernel.hand_count(1), 2, "draw2")
		else: ctx.check(session.zones.cards_in(Zones.hand(1)).has(held), "chosen suit hand acquired")
		session.close()
		ctx.end_test()
	ctx.begin_test("sanqi selects all remaining others when fewer than three")
	var session := _session()
	session.store.player(4).alive = false
	session.store.player(5).alive = false
	_top(session, [0, 1, 2])
	session.kernel.longgong.push(session.kernel, "sanqi", 1)
	_until(session, "longgong_sanqi")
	_answer(session, {"option": "发动三气归来"})
	_until(session, "longgong_sanqi_result")
	_answer(session, {"option": "确定"})
	_until(session, "longgong_sanqi_suit")
	ctx.eq(session.kernel.stack.top().local.chosen_targets, [2, 3], "all two others")
	_drain(session)
	session.close()
	ctx.end_test()

func _rescue() -> void:
	for has_peach in [false, true]:
		ctx.begin_test("sanqi rescue after own peach refusal " + str(has_peach))
		var session := _session()
		var ids: Array = [_give(session, 1, &"sha", 0), _give(session, 1, &"sha", 0)]
		var kept := _give(session, 1, &"shan", 1)
		if has_peach: _give(session, 1, &"tao")
		session.store.player(1).health = -2
		session.state.turn.turn_seat_id = 1
		session.kernel.start_dying_if_needed(1, -1)
		_until(session, "rescue_dying")
		ctx.eq(session.state.pending_request.seat_id, 1, "own peach prompt precedes skill")
		_answer(session, {"pass": true})
		_until(session, "longgong_sanqi_rescue")
		_snapshot(session)
		_answer(session, {"option": "黑桃"})
		_drain(session)
		ctx.eq(session.store.player(1).health, 1, "recovers to1 from negative HP")
		ctx.check(not session.store.player(1).dying, "leaves dying")
		for id in ids: ctx.check(session.zones.cards_in(Zones.DISCARD_PILE).has(id), "all matching suit discarded")
		ctx.check(session.zones.cards_in(Zones.hand(1)).has(kept), "other suit retained")
		session.close()
		ctx.end_test()

func _sangong() -> void:
	for delegate in [false, true]:
		ctx.begin_test("sangong delegate dodge " + str(delegate))
		var session := _session()
		session.store.player(2).faction_id = &"tianting"
		var dodge := _give(session, 2, &"shan")
		var own_dodge := _give(session, 1, &"shan")
		var frame := Slash.new()
		frame.source_seat_id = 3
		frame.target_seat_ids = [1]
		frame.local = {"card_id": _give(session, 3, &"sha")}
		session.kernel.push_frame(frame)
		_until(session, "longgong_sangong")
		_snapshot(session)
		_answer(session, {"option": "请%d号角色响应" % session.kernel.seat_number(2) if delegate else "自行响应"})
		if delegate:
			_until(session, "longgong_sangong_response")
			ctx.eq(session.state.pending_request.seat_id, 2, "helper owns private response")
			ctx.check(not Observe.build(session.kernel, 1).pending_request.has("card_candidates"), "lord cannot see helper hand")
			_snapshot(session)
			_answer(session, {"card_ids": [dodge]})
		else:
			_until(session, "slash_target_response")
			_snapshot(session)
			_answer(session, {"card_ids": [own_dodge]})
		_drain(session)
		ctx.eq(session.store.player(1).health, 3, "slash dodged")
		ctx.check(session.zones.cards_in(Zones.DISCARD_PILE).has(dodge if delegate else own_dodge), "response discarded")
		ctx.eq(session.kernel.hand_count(2), 0 if delegate else 1, "correct owner loses response card")
		session.close()
		ctx.end_test()

func _longzu() -> void:
	ctx.begin_test("longren jimie is direct dying, no damage/loss, peach prevented")
	var session := _session()
	session.store.player(2).faction_id = &"longren"
	session.store.player(3).faction_id = &"longren"
	var tao := _give(session, 2, &"tao")
	var jiu := _give(session, 2, &"jiu")
	session.kernel.longgong.push(session.kernel, "longzu", 1)
	_until(session, "longgong_longzu")
	_answer(session, {"option": "发动龙人寂灭"})
	_until(session, "rescue_dying")
	ctx.eq(session.store.player(2).health, 0, "direct dying")
	ctx.eq(session.store.player(3).health, 0, "all victims marked before first rescue")
	ctx.eq(session.kernel.action_validator().rescue_card_candidates(2, 2), [jiu], "peach prevented, wine kept")
	ctx.check(not session.kernel.action_validator().rescue_card_candidates(2, 2).has(tao), "peach excluded from rescue candidates")
	_snapshot(session)
	_drain(session)
	ctx.check(not session.store.player(2).alive and not session.store.player(3).alive, "both victims die")
	ctx.eq(session.kernel.longgong.play_actions(session.kernel, 1), [], "limited skill used")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") in ["HEALTH_LOST", "DAMAGE_APPLIED"]).size(), 0, "no loss/damage events")
	session.close()
	ctx.end_test()

func _longzu_wine_rescue() -> void:
	ctx.begin_test("longren jimie allows wine self rescue and ends peach block")
	var session := _session()
	session.store.player(2).faction_id = &"longren"
	var jiu := _give(session, 2, &"jiu")
	var tao := _give(session, 2, &"tao")
	session.kernel.longgong.push(session.kernel, "longzu", 1)
	_until(session, "longgong_longzu")
	_answer(session, {"option": "发动龙人寂灭"})
	var rescued := false
	for _i in range(400):
		if session.state.frames.is_empty(): break
		if session.state.pending_request != null:
			var request: RefCounted = session.state.pending_request
			var context: Dictionary = request.context
			if context.get("reason", "") == "rescue_dying" and int(context.get("rescuer_seat_id", -1)) == 2 \
					and request.card_candidates.has(jiu):
				ctx.check(not request.card_candidates.has(tao), "peach removed for jimie victim")
				_answer(session, {"card_ids": [jiu]})
				rescued = true
			else:
				_auto_answer(session)
			continue
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, "drain: " + result.message); break
	ctx.check(rescued, "wine offered to the dying victim")
	ctx.eq(session.store.player(2).health, 1, "wine restores 1 hp")
	ctx.check(session.store.player(2).alive, "victim survives through wine")
	ctx.check(not session.store.player(2).hero_runtime.get("longren_jimie", false), "jimie mark lifted after dying")
	session.store.player(2).health = 0
	ctx.check(session.kernel.action_validator().rescue_card_candidates(2, 2).has(tao), "peach works again afterwards")
	session.close()
	ctx.end_test()

func _sangong_other_responses() -> void:
	for definition in [&"nanmanruqin", &"wuzhongshengyou", &"jiedaosharen"]:
		ctx.begin_test("sangong responds to " + str(definition))
		var session := _session()
		session.store.player(2).faction_id = &"tianting"
		var response: StringName = &"wuxiekeji" if definition == &"wuzhongshengyou" else &"sha"
		var supplied := _give(session, 2, response)
		var card := _give(session, 3, definition)
		ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(3), Zones.PROCESSING, [card], &"fixture_use")).ok, "trick processing")
		var frame := Trick.new()
		frame.source_seat_id = 3
		frame.target_seat_ids = [1]
		frame.local = {"card_id": card}
		if definition == &"jiedaosharen": frame.local["forced_slash_target_seat_id"] = 4
		session.kernel.push_frame(frame)
		if definition != &"wuzhongshengyou":
			for _i in range(10):
				if not _until(session, "longgong_sangong"): break
				if session.kernel.stack.top().local.original_request.context.get("need", "") == "sha": break
				_answer(session, {"option": "自行响应"})
				_until(session, "nullify_window")
				_answer(session, {"pass": true})
		else: _until(session, "longgong_sangong")
		_snapshot(session)
		_answer(session, {"option": "请%d号角色响应" % session.kernel.seat_number(2)})
		_until(session, "longgong_sangong_response")
		ctx.eq(session.state.pending_request.card_candidates, [supplied], "matching helper card")
		_snapshot(session)
		_answer(session, {"card_ids": [supplied]})
		_drain(session)
		ctx.check(session.zones.cards_in(Zones.DISCARD_PILE).has(supplied), "helper card consumed")
		ctx.eq(session.store.player(1).health, 3, "lord unharmed")
		if definition == &"wuzhongshengyou": ctx.eq(session.kernel.hand_count(1), 0, "draw effect countered")
		if definition == &"jiedaosharen": ctx.eq(session.store.player(4).health, 3, "supplied slash used on commanded target")
		session.close()
		ctx.end_test()
	ctx.begin_test("sangong supplied peach precedes optional sanqi rescue")
	var session := _session()
	session.store.player(2).faction_id = &"tianting"
	var peach := _give(session, 2, &"tao")
	session.store.player(1).health = 0
	session.state.turn.turn_seat_id = 1
	session.kernel.start_dying_if_needed(1, -1)
	_until(session, "longgong_sangong")
	_answer(session, {"option": "请%d号角色响应" % session.kernel.seat_number(2)})
	_until(session, "longgong_sangong_response")
	_answer(session, {"card_ids": [peach]})
	_drain(session)
	ctx.eq(session.store.player(1).health, 1, "delegated peach heals")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") == "CHOICE_REQUESTED" and e.get("context", {}).get("reason", "") == "longgong_sanqi_rescue").size(), 0, "no sanqi when peach succeeds")
	session.close()
	ctx.end_test()

func _exhaustion_and_disabled_rescue() -> void:
	ctx.begin_test("empty decks yield no-result longjia; independent shang marks still grow")
	var session := _session()
	var all: Array = session.zones.cards_in(Zones.MAIN_DECK)
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 5, all, &"fixture_empty"), "empty deck")
	session.kernel.longgong.add_shang(session.kernel, 1, 2)
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 2, "empty deck still permits mark gain")
	ctx.eq(session.zones.cards_in(session.kernel.longgong.shang_zone(1)), [], "no physical shang even with empty decks")
	session.kernel.start_damage(2, 1, 1, Cards.DamageAttribute.NORMAL, &"fixture")
	_until(session, "longgong_longjia")
	_answer(session, {"option": "发动龙甲"})
	_drain(session)
	ctx.eq(session.store.player(1).health, 2, "no-result does not prevent")
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 3, "actual damage adds one mark with empty deck")
	session.close()
	ctx.end_test()
	ctx.begin_test("round-disabled sanqi cannot rescue after peach refusal")
	session = _session(false)
	_give(session, 2, &"sha")
	session.store.player(2).hero_runtime.sanqi_disabled_round = 2
	session.store.player(2).health = 0
	session.state.turn.turn_seat_id = 2
	session.kernel.start_dying_if_needed(2, -1)
	_drain(session)
	ctx.check(not session.store.player(2).alive, "disabled rescue unavailable")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") == "CHOICE_REQUESTED" and e.get("context", {}).get("reason", "") == "longgong_sanqi_rescue").size(), 0, "no disabled skill question")
	session.close()
	ctx.end_test()

func _thirteen() -> void:
	ctx.begin_test("13 shang cause immediate death, no rescue window")
	var session := _session(false)
	session.kernel.longgong.add_shang(session.kernel, 2, 12)
	ctx.check(session.store.player(2).alive, "alive at12")
	_snapshot(session)
	session.kernel.longgong.add_shang(session.kernel, 2, 1)
	_drain(session)
	ctx.check(not session.store.player(2).alive, "dead at13")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") == "DYING_STARTED").size(), 0, "no dying rescue for13")
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 2), 13, "death threshold retains13 marks")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _marker_saves() -> void:
	ctx.begin_test("independent shang survives save and damage after restore")
	var session := _session(false)
	session.kernel.longgong.add_shang(session.kernel, 2, 7)
	var snapshot := Full.export_session(session)
	var restored := Full.restore(snapshot)
	ctx.check(restored.ok, "restore marker state")
	if restored.ok:
		ctx.eq(restored.session.kernel.longgong.shang_count(restored.session.kernel, 2), 7, "seven marks restored without cards")
		restored.session.store.player(3).health = 20
		restored.session.kernel.start_damage(2, 3, 1, Cards.DamageAttribute.NORMAL, &"fixture")
		_drain(restored.session)
		ctx.eq(restored.session.store.player(3).health, 12, "restored marks add seven damage")
		restored.session.close()
	var invalid := snapshot.duplicate(true)
	invalid.rule.players["2"].hero_runtime.shang_count = 14
	ctx.check(not Full.restore(invalid).ok, "out-of-range mark rejected")
	session.close()
	ctx.end_test()
	ctx.begin_test("known physical-shang save upgrades to marks and releases its cards")
	session = _session(false)
	var zone_id: StringName = session.kernel.longgong.shang_zone(2)
	var ids: Array = session.zones.cards_in(Zones.MAIN_DECK).slice(0, 4)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.MAIN_DECK, zone_id, ids, &"legacy_fixture")).ok, "legacy physical pile")
	session.store.player(2).hero_runtime.shang_count = 4
	snapshot = Full.export_session(session)
	snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PHYSICAL_SHANG_CATALOG_SHA
	restored = Full.restore(snapshot)
	ctx.check(restored.ok, "explicit old catalog upgrade")
	if restored.ok:
		ctx.eq(restored.session.kernel.longgong.shang_count(restored.session.kernel, 2), 4, "legacy count retained")
		ctx.eq(restored.session.zones.cards_in(zone_id), [], "old physical pile emptied")
		for id in ids: ctx.eq(restored.session.store.card(id).current_zone_id, Zones.DISCARD_PILE, "real card conserved in discard")
		_snapshot(restored.session)
		restored.session.close()
	invalid = snapshot.duplicate(true)
	invalid.rule.players["2"].hero_runtime.shang_count = 3
	ctx.check(not Full.restore(invalid).ok, "inconsistent legacy pile rejected")
	session.close()
	ctx.end_test()
	ctx.begin_test("bulk mark gain stops at13 and kills once")
	session = _session(false)
	session.kernel.longgong.add_shang(session.kernel, 2, 12)
	session.kernel.longgong.add_shang(session.kernel, 2, 5)
	_drain(session)
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 2), 13, "multiple points stop at exact13")
	ctx.eq(session.journal.events.filter(func(event: Dictionary): return event.get("type", "") == "CHARACTER_DIED" and event.get("seat_id", -1) == 2).size(), 1, "one direct death")
	session.close()
	ctx.end_test()

func _turn_end() -> void:
	for owner in [1, 3]:
		for flipped in [false, true]:
			ctx.begin_test("benghuai only own turn owner=%d flipped=%s" % [owner, str(flipped)])
			var session := _session()
			session.state.turn.turn_seat_id = owner
			var frame := Turn.new()
			frame.source_seat_id = owner
			frame.local = {"seat_id": owner}
			if flipped: frame.local["turn_skip_reason"] = "flipped"
			frame.step_cursor = 2
			session.kernel.push_frame(frame)
			_drain(session)
			ctx.eq(session.store.player(1).health, 2 if owner == 1 else 3, "HP loss only after own turn")
			ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 1 if owner == 1 else 0, "shang only for own turn loss")
			ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") == "HEALTH_LOST").size(), 1 if owner == 1 else 0, "one loss event only for own turn")
			ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.get("type", "") == "TURN_ENDED").size(), 1, "one turn-end event")
			session.close()
			ctx.end_test()

func _games() -> void:
	ctx.begin_test("complete seeded match with original heroes")
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261013, 5, &"classic_identity_5", {"original_heroes": [{"seat_id": 1, "hero_id": "longgong"}, {"seat_id": 2, "hero_id": "fangfei_xianzi"}]}), "mixed session")
	var ai := AI.new()
	ai.configure("normal")
	for _i in range(2000):
		var result: RefCounted = session.advance()
		if result.status == &"FINISHED": break
		if result.status == &"ERROR": ctx.check(false, "match: " + result.message); break
		var request: RefCounted = session.state.pending_request
		if request != null:
			var observation := Observe.build(session.kernel, request.seat_id)
			var chosen: Dictionary = ai.choose(observation, observation.pending_request)
			ctx.check(chosen.ok, "AI choice")
			ctx.check(session.submit_decision(request.seat_id, Codec.encode(observation.pending_request, chosen.get("payload", {}))).accepted, "AI decision accepted")
	ctx.check(session.state.victory != null, "match finishes")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _dead_turn() -> void:
	ctx.begin_test("benghuai does not trigger when another turn ends through death")
	var session := _session()
	session.store.player(3).alive = false
	session.state.turn.turn_seat_id = 3
	var frame := Turn.new()
	frame.source_seat_id = 3
	frame.local = {"seat_id": 3}
	frame.step_cursor = 1
	session.kernel.push_frame(frame)
	_drain(session)
	ctx.eq(session.store.player(1).health, 3, "no loss at another interrupted turn-end")
	ctx.eq(session.kernel.longgong.shang_count(session.kernel, 1), 0, "no shang at another interrupted turn-end")
	session.close()
	ctx.end_test()

func _sanqi_consistency() -> void:
	ctx.begin_test("all 64 suit sequences agree across public faces, confirmation and effects")
	for a in range(4):
		for b in range(4):
			for c in range(4):
				var session := _session()
				session.store.player(1).health = 1
				_top(session, [a, b, c])
				session.kernel.longgong.push(session.kernel, "sanqi", 1)
				_until(session, "longgong_sanqi")
				_answer(session, {"option": "发动三气归来"})
				_until(session, "longgong_sanqi_result")
				var view := Observe.build(session.kernel, 1)
				var suits: Array = []
				for face in view.longgong_judgments:
					if not suits.has(face.suit): suits.append(face.suit)
				ctx.eq(view.longgong_judgments.map(func(face: Dictionary): return face.suit), [a, b, c], "actual public sequence")
				ctx.eq(view.longgong_judgment_suit_count, suits.size(), "public count equals shown suits")
				ctx.eq(view.pending_request.context.suit_count, suits.size(), "request equals shown suits")
				# Stale cached count must never change what the three results do.
				session.kernel.stack.top().local.suit_count = 3
				if a == c: _snapshot(session)
				_answer(session, {"option": "确定"})
				if suits.size() == 3:
					_until(session, "longgong_sanqi_targets")
					_answer(session, {"targets": []})
				_drain(session)
				ctx.eq(session.store.player(1).health, 2 if suits.size() == 2 else 1, "only two suits heal")
				ctx.eq(session.kernel.hand_count(1), 2 if suits.size() == 2 else 0, "only two suits draw")
				ctx.eq(session.kernel.longgong.sanqi_available(session.kernel, 1), suits.size() != 1, "only one suit disables")
				var recorded: Array = session.journal.events.filter(func(event: Dictionary): return event.get("action", "") == "sanqi_resolved")
				ctx.eq(recorded.size(), 1, "one confirmed resolution record")
				ctx.eq(recorded[0].suit_count, suits.size(), "trace contains actual count")
				session.close()
	ctx.end_test()
	for chosen in ["heart", "club"]:
		ctx.begin_test("treasure final suit agrees with sanqi " + chosen)
		var session := _session()
		session.store.player(1).health = 1
		_top(session, [0, 1])
		var deck: RefCounted = session.store.zone(Zones.MAIN_DECK)
		var treasure := 9001
		ctx.check(Fixture.place_on_deck_top(session, treasure), "unsuited treasure recycled into main deck")
		deck.card_ids.erase(treasure)
		deck.card_ids.insert(2, treasure)
		session.kernel.longgong.push(session.kernel, "sanqi", 1)
		_until(session, "longgong_sanqi")
		_answer(session, {"option": "发动三气归来"})
		_until(session, "treasure_judgment_choice")
		_answer(session, {"option": chosen})
		var live: Dictionary = Observe.build(session.kernel, 1).judgment_display
		ctx.eq(live.face.suit, 1 if chosen == "heart" else 2, "live display uses chosen suit")
		ctx.eq(live.face.rank, -1, "no unnecessary rank choice")
		_until(session, "longgong_sanqi_result")
		var view := Observe.build(session.kernel, 1)
		ctx.eq(view.longgong_judgments[2].suit, live.face.suit, "aggregate uses same final suit")
		ctx.eq(session.store.card(treasure).suit, -1, "treasure original suit remains absent")
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "restore treasure result")
		if restored.ok:
			session.close()
			session = restored.session
		ctx.eq(Observe.build(session.kernel, 1).longgong_judgments, view.longgong_judgments, "same chosen suit after restore")
		_answer(session, {"option": "确定"})
		if chosen == "club":
			_until(session, "longgong_sanqi_targets")
			_answer(session, {"targets": []})
		_drain(session)
		ctx.eq(session.kernel.hand_count(1), 2 if chosen == "heart" else 0, "two-suit treasure draws; three-suit treasure selects others")
		session.close()
		ctx.end_test()

func _match_rounds() -> void:
	for count in [5, 8]:
		for with_dead in [false, true]:
			ctx.begin_test("vanilla full match rounds %d dead=%s" % [count, with_dead])
			var session := Session.new()
			ctx.check(session.create_default_test_f2_session(44107 + count, count, &"classic_identity_%d" % count), "vanilla match")
			var order: Array = session.kernel.numbered_seat_ids()
			session.kernel.set_flipped(int(order[1]), true)
			var last_turn := 0
			var expected_round := 0
			var saved := false
			for _i in range(3000):
				if session.state.pending_request != null: _auto_answer(session)
				var result: RefCounted = session.advance(1)
				if result.status == &"ERROR": ctx.check(false, result.message); break
				if session.state.turn.turn_number == last_turn: continue
				last_turn = session.state.turn.turn_number
				var seat: int = session.state.turn.turn_seat_id
				if seat == int(order[0]): expected_round += 1
				ctx.eq(Observe.build(session.kernel, 1).round, expected_round, "round changes only at numbered seat one")
				if with_dead and last_turn == 2: session.store.player(int(order[2])).alive = false
				if last_turn == count - 1 and not saved:
					var restored := Full.restore(Full.export_session(session))
					ctx.check(restored.ok, "restore inside round")
					if restored.ok:
						session.close()
						session = restored.session
					ctx.eq(Observe.build(session.kernel, 1).round, expected_round, "round survives restore")
					saved = true
				if expected_round == 3: break
			ctx.eq(expected_round, 3, "two complete cycles reached")
			# Pre-round-counter vanilla saves display their existing round immediately.
			session.state.story_runtime.clear()
			ctx.eq(Observe.build(session.kernel, 1).round, 3, "older save round reconstructed from actual turns")
			session.close()
			ctx.end_test()
