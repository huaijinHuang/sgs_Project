extends "res://tools/headless/run_jiantian_tests.gd"

const PlayW = preload("res://src/rules/turns/play_frame.gd")
const PrototypeW = preload("res://src/presentation/prototype/prototype_session.gd")
const ModesW = preload("res://src/data/mode_repository.gd")
const ContractW = preload("res://src/data/contract_skill_pool.gd")
const AiDraftW = preload("res://src/ai/contract_draft.gd")


func _run() -> void:
	ctx.begin_suite("wushuai")
	_progress()
	_yizhi_piles()
	_court()
	_palace()
	_palace_lock()
	_anxu_piles()
	_duel()
	_rescue()
	_legacy()
	_wine()
	_wine_stacking()
	_colors()
	_last_turn()
	_rumeng_yaowei()
	_longzu_interaction()
	_independent()
	_bot_public_modes_and_vision()
	_bot_yaowei_wine_and_no_waste()
	_bot_yaowei_lethal_stack()
	_bot_longting_marked_avoidance()
	_bot_palace_and_nu_counterplay()
	_bot_longxing_alternating_and_zero_dodge()
	_bot_jimo_and_team_win_discipline()
	_bot_contract_draft_and_mingge_nu()
	_wu_matches()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)


func _wu(value: int = 10, extra: Array = []) -> RefCounted:
	var s := _make("wushuai", 2, extra)
	s.state.turn.begin_turn(2, 4)
	s.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	s.kernel.wushuai.gain(s.kernel, 2, value - 10)
	return s


func _accept(s: RefCounted, reason: String) -> void:
	if _until(s, "wu_" + reason):
		_snapshot(s)
		_answer(s, {"option": s.state.pending_request.options[0]})


func _progress() -> void:
	ctx.begin_test("龙命、异志与跨阈值解锁")
	var s := _wu()
	var p: RefCounted = s.store.player(2)
	ctx.eq([p.health, p.max_health, str(p.faction_id), p.hero_runtime.skills], [8, 8, "tianting", ["longming"]], "opening")
	s.zones.draw_cards(2, 3, &"test_batch")
	ctx.eq(p.hero_runtime.daoxin, 20, "one batch")
	s.kernel.start_damage(1, 2, 2, Cards.DamageAttribute.NORMAL, &"test")
	_accept(s, "yizhi")
	_drain(s)
	ctx.eq(p.hero_runtime.daoxin, 35, "damage once plus received club")
	var id: int = p.hero_runtime.yizhi_ids[0]
	ctx.eq(s.store.card(id).definition_id, &"jiu", "club becomes wine")
	ctx.check(not Observe.build(s.kernel, 1).players[1].hero_runtime.has("yizhi_ids"), "private face")
	_snapshot(s)
	s.state.story_runtime.remaining = []
	s.kernel.honglian.round_end(s.kernel)
	s.kernel.honglian.round_end(s.kernel)
	ctx.eq(p.hero_runtime.daoxin, 40, "once per round, treasure not hand gain")
	s.kernel.wushuai.gain(s.kernel, 2, 100)
	ctx.eq(p.hero_runtime.daoxin, 99, "cap")
	ctx.eq(p.hero_runtime.skills, ["longming", "yizhi", "yaowei", "zedao", "anxu", "longxing", "jimo"], "unlocks")
	_snapshot(s)
	s.close()
	ctx.end_test()


func _yizhi_piles() -> void:
	ctx.begin_test("异志从主牌堆和弃牌堆随机取梅花")
	var s := _wu(25)
	var k: RefCounted = s.kernel
	var deck_clubs: Array = k.wushuai.candidates(k, "yizhi")
	var discarded: int = deck_clubs.pop_back()
	ctx.check(k.send_to_discard([discarded], &"test_fixture").ok, "put a club in discard")
	ctx.eq(k.wushuai.candidates(k, "yizhi"), deck_clubs + [discarded], "clubs from both piles qualify together")
	ctx.check(k.fairy.move_to_hand(k, 4, deck_clubs, &"test_fixture"), "remove all draw-pile clubs")
	var old := Full.export_session(s)
	old.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_YIZHI_DISCARD_CATALOG_SHAS[0]
	var replay := Full.restore(old, true)
	ctx.check(replay.ok, "restore the pre-change replay")
	if replay.ok:
		var replay_kernel: RefCounted = replay.session.kernel
		ctx.eq(replay_kernel.wushuai.candidates(replay_kernel, "yizhi"), [], "old replay retains its original pool")
		replay.session.close()
	var expanded := Full.export_session(s)
	for catalog_sha in [expanded.content_fingerprint["res://data/heroes/original_catalog.json"], Full.YIZHI_EXPANDED_TEXT_CATALOG_SHAS[0]]:
		expanded.content_fingerprint["res://data/heroes/original_catalog.json"] = catalog_sha
		var expanded_replay := Full.restore(expanded, true)
		ctx.check(expanded_replay.ok, "restore a replay recorded with the expanded pool")
		if expanded_replay.ok:
			var replay_kernel: RefCounted = expanded_replay.session.kernel
			ctx.eq(replay_kernel.wushuai.candidates(replay_kernel, "yizhi"), [discarded], "expanded replay includes the discarded club")
			expanded_replay.session.close()
	var restored := Full.restore(old)
	ctx.check(restored.ok, "load the pre-change save")
	if restored.ok:
		s.close()
		s = restored.session
		k = s.kernel
	k.start_damage(1, 2, 1, Cards.DamageAttribute.NORMAL, &"test")
	_accept(s, "yizhi")
	_drain(s)
	var p: RefCounted = s.store.player(2)
	ctx.eq([p.health, p.hero_runtime.daoxin], [7, 40], "damage and card gain count once")
	ctx.eq(p.hero_runtime.get("yizhi_ids", []), [discarded], "discarded club becomes an exempt wine")
	ctx.eq(s.zones.cards_in(p.hand_zone_id), [discarded], "obtain the discarded club when the draw pile has none")
	ctx.eq(s.store.card(discarded).definition_id, &"jiu", "card is treated as wine")
	s.close()
	ctx.end_test()


func _court() -> void:
	ctx.begin_test("龙庭锁定与标记闪失效")
	var s := _wu(40)
	var k: RefCounted = s.kernel
	k.send_to_discard([10011], &"test_discard")
	ctx.eq(s.store.card(10011).current_zone_id, Zones.treasure(2), "cannot discard")
	var dodge := _give(s, 3, &"shan")
	var before: int = s.store.player(3).health
	_use(s, 2, &"sha", [3])
	_accept(s, "longting")
	if _until(s, "slash_target_response"):
		ctx.check(Observe.build(k, 3).own_hand[0].get("longting_marked", false), "owner sees mark")
		_snapshot(s)
		_answer(s, {"card_ids": [dodge]})
	_drain(s)
	ctx.eq(s.store.player(3).health, before - 1, "marked dodge invalid")
	ctx.eq(s.store.card(dodge).current_zone_id, Zones.DISCARD_PILE, "dodge consumed")
	ctx.eq(s.store.card(10012).current_zone_id, Zones.treasure(2), "converted")
	ctx.eq(s.store.player(2).faction_id, &"longren", "dragon")
	ctx.eq(s.store.player(3).hero_runtime.get("nu", 0), 0, "no retroactive mark")
	_snapshot(s)
	s.close()
	ctx.end_test()


