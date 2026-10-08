extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
const NoResultFixture = preload("res://tests/fixtures/f4a_fixture.gd")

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
	ctx.begin_suite("judgment_nullify_mouse")
	for seats in [5, 8]:
		await _nullify_flow(seats, false)
		await _nullify_flow(seats, true)
		await _no_card(seats)
		for trick in [Fixture.C_LEBUSISHU, Fixture.C_BINGLIANG, Fixture.C_SHANDIAN]:
			await _judgment_result_flow(seats, trick)
		await _treasure(seats)
		await _normal_trick(seats)
		await _successive_judgments(seats)
		await _empty_judgment(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("判定与无懈真实鼠标交互回归", "yes/no, exact hand cost, nested counter, public judgment and load", "run_judgment_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _setup_judgment(seats: int, trick: int, cards: Array = []) -> RefCounted:
	var session := _start(seats, trick)
	ctx.check(Fixture.place_judgment(session, 1, trick, 1).ok, "place delayed trick on human")
	ctx.check(Fixture.give(session, 1, cards), "give response cards")
	ctx.check(Fixture.place_on_deck_top(session, Fixture.C_SHA_BLACK), "set non-heart judgment")
	session.advance()
	screen._refresh(true)
	ctx.eq(session.pending_request().context.get("reason", ""), "nullify_window", "judgment opens nullify window")
	ctx.eq(session.pending_request().seat_id, 1, "human asked first")
	return session

func _panel_button(name: String) -> Button:
	return screen.judgment_panel.get_node_or_null("Responses/" + name)

func _check_panel(session: RefCounted, counter: bool = false) -> void:
	ctx.check(screen.judgment_root.visible, "judgment panel visible")
	ctx.check(not screen.side_root.visible, "generic choice list replaced")
	ctx.check(not screen.recent_root.visible, "recent cards do not overlap dialog")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.judgment_panel.get_global_rect()), "panel within viewport")
	ctx.check(not screen.judgment_panel.get_global_rect().intersects(screen.hand_root.get_global_rect()), "hand cards reachable")
	ctx.check(not screen.judgment_panel.get_global_rect().intersects(screen.action_root.get_global_rect()), "action controls reachable")
	ctx.eq(int(screen.obs.nullify_window.depth) > 0, counter, "response type follows current scope")
	ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("反无懈" if counter else "无懈"), "visible response prompt")
	ctx.eq(screen.obs.nullify_window.trick_face.card_id, Fixture.C_LEBUSISHU, "nested panel retains original delayed trick")
	for id in session.zones.cards_in(session.store.player(2).hand_zone_id):
		ctx.check(not screen.faces.has(id), "opponent hidden hand stays private")
	var spectator := Observe.build(session.kernel, -2, "spectator")
	ctx.eq(spectator.nullify_window, screen.obs.nullify_window, "window context is public")
	ctx.check(not spectator.pending_request.has("card_candidates"), "spectator cannot access response cards")
	ctx.check(Fixture.actions(session, "judgment_revealed").is_empty(), "deck not revealed before nullify finishes")

