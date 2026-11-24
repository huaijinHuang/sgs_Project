extends "res://tools/headless/run_jiantian_tests.gd"
const PlayQ = preload("res://src/rules/turns/play_frame.gd")
const PhaseQ = preload("res://src/rules/turns/phase_frame.gd")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/Qihai"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("qihai_laozu")
	_q_catalog_opening()
	_q_wuliang()
	_q_action_cancel()
	_q_area_slash()
	_q_mandatory_gain()
	_q_protection()
	_q_huang(false)
	_q_huang(true)
	_q_huang_prevention()
	_q_jueji(false)
	_q_jueji(true)
	_q_jueji_team_victory()
	_q_jueji_cancel_zero()
	_q_legacy_save()
	_q_ai()
	_q_matches()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("气海老祖规则验证", "5/5 方源；存活人数、排除自己、两式括号与向上取整；实体乎与快照", "run_qihai_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _qi(extra: Array = [], seats: int = 5) -> RefCounted:
	var session := Session.new()
	var identities := {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"} if seats == 5 else {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy", 6: "rebel", 7: "rebel", 8: "loyalist"}
	ctx.check(session.create_default_test_f2_session(20261024, seats, StringName("classic_identity_%d" % seats), {"identity_of_seat": identities, "deal_starting_hands": false, "original_heroes": [{"seat_id": 2, "hero_id": "qihai_laozu"}] + extra}), "create Qihai: " + session.setup_error)
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": session.state.alive_seat_id_list()}
	session.state.turn.begin_turn(2, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	return session

func _fill_q(session: RefCounted, count: int, seat: int = 2) -> Array:
	var ids: Array = session.zones.cards_in(Zones.MAIN_DECK).slice(0, count)
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, seat, ids, &"qihai_fixture"), "fill hand")
	return ids

func _equip_q(session: RefCounted, seat: int, definition: StringName) -> int:
	for id in session.zones.cards_in(Zones.MAIN_DECK):
		if session.store.card(id).definition_id == definition:
			var move: RefCounted = session.zones.move_cards(session.kernel.make_move_request(Zones.MAIN_DECK, Zones.equipment(seat), [id], &"qihai_fixture"))
			ctx.check(move.ok, "equip " + str(definition))
			return int(id)
	ctx.check(false, "equipment fixture " + str(definition))
	return -1

func _q_catalog_opening() -> void:
	ctx.begin_test("catalog, opening physical Hu and private faces in 5/8 seats")
	var catalog := Catalog.new()
	ctx.check(catalog.load_default(), "valid catalog")
	for chapter in ["gusha_rank_eight", "gusha_pseudo_venerables", "gusha_fangyuan"]:
		ctx.eq(catalog.heroes("gusha", chapter).filter(func(h: Dictionary): return h.hero_id == "qihai_laozu").size(), 1, "independent chapter " + chapter)
	for seats in [5, 8]:
		var session := _qi([], seats)
		ctx.eq(session.store.player(2).health, 5, "base5")
		ctx.eq(session.store.player(2).max_health, 5, "max5")
		ctx.eq(session.store.player(2).faction_id, &"fangyuan", "faction")
		ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), seats, "opening Hu population")
		var hu: Array = session.zones.cards_in(session.kernel.qihai.hu_zone(2))
		for seat in session.state.seat_id_list():
			var view := Observe.build(session.kernel, seat)
			ctx.eq(view.players.filter(func(p: Dictionary): return p.seat_id == 2)[0].hu_count, seats, "public count")
			ctx.check(not view.own_hand_card_ids.any(func(id: int): return hu.has(id)), "no hidden Hu in own hand")
			for event in Projector.project(session.kernel, session.journal.events, seat).events:
				if event.type == "ZONE_MOVE" and event.payload.get("reason", "") == "qihai_hu":
					ctx.check(event.payload.get("cards_masked", false), "face-down to every observer")
					ctx.check(not event.payload.has("card_ids"), "no hidden IDs in public history")
		_snapshot(session)
		session.close()
	ctx.end_test()

