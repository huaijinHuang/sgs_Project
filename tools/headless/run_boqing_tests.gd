extends "res://tools/headless/run_jiantian_tests.gd"
const Vision = preload("res://src/rules/settlement/vision_frame.gd")
const BoFrame = preload("res://src/rules/skills/boqing_frame.gd")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/Boqing"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("boqing")
	_catalog_boqing()
	_huijian()
	_jianmei()
	_double_dodge(0)
	_double_dodge(1)
	_double_dodge(2)
	_multi_dodge()
	_duel_boqing(false)
	_duel_boqing(true)
	_duel_partial(false)
	_duel_partial(true)
	_duel_legacy_save()
	_quanjian_boqing()
	_vision_boqing()
	_end_boqing()
	_jiandun_boqing()
	_jiandun_boundaries()
	_chain_boqing()
	_ai_boqing()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("薄青规则验证", "4/4 · 幽魂 · 五技能、双响应续接、固定五杀、伤害防止", "run_boqing_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _bo() -> RefCounted:
	return _make("boqing", 2)

func _begin(session: RefCounted, seat: int = 2) -> void:
	session.state.turn.begin_turn(seat, int(session.state.turn.turn_number) + 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)

func _play_bo(session: RefCounted, seat: int, definition: StringName, targets: Array) -> int:
	var id := _give(session, seat, definition)
	var frame := Use.new()
	frame.source_seat_id = seat
	frame.target_seat_ids = targets.duplicate()
	frame.local = {"card_id": id}
	session.kernel.push_frame(frame)
	return id

func _equip_bo(session: RefCounted, seat: int, definition: StringName) -> void:
	var id := _give(session, seat, definition)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(seat), Zones.equipment(seat), [id], &"fixture_equip", {}, true)).ok, "equip")

func _catalog_boqing() -> void:
	ctx.begin_test("formal hero and four independent chapters; Qinbaisheng skill remains separate")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "catalog")
	for chapter in ["gusha_rank_eight", "gusha_shadow_sect", "gusha_pseudo_venerables", "gusha_rainbow_squad"]:
		ctx.eq(catalog.heroes("gusha", chapter).filter(func(h): return h.hero_id == "boqing").size(), 1, "chapter " + chapter)
	var session := _bo()
	ctx.eq(session.store.player(2).max_health, 4, "4/4")
	ctx.eq(session.store.player(2).faction_id, &"youhun", "Youhun")
	ctx.check(not session.store.player(2).hero_runtime.skills.has("quanjian"), "not Qin limited skill")
	_snapshot(session)
	var snapshot := Full.export_session(session)
	snapshot.rule.players["2"].hero_runtime.boqing_slash_count = -1
	ctx.check(not Full.restore(snapshot).ok, "reject invalid skill count")
	session.close()
	var frame := BoFrame.new()
	ctx.eq(frame.step().error_code, &"HOST_RELEASED", "released host safe")
	ctx.end_test()