func _palace() -> void:
	ctx.begin_test("龙宫、奴、暗蓄")
	var s := _wu(70)
	s.kernel.start_damage(2, 3, 1, Cards.DamageAttribute.NORMAL, &"test")
	_drain(s)
	ctx.eq(s.store.player(3).hero_runtime.nu, 1, "one mark")
	_use(s, 3, &"sha", [2])
	_accept(s, "palace")
	_drain(s)
	ctx.eq(s.store.player(2).health, 8, "invalid slash")
	ctx.eq(s.store.player(3).hero_runtime.nu, 0, "spent")
	_use(s, 3, &"sha", [2])
	_accept(s, "anxu")
	_drain(s)
	ctx.eq(s.kernel.hand_count(2), 1, "one trick")
	ctx.eq(s.catalog.card_class_of(s.store.card(s.zones.cards_in(Zones.hand(2))[0]).printed_definition_id), Cards.CardClass.TRICK, "trick")
	ctx.eq(s.store.player(2).health, 7, "still damaged")
	s.close()
	ctx.end_test()


func _palace_lock() -> void:
	ctx.begin_test("龙宫不可移动、顺拆候选与旧存档兼容")
	var s := _wu(55)
	var palace: int = s.kernel.wushuai.PALACE
	var treasure := Zones.treasure(2)
	var palace_option := "card:%d" % palace
	for destination in [Zones.DISCARD_PILE, Zones.hand(1), Zones.treasure(1)]:
		var move: RefCounted = s.zones.move_cards(s.kernel.make_move_request(treasure, destination, [palace], &"test_move"))
		ctx.eq(move.moved_card_ids, [], "ordinary movement cannot remove Dragon Palace")
	ctx.eq(s.store.card(palace).current_zone_id, treasure, "Dragon Palace stays in the treasure zone")
	var snatch := _give(s, 1, &"shunshouqianyang")
	var dismantle := _give(s, 1, &"guohechaiqiao")
	var targets_palace := func(action: Dictionary) -> bool:
		return action.get("card_id") in [snatch, dismantle] and action.get("targets") == [2]
	_open_play(s, 1)
	ctx.check(not s.state.pending_request.actions.any(targets_palace), "Dragon Palace alone does not make its holder a Snatch or Dismantle target")
	_drain(s)

	s.kernel.wushuai.legacy_movable_palace = true
	_open_play(s, 1, 5)
	ctx.check(s.state.pending_request.actions.any(targets_palace), "the previous rule targeted a character with only Dragon Palace")
	var old := Full.export_session(s)
	old.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_FIXED_PALACE_CATALOG_SHAS[0]
	var loaded := Full.restore(old)
	ctx.check(loaded.ok, "restore the previous rule's play prompt")
	if loaded.ok:
		ctx.check(not loaded.session.state.pending_request.actions.any(targets_palace), "loading refreshes Snatch and Dismantle targets")
		loaded.session.close()
	_drain(s)

	var other_card := _give(s, 2, &"sha")
	_use(s, 1, &"shunshouqianyang", [2])
	if _until(s, "effect_snatch_pick"):
		ctx.check(s.state.pending_request.options.has(palace_option), "the previous rule offered Dragon Palace")
		old = Full.export_session(s)
		old.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_FIXED_PALACE_CATALOG_SHAS[0]
		var replay := Full.restore(old, true)
		ctx.check(replay.ok, "restore the previous rule's replay")
		if replay.ok:
			_answer(replay.session, {"option": palace_option})
			_drain(replay.session)
			ctx.eq(replay.session.store.card(palace).current_zone_id, Zones.hand(1), "old replay can still take Dragon Palace")
			replay.session.close()
		loaded = Full.restore(old)
		ctx.check(loaded.ok, "load a save paused at the previous rule's card choice")
		if loaded.ok:
			ctx.eq(loaded.session.state.pending_request.options, ["random_hand"], "loading removes Dragon Palace from the choice")
			_answer(loaded.session, {"option": "random_hand"})
			_drain(loaded.session)
			ctx.eq(loaded.session.store.card(other_card).current_zone_id, Zones.hand(1), "Snatch still takes the other card")
			ctx.eq(loaded.session.store.card(palace).current_zone_id, treasure, "loading applies the new Dragon Palace rule")
			loaded.session.close()
	s.close()
	ctx.end_test()


func _anxu_piles() -> void:
	ctx.begin_test("暗蓄从主牌堆和弃牌堆取锦囊")
	var s := _wu(70)
	var k: RefCounted = s.kernel
	var deck_tricks: Array = k.wushuai.candidates(k, "anxu")
	var discarded: int = deck_tricks.pop_back()
	ctx.check(k.send_to_discard([discarded], &"test_fixture").ok, "put a trick in discard")
	ctx.eq(k.wushuai.candidates(k, "anxu"), deck_tricks + [discarded], "tricks from both piles qualify")
	ctx.check(k.fairy.move_to_hand(k, 4, deck_tricks, &"test_fixture"), "remove all draw-pile tricks")
	_use(s, 3, &"sha", [2])
	_accept(s, "anxu")
	_drain(s)
	ctx.eq(s.zones.cards_in(Zones.hand(2)), [discarded], "obtain the discarded trick when the draw pile has none")
	ctx.eq(s.store.player(2).hero_runtime.daoxin, 85, "gain Dao Heart once for the trick and once for damage")
	s.close()
	ctx.end_test()


func _duel() -> void:
	ctx.begin_test("决斗未响应先暗蓄，龙宫能令整张南蛮入侵失效")
	var s := _wu(70)
	_use(s, 3, &"juedou", [2])
	_accept(s, "anxu")
	ctx.eq(s.store.player(2).health, 8, "before damage")
	_drain(s)
	ctx.eq(s.store.player(2).health, 7, "duel damage")
	s.kernel.start_damage(2, 3, 1, Cards.DamageAttribute.NORMAL, &"test")
	_drain(s)
	var health := []
	for seat in range(1, 6): health.append(s.store.player(seat).health)
	_use(s, 3, &"nanmanruqin", [1, 2, 4, 5])
	_accept(s, "palace")
	_drain(s)
	for seat in range(1, 6): ctx.eq(s.store.player(seat).health, health[seat - 1], "whole card invalid")
	s.close()
	ctx.end_test()


