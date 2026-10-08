extends "res://tools/headless/run_target_pick_ui_tests.gd"
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")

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
	ctx.begin_suite("fire_collateral_mouse_interaction")
	for seats in [5, 8]:
		await _fire(seats, false)
		await _fire(seats, true)
		await _collateral(seats)
		await _collateral_effect(seats, false)
		await _collateral_effect(seats, true)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("火攻与借刀杀人真实鼠标交互回归", "public reveal and ordered legal roles", "run_fire_collateral_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _fire(seats: int, decline: bool) -> void:
	ctx.begin_test("%d seats fire reveal, secrecy, resize, load, decline=%s" % [seats, decline])
	var session := _start(seats, Fixture.C_HUOGONG)
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUZHONG]), "give same-suit discard")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_HUOGONG))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, UI.text("play")))
	ctx.check(_wait_for(session, "huogong_show"), "reach opponent show choice")
	_sync_display()
	for id in session.zones.cards_in(session.store.player(2).hand_zone_id):
		ctx.check(not screen.faces.has(id), "opponent hand face not exposed before reveal")
	for entry in screen.recent_cards: ctx.check(not entry.reveal, "no reveal before target chooses")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHAN_HEART]).accepted, "opponent chooses a hand card")
	ctx.check(_wait_for(session, "huogong_discard"), "reach same-suit discard")
	_sync_display()
	var hand_before: Array = session.zones.cards_in(session.store.player(2).hand_zone_id).duplicate()
	var count_before: Dictionary = screen.tracker.counter(screen.obs)
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		_check_reveal(session)
		await _capture("fire%d_%s_%dx%d" % [seats, decline, dimensions.x, dimensions.y])
	ctx.eq(Full.summaries(session), before, "render and resize preserve rules and RNG")
	ctx.eq(screen.tracker.counter(screen.obs), count_before, "showing a hand card does not alter public counter")
	ctx.check(screen.model.save().ok, "save while deciding same-suit discard")
	screen._load_game()
	screen.set_process(false)
	session = screen.model.runner.session
	_sync_display()
	_check_reveal(session)
	ctx.eq(Full.summaries(session), before, "mid-fire load preserves rules")
	var hp: int = session.store.player(2).health
	if decline:
		await _click(_button_text(screen.action_root, UI.text("pass")))
	else:
		await _click(_hand(Fixture.C_WUZHONG))
		await _click(_button_text(screen.action_root, UI.text("respond")))
	_drive_to_play(session)
	ctx.eq(session.store.player(2).health, hp - (0 if decline else 1), "same-suit discard deals fire damage; passing does not")
	ctx.eq(session.zones.cards_in(session.store.player(2).hand_zone_id), hand_before, "revealed card remains in target hand after settlement")
	if not decline: ctx.eq(session.store.card(Fixture.C_WUZHONG).current_zone_id, &"zone:discard_pile", "chosen cost discarded")
	screen._return_lobby()
	ctx.check(screen.recent_cards.is_empty() and screen.play_queue.is_empty(), "lobby clears reveal display")
	ctx.end_test()

func _check_reveal(session: RefCounted) -> void:
	ctx.check(not screen.recent_cards.is_empty(), "central display exists")
	if screen.recent_cards.is_empty(): return
	var entry: Dictionary = screen.recent_cards[-1]
	ctx.check(entry.reveal, "latest central card is explicitly a reveal")
	ctx.eq(entry.face.card_id, Fixture.C_SHAN_HEART, "display exactly the chosen hand card")
	ctx.eq(entry.face, Observe.card_face(session.kernel, Fixture.C_SHAN_HEART), "public face contains actual name, suit and rank")
	ctx.eq(entry.node.get_node("UsageLabel").text, "%d号 火攻展示" % screen._seat_number(2), "caption names target as showing owner")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(entry.node.get_global_rect()), "central reveal fits viewport")
	ctx.check(not entry.node.get_global_rect().intersects(screen.action_root.get_global_rect()), "central reveal leaves response controls reachable")
	ctx.eq(session.store.card(Fixture.C_SHAN_HEART).current_zone_id, session.store.player(2).hand_zone_id, "showing does not move card")
	for id in session.zones.cards_in(session.store.player(2).hand_zone_id):
		ctx.check(not screen.faces.has(id), "unselected opponent hand stays outside private UI lookup")
	var duplicates := 0
	for card in screen.recent_cards:
		if card.reveal: duplicates += 1
	ctx.eq(duplicates, 1, "repeated refresh does not duplicate reveal")

