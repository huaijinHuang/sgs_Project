extends "res://tools/headless/run_judgment_ui_tests.gd"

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
	ctx.begin_suite("baguazhen_judgment_ui")
	for seats in [5, 8]:
		for target in [1, 2]:
			for color in ["red", "black", "empty"]:
				await _bagua(seats, target, color)
		await _decline_bagua(seats)
		await _treasure_bagua(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("八卦阵判定界面回归", "real UI ticks, activation, red/black/no-result, public origin, no nullify, load and resize", "run_baguazhen_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _setup_bagua(seats: int, target: int, color: String) -> RefCounted:
	var source := 2 if target == 1 else 1
	var session := _start(seats, Fixture.C_SHA_BLACK)
	ctx.check(Fixture.give(session, source, [Fixture.C_SHA_BLACK]), "source has slash")
	ctx.check(Fixture.place_equipment(session, target, Fixture.C_EQ_BAGUA).ok, "target wears bagua")
	ctx.check(Fixture.give(session, target, [Fixture.C_SHAN_HEART]), "target can respond after black judgment")
	if source == 2:
		for turn in range(2, seats + 2):
			var advanced := Fixture.auto(session, {"stop_at_turn": turn})
			ctx.eq(str(advanced.stop_reason), "stop_at_turn", "reach next turn")
			if session.pending_request().seat_id == source: break
	ctx.check(Fixture.advance_to_play(session), "reach source play")
	if color == "empty": NoResultFixture.empty_both_piles(session)
	else: ctx.check(Fixture.set_deck_top_matching(session, color) >= 0, "set judgment color")
	var used: RefCounted = Fixture.use_card(session, source, Fixture.C_SHA_BLACK, [target])
	ctx.check(used.accepted, "use slash: %s" % used.message)
	session.advance()
	screen._refresh(true)
	ctx.eq(session.pending_request().context.get("reason", ""), "baguazhen_confirm", "reach activation")
	# Start from the activation boundary, excluding unrelated setup/play displays.
	screen._reset_plays()
	screen.play_cursor = int(session.journal.events.back().seq)
	screen.model.runner.registry.register(target, preload("res://src/presentation/controllers/player_controller.gd").new())
	screen._refresh(true)
	return session

func _panel_button(name: String) -> Button:
	return screen.judgment_panel.get_node_or_null("Responses/" + name) if is_instance_valid(screen.judgment_panel) else null

func _bagua(seats: int, target: int, color: String) -> void:
	ctx.begin_test("%d seats target=%d bagua %s" % [seats, target, color])
	var session := _setup_bagua(seats, target, color)
	var health: int = session.store.player(target).health
	if target == 1: ctx.check(screen.judgment_root.visible, "human activation uses judgment panel")
	if target == 1 and _panel_button("BaguaYes") != null:
		ctx.check(not screen.side_root.visible, "dedicated activation replaces generic options")
		ctx.check(screen.model.save().ok, "save activation")
		var before := Full.summaries(session)
		screen._load_game()
		screen.set_process(false)
		session = screen.model.runner.session
		ctx.eq(Full.summaries(session), before, "load preserves activation state")
		var old_button := _panel_button("BaguaYes")
		var old_request := str(screen.obs.pending_request.request_id)
		await _capture("bagua%d_%s_activation" % [seats, color])
		await _click(old_button)
		var input_seq: int = session.state.input_seq
		screen._baguazhen_reply(old_request, true)
		ctx.eq(session.state.input_seq, input_seq, "stale activation cannot submit twice")
	else:
		ctx.check(NoResultFixture.choose_option(session, target, "use_baguazhen").accepted, "activate bagua")
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	screen.qa_pause = false
	var shown := false
	for index in range(80):
		screen._process(1.0 / 60.0)
		await process_frame
		if screen._judgment_hold > 0:
			shown = true
			break
	screen.qa_pause = true
	ctx.check(shown, "actual UI tick displays judgment before later responses")
	ctx.check(screen.judgment_root.visible, "result is visible")
	if shown:
		ctx.eq(screen._judgment_result.reason, "baguazhen", "result retains bagua origin")
		ctx.eq(screen._judgment_result.trick_face.get("card_id", -1), Fixture.C_EQ_BAGUA, "shows actual public armor")
		ctx.check(screen.judgment_panel.get_node("Title").text.contains("八卦阵"), "title identifies bagua")
		ctx.check(screen._judgment_hold >= 1.8, "readable result hold even at fastest speed")
		ctx.check(_panel_button("No") == null and _panel_button("BaguaYes") == null, "result has no nullify or activation buttons")
		ctx.check(screen.obs.nullify_window.is_empty(), "bagua never opens nullify")
		if color == "empty":
			ctx.check(screen._judgment_result.no_result and screen._judgment_result.face.is_empty(), "no fabricated card on exhausted deck")
			ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("无结果"), "honest no-result message")
		else:
			var effective: Dictionary = Fixture.actions(session, "judgment_effective")[0]
			ctx.eq(screen._judgment_result.face.card_id, effective.card_id, "shows actual revealed judgment")
			ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("红色" if color == "red" else "黑色"), "color outcome explained")
		var panel_id: int = screen.judgment_panel.get_instance_id()
		var before := Full.summaries(session)
		for player in screen.obs.players:
			if int(player.seat_id) == 1: continue
			for id in session.zones.cards_in(session.store.player(int(player.seat_id)).hand_zone_id):
				ctx.check(not screen.faces.has(id), "opponent hand faces stay private")
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.set_process(false)
			ctx.eq(screen.judgment_panel.get_instance_id(), panel_id, "resize retains panel")
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.judgment_panel.get_global_rect()), "panel fits viewport")
			ctx.check(not screen.judgment_panel.get_global_rect().intersects(screen.hand_root.get_global_rect()), "hand stays reachable")
			ctx.check(not screen.judgment_panel.get_global_rect().intersects(screen.action_root.get_global_rect()), "controls stay reachable")
			await _capture("bagua%d_target%d_%s_%dx%d" % [seats, target, color, dimensions.x, dimensions.y])
		ctx.eq(Full.summaries(session), before, "render and resize preserve rules and RNG")
		screen._process(0.9)
		ctx.check(screen.judgment_root.visible and screen._judgment_hold > 0, "later response does not overwrite readable result")
		screen._judgment_hold = 0
		screen.display_hold = 0
		screen._refresh(true)
		ctx.check(not screen.judgment_root.visible, "result expires cleanly")
	if color != "red":
		session.advance()
		ctx.eq(session.pending_request().context.get("reason", ""), "slash_target_response", "failed or no-result judgment continues dodge request")
		ctx.check(Fixture.cards_request(session, target, [Fixture.C_SHAN_HEART]).accepted, "real dodge still accepted")
		session.advance()
	else: ctx.eq(Fixture.event_count(session, "SLASH_DODGED"), 1, "red grants virtual dodge")
	ctx.eq(session.store.player(target).health, health, "correct dodge prevents damage")
	ctx.check(Fixture.actions(session, "trick_nullify_window_closed").is_empty(), "bagua creates no nullify settlement")
	screen._return_lobby()
	ctx.check(not screen.judgment_root.visible and screen._judgment_result.is_empty(), "lobby clears result")
	ctx.end_test()

