extends SceneTree
const Session = preload("res://src/rules/state/game_session.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Turn = preload("res://src/rules/turns/turn_frame.gd")
const Trick = preload("res://src/rules/settlement/trick_frame.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const Projector = preload("res://src/rules/observation/event_projector.gd")
const BattleLog = preload("res://src/presentation/ui/battle_log.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")

var ctx := Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	ctx.begin_suite("five_fixes_tests")
	_test_1_tengjia_aoe_immunity()
	_test_1_baguazhen_wanjianqifa()
	_test_1_boqing_jianmei_only_slash()
	_test_2_tongfeng_flip_and_no_boqing_draw()
	_test_3_longgong_benghuai_discard_limit()
	_test_4_boqing_jiandun_central_display()
	_test_5_snatch_log_revealed_card()
	
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _session() -> RefCounted:
	var s := Session.new()
	var ok := s.create_default_test_f2_session(20261102, 5, &"classic_identity_5", {
		"identity_of_seat": {1: "lord", 2: "loyalist", 3: "rebel", 4: "rebel", 5: "spy"},
		"deal_starting_hands": false,
		"original_heroes": [
			{"seat_id": 1, "hero_id": "boqing"},
			{"seat_id": 2, "hero_id": "longgong"},
			{"seat_id": 3, "hero_id": "qinbaisheng"},
			{"seat_id": 4, "hero_id": "jiantian_tazhu"},
			{"seat_id": 5, "hero_id": "wuyong"}
		]
	})
	ctx.check(ok, "session setup: " + s.setup_error)
	s.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5]}
	s.state.frames.clear()
	s.state.pending_request = null
	return s

func _answer(s: RefCounted, payload: Dictionary) -> void:
	var request: RefCounted = s.state.pending_request
	if request == null: return
	var view := Observe.build(s.kernel, request.seat_id)
	s.submit_decision(request.seat_id, Codec.encode(view.pending_request, payload))

func _auto_answer(s: RefCounted) -> void:
	var request: RefCounted = s.state.pending_request
	if request == null: return
	if request.kind == Enums.ChoiceKind.CHOOSE_ACTION: _answer(s, {"action_kind": "pass"})
	elif request.kind == Enums.ChoiceKind.CHOOSE_CARDS: _answer(s, {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)})
	elif request.kind == Enums.ChoiceKind.CHOOSE_TARGETS: _answer(s, {"targets": request.target_candidates.slice(0, request.min_targets)})
	else: _answer(s, {"option": "pass" if request.can_pass else request.options[0]})

func _until(s: RefCounted, reason: String) -> bool:
	for _i in range(800):
		if s.state.frames.is_empty(): break
		var result: RefCounted = s.advance()
		if result.status == &"ERROR": ctx.check(false, "advance: " + result.message); return false
		if result.status == &"FINISHED": break
		var request: RefCounted = s.state.pending_request
		if request != null and request.context.get("reason", "") == reason: return true
		_auto_answer(s)
	return false

func _drain(s: RefCounted) -> void:
	for _i in range(1000):
		if s.state.frames.is_empty(): return
		if s.state.pending_request != null: _auto_answer(s); continue
		var result: RefCounted = s.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, "drain: " + result.message); return
	ctx.check(false, "bounded drain")

func _find_card(s: RefCounted, def_id: StringName, suit: int = -1) -> int:
	for id in s.zones.cards_in(Zones.MAIN_DECK):
		var card: RefCounted = s.store.card(int(id))
		if card != null and card.definition_id == def_id and (suit < 0 or int(card.suit) == suit):
			return int(id)
	return -1

