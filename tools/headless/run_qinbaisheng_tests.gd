extends "res://tools/headless/run_jiantian_tests.gd"
const Play = preload("res://src/rules/turns/play_frame.gd")
const Vision = preload("res://src/rules/settlement/vision_frame.gd")
const Recast = preload("res://src/rules/settlement/recast_frame.gd")
const Delayed = preload("res://src/rules/settlement/delayed_trick_frame.gd")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/Qinbaisheng"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("qinbaisheng")
	_catalog()
	_timing()
	_hunya_cards()
	_hunya_armor()
	_hunya_delayed()
	_hunya_vision_recast()
	_hunya_nullify()
	_hunya_expiry()
	for quota in [1, 2, 5, 6]: _hunya_combo(quota)
	_hunya_combo_armor()
	_combo([])
	_combo([1, 3])
	_combo([1, 2, 3, 4, 5])
	_combo_prevented()
	_combo_death()
	_combo_cancel()
	_tongfeng()
	_tongfeng_mingge()
	_quanjian_mingge()
	_snapshot_continue()
	_ai_matches()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("秦百胜规则验证", "3/3 · 幽魂 · 七转篇影宗篇", "run_qinbaisheng_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _qin() -> RefCounted:
	return _make("qinbaisheng", 2)

func _catalog() -> void:
	ctx.begin_test("formal catalog, 3/3 health and Youhun faction")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "catalog")
	for chapter in ["gusha_rank_seven", "gusha_shadow_sect"]:
		var rows: Array = catalog.heroes("gusha", chapter).filter(func(hero: Dictionary): return hero.hero_id == "qinbaisheng")
		ctx.eq(rows.size(), 1, "one Qinbaisheng in " + chapter)
		ctx.eq(rows[0].hero_id, "qinbaisheng", "independent chapter membership")
	ctx.eq(catalog.find("qinbaisheng").chapter_ids, ["gusha_rank_seven", "gusha_shadow_sect"], "two independent chapters")
	ctx.eq(catalog.heroes("gusha").filter(func(hero: Dictionary): return hero.hero_id == "qinbaisheng").size(), 1, "hero catalog remains unique")
	var session := _qin()
	ctx.eq(session.store.player(2).health, 3, "initial3")
	ctx.eq(session.store.player(2).max_health, 3, "max3")
	ctx.eq(session.store.player(2).faction_id, &"youhun", "faction")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _timing() -> void:
	ctx.begin_test("Hunya after judgment and draw, before first play action; skipped phase no prompt")
	for skipped in [false, true]:
		var session := _qin()
		_give(session, 2, &"shan")
		if skipped: session.kernel.add_skipped_phase(2, Enums.Phase.PLAY)
		var turn := Turn.new()
		turn.local = {"seat_id": 2}
		session.kernel.push_frame(turn)
		var found := false
		for _i in range(150):
			if session.state.frames.is_empty(): break
			var result: RefCounted = session.kernel.step_once()
			ctx.check(result.status != &"ERROR", "timing advance")
			if session.state.pending_request != null:
				if session.state.pending_request.context.get("reason", "") == "qinbaisheng_hunya": found = true; break
				_auto_answer(session)
		ctx.eq(found, not skipped, "skip suppresses phase-start trigger")
		if found:
			ctx.eq(session.state.turn.phase, Enums.Phase.PLAY, "entered play")
			var judgment_ended := -1
			var draw_ended := -1
			var play_started := -1
			for event in session.kernel.journal.events:
				if event.type == "PHASE_ENDED" and event.phase == Enums.Phase.JUDGMENT: judgment_ended = event.seq
				if event.type == "PHASE_ENDED" and event.phase == Enums.Phase.DRAW: draw_ended = event.seq
				if event.type == "PHASE_STARTED" and event.phase == Enums.Phase.PLAY: play_started = event.seq
			ctx.check(judgment_ended > 0 and draw_ended > judgment_ended and play_started > draw_ended, "phase event order")
			ctx.eq(session.kernel.hand_count(2), 3, "normal draw precedes Hunya")
			_snapshot(session)
		session.close()
	ctx.end_test()

