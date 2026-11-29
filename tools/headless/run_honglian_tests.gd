extends "res://tools/headless/run_jiantian_tests.gd"
const PlayH = preload("res://src/rules/turns/play_frame.gd")
const PhaseH = preload("res://src/rules/turns/phase_frame.gd")
const CanonicalH = preload("res://src/rules/records/canonical_codec.gd")
const DelayedH = preload("res://src/rules/settlement/delayed_trick_frame.gd")
const BattleLogH = preload("res://src/presentation/ui/battle_log.gd")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/Honglian"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("honglian_mozun")
	_h_catalog()
	_h_round()
	_h_chunqiu()
	_h_shilian()
	for suits in [[Cards.Suit.HEART, Cards.Suit.DIAMOND, Cards.Suit.HEART], [Cards.Suit.DIAMOND, Cards.Suit.DIAMOND, Cards.Suit.DIAMOND], [Cards.Suit.HEART, Cards.Suit.HEART, Cards.Suit.HEART], [Cards.Suit.SPADE, Cards.Suit.HEART, Cards.Suit.CLUB, Cards.Suit.DIAMOND, Cards.Suit.HEART]]:
		_h_shilian_colors(suits)
	for restore_at in ["before_third", "third_result"]:
		_h_shilian_colors([Cards.Suit.HEART, Cards.Suit.DIAMOND, Cards.Suit.DIAMOND], restore_at)
	_h_chain_awaken()
	_h_huiwu()
	_h_zhouli()
	_h_duzun()
	_h_duzun_tricks()
	_h_duzun_wugufengdeng()
	_h_mingjie_replay()
	_h_action_contract()
	_h_guangyin(false)
	_h_guangyin(true)
	_h_ai()
	_h_legacy()
	_h_corrupt_save()
	_h_matches()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("红莲魔尊规则验证", "同阵营命枷；九轮概率；春秋；石莲与岛；悔悟；宙离；双段光阴；独尊；快照与AI", "run_honglian_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _h(seat: int = 2, extra: Array = []) -> RefCounted:
	var session := _make("honglian_mozun", seat, extra)
	session.state.turn.begin_turn(seat, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	return session

func _h_awaken(session: RefCounted, seat: int = 2) -> void:
	session.state.story_runtime.round = 10
	session.kernel.honglian.round_start(session.kernel, 10)
	session.kernel.honglian.turn_start(session.kernel, seat)

func _h_huiwu_awaken(session: RefCounted, seat: int = 2) -> void:
	var runtime: Dictionary = session.store.player(seat).hero_runtime
	runtime.huiwu_awakened = true
	runtime.skills.insert(runtime.skills.find("chunqiu") + 1, "huiwu")

func _h_islands(session: RefCounted, count: int, seat: int = 2) -> Array:
	var ids: Array = session.zones.cards_in(Zones.MAIN_DECK).filter(func(id): return session.store.card(int(id)).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]).slice(0, count)
	ctx.check(session.zones.move_cards(session.kernel.make_masked_move_request(Zones.MAIN_DECK, session.kernel.honglian.island_zone(seat), ids, &"fixture")).ok, "island fixture")
	return ids

func _h_catalog() -> void:
	ctx.begin_test("formal catalog, exact 3/3 and fortune9, 5/8 seats, snapshot and secrecy")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "catalog valid " + str(catalog.errors))
	var hero := catalog.find("honglian_mozun")
	ctx.eq(hero.skills.size(), 8, "all eight skills catalogued")
	var duzun: Dictionary = hero.skills.filter(func(skill): return skill.skill_id == "duzun")[0]
	ctx.eq(duzun.type, "觉醒技", "Duzun is an awakening skill")
	ctx.eq(duzun.description, "第十轮开始时，你获得此技能", "Duzun uses the requested description")
	ctx.eq(catalog.heroes("gusha", "gusha_demon_venerables").size(), 1, "demon chapter")
	for seats in [5, 8]:
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(20261025, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 2, "hero_id": "honglian_mozun"}], "lord_seat_id": 1}), "opening")
		ctx.eq(session.store.player(2).max_health, 3, "base max")
		ctx.eq(session.store.player(2).health, 3, "base health")
		ctx.eq(session.store.player(2).hero_runtime.fortune, 9, "fortune9")
		ctx.eq(session.store.player(2).faction_id, &"honglian", "faction")
		ctx.check(not session.store.player(2).hero_runtime.skills.has("huiwu"), "Huiwu locked")
		ctx.check(not session.store.player(2).hero_runtime.skills.has("zhouli"), "Zhouli locked")
		var islands := _h_islands(session, 3)
		for observer in [1, 2, -2]:
			var view := Observe.build(session.kernel, observer)
			ctx.eq(view.players.filter(func(row): return row.seat_id == 2)[0].island_count, 3, "public count")
			ctx.check(not str(view).contains("authoritative_card_ids"), "no authoritative hidden IDs")
			for event in Projector.project(session.kernel, session.journal.events, observer).events:
				if event.type == "ZONE_MOVE" and event.payload.get("target_zone_id", "") == str(session.kernel.honglian.island_zone(2)):
					ctx.check(not event.payload.has("card_ids"), "island faces remain hidden")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _h_round() -> void:
	ctx.begin_test("global ninth-round opening before first turn; camp-only targets and gradual weights")
	var session := _h()
	var owner: RefCounted = session.store.player(2)
	ctx.eq(owner.hero_runtime.mingjie_weights, [40, 35, 25], "nonuniform base")
	for number in range(1, 9):
		session.state.story_runtime = {"round": number, "remaining": []}
		session.kernel.honglian.round_end(session.kernel)
		ctx.eq(owner.hero_runtime.mingjie_weights, [40 - 2 * number, 35, 25 + 2 * number], "two percentage points per round")
		session.kernel.honglian.round_end(session.kernel)
		ctx.eq(owner.hero_runtime.mingjie_weights[2], 25 + 2 * number, "idempotent end")
	session.kernel.start_turn(1)
	if _until(session, "honglian_mingjia"):
		ctx.eq(session.state.story_runtime.round, 9, "round9 already started")
		ctx.eq(session.state.pending_request.target_candidates, [3], "same camp rebel despite different faction")
		ctx.check(not session.state.pending_request.can_pass, "mandatory locked trigger")
		ctx.eq(session.journal.events.filter(func(e): return e.type == "TURN_STARTED").size(), 0, "before first turn starts")
		_snapshot(session)
		_answer(session, {"targets": [3]})
		# Stop as soon as the mandatory chain is committed.
		for _i in range(4): session.kernel.step_once()
		ctx.check(owner.hero_runtime.mingjia_done, "Mingjia committed")
		for seat in [2, 3]:
			session.kernel.set_chained(seat, false)
			ctx.check(session.store.player(seat).has_flag(Enums.StateFlag.CHAINED), "permanent chain cannot be cleared")
		_snapshot(session)
	session.close()
	# No ally: still apply the owner's chain, without an impossible request.
	session = _h(5)
	session.kernel.honglian.push(session.kernel, "mingjia", 5)
	_drain(session)
	ctx.check(session.store.player(5).hero_runtime.mingjia_locked, "lone spy chain")
	ctx.check(not session.kernel.honglian.same_camp(session.kernel, 5, 2), "spy independent")
	session.close()
	ctx.end_test()