func _huijian() -> void:
	ctx.begin_test("Huijian blocks placement and existing judgment card, other delay still applies")
	var session := _bo()
	_begin(session, 3)
	var id := _give(session, 3, &"lebusishu")
	var legal: Array = session.kernel.action_validator().legal_targets(3, id, Enums.ActionKind.USE_CARD)
	ctx.check(not legal.has(2), "huijian seat 2 excluded from lebusishu legal targets")
	ctx.check(legal.has(1) and legal.has(4) and legal.has(5), "other seats remain legal targets")
	var err: String = session.kernel.action_validator().validate_use(3, id, [2])
	ctx.check(err.contains("始终免疫「乐不思蜀」"), "validate_use rejects targeting huijian")

	var bl := _give(session, 3, &"bingliangcunduan")
	var bl_legal: Array = session.kernel.action_validator().legal_targets(3, bl, Enums.ActionKind.USE_CARD)
	ctx.check(bl_legal.has(2), "other delays can target seat 2")
	ctx.check(not session.kernel.boqing.is_immune_indulgence(session.kernel, 2, &"bingliangcunduan"), "is_immune_indulgence false for bingliangcunduan")
	ctx.check(session.kernel.boqing.immune_indulgence(session.kernel, 2, &"lebusishu"), "immune_indulgence handles lebusishu")

	var prior := _give(session, 3, &"lebusishu")
	session.kernel.note_effect_origin(prior, 3)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(3), Zones.judgment(2), [prior], &"fixture", {}, true)).ok, "preexisting delayed card")
	var frame := preload("res://src/rules/settlement/delayed_trick_frame.gd").new()
	frame.source_seat_id = 2
	frame.target_seat_ids = [2]
	frame.local = {"card_id": prior, "judged_seat_id": 2}
	session.kernel.push_frame(frame)
	_drain(session)
	ctx.eq(session.store.card(prior).current_zone_id, Zones.DISCARD_PILE, "existing card cleaned up")
	ctx.check(not session.kernel.phase_skipped(2, Enums.Phase.PLAY), "existing card no skip")
	ctx.check(not session.kernel.boqing.immune_indulgence(session.kernel, 2, &"bingliangcunduan"), "other delays unaffected")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _jianmei() -> void:
	ctx.begin_test("Jianmei ignores all four armors including fire boost and damage cap")
	for armor in [&"baguazhen", &"tengjia", &"renwangdun", &"baiyinshizi"]:
		var session := _bo()
		_begin(session)
		_equip_bo(session, 3, armor)
		var before: int = session.store.player(3).health
		_play_bo(session, 2, &"sha", [3])
		_drain(session)
		ctx.eq(session.store.player(3).health, before - 1, "normal slash ignores " + str(armor))
		ctx.check(not session.kernel.journal.events.any(func(e): return e.get("context", {}).get("reason", "") == "baguazhen_confirm"), "no armor judgment")
		session.close()
	for armor in [&"tengjia", &"baiyinshizi"]:
		var session := _bo()
		_begin(session)
		_equip_bo(session, 3, armor)
		var id := _give(session, 2, &"huosha")
		session.kernel.new_slash_frame(2, [3], id, {"wine_boost": 1})
		_drain(session)
		ctx.check(session.kernel.journal.events.any(func(e): return e.get("action", "") == "armor_ignored"), "armor bypass logged")
		ctx.eq(session.store.player(3).health, 2, "two fire damage without cap/extra")
		session.close()
	ctx.end_test()

func _double_dodge(count: int) -> void:
	ctx.begin_test("Wushuang physical dodges count=" + str(count) + "; save after first")
	var session := _bo()
	_begin(session)
	for _i in range(count): _give(session, 3, &"shan")
	_play_bo(session, 2, &"sha", [3])
	ctx.check(_until(session, "slash_target_response"), "first response")
	for i in range(count):
		var request: RefCounted = session.state.pending_request
		ctx.eq(request.context.get("completed_responses", -1), i, "progress")
		_answer(session, {"card_ids": [request.card_candidates[0]]})
		if i == 0:
			ctx.check(_until(session, "slash_target_response"), "second response")
			var view := Observe.build(session.kernel, 3)
			ctx.eq(view.pending_request.context.get("required_responses", 0), 2, "visible double response")
			ctx.eq(view.pending_request.context.get("completed_responses", 0), 1, "visible progress")
			var restored := Full.restore(Full.export_session(session))
			ctx.check(restored.ok, "restore second response")
			if restored.ok:
				session.close()
				session = restored.session
	_drain(session)
	ctx.eq(session.store.player(3).health, 4 if count == 2 else 3, "only two dodges prevent damage")
	ctx.eq(session.kernel.journal.events.filter(func(e): return e.type == "SLASH_DODGED").size(), 1 if count == 2 else 0, "partial dodge never counts as dodged")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _duel_boqing(initiated: bool) -> void:
	ctx.begin_test("Wushuang requires two Slashes from the opponent; initiated=" + str(initiated))
	var session := _bo()
	_begin(session, 2 if initiated else 3)
	var bo_slash := _give(session, 2, &"sha")
	var bo_next_slash := _give(session, 2, &"sha") if not initiated else bo_slash
	var other_first := _give(session, 3, &"sha")
	var other_second := _give(session, 3, &"leisha")
	_play_bo(session, 2 if initiated else 3, &"juedou", [3 if initiated else 2])
	ctx.check(_until(session, "duel_response"), "duel first")
	if not initiated:
		ctx.eq(session.state.pending_request.seat_id, 2, "Bo responds first as the target")
		ctx.eq(session.state.pending_request.context.get("required_responses", 0), 1, "Bo requires one Slash")
		_answer(session, {"card_ids": [bo_slash]})
		ctx.check(_until(session, "duel_response"), "opponent first Slash")
	ctx.eq(session.state.pending_request.seat_id, 3, "opponent responds")
	ctx.eq(session.state.pending_request.context.get("required_responses", 0), 2, "opponent requires two Slashes")
	ctx.eq(session.state.pending_request.context.get("completed_responses", -1), 0, "first response starts at zero")
	_answer(session, {"card_ids": [other_first]})
	ctx.check(_until(session, "duel_response"), "second response")
	var view := Observe.build(session.kernel, 3)
	ctx.eq(session.state.pending_request.seat_id, 3, "opponent must supply second Slash")
	if session.state.pending_request.seat_id == 3:
		ctx.eq(view.pending_request.context.get("required_responses", 0), 2, "visible double response")
		ctx.eq(view.pending_request.context.get("completed_responses", 0), 1, "visible duel progress")
		ctx.eq(session.state.pending_request.card_candidates, [other_second], "first Slash cannot be reused")
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "restore mid double duel")
		if restored.ok:
			session.close()
			session = restored.session
		_answer(session, {"card_ids": [other_second]})
		ctx.check(_until(session, "duel_response"), "switch after two")
		ctx.eq(session.state.pending_request.seat_id, 2, "Bo responds after both")
		ctx.eq(session.state.pending_request.context.get("required_responses", 0), 1, "Bo requires one Slash")
		_answer(session, {"card_ids": [bo_next_slash]})
		ctx.check(_until(session, "duel_response"), "opponent's next round")
		ctx.eq(session.state.pending_request.seat_id, 3, "opponent responds again")
		ctx.eq(session.state.pending_request.context.get("required_responses", 0), 2, "each round requires two Slashes")
		ctx.eq(session.state.pending_request.context.get("completed_responses", -1), 0, "next round starts at zero")
	ctx.eq(session.store.player(2).hero_runtime.boqing_slash_count, 0, "played responses are not used Slashes")
	_drain(session)
	_snapshot(session)
	session.close()
	ctx.end_test()