func _prepare_hunya(session: RefCounted, count: int) -> void:
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var cost: Array = []
	for _i in range(count): cost.append(_give(session, 2, &"shan"))
	session.kernel.qinbaisheng.play_start(session.kernel, 2)
	if _until(session, "qinbaisheng_hunya"):
		_answer(session, {"card_ids": cost})
		_drain(session)
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, count, "discard quota")
	for id in cost: ctx.eq(session.store.card(id).current_zone_id, Zones.DISCARD_PILE, "actual discard")

func _hunya_cards() -> void:
	ctx.begin_test("blocked Slash, Duel, AOE, nullify; later normal card responds")
	for definition in [&"sha", &"juedou", &"nanmanruqin", &"wanjianqifa", &"wuzhongshengyou"]:
		var session := _qin()
		_prepare_hunya(session, 1)
		for seat in [1, 3, 4, 5]:
			_give(session, seat, &"shan")
			_give(session, seat, &"sha")
			_give(session, seat, &"wuxiekeji")
		var targets := [3]
		if definition in [&"nanmanruqin", &"wanjianqifa"]: targets = [1, 3, 4, 5]
		if definition == &"wuzhongshengyou": targets = [2]
		_use(session, 2, definition, targets)
		var responses := 0
		for _i in range(400):
			if session.state.frames.is_empty(): break
			var result: RefCounted = session.kernel.step_once()
			ctx.check(result.status != &"ERROR", "unrespondable " + str(definition))
			if session.state.pending_request != null:
				responses += 1
				_auto_answer(session)
		ctx.eq(responses, 0, "no response requests " + str(definition))
		ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "single use consumed")
		_snapshot(session)
		_use(session, 2, &"juedou", [3])
		ctx.check(_until(session, "nullify_window"), "later normal trick has nullify window")
		session.close()
	ctx.end_test()

func _equip(session: RefCounted, seat: int, definition: StringName) -> void:
	var id := _give(session, seat, definition)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(Zones.hand(seat), Zones.equipment(seat), [id], &"fixture_equip", {}, true)).ok, "equip")

func _hunya_armor() -> void:
	ctx.begin_test("Hunya blocks Bagua but retains Tengjia, Lion and skill immunity")
	for armor in [&"baguazhen", &"tengjia", &"baiyinshizi"]:
		var session := _qin()
		_prepare_hunya(session, 1)
		_equip(session, 3, armor)
		var before: int = session.store.player(3).health
		_use(session, 2, &"sha", [3])
		_drain(session)
		ctx.eq(session.store.player(3).health, before if armor == &"tengjia" else before - 1, "armor remains except Bagua response")
		ctx.check(not session.kernel.journal.events.any(func(e: Dictionary): return e.get("type", "") == "CHOICE_REQUESTED" and e.get("context", {}).get("reason", "").begins_with("baguazhen")), "no Bagua ask")
		session.close()
	ctx.end_test()