func _collateral(seats: int) -> void:
	ctx.begin_test("%d seats all ordered collateral pairs through actual mouse input" % seats)
	var session := _start(seats, Fixture.C_JIEDAO)
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "give another actor card for switching")
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_ZHUGELIANNU).ok, "range-one weapon for first wielder")
	ctx.check(Fixture.place_equipment(session, 3, Fixture.C_EQ_QINGGANG).ok, "second wielder also legal as a victim")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	await _click(_hero(4))
	await _click(_hand(Fixture.C_JIEDAO))
	ctx.eq(screen.selected_target, -1, "selecting collateral clears previous generic role")
	var actions: Array = screen._collateral_actions().duplicate(true)
	ctx.check(actions.size() > 2, "multiple legal complete pairs")
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		for action in actions:
			screen._clear_draft()
			screen._refresh(true)
			await _click(_hand(Fixture.C_JIEDAO))
			var wielder: int = action.targets[0]
			var victim: int = action.forced_slash_target_seat_id
			await _click(_hero(wielder))
			ctx.eq(screen.selected_target, wielder, "first click selects wielder even if also a potential victim")
			ctx.check(screen.draft.is_empty(), "first click never infers victim")
			ctx.check(_button_text(screen.action_root, UI.text("play")).disabled, "cannot confirm after only first click")
			ctx.eq(_hero(wielder).get_node("SeatState").text, "① 出杀者", "first role marked on hero")
			await _click(_hero(victim))
			ctx.eq(screen.draft.get("targets", []), [wielder], "second click retains sole rule target as wielder")
			ctx.eq(screen.draft.get("forced_slash_target_seat_id", -1), victim, "second click assigns forced slash victim")
			ctx.eq(_hero(victim).get_node("SeatState").text, "② 被杀者", "second role marked including human self")
			ctx.check(not _button_text(screen.action_root, UI.text("play")).disabled, "exact pair enables confirm")
			ctx.check(session.preview_decision(str(screen.obs.pending_request.request_id), Codec.encode(screen.obs.pending_request, screen._payload())).ok, "pair passes authoritative validation")
			await _click(_hero(wielder))
			ctx.check(screen.draft.is_empty() and screen.selected_target == -1, "click first role again resets pair")
		screen._clear_draft()
		screen._refresh(true)
		await _click(_hand(Fixture.C_JIEDAO))
		await _click(_hero(1))
		ctx.eq(screen.selected_target, -1, "human without weapon cannot be first role")
		await _click(_hero(2))
		await _capture("collateral%d_first_%dx%d" % [seats, dimensions.x, dimensions.y])
		await _click(_hero(4))
		ctx.check(screen.selected_target == 2 and screen.draft.is_empty(), "out-of-range second click ignored")
		await _click(_hero(3))
		ctx.eq(screen.draft.get("forced_slash_target_seat_id", -1), 3, "armed second character is victim, not replacement wielder")
		await _capture("collateral%d_pair_%dx%d" % [seats, dimensions.x, dimensions.y])
		await _click(_hero(1))
		ctx.eq(screen.draft.get("forced_slash_target_seat_id", -1), 1, "victim can be changed while first role stays fixed")
		await _click(_button_text(screen.action_root, UI.text("cancel")))
		ctx.check(screen.selected_card == -1 and screen.selected_target == -1 and screen.draft.is_empty(), "cancel clears both roles")
		await _click(_hand(Fixture.C_JIEDAO))
		await _click(_hero(2))
		await _click(_hand(Fixture.C_JIEDAO))
		ctx.check(screen.selected_card == -1 and screen.selected_target == -1, "deselecting card clears first role")
		await _click(_hand(Fixture.C_JIEDAO))
		await _click(_hero(2))
		await _click(_hand(Fixture.C_SHA_BLACK))
		ctx.eq(screen.selected_target, -1, "switching card clears collateral role")
	ctx.eq(Full.summaries(session), before, "all selection and cancellation preserve rules and RNG")
	ctx.end_test()