func _h_chunqiu() -> void:
	ctx.begin_test("Chunqiu before rescue: previous positive health, post-cost fortune draws, decline and zero")
	var session := _h()
	session.store.player(2).health = 1
	session.kernel.start_damage(4, 2, 3, Cards.DamageAttribute.NORMAL, &"fixture", -1)
	if _until(session, "honglian_chunqiu"):
		ctx.eq(session.store.player(2).health, -2, "overkill keeps negative hp")
		_snapshot(session)
		_answer(session, {"option": "气运-1，恢复并摸牌"})
		_drain(session)
		ctx.eq(session.store.player(2).health, 1, "restores actual previous1")
		ctx.eq(session.store.player(2).hero_runtime.fortune, 8, "cost first")
		ctx.eq(session.kernel.hand_count(2), 8, "draw8")
		ctx.check(not session.store.player(2).dying, "dying cleared")
		_snapshot(session)
	session.close()
	for fortune in [1, 0]:
		session = _h()
		session.store.player(2).hero_runtime.fortune = fortune
		session.kernel.start_damage(4, 2, 4, Cards.DamageAttribute.NORMAL, &"fixture", -1)
		if fortune == 1 and _until(session, "honglian_chunqiu"): _answer(session, {"option": "气运-1，恢复并摸牌"})
		_drain(session)
		ctx.eq(session.store.player(2).alive, fortune == 1, "one fortune can restore; zero cannot")
		ctx.eq(session.kernel.hand_count(2), 0, "last fortune draws0")
		session.close()
	session = _h()
	session.kernel.start_damage(4, 2, 4, Cards.DamageAttribute.NORMAL, &"fixture", -1)
	if _until(session, "honglian_chunqiu"): _answer(session, {"option": "pass"})
	_drain(session)
	ctx.check(not session.store.player(2).alive, "may decline")
	ctx.eq(session.store.player(2).hero_runtime.fortune, 9, "decline spends nothing")
	session.close()
	ctx.end_test()