func _hunya_delayed() -> void:
	ctx.begin_test("all delayed tricks consume Hunya once but judgment remains respondable after save/load")
	for definition in [&"lebusishu", &"bingliangcunduan", &"shandian"]:
		var session := _qin()
		_prepare_hunya(session, 1)
		var nullify_id := _give(session, 3, &"wuxiekeji")
		var target := 2 if definition == &"shandian" else 3
		var id := _use(session, 2, definition, [target])
		var use: RefCounted = session.kernel.stack.top()
		_drain(session)
		ctx.check(not use.local.get("unrespondable", false), "delayed use frame retains no response ban")
		ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "delayed use consumes quota")
		ctx.eq(session.store.card(id).current_zone_id, Zones.judgment(target), "placed in judgment")
		var snapshot := Full.export_session(session)
		ctx.check(not snapshot.rule.cards[str(id)].has("hunya_delayed_block"), "no delayed response state saved")
		# Obsolete physical-card flags, if present in a prior snapshot shape,
		# are ignored rather than reintroduced into live card state.
		snapshot.rule.cards[str(id)]["hunya_delayed_block"] = true
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "restore placed delayed: " + str(restored.get("error", "")))
		if restored.ok:
			session.close()
			session = restored.session
			ctx.check(not Full.export_session(session).rule.cards[str(id)].has("hunya_delayed_block"), "obsolete flag not resaved")
		session.state.turn.begin_turn(target, int(session.state.turn.turn_number) + 1)
		session.state.turn.enter_phase(Enums.Phase.JUDGMENT, Enums.Phase.JUDGMENT)
		var delayed := Delayed.new()
		delayed.local = {"card_id": id, "judged_seat_id": target}
		session.kernel.push_frame(delayed)
		var responded := false
		for _i in range(8):
			if not _until(session, "nullify_window"): break
			if session.state.pending_request.seat_id == 3:
				ctx.check(session.state.pending_request.card_candidates.has(nullify_id), "legal judgment Nullify candidate")
				_snapshot(session)
				_answer(session, {"card_ids": [nullify_id]})
				responded = true
				break
			_auto_answer(session)
		ctx.check(responded, "judgment permits actual Nullify " + str(definition))
		_drain(session)
		ctx.eq(session.store.card(nullify_id).current_zone_id, Zones.DISCARD_PILE, "Nullify consumed")
		ctx.eq(session.store.card(id).current_zone_id, Zones.DISCARD_PILE, "delayed canceled and discarded")
		ctx.check(not session.kernel.journal.events.any(func(event: Dictionary): return event.get("action", "") == "judgment_revealed"), "canceled trick has no judgment")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _hunya_vision_recast() -> void:
	ctx.begin_test("equipment use consumes Hunya; recast does not; vision Slash counts once")
	var session := _qin()
	_prepare_hunya(session, 2)
	_use(session, 2, &"zhangbashemao", [2])
	_drain(session)
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 1, "equipment counts")
	var chain := _give(session, 2, &"tiesuolianhuan")
	var recast := Recast.new()
	recast.source_seat_id = 2
	recast.local = {"card_id": chain}
	session.kernel.push_frame(recast)
	_drain(session)
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 1, "recast not use")
	_give(session, 2, &"shan")
	_give(session, 3, &"shan")
	var vision := Vision.new()
	vision.source_seat_id = 2
	vision.target_seat_ids = [3]
	session.kernel.push_frame(vision)
	if _until(session, "vision_slash_cards"):
		_answer(session, {"card_ids": session.state.pending_request.card_candidates.slice(0, 2)})
		_drain(session)
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "vision counts once")
	ctx.eq(session.store.player(3).health, 3, "vision cannot dodge")
	session.close()
	ctx.end_test()

func _start_combo(session: RefCounted) -> void:
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	session.kernel.qinbaisheng.push(session.kernel, "quanjian", 2)
	if _until(session, "qinbaisheng_quanjian"):
		_snapshot(session)
		_answer(session, {"targets": [3]})