func _rescue() -> void:
	ctx.begin_test("异志酒不计上限，拒绝赍殁仍能用酒自救")
	var s := _wu(99)
	var p: RefCounted = s.store.player(2)
	s.kernel.start_damage(1, 2, 1, Cards.DamageAttribute.NORMAL, &"test")
	_accept(s, "yizhi")
	_drain(s)
	var id: int = p.hero_runtime.yizhi_ids[0]
	p.health = 1
	_give(s, 2, &"sha")
	var discard := Discard.new()
	discard.source_seat_id = 2
	s.kernel.push_frame(discard)
	_drain(s)
	ctx.eq(s.kernel.hand_count(2), 2, "wine exempt")
	p.health = 0
	s.kernel.start_dying_if_needed(2, 3)
	if _until(s, "wu_jimo"): _auto_answer(s)
	for i in 5:
		if not _until(s, "rescue_dying"): break
		if s.state.pending_request.seat_id == 2:
			_answer(s, {"card_ids": [id]})
			break
		_auto_answer(s)
	_drain(s)
	ctx.check(p.alive and p.health == 1 and not p.hero_runtime.skills.has("rumeng"), "rescued normally")
	ctx.check(p.hero_runtime.yizhi_ids.is_empty(), "wine leaves hand")
	_snapshot(s)
	s.close()
	ctx.end_test()


func _legacy() -> void:
	ctx.begin_test("旧版场外牌存档补入龙庭和龙宫")
	var s := _make("jiantian_tazhu", 2)
	var old := Full.export_session(s)
	s.close()
	old.content_fingerprint[Full.Content.FAIRY_CARDS_PATH] = Full.PRE_WUSHUAI_CARDS_SHAS[0]
	old.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_WUSHUAI_CATALOG_SHAS[0]
	var supply := "zone:out_of_game:fairy_supply"
	for id in [10011, 10012]:
		old.rule.cards.erase(str(id))
		old.rule.zones[supply].card_ids.erase(id)
	var restored := Full.restore(old)
	ctx.check(restored.ok, "old save: " + str(restored.get("error", "")))
	if restored.ok:
		for id in [10011, 10012]:
			ctx.eq(str(restored.session.store.card(id).current_zone_id), supply, "treasure in supply")
		_snapshot(restored.session)
		restored.session.close()
	ctx.end_test()


func _wine() -> void:
	ctx.begin_test("耀威酒杀获得整批手牌和装备")
	var s := _wu(40)
	var k: RefCounted = s.kernel
	var armor := _give(s, 3, &"zhugeliannu")
	s.zones.move_cards(k.make_move_request(Zones.hand(3), Zones.equipment(3), [armor], &"test"))
	var hand := _give(s, 3, &"sha")
	var wine := _give(s, 2, &"jiu")
	var slash := _give(s, 2, &"sha", Cards.Suit.SPADE)
	k.new_card_use_frame(2, [2], wine)
	_drain(s)
	ctx.check(k.jiu_boost_pending(2), "wine ready")
	var more := _give(s, 2, &"jiu")
	ctx.eq(k.action_validator().validate_use(2, more, [2]), "", "unlimited")
	k.new_card_use_frame(2, [3], slash)
	_accept(s, "yaowei")
	_drain(s)
	for id in [armor, hand]: ctx.eq(s.store.card(id).current_zone_id, Zones.hand(2), "all to hand")
	ctx.eq(s.store.player(2).hero_runtime.daoxin, 85, "two zones counted once")
	s.close()
	ctx.end_test()


func _wine_stacking() -> void:
	ctx.begin_test("耀威连续五张酒累计到下一张杀")
	var s := _wu(40)
	var k: RefCounted = s.kernel
	var wines: Array = k.fairy.cards_of(k, Zones.MAIN_DECK, &"jiu")
	ctx.eq(wines.size(), 5, "five wines")
	ctx.check(k.fairy.move_to_hand(k, 2, wines, &"test_fixture"), "give the wines as one batch")
	var slash := _give(s, 2, &"sha")
	var next_slash := _give(s, 2, &"sha", Cards.Suit.SPADE)
	var crossbow := _give(s, 2, &"zhugeliannu")
	s.store.player(3).setup_health(10)
	k.new_card_use_frame(2, [2], crossbow)
	_drain(s)
	for wine in wines:
		k.new_card_use_frame(2, [2], wine)
		_drain(s)
	var restored := Full.restore(Full.export_session(s))
	ctx.check(restored.ok, "restore while the five wines are pending")
	if restored.ok:
		s.close()
		s = restored.session
		k = s.kernel
	var target: RefCounted = s.store.player(3)
	k.new_card_use_frame(2, [3], slash)
	_drain(s)
	ctx.eq(target.health, 4, "five wines and base damage")
	ctx.check(not k.jiu_boost_pending(2), "all wine is consumed by one Slash")
	k.new_card_use_frame(2, [3], next_slash)
	_drain(s)
	ctx.eq(target.health, 3, "another Slash in the same turn has base damage only")
	s.close()
	ctx.end_test()


func _colors() -> void:
	ctx.begin_test("龙兴红牌转化、使用限制和跨回合颜色")
	var s := _wu(85)
	var k: RefCounted = s.kernel
	var red := _give(s, 2, &"shan", Cards.Suit.DIAMOND)
	var heart := _give(s, 2, &"tao", Cards.Suit.HEART)
	var black := _give(s, 2, &"sha", Cards.Suit.SPADE)
	ctx.eq(s.store.card(heart).definition_id, &"huogong", "fire attack")
	ctx.eq(s.store.card(red).definition_id, &"huosha", "fire slash")
	ctx.check(k.action_validator().response_card_candidates(2, &"shan").is_empty(), "no dodge")
	_snapshot(s)
	k.new_card_use_frame(2, [3], black)
	_drain(s)
	ctx.eq(k.slash_used_this_turn(), 1, "first counts")
	ctx.eq(k.action_validator().validate_use(2, red, [3]), "", "alternating legal")
	k.new_card_use_frame(2, [3], red)
	if _until(s, "slash_target_response"): _snapshot(s)
	_drain(s)
	ctx.eq(k.slash_used_this_turn(), 1, "alternating free")
	ctx.eq(s.store.card(red).definition_id, &"shan", "printed face restored")
	_snapshot(s)
	s.close()
	ctx.end_test()