func _collateral_effect(seats: int, use_slash: bool) -> void:
	ctx.begin_test("%d seats collateral exact command, use_slash=%s" % [seats, use_slash])
	var session := _start(seats, Fixture.C_JIEDAO)
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_ZHUGELIANNU).ok, "equip wielder")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_JIEDAO))
	await _click(_hero(2))
	await _click(_hero(3))
	var seq: int = session.state.input_seq
	await _click(_button_text(screen.action_root, UI.text("play")))
	ctx.eq(session.state.input_seq, seq + 1, "confirm accepts exactly one input")
	ctx.check(_wait_for(session, "jiedaosharen_command"), "reach forced slash command")
	var command: RefCounted = session.pending_request()
	ctx.eq(command.seat_id, 2, "command asks first-click wielder")
	ctx.eq(command.context.forced_slash_target_seat_id, 3, "command targets second-click victim")
	var hp: int = session.store.player(3).health
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHA_RED] if use_slash else []).accepted, "wielder responds")
	if use_slash:
		ctx.check(_wait_for(session, "slash_target_response"), "reach victim's dodge response")
		ctx.eq(session.pending_request().seat_id, 3, "only chosen victim asked to dodge")
		ctx.check(Fixture.cards_request(session, 3, []).accepted, "victim declines dodge")
	_drive_to_play(session)
	ctx.eq(session.store.player(3).health, hp - (1 if use_slash else 0), "slash damage follows exact victim")
	ctx.eq(session.store.card(Fixture.C_EQ_ZHUGELIANNU).current_zone_id, session.store.player(2).equipment_zone_id if use_slash else session.store.player(1).hand_zone_id, "slash keeps weapon; decline transfers weapon to card user")
	screen._refresh(true)
	ctx.check(screen.selected_target == -1 and screen.draft.is_empty(), "next request expires selected roles")
	ctx.end_test()

func _wait_for(session: RefCounted, reason: String) -> bool:
	for index in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: return false
		if request.context.get("reason", "") == reason:
			screen._refresh(true)
			return true
		if request.context.get("reason", "") != "nullify_window": return false
		ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass nullify")
	return false

func _sync_display() -> void:
	screen._refresh(true)
	screen._sync_plays()
	while not screen.play_queue.is_empty(): screen._show_play(screen.play_queue.pop_front())
	# Match the final refresh in the real UI tick after a reveal clears its hold.
	screen._refresh(true)
	screen.position_recent_cards(false)

func _hero(seat: int) -> Button:
	var parent: Control = screen.own_root if seat == 1 else screen.table_root
	return parent.get_node_or_null("Seat%d" % seat)

func _hand(card_id: int) -> Button:
	return _button_text(screen.hand_root, screen._card_text(card_id).replace(" ", "\n\n"))

func _button_text(node: Node, value: String) -> Button:
	if node is Button and node.text == value: return node
	for child in node.get_children():
		var found := _button_text(child, value)
		if found != null: return found
	return null

func _click(button: Button) -> void:
	ctx.check(button != null, "mouse control exists")
	if button == null: return
	await process_frame
	ctx.check(not button.disabled, "mouse control enabled")
	if button.disabled: return
	var point: Vector2 = root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, false)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, false)
	await process_frame