func _h_shilian() -> void:
	ctx.begin_test("Shilian real judgments, acquire through third red, reset next preparation, islands and tenth-round awakening")
	var session := _h()
	for _attempt in range(2):
		var deck: RefCounted = session.store.zone(Zones.MAIN_DECK)
		var hearts: Array = deck.card_ids.filter(func(id): return session.store.card(int(id)).suit == Cards.Suit.HEART).slice(0, 3)
		var others: Array = deck.card_ids.filter(func(id): return session.store.card(int(id)).suit == Cards.Suit.SPADE).slice(0, 2)
		var order: Array = [hearts[0], others[0], hearts[1], others[1], hearts[2]]
		for id in order: deck.card_ids.erase(id)
		deck.card_ids.assign(order + deck.card_ids)
		var before: int = session.kernel.hand_count(2)
		session.kernel.honglian.push(session.kernel, "shilian", 2)
		if _until(session, "honglian_shilian"):
			_snapshot(session)
			_answer(session, {"option": "开始石莲判定"})
			_drain(session)
		ctx.eq(session.kernel.hand_count(2), before + 5, "gains5 including third heart")
		for id in order: ctx.eq(session.store.card(int(id)).current_zone_id, Zones.hand(2), "judgment acquired")
	var reds: Array = session.kernel.honglian.red_hand(session.kernel, 2).slice(0, 2)
	session.kernel.honglian.push(session.kernel, "islands", 2)
	if _until(session, "honglian_islands"):
		ctx.check(session.state.pending_request.card_candidates.all(func(id): return session.store.card(int(id)).suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]), "red hand only")
		_answer(session, {"card_ids": reds})
		_drain(session)
	reds.sort()
	ctx.eq(session.zones.cards_in(session.kernel.honglian.island_zone(2)), reds, "face-down real islands")
	_h_awaken(session)
	ctx.check(session.store.player(2).hero_runtime.skills.has("zhouli"), "Zhouli acquired")
	ctx.check(session.store.player(2).hero_runtime.skills.has("guangyin"), "Guangyin acquired")
	ctx.check(not session.store.player(2).hero_runtime.skills.has("shilian"), "Shilian lost")
	ctx.check(session.state.frames.is_empty(), "no Mingjie from round10")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_shilian_colors(suits: Array, restore_at: String = "") -> void:
	ctx.begin_test("Shilian stops exactly on third red, including diamonds: " + str(suits) + " " + restore_at)
	var session := _h()
	for _attempt in range(2):
		var deck: RefCounted = session.store.zone(Zones.MAIN_DECK)
		var order: Array = []
		for suit in suits:
			var candidates: Array = deck.card_ids.filter(func(id): return session.store.card(int(id)).suit == suit and not order.has(id))
			ctx.check(not candidates.is_empty(), "suit fixture exists")
			if candidates.is_empty(): break
			order.append(candidates[0])
		for id in order: deck.card_ids.erase(id)
		var next_card := int(deck.card_ids[0])
		deck.card_ids.assign(order + deck.card_ids)
		var before: int = session.kernel.hand_count(2)
		var event_start: int = session.journal.events.size()
		session.kernel.honglian.push(session.kernel, "shilian", 2)
		if _until(session, "honglian_shilian"): _answer(session, {"option": "开始石莲判定"})
		var restored_once := false
		for _i in range(500):
			if session.state.frames.is_empty(): break
			var top: RefCounted = session.kernel.stack.top()
			if not restored_once and restore_at != "" and top.kind_token() == "HONGLIAN" and int(top.local.get("hearts", 0)) == 2:
				var ready: bool = (restore_at == "before_third" and top.step_cursor == 1) or (restore_at == "third_result" and top.step_cursor == 2 and top.local.has("judgment_result"))
				if ready:
					var restored := Full.restore(Full.export_session(session))
					ctx.check(restored.ok, "restore at third red boundary: " + str(restored.get("error", "")))
					if restored.ok:
						session.close()
						session = restored.session
					restored_once = true
			var result: RefCounted = session.kernel.step_once()
			ctx.check(result.status != &"ERROR", "Stone Lotus advance: " + result.message)
			if result.status == &"ERROR": break
			if session.state.pending_request != null: _auto_answer(session)
		if restore_at != "": ctx.check(restored_once, "restore boundary reached")
		ctx.check(session.state.frames.is_empty(), "Stone Lotus completed")
		ctx.eq(session.kernel.hand_count(2), before + order.size(), "only cards through third red acquired")
		for id in order: ctx.eq(session.store.card(int(id)).current_zone_id, Zones.hand(2), "including third red acquired")
		ctx.eq(session.zones.cards_in(Zones.MAIN_DECK)[0], next_card, "next card untouched after third red")
		var events: Array = session.journal.events.slice(event_start)
		ctx.eq(events.filter(func(e): return e.get("action", "") == "judgment_revealed").size(), order.size(), "no extra judgment revealed")
		var counted: Array = events.filter(func(e): return e.get("action", "") == "honglian_shilian_judged")
		ctx.eq(counted.size(), order.size(), "each judgment counted once")
		ctx.eq(counted[-1].hearts, 3, "both red suits count toward stop")
		var projected := Projector.project(session.kernel, events, 1)
		var public_counts: Array = projected.events.filter(func(e): return e.payload.get("action", "") == "honglian_shilian_judged")
		ctx.eq(public_counts[-1].payload.hearts, 3, "public projection includes final red count")
		var log := BattleLogH.new(Observe.build(session.kernel, 1), {})
		ctx.check(log.line(public_counts[-1]).contains("3张红色牌"), "battle log counts both red suits")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_chain_awaken() -> void:
	ctx.begin_test("Mingjie conduction death awakens Huiwu; unrelated cause does not; persistent chain resets")
	for correct_cause in [true, false]:
		var session := _h()
		for seat in [2, 3]:
			var p: RefCounted = session.store.player(seat)
			p.hero_runtime["mingjia_locked"] = true
			if not p.hero_runtime.has("bonus"): p.hero_runtime["bonus"] = []
			session.kernel.set_chained(seat, true)
		session.store.player(3).health = 1
		session.kernel.start_damage(2, 2, 2, Cards.DamageAttribute.THUNDER, &"honglian_mingjie" if correct_cause else &"fixture", -1)
		_drain(session)
		ctx.check(not session.store.player(3).alive, "ally killed by actual chain")
		ctx.eq(session.store.player(2).hero_runtime.huiwu_awakened, correct_cause, "correct damage origin only")
		ctx.check(session.store.player(2).has_flag(Enums.StateFlag.CHAINED), "owner stays permanently chained")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _h_huiwu() -> void:
	ctx.begin_test("Huiwu records counts, restores draw/discard/health, repeated no-op and overwrite")
	var session := _h()
	_h_huiwu_awaken(session)
	for _i in range(3): _give(session, 2, &"sha")
	session.kernel.honglian.push(session.kernel, "huiwu", 2)
	if _until(session, "honglian_huiwu"): _answer(session, {"option": "记录当前状态"})
	_drain(session)
	ctx.eq(session.store.player(2).hero_runtime.huiwu_record, {"hand": 3, "health": 3}, "record values")
	var removed: Array = session.zones.cards_in(Zones.hand(2)).slice(0, 2)
	session.kernel.send_to_discard(removed, &"fixture")
	session.store.player(2).health = 1
	session.kernel.honglian.push(session.kernel, "huiwu", 2)
	if _until(session, "honglian_huiwu"):
		_snapshot(session)
		_answer(session, {"option": "恢复上次记录"})
	_drain(session)
	ctx.eq(session.kernel.hand_count(2), 3, "refill count")
	ctx.eq(session.store.player(2).health, 3, "restore hp")
	_give(session, 2, &"shan")
	session.kernel.honglian.push(session.kernel, "huiwu", 2)
	if _until(session, "honglian_huiwu"): _answer(session, {"option": "恢复上次记录"})
	if _until(session, "honglian_huiwu_discard"):
		_snapshot(session)
		_answer(session, {"card_ids": session.state.pending_request.card_candidates.slice(0, 1)})
	_drain(session)
	ctx.eq(session.kernel.hand_count(2), 3, "owner chooses excess discard")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_zhouli() -> void:
	ctx.begin_test("Zhouli real island cost, 2x draw, camp discard and exactly next acquisition per character")
	var session := _h()
	_h_awaken(session)
	var islands := _h_islands(session, 2)
	_give(session, 2, &"shan")
	var ally := _give(session, 3, &"shan")
	var enemy := _give(session, 4, &"shan")
	session.kernel.honglian.push(session.kernel, "zhouli", 2)
	if _until(session, "honglian_zhouli_islands"):
		var owner_view := Observe.build(session.kernel, 2)
		ctx.eq(owner_view.pending_request.context.private_faces.size(), 2, "owner sees island choices")
		ctx.check(not Observe.build(session.kernel, 1).pending_request.has("context"), "opponent sees no island faces")
		_snapshot(session)
		_answer(session, {"card_ids": islands})
	if _until(session, "honglian_zhouli_target"): _answer(session, {"targets": [3]})
	if _until(session, "honglian_zhouli_name"):
		ctx.check(session.state.pending_request.options.has("shan"), "name from catalog")
		_snapshot(session)
		_answer(session, {"option": "shan"})
	_drain(session)
	ctx.eq(session.zones.cards_in(session.kernel.honglian.island_zone(2)).size(), 0, "cost committed")
	for seat in [2, 3]: ctx.eq(session.kernel.hand_card_ids_of_definition(seat, &"shan").size(), 0, "both same-camp hands cleared")
	ctx.eq(session.store.card(enemy).current_zone_id, Zones.hand(4), "other camp unaffected")
	ctx.eq(session.store.card(ally).current_zone_id, Zones.DISCARD_PILE, "ally discarded")
	var next := _give(session, 3, &"shan")
	ctx.eq(session.store.card(next).current_zone_id, Zones.DISCARD_PILE, "next acquisition discarded")
	var later := _give(session, 3, &"shan")
	ctx.eq(session.store.card(later).current_zone_id, Zones.hand(3), "following acquisition retained")
	ctx.check(session.store.player(2).hero_runtime.zhouli_pending.has("shan"), "each character independent pending")
	var deck: Array = session.zones.cards_in(Zones.MAIN_DECK)
	var before_shuffle: int = deck.filter(func(id): return session.kernel.instance_definition_id(id) == &"shan")[0]
	deck.erase(before_shuffle)
	var discard: Array = session.zones.cards_in(Zones.DISCARD_PILE)
	discard.erase(ally)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.MAIN_DECK, Zones.hand(5), deck, &"fixture")).ok, "leave one Shan before reshuffle")
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.DISCARD_PILE, Zones.hand(5), discard, &"fixture")).ok, "leave one Shan after reshuffle")
	var draw: RefCounted = session.zones.draw_cards(2, 2, &"draw_phase")
	ctx.eq(Array(draw.drawn_card_ids), [before_shuffle, ally], "draw spans both sides of a reshuffle without redrawing the first card")
	ctx.eq(session.store.card(before_shuffle).current_zone_id, Zones.DISCARD_PILE, "first drawn Shan discarded")
	ctx.eq(session.store.card(ally).current_zone_id, Zones.DISCARD_PILE, "Shan drawn after reshuffle also discarded")
	ctx.eq(session.kernel.hand_card_ids_of_definition(2, &"shan").size(), 0, "none of the matching cards from this draw stays in hand")
	ctx.check(not session.store.player(2).hero_runtime.zhouli_pending.has("shan"), "one draw consumes the mark once")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_duzun() -> void:
	ctx.begin_test("Duzun gains distance and response effects at the global tenth-round opening")
	var session := _h()
	session.state.story_runtime = {"round": 9, "remaining": []}
	var snatch := _give(session, 2, &"shunshouqianyang")
	_give(session, 4, &"shan")
	ctx.check(not session.kernel.fairy.has_skill(session.kernel, 2, "duzun"), "Duzun is locked in round 9")
	ctx.check(session.kernel.action_validator().validate_use(2, snatch, [4]) != "", "distance 2 still blocks Snatch")
	_give(session, 3, &"shan")
	_use(session, 2, &"sha", [3])
	if _until(session, "slash_target_response"):
		ctx.eq(session.state.pending_request.seat_id, 3, "target can respond before awakening")
	_drain(session)
	_snapshot(session)
	session.kernel.start_turn(1)
	session.kernel.step_once()
	ctx.eq(session.state.story_runtime.round, 10, "first seat opened global round 10")
	ctx.check(session.kernel.fairy.has_skill(session.kernel, 2, "duzun"), "Duzun gained before the owner's turn")
	ctx.check(session.store.player(2).hero_runtime.skills.has("shilian"), "Shilian still waits for the owner's turn")
	ctx.check(session.kernel.action_validator().validate_use(2, snatch, [4]) == "", "distance 2 no longer blocks Snatch")
	session.kernel.honglian.round_start(session.kernel, 10)
	var events: Array = session.journal.events.filter(func(e): return e.get("action") == "honglian_duzun_awakened")
	ctx.eq(events.size(), 1, "awakening is recorded once")
	ctx.eq(session.journal.events.filter(func(e): return e.type == "TURN_STARTED").size(), 0, "awakening precedes the first turn")
	_snapshot(session)
	session.close()
	ctx.end_test()
	ctx.begin_test("Awakened Duzun is unrespondable and respects armor; Chunqiu fortune sets hand limit")
	session = _h(2, [{"seat_id": 4, "hero_id": "fangfei_xianzi"}])
	_h_awaken(session)
	var tengjia_card := _give(session, 4, &"tengjia")
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(4), Zones.equipment(4), [tengjia_card], &"fixture")).ok, "equip tengjia")
	var before: int = session.store.player(4).health
	_use(session, 2, &"sha", [4])
	_drain(session)
	ctx.eq(session.store.player(4).health, before, "Tengjia prevents normal slash without penetration")
	session.close()
	session = _h(2)
	_h_awaken(session)
	_give(session, 4, &"shan")
	before = session.store.player(4).health
	_use(session, 2, &"sha", [4])
	_drain(session)
	ctx.eq(session.store.player(4).health, before - 1, "unrespondable normal slash deals damage to plain target")
	ctx.eq(session.journal.events.filter(func(e): return e.type == "SLASH_DODGED").size(), 0, "target cannot dodge")
	ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 2), session.store.player(2).health + 9, "Chunqiu hand limit is health + fortune(9)")
	session.store.player(2).hero_runtime.fortune = 7
	ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 2), session.store.player(2).health + 7, "Chunqiu hand limit scales with fortune(7)")
	var id := _give(session, 2, &"shunshouqianyang")
	ctx.check(session.kernel.action_validator().validate_use(2, id, [4]) == "", "distance2 Snatch legal")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_guangyin(earlier: bool) -> void:
	ctx.begin_test("Guangyin nested extra turn returns original phase; earlier=" + str(earlier))
	var session := _h(3)
	_h_awaken(session, 3)
	var target := 4 if earlier else 2
	if earlier:
		session.store.player(target).alive = false
		session.store.player(target).health = 0
		session.store.player(target).set_flag(Enums.StateFlag.DEAD, true)
	var before: Dictionary = session.state.turn.to_dict()
	var round_before: Dictionary = session.state.story_runtime.duplicate(true)
	session.kernel.honglian.push(session.kernel, "guangyin", 3)
	if _until(session, "honglian_guangyin"): _answer(session, {"option": "前有古人" if earlier else "后有来者"})
	if _until(session, "honglian_guangyin_target"):
		ctx.check(session.state.pending_request.target_candidates.has(target), "numbered seat eligibility")
		_answer(session, {"targets": [target]})
	# Step only until the extra turn reaches play, then independently save/load it.
	for _i in range(500):
		if session.state.pending_request != null:
			if session.state.pending_request.kind == Enums.ChoiceKind.CHOOSE_ACTION and session.state.pending_request.seat_id == target: break
			_auto_answer(session)
		else: session.kernel.step_once()
	ctx.eq(session.state.turn.turn_seat_id, target, "extra-turn owner")
	ctx.eq(session.store.player(target).health, session.store.player(target).max_health, "full health when temporarily returned")
	ctx.eq(session.kernel.hand_count(target), 2, "normal draw phase draws2")
	_snapshot(session)
	_drain(session)
	ctx.eq(session.state.turn.to_dict(), before, "outer turn state restored exactly")
	ctx.eq(session.state.story_runtime.round, round_before.round, "extra turn preserves round number")
	ctx.eq(session.state.story_runtime.remaining, round_before.remaining, "extra turn preserves round participants")
	ctx.check(int(session.state.story_runtime.honglian_turn_serial) > int(before.turn_number), "extra turns retain monotonic serial")
	ctx.eq(session.store.player(target).alive, not earlier, "temporary owner dies after complete turn")
	ctx.eq(session.kernel.pending_next_turn_from_seat, -1, "extra never schedules normal next")
	ctx.eq(session.store.player(3).hero_runtime.guangyin_used, ["earlier" if earlier else "later"], "one segment used")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_ai() -> void:
	ctx.begin_test("normal/hard AI legal skill choices and no hidden hand dependency")
	var session := _h()
	session.kernel.honglian.push(session.kernel, "shilian", 2)
	if _until(session, "honglian_shilian"):
		for level in ["normal", "hard"]:
			var ai := AI.new()
			ai.configure(level, 21)
			var view := Observe.build(session.kernel, 2)
			var decision: Dictionary = ai.choose(view, view.pending_request)
			ctx.check(decision.ok, "AI decision")
			ctx.eq(decision.payload.option, "开始石莲判定", "AI chooses Stone Lotus")
	session.state.frames.clear()
	session.state.pending_request = null
	_h_huiwu_awaken(session)
	session.store.player(2).hero_runtime.huiwu_record = {"health": 3, "hand": 0}
	session.store.player(2).max_health = 2
	session.store.player(2).health = 2
	var view := Observe.build(session.kernel, 2)
	var ai := AI.new()
	ai.configure("hard")
	ctx.check(ai._action_score({"name": "huiwu"}, view, {}) < 0, "no endless restore beyond reduced max health")
	view.players.filter(func(p): return p.seat_id == 2)[0].hero_runtime.huiwu_record.hand = 9
	view.main_deck_count = 0
	view.discard_pile_count = 0
	ctx.check(ai._action_score({"name": "huiwu"}, view, {}) < 0, "no endless restore when both decks empty")
	var protected_view := view.duplicate(true)
	protected_view.round = 1
	var enemy: Dictionary = protected_view.players.filter(func(p): return p.seat_id == 4)[0]
	enemy.hero_runtime = {"skills": ["qinggui_guanghuan", "zunya"], "zunya_round": 1}
	enemy.equipment = [{"definition_id": "tengjia"}]
	ctx.check(ai._is_target_card_protected(4, protected_view), "AI respects target aura without penetration")
	ctx.eq(ai._predict_slash_damage({"definition_id": "sha", "card_id": -1}, 4, protected_view, false), 0, "normal Slash damage is 0 when protected")
	protected_view.round = 2
	enemy.hero_runtime = {"skills": []}
	ctx.eq(ai._predict_slash_damage({"definition_id": "sha", "card_id": -1}, 4, protected_view, false), 0, "normal Slash blocked by Tengjia in AI")
	ctx.eq(ai._predict_slash_damage({"definition_id": "huosha", "card_id": -1}, 4, protected_view, true), 3, "fire vulnerability and wine still apply")
	session.close()
	ctx.end_test()