func _last_turn() -> void:
	ctx.begin_test("赍殁插入完整回合、如梦传承并恢复原回合")
	var s := _wu(99)
	var k: RefCounted = s.kernel
	s.state.turn.begin_turn(3, 7)
	s.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	k.note_slash_used(3)
	var saved: Dictionary = s.state.turn.to_dict()
	s.store.player(2).health = 0
	k.start_dying_if_needed(2, 3)
	_accept(s, "jimo")
	if _until(s, ""):
		ctx.eq(s.state.turn.turn_seat_id, 2, "extra turn")
		_snapshot(s)
		_auto_answer(s)
		k.heal(2, 1)
	_drain(s)
	ctx.check(not s.store.player(2).alive, "dies even if healed")
	ctx.eq(s.state.turn.to_dict(), saved, "interrupted turn restored")
	var heirs: Array = s.state.alive_seat_id_list().filter(func(seat): return s.store.player(seat).identity_id == &"ambitious")
	ctx.eq(heirs.size(), 1, "one heir")
	if not heirs.is_empty():
		var heir: RefCounted = s.store.player(heirs[0])
		ctx.eq(s.store.card(10012).current_zone_id, heir.treasure_zone_id, "palace passed")
		ctx.check(heir.hero_runtime.get("rumeng_skill", "longming") != "longming", "no longming")
	_snapshot(s)
	s.close()
	ctx.end_test()


func _rumeng_yaowei() -> void:
	ctx.begin_test("如梦传承耀威时宝物只获得龙宫")
	var s := _wu(99)
	var k: RefCounted = s.kernel
	var donor: RefCounted = s.store.player(2)
	k.wushuai.grant(k, donor, "rumeng")
	donor.hero_runtime["jimo_used"] = true
	var pool: Array = donor.hero_runtime.skills.filter(func(skill): return skill != "longming")
	var heir_seat := -1
	for seed in range(32):
		s.rng.initialize(seed)
		var seat: int = k.pick_random_card([1, 3, 4, 5])
		if pool[s.rng.next_int_in_range(0, pool.size() - 1)] == "yaowei":
			heir_seat = seat
			s.rng.initialize(seed)
			break
	ctx.check(heir_seat > 0, "fixture picks Yaowei")
	if heir_seat > 0:
		k.start_death(2, -1, &"test_rumeng")
		_drain(s)
		var heir: RefCounted = s.store.player(heir_seat)
		ctx.eq(heir.identity_id, &"ambitious", "heir becomes ambitious")
		ctx.eq(heir.hero_runtime.get("rumeng_skill"), "yaowei", "Yaowei is still inherited")
		ctx.eq(s.zones.cards_in(heir.treasure_zone_id), [k.wushuai.PALACE], "the only inherited treasure is Dragon Palace")
		k.send_to_discard([k.wushuai.PALACE], &"test_discard")
		ctx.eq(s.zones.cards_in(heir.treasure_zone_id), [k.wushuai.PALACE], "inherited Dragon Palace remains fixed")
		ctx.eq(s.store.card(k.wushuai.COURT).current_zone_id, Zones.out_of_game(k.fairy.REMOVED), "Dragon Court stays retired")
		_snapshot(s)
	s.close()
	ctx.end_test()


func _longzu_interaction() -> void:
	ctx.begin_test("龙人寂灭只对择道后的吴帅生效")
	for level in [40, 55]:
		var s := _wu(level, [{"hero_id": "longgong", "seat_id": 1}])
		s.state.turn.begin_turn(1, 6)
		s.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
		s.kernel.longgong.push(s.kernel, "longzu", 1, [])
		if _until(s, "longgong_longzu"): _answer(s, {"option": "发动龙人寂灭"})
		_drain(s)
		ctx.eq(s.store.player(2).alive, level < 55, "current faction")
		s.close()
	ctx.end_test()


func _independent() -> void:
	ctx.begin_test("野心家独自存活才能胜利")
	var s := _wu(85)
	for seat in [1, 3, 4]:
		s.store.player(seat).alive = false
	ctx.eq(s.kernel.evaluate_victory(1), null, "lord death cannot end duel")
	s.store.player(5).alive = false
	var result: RefCounted = s.kernel.evaluate_victory(5)
	ctx.check(result != null and result.surviving_members == [2], "sole survivor wins")
	s.close()
	ctx.end_test()


func _wu_mode(seat: int, mode: StringName, daoxin: int = 10, extra: Array = []) -> RefCounted:
	var s := Session.new()
	var count := 5
	var options := {"deal_starting_hands": false, "original_heroes": [{"seat_id": seat, "hero_id": "wushuai"}] + extra}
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
	if ModesW.is_contract_mode(mode):
		var catalog := Catalog.new()
		catalog.load_default()
		var pool := ContractW.available(catalog)
		var choices := {}
		for sid in range(1, count + 1):
			var hero := catalog.find("wushuai") if sid == seat else {}
			choices[sid] = AiDraftW.choose(ContractW.offer(pool, hero, 808, sid), hero, mode, sid)
		options["contract_skills"] = choices
	ctx.check(s.create_default_test_f2_session(808, count, mode, options), "bootstrap " + str(mode) + ": " + s.setup_error)
	s.state.frames.clear()
	s.state.pending_request = null
	s.state.story_runtime["round"] = 2
	if daoxin > 10:
		s.kernel.wushuai.gain(s.kernel, seat, daoxin - 10)
	return s


func _open_play(s: RefCounted, seat: int, turn_num: int = 4) -> void:
	s.state.turn.begin_turn(seat, turn_num)
	s.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	var play := PlayW.new()
	play.local = {"seat_id": seat}
	s.kernel.push_frame(play)
	s.kernel.advance_until_boundary()


func _bot_pick(s: RefCounted, bot: RefCounted) -> Dictionary:
	var seat: int = s.state.pending_request.seat_id
	var view := Observe.build(s.kernel, seat, "ai")
	var chosen: Dictionary = bot.choose(view, view.pending_request)
	ctx.check(chosen.get("ok", false), "Bot chose valid payload: " + str(chosen.get("error", "")))
	return chosen.get("payload", {})