func _q_wuliang() -> void:
	ctx.begin_test("Wuliang ceil(x/2)+3 draw and health+x hand limit update with deaths")
	for seats in [5, 8]:
		var session := _qi([], seats)
		ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 2), 5 + seats, "hand limit")
		var phase := PhaseQ.new()
		phase.local = {"phase": Enums.Phase.DRAW, "phase_index": Enums.Phase.DRAW}
		session.state.turn.enter_phase(Enums.Phase.DRAW, Enums.Phase.DRAW)
		session.kernel.push_frame(phase)
		_drain(session)
		ctx.eq(session.kernel.hand_count(2), 6 if seats == 5 else 7, "actual phase draw")
		session.store.player(seats).alive = false
		session.store.player(2).health = 3
		ctx.eq(session.kernel.longgong.hand_limit(session.kernel, 2), 3 + seats - 1, "uses living count and current hp")
		ctx.eq(session.kernel.qihai.draw_count(session.kernel, 2), ceili(float(seats - 1) / 2.0) + 3, "population changes draw")
		ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), seats, "opening Hu does not shrink after deaths")
		session.close()
	ctx.end_test()

func _q_action_cancel() -> void:
	ctx.begin_test("three legal actions, exact/duplicate/foreign costs rejected and cancellation safe")
	var session := _qi()
	var ids := _fill_q(session, 11)
	var play := PlayQ.new()
	play.local = {"seat_id": 2}
	session.kernel.push_frame(play)
	session.advance()
	var view := Observe.build(session.kernel, 2)
	ctx.eq(view.pending_request.actions.filter(func(a: Dictionary): return a.get("skill_id", "") in ["qihai", "huang", "jueji"]).size(), 3, "three distinct actions")
	var forged: RefCounted = session.submit_decision(2, Codec.encode(view.pending_request, {"action_kind": "qihai", "card_ids": [ids[0]]}))
	ctx.check(not forged.accepted, "action cannot smuggle costs")
	_answer(session, {"action_kind": "qihai"})
	if _until(session, "qihai_cost"):
		_snapshot(session)
		view = Observe.build(session.kernel, 2)
		for bad in [ids.slice(0, 4), [ids[0], ids[0], ids[1], ids[2], ids[3]], [99999] + ids.slice(0, 4)]:
			ctx.check(not session.submit_decision(2, Codec.encode(view.pending_request, {"card_ids": bad})).accepted, "bad cost rejected")
		_answer(session, {"pass": true})
		session.advance()
	ctx.eq(session.kernel.hand_count(2), 11, "cancel costs nothing")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), 5, "cancel no Hu gain")
	ctx.check(not session.store.player(2).hero_runtime.jueji_used, "cancel does not spend limited")
	session.close()
	ctx.end_test()