func _nullify_flow(seats: int, counter: bool) -> void:
	ctx.begin_test("%d seats delayed nullify / counter=%s" % [seats, counter])
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_A, Fixture.C_WUXIE_B, Fixture.C_TAO_HEART])
	if counter: ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_C]), "give opponent first nullify")
	if counter:
		await _click(_panel_button("No"))
		for index in range(20):
			session.advance()
			if session.pending_request().seat_id == 2: break
			ctx.check(Fixture.cards_request(session, session.pending_request().seat_id, []).accepted, "pass before opponent nullify")
		ctx.eq(session.pending_request().seat_id, 2, "next seat can nullify delayed trick")
		ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_C]).accepted, "opponent uses first nullify")
		ctx.check(_reach_human(session), "reach human counter-nullify")
		screen._refresh(true)
	var request_id := str(screen.obs.pending_request.request_id)
	var before := Full.summaries(session)
	var input_before: int = session.state.input_seq
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		_check_panel(session, counter)
		ctx.check(_hand(Fixture.C_WUXIE_A).disabled, "hand disabled until yes")
		ctx.check(not _panel_button("Yes").disabled, "yes available with legal hand cards")
		await _capture("judgment%d_%s_prompt_%dx%d" % [seats, counter, dimensions.x, dimensions.y])
	ctx.eq(Full.summaries(session), before, "render and resize preserve rules and RNG")
	await _click(_panel_button("Yes"))
	ctx.eq(session.state.input_seq, input_before, "yes itself does not submit a rule choice")
	ctx.check(not _hand(Fixture.C_WUXIE_A).disabled, "yes enables eligible hand cards")
	ctx.check(_hand(Fixture.C_TAO_HEART).disabled, "non-nullify card remains disabled")
	ctx.check(_panel_button("Use").disabled, "cannot use before selecting card")
	await _click(_hand(Fixture.C_WUXIE_A))
	await _click(_hand(Fixture.C_WUXIE_B))
	ctx.eq(screen.draft.card_ids, [Fixture.C_WUXIE_B], "selecting second nullify replaces first, exactly one")
	await _capture("judgment%d_%s_selected" % [seats, counter])
	ctx.eq(Full.summaries(session), before, "yes and hand selection preserve authoritative state")
	ctx.check(screen.model.save().ok, "save open response window")
	screen._load_game()
	screen.set_process(false)
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "load preserves open nested scope and RNG")
	ctx.check(_panel_button("Yes") != null and _hand(Fixture.C_WUXIE_A).disabled, "load restarts local yes/no selection")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_B))
	var seq: int = session.state.input_seq
	await _click(_panel_button("Use"))
	ctx.eq(session.state.input_seq, seq + 1, "use accepts exactly one decision")
	session.advance()
	ctx.check(not session.zones.cards_in(session.store.player(1).hand_zone_id).has(Fixture.C_WUXIE_B), "selected hand cost used")
	ctx.check(session.zones.cards_in(session.store.player(1).hand_zone_id).has(Fixture.C_WUXIE_A), "unselected nullify retained")
	before = Full.summaries(session)
	screen._nullify_reply(request_id, true)
	ctx.eq(Full.summaries(session), before, "stale or double click has no effect")
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 1 if counter else 0, "counter restores delayed judgment, nullify cancels it")
	ctx.eq(session.store.card(Fixture.C_WUXIE_B).current_zone_id, &"zone:discard_pile", "used nullify discarded after chain closes")
	if counter: ctx.eq(session.store.card(Fixture.C_WUXIE_C).current_zone_id, &"zone:discard_pile", "opponent's countered nullify also discarded")
	screen._return_lobby()
	ctx.check(not screen.judgment_root.visible and screen._judgment_result.is_empty(), "lobby clears judgment display")
	ctx.end_test()

func _reach_human(session: RefCounted) -> bool:
	for index in range(50):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("reason", "") != "nullify_window": return false
		if request.seat_id == 1: return true
		ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "opponent passes counter")
	return false

func _no_card(seats: int) -> void:
	ctx.begin_test("%d seats no response card, no and autoplay" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	ctx.check(_panel_button("Yes").disabled, "no legal cards disables yes")
	var before := Full.summaries(session)
	screen._nullify_yes(str(screen.obs.pending_request.request_id))
	ctx.check(screen._nullify_selecting_request.is_empty(), "cannot enter empty hand picker")
	ctx.eq(Full.summaries(session), before, "empty picker does not change state")
	screen.model.toggle_autoplay()
	screen._refresh(true)
	ctx.check(_panel_button("No") == null, "autoplay has no human response controls")
	screen.model.toggle_autoplay()
	screen._refresh(true)
	await _click(_panel_button("No"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 1, "no lets judgment resolve")
	ctx.end_test()

func _judgment_result_flow(seats: int, trick: int) -> void:
	ctx.begin_test("%d seats judgment result card %d" % [seats, trick])
	var session := _setup_judgment(seats, trick)
	await _click(_panel_button("No"))
	_drive_to_play(session)
	_sync_display()
	ctx.check(screen.judgment_root.visible, "automatic judgment gets display hold")
	ctx.eq(screen._judgment_result.face.card_id, Fixture.C_SHA_BLACK, "shows actual revealed deck card")
	ctx.eq(screen._judgment_result.trick_face.card_id, trick, "shows delayed trick beside judgment card")
	ctx.eq(screen._judgment_result.face, Observe.card_face(session.kernel, Fixture.C_SHA_BLACK), "name suit rank match actual judgment")
	ctx.check(screen.judgment_panel.has_node("JudgmentCard"), "dedicated judgment card face")
	ctx.check(_panel_button("No") == null, "completed result does not offer nullify after deck reveal")
	ctx.check(screen._judgment_hold >= 1.8, "readable result display duration")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.judgment_panel.get_global_rect()), "result fits viewport")
		await _capture("result%d_%d_%dx%d" % [seats, trick, dimensions.x, dimensions.y])
	screen._judgment_hold = 0
	screen._render_judgment()
	ctx.check(not screen.judgment_root.visible, "result display expires")
	ctx.end_test()