func _bot_public_modes_and_vision() -> void:
	ctx.begin_test("2v2 与契约场控制器激活吴帅技能且丈八蛇矛排除转化牌")
	for mode in [&"team_2v2", &"contract_2v2", &"landlord_contract_3"]:
		var s := _wu_mode(2, mode, 25)
		var prototype := PrototypeW.new()
		for level in ["normal", "hard"]:
			prototype.level = level
			var bot: RefCounted = prototype._ai(mode)
			s.kernel.start_damage(1, 2, 1, Cards.DamageAttribute.NORMAL, &"fixture")
			if _until(s, "wu_yizhi"):
				bot.wushuai_strategy_enabled = false
				ctx.eq(_bot_pick(s, bot).get("option"), "pass", "legacy sorted PublicV12 passed wu_yizhi in %s/%s" % [mode, level])
				bot.wushuai_strategy_enabled = true
				var reply := _bot_pick(s, bot)
				ctx.eq(reply.get("option"), "发动异志", "live Bot activates Yizhi in %s/%s" % [mode, level])
				_answer(s, reply)
			_drain(s)
		# Equip Serpent Spear in public-camp controller while holding converted Yizhi/Longxing cards + 2 plain cards.
		s.kernel.wushuai.gain(s.kernel, 2, 85 - int(s.store.player(2).hero_runtime.daoxin))
		var spear: int = Fixture.card_ids_of(&"zhangbashemao")[0]
		ctx.check(Fixture.place_equipment(s, 2, spear).ok, "equip zhangbashemao")
		_give(s, 2, &"tao", Cards.Suit.HEART) # converted to huogong
		var plain_a := _give(s, 2, &"wuxiekeji", Cards.Suit.SPADE)
		var plain_b := _give(s, 2, &"guohechaiqiao", Cards.Suit.CLUB)
		_open_play(s, 2)
		var view := Observe.build(s.kernel, 2, "ai")
		var only_vision: Dictionary = view.pending_request.duplicate(true)
		only_vision.actions = only_vision.actions.filter(func(a: Dictionary): return a.get("name", "") == "use_vision_slash")
		ctx.check(not only_vision.actions.is_empty(), "vision slash offered")
		if not only_vision.actions.is_empty():
			var bot: RefCounted = prototype._ai(mode)
			var decision: Dictionary = bot.choose(view, only_vision)
			ctx.check(decision.get("ok", false), "vision choice ok")
			var mats: Array = decision.get("payload", {}).get("card_ids", [])
			ctx.check(mats.has(plain_a) and mats.has(plain_b), "excludes converted cards from vision cost in " + str(mode))
			var submitted: RefCounted = s.submit_decision(2, Codec.encode(only_vision, decision.payload))
			ctx.check(submitted.accepted, "validator accepts vision slash in " + str(mode) + ": " + submitted.message)
		s.close()
	ctx.end_test()


func _bot_yaowei_wine_and_no_waste() -> void:
	ctx.begin_test("耀威先酒后杀夺取手牌装备，且不连续空喝多张酒或对白银狮子浪费酒")
	var s := _wu_mode(2, &"landlord_3", 10)
	var enemy_weapon: int = Fixture.card_ids_of(&"qinggangjian")[0]
	ctx.check(Fixture.place_equipment(s, 1, enemy_weapon).ok, "enemy has weapon")
	var enemy_card := _give(s, 1, &"wuzhongshengyou")
	_give(s, 2, &"jiu")
	_give(s, 2, &"jiu")
	var slash := _give(s, 2, &"sha", Cards.Suit.SPADE)
	ctx.eq(int(s.store.player(2).hero_runtime.daoxin), 40, "reaches Daoxin 40 with Longting active")
	_open_play(s, 2)
	var prototype := PrototypeW.new()
	prototype.level = "hard"
	var bot: RefCounted = prototype._ai(&"landlord_3")
	var first_action := _bot_pick(s, bot)
	ctx.eq(s.store.card(int(first_action.get("card_id", -1))).definition_id, &"jiu", "drinks first Wine before Slash to trigger Yaowei loot")
	_answer(s, first_action)
	s.kernel.advance_until_boundary()
	ctx.check(s.kernel.jiu_boost_pending(2), "JIU_BOOST_READY active")
	# A second Wine is legal, but doesn't reach a new lethal threshold here.
	var view_after_wine := Observe.build(s.kernel, 2, "ai")
	var second_wines: Array = view_after_wine.pending_request.actions.filter(func(a: Dictionary): return a.get("definition_id", "") == "jiu")
	ctx.eq(second_wines.size(), 1, "second Wine remains legal under Yaowei")
	ctx.check(bot._action_score(second_wines[0], view_after_wine, view_after_wine.pending_request) <= -90.0, "redundant second Wine scored -100")
	var second_action := _bot_pick(s, bot)
	ctx.eq(int(second_action.get("card_id", -1)), slash, "swings boosted Slash instead of wasting second Wine")
	_answer(s, second_action)
	if _until(s, "wu_longting"):
		_answer(s, _bot_pick(s, bot))
	if _until(s, "wu_yaowei"):
		var loot_choice := _bot_pick(s, bot)
		ctx.eq(loot_choice.get("option"), "获得全部手牌和装备", "confirms Yaowei loot")
		_answer(s, loot_choice)
	_drain(s)
	ctx.eq(s.store.card(enemy_weapon).current_zone_id, Zones.hand(2), "looted enemy weapon")
	ctx.eq(s.store.card(enemy_card).current_zone_id, Zones.hand(2), "looted enemy hand")
	ctx.eq(s.zones.cards_in(Zones.hand(2)).filter(func(id: int): return s.store.card(id).definition_id == &"jiu").size(), 1, "second Wine preserved in hand")
	s.close()

	# Against Silver Lion (clamps damage to 1), Yaowei cannot trigger; Bot saves Wine.
	var s2 := _wu_mode(2, &"landlord_3", 20)
	var lion: int = Fixture.card_ids_of(&"baiyinshizi")[0]
	ctx.check(Fixture.place_equipment(s2, 1, lion).ok, "enemy wears Silver Lion")
	_give(s2, 1, &"wuzhongshengyou")
	_give(s2, 2, &"jiu")
	var plain_slash := _give(s2, 2, &"sha", Cards.Suit.SPADE)
	_open_play(s2, 2)
	var pick2 := _bot_pick(s2, bot)
	ctx.eq(int(pick2.get("card_id", -1)), plain_slash, "skips Wine when Silver Lion caps damage at 1")
	s2.close()
	ctx.end_test()


func _bot_yaowei_lethal_stack() -> void:
	ctx.begin_test("耀威仅在追加酒能让杀打入濒死时叠酒")
	for mode in [&"landlord_3", &"classic_identity_5"]:
		for level in ["normal", "hard"]:
			var s := _wu_mode(2, mode, 40)
			s.store.player(1).setup_health(3)
			var first := _give(s, 2, &"jiu")
			var second := _give(s, 2, &"jiu")
			_give(s, 2, &"jiu")
			var slash := _give(s, 2, &"sha", Cards.Suit.SPADE)
			_open_play(s, 2)
			_answer(s, {"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": first, "targets": [2]})
			s.kernel.advance_until_boundary()
			var view := Observe.build(s.kernel, 2, "ai")
			var own: Dictionary = view.players[1]
			var stacks: bool = s.kernel.wushuai.get("legacy_yaowei_wine") == false
			ctx.eq(own.get("yaowei_wine_stacks", false), stacks, "owner observes the active Wine rule")
			var prototype := PrototypeW.new()
			prototype.level = level
			var bot: RefCounted = prototype._ai(mode)
			var next := _bot_pick(s, bot)
			var label := "%s %s" % [mode, level]
			ctx.eq(int(next.get("card_id", -1)), second if stacks else slash, "Wine is only useful under stacking in " + label)
			if stacks and int(next.get("card_id", -1)) == second:
				_answer(s, next)
				s.kernel.advance_until_boundary()
				var attack := _bot_pick(s, bot)
				ctx.eq(int(attack.get("card_id", -1)), slash, "stops drinking when current boost is lethal in " + label)
				if int(attack.get("card_id", -1)) == slash:
					_answer(s, attack)
					_drain(s)
					ctx.eq(s.store.player(1).health, 0, "stacked damage reaches dying in " + label)
			s.close()
	ctx.end_test()