func _hunya_nullify() -> void:
	ctx.begin_test("Hunya covers a used Nullify and prevents counter-Nullify")
	var session := _qin()
	var id := _give(session, 2, &"wuxiekeji")
	_give(session, 3, &"wuxiekeji")
	_use(session, 1, &"wuzhongshengyou", [1])
	ctx.check(session.kernel.step_once().status != &"ERROR", "declare inserted card before switching turn fixture")
	session.state.turn.turn_seat_id = 2
	session.store.player(2).hero_runtime.hunya_remaining = 1
	var used := false
	var later_asks := 0
	for _i in range(150):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		ctx.check(result.status != &"ERROR", "nullify advance: " + result.message)
		if result.status == &"ERROR": break
		if session.state.pending_request == null: continue
		if used: later_asks += 1
		if session.state.pending_request.seat_id == 2 and not used:
			_answer(session, {"card_ids": [id]})
			used = true
		else: _auto_answer(session)
	ctx.check(used, "uses Nullify")
	ctx.eq(later_asks, 0, "no counter-response")
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "Nullify consumes use quota")
	ctx.eq(session.store.card(id).current_zone_id, Zones.DISCARD_PILE, "normal cleanup")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _hunya_expiry() -> void:
	ctx.begin_test("Hunya decline and unused quota clears at play-phase end")
	var session := _qin()
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var id := _give(session, 2, &"shan")
	session.kernel.qinbaisheng.play_start(session.kernel, 2)
	if _until(session, "qinbaisheng_hunya"):
		_answer(session, {"pass": true})
	_drain(session)
	ctx.eq(session.store.card(id).current_zone_id, Zones.hand(2), "decline retains hand")
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "decline no quota")
	session.store.player(2).hero_runtime.hunya_remaining = 2
	var play := Play.new()
	play.source_seat_id = 2
	play.local = {"seat_id": 2}
	play.step_cursor = 1
	session.kernel.push_frame(play)
	_drain(session)
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "unused quota expires")
	session.state.turn.enter_phase(Enums.Phase.DISCARD, Enums.Phase.DISCARD)
	ctx.check(not session.kernel.qinbaisheng.consume_use(session.kernel, 2), "not active outside play")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _combo(dodges: Array) -> void:
	ctx.begin_test("five virtual Slashes, increasing damage only on actual hits " + str(dodges))
	var session := _qin()
	session.store.player(3).max_health = 40
	session.store.player(3).health = 40
	for _i in range(5): _give(session, 3, &"shan")
	session.store.player(2).set_flag(Enums.StateFlag.JIU_BOOST_READY, true)
	_start_combo(session)
	var asks := 0
	for _i in range(350):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		ctx.check(result.status != &"ERROR", "combo advance")
		if session.state.pending_request != null:
			asks += 1
			if dodges.has(asks): _answer(session, {"card_ids": [session.state.pending_request.card_candidates[0]]})
			else: _auto_answer(session)
	ctx.eq(asks, 5, "five dodge windows")
	var expected: Array = []
	var hits := 0
	for index in range(1, 6):
		if dodges.has(index): continue
		expected.append(1 + hits)
		hits += 1
	var applied: Array = []
	for event in session.kernel.journal.events:
		if event.type == "DAMAGE_APPLIED": applied.append(event.amount)
	ctx.eq(applied, expected, "progressive damage")
	ctx.eq(session.store.player(2).health, 1, "HP loss to1")
	ctx.eq(session.kernel.slash_used_this_turn(), 0, "played not used quota")
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "no Hunya without activation")
	ctx.check(session.store.player(2).has_flag(Enums.StateFlag.JIU_BOOST_READY), "played does not consume wine")
	var projected := Projector.project(session.kernel, session.kernel.journal.events, 1)
	var virtuals: Array = projected.events.filter(func(e: Dictionary): return e.type == "CARD_RESPONDED" and e.payload.get("skill_id", "") == "quanjian")
	ctx.eq(virtuals.size(), 5, "five distinct public virtual faces")
	for i in range(5): ctx.eq(virtuals[i].payload.slash_index, i + 1, "separate sequence")
	ctx.check(session.kernel.qinbaisheng.play_actions(session.kernel, 2).is_empty(), "limited consumed")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _hunya_combo(quota: int) -> void:
	ctx.begin_test("Hunya blocks each Quanjian Slash until quota expires, including restore: " + str(quota))
	var session := _qin()
	_prepare_hunya(session, quota)
	session.store.player(3).max_health = 40
	session.store.player(3).health = 40
	for _i in range(5): _give(session, 3, &"shan")
	session.store.player(2).set_flag(Enums.StateFlag.JIU_BOOST_READY, true)
	_start_combo(session)
	var restored_slashes := 0
	var response_indices: Array = []
	for _i in range(350):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		ctx.check(result.status != &"ERROR", "Hunya combo advance: " + result.message)
		if result.status == &"ERROR": break
		var top: RefCounted = session.kernel.stack.top()
		var declared: int = session.kernel.journal.events.filter(func(e: Dictionary): return e.type == "CARD_RESPONDED" and e.get("skill_id", "") == "quanjian").size()
		if declared > restored_slashes and top != null and top.kind_token() == "SLASH" and top.step_cursor == 0:
			ctx.eq(top.local.get("unrespondable", false), declared <= quota, "virtual Slash carries response ban only within quota")
			ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, maxi(0, quota - declared), "each Slash consumes once on declaration")
			var restored := Full.restore(Full.export_session(session))
			ctx.check(restored.ok, "restore virtual Slash " + str(declared))
			if restored.ok:
				ctx.eq(Full.summaries(restored.session), Full.summaries(session), "same combo and response ban after restore")
				session.close()
				session = restored.session
			restored_slashes = declared
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		ctx.eq(request.context.get("reason", ""), "slash_target_response", "only normal Slash responses")
		response_indices.append(declared)
		ctx.check(declared > quota, "blocked Slashes never request Dodge")
		_answer(session, {"card_ids": [request.card_candidates[0]]})
	var blocked := mini(quota, 5)
	ctx.eq(restored_slashes, 5, "save/load exercised before each of the five Slashes resolves")
	ctx.check(session.state.frames.is_empty(), "five Slashes completed")
	ctx.eq(response_indices, range(blocked + 1, 6), "only later Slashes allow Dodge")
	ctx.eq(session.store.player(3).health, 40 - blocked * (blocked + 1) / 2, "blocked hits build progressive damage")
	ctx.eq(session.kernel.hand_count(3), blocked, "Dodge retained for each blocked Slash")
	ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, maxi(0, quota - 5), "each virtual Slash consumes one Hunya charge")
	ctx.eq(session.kernel.journal.events.filter(func(e: Dictionary): return e.get("action", "") == "hunya_consumed").size(), blocked, "no extra consumption on restore")
	ctx.eq(session.kernel.slash_used_this_turn(), 0, "Quanjian keeps ordinary Slash limit")
	ctx.check(session.store.player(2).has_flag(Enums.StateFlag.JIU_BOOST_READY), "Quanjian keeps wine")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _hunya_combo_armor() -> void:
	ctx.begin_test("Hunya Quanjian blocks Bagua responses and retains Tengjia immunity")
	for armor in [&"baguazhen", &"tengjia"]:
		var session := _qin()
		_prepare_hunya(session, 5)
		_equip(session, 3, armor)
		session.store.player(3).health = 40
		session.store.player(3).max_health = 40
		_give(session, 3, &"shan")
		_start_combo(session)
		_drain(session)
		ctx.eq(session.store.player(3).health, 40 if armor == &"tengjia" else 25, "response ban preserves passive immunity")
		ctx.check(not session.kernel.journal.events.any(func(e: Dictionary): return e.type == "CHOICE_REQUESTED" and e.get("context", {}).get("reason", "") in ["slash_target_response", "baguazhen_confirm"]), "no Dodge or Bagua window")
		ctx.eq(session.kernel.hand_count(3), 1, "Dodge remains in hand")
		ctx.eq(session.store.player(2).hero_runtime.hunya_remaining, 0, "immune Slashes still consume charges")
		session.close()
	ctx.end_test()

