extends "res://tools/headless/run_longgong_tests.gd"
const Use = preload("res://src/rules/settlement/card_use_frame.gd")
const Discard = preload("res://src/rules/turns/discard_frame.gd")

func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	else: output = "res://.local/Jiantian"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("jiantian")
	_setup_and_loss()
	_foreign_holder()
	_peek()
	_mingbai_cards()
	_mingbai_fire()
	_immunity()
	_exhaustion()
	_boundaries()
	_decline_and_lightning()
	_armor_damage_values()
	_matches()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("监天塔主规则验证", "初版：耐久归零强制入堆并扣上限；命败穿透防止", "run_jiantian_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _session(lord: bool = false) -> RefCounted:
	return _make("jiantian_tazhu", 1 if lord else 2)

func _make(hero: String, seat: int, extra: Array = []) -> RefCounted:
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261013, 5, &"classic_identity_5", {"identity_of_seat": {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"}, "deal_starting_hands": false, "original_heroes": [{"seat_id": seat, "hero_id": hero}] + extra}), "create: " + session.setup_error)
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5]}
	return session

func _use(session: RefCounted, seat: int, definition: StringName, targets: Array) -> int:
	session.state.turn.begin_turn(seat, int(session.state.turn.turn_number) + 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var id := _give(session, seat, definition)
	var frame := Use.new()
	frame.source_seat_id = seat
	frame.target_seat_ids = targets.duplicate()
	frame.local = {"card_id": id}
	session.kernel.push_frame(frame)
	return id

func _move(session: RefCounted, destination: StringName, reason: StringName) -> RefCounted:
	return session.zones.move_cards(session.kernel.make_move_request(session.store.card(10007).current_zone_id, destination, [10007], reason))

func _setup_and_loss() -> void:
	ctx.begin_test("formal chapter, 4/4, discard immunity before Siming and real Snatch")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "catalog valid")
	ctx.eq(catalog.heroes("gusha", "gusha_rank_eight")[0].hero_id, "jiantian_tazhu", "rank eight chapter")
	var session := _session()
	ctx.eq(session.store.player(2).max_health, 4, "4/4")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(2), "starting treasure")
	ctx.eq(session.store.card(10007).durability, 5, "durability5")
	ctx.check(_move(session, Zones.DISCARD_PILE, &"trick_dismantle").ok, "immune move succeeds without displacement")
	ctx.eq(session.store.player(2).max_health, 4, "immune discard does not trigger Siming")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(2), "treasure retained")
	_use(session, 1, &"shunshouqianyang", [2])
	if _until(session, "effect_snatch_pick"):
		ctx.check(session.state.pending_request.options.has("card:10007"), "Snatch may choose tower")
		_snapshot(session)
		_answer(session, {"option": "card:10007"})
		_drain(session)
	ctx.eq(session.store.player(2).max_health, 3, "theft costs max health")
	ctx.eq(session.store.player(2).health, 3, "current health clamped")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(2), "Siming prevents theft")
	ctx.check(_move(session, Zones.hand(3), &"skill_obtain").ok, "same obtain mechanism")
	ctx.eq(session.store.player(2).max_health, 2, "skill obtain also triggers Siming")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(2), "same protection")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _foreign_holder() -> void:
	ctx.begin_test("foreign hand retains immunity, discard limit terminates, treasure reuse and Dismantle")
	var session := _make("fangfei_xianzi", 4)
	ctx.check(_move(session, Zones.treasure(2), &"fixture_tower").ok, "place neutral tower")
	_use(session, 1, &"shunshouqianyang", [2])
	if _until(session, "effect_snatch_pick"): _answer(session, {"option": "card:10007"}); _drain(session)
	ctx.eq(session.store.card(10007).current_zone_id, Zones.hand(1), "non-Siming holder loses tower to Snatch")
	ctx.check(_move(session, Zones.DISCARD_PILE, &"discard_phase").ok, "hand discard immune")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.hand(1), "tower remains in hand")
	session.store.player(1).health = 0
	var ordinary := _give(session, 1, &"shan")
	var discard := Discard.new()
	discard.source_seat_id = 1
	session.kernel.push_frame(discard)
	if _until(session, "discard_phase"):
		ctx.eq(session.state.pending_request.card_candidates, [ordinary], "only discardable ordinary hand")
		var observation := Observe.build(session.kernel, 1)
		var invalid: RefCounted = session.submit_decision(1, Codec.encode(observation.pending_request, {"card_ids": [10007]}))
		ctx.check(not invalid.accepted, "forged discard of immune tower rejected")
		_answer(session, {"card_ids": [ordinary]})
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 1, "immune overflow retained without deadlock")
	session.store.player(1).health = 5
	session.state.turn.begin_turn(1, 2)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var use := Use.new()
	use.source_seat_id = 1
	use.local = {"card_id": 10007}
	use.target_seat_ids = [1]
	session.kernel.push_frame(use)
	_drain(session)
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(1), "stolen tower can be used")
	ctx.eq(session.store.card(10007).durability, 5, "transfer/use preserve durability")
	_use(session, 2, &"guohechaiqiao", [1])
	_drain(session)
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(1), "Dismantle cannot discard sole tower")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _peek() -> void:
	ctx.begin_test("private deck and entire hand, no reorder, empty hand and snapshot continuation")
	var session := _session()
	var deck: Array = session.zones.cards_in(Zones.MAIN_DECK)
	session.kernel.jiantian.boundary(session.kernel, 1, "before_turn")
	if _until(session, "jiantian_before_turn"):
		_answer(session, {"option": "观看"})
		if _until(session, "jiantian_view"):
			var owner := Observe.build(session.kernel, 2)
			ctx.eq(owner.pending_request.context.private_faces.size(), 5, "top5 faces")
			for seat in [1, 3, -2]:
				ctx.check(not Observe.build(session.kernel, seat).pending_request.get("context", {}).has("private_faces"), "no faces to other observer")
			_snapshot(session)
			_answer(session, {"option": "确定"})
			_drain(session)
	ctx.eq(session.zones.cards_in(Zones.MAIN_DECK), deck, "peek no reorder or move")
	for id in deck.slice(0, 9): ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 3, [id], &"fixture_private"), "give private hand")
	session.kernel.jiantian.boundary(session.kernel, 3, "after_turn")
	if _until(session, "jiantian_after_turn"):
		_answer(session, {"option": "观看"})
		if _until(session, "jiantian_view"):
			ctx.eq(Observe.build(session.kernel, 2).pending_request.context.private_faces.size(), 9, "whole hand, no truncate")
			_snapshot(session)
			_answer(session, {"option": "确定"})
	_drain(session)
	session.kernel.jiantian.boundary(session.kernel, 5, "after_turn")
	if _until(session, "jiantian_after_turn"):
		_answer(session, {"option": "观看"})
		if _until(session, "jiantian_view"):
			ctx.eq(session.state.pending_request.context.private_faces.size(), 0, "empty hand still confirms")
			_answer(session, {"option": "确定"})
	_drain(session)
	session.close()
	ctx.end_test()