func _h_legacy() -> void:
	ctx.begin_test("exact previous catalog fingerprints retain old saves")
	var session := _make("qihai_laozu", 2)
	var saved := Full.export_session(session)
	for sha in Full.PRE_HONGLIAN_CATALOG_SHAS:
		saved.content_fingerprint["res://data/heroes/original_catalog.json"] = sha
		var restored := Full.restore(saved)
		ctx.check(restored.ok, "prior Qihai content save restored " + str(restored.get("error", "")))
		if restored.ok: restored.session.close()
	session.close()
	session = _h()
	var snatch := _give(session, 2, &"shunshouqianyang")
	_give(session, 4, &"shan")
	session.store.player(2).hero_runtime.skills.insert(2, "duzun")
	var play := PlayH.new()
	play.local = {"seat_id": 2}
	session.kernel.push_frame(play)
	session.advance()
	ctx.check(session.state.pending_request.actions.any(func(a): return a.get("card_id") == snatch and a.get("targets", []).has(4)), "legacy play request lists the distant target")
	saved = Full.export_session(session)
	saved.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_DUZUN_AWAKENING_CATALOG_SHAS[0]
	var restored := Full.restore(saved)
	ctx.check(restored.ok, "prior Duzun content save restored " + str(restored.get("error", "")))
	if restored.ok:
		ctx.check(not restored.session.kernel.fairy.has_skill(restored.session.kernel, 2, "duzun"), "legacy save removes Duzun before round 10")
		ctx.check(not restored.session.state.pending_request.actions.any(func(a): return a.get("card_id") == snatch and a.get("targets", []).has(4)), "legacy play request drops the distant target")
		restored.session.close()
	session.close()
	ctx.end_test()