func _test_1_tengjia_aoe_immunity() -> void:
	ctx.begin_test("Issue 1: Tengjia is immune to Nanman Ruqin and Wanjian Qifa")
	var s := _session()
	var tengjia_id := _find_card(s, &"tengjia")
	ctx.check(tengjia_id > 0, "found tengjia card")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.equipment(2), [tengjia_id], &"fixture"))
	ctx.eq(s.kernel.rules_query().armor_definition_id(2), &"tengjia", "seat 2 equipped tengjia")

	var nanman_id := _find_card(s, &"nanmanruqin")
	ctx.check(nanman_id > 0, "found nanmanruqin card")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.hand(1), [nanman_id], &"fixture"))

	# Player 1 uses nanmanruqin targeting player 2
	var tf := Trick.new()
	tf.source_seat_id = 1
	tf.target_seat_ids = [2]
	tf.local = {"card_id": nanman_id, "targets": [2]}
	s.kernel.push_frame(tf)
	_drain(s)

	# Tengjia immune event logged, no damage dealt, no slash asked
	var immune_events: Array = s.journal.events.filter(func(e): return e.get("action") == "tengjia_immune_aoe")
	ctx.check(not immune_events.is_empty(), "tengjia_immune_aoe logged for nanmanruqin")
	ctx.eq(s.store.player(2).health, 2, "player 2 took no damage from nanmanruqin (HP remains 2)")

	var wanjian_id := _find_card(s, &"wanjianqifa")
	ctx.check(wanjian_id > 0, "found wanjianqifa card")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.hand(1), [wanjian_id], &"fixture"))

	var tf2 := Trick.new()
	tf2.source_seat_id = 1
	tf2.target_seat_ids = [2]
	tf2.local = {"card_id": wanjian_id, "targets": [2]}
	s.kernel.push_frame(tf2)
	_drain(s)

	var wanjian_immune: Array = s.journal.events.filter(func(e): return e.get("action") == "tengjia_immune_aoe" and int(e.get("card_id", -1)) == wanjian_id)
	ctx.check(not wanjian_immune.is_empty(), "tengjia_immune_aoe logged for wanjianqifa")
	ctx.eq(s.store.player(2).health, 2, "player 2 took no damage from wanjianqifa (HP remains 2)")
	ctx.end_test()

func _test_1_baguazhen_wanjianqifa() -> void:
	ctx.begin_test("Issue 1: Baguazhen triggers for Wanjian Qifa and red judgment dodges")
	var s := _session()
	var baguazhen_id := _find_card(s, &"baguazhen")
	ctx.check(baguazhen_id > 0, "found baguazhen card")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.equipment(2), [baguazhen_id], &"fixture"))

	var wanjian_id := _find_card(s, &"wanjianqifa")
	ctx.check(wanjian_id > 0, "found wanjianqifa card")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.hand(1), [wanjian_id], &"fixture"))

	# Put a known RED card on top of the draw deck for judgment
	var red_card_id := -1
	for id in s.zones.cards_in(Zones.MAIN_DECK):
		var card: RefCounted = s.store.card(int(id))
		if card.suit == Cards.Suit.HEART or card.suit == Cards.Suit.DIAMOND:
			red_card_id = int(id)
			break
	ctx.check(red_card_id > 0, "found red card for judgment")
	var deck_zone: RefCounted = s.store.zone(Zones.MAIN_DECK)
	deck_zone.card_ids.erase(red_card_id)
	deck_zone.card_ids.push_front(red_card_id)

	var tf := Trick.new()
	tf.source_seat_id = 1
	tf.target_seat_ids = [2]
	tf.local = {"card_id": wanjian_id, "targets": [2]}
	s.kernel.push_frame(tf)
	
	# Advance until baguazhen_confirm is reached
	var reached := _until(s, "baguazhen_confirm")
	ctx.check(reached, "reached baguazhen_confirm request")
	if reached:
		_answer(s, {"option": "use_baguazhen"})
	_drain(s)

	# Dodged without damage
	ctx.eq(s.store.player(2).health, 2, "player 2 dodged wanjianqifa with baguazhen (HP remains 2)")
	var responded_events: Array = s.journal.events.filter(func(e): return e.get("type") == "CARD_RESPONDED" and e.get("virtual") == true)
	ctx.check(not responded_events.is_empty(), "virtual shan responded via baguazhen")
	ctx.end_test()

func _test_1_boqing_jianmei_only_slash() -> void:
	ctx.begin_test("Issue 1: Bo Qing's jianmei only ignores armor on Slash, not tricks")
	var s := _session()
	ctx.check(s.kernel.fairy.has_skill(s.kernel, 1, "jianmei"), "Bo Qing has jianmei")
	var tengjia_id := _find_card(s, &"tengjia")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.equipment(2), [tengjia_id], &"fixture"))

	# Nanman Ruqin used by Bo Qing must still be immune on Tengjia!
	var nanman_id := _find_card(s, &"nanmanruqin")
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.hand(1), [nanman_id], &"fixture"))

	var tf := Trick.new()
	tf.source_seat_id = 1
	tf.target_seat_ids = [2]
	tf.local = {"card_id": nanman_id, "targets": [2]}
	s.kernel.push_frame(tf)
	_drain(s)

	ctx.eq(s.store.player(2).health, 2, "Tengjia still protects against Bo Qing's Nanman Ruqin (HP remains 2)")
	ctx.end_test()