func _q_area_slash() -> void:
	ctx.begin_test("one global virtual Slash, armor ignored at every seat, missed targets individually cleared")
	var session := _qi()
	for seat in [1, 3, 4, 5]: session.store.player(seat).health = 10; session.store.player(seat).max_health = 10
	_equip_q(session, 1, &"tengjia")
	_equip_q(session, 4, &"baguazhen")
	var armor := _equip_q(session, 3, &"renwangdun")
	_equip_q(session, 5, &"baiyinshizi")
	var spare := _fill_q(session, 1, 3)
	var dodge := _give(session, 3, &"shan")
	var costs := _fill_q(session, 5)
	session.kernel.qihai.push(session.kernel, "qihai", 2)
	if _until(session, "qihai_cost"): _answer(session, {"card_ids": costs})
	var saw_clear := false
	for _i in range(900):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, result.message); break
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.seat_id == 3 and request.context.get("need", "") == "shan": _answer(session, {"card_ids": [dodge]})
		elif request.context.get("reason", "") == "qihai_clear":
			ctx.eq(request.context.target_seat_id, 3, "only actual undamaged seat")
			saw_clear = true
			_snapshot(session)
			_answer(session, {"option": "弃置全部手牌和装备"})
		elif request.context.get("reason", "") == "qihai_gain_hu":
			ctx.check(false, "Hu gain must not publish an optional request")
			_auto_answer(session)
		else: _auto_answer(session)
	ctx.check(saw_clear, "missed target cleanup offered")
	ctx.eq(session.store.player(2).health, 5, "self excluded")
	for seat in [1, 4, 5]: ctx.eq(session.store.player(seat).health, 9, "armor bypass per target")
	ctx.eq(session.store.player(3).health, 10, "dodge prevented damage")
	ctx.eq(session.kernel.hand_count(3), 0, "all remaining hand discarded")
	ctx.eq(session.store.card(spare[0]).current_zone_id, Zones.DISCARD_PILE, "spare discarded")
	ctx.eq(session.store.card(armor).current_zone_id, Zones.DISCARD_PILE, "equipment discarded")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), 6, "mandatory Hu increment")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.type == "CARD_USED" and e.get("skill_id", "") == "qihai").size(), 1, "one Slash use for entire field")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _q_mandatory_gain() -> void:
	ctx.begin_test("Hu gain is automatic once per Qihai, including after restoring an old optional prompt")
	var session := _qi()
	for seat in [1, 3, 4, 5]:
		session.store.player(seat).health = 20
		session.store.player(seat).max_health = 20
	for activation in range(2):
		var costs := _fill_q(session, 5)
		var top_card := int(session.zones.cards_in(Zones.MAIN_DECK)[0])
		session.kernel.qihai.push(session.kernel, "qihai", 2)
		if _until(session, "qihai_cost"): _answer(session, {"card_ids": costs})
		_drain(session)
		ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), 6 + activation, "cannot decline Hu gain")
		ctx.eq(session.store.card(top_card).current_zone_id, session.kernel.qihai.hu_zone(2), "top card automatically becomes Hu")
	_snapshot(session)
	session.close()
	for previous_hash in Full.OPTIONAL_HU_CATALOG_SHAS:
		session = _qi()
		var frame: RefCounted = session.kernel.qihai.push(session.kernel, "qihai", 2)
		frame.step_cursor = 3
		frame._ask("gain_hu", [], 0, [], ["获得一张乎", "pass"])
		var snapshot := Full.export_session(session)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = previous_hash
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "previous optional-Hu catalog accepted")
		if restored.ok:
			ctx.check(restored.session.state.pending_request == null, "obsolete optional prompt removed")
			_drain(restored.session)
			ctx.eq(restored.session.kernel.qihai.hu_count(restored.session.kernel, 2), 6, "old saved prompt resumes with mandatory Hu")
			restored.session.close()
		session.close()
	ctx.end_test()

func _q_protection() -> void:
	ctx.begin_test("skill/card protection prevents both Qihai damage and its discard effect")
	var session := _qi([{"seat_id": 3, "hero_id": "fangfei_xianzi"}])
	session.state.story_runtime.round = 1
	var hand := _fill_q(session, 2, 3)
	var costs := _fill_q(session, 5)
	session.kernel.qihai.push(session.kernel, "qihai", 2)
	if _until(session, "qihai_cost"): _answer(session, {"card_ids": costs})
	if _until(session, "qihai_clear"):
		ctx.eq(session.state.pending_request.context.target_seat_id, 3, "protected target is undamaged")
		_answer(session, {"option": "弃置全部手牌和装备"})
	_drain(session)
	ctx.eq(session.store.player(3).health, 3, "aura prevents Slash")
	for id in hand: ctx.eq(session.store.card(id).current_zone_id, Zones.hand(3), "aura prevents cleanup")
	session.close()
	ctx.end_test()