func _h_matches() -> void:
	ctx.begin_test("seeded normal/hard games with formal Honglian, bounded progress")
	for level in ["normal", "hard"]:
		var session := _h()
		session.state.frames.clear()
		session.kernel.start_turn(1)
		var ai := AI.new()
		ai.configure(level, 7)
		for _i in range(2000):
			var advanced: RefCounted = session.advance()
			ctx.check(advanced.status != &"ERROR", "legal progression " + advanced.message)
			if advanced.status in [&"ERROR", &"FINISHED"]: break
			if session.state.pending_request == null: continue
			var seat: int = session.state.pending_request.seat_id
			var view := Observe.build(session.kernel, seat)
			var decision: Dictionary = ai.choose(view, view.pending_request)
			ctx.check(decision.ok, "AI legal output " + str(decision))
			if not decision.ok: break
			var accepted: RefCounted = session.submit_decision(seat, Codec.encode(view.pending_request, decision.payload))
			ctx.check(accepted.accepted, "AI accepted " + accepted.message)
			if not accepted.accepted: break
		ctx.check(session.kernel.finished or int(session.state.turn.turn_number) > 10, "game makes progress")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _h_duzun_tricks() -> void:
	ctx.begin_test("Duzun unrespondable tricks, no penetration of Siming or Huijian")
	var session := _h(2, [{"seat_id": 4, "hero_id": "jiantian_tazhu"}])
	_h_awaken(session)
	var before: int = session.store.player(4).max_health
	_use(session, 2, &"shunshouqianyang", [4])
	if _until(session, "effect_snatch_pick"):
		_snapshot(session)
		_answer(session, {"option": "card:10007"})
	_drain(session)
	ctx.eq(session.store.card(10007).current_zone_id, Zones.treasure(4), "Snatch does not pierce Siming")
	ctx.eq(session.store.player(4).max_health, before - 1, "Siming reduces max health by 1 to protect tower")
	session.close()
	session = _h(2, [{"seat_id": 4, "hero_id": "boqing"}])
	_h_awaken(session)
	var delayed := _give(session, 2, &"lebusishu")
	var legal: Array = session.kernel.action_validator().legal_targets(2, delayed, Enums.ActionKind.USE_CARD)
	ctx.check(not legal.has(4), "Duzun does not pierce Huijian target immunity")
	var problem: String = session.kernel.action_validator().validate_use(2, delayed, [4])
	ctx.check(problem.contains("始终免疫「乐不思蜀」"), "Duzun validate_use rejects targeting Huijian")
	session.close()
	ctx.end_test()


