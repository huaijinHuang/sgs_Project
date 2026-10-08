extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
var ctx: RefCounted = Context.new()
var screen: Control
var output: String
var capture: bool = false

func _initialize() -> void:
	call_deferred("_run")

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
	ctx.begin_suite("target_pick_ui")
	for seats in [5, 8]:
		for trick in [Fixture.C_GUOHE, Fixture.C_SHUNSHOU]:
			ctx.begin_test("%d seats / %d blind pick, secrecy, save/load and stale clicks" % [seats, trick])
			var session := _start(seats, trick)
			if not _use_and_wait(session, trick):
				ctx.end_test()
				continue
			var original_hand: Array = session.zones.cards_in(session.store.player(2).hand_zone_id).duplicate()
			var own_count: int = session.kernel.hand_count(1)
			ctx.check(original_hand.size() > 1, "multiple hidden choices")
			var before := Full.summaries(session)
			for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
				root.size = dimensions
				await process_frame
				screen._layout()
				screen.set_process(false)
				_check_picker(original_hand)
				await _capture("pick%d_%d_%dx%d" % [seats, trick, dimensions.x, dimensions.y])
			ctx.eq(Full.summaries(session), before, "drawing/resizing does not mutate rules or RNG")
			ctx.check(screen.model.save().get("ok", false), "save while choosing hidden hand")
			screen._load_game()
			screen.set_process(false)
			session = screen.model.runner.session
			ctx.eq(Full.summaries(session), before, "pending-choice load preserves rules and RNG")
			_check_picker(original_hand)
			var request_id := str(screen.obs.pending_request.request_id)
			var seq: int = session.state.input_seq
			screen._target_pick_clicked("card:%d" % int(original_hand[0]), request_id)
			ctx.eq(session.state.input_seq, seq, "cannot choose a hidden entity ID")
			var button := _find_button("HandBack%d" % original_hand.size())
			ctx.check(button != null, "last anonymous back reachable")
			if button != null: button.pressed.emit()
			ctx.eq(session.state.input_seq, seq + 1, "one click immediately submits without extra confirmation")
			ctx.check(not screen.target_pick_root.visible, "picker closes once choice accepted")
			_drive_to_play(session)
			screen._refresh(true)
			var removed: Array = []
			for id in original_hand:
				if not session.zones.cards_in(session.store.player(2).hand_zone_id).has(id): removed.append(id)
			ctx.eq(removed.size(), 1, "exactly one target hand card removed")
			if removed.size() == 1:
				var destination: StringName = session.store.player(1).hand_zone_id if trick == Fixture.C_SHUNSHOU else &"zone:discard_pile"
				ctx.eq(session.store.card(removed[0]).current_zone_id, destination, "snatch gains / dismantle discards")
			ctx.eq(session.kernel.hand_count(1), own_count + (1 if trick == Fixture.C_SHUNSHOU else 0), "correct actor hand delta")
			before = Full.summaries(session)
			screen._target_pick_clicked("random_hand", request_id)
			ctx.eq(Full.summaries(session), before, "double or stale click has no effect")
			ctx.check(not screen.target_pick_root.visible and screen.target_pick_buttons.is_empty(), "cleanup after settlement")
			ctx.end_test()

			ctx.begin_test("%d seats / %d public equipment and judgment selection" % [seats, trick])
			for public_id in [Fixture.C_EQ_BAGUA, Fixture.C_LEBUSISHU]:
				session = _start(seats, trick)
				if public_id == Fixture.C_LEBUSISHU:
					for id in session.zones.cards_in(session.store.player(2).hand_zone_id).duplicate():
						ctx.check(Fixture.move_to_zone(session, id, &"zone:discard_pile").ok, "empty target hand")
				if public_id == Fixture.C_EQ_BAGUA: ctx.check(Fixture.place_equipment(session, 2, public_id).ok, "place public armor")
				else: ctx.check(Fixture.place_judgment(session, 2, public_id, 3).ok, "place public delayed trick")
				if not _use_and_wait(session, trick): continue
				ctx.eq(screen.obs.pending_request.options.has("random_hand"), public_id == Fixture.C_EQ_BAGUA, "hidden action follows actual hand presence")
				ctx.eq(screen.target_pick_buttons.size(), session.kernel.hand_count(2) + 1, "hand backs and public card coexist; empty hand has only public card")
				var public_button := _find_button("PublicCard%d" % public_id)
				ctx.check(public_button != null and public_button.text.contains(screen._card_text(public_id).split(" ")[0]), "public card face retained")
				await _capture("public%d_%d_%d" % [seats, trick, public_id])
				if public_button != null: public_button.pressed.emit()
				_drive_to_play(session)
				ctx.eq(session.store.card(public_id).current_zone_id, session.store.player(1).hand_zone_id if trick == Fixture.C_SHUNSHOU else &"zone:discard_pile", "selected public card follows correct effect")
			ctx.end_test()

		ctx.begin_test("%d seats long hand scroll, next request, autoplay and lobby cleanup" % seats)
		var session := _start(seats, Fixture.C_GUOHE)
		ctx.check(Fixture.give(session, 1, [Fixture.C_SHUNSHOU]), "give subsequent snatch")
		var ids := []
		for id in range(50, 78): ids.append(id)
		ctx.check(Fixture.give(session, 2, ids), "large hidden hand")
		if _use_and_wait(session, Fixture.C_GUOHE):
			var old_id := str(screen.obs.pending_request.request_id)
			_check_picker(session.zones.cards_in(session.store.player(2).hand_zone_id))
			var scroll: ScrollContainer = screen.target_pick_panel.get_node("CardScroll")
			await process_frame
			ctx.check(scroll.get_v_scroll_bar().max_value > scroll.size.y, "long hands scroll vertically")
			scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
			await process_frame
			await _capture("long%d_scrolled" % seats)
			var last := _find_button("HandBack%d" % session.kernel.hand_count(2))
			if last != null:
				ctx.check(Rect2(scroll.global_position, scroll.size).encloses(Rect2(last.global_position, last.size)), "last back visible after scroll")
				last.pressed.emit()
			_drive_to_play(session)
			if _use_and_wait(session, Fixture.C_SHUNSHOU):
				var before := Full.summaries(session)
				screen._target_pick_clicked("random_hand", old_id)
				ctx.eq(Full.summaries(session), before, "previous card's token cannot answer new picker")
				screen.model.toggle_autoplay()
				screen._refresh(true)
				ctx.check(not screen.target_pick_root.visible, "AI control hides human picker")
				screen._target_pick_clicked("random_hand", str(screen.obs.pending_request.request_id))
				ctx.eq(Full.summaries(session), before, "human cannot select while AI controls")
				screen.model.toggle_autoplay()
				screen._refresh(true)
				ctx.check(screen.target_pick_root.visible, "return human control restores picker")
				screen._return_lobby()
				ctx.check(not screen.target_pick_root.visible and screen.target_pick_buttons.is_empty(), "lobby releases pending picker")
		ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else:
		file.store_string(ctx.to_markdown("过河拆桥 / 顺手牵羊暗牌交互回归", "real UI signals and hidden hand projection", "run_target_pick_ui_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _start(seats: int, trick: int) -> RefCounted:
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261007, seats)
	screen.model.runner.attach(Fixture.new_session(20261007, seats, StringName("classic_identity_%d" % seats)))
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, [trick]), "give actor trick")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_RED, Fixture.C_SHAN_HEART, Fixture.C_TAO_HEART]), "give hidden target hand")
	return session