func _q_huang(boost: bool) -> void:
	ctx.begin_test("Huang exact two-stage costs, forced hit, armor ignore, save/continue boost=" + str(boost))
	var session := _qi()
	session.store.player(4).health = 20
	session.store.player(4).max_health = 20
	_equip_q(session, 4, &"baiyinshizi")
	var dodge := _give(session, 4, &"shan")
	var ids := _fill_q(session, 10)
	session.kernel.qihai.push(session.kernel, "huang", 2)
	if _until(session, "qihai_huang_target"):
		ctx.check(not session.state.pending_request.target_candidates.has(2), "self not allowed")
		_answer(session, {"targets": [4]})
	if _until(session, "qihai_huang_cost"): _answer(session, {"card_ids": ids.slice(0, 5)})
	if _until(session, "qihai_huang_boost"):
		_snapshot(session)
		var restored := Full.restore(Full.export_session(session))
		if restored.ok:
			session.close()
			session = restored.session
		_answer(session, {"card_ids": ids.slice(5, 10)} if boost else {"pass": true})
	_drain(session)
	ctx.eq(session.store.player(4).health, 14 if boost else 19, "damage1+y or1, white lion ignored")
	ctx.eq(session.store.card(dodge).current_zone_id, Zones.hand(4), "no Dodge response consumed")
	ctx.eq(session.kernel.hand_count(2), 0 if boost else 5, "only chosen costs spent")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), 5, "Hu retained")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.type == "CARD_USED" and e.get("skill_id", "") == "huang").size(), 1, "single public virtual Slash")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _q_huang_prevention() -> void:
	ctx.begin_test("forced hit still permits skill damage prevention")
	var session := _qi([{"seat_id": 3, "hero_id": "boqing"}])
	var a := _give(session, 3, &"sha")
	var b := _give(session, 3, &"sha")
	var ids := _fill_q(session, 5)
	session.kernel.qihai.push(session.kernel, "huang", 2)
	if _until(session, "qihai_huang_target"): _answer(session, {"targets": [3]})
	if _until(session, "qihai_huang_cost"): _answer(session, {"card_ids": ids})
	if _until(session, "boqing_jiandun"): _answer(session, {"card_ids": [a, b]})
	_drain(session)
	ctx.eq(session.store.player(3).health, 4, "Jiandun may prevent forced-hit damage")
	session.close()
	ctx.end_test()

func _q_jueji(lethal: bool) -> void:
	ctx.begin_test("Jueji ceil(y/(z+1)), distance frozen, damage before mandatory death lethal=" + str(lethal))
	var session := _qi()
	for seat in [1, 3, 4, 5]:
		session.store.player(seat).health = 1 if lethal else 20
		session.store.player(seat).max_health = 20
	_equip_q(session, 2, &"dilu")
	var amounts: Dictionary = {}
	for seat in [1, 3, 4, 5]: amounts[seat] = ceili(5.0 / float(session.kernel.rules_query().distance_between(seat, 2) + 1))
	session.kernel.qihai.push(session.kernel, "jueji", 2)
	if _until(session, "qihai_jueji"):
		_snapshot(session)
		_answer(session, {"option": "发动绝计并阵亡"})
	# Snapshot after every individual step, including between target deaths.
	var resumed := false
	for _i in range(900):
		if session.kernel.is_finished_session() or session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, result.message); break
		if session.state.pending_request != null: _auto_answer(session)
		if session.kernel.stack.top() != null and session.kernel.stack.top().kind_token() == "QIHAI": _snapshot(session)
		if not resumed and session.kernel.stack.top() != null and session.kernel.stack.top().kind_token() == "QIHAI" and session.kernel.stack.top().target_cursor == 1:
			var restored := Full.restore(Full.export_session(session))
			ctx.check(restored.ok, "resume explosion after first target")
			if restored.ok:
				session.close()
				session = restored.session
			resumed = true
	if lethal:
		ctx.check(session.state.victory != null and session.state.victory.finished, "lord death immediately terminates game and enters settlement")
		ctx.check(not session.store.player(1).alive, "lord died")
		var explosions: Array = session.journal.events.filter(func(e: Dictionary): return e.type == "DAMAGE_APPLIED" and e.get("cause", "") == "jueji")
		ctx.eq(explosions.size(), 1, "lord death immediately stops remaining jueji targets")
	else:
		ctx.check(not session.store.player(2).alive, "owner forcibly dies on normal jueji")
		ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), 0, "all Hu discarded")
		ctx.check(session.store.player(2).hero_runtime.jueji_used, "limited committed once")
		for seat in [1, 3, 4, 5]:
			ctx.eq(session.store.player(seat).health, 20 - int(amounts[seat]), "frozen target distance damage")
		ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.type == "DYING_STARTED" and e.get("seat_id", -1) == 2).size(), 0, "owner receives no rescue window")
		var explosions: Array = session.journal.events.filter(func(e: Dictionary): return e.type == "DAMAGE_APPLIED" and e.get("cause", "") == "jueji")
		ctx.eq(explosions.size(), 4, "all targets resolve before victory")
		ctx.check(resumed, "continued actual restored explosion")
	session.close()
	ctx.end_test()