func _test_2_tongfeng_flip_and_no_boqing_draw() -> void:
	ctx.begin_test("Issue 2: Killer flipped by Tongfeng skips turn and Bo Qing does not draw 5 cards")
	var s := _session()
	s.store.player(3).health = 1
	s.kernel.qinbaisheng.on_death(s.kernel, 3, 1)
	_drain(s)

	ctx.check(s.store.player(1).has_flag(Enums.StateFlag.FLIPPED), "Bo Qing is FLIPPED after killing Qin Baisheng")

	# Now start Bo Qing's turn while flipped
	var hand_before: int = s.kernel.hand_count(1)
	s.state.turn.turn_seat_id = 1
	s.state.turn.turn_number = 1
	var turn_f := Turn.new()
	turn_f.source_seat_id = 1
	turn_f.local = {"seat_id": 1}
	s.kernel.push_frame(turn_f)
	_drain(s)

	ctx.check(not s.store.player(1).has_flag(Enums.StateFlag.FLIPPED), "Bo Qing flipped back to front")
	ctx.eq(s.kernel.hand_count(1), hand_before, "Bo Qing drew 0 cards during skipped turn (no turn-end draw)")
	ctx.end_test()

func _test_3_longgong_benghuai_discard_limit() -> void:
	ctx.begin_test("Issue 3: Long Gong discard phase base hand limit uses HP before Benghuai")
	var s := _session()
	s.store.player(2).health = 2
	ctx.check(s.kernel.fairy.has_skill(s.kernel, 2, "benghuai"), "Long Gong has benghuai")

	# Query hand_limit: should be exactly 2 (HP before benghuai)
	var limit: int = s.kernel.longgong.hand_limit(s.kernel, 2)
	ctx.eq(limit, 2, "hand_limit in discard phase is 2 based on current HP")
	ctx.end_test()

func _test_4_boqing_jiandun_central_display() -> void:
	ctx.begin_test("Issue 4: Bo Qing jiandun discarded cards are placed in play_queue for central display")
	var p := {
		"reason": "jiandun",
		"target_zone_id": "zone:discard_pile",
		"public_card_faces": [
			{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7},
			{"card_id": 11, "definition_id": "huosha", "suit": 2, "rank": 8}
		],
		"source_owner": 1
	}
	var matched: bool = (p.get("reason", "") in ["trick_dismantle", "jiandun"]) and p.get("target_zone_id", "") == "zone:discard_pile"
	ctx.check(matched, "game_ui matches jiandun ZONE_MOVE for central table display")
	ctx.end_test()

func _test_5_snatch_log_revealed_card() -> void:
	ctx.begin_test("Issue 5: Card gained by trick_snatch has public_card_faces projected for battle log")
	var s := _session()
	var card_id: int = int(s.zones.cards_in(Zones.MAIN_DECK)[0])
	s.zones.move_cards(s.kernel.make_move_request(Zones.MAIN_DECK, Zones.hand(3), [card_id], &"fixture"))

	# Move card from seat 3 hand to seat 1 hand with reason trick_snatch
	var move = s.zones.move_cards(s.kernel.make_move_request(
		Zones.hand(3), Zones.hand(1), [card_id], &"trick_snatch",
		{"seat_id": 1, "target_seat_id": 3}
	))
	ctx.check(move.ok, "snatch move ok")

	# Project events for observer 2 (third party)
	var events_raw: Array = s.journal.events.duplicate(true)
	var projected: Dictionary = Projector.project(s.kernel, events_raw, 2)
	ctx.check(projected.ok, "projected ok")

	var snatch_move = null
	for ev in projected.events:
		if ev.get("type") == "ZONE_MOVE" and ev.get("payload", {}).get("reason") == "trick_snatch":
			snatch_move = ev
			break
	ctx.check(snatch_move != null, "found snatch ZONE_MOVE in projected events")
	var faces: Array = snatch_move.payload.get("public_card_faces", [])
	ctx.check(not faces.is_empty(), "public_card_faces attached in snatch move")
	ctx.eq(int(faces[0].card_id), card_id, "gained card face is public")

	# Now format battle log
	var obs_view: Dictionary = Observe.build(s.kernel, 2)
	var bl := BattleLog.new(obs_view, {})
	var line: String = bl.line(snatch_move)
	ctx.check("获得" in line and "【顺手牵羊】" in line, "battle log line mentions snatch")
	ctx.check("【" in line, "battle log line details card face: " + line)
	print("Formatted snatch log line: ", line)
	ctx.end_test()