func _mingbai_cards() -> void:
	ctx.begin_test("six damage definitions without conditional costs, original targets only, no response/nullify and no repeat")
	for definition in [&"sha", &"huosha", &"leisha", &"juedou", &"nanmanruqin", &"wanjianqifa"]:
		var session := _session()
		_give(session, 5, &"shan")
		_give(session, 5, &"sha")
		_give(session, 5, &"wuxiekeji")
		var before: int = session.store.player(5).health
		var aoe: bool = definition in [&"nanmanruqin", &"wanjianqifa"]
		_use(session, 1, definition, [2, 3, 4, 5] if aoe else [5])
		if _until(session, "jiantian_mingbai"):
			_snapshot(session)
			_answer(session, {"option": "发动命败"})
			var restored := Full.restore(Full.export_session(session))
			ctx.check(restored.ok, "restore accepted skill before cost")
			_drain(session)
			if restored.ok:
				_drain(restored.session)
				ctx.eq(Full.summaries(restored.session), Full.summaries(session), "independent continuation matches; no duplicate cost")
				restored.session.close()
		ctx.eq(session.store.player(5).health, before - 1, "forced damage " + str(definition))
		ctx.eq(session.store.card(10007).durability, 4, "cost once per card")
		if not aoe: ctx.eq(session.store.player(3).health, 4, "does not add target")
		for event in session.journal.events:
			if event.get("type", "") == "CHOICE_REQUESTED": ctx.check(event.get("context", {}).get("reason", "") not in ["slash_dodge", "nullify_window", "duel_response", "huogong_show", "trick_target_response"], "no defensive request")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _mingbai_fire() -> void:
	for mode in ["paid", "pass", "no_match", "empty", "exhausted", "fairy", "zunya", "tengjia", "self"]:
		ctx.begin_test("Mingbai fire requires reveal and matching discard, save both choices: " + mode)
		var target := 1 if mode == "self" else 4
		var heroes: Array = [{"seat_id": target if mode in ["fairy", "zunya"] else 1, "hero_id": "fangfei_xianzi"}]
		var session := _make("jiantian_tazhu", 5, heroes)
		if mode == "fairy": session.state.story_runtime.round = 1
		if mode == "zunya":
			session.store.player(target).hero_runtime.zunya_round = 2
			session.store.player(target).hero_runtime.zunya_used = true
		if mode == "exhausted": session.store.card(10007).durability = 1
		var shown := _give(session, target, &"shan", Cards.Suit.HEART)
		var wrong := _give(session, 1, &"sha", Cards.Suit.SPADE)
		var cost := _give(session, 1, &"tao", Cards.Suit.HEART) if mode != "no_match" else -1
		if mode == "tengjia":
			var armor := _give(session, target, &"tengjia")
			ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(target), Zones.equipment(target), [armor], &"fixture_armor")).ok, "equip Tengjia")
		if mode in ["pass", "no_match", "empty"]: session.store.player(target).health = 1
		var hp: int = session.store.player(target).health
		var used := _use(session, 1, &"huogong", [target])
		if _until(session, "jiantian_mingbai"): _answer(session, {"option": "发动命败"})
		if mode == "empty":
			ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(target), Zones.DISCARD_PILE, [shown], &"fixture_empty_hand")).ok, "hand empties before effect")
		else:
			if _until(session, "huogong_show"):
				ctx.eq(session.state.pending_request.seat_id, target, "target chooses reveal")
				ctx.eq(session.store.player(target).health, hp, "no damage before revealing")
				var view := Observe.build(session.kernel, target)
				ctx.check(not session.submit_decision(target, Codec.encode(view.pending_request, {"pass": true})).accepted, "mandatory reveal cannot be declined")
				session = _fire_reload(session)
				_answer(session, {"card_ids": [shown]})
			if _until(session, "huogong_discard"):
				ctx.eq(session.state.pending_request.seat_id, 1, "user chooses matching discard")
				ctx.eq(session.store.player(target).health, hp, "reveal alone does not deal damage")
				ctx.check(not session.state.pending_request.card_candidates.has(wrong), "wrong suit excluded")
				var view := Observe.build(session.kernel, 1)
				ctx.check(not session.submit_decision(1, Codec.encode(view.pending_request, {"card_ids": [wrong]})).accepted, "wrong suit rejected")
				if mode == "no_match": ctx.check(session.state.pending_request.card_candidates.is_empty(), "no matching card available")
				session = _fire_reload(session)
				_answer(session, {"pass": true} if mode in ["pass", "no_match"] else {"card_ids": [cost]})
		_drain(session)
		var paid: bool = mode not in ["pass", "no_match", "empty"]
		ctx.eq(session.store.player(target).health, hp - ((2 if mode == "tengjia" else 1) if paid else 0), "damage requires actual matching discard, retains protection penetration and vulnerability")
		ctx.eq(session.store.card(10007).durability, 0 if mode == "exhausted" else 4, "Mingbai charged exactly once after both reloads")
		if mode == "exhausted": ctx.eq(session.store.card(10007).current_zone_id, Zones.DISCARD_PILE, "last charge exhaustion preserved")
		if mode != "empty": ctx.eq(session.store.card(shown).current_zone_id, Zones.hand(target), "revealed card stays in hand")
		if cost >= 0: ctx.eq(session.store.card(cost).current_zone_id, Zones.DISCARD_PILE if paid else Zones.hand(1), "cost only discarded when chosen")
		var reveal_seq := -1
		var discard_seq := -1
		var damages := 0
		for event in session.journal.events:
			if event.get("action", "") == "huogong_reveal": reveal_seq = int(event.seq)
			if event.get("reason", "") == "huogong_discard_finished": discard_seq = int(event.seq)
			if event.get("type", "") == "DAMAGE_APPLIED" and int(event.get("card_id", -1)) == used:
				damages += 1
				ctx.check(reveal_seq >= 0 and discard_seq > reveal_seq and int(event.seq) > discard_seq, "reveal precedes discard, which precedes damage")
			if event.get("type", "") == "CHOICE_REQUESTED": ctx.check(event.get("context", {}).get("reason", "") != "nullify_window", "Mingbai still skips Nullify")
		ctx.eq(damages, 1 if paid else 0, "no premature or duplicate damage")
		ctx.eq(session.store.player(3).health, 4, "no additional target")
		session.close()
		ctx.end_test()

