extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
const Projector = preload("res://src/rules/observation/event_projector.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/DismantleDisplay/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("dismantle_discard_central_display")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		if args.has("smoke"):
			await _dismantle(5, "hand")
			await _dismantle(8, "equipment")
			continue
		for seats in [5, 8]:
			for zone in ["hand", "equipment", "judgment", "treasure"]:
				await _dismantle(seats, zone)
			await _snatch_stays_private(seats)
		await _countered()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("过河拆桥被弃牌中央展示", "实际鼠标选牌；四区域、五人八人、秘密手牌、无懈抵消、存读档与重复刷新", "run_dismantle_display_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _start(seats: int, trick: int) -> RefCounted:
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261007, seats)
	screen.model.runner.attach(Fixture.new_session(20261007, seats, StringName("classic_identity_%d" % seats), {"original_heroes": [{"seat_id": 5, "hero_id": "longgong"}]}))
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, [trick]), "give actor trick")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHA_RED, Fixture.C_SHAN_HEART, Fixture.C_TAO_HEART]), "give hidden target hand")
	return session

func _use_mouse(session: RefCounted, trick: int, reason: String) -> bool:
	ctx.check(Fixture.advance_to_play(session), "reach actor play phase")
	screen._refresh(true)
	await _click(_hand(trick))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, UI.text("play")))
	ctx.check(_wait_for(session, reason), "reach target picker")
	return session.pending_request() != null and session.pending_request().context.get("reason", "") == reason

func _dismantle(seats: int, zone: String) -> void:
	ctx.begin_test("%d seats %s discard shown %dx%d" % [seats, zone, root.size.x, root.size.y])
	var session := _start(seats, Fixture.C_GUOHE)
	var expected := -1
	match zone:
		"equipment":
			expected = Fixture.C_EQ_HANBING
			ctx.check(Fixture.place_equipment(session, 2, expected).ok, "public weapon fixture")
		"judgment":
			expected = Fixture.C_LEBUSISHU
			ctx.check(Fixture.place_judgment(session, 2, expected, 3).ok, "public judgment fixture")
		"treasure":
			expected = 10006
			ctx.check(Fixture.place_treasure(session, 2, expected).ok, "public treasure fixture without discard recovery cost")
	if not await _use_mouse(session, Fixture.C_GUOHE, "effect_dismantle_pick"):
		ctx.end_test()
		return
	var original: Array = session.zones.cards_in(session.store.player(2).hand_zone_id).duplicate()
	for id in original: ctx.check(not screen.faces.has(id), "unselected hand face remains secret before discard")
	if zone == "hand": _check_picker(original)
	ctx.check(screen.model.save().get("ok", false), "save pending pick")
	var before := Full.summaries(session)
	screen._load_game()
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "load preserves pending selection and RNG")
	var button := _find_button("HandBack1" if zone == "hand" else "PublicCard%d" % expected)
	await _click(button)
	_drive_to_play(session)
	if zone == "hand":
		var removed: Array = original.filter(func(id: int): return not session.zones.cards_in(session.store.player(2).hand_zone_id).has(id))
		ctx.eq(removed.size(), 1, "one hidden hand card actually discarded")
		if removed.size() == 1: expected = int(removed[0])
	ctx.eq(session.store.card(expected).current_zone_id, session.kernel.zone_discard_pile(), "selected entity in discard pile")
	_sync_display()
	var shown: Array = screen.recent_cards.filter(func(entry: Dictionary): return entry.get("discarded", false))
	ctx.eq(shown.size(), 1, "actual discarded card has one central display")
	if shown.size() == 1:
		var entry: Dictionary = shown[0]
		ctx.eq(int(entry.face.card_id), expected, "central face is the actual discarded card")
		ctx.eq(entry.face, Observe.card_face(session.kernel, expected), "name suit and rank match entity")
		ctx.eq(int(entry.seat), 2, "display originates from original holder")
		ctx.eq(entry.node.get_node("UsageLabel").text, "%d号\n过河拆桥弃置" % screen._seat_number(2), "discard label distinct from using a card")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(entry.node.get_global_rect()), "discard face fits viewport")
		ctx.check(not entry.node.get_global_rect().intersects(screen.action_root.get_global_rect()), "display leaves controls reachable")
		ctx.eq(entry.node.mouse_filter, Control.MOUSE_FILTER_IGNORE, "display cannot block input")
	var projected := Projector.project(session.kernel, session.journal.events, -2, "spectator")
	var discarded: Array = projected.events.filter(func(event: Dictionary): return event.type == "ZONE_MOVE" and event.payload.get("reason", "") == "trick_dismantle")
	ctx.eq(discarded.size(), 1, "one completed public discard event")
	if discarded.size() == 1:
		ctx.eq(discarded[0].payload.public_card_faces.size(), 1, "public event exposes only discarded face")
		ctx.eq(discarded[0].payload.public_card_faces[0].card_id, expected, "spectator sees actual publicly discarded card")
	for id in original:
		if id != expected:
			ctx.check(not screen.faces.has(id), "remaining opponent hand stays secret")
			ctx.check(not screen.recent_cards.any(func(entry: Dictionary): return int(entry.face.card_id) == id), "remaining hand never appears centrally")
	var stable := Full.summaries(session)
	for _i in range(3): _sync_display()
	ctx.eq(screen.recent_cards.filter(func(entry: Dictionary): return entry.get("discarded", false)).size(), 1, "refresh never duplicates discard display")
	ctx.eq(Full.summaries(session), stable, "display does not mutate rules or RNG")
	await _capture("dismantle_%d_%s_%dx%d" % [seats, zone, root.size.x, root.size.y])
	ctx.check(screen.model.save().get("ok", false), "save completed discard")
	screen._load_game()
	session = screen.model.runner.session
	_sync_display()
	ctx.eq(screen.recent_cards.filter(func(entry: Dictionary): return entry.get("discarded", false)).size(), 1, "historical public discard restored once")
	ctx.eq(Full.summaries(session), stable, "display restoration preserves rule state")
	screen._return_lobby()
	ctx.check(screen.recent_cards.is_empty() and screen.play_queue.is_empty(), "lobby clears central display")
	ctx.end_test()