func _q_jueji_team_victory() -> void:
	ctx.begin_test("Jueji settles a 2v2 victory before forced self-death")
	for teammate_survives in [false, true]:
		var session := Session.new()
		ctx.check(session.create_default_test_f2_session(20261024, 4, &"team_2v2", {
			"deal_starting_hands": false,
			"identity_of_seat": {1: "team_a", 2: "team_b", 3: "team_b", 4: "team_a"},
			"original_heroes": [{"seat_id": 2, "hero_id": "qihai_laozu"}],
		}), "create Qihai 2v2: " + session.setup_error)
		session.state.frames.clear()
		session.state.pending_request = null
		session.state.turn.begin_turn(2, 1)
		session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
		for seat in [1, 3, 4]:
			session.store.player(seat).health = session.store.player(seat).max_health if seat == 3 and teammate_survives else 1
		var play := PlayQ.new()
		play.local = {"seat_id": 2}
		session.kernel.push_frame(play)
		session.advance()
		_answer(session, {"action_kind": "jueji"})
		if _until(session, "qihai_jueji"):
			var snapshot := Full.export_session(session)
			var old_sha_index := 1 if teammate_survives else 0
			snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = Full.PRE_JUEJI_VICTORY_CATALOG_SHAS[old_sha_index]
			var restored := Full.restore(snapshot)
			ctx.check(restored.ok, "restore a pending Jueji from the previous catalog: " + str(restored.get("error", "")))
			if restored.ok:
				session.close()
				session = restored.session
			_answer(session, {"option": "发动绝计并阵亡"})
		_drain(session)
		var expected_survivors: Array = [2, 3] if teammate_survives else [2]
		ctx.eq(session.state.alive_seat_id_list(), expected_survivors, "Jueji owner survives the winning blast")
		var victory: RefCounted = session.state.victory
		ctx.check(victory != null and victory.finished, "game ends on team elimination")
		if victory != null:
			ctx.eq(victory.winning_camp, session.store.player(2).camp_id, "Qihai's team wins")
			ctx.eq(victory.surviving_members, expected_survivors, "victory includes Qihai")
		ctx.check(not session.journal.events.any(func(e: Dictionary): return e.type == "CHARACTER_DIED" and e.get("seat_id", -1) == 2), "no self-death event")
		ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.type == "GAME_FINISHED").size(), 1, "one final settlement")
		session.close()
	ctx.end_test()

func _q_jueji_cancel_zero() -> void:
	ctx.begin_test("Jueji explicit cancel and zero Hu boundary")
	var session := _qi()
	session.kernel.qihai.push(session.kernel, "jueji", 2)
	if _until(session, "qihai_jueji"): _answer(session, {"option": "pass"})
	_drain(session)
	ctx.check(not session.store.player(2).hero_runtime.jueji_used, "cancel preserves limited")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 2), 5, "cancel preserves Hu")
	var ids: Array = session.zones.cards_in(session.kernel.qihai.hu_zone(2))
	session.zones.move_cards(session.kernel.make_move_request(session.kernel.qihai.hu_zone(2), Zones.DISCARD_PILE, ids, &"fixture"))
	session.kernel.qihai.push(session.kernel, "jueji", 2)
	if _until(session, "qihai_jueji"): _answer(session, {"option": "发动绝计并阵亡"})
	_drain(session)
	ctx.check(not session.store.player(2).alive, "zero Hu still mandatory death")
	ctx.eq(session.journal.events.filter(func(e: Dictionary): return e.type == "DAMAGE_APPLIED").size(), 0, "no invented +1 damage")
	session.close()
	ctx.end_test()