func _fire_reload(session: RefCounted) -> RefCounted:
	var restored := Full.restore(Full.export_session(session))
	ctx.check(restored.ok, "restore pending fire choice: " + str(restored.get("error", "")))
	if not restored.ok: return session
	ctx.eq(Full.summaries(restored.session), Full.summaries(session), "fire choice snapshot identical")
	session.close()
	return restored.session

func _immunity() -> void:
	ctx.begin_test("penetrate Tengjia, Bagua, Renwang, Longjia and fairy protection with explicit log")
	for defense in ["tengjia", "baguazhen", "renwangdun", "longgong", "fangfei_xianzi", "fangfei_zunya"]:
		var hero: String = "fangfei_xianzi" if str(defense).begins_with("fangfei") else String(defense)
		var extra: Array = [{"seat_id": 5, "hero_id": hero}] if defense in ["longgong", "fangfei_xianzi", "fangfei_zunya"] else []
		var session := _make("jiantian_tazhu", 2, extra)
		if defense == "fangfei_xianzi": session.state.story_runtime.round = 1
		if defense == "fangfei_zunya":
			session.store.player(5).hero_runtime.zunya_round = 2
			session.store.player(5).hero_runtime.zunya_used = true
		if extra.is_empty():
			var armor := _give(session, 5, StringName(defense))
			ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(5), Zones.equipment(5), [armor], &"fixture_armor")).ok, "equip armor")
		var before: int = session.store.player(5).health
		if defense == "longgong":
			var weapon := _give(session, 1, &"qinglongyanyuedao")
			ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(1), Zones.equipment(1), [weapon], &"fixture_range")).ok, "legal target within extended range")
		_use(session, 1, &"sha", [5])
		if _until(session, "jiantian_mingbai"): _answer(session, {"option": "发动命败"})
		_drain(session)
		ctx.eq(session.store.player(5).health, before - 1, "penetrate " + defense)
		if defense.begins_with("fangfei"):
			var expected: String = "qinggui_guanghuan" if String(defense) == "fangfei_xianzi" else "zunya"
			var pierced := {}
			for event in session.journal.events:
				if event.get("action", "") == "mingbai_pierced_fairy": pierced = event
			ctx.eq(str(pierced.get("protection_skill", "")), expected, "explicit " + expected + " pierce log")
			ctx.eq(int(pierced.get("seat_id", -1)), 5, "pierce log names protected target")
			ctx.eq(int(pierced.get("source_seat_id", -1)), 1, "pierce log names card source")
		session.close()
	ctx.end_test()

