## 公开宝物的可见性和规则权限必须分开：不可弃置仍显示，但不能提交。
extends "res://tools/headless/run_target_pick_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/TargetPickTreasure"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("target_pick_treasure_actual_mouse")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _treasure_case(Fixture.C_GUOHE, 10007, true)
		await _treasure_case(Fixture.C_GUOHE, 10006, false)
		await _treasure_case(Fixture.C_SHUNSHOU, 10007, false)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("拆取宝物控件回归", "合成鼠标点击真实控件；公开宝物显示、弃置保护、顺手获得、滚动及存读档", "run_target_pick_treasure_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _start(seats: int, trick: int) -> RefCounted:
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261007, seats)
	# Original content enables the outside-deck treasures. The target is a
	# neutral holder so Snatch can transfer the tower without Siming prompts.
	screen.model.runner.attach(Fixture.new_session(20261007, seats, &"classic_identity_5", {"original_heroes": [{"seat_id": 5, "hero_id": "longgong"}]}))
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, [trick]), "give actor trick")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_RED, Fixture.C_SHAN_HEART, Fixture.C_TAO_HEART]), "give hidden target hand")
	return session

func _treasure_case(trick: int, treasure: int, protected: bool) -> void:
	ctx.begin_test("%dx%d trick=%d treasure=%d protected=%s" % [root.size.x, root.size.y, trick, treasure, protected])
	var session := _start(5, trick)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(session.store.card(treasure).current_zone_id, session.store.player(2).treasure_zone_id, [treasure], &"ui_fixture")).ok, "place treasure")
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_JUEYING).ok, "place equipment like reported screenshot")
	if trick == Fixture.C_SHUNSHOU: ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_CHITU).ok, "offset target horse for legal Snatch distance")
	ctx.check(Fixture.place_judgment(session, 2, Fixture.C_LEBUSISHU, 3).ok, "coexisting public judgment")
	if not await _use_mouse_and_wait(session, trick):
		ctx.end_test()
		return
	ctx.eq(screen.obs.pending_request.options.has("card:%d" % treasure), not protected, "rule candidate permission")
	var before := Full.summaries(session)
	ctx.check(screen.model.save().get("ok", false), "save pending pick")
	ctx.check(screen.model.load_saved().get("ok", false), "load pending pick")
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "load preserves pending rules")
	screen._refresh(true)
	await process_frame
	await process_frame
	var button := _find_button("PublicCard%d" % treasure)
	ctx.check(button != null, "treasure visible even when not selectable")
	if button != null:
		ctx.eq(button.disabled, protected, "correct enabled state")
		ctx.check(button.text.contains("监天塔" if treasure == 10007 else "琉璃白玉屐"), "public treasure name visible")
		if protected: ctx.check(button.text.contains("不可弃置"), "visible protection reason")
		var scroll: ScrollContainer = screen.target_pick_panel.get_node("CardScroll")
		scroll.ensure_control_visible(button)
		await process_frame
		await process_frame
		ctx.check(scroll.get_global_rect().encloses(button.get_global_rect()), "treasure fully reachable in scroll viewport")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.target_pick_panel.get_global_rect()), "dialog fits viewport")
		await _capture("treasure_%d_%d_%dx%d" % [trick, treasure, root.size.x, root.size.y])
		var seq: int = session.state.input_seq
		await _tap(button)
		ctx.eq(session.state.input_seq, seq + (0 if protected else 1), "physical click respects permission")
		if protected:
			ctx.eq(Full.summaries(session), before, "blocked click has no rules or RNG effects")
			ctx.eq(session.store.card(treasure).current_zone_id, session.store.player(2).treasure_zone_id, "tower stays in treasure zone")
			screen._target_pick_clicked("card:%d" % treasure, str(screen.obs.pending_request.request_id))
			ctx.eq(session.state.input_seq, seq, "direct invalid UI option also rejected")
			var equipment := _find_button("PublicCard%d" % Fixture.C_EQ_JUEYING)
			scroll.ensure_control_visible(equipment)
			await process_frame
			await process_frame
			await _tap(equipment)
			ctx.eq(session.state.input_seq, seq + 1, "legal equipment remains selectable beside protected tower")
			_drive_to_play(session)
			ctx.eq(session.store.card(Fixture.C_EQ_JUEYING).current_zone_id, &"zone:discard_pile", "equipment discarded")
		else:
			_drive_to_play(session)
			ctx.eq(session.store.card(treasure).current_zone_id, session.store.player(1).hand_zone_id if trick == Fixture.C_SHUNSHOU else &"zone:discard_pile", "treasure follows discard or obtain effect")
		screen._refresh(true)
		ctx.check(not screen.target_pick_root.visible, "picker closes after accepted choice")
	ctx.end_test()

func _use_mouse_and_wait(session: RefCounted, trick: int) -> bool:
	ctx.check(Fixture.advance_to_play(session), "reach play phase")
	screen._refresh(true)
	# Set the draft using the shared UI handlers, then use pointer input for the
	# actual declaration and all target-card choices.
	screen._card_clicked(trick)
	screen._seat_clicked(2)
	await _tap(screen.action_root.get_node("Confirm"))
	for _index in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: break
		screen._refresh(true)
		if screen._is_target_pick(screen.obs.pending_request):
			ctx.check(screen.target_pick_root.visible, "picker opens")
			return true
		if request.context.get("reason", "") == "nullify_window":
			if request.seat_id == 1: await _tap(screen.action_root.get_node("Pass"))
			else: ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "opponent nullify pass")
		else: break
	ctx.check(false, "did not reach target pick")
	return false

func _tap(control: Control) -> void:
	await process_frame
	var point: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event)
		await process_frame
	await process_frame
