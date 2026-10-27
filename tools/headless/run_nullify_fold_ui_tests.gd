extends "res://tools/headless/run_nullify_flicker_ui_tests.gd"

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
	ctx.begin_suite("nullify_fold_mouse_and_lifecycle")
	for seats in [5, 8]:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			await _fold_flow(seats, dimensions)
		await _fold_history(seats)
		await _fold_lifecycle(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("无懈窗口收起与展开交互回归", "real mouse, response draft, handoff, counter, scroll, resize and lifecycle", "run_nullify_fold_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	await ChainAudioCleanup.dispose_screen(self, screen)
	quit(0 if ctx.all_passed() else 1)

func _fold_button() -> Button:
	return screen.judgment_panel.get_node_or_null("FoldToggle")

func _check_folded(folded: bool) -> void:
	ctx.eq(screen._nullify_collapsed, folded, "local fold state follows mouse")
	ctx.eq(screen.judgment_panel.size.y, 206.0 if folded else 330.0, "text window folds while retaining role context")
	ctx.eq(_fold_button().text, "▾ 展开" if folded else "▴ 收起", "toggle direction and label match state")
	ctx.check(screen.judgment_panel.get_global_rect().encloses(_fold_button().get_global_rect()), "top toggle fits panel")
	ctx.check(not _fold_button().get_global_rect().intersects(screen.judgment_panel.get_node("Title").get_global_rect()), "toggle leaves title clear")
	for node_name in ["NullifyHistory", "Condition", "ExpectedEffect"]:
		ctx.eq(screen.judgment_panel.get_node(NodePath(node_name)).is_visible_in_tree(), not folded, "details follow fold: " + node_name)
	for node_name in ["Title", "Prompt", "EffectContext", "UseEffect"]:
		ctx.check(screen.judgment_panel.get_node(NodePath(node_name)).is_visible_in_tree(), "essential summary visible: " + node_name)
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.judgment_panel.get_global_rect()), "panel fits viewport")
	ctx.check(not screen.judgment_panel.get_global_rect().intersects(screen.hand_root.get_global_rect()), "hand remains reachable")
	var row: Control = screen.judgment_panel.get_node_or_null("Responses")
	if row != null:
		for button in row.get_children():
			ctx.check(button.is_visible_in_tree(), "response still visible while folded")
			ctx.check(screen.judgment_panel.get_global_rect().encloses(button.get_global_rect()), "response button fits folded panel")