func _exhaustion() -> void:
	ctx.begin_test("zero durability beats Siming, pays cap, and max0 has ordinary death settlement")
	var session := _session()
	session.store.card(10007).durability = 1
	_use(session, 1, &"sha", [5])
	if _until(session, "jiantian_mingbai"): _answer(session, {"option": "发动命败"})
	_drain(session)
	ctx.eq(session.store.card(10007).durability, 0, "zero")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.DISCARD_PILE, "automatic discard cannot be prevented")
	ctx.eq(session.store.player(2).max_health, 3, "Siming negative cost still paid")
	ctx.eq(session.store.player(5).health, 3, "last charge still forces hit")
	_snapshot(session)
	_use(session, 1, &"juedou", [5])
	var first: RefCounted = session.advance()
	ctx.check(first.status != &"ERROR", "advance without tower")
	ctx.check(session.state.pending_request == null or session.state.pending_request.context.get("reason", "") != "jiantian_mingbai", "no zero-durability offer")
	_drain(session)
	session.close()
	session = _session()
	session.store.player(2).max_health = 1
	session.store.player(2).health = 1
	session.store.card(10007).durability = 1
	_use(session, 1, &"sha", [5])
	if _until(session, "jiantian_mingbai"): _answer(session, {"option": "发动命败"})
	_snapshot(session)
	_drain(session)
	ctx.eq(session.store.player(2).max_health, 0, "cap0")
	ctx.check(not session.store.player(2).alive, "death at cap0")
	ctx.eq(session.store.card(10007).current_zone_id, Zones.DISCARD_PILE, "tower discarded even at death")
	ctx.eq(session.store.player(5).health, 3, "declared force persists after caster death")
	session.close()
	ctx.end_test()

