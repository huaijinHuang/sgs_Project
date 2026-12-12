extends "res://tools/headless/run_jiantian_tests.gd"


func _run() -> void:
	ctx.begin_suite("wushuai")
	_progress()
	_court()
	_palace()
	_duel()
	_rescue()
	_legacy()
	_wine()
	_colors()
	_last_turn()
	_longzu_interaction()
	_independent()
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


func _wu_matches() -> void:
	ctx.begin_test("吴帅全局 AI 与终局存档")
	for count in [3, 4, 5, 8]:
		var mode: StringName = {3: &"landlord_3", 4: &"team_2v2", 5: &"classic_identity_5", 8: &"classic_identity_8"}[count]
		var s := Session.new()
		var built := s.create_default_test_f2_session(39822 + count, count, mode, {"original_heroes": [{"seat_id": 2, "hero_id": "wushuai"}]})
		ctx.check(built, "start %s %s" % [mode, s.setup_error])
		if not built: continue
		var bot := AI.new()
		bot.configure("normal")
		for i in 2500:
			var step: RefCounted = s.advance()
			if step.status == &"FINISHED": break
			if step.status == &"ERROR":
				ctx.check(false, "advance " + step.message)
				break
			var request: RefCounted = s.state.pending_request
			if request == null: continue
			var view := Observe.build(s.kernel, request.seat_id)
			var chosen: Dictionary = bot.choose(view, view.pending_request)
			var result: RefCounted = s.submit_decision(request.seat_id, Codec.encode(view.pending_request, chosen.get("payload", {})))
			if not chosen.ok or not result.accepted:
				ctx.check(false, "AI invalid %s %s" % [request.context, result.message])
				break
		ctx.check(s.state.victory != null, "finished %s" % mode)
		_snapshot(s)
		s.close()
	ctx.end_test()