func _bot_longting_marked_avoidance() -> void:
	ctx.begin_test("其他角色面对龙庭标记优先打出未标记闪，仅剩标记闪时保留至下回合")
	for mode in [&"classic_identity_5", &"team_2v2"]:
		var s := _wu_mode(1, mode, 20)
		var crossbow: int = Fixture.card_ids_of(&"zhugeliannu")[0]
		ctx.check(Fixture.place_equipment(s, 1, crossbow).ok, "equip Crossbow on Wu Shuai")
		var enemy := -1
		for seat in s.state.alive_seat_id_list():
			if seat != 1 and s.store.player(seat).camp_id != s.store.player(1).camp_id and s.kernel.rules_query().distance_between(1, seat) == 1:
				enemy = seat
				break
		ctx.check(enemy > 0, "found adjacent enemy in " + str(mode))
		s.store.player(enemy).identity_reveal = Enums.IdentityReveal.PUBLIC
		var marked_shan := _give(s, enemy, &"shan")
		var clean_shan := _give(s, enemy, &"shan")
		var slash1 := _give(s, 1, &"sha")
		var slash2 := _give(s, 1, &"sha")
		ctx.eq(int(s.store.player(1).hero_runtime.daoxin), 40, "Longting active at Daoxin 40")
		var before_hp: int = s.store.player(enemy).health
		s.state.turn.begin_turn(1, 4)
		s.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
		s.kernel.new_card_use_frame(1, [enemy], slash1)
		var prototype := PrototypeW.new()
		prototype.level = "hard"
		var wu_bot: RefCounted = prototype._ai(mode)
		if _until(s, "wu_longting"):
			var mark_choice := _bot_pick(s, wu_bot)
			ctx.eq(mark_choice.get("option"), "手牌 1", "Longting marks first retained card")
			_answer(s, mark_choice)
		if _until(s, "slash_target_response"):
			var enemy_bot: RefCounted = prototype._ai(mode)
			var dodge_choice := _bot_pick(s, enemy_bot)
			ctx.eq(dodge_choice.get("card_ids"), [clean_shan], "plays unmarked Dodge instead of wasting marked Dodge in " + str(mode))
			_answer(s, dodge_choice)
		_drain(s)
		ctx.eq(s.store.player(enemy).health, before_hp, "unmarked Dodge successfully prevented Slash damage")
		ctx.check(s.zones.cards_in(Zones.hand(enemy)).has(marked_shan), "marked Dodge still in hand")

		# Second Slash in the same turn: only the marked Dodge remains -> Bot passes to save it for next turn!
		s.kernel.new_card_use_frame(1, [enemy], slash2)
		if _until(s, "wu_longting"):
			_answer(s, _bot_pick(s, wu_bot))
		if _until(s, "slash_target_response"):
			var enemy_bot2: RefCounted = prototype._ai(mode)
			var pass_choice := _bot_pick(s, enemy_bot2)
			ctx.check(pass_choice.get("pass", false), "passes when only Dodge is Longting-marked in " + str(mode))
			_answer(s, pass_choice)
		_drain(s)
		ctx.eq(s.store.player(enemy).health, before_hp - 1, "takes the unavoidable 1 damage")
		ctx.check(s.zones.cards_in(Zones.hand(enemy)).has(marked_shan), "retains marked Dodge for next turn instead of burning it")
		s.close()
	ctx.end_test()


func _bot_palace_and_nu_counterplay() -> void:
	ctx.begin_test("龙宫放行有益桃园与藤甲免伤杀，敌方先用低费牌消奴")
	var s := _wu_mode(2, &"team_2v2", 55)
	var prototype := PrototypeW.new()
	prototype.level = "hard"
	var bot: RefCounted = prototype._ai(&"team_2v2")
	var enemy := 1 if s.store.player(1).camp_id != s.store.player(2).camp_id else 3
	s.store.player(2).health = 4
	s.kernel.fengjiuge.set_mark(s.kernel, enemy, "nu", 2)
	# 1) Enemy with Nu casts Peach Garden while Wu Shuai is wounded -> do NOT cancel!
	_use(s, enemy, &"taoyuanjieyi", [1, 2, 3, 4])
	if _until(s, "wu_palace"):
		var keep_heal := _bot_pick(s, bot)
		ctx.eq(keep_heal.get("option"), "pass", "does not waste Nu cancelling beneficial Taoyuanjieyi")
		_answer(s, keep_heal)
	_drain(s)
	ctx.eq(s.store.player(2).health, 5, "Wu Shuai received heal")
	ctx.eq(int(s.store.player(enemy).hero_runtime.nu), 2, "Nu preserved")

	# 2) Wu Shuai wears Vine Armor; enemy with Nu fires plain Slash -> 0 damage anyway, save Nu!
	var vine: int = Fixture.card_ids_of(&"tengjia")[0]
	ctx.check(Fixture.place_equipment(s, 2, vine).ok, "equip Vine Armor")
	_use(s, enemy, &"sha", [2])
	if _until(s, "wu_palace"):
		var keep_vine := _bot_pick(s, bot)
		ctx.eq(keep_vine.get("option"), "pass", "saves Nu when Vine Armor already blocks plain Slash")
		_answer(s, keep_vine)
	_drain(s)
	ctx.eq([s.store.player(2).health, int(s.store.player(enemy).hero_runtime.nu)], [5, 2], "0 damage taken and Nu saved")

	# 3) Enemy with Nu=1 holding Dismantle + Savage Assault probes with Dismantle first instead of losing whole AoE!
	s.kernel.fengjiuge.set_mark(s.kernel, enemy, "nu", 1)
	var dismantle := _give(s, enemy, &"guohechaiqiao")
	_give(s, enemy, &"nanmanruqin")
	_give(s, enemy, &"jiu")
	_give(s, enemy, &"huosha")
	_open_play(s, enemy)
	var probe_choice := _bot_pick(s, bot)
	ctx.eq(int(probe_choice.get("card_id", -1)), dismantle, "uses cheap single-target Dismantle to burn Nu before AoE or Wine")
	_answer(s, probe_choice)
	if _until(s, "wu_palace"):
		var block_dismantle := _bot_pick(s, bot)
		ctx.eq(block_dismantle.get("option"), "移除一个奴令此牌失效", "Palace blocks hostile Dismantle")
		_answer(s, block_dismantle)
	s.kernel.advance_until_boundary()
	ctx.eq(int(s.store.player(enemy).hero_runtime.nu), 0, "Nu burned off")

	s.close()
	ctx.end_test()


