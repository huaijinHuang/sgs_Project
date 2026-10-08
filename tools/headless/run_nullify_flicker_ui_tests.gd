extends "res://tools/headless/run_nullify_chain_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("nullify_live_handoff_stability")
	for seats in [5, 8]:
		for use in [false, true]: await _handoff(seats, use)
		_runner_passes(seats)
		await _scroll_handoff(seats)
		await _inserted_handoff(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("无懈窗口运行闪烁回归", "accepted-response gaps, real runner, persistent panel, history scroll and rendered frame fingerprints", "run_nullify_flicker_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _assert_handoff(session: RefCounted, panel_id: int, root_scope: int) -> void:
	ctx.check(session.pending_request() == null, "accepted response has no next request yet")
	ctx.check(screen.judgment_root.visible, "window remains visible during handoff")
	ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "same panel remains mounted")
	ctx.eq(screen.judgment_panel.size.y, 380.0, "full window never collapses to notice")
	ctx.eq(screen.obs.nullify_window.root_scope_id, root_scope, "same authoritative chain displayed")
	ctx.check(screen.obs.nullify_window.get("resolving", false), "handoff explicitly resolving")
	ctx.check(not screen.judgment_panel.has_node("SuspendedNotice"), "handoff is not an inserted settlement")
	ctx.check(screen.judgment_panel.get_node("UseEffect").text.contains("正在结算已提交的响应"), "resolving message displayed")
	ctx.check(screen.judgment_panel.get_node("ExpectedEffect").text.contains("正在更新无懈链"), "handoff does not claim old pre-response outcome")
	ctx.check(_panel_button("Yes") == null and _panel_button("No") == null, "consumed request cannot be answered again")
	ctx.eq(Observe.build(session.kernel, -2, "spectator").nullify_window, screen.obs.nullify_window, "handoff projection remains public")

func _stable_frames(session: RefCounted, panel_id: int, root_scope: int) -> void:
	await process_frame
	await process_frame
	var before := Full.summaries(session)
	var fingerprint := -1
	for index in range(8):
		screen._process(1.0 / 60.0)
		screen._refresh(true)
		await process_frame
		_assert_handoff(session, panel_id, root_scope)
		if capture:
			await RenderingServer.frame_post_draw
			var bounds: Rect2 = screen.judgment_panel.get_global_rect().grow(-8)
			var pixels := root.get_texture().get_image().get_region(Rect2i(bounds)).get_data()
			var current := hash(pixels)
			if fingerprint == -1: fingerprint = current
			else: ctx.eq(current, fingerprint, "consecutive rendered panel frames remain identical")
	ctx.eq(Full.summaries(session), before, "rendering handoff never advances rules or RNG")

func _handoff(seats: int, use: bool) -> void:
	ctx.begin_test("%d seats human pass/use=%s and foreign counter handoff" % [seats, use])
	root.size = Vector2i(1100, 800) if use else Vector2i(1440, 900)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "foreign responder holds nullify")
	var panel_id: int = screen.judgment_panel.get_instance_id()
	var root_scope: int = screen.obs.nullify_window.root_scope_id
	var old_request := str(screen.obs.pending_request.request_id)
	await _capture("handoff%d_%s_before" % [seats, use])
	if use:
		await _click(_panel_button("Yes"))
		ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "selecting yes keeps panel mounted")
		await _click(_hand(Fixture.C_WUXIE_E))
		await _click(_panel_button("Use"))
	else: await _click(_panel_button("No"))
	_assert_handoff(session, panel_id, root_scope)
	ctx.check(screen.obs.suspended_nullify_windows.is_empty(), "active gap has no fake paused outer chain")
	await _stable_frames(session, panel_id, root_scope)
	await _capture("handoff%d_%s_accepted" % [seats, use])
	var before := Full.summaries(session)
	screen._nullify_reply(old_request, true)
	ctx.eq(Full.summaries(session), before, "stale handoff button cannot submit")
	ctx.check(_to_seat(session, 2), "reach foreign responder after actual advancement")
	ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "next asker reuses same panel")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "foreign player uses nullify")
	screen._refresh(true)
	await _stable_frames(session, panel_id, root_scope)
	await _capture("handoff%d_%s_foreign" % [seats, use])
	ctx.check(_to_seat(session, 1), "human receives next counter question")
	ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "counter question remains in same panel")
	ctx.eq(screen.obs.nullify_window.source_seat_id, 2, "new layer still shows actual foreign owner")
	ctx.check(not screen.obs.nullify_window.get("resolving", false), "next actual question is interactive")
	ctx.check(_panel_button("No") != null, "next real question can be answered")
	ctx.end_test()