func _combo_prevented() -> void:
	ctx.begin_test("damage prevention does not count as a hit")
	var session := _make("qinbaisheng", 2, [{"seat_id": 3, "hero_id": "longgong"}])
	_equip(session, 3, &"tengjia")
	_start_combo(session)
	_drain(session)
	ctx.eq(session.store.player(3).health, 2, "all five immune")
	ctx.eq(session.kernel.journal.events.filter(func(e: Dictionary): return e.get("action", "") == "quanjian_hit").size(), 0, "no hit increments")
	ctx.eq(session.kernel.journal.events.filter(func(e: Dictionary): return e.type == "CARD_RESPONDED" and e.get("skill_id", "") == "quanjian").size(), 5, "still plays five immune Slashes")
	session.close()
	session = _make("qinbaisheng", 2, [{"seat_id": 3, "hero_id": "longgong"}])
	_top(session, [0, 0, 0, 0, 0])
	_start_combo(session)
	for _i in range(400):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		ctx.check(result.status != &"ERROR", "Longjia combo advance")
		if session.state.pending_request == null: continue
		if session.state.pending_request.context.get("reason", "") == "longgong_longjia": _answer(session, {"option": "发动龙甲"})
		else: _auto_answer(session)
	ctx.eq(session.store.player(3).health, 2, "five black Longjia judgments prevent damage")
	ctx.eq(session.kernel.journal.events.filter(func(e: Dictionary): return e.get("action", "") == "quanjian_hit").size(), 0, "prevented damage never increments combo")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _combo_death() -> void:
	ctx.begin_test("target death stops combo, later ordinary Slash has no combo bonus")
	var session := _qin()
	session.store.player(3).health = 1
	_start_combo(session)
	_drain(session)
	ctx.check(not session.store.player(3).alive, "target dies after first Slash")
	ctx.eq(session.kernel.journal.events.filter(func(e: Dictionary): return e.type == "CARD_RESPONDED" and e.get("skill_id", "") == "quanjian").size(), 1, "stop on dead target")
	_use(session, 2, &"sha", [1])
	_drain(session)
	ctx.eq(session.store.player(1).health, 4, "lord takes ordinary1 after combo")
	session.close()
	ctx.end_test()