func _treasure(seats: int) -> void:
	ctx.begin_test("%d seats live treasure judgment and load" % seats)
	var session := _setup_judgment(seats, Fixture.C_SHANDIAN)
	ctx.check(Fixture.place_on_deck_top(session, 9001), "treasure on deck top")
	await _click(_panel_button("No"))
	for index in range(50):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: break
		if request.kind_token() == "JUDGMENT_CHOICE": break
		ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass nullify before treasure reveal")
	screen._refresh(true)
	ctx.eq(screen.obs.pending_request.kind_token, "JUDGMENT_CHOICE", "treasure asks for suit and rank")
	ctx.eq(screen.obs.judgment_display.face.card_id, 9001, "live treasure face displayed")
	ctx.check(screen.side_root.visible and screen.judgment_root.visible, "treasure controls and display coexist")
	ctx.check(not screen.side_root.get_global_rect().intersects(screen.judgment_panel.get_global_rect()), "treasure controls do not overlap judgment display")
	ctx.check(screen.model.save().ok, "save live treasure judgment")
	screen._load_game()
	screen.set_process(false)
	ctx.eq(screen.obs.judgment_display.face.card_id, 9001, "load reconstructs treasure display")
	ctx.end_test()

func _normal_trick(seats: int) -> void:
	ctx.begin_test("%d seats ordinary trick uses same response picker" % seats)
	var session := _start(seats, Fixture.C_WUZHONG)
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUXIE_A]), "give nullify")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_WUZHONG, [1]).accepted, "use normal trick")
	session.advance()
	screen._refresh(true)
	ctx.check(not screen.obs.nullify_window.delayed, "normal trick prompt is not judgment")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_A))
	await _click(_panel_button("Use"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_revealed").size(), 0, "ordinary trick does not perform judgment")
	ctx.end_test()

func _successive_judgments(seats: int) -> void:
	ctx.begin_test("%d seats successive judgments keep result readable before next window" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	# The first frame already owns indulgence; add supply shortage for the next
	# iteration of the same judgment phase, without replacing the active scope.
	ctx.check(Fixture.place_judgment(session, 1, Fixture.C_BINGLIANG, 1).ok, "second delayed trick")
	await _click(_panel_button("No"))
	ctx.check(_reach_human(session), "reach human response for second delayed trick")
	_sync_display()
	ctx.eq(screen.obs.nullify_window.trick_face.card_id, Fixture.C_BINGLIANG, "new scope belongs to next delayed trick")
	ctx.eq(screen._judgment_result.trick_face.card_id, Fixture.C_LEBUSISHU, "completed result belongs to prior judgment")
	ctx.check(screen.judgment_panel.has_node("JudgmentCard"), "completed judgment visible before next window")
	ctx.check(_panel_button("No") == null, "new question waits for result hold to expire")
	screen._judgment_hold = 0
	screen._render_judgment(true)
	ctx.check(_panel_button("No") != null, "next response appears after result hold")
	await _click(_panel_button("No"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 2, "both delayed tricks judged once")
	ctx.end_test()

func _empty_judgment(seats: int) -> void:
	ctx.begin_test("%d seats exhausted deck has honest no-result display" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	NoResultFixture.empty_both_piles(session)
	await _click(_panel_button("No"))
	_drive_to_play(session)
	_sync_display()
	ctx.check(screen.judgment_root.visible and screen._judgment_result.no_result, "no-result panel displayed")
	ctx.check(screen._judgment_result.face.is_empty(), "no fabricated judgment card")
	ctx.check(not screen.judgment_panel.has_node("JudgmentCard"), "no fabricated card face node")
	ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("无结果"), "explicit no-result message")
	ctx.end_test()