func _runner_passes(seats: int) -> void:
	ctx.begin_test("%d seats real runner preserves panel through every AI pass" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	var panel_id: int = screen.judgment_panel.get_instance_id()
	var root_scope: int = screen.obs.nullify_window.root_scope_id
	_panel_button("No").pressed.emit()
	var gaps := 0
	for index in range(100):
		ctx.check(screen.model.step().get("ok", false), "real runner progresses")
		screen._refresh()
		if screen.obs.nullify_window.is_empty(): break
		ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "AI transition preserves panel identity")
		if session.pending_request() == null:
			gaps += 1
			_assert_handoff(session, panel_id, root_scope)
	ctx.eq(gaps, seats - 1, "each AI acceptance gap checked")
	ctx.end_test()

func _scroll_handoff(seats: int) -> void:
	ctx.begin_test("%d seats long history keeps manual scroll across handoff and forced refresh" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	var ids: Array = []
	for id in session.state.card_id_list():
		if str(session.store.card(int(id)).definition_id) == "wuxiekeji": ids.append(int(id))
	for index in range(ids.size()): ctx.check(Fixture.give(session, 1 + index % seats, [ids[index]]), "distribute physical response cards")
	session.kernel.consume_pending_request()
	for index in range(ids.size()):
		var owner := 1 + index % seats
		ctx.check(_to_seat(session, owner), "reach next long-chain user")
		ctx.check(Fixture.cards_request(session, owner, [ids[index]]).accepted, "extend chain")
	ctx.check(_to_seat(session, 1), "human at deepest layer")
	await process_frame
	await process_frame
	var scroll: ScrollContainer = screen.judgment_panel.get_node("NullifyHistory")
	scroll.scroll_vertical = 0
	var panel_id: int = screen.judgment_panel.get_instance_id()
	var scroll_id := scroll.get_instance_id()
	for index in range(5):
		screen._refresh(true)
		await process_frame
		ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "forced table refresh retains panel")
		ctx.eq(screen.judgment_panel.get_node("NullifyHistory").get_instance_id(), scroll_id, "unchanged history nodes are retained")
		ctx.eq(scroll.scroll_vertical, 0, "forced refresh preserves manual scroll")
	await _capture("scroll%d_before" % seats)
	await _click(_panel_button("No"))
	await process_frame
	await process_frame
	ctx.eq(screen.judgment_panel.get_node("NullifyHistory").scroll_vertical, 0, "accepted-response transition preserves manual scroll")
	await _capture("scroll%d_accepted" % seats)
	ctx.end_test()

func _inserted_handoff(seats: int) -> void:
	ctx.begin_test("%d seats real insertion still pauses outer chain while inner handoff stays full" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	var outer_scope: int = screen.obs.nullify_window.root_scope_id
	ctx.check(Fixture.move_to_zone(session, Fixture.C_WUZHONG, &"zone:processing").ok, "public inserted trick")
	session.kernel.consume_pending_request()
	var inner := TrickFrame.new()
	inner.source_seat_id = 3
	inner.target_seat_ids = [3]
	inner.local["card_id"] = Fixture.C_WUZHONG
	session.kernel.push_frame(inner)
	screen._refresh(true)
	ctx.check(screen.judgment_panel.has_node("SuspendedNotice"), "genuine insertion still displays pause notice")
	await _capture("insert_gap%d_paused" % seats)
	ctx.check(_to_seat(session, 1), "inner human question")
	var panel_id: int = screen.judgment_panel.get_instance_id()
	var inner_scope: int = screen.obs.nullify_window.root_scope_id
	await _click(_panel_button("No"))
	_assert_handoff(session, panel_id, inner_scope)
	ctx.eq(screen.obs.suspended_nullify_windows.size(), 1, "only real outer chain is paused")
	ctx.eq(screen.obs.suspended_nullify_windows[0].root_scope_id, outer_scope, "pause refers to correct outer scope")
	ctx.check(screen.judgment_panel.get_node("Condition").text.contains("外层暂停：乐不思蜀"), "outer pause stays separate from full inner window")
	await _capture("insert_gap%d_inner_accepted" % seats)
	ctx.check(screen.model.save().ok, "save while inner response is accepted")
	var before := Full.summaries(session)
	screen._load_game()
	screen.set_process(false)
	ctx.eq(Full.summaries(screen.model.runner.session), before, "load preserves accepted inner decision and outer scope")
	ctx.eq(screen.judgment_panel.size.y, 380.0, "accepted-gap load reconstructs full panel")
	ctx.end_test()