func _combo_cancel() -> void:
	ctx.begin_test("cancel, self target rejection and unavailable second activation")
	var session := _qin()
	session.kernel.qinbaisheng.push(session.kernel, "quanjian", 2)
	if _until(session, "qinbaisheng_quanjian"):
		var observation := Observe.build(session.kernel, 2)
		ctx.check(not session.submit_decision(2, Codec.encode(observation.pending_request, {"targets": [2]})).accepted, "self target rejected")
		_answer(session, {"targets": []})
	_drain(session)
	ctx.check(not session.store.player(2).hero_runtime.quanjian_used, "cancel preserves limitation")
	ctx.eq(session.store.player(2).health, 3, "cancel no HP cost")
	session.store.player(2).health = 1
	_start_combo(session)
	_drain(session)
	ctx.eq(session.store.player(2).health, 1, "can use at1 without damage")
	ctx.check(session.store.player(2).hero_runtime.quanjian_used, "used at1")
	session.close()
	ctx.end_test()

func _tongfeng() -> void:
	ctx.begin_test("death trigger, loss vs damage, flipped toggle, sourceless and protection")
	for killer in [1, 3, -1]:
		for flipped in [false, true]:
			var session := _qin()
			if killer > 0: session.store.player(killer).set_flag(Enums.StateFlag.FLIPPED, flipped)
			session.kernel.start_death(2, killer, &"qin_fixture")
			_drain(session)
			if killer > 0:
				ctx.eq(session.store.player(killer).health, 1, "killer down to1")
				ctx.eq(session.store.player(killer).has_flag(Enums.StateFlag.FLIPPED), not flipped, "turn over toggles")
			ctx.eq(session.kernel.journal.events.filter(func(e: Dictionary): return e.type == "DAMAGE_APPLIED").size(), 0, "not damage")
			_snapshot(session)
			session.close()
	var session := _make("qinbaisheng", 2, [{"seat_id": 3, "hero_id": "fangfei_xianzi"}])
	session.state.story_runtime.round = 1
	session.kernel.start_death(2, 3, &"qin_fixture")
	_drain(session)
	ctx.eq(session.store.player(3).health, 3, "source-aware fairy protection")
	ctx.check(not session.store.player(3).has_flag(Enums.StateFlag.FLIPPED), "protected not flipped")
	session.close()
	ctx.end_test()