func _fold_flow(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats fold/select/counter at %dx%d" % [seats, dimensions.x, dimensions.y])
	root.size = dimensions
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "foreign counter available")
	screen._refresh(true)
	await process_frame
	await process_frame
	var panel_id: int = screen.judgment_panel.get_instance_id()
	var history_id: int = screen.judgment_panel.get_node("NullifyHistory").get_instance_id()
	var position: Vector2 = screen.judgment_panel.position
	var before := Full.summaries(session)
	_check_folded(false)
	await _capture("fold%d_%dx%d_expanded" % [seats, dimensions.x, dimensions.y])
	await _click(_fold_button())
	_check_folded(true)
	ctx.eq(screen.judgment_panel.position, position, "top interaction remains stationary")
	await _capture("fold%d_%dx%d_compact" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	var draft: Dictionary = screen.draft.duplicate(true)
	for index in range(4):
		await _click(_fold_button())
		_check_folded(index % 2 == 1)
		ctx.eq(screen.draft, draft, "toggle preserves selected response card")
		ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "panel remains mounted")
		ctx.eq(screen.judgment_panel.get_node("NullifyHistory").get_instance_id(), history_id, "history remains mounted")
		ctx.check(not _panel_button("Use").disabled, "selected use remains available")
	ctx.eq(Full.summaries(session), before, "folding and selection preserve rules and RNG")
	await _capture("fold%d_%dx%d_selected" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("Use"))
	_check_folded(true)
	ctx.check(_panel_button("Use") == null and _panel_button("No") == null, "accepted compact reply cannot be repeated")
	ctx.check(_to_seat(session, 2), "next foreign response reached")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "foreign player counters human")
	ctx.check(_to_seat(session, 1), "human receives counter window")
	await process_frame
	_check_folded(true)
	ctx.eq(screen.obs.nullify_window.depth, 2, "compact context updates to new chain depth")
	ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("反无懈"), "compact prompt follows active counter")
	ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "counter preserves panel")
	await _capture("fold%d_%dx%d_counter" % [seats, dimensions.x, dimensions.y])
	await _click(_panel_button("No"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 1, "compact response buttons resolve actual counter chain")
	ctx.eq(session.store.card(Fixture.C_WUXIE_E).current_zone_id, &"zone:discard_pile", "exact selected human card consumed")
	ctx.end_test()

func _fold_history(seats: int) -> void:
	ctx.begin_test("%d seats fold preserves long history and survives resize" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	var ids: Array = []
	for id in session.state.card_id_list():
		if str(session.store.card(int(id)).definition_id) == "wuxiekeji": ids.append(int(id))
	for index in range(ids.size()): ctx.check(Fixture.give(session, 1 + index % seats, [ids[index]]), "distribute response cards")
	session.kernel.consume_pending_request()
	for index in range(ids.size()):
		var owner := 1 + index % seats
		ctx.check(_to_seat(session, owner), "reach long-chain responder")
		ctx.check(Fixture.cards_request(session, owner, [ids[index]]).accepted, "extend real chain")
	ctx.check(_to_seat(session, 1), "human receives long chain")
	await process_frame
	await process_frame
	var scroll: ScrollContainer = screen.judgment_panel.get_node("NullifyHistory")
	scroll.scroll_vertical = 42
	await process_frame
	var previous := scroll.scroll_vertical
	ctx.check(previous > 0, "history has real overflow")
	var before := Full.summaries(session)
	await _click(_fold_button())
	for dimensions in [Vector2i(1100, 800), Vector2i(1440, 900)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		await process_frame
		_check_folded(true)
	await _click(_fold_button())
	_check_folded(false)
	ctx.eq(scroll.scroll_vertical, previous, "manual history scroll restored exactly")
	ctx.eq(Full.summaries(session), before, "resize and history fold preserve authoritative state")
	await _capture("fold%d_history_restored" % seats)
	ctx.end_test()

func _fold_lifecycle(seats: int) -> void:
	ctx.begin_test("%d seats compact result, ordinary judgment, load and lobby" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	await _click(_fold_button())
	await _click(_panel_button("No"))
	_drive_to_play(session)
	screen._refresh(true)
	screen._sync_plays()
	var closed := _closed_display(Fixture.C_LEBUSISHU, 1)
	ctx.check(not closed.is_empty(), "real closing result available")
	screen._show_play(closed)
	await process_frame
	_check_folded(true)
	ctx.check(screen.judgment_panel.get_node("Title").text.contains("未被抵消"), "result remains explicit while compact")
	await _click(_fold_button())
	_check_folded(false)
	await _capture("fold%d_result_expanded" % seats)
	screen._judgment_hold = 2
	screen._judgment_result = {"seat": 1, "trick_face": screen.obs.get("nullify_window", {}).get("trick_face", {}), "face": {}, "reason": "baguazhen"}
	screen._refresh(true)
	ctx.eq(screen.judgment_panel.size.y, 318.0, "ordinary judgment retains its layout")
	ctx.check(_fold_button() == null, "ordinary judgment has no unrelated fold control")
	ctx.check(not screen.judgment_panel.has_node("NullifyHistory"), "no hidden details remain in ordinary judgment")
	session = _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	await _click(_fold_button())
	ctx.check(screen.model.save().ok, "save compact response")
	var before := Full.summaries(session)
	screen._load_game()
	screen.set_process(false)
	await process_frame
	ctx.eq(Full.summaries(screen.model.runner.session), before, "load preserves rules")
	_check_folded(false)
	await _click(_fold_button())
	screen._return_lobby()
	ctx.check(not screen.judgment_root.visible and not screen._nullify_collapsed, "lobby clears local collapse preference")
	ctx.end_test()
