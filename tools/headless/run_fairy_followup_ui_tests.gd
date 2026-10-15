extends "res://tools/headless/run_fairy_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/FairyFollowup/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("fairy_followup_actual_controls")
	await _selection()
	await _fanghua_reveals()
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _discard_many()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("芳菲仙子试玩反馈交互回归", "2026-10-12 反馈", "run_fairy_followup_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _discard_many() -> void:
	ctx.begin_test("many-card discard scroll retry save-load %dx%d" % [root.size.x, root.size.y])
	var session: RefCounted = screen.model.runner.session
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5, 6, 7, 8]}
	session.state.turn.turn_seat_id = 1
	session.state.turn.phase = Enums.Phase.DISCARD
	var extra: Array = session.zones.cards_in(session.kernel.zone_main_deck()).slice(0, 20)
	ctx.check(Fixture.give(session, 1, extra), "large hand")
	if session.store.card(10001).current_zone_id != session.store.player(1).hand_zone_id:
		ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 1, [10001], &"fairy_test_fixture"), "held special Qi participates in ordinary discard")
	session.store.player(1).health = 3
	var frame: RefCounted = load("res://src/rules/turns/discard_frame.gd").new()
	frame.local["seat_id"] = 1
	session.kernel.push_frame(frame)
	session.advance()
	screen._refresh(true)
	await process_frame
	var request: RefCounted = session.state.pending_request
	var chosen: Array = request.card_candidates.slice(0, request.min_count - 1) + [10001]
	var before: int = session.kernel.hand_count(1)
	ctx.check(screen.action_root.get_node("Confirm").disabled, "zero selected cannot confirm mandatory discard")
	screen.draft = {"card_ids": [int(chosen[0])]}
	screen._refresh(true)
	ctx.check(screen.action_root.get_node("Confirm").disabled, "insufficient selection cannot click confirm")
	var rejected: Dictionary = screen.model.submit(screen._payload())
	ctx.check(not rejected.get("ok", false), "old partial submission rejected without stopping human editing")
	ctx.check(not screen.model.runner.stopped, "failed draft does not stop runner")
	ctx.check(screen.model.save().get("ok", false), "save pending large discard")
	screen._load_game()
	session = screen.model.runner.session
	request = session.state.pending_request
	ctx.eq(request.min_count, before - 3, "same correct discard count after real file load")
	ctx.eq(screen.draft, {}, "load clears obsolete selection draft")
	for id in chosen:
		var row: Control = screen.hand_scroll.get_child(0)
		var button: Button
		for candidate in row.get_children():
			if int(candidate.get_meta("card_id")) == int(id): button = candidate
		screen.hand_scroll.scroll_horizontal = int(button.position.x)
		await process_frame
		await _tap(button)
	ctx.eq(screen.draft.get("card_ids", []).size(), request.min_count, "correct number selected through actual cards")
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "confirm enabled after required count")
	ctx.check(screen.hand_root.get_node("HandHint").text.contains("应弃 %d" % request.min_count), "current required and selected counts visible")
	var last_button: Button = screen.hand_scroll.get_child(0).get_child(-1)
	var selected_style: StyleBoxFlat = last_button.get_theme_stylebox("normal")
	ctx.eq(selected_style.border_width_left, 4, "selected card strong border")
	ctx.eq(last_button.get_node("CardState").text, "✓ 已选择", "checkmark accompanies color")
	await _capture("discard_selected_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	ctx.eq(session.kernel.hand_count(1), 3, "discard really resolves to health limit")
	ctx.eq(before - session.kernel.hand_count(1), chosen.size(), "exactly selected cards discarded")
	for id in chosen: ctx.eq(session.store.card(int(id)).current_zone_id, session.kernel.zone_discard_pile(), "selected card moved")
	ctx.end_test()

func _fanghua_reveals() -> void:
	for suit_count in range(1, 5):
		ctx.begin_test("fanghua %d suits waits for real confirm" % suit_count)
		var session: RefCounted = screen.model.runner.session
		session.state.frames.clear()
		session.state.pending_request = null
		session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5, 6, 7, 8]}
		var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
		var top: Array = []
		for index in range(5):
			for id in deck.card_ids:
				if session.store.card(id).suit == index % suit_count and not top.has(id): top.append(id); break
		deck.card_ids.assign(top + Array(deck.card_ids).filter(func(id: int): return not top.has(id)))
		session.kernel.fairy.push(session.kernel, "fanghua", 1, [1])
		session.advance()
		var own := Observe.build(session.kernel, 1)
		ctx.check(session.submit_decision(1, Codec.encode(own.pending_request, {"option": "发动芳华"})).accepted, "activate skill")
		session.advance()
		screen._refresh(true)
		await process_frame
		ctx.eq(session.state.pending_request.context.reason, "fairy_fanghua_reveal", "reveal request before settlement")
		ctx.check(screen.fairy_choice_panel.visible, "display stays visible")
		ctx.eq(screen.fairy_choice_panel.get_node("PrivateCards").get_child_count(), 5, "all five face cards")
		var before := Full.summaries(session)
		for _i in range(5):
			session.advance()
			await process_frame
		ctx.eq(Full.summaries(session), before, "no rule advance without confirmation")
		ctx.check(screen.model.save().get("ok", false), "save pending reveal")
		screen._load_game()
		session = screen.model.runner.session
		await process_frame
		ctx.check(screen.fairy_choice_panel.visible and screen.fairy_choice_panel.has_node("ConfirmFanghua"), "private display restored after file load")
		ctx.check(not Observe.build(session.kernel, 2).pending_request.has("context"), "another seat cannot see reveal")
		await _capture("fanghua_%d_suits_reveal" % suit_count)
		await _tap(screen.fairy_choice_panel.get_node("ConfirmFanghua"))
		session.advance()
		if suit_count == 2:
			ctx.eq(session.state.pending_request.context.reason, "fairy_fanghua_pick", "two suits proceed to actual choice only after confirm")
		else:
			ctx.check(session.state.pending_request == null or session.state.pending_request.context.get("reason", "") != "fairy_fanghua_reveal", "confirmation allows effect settlement")
		ctx.end_test()