func _use_and_wait(session: RefCounted, trick: int) -> bool:
	ctx.check(Fixture.advance_to_play(session), "reach actor play phase")
	screen._refresh(true)
	screen._card_clicked(trick)
	screen._seat_clicked(2)
	ctx.check(screen.draft.get("targets", []) == [2], "UI selects designated opponent")
	ctx.check(_press(screen.action_root, "确认出牌"), "real use-card confirmation")
	for index in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: break
		screen._refresh(true)
		if screen._is_target_pick(screen.obs.pending_request):
			ctx.check(screen.target_pick_root.visible, "own pick opens dialog")
			return true
		if request.context.get("reason", "") == "nullify_window":
			ctx.check(not screen.target_pick_root.visible, "picker waits until nullification completes")
			if request.seat_id == 1: ctx.check(_press(screen.action_root, "放弃响应"), "human nullify pass stays reachable")
			else: ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass opponent nullify")
		else: break
	ctx.check(false, "did not reach target pick")
	return false

func _drive_to_play(session: RefCounted) -> void:
	for index in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("phase", "") == "PLAY": return
		if request.context.get("reason", "") == "nullify_window":
			ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass nullify")
		else:
			ctx.check(false, "unexpected post-choice request")
			return

func _check_picker(hidden_ids: Array) -> void:
	ctx.eq(screen.target_pick_buttons.size(), hidden_ids.size(), "one back per public hand count")
	ctx.check(not screen.side_root.visible, "generic options replaced by picker")
	var bounds := Rect2(screen.target_pick_panel.global_position, screen.target_pick_panel.size)
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(bounds), "picker fits viewport")
	for button in screen.target_pick_buttons:
		ctx.check(button.has_node("CardBack") and not button.has_node("SuitRank") and not button.has_node("CardName"), "anonymous back has no face nodes")
		ctx.eq(button.text, "暗手牌", "button text does not disclose name, suit or rank")
		ctx.check(not button.has_meta("card_id"), "no secret ID in button metadata")
	for id in hidden_ids:
		ctx.check(not screen.faces.has(id), "opponent faces absent from UI lookup")
	ctx.check(screen.obs.pending_request.get("card_candidates", []).is_empty(), "request carries no hidden hand IDs")
	var spectator := Observe.build(screen.model.runner.session.kernel, -2, "spectator")
	ctx.check(not spectator.pending_request.get("candidates_visible", false), "spectator has no choice candidates")

func _find_button(node_name: String) -> Button:
	for button in screen.target_pick_buttons:
		if button.name == node_name: return button
	return null

func _press(node: Node, title: String) -> bool:
	if node is Button and node.text == title and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press(child, title): return true
	return false

func _capture(title: String) -> void:
	if not capture: return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	ctx.eq(root.get_texture().get_image().save_png(output + "/" + title + ".png"), OK, "save rendered evidence")