func _multi_dodge() -> void:
	ctx.begin_test("Wushuang resets progress per target; first full dodge, second partial dodge")
	var session := _bo()
	var id := _give(session, 2, &"sha")
	_give(session, 3, &"shan")
	_give(session, 3, &"shan")
	_give(session, 4, &"shan")
	session.kernel.new_slash_frame(2, [3, 4], id)
	for seat in [3, 3, 4]:
		ctx.check(_until(session, "slash_target_response"), "response exists")
		ctx.eq(session.state.pending_request.seat_id, seat, "correct target")
		if seat == 4: ctx.eq(session.state.pending_request.context.completed_responses, 0, "new target starts at zero")
		_answer(session, {"card_ids": [session.state.pending_request.card_candidates[0]]})
	_drain(session)
	ctx.eq(session.store.player(3).health, 4, "first fully dodged")
	ctx.eq(session.store.player(4).health, 3, "second only one dodge")
	session.close()
	ctx.end_test()

func _duel_partial(initiated: bool) -> void:
	ctx.begin_test("Duel opponent loses after only one of two Slashes; initiated=" + str(initiated))
	var session := _bo()
	_begin(session, 2 if initiated else 3)
	var bo_slash := _give(session, 2, &"sha")
	var other := _give(session, 3, &"sha")
	_play_bo(session, 2 if initiated else 3, &"juedou", [3 if initiated else 2])
	ctx.check(_until(session, "duel_response"), "duel first")
	if not initiated:
		_answer(session, {"card_ids": [bo_slash]})
		ctx.check(_until(session, "duel_response"), "opponent first")
	_answer(session, {"card_ids": [other]})
	_drain(session)
	ctx.eq(session.store.player(3).health, 3, "partial pair loses")
	ctx.eq(session.store.player(2).health, 4, "Bo wins")
	session.close()
	ctx.end_test()

func _duel_legacy_save() -> void:
	ctx.begin_test("Older save resumes Boqing's Duel with the double response prompt")
	var session := _bo()
	_begin(session)
	var other_slash := _give(session, 3, &"sha")
	_play_bo(session, 2, &"juedou", [3])
	ctx.check(_until(session, "duel_response"), "duel first")
	session.state.pending_request.context["required_responses"] = 1
	session.kernel.stack.top().local.context["required_responses"] = 1
	var snapshot := Full.export_session(session)
	session.close()
	snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = "f29c96a57265d554743c0efc462ce7ff1fa018215593e18ea7b283d44fafe656"
	var restored := Full.restore(snapshot)
	ctx.check(restored.ok, "restore previous catalog and prompt")
	if restored.ok:
		session = restored.session
		var view := Observe.build(session.kernel, 3)
		ctx.eq(view.pending_request.context.get("required_responses", 0), 2, "restored first prompt requires two Slashes")
		_answer(session, {"card_ids": [other_slash]})
		_drain(session)
		ctx.eq(session.store.player(3).health, 3, "single Slash still loses after restoring")
		ctx.eq(session.store.player(2).health, 4, "Bo wins after restoring")
		session.close()
	ctx.end_test()