func _tongfeng_mingge() -> void:
	ctx.begin_test("Tongfeng stops at one HP against level-three Mingge in 2v2")
	for initial_health in [3, 2, 1]:
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(596827985, 4, &"team_2v2", {
			"deal_starting_hands": false,
			"original_heroes": [
				{"seat_id": 1, "hero_id": "qinbaisheng"},
				{"seat_id": 2, "hero_id": "fangfei_xianzi"},
				{"seat_id": 3, "hero_id": "fengjiuge"},
				{"seat_id": 4, "hero_id": "honglian_mozun"},
			],
		}), "2v2 setup: " + session.setup_error)
		session.state.frames.clear()
		session.state.pending_request = null
		session.state.story_runtime.round = 4
		var host: RefCounted = session.kernel
		host.fengjiuge.advance(host, 3, 3)
		ctx.check(host.fengjiuge.penalized_at_level_three(host, 4), "Mingge applies to same-camp Honglian at level three")
		var killer: RefCounted = session.store.player(4)
		killer.health = initial_health
		session.store.player(1).health = 1
		_use(session, 4, &"sha", [1])
		_drain(session)
		ctx.check(not session.store.player(1).alive, "Honglian's Slash kills Qinbaisheng")
		ctx.eq([killer.health, killer.alive, killer.dying, killer.hero_runtime.fortune], [1, true, false, 9], "Tongfeng leaves Honglian at one HP without spending fortune")
		if initial_health == 3:
			ctx.eq(killer.hero_runtime.before_dying_hp, 2, "Mingge first reduces HP to two before Tongfeng deducts the rest")
		ctx.check(killer.has_flag(Enums.StateFlag.FLIPPED), "Honglian turns face down")
		var losses: Array = session.journal.events.filter(func(e: Dictionary): return e.type == "HEALTH_LOST" and e.get("cause") == "tongfeng")
		ctx.eq(losses.size(), 1, "Tongfeng records one HP-loss event")
		if losses.size() == 1:
			ctx.eq([losses[0].amount, losses[0].health_before, losses[0].health_after], [initial_health - 1, initial_health, 1], "log reports the actual loss")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _quanjian_mingge() -> void:
	ctx.begin_test("Quanjian costs HP down to one against level-three Mingge")
	var session := _make("qinbaisheng", 2, [{"seat_id": 3, "hero_id": "fengjiuge"}])
	session.state.story_runtime["fengjiuge_seat"] = 3
	var host: RefCounted = session.kernel
	host.fengjiuge.advance(host, 3, 3)
	ctx.check(host.fengjiuge.penalized_at_level_three(host, 2), "Mingge applies to Qinbaisheng")
	session.store.player(3).max_health = 20
	session.store.player(3).health = 20
	_start_combo(session)
	_drain(session)
	ctx.eq(session.store.player(2).health, 1, "Qinbaisheng pays down to one HP")
	ctx.check(session.store.player(2).alive, "Qinbaisheng survives the skill cost")
	ctx.eq(session.store.player(3).health, 5, "all five Slashes still resolve")
	session.close()
	ctx.end_test()

func _snapshot_continue() -> void:
	ctx.begin_test("save/load mid combo reproduces remaining Slashes and final state")
	var session := _qin()
	session.store.player(3).health = 40
	session.store.player(3).max_health = 40
	_give(session, 3, &"shan")
	_start_combo(session)
	if _until(session, "slash_target_response"):
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "restore during first Slash")
		if restored.ok:
			_drain(session)
			_drain(restored.session)
			ctx.eq(Full.summaries(restored.session), Full.summaries(session), "identical continuation")
			restored.session.close()
	session.close()
	ctx.end_test()

func _ai_matches() -> void:
	ctx.begin_test("five and eight seat full matches with all formal heroes")
	for seats in [5, 8]:
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(20261013, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 1, "hero_id": "qinbaisheng"}, {"seat_id": 2, "hero_id": "longgong"}, {"seat_id": 3, "hero_id": "jiantian_tazhu"}, {"seat_id": 4, "hero_id": "fangfei_xianzi"}]}), "full match setup")
		var ai := AI.new()
		ai.configure("hard")
		for _i in range(3000):
			var result: RefCounted = session.advance()
			if result.status == &"FINISHED": break
			if result.status == &"ERROR": ctx.check(false, result.message); break
			if session.state.pending_request == null: continue
			var seat: int = session.state.pending_request.seat_id
			var view := Observe.build(session.kernel, seat)
			var choice := ai.choose(view, view.pending_request)
			ctx.check(choice.ok, "AI chooses visible request")
			if not choice.ok: break
			ctx.check(session.submit_decision(seat, Codec.encode(view.pending_request, choice.payload)).accepted, "AI choice accepted")
		ctx.check(session.kernel.finished, "match terminates " + str(seats))
		print("QIN_FULL_MATCH seats=%d turns=%d finished=%s" % [seats, session.state.turn.turn_number, session.kernel.finished])
		_snapshot(session)
		session.close()
	ctx.end_test()