func _matches() -> void:
	for seats in [5, 8]:
		ctx.begin_test("complete seeded mixed match " + str(seats))
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(20261014 + seats, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 1, "hero_id": "jiantian_tazhu"}, {"seat_id": 2, "hero_id": "fangfei_xianzi"}, {"seat_id": 3, "hero_id": "longgong"}]}), "mixed opening")
		var ai := AI.new()
		ai.configure("normal")
		for _i in range(3000):
			var result: RefCounted = session.advance()
			if result.status == &"FINISHED": break
			if result.status == &"ERROR": ctx.check(false, "match: " + result.message); break
			var request: RefCounted = session.state.pending_request
			if request != null:
				var observation := Observe.build(session.kernel, request.seat_id)
				var chosen: Dictionary = ai.choose(observation, observation.pending_request)
				ctx.check(chosen.ok, "AI chooses")
				ctx.check(session.submit_decision(request.seat_id, Codec.encode(observation.pending_request, chosen.get("payload", {}))).accepted, "AI accepted")
		ctx.check(session.state.victory != null, "mixed match completes")
		_snapshot(session)
		print("JIANTIAN_FULL_MATCH seats=", seats, " choices=", session.state.input_seq, " turns=", session.state.turn.turn_number, " finished=", session.state.victory != null)
		session.close()
		ctx.end_test()

func _decline_and_lightning() -> void:
	ctx.begin_test("declining preserves normal dodge; Lightning is explicitly excluded")
	var session := _session()
	var dodge := _give(session, 5, &"shan")
	_use(session, 1, &"sha", [5])
	if _until(session, "jiantian_mingbai"): _answer(session, {"option": "pass"})
	if _until(session, "slash_target_response"): _answer(session, {"card_ids": [dodge]})
	_drain(session)
	ctx.eq(session.store.player(5).health, 4, "ordinary dodge remains effective")
	ctx.eq(session.store.card(10007).durability, 5, "decline no cost")
	_use(session, 1, &"shandian", [1])
	_drain(session)
	ctx.eq(session.store.card(10007).durability, 5, "Lightning no offer or cost")
	ctx.eq(session.kernel.jiantian.damage_card(session.kernel, session.zones.cards_in(Zones.judgment(1))[0]), false, "Lightning excluded")
	session.close()
	ctx.end_test()

func _armor_damage_values() -> void:
	ctx.begin_test("force penetrates excess-damage prevention and preserves fire vulnerability")
	for armor in [&"tengjia", &"baiyinshizi"]:
		var session := _session()
		var armor_id := _give(session, 5, armor)
		ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(5), Zones.equipment(5), [armor_id], &"fixture_armor")).ok, "equip")
		_use(session, 1, &"huosha", [5])
		session.kernel.note_jiu_boost(1)
		if _until(session, "jiantian_mingbai"): _answer(session, {"option": "发动命败"})
		_drain(session)
		ctx.eq(session.store.player(5).health, 1 if armor == &"tengjia" else 2, "fire plus wine, armor semantics")
		session.close()
	ctx.end_test()

func _boundaries() -> void:
	ctx.begin_test("real turn before-start and after-end timing; declined skill and own turn exclusion")
	var session := _session()
	var turn := Turn.new()
	turn.source_seat_id = 1
	turn.local = {"seat_id": 1}
	session.kernel.push_frame(turn)
	if _until(session, "jiantian_before_turn"):
		ctx.eq(session.state.turn.turn_number, 0, "before begin_turn")
		_answer(session, {"option": "pass"})
	if _until(session, "jiantian_after_turn"):
		ctx.eq(session.state.turn.phase, -1, "after end event")
		_answer(session, {"option": "pass"})
	_drain(session)
	session.close()
	session = _session()
	_use(session, 2, &"sha", [1])
	_drain(session)
	ctx.eq(session.store.card(10007).durability, 5, "own turn does not trigger")
	session.close()
	ctx.end_test()