func _chain_boqing() -> void:
	ctx.begin_test("Jiandun prevents sourceless elemental chain damage, leaves other chain settlement intact")
	var session := _bo()
	_begin(session, 3)
	session.store.player(2).set_flag(Enums.StateFlag.CHAINED, true)
	session.store.player(3).set_flag(Enums.StateFlag.CHAINED, true)
	_give(session, 2, &"sha")
	_give(session, 2, &"leisha")
	session.kernel.start_damage(-1, 3, 1, Cards.DamageAttribute.FIRE, &"fixture")
	if _until(session, "boqing_jiandun"):
		_answer(session, {"card_ids": session.state.pending_request.card_candidates.slice(0, 2)})
	else: ctx.check(false, "chain child prevention")
	_drain(session)
	ctx.eq(session.store.player(3).health, 3, "origin damaged")
	ctx.eq(session.store.player(2).health, 4, "child prevented")
	ctx.check(session.store.player(2).has_flag(Enums.StateFlag.CHAINED), "prevented child remains chained")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _quanjian_boqing() -> void:
	ctx.begin_test("fixed five uses with and without crossbow; optional per-use draw; sixth illegal")
	for crossbow in [false, true]:
		var session := _bo()
		_begin(session)
		if crossbow: _equip_bo(session, 2, &"zhugeliannu")
		session.store.player(3).health = 30
		session.store.player(3).max_health = 30
		ctx.eq(session.kernel.action_validator().slash_limit_per_turn(2), 5, "fixed five")
		for i in range(5):
			_play_bo(session, 2, &"sha", [3])
			ctx.check(_until(session, "boqing_draw_offer"), "draw optional per use")
			var before: int = session.kernel.hand_count(2)
			_answer(session, {"option": "摸一张牌" if i % 2 == 0 else "pass"})
			_drain(session)
			ctx.eq(session.kernel.hand_count(2), before + (1 if i % 2 == 0 else 0), "draw or decline")
		ctx.eq(session.store.player(2).hero_runtime.boqing_slash_count, 5, "five uses counted")
		var sixth := _give(session, 2, &"sha")
		ctx.check(session.kernel.action_validator().validate_use(2, sixth, [3]) != "", "sixth rejected")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _vision_boqing() -> void:
	ctx.begin_test("Zhangba virtual use counts and offers draw")
	var session := _bo()
	_begin(session)
	_equip_bo(session, 2, &"zhangbashemao")
	var first := _give(session, 2, &"shan")
	var second := _give(session, 2, &"shan")
	var frame := Vision.new()
	frame.source_seat_id = 2
	frame.target_seat_ids = [3]
	session.kernel.push_frame(frame)
	ctx.check(_until(session, "vision_slash_cards"), "select two")
	_answer(session, {"card_ids": [first, second]})
	ctx.check(_until(session, "boqing_draw_offer"), "virtual draw")
	ctx.eq(session.store.player(2).hero_runtime.boqing_slash_count, 1, "virtual use counted")
	_drain(session)
	_snapshot(session)
	session.close()
	ctx.end_test()

func _end_boqing() -> void:
	ctx.begin_test("actual turn end draws 5-x including zero uses and stale prior-turn count")
	for count in range(6):
		var session := _bo()
		_begin(session)
		session.store.player(2).hero_runtime.boqing_slash_turn = session.state.turn.turn_number
		session.store.player(2).hero_runtime.boqing_slash_count = count
		var frame := Turn.new()
		frame.local = {"seat_id": 2}
		frame.step_cursor = 2
		session.kernel.push_frame(frame)
		ctx.check(session.kernel.step_once().status != &"ERROR", "real turn end")
		ctx.eq(session.kernel.hand_count(2), 5 - count, "end draw " + str(count))
		session.close()
	var session := _bo()
	_begin(session)
	session.store.player(2).hero_runtime.boqing_slash_count = 5
	session.kernel.boqing.turn_end(session.kernel, 2)
	ctx.eq(session.kernel.hand_count(2), 5, "stale prior-turn counter ignored")
	session.close()
	ctx.end_test()