func _treasure_bagua(seats: int) -> void:
	ctx.begin_test("%d seats treasure bagua judgment and load" % seats)
	var session := _setup_bagua(seats, 1, "red")
	ctx.check(Fixture.place_on_deck_top(session, 9001), "treasure as judgment card")
	await _click(_panel_button("BaguaYes"))
	session.advance()
	screen._refresh(true)
	ctx.eq(screen.obs.pending_request.kind_token, "JUDGMENT_CHOICE", "treasure asks for suit")
	ctx.check(not screen.obs.judgment_display.need_rank, "bagua requires no rank")
	ctx.eq(screen.obs.judgment_display.face.card_id, 9001, "actual treasure displayed live")
	ctx.eq(screen.obs.judgment_display.trick_face.card_id, Fixture.C_EQ_BAGUA, "live display retains armor origin")
	ctx.check(screen.side_root.visible and screen.judgment_root.visible, "suit controls coexist with judgment")
	ctx.check(not screen.side_root.get_global_rect().intersects(screen.judgment_panel.get_global_rect()), "suit controls do not overlap judgment")
	var before := Full.summaries(session)
	ctx.check(screen.model.save().ok, "save live treasure judgment")
	screen._load_game()
	screen.set_process(false)
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "load preserves live judgment and RNG")
	ctx.eq(screen.obs.judgment_display.trick_face.card_id, Fixture.C_EQ_BAGUA, "load reconstructs armor origin")
	ctx.check(screen.side_root.visible, "loaded suit controls remain visible")
	await _capture("bagua%d_treasure_choice" % seats)
	await _click(_button_text(screen.side_root, screen._option_text("heart")))
	ctx.eq(screen.draft.get("option", ""), "heart", "physical mouse selects heart")
	await _click(screen.action_root.get_node("Confirm"))
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	screen.qa_pause = false
	for index in range(80):
		screen._process(1.0 / 60.0)
		if screen._judgment_hold > 0: break
	screen.qa_pause = true
	ctx.check(screen._judgment_hold > 0, "treasure result gets readable hold")
	if screen._judgment_hold <= 0:
		ctx.end_test()
		return
	ctx.eq(screen._judgment_result.face.suit, 1, "effective suit reflects chosen heart")
	ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("红色"), "chosen red suit grants dodge")
	ctx.eq(session.store.card(9001).suit, -1, "temporary suit does not mutate treasure")
	await _capture("bagua%d_treasure_result" % seats)
	screen._return_lobby()
	ctx.end_test()

func _decline_bagua(seats: int) -> void:
	ctx.begin_test("%d seats decline bagua" % seats)
	var session := _setup_bagua(seats, 1, "red")
	if _panel_button("BaguaNo") != null: await _click(_panel_button("BaguaNo"))
	else: ctx.check(NoResultFixture.choose_option(session, 1, "decline").accepted, "decline bagua")
	session.advance()
	screen._refresh(true)
	ctx.eq(Fixture.actions(session, "judgment_revealed").size(), 0, "decline does not reveal deck")
	ctx.eq(session.pending_request().context.get("reason", ""), "slash_target_response", "decline goes directly to dodge")
	ctx.check(not screen.judgment_root.visible, "declined activation closes panel")
	ctx.end_test()