func _h_duzun_wugufengdeng() -> void:
	ctx.begin_test("Duzun wugufengdeng correctly reveals cards and all players draw")
	var session := _h(2)
	_h_awaken(session)
	var hands_before: Dictionary = {}
	for seat in session.state.alive_seat_id_list():
		hands_before[seat] = session.kernel.hand_count(seat)
	_use(session, 2, &"wugufengdeng", session.state.alive_seat_id_list())
	_drain(session)
	for seat in session.state.alive_seat_id_list():
		ctx.eq(session.kernel.hand_count(seat), hands_before[seat] + 1, "seat %d drew one card from wugufengdeng" % seat)
	var closed_events: Array = session.journal.events.filter(func(e): return e.get("action", "") == "transient_pool_closed")
	ctx.check(not closed_events.is_empty(), "transient pool closed after wugufengdeng")
	session.close()
	ctx.end_test()
func _h_mingjie_replay() -> void:
	ctx.begin_test("Mingjie one seeded draw, same future after independent restore, real begin hook and tenth-round cutoff")
	var seen := {}
	for seed_value in range(1, 16):
		var session := _h()
		session.rng.initialize(seed_value)
		session.store.player(2).health = 12
		session.store.player(2).max_health = 12
		session.kernel.honglian.push(session.kernel, "mingjie", 2)
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "restore random pending frame")
		var calls: int = session.rng.get_call_count()
		_drain(session)
		var amount: int = 12 - session.store.player(2).health
		ctx.check(amount in range(1, 4), "one to three thunder damage")
		seen[amount] = true
		ctx.eq(session.rng.get_call_count(), calls + 1, "one authoritative RNG call")
		if restored.ok:
			_drain(restored.session)
			ctx.eq(Full.summaries(restored.session), Full.summaries(session), "same random outcome, logs and RNG")
			restored.session.close()
		session.close()
	ctx.eq(seen.size(), 3, "all damage magnitudes sampled")
	for number in [9, 10]:
		var session := _h()
		session.store.player(2).max_health = 12
		session.store.player(2).health = 12
		session.state.story_runtime = {"round": number, "remaining": [2, 3]}
		session.kernel.start_turn(2)
		for _i in range(500):
			if session.state.pending_request != null:
				if session.state.pending_request.kind == Enums.ChoiceKind.CHOOSE_ACTION: break
				_auto_answer(session)
			else: session.kernel.step_once()
		var events: Array = session.journal.events.filter(func(e): return e.get("action", "") == "honglian_mingjie")
		ctx.eq(events.size(), 1 if number == 9 else 0, "turn-start damage through round9 only")
		if number == 9:
			var used: Dictionary = events[0]
			var turn_events: Array = session.journal.events.filter(func(e): return e.type == "TURN_STARTED")
			ctx.check(int(turn_events[0].seq) < int(used.seq), "actual turn starts before its Mingjie")
		else: ctx.check(session.store.player(2).hero_runtime.shilian_awakened, "round10 turn auto-awakens")
		session.close()
	ctx.end_test()