func _bot_longxing_alternating_and_zero_dodge() -> void:
	ctx.begin_test("龙兴红黑交替打满三杀，且敌方识别龙兴无手闪弱点")
	var s := _wu_mode(2, &"landlord_3", 85)
	var prototype := PrototypeW.new()
	prototype.level = "hard"
	var bot: RefCounted = prototype._ai(&"landlord_3")
	s.store.player(1).health = 8
	s.store.player(2).hero_runtime["last_slash_color"] = "red"
	var black1 := _give(s, 2, &"sha", Cards.Suit.SPADE)
	var black2 := _give(s, 2, &"sha", Cards.Suit.CLUB)
	var red1 := _give(s, 2, &"shan", Cards.Suit.DIAMOND) # converted to huosha
	_open_play(s, 2)
	var view0 := Observe.build(s.kernel, 2, "ai")
	var black_act: Dictionary = view0.pending_request.actions.filter(func(a: Dictionary): return int(a.get("card_id", -1)) == black1 and a.get("targets", []) == [1])[0]
	var red_act: Dictionary = view0.pending_request.actions.filter(func(a: Dictionary): return int(a.get("card_id", -1)) == red1 and a.get("targets", []) == [1])[0]
	bot.wushuai_strategy_enabled = false
	ctx.eq(bot._action_score(black_act, view0, view0.pending_request), bot._action_score(red_act, view0, view0.pending_request), "legacy score ignores Longxing Slash color alternation")
	bot.wushuai_strategy_enabled = true
	ctx.check(bot._action_score(black_act, view0, view0.pending_request) > bot._action_score(red_act, view0, view0.pending_request) + 10.0, "Longxing tactic strongly prioritizes opposite-color free_slash")
	var played := []
	for step_idx in range(3):
		var act := _bot_pick(s, bot)
		if act.get("action_kind", "") != "use_card": break
		played.append(int(act.card_id))
		_answer(s, act)
		while not s.state.frames.is_empty():
			var step_res: RefCounted = s.advance()
			if step_res.status in [&"FINISHED", &"ERROR"]: break
			var req: RefCounted = s.state.pending_request
			if req != null and req.kind == Enums.ChoiceKind.CHOOSE_ACTION and req.seat_id == 2:
				break
			_auto_answer(s)
	ctx.eq(played.size(), 3, "alternating Black -> Red -> Black fires all 3 Slashes without Crossbow")
	ctx.check(played[0] in [black1, black2] and played[1] == red1 and played[2] in [black1, black2], "exact B-R-B color alternation")
	ctx.eq(s.kernel.slash_used_this_turn(), 0, "all 3 alternating Slashes were free_slash")
	_answer(s, {"action_kind": "pass"})
	_drain(s)

	# Longxing Wu Shuai refuses to waste last-card Fire Attack with 0 remaining hand cards.
	var lone_heart := _give(s, 2, &"tao", Cards.Suit.HEART) # converted to huogong
	_give(s, 1, &"sha")
	_open_play(s, 2, 5)
	ctx.eq(s.store.card(lone_heart).definition_id, &"huogong", "Heart is Huogong")
	ctx.eq(_bot_pick(s, bot).get("action_kind"), "pass", "holds lone Huogong when 0 cards remain to discard")
	_answer(s, {"action_kind": "pass"})
	_drain(s)

	# Enemy recognizes Longxing holder with 6 cards still has 0 hand Dodges!
	for _i in range(5): _give(s, 2, &"tao", Cards.Suit.HEART)
	var enemy_slash := _give(s, 1, &"sha")
	var enemy_duel := _give(s, 1, &"juedou")
	_open_play(s, 1, 6)
	var enemy_view := Observe.build(s.kernel, 1, "ai")
	var slash_act: Dictionary = enemy_view.pending_request.actions.filter(func(a: Dictionary): return int(a.get("card_id", -1)) == enemy_slash and a.get("targets", []) == [2])[0]
	var duel_act: Dictionary = enemy_view.pending_request.actions.filter(func(a: Dictionary): return int(a.get("card_id", -1)) == enemy_duel and a.get("targets", []) == [2])[0]
	ctx.check(bot._action_score(slash_act, enemy_view, enemy_view.pending_request) > bot._action_score(duel_act, enemy_view, enemy_view.pending_request), "prefers Slash over Duel against stocked 0-Dodge Longxing target")
	s.close()
	ctx.end_test()


func _bot_jimo_and_team_win_discipline() -> void:
	ctx.begin_test("赍殁识别春秋与龙庭标记酒，临界85道心优先完成团队斩杀")
	# 1) Contract Chunqiu with 0 Wines in hand -> passes wu_jimo and revives via Chunqiu!
	var s := _wu_mode(2, &"contract_2v2", 99)
	var wu: RefCounted = s.store.player(2)
	if not wu.hero_runtime.skills.has("chunqiu"):
		wu.hero_runtime.skills.append("chunqiu")
	wu.hero_runtime["fortune"] = 3
	wu.hero_runtime["before_dying_hp"] = 4
	wu.health = 0
	var prototype := PrototypeW.new()
	prototype.level = "hard"
	var bot: RefCounted = prototype._ai(&"contract_2v2")
	s.kernel.start_dying_if_needed(2, 1)
	if _until(s, "wu_jimo"):
		var pass_for_chunqiu := _bot_pick(s, bot)
		ctx.eq(pass_for_chunqiu.get("option"), "pass", "passes Jimo when Chunqiu can revive")
		_answer(s, pass_for_chunqiu)
	if _until(s, "honglian_chunqiu"):
		_answer(s, _bot_pick(s, bot))
	_drain(s)
	ctx.check(wu.alive and wu.health == 4, "survived via Chunqiu instead of dying after Jimo")
	s.close()

	# 2) Only Wine in hand is Longting-marked -> activates Jimo instead of dying on invalid Wine!
	var s2 := _wu_mode(2, &"landlord_3", 99)
	var marked_wine := _give(s2, 2, &"jiu")
	s2.state.turn.begin_turn(1, 5)
	s2.kernel.wushuai.mark(s2.kernel, 2, marked_wine)
	s2.store.player(2).health = 0
	var bot2: RefCounted = prototype._ai(&"landlord_3")
	s2.kernel.start_dying_if_needed(2, 1)
	if _until(s2, "wu_jimo"):
		var take_jimo := _bot_pick(s2, bot2)
		ctx.eq(take_jimo.get("option"), "发动赍殁", "activates Jimo when sole Wine is Longting-marked")
	s2.close()

	# 3) At Daoxin 75 as Farmer with living Farmer ally & lethal Slash on 1-HP empty-hand Landlord:
	# plays lethal Slash (+5 -> 80 < 85) ahead of Wuzhongshengyou (+10 -> 85 Ambitious) to win immediately!
	var s3 := _wu_mode(2, &"landlord_3", 55)
	s3.store.player(1).health = 1
	_give(s3, 2, &"wuzhongshengyou") # +10 -> 65
	var finisher := _give(s3, 2, &"sha") # +10 -> 75
	ctx.eq(int(s3.store.player(2).hero_runtime.daoxin), 75, "enters Play at exact Daoxin 75")
	_open_play(s3, 2, 6)
	var finish_pick := _bot_pick(s3, bot2)
	ctx.eq(int(finish_pick.get("card_id", -1)), finisher, "finishes 1-HP Landlord before drawing into 85 Ambitious")
	_answer(s3, finish_pick)
	while not s3.state.frames.is_empty():
		var step_res: RefCounted = s3.advance()
		if step_res.status in [&"FINISHED", &"ERROR"]: break
		if s3.state.pending_request != null: _auto_answer(s3)
	ctx.check(s3.state.victory != null and s3.state.victory.winning_camp == &"camp_farmer", "Farmer team wins immediately at Daoxin 80")
	s3.close()
	ctx.end_test()


