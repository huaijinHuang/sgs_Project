extends "res://tools/headless/run_fairy_tests.gd"
const Turn = preload("res://src/rules/turns/turn_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/XianlingFinish/Rules"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("real_finish_matrix")
	for variant in ["normal", "first_round", "zunya", "load_harvest", "load_discard", "countered", "level_one", "physical"]:
		_run_case(variant)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("仙灵实际结束阶段回归", "实际回合帧；首轮、尊雅、无懈、存读档、一级与实体五谷边界", "run_fairy_finish_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _run_case(variant: String) -> void:
	ctx.begin_test(variant)
	var session := _isolated("bonus")
	session.state.frames.clear()
	session.state.story_runtime.round = 1 if variant == "first_round" else 2
	session.store.player(1).hero_runtime.xianling_level = 1 if variant == "level_one" else 2
	if variant == "zunya":
		session.store.player(1).hero_runtime.zunya_used = true
		session.store.player(1).hero_runtime.zunya_round = 2
	ctx.check(Fixture.give(session, 1, [21, 140, 44, 10, 46, 6, 47, Fixture.C_WUGU]), "mandatory discard fixture")
	if variant == "countered": ctx.check(Fixture.give(session, 3, [Fixture.C_WUXIE_A]), "counter fixture")
	var turn := Turn.new()
	turn.local = {"seat_id": 1}
	session.kernel.push_frame(turn)
	ctx.check(_until_play(session), "real play phase")
	_answer(session, {"action_kind": "use_card", "card_id": Fixture.C_WUGU, "targets": session.kernel.alive_ring_counter_clockwise(1)} if variant == "physical" else {"action_kind": "xianling_3"})
	var restored := false
	var countered := false
	for _i in range(1000):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR": ctx.check(false, result.message); break
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION and request.seat_id == 1: break
		if variant == "load_harvest" and not restored and request.context.get("reason", "") == "harvest_choose" and Fixture.actions(session, "harvest_gained").size() == 2:
			var loaded := Full.restore(Full.export_session(session))
			ctx.check(loaded.ok, "restore pending harvest")
			if loaded.ok:
				session.close()
				session = loaded.session
				request = session.state.pending_request
				restored = true
		var response := {"option": "pass"}
		if request.kind == Enums.ChoiceKind.CHOOSE_CARDS:
			if variant == "countered" and not countered and request.context.get("reason", "") == "nullify_window" and request.context.get("affected_seat_id", -1) == 2 and request.seat_id == 3:
				response = {"card_ids": [Fixture.C_WUXIE_A]}
				countered = true
			else: response = {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)}
		_answer(session, response)
	var gained := Fixture.actions(session, "harvest_gained").size()
	var reward: int = 0 if variant in ["level_one", "physical"] else gained
	print("MATRIX_HARVEST ", variant, " gained=", gained, " reward=", session.store.player(1).hero_runtime.bonus.size())
	ctx.eq(session.store.player(1).hero_runtime.bonus.size(), reward, "only level two virtual harvest rewards actual gains")
	if variant == "load_harvest": ctx.check(restored, "restoration case exercised")
	if variant == "countered": ctx.check(countered, "counter case exercised")
	_answer(session, {"action_kind": "pass"})
	for _i in range(1000):
		if not Fixture.events(session, &"TURN_ENDED").is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR": ctx.check(false, result.message); break
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if variant == "load_discard" and not restored and request.context.get("reason", "") == "discard_phase":
			var loaded := Full.restore(Full.export_session(session))
			ctx.check(loaded.ok, "restore pending discard")
			if loaded.ok:
				session.close()
				session = loaded.session
				request = session.state.pending_request
				restored = true
		_answer(session, {"card_ids": request.card_candidates.slice(0, request.min_count)} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
	print("MATRIX_FINISH ", variant, " hand=", session.kernel.hand_count(1), " reward=", session.store.player(1).hero_runtime.bonus.size())
	ctx.eq(session.kernel.hand_count(1), 4 + reward, "discard to health limit then draw reward during actual finish")
	ctx.eq(session.store.player(1).hero_runtime.bonus, [], "reward consumed once")
	if variant == "load_discard": ctx.check(restored, "discard load exercised")
	ctx.end_test()
	session.close()

func _until_play(session: RefCounted) -> bool:
	for _i in range(1000):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR": ctx.check(false, result.message); return false
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION and request.seat_id == 1: return true
		_answer(session, {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
	return false