func _q_legacy_save() -> void:
	ctx.begin_test("exact previous catalog saves import, arbitrary content changes still rejected")
	var session := _make("boqing", 2)
	var saved := Full.export_session(session)
	for hash_value in Full.PRE_QIHAI_CATALOG_SHAS:
		var snapshot := saved.duplicate(true)
		snapshot.content_fingerprint["res://data/heroes/original_catalog.json"] = hash_value
		for seat in session.state.seat_id_list(): snapshot.rule.zones.erase(String(session.kernel.qihai.hu_zone(seat)))
		var restored := Full.restore(snapshot)
		ctx.check(restored.ok, "previous catalog and missing empty Hu zones restore")
		if restored.ok: restored.session.close()
	var invalid := saved.duplicate(true)
	invalid.content_fingerprint["res://data/heroes/original_catalog.json"] = "unrecognized"
	ctx.check(not Full.restore(invalid).ok, "unknown catalog rejected")
	session.close()
	ctx.end_test()

func _q_ai() -> void:
	ctx.begin_test("visible-only AI skill costs/options and suicidal lord avoidance")
	var session := _qi()
	_fill_q(session, 11)
	_equip_q(session, 4, &"dawan")
	var ai := AI.new()
	ctx.check(ai.configure("hard"), "hard configured")
	var view := Observe.build(session.kernel, 2)
	ctx.eq(ai._visible_distance(4, 2, view), session.kernel.rules_query().distance_between(4, 2), "Jueji AI uses target-to-owner distance including offensive horse")
	ctx.check(ai._qihai_action_score("huang", view) > -100.0, "evaluates active skill")
	var protected := view.duplicate(true)
	for player in protected.players:
		if player.seat_id != 2: player.hero_runtime = {"skills": ["qinggui_guanghuan"]}
	protected.round = 1
	ctx.check(ai._qihai_action_score("huang", protected) < 0, "aura applies to AI prediction")
	var lord_view := view.duplicate(true)
	lord_view.players.filter(func(p: Dictionary): return p.seat_id == 2)[0].is_lord = true
	ctx.eq(ai._qihai_action_score("jueji", lord_view), -100.0, "lord avoids guaranteed suicide")
	session.close()
	ctx.end_test()

func _q_matches() -> void:
	ctx.begin_test("5/8-seat normal/hard games progress with Qihai and legal public decisions")
	for seats in [5, 8]:
		for level in ["normal", "hard"]:
			var session := Session.new()
			ctx.check(session.create_default_test_f2_session(20261025 + seats, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 2, "hero_id": "qihai_laozu"}]}), "match setup")
			var ais: Dictionary = {}
			for seat in session.state.seat_id_list():
				var controller := AI.new()
				controller.configure(level)
				ais[seat] = controller
			var used := 0
			for _i in range(1800):
				var result: RefCounted = session.advance()
				if result.status == &"ERROR": ctx.check(false, result.message); break
				if session.kernel.is_finished_session(): break
				var request: RefCounted = session.state.pending_request
				if request == null: continue
				var view := Observe.build(session.kernel, request.seat_id)
				var chosen: Dictionary = ais[request.seat_id].choose(view, view.pending_request)
				ctx.check(chosen.ok, "AI produces choice")
				if not chosen.ok: break
				var accepted: RefCounted = session.submit_decision(request.seat_id, Codec.encode(view.pending_request, chosen.payload))
				ctx.check(accepted.accepted, "AI accepted: " + str(chosen.payload) + accepted.message)
				if not accepted.accepted: break
				if str(chosen.payload.get("action_kind", "")) in ["qihai", "huang", "jueji"]: used += 1
			ctx.check(session.kernel.is_finished_session(), "bounded match completes " + str(seats) + level)
			ctx.check(used > 0, "AI used Qihai skills")
			_snapshot(session)
			session.close()
	ctx.end_test()