func _snatch_stays_private(seats: int) -> void:
	ctx.begin_test("%d seats snatched hand stays private %dx%d" % [seats, root.size.x, root.size.y])
	var session := _start(seats, Fixture.C_SHUNSHOU)
	if await _use_mouse(session, Fixture.C_SHUNSHOU, "effect_snatch_pick"):
		var original: Array = session.zones.cards_in(session.store.player(2).hand_zone_id).duplicate()
		await _click(_find_button("HandBack1"))
		_drive_to_play(session)
		_sync_display()
		ctx.check(screen.recent_cards.all(func(entry: Dictionary): return not original.has(int(entry.face.card_id))), "snatched hand card is never publicly displayed")
	ctx.end_test()

func _countered() -> void:
	ctx.begin_test("countered dismantle has no discarded-card display %dx%d" % [root.size.x, root.size.y])
	var session := _start(5, Fixture.C_GUOHE)
	ctx.check(Fixture.give(session, 3, [Fixture.C_WUXIE_A]), "counter fixture")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_GUOHE))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, UI.text("play")))
	var countered := false
	for _i in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("phase", "") == "PLAY": break
		if request.context.get("reason", "") != "nullify_window":
			ctx.check(false, "countered card must not open target picker")
			break
		var ids := [Fixture.C_WUXIE_A] if not countered and request.seat_id == 3 else []
		ctx.check(Fixture.cards_request(session, request.seat_id, ids).accepted, "fixture nullify response")
		if not ids.is_empty(): countered = true
	ctx.check(countered, "dismantle actually countered")
	_sync_display()
	ctx.eq(session.kernel.hand_count(2), 3, "target hand unchanged")
	ctx.check(screen.recent_cards.all(func(entry: Dictionary): return not entry.get("discarded", false)), "no fictitious discard display after nullification")
	ctx.end_test()
