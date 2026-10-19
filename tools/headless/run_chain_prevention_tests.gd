extends "res://tools/headless/run_longgong_tests.gd"
## Real damage/skill requests; no replacement of the chain child's cause or result.
const BattleLog = preload("res://src/presentation/ui/battle_log.gd")

func _run() -> void:
	output = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "res://.local/ChainPrevention"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("chain_skill_prevention")
	for attribute in [Cards.DamageAttribute.FIRE, Cards.DamageAttribute.THUNDER]:
		for outcome in ["black", "red", "decline"]:
			_chain_after_longjia(attribute, outcome, false)
			_chain_after_longjia(attribute, outcome, true)
		_initial_longjia(attribute)
	if ctx.open_case_count("chain_skill_prevention") != 0:
		ctx.record_harness_failure("chain_skill_prevention", "unfinished case")
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write results")
	else: file.store_string(ctx.to_markdown("龙甲防伤后铁索续传回归", "真实技能请求、固定伤害与中途存读档", "run_chain_prevention_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _prepare_chain() -> RefCounted:
	var session := _session()
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	# Origin 5 is hit first; the anchor 1 (Longgong) is checked before seat 3.
	for seat in [5, 1, 3]: session.kernel.set_chained(seat, true)
	return session

func _chain_after_longjia(attribute: int, outcome: String, restore: bool) -> void:
	ctx.begin_test("attribute %d, longjia %s, restore %s" % [attribute, outcome, restore])
	var session := _prepare_chain()
	_top(session, [Cards.Suit.HEART if outcome == "red" else Cards.Suit.SPADE])
	session.kernel.start_damage(2, 5, 1, attribute, &"chain_prevention_fixture")
	ctx.check(_until(session, "longgong_longjia"), "chain reaches actual Longjia request")
	ctx.eq(Fixture.actions(session, "chain_conduction").size(), 1, "batch already started before Longjia")
	if restore:
		var restored := Full.restore(Full.export_session(session))
		ctx.check(restored.ok, "restore while chain waits for Longjia: " + str(restored.get("error", "")))
		if not restored.ok:
			session.close()
			ctx.end_test()
			return
		session.close()
		session = restored.session
	_answer(session, {"option": "pass" if outcome == "decline" else "发动龙甲"})
	_drain(session)
	ctx.eq(session.store.player(5).health, 3, "origin took one damage")
	ctx.eq(session.store.player(1).health, 3 if outcome == "black" else 2, "Longjia only prevents its own damage")
	ctx.eq(session.store.player(3).health, 3, "later chained target still takes original one damage")
	ctx.eq(session.store.player(1).has_flag(Enums.StateFlag.CHAINED), outcome == "black", "prevented target stays chained")
	for seat in [5, 3]: ctx.check(not session.store.player(seat).has_flag(Enums.StateFlag.CHAINED), "damaged target resets")
	var completed: Array = Fixture.actions(session, "chain_child_completed")
	ctx.eq(completed.size(), 2, "both child settlements finish")
	if completed.size() == 2:
		ctx.eq(int(completed[0].seat_id), 1, "Longgong settles before later target")
		ctx.eq(int(completed[0].applied_amount), 0 if outcome == "black" else 1, "actual Longjia result captured")
		ctx.eq(bool(completed[0].prevented), outcome == "black", "actual prevention captured")
		ctx.eq(int(completed[1].seat_id), 3, "scheduler continues to later target")
		ctx.eq(int(completed[1].applied_amount), 1, "later amount unaffected by prevention")
		ctx.check(not completed[1].prevented, "later target not marked prevented")
	ctx.eq(Fixture.actions(session, "chain_conduction").size(), 1, "no second conduction batch")
	ctx.eq(Fixture.actions(session, "chain_conduction_closed").size(), 1, "batch closes once")
	if outcome == "black":
		var view := Observe.build(session.kernel, 2)
		var projected := Projector.project(session.kernel, session.journal.events, 2)
		var log := BattleLog.new(view, {})
		var found := false
		for event in projected.get("events", []):
			if event.get("payload", {}).get("prevent_reason", "") == "longjia_black":
				found = true
				ctx.check(log.line(event).contains("龙甲"), "public prevention log names Longjia")
		ctx.check(found, "real Longjia prevention reaches public log")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _initial_longjia(attribute: int) -> void:
	ctx.begin_test("initial Longjia prevention does not start chain, attribute %d" % attribute)
	var session := _prepare_chain()
	_top(session, [Cards.Suit.SPADE])
	session.kernel.start_damage(2, 1, 1, attribute, &"chain_prevention_fixture")
	ctx.check(_until(session, "longgong_longjia"), "initial damage asks Longjia")
	_answer(session, {"option": "发动龙甲"})
	_drain(session)
	ctx.eq(Fixture.actions(session, "chain_conduction").size(), 0, "initial damage fully prevented, no conduction")
	ctx.eq(session.store.player(1).health, 3, "initial target unharmed")
	for seat in [5, 3]:
		ctx.eq(session.store.player(seat).health, 4, "other chained character unharmed")
		ctx.check(session.store.player(seat).has_flag(Enums.StateFlag.CHAINED), "chain state preserved")
	session.close()
	ctx.end_test()