func _h_action_contract() -> void:
	ctx.begin_test("play-stage activation contract, forged costs and cancellation consume nothing")
	var session := _h()
	_h_awaken(session)
	_h_huiwu_awaken(session)
	_h_islands(session, 1)
	var play := PlayH.new()
	play.local = {"seat_id": 2}
	session.kernel.push_frame(play)
	session.advance()
	var view := Observe.build(session.kernel, 2)
	ctx.check(view.pending_request.actions.any(func(a): return a.name == "huiwu"), "Huiwu offered in play")
	ctx.check(view.pending_request.actions.any(func(a): return a.name == "zhouli"), "Zhouli offered with islands")
	var denied: RefCounted = session.submit_decision(2, Codec.encode(view.pending_request, {"action_kind": "zhouli", "targets": [3]}))
	ctx.check(not denied.accepted, "cannot smuggle target before cost")
	_answer(session, {"action_kind": "zhouli"})
	if _until(session, "honglian_zhouli_islands"):
		var before: Array = session.zones.cards_in(session.kernel.honglian.island_zone(2))
		_answer(session, {"pass": true})
		session.advance()
		ctx.eq(session.zones.cards_in(session.kernel.honglian.island_zone(2)), before, "cancel keeps islands")
		ctx.eq(session.state.pending_request.kind, Enums.ChoiceKind.CHOOSE_ACTION, "returns to play")
	ctx.check(session.store.player(2).hero_runtime.huiwu_record.is_empty(), "unrelated skill unused")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _h_corrupt_save() -> void:
	ctx.begin_test("reject corrupt fortune, chain, name marks, frame operation and extra-turn context")
	var session := _h()
	session.kernel.honglian.push(session.kernel, "shilian", 2)
	if _until(session, "honglian_shilian"):
		var saved := Full.export_session(session)
		for key in ["fortune", "mingjie_weights", "zhouli_pending", "mingjia_locked"]:
			var damaged: Dictionary = saved.duplicate(true)
			damaged.rule.players["2"].hero_runtime[key] = {"fortune": -1, "mingjie_weights": [40, 35, 30], "zhouli_pending": ["made_up_card"], "mingjia_locked": "true"}[key]
			var denied := Full.restore(damaged)
			ctx.check(not denied.ok, "reject " + key)
			if denied.ok: denied.session.close()
		var damaged: Dictionary = saved.duplicate(true)
		for row in damaged.runtime.objects:
			if row.type == "HONGLIAN": row.fields.local.operation = "made_up_skill"
		var denied := Full.restore(damaged)
		ctx.check(not denied.ok, "reject unknown frame operation")
		if denied.ok: denied.session.close()
	session.close()
	ctx.end_test()
