extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
const Enums = preload("res://src/data/f2_enums.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/IdentityNotes"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.gui_embed_subwindows = true
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.model.set_sound(false, 0.0, false)
	screen.ui_audio.configure(false, 0.0)
	ctx.begin_suite("identity_notes_ui")
	for seats in [5, 8]:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			await _notes_controls(seats, dimensions)
		await _save_and_reveal(seats)
	ctx.check(await AudioCleanup.dispose_screen(self, screen), "UI audio released")
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("玩家暂定身份按钮回归", "synthetic viewport mouse and popup keyboard input; save/load, public identity precedence and rule isolation", "run_identity_notes_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _unknown_seat() -> int:
	for player in screen.obs.players:
		if int(player.seat_id) != 1 and str(player.identity_id) == "": return int(player.seat_id)
	return -1

func _notes_controls(seats: int, dimensions: Vector2i) -> void:
	ctx.begin_test("%d seats %dx%d mark/change/clear without selecting target" % [seats, dimensions.x, dimensions.y])
	root.size = dimensions
	await process_frame
	var session := _start(seats, Fixture.C_SHA_BLACK)
	ctx.check(Fixture.advance_to_play(session), "human action request")
	screen._refresh(true)
	await _click(_note_hand(screen.hand_root, Fixture.C_SHA_BLACK))
	var seat := _unknown_seat()
	ctx.check(seat > 1, "unknown opponent available")
	var card := _hero(seat)
	var note: MenuButton = card.get_node_or_null("IdentityNote")
	ctx.check(note != null and note.visible, "small identity marker exists")
	ctx.eq(note.text, "标记", "unmarked text invites marking")
	ctx.check(card.get_global_rect().encloses(note.get_global_rect()), "button stays inside hero card")
	ctx.eq(note.mouse_filter, Control.MOUSE_FILTER_STOP, "button consumes clicks before hero target control")
	for player in screen.obs.players:
		if str(player.identity_id) != "":
			var public_card := _hero(int(player.seat_id))
			ctx.check(public_card.get_node("Identity").visible, "known identity remains readable")
			ctx.check(public_card.get_node_or_null("IdentityNote") == null or not public_card.get_node("IdentityNote").visible, "no guess button on publicly known identity")
	var before := Full.summaries(session)
	var controllers: Dictionary = screen.model.runner.registry.snapshot()
	var draft: Dictionary = screen.draft.duplicate(true)
	var target: int = screen.selected_target
	var observation: Dictionary = screen.model.view().duplicate(true)
	await _choose_note(note, 1)
	ctx.eq(note.text, "忠?", "loyalist guess visibly tentative")
	ctx.check(note.tooltip_text.contains("个人判断"), "guess distinguished from revealed role")
	ctx.eq(screen.model.identity_notes.get(seat), "loyalist", "chosen note stored by stable seat ID")
	ctx.eq(screen.draft, draft, "marking does not edit card draft")
	ctx.eq(screen.selected_target, target, "marking does not select underlying hero target")
	ctx.eq(Full.summaries(session), before, "no rule, event or input changes")
	ctx.eq(screen.model.runner.registry.snapshot(), controllers, "AI receives no note or strategy change")
	ctx.eq(screen.model.view(), observation, "observer projection contains no guessed identity")
	await _capture("identity%d_%dx%d_loyalist" % [seats, dimensions.x, dimensions.y])
	await _choose_note(note, 2)
	ctx.eq(note.text, "反?", "guess can change to rebel")
	await _choose_note(note, 3)
	ctx.eq(note.text, "内?", "guess can change to spy")
	await _choose_note(note, 0)
	ctx.eq(note.text, "标记", "clear returns to unmarked button")
	ctx.check(not screen.model.identity_notes.has(seat), "clearing removes note")
	ctx.eq(Full.summaries(session), before, "all note actions leave rules unchanged")
	await _click(card)
	ctx.eq(screen.selected_target, seat, "hero outside marker still selects card target")
	ctx.end_test()

func _choose_note(button: MenuButton, item: int) -> void:
	await _click(button)
	var popup := button.get_popup()
	ctx.check(popup.visible, "real mouse opens identity choices")
	if not popup.visible: return
	ctx.eq(popup.item_count, 4, "clear and three hidden role guesses")
	if item == 1: await _capture("identity_menu_%d_%dx%d" % [screen.obs.players.size(), root.size.x, root.size.y])
	popup.set_focused_item(item)
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = pressed
		root.push_input(key, false)
	await process_frame
	ctx.check(not popup.visible, "selecting choice closes menu")

func _note_hand(node: Node, card_id: int) -> Button:
	if node is Button and int(node.get_meta("card_id", -1)) == card_id: return node
	for child in node.get_children():
		var found := _note_hand(child, card_id)
		if found != null: return found
	return null

func _save_and_reveal(seats: int) -> void:
	ctx.begin_test("%d seats notes survive save/load and yield to real identity" % seats)
	var session := _start(seats, Fixture.C_SHA_RED)
	screen._refresh(true)
	var seat := _unknown_seat()
	ctx.check(screen.model.set_identity_note(seat, "rebel"), "set personal note")
	ctx.check(not screen.model.set_identity_note(1, "spy"), "cannot guess own known role")
	ctx.check(not screen.model.set_identity_note(seat, "lord"), "cannot label hidden player as public lord")
	ctx.check(not screen.model.set_identity_note(99, "spy"), "unknown seat rejected")
	var before := Full.summaries(session)
	ctx.check(screen.model.save().get("ok", false), "save includes notes")
	var data: Dictionary = Files.read_file(screen.model.slot).value
	ctx.eq(data.presentation.identity_notes.get(seat), "rebel", "note stored outside rule/controller snapshot")
	ctx.check(not data.session.has("identity_notes") and not data.controllers.has("identity_notes"), "note is only presentation metadata")
	screen.model.identity_notes.clear()
	screen._load_game()
	screen.set_process(false)
	session = screen.model.runner.session
	ctx.eq(screen.model.identity_notes.get(seat), "rebel", "saved personal guess restored")
	ctx.eq(Full.summaries(session), before, "save/load retains exact authoritative state")
	ctx.eq(_hero(seat).get_node("IdentityNote").text, "反?", "restored guess displayed")
	session.store.player(seat).identity_reveal = Enums.IdentityReveal.REVEALED
	screen._refresh(true)
	ctx.check(_hero(seat).get_node("Identity").visible, "actual revealed identity displayed")
	ctx.check(not _hero(seat).get_node("IdentityNote").visible, "guess hidden after reveal")
	ctx.eq(_hero(seat).get_node("Identity").text, screen.IDENTITIES.get(str(session.store.player(seat).identity_id)), "real identity takes precedence over guess")
	ctx.check(not screen.model.set_identity_note(seat, "spy"), "revealed identity cannot be overwritten")
	ctx.check(screen.model.start(20261018, seats), "new game starts")
	ctx.check(screen.model.identity_notes.is_empty(), "new game clears every note")
	# Legacy runner files have no presentation section.
	data.erase("presentation")
	ctx.check(Files.write_file(screen.model.slot, data).ok, "write legacy-compatible runner save")
	ctx.check(screen.model.load_saved().ok, "old saves still load")
	ctx.check(screen.model.identity_notes.is_empty(), "old saves start without guesses")
	ctx.end_test()