func _bot_contract_draft_and_mingge_nu() -> void:
	ctx.begin_test("吴帅契约选技偏好破甲射程并规避自损拳剑与空转龙人寂灭，一级命歌为队友解奴")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "load catalog")
	var wu := catalog.find("wushuai")
	var offer_reach := [{"skill_id": "quanjian"}, {"skill_id": "longya"}, {"skill_id": "yinren"}]
	ctx.eq(AiDraftW.choose(offer_reach, wu, &"contract_2v2", 2), "longya", "prefers Longya over 7-HP self-loss Quanjian")
	ctx.eq(AiDraftW.choose(offer_reach, wu, &"landlord_contract_3", 2, AiDraftW.Revision.FENGJIUGE), "quanjian", "historical draft revision preserved")
	var offer_dead := [{"skill_id": "longzu"}, {"skill_id": "duzun"}, {"skill_id": "benghuai"}]
	ctx.eq(AiDraftW.choose(offer_dead, wu, &"contract_2v2", 1), "duzun", "avoids zero-target Longzu on Wu Shuai")

	# Level-1 Feng Jiuge cleanses Nu mark off active teammate when enemy holds Longgong Palace.
	var probe := _wu_mode(1, &"team_2v2", 10)
	var feng_seat := 2 if probe.store.player(2).camp_id != probe.store.player(1).camp_id else 3
	probe.close()
	var s := _wu_mode(1, &"team_2v2", 55, [{"seat_id": feng_seat, "hero_id": "fengjiuge"}])
	var ally := -1
	for seat in range(2, 5):
		if seat != feng_seat and s.store.player(seat).camp_id == s.store.player(feng_seat).camp_id:
			ally = seat
	ctx.check(ally > 0, "Feng Jiuge has 2v2 teammate")
	s.kernel.fengjiuge.set_mark(s.kernel, ally, "nu", 1)
	_give(s, ally, &"sha")
	_give(s, ally, &"sha")
	_open_play(s, feng_seat, 4)
	var prototype := PrototypeW.new()
	prototype.level = "hard"
	var feng_bot: RefCounted = prototype._ai(&"team_2v2")
	var open_mingge := _bot_pick(s, feng_bot)
	ctx.eq(open_mingge.get("action_kind"), "mingge", "opens level-1 Mingge to cleanse ally Nu")
	_answer(s, open_mingge)
	if _until(s, "mingge"):
		var pick_ally := _bot_pick(s, feng_bot)
		ctx.eq(pick_ally.get("targets"), [ally], "selects Nu-marked teammate")
		_answer(s, pick_ally)
		if _until(s, "mingge_count"):
			var remove_nu := _bot_pick(s, feng_bot)
			ctx.eq(remove_nu.get("option"), "移除1个奴", "removes 1 Nu mark")
			_answer(s, remove_nu)
	s.kernel.advance_until_boundary()
	ctx.eq(int(s.store.player(ally).hero_runtime.get("nu", 0)), 0, "ally Nu mark cleansed")
	s.close()
	ctx.end_test()


func _wu_matches() -> void:
	ctx.begin_test("吴帅六场次全局真实控制器与终局存档")
	var catalog := Catalog.new()
	catalog.load_default()
	var pool := ContractW.available(catalog)
	for mode in [&"landlord_3", &"landlord_contract_3", &"team_2v2", &"contract_2v2", &"classic_identity_5", &"classic_identity_8"]:
		var config: RefCounted = ModesW.by_id(mode)
		var count: int = config.max_players
		var seed_val := 39822 + count + (100 if ModesW.is_contract_mode(mode) else 0)
		var options := {"original_heroes": [{"seat_id": 2, "hero_id": "wushuai"}]}
		if ModesW.is_contract_mode(mode):
			var choices := {}
			for sid in range(1, count + 1):
				var hero := catalog.find("wushuai") if sid == 2 else {}
				choices[sid] = AiDraftW.choose(ContractW.offer(pool, hero, seed_val, sid), hero, mode, sid)
			options["contract_skills"] = choices
		var s := Session.new()
		var built := s.create_default_test_f2_session(seed_val, count, mode, options)
		ctx.check(built, "start %s %s" % [mode, s.setup_error])
		if not built: continue
		var prototype := PrototypeW.new()
		prototype.level = "hard" if ModesW.is_contract_mode(mode) else "normal"
		prototype.delay_ms = 0
		var bots := {}
		for sid in range(1, count + 1):
			bots[sid] = prototype._ai(mode)
		for i in 3000:
			var step: RefCounted = s.advance()
			if step.status == &"FINISHED": break
			if step.status == &"ERROR":
				ctx.check(false, "advance " + step.message)
				break
			var request: RefCounted = s.state.pending_request
			if request == null: continue
			var view := Observe.build(s.kernel, request.seat_id, "ai")
			var chosen: Dictionary = bots[request.seat_id].choose(view, view.pending_request)
			var result: RefCounted = s.submit_decision(request.seat_id, Codec.encode(view.pending_request, chosen.get("payload", {})))
			if not chosen.ok or not result.accepted:
				ctx.check(false, "AI invalid %s %s %s" % [mode, request.context, result.message])
				break
		ctx.check(s.state.victory != null, "finished %s" % mode)
		_snapshot(s)
		s.close()
	ctx.end_test()