func _jiandun_boqing() -> void:
	ctx.begin_test("Jiandun exact two actual Slashes, cancel/activate, mid-choice restore, no private leak")
	for activate in [false, true]:
		var session := _bo()
		var ids := [_give(session, 2, &"huosha"), _give(session, 2, &"leisha")]
		var wrong := _give(session, 2, &"shan")
		session.kernel.start_damage(3, 2, 3, Cards.DamageAttribute.THUNDER, &"fixture")
		ctx.check(_until(session, "boqing_jiandun"), "damage prompt")
		var request: RefCounted = session.state.pending_request
		ctx.eq(request.min_count, 2, "exact two")
		ctx.eq(request.max_count, 2, "max two")
		var view := Observe.build(session.kernel, 2)
		ctx.check(not session.submit_decision(2, Codec.encode(view.pending_request, {"card_ids": [ids[0], wrong]})).accepted, "non Slash rejected")
		ctx.check(not session.submit_decision(2, Codec.encode(view.pending_request, {"card_ids": [ids[0]]})).accepted, "single card rejected")
		ctx.check(not Observe.build(session.kernel, 3).pending_request.has("card_candidates"), "other seat cannot see candidate IDs")
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "restore skill prompt")
		if restored.ok:
			session.close()
			session = restored.session
		_answer(session, {"card_ids": ids} if activate else {"pass": true})
		_drain(session)
		ctx.eq(session.store.player(2).health, 4 if activate else 1, "prevent full damage or take damage")
		for id in ids: ctx.eq(session.store.card(id).current_zone_id, Zones.DISCARD_PILE if activate else Zones.hand(2), "cost atomic")
		ctx.eq(session.store.player(2).hero_runtime.boqing_slash_count, 0, "discarding Slashes does not count as using")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _jiandun_boundaries() -> void:
	ctx.begin_test("Jiandun no prompt with one Slash, no HP loss trigger, Mingbai bypass")
	var session := _bo()
	_give(session, 2, &"sha")
	session.kernel.start_damage(-1, 2, 1, Cards.DamageAttribute.NORMAL, &"fixture")
	_drain(session)
	ctx.eq(session.store.player(2).health, 3, "one cannot activate")
	_give(session, 2, &"leisha")
	session.kernel.longgong.push(session.kernel, "lose_hp", 2, [2], {"amount": 1, "cause": "fixture"})
	_drain(session)
	ctx.eq(session.store.player(2).health, 2, "HP loss unaffected")
	session.close()
	session = _make("boqing", 2, [{"seat_id": 1, "hero_id": "jiantian_tazhu"}])
	_give(session, 2, &"sha")
	_give(session, 2, &"leisha")
	_begin(session, 3)
	_play_bo(session, 3, &"juedou", [2])
	ctx.check(_until(session, "jiantian_mingbai"), "Mingbai offer")
	_answer(session, {"option": "发动命败"})
	_drain(session)
	ctx.eq(session.store.player(2).health, 3, "forced hit bypasses Jiandun")
	ctx.check(not session.kernel.journal.events.any(func(e): return e.get("context", {}).get("reason", "") == "boqing_jiandun"), "no forbidden prevention prompt")
	session.close()
	ctx.end_test()

func _ai_boqing() -> void:
	ctx.begin_test("5 and 8 seat AI full match including all six formal heroes")
	for seats in [5, 8]:
		var session := Session.new()
		var heroes := [{"seat_id": 1, "hero_id": "boqing"}, {"seat_id": 2, "hero_id": "wuyong"}, {"seat_id": 3, "hero_id": "qinbaisheng"}, {"seat_id": 4, "hero_id": "longgong"}, {"seat_id": 5, "hero_id": "jiantian_tazhu"}]
		if seats == 8: heroes.append({"seat_id": 6, "hero_id": "fangfei_xianzi"})
		ctx.check(session.create_default_test_f2_session(20261014, seats, StringName("classic_identity_%d" % seats), {"original_heroes": heroes}), "AI match setup")
		var ai := AI.new()
		ai.configure("hard")
		for _i in range(4000):
			var result: RefCounted = session.advance()
			if result.status == &"FINISHED": break
			if result.status == &"ERROR": ctx.check(false, result.message); break
			var request: RefCounted = session.state.pending_request
			if request == null: continue
			var view := Observe.build(session.kernel, request.seat_id)
			var choice := ai.choose(view, view.pending_request)
			ctx.check(choice.ok, "AI chooses")
			if not choice.ok: break
			ctx.check(session.submit_decision(request.seat_id, Codec.encode(view.pending_request, choice.payload)).accepted, "AI accepted")
		ctx.check(session.kernel.finished, "match finished " + str(seats))
		print("BOQING_MATCH seats=%d turns=%d finished=%s" % [seats, session.state.turn.turn_number, session.kernel.finished])
		_snapshot(session)
		session.close()
	ctx.end_test()
