extends "res://tools/headless/run_fairy_ui_tests.gd"
const Play = preload("res://src/rules/turns/play_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/WeaponInstall/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("fairy_equipment_actual_controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		ctx.check(_prepare_sampled_hero("fangfei_xianzi", 5, 20261014, true), "sample fairy as lord")
		screen._show_page("select")
		await process_frame
		await _tap(screen.hero_buttons.fangfei_xianzi)
		await _tap(screen.confirm_hero_button)
		await _install_controls()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("芳菲首轮装备安装回归", "鼠标点击实际手牌与确认按钮；武器安装、顶替、装备显示、存读档", "run_fairy_equipment_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _clear_animations() -> void:
	screen._reset_plays()
	if not screen.model.events.is_empty(): screen.play_cursor = int(screen.model.events[-1].seq)
	screen._clear_draft()

func _install_controls() -> void:
	ctx.begin_test("first-round installation and replacement %dx%d" % [root.size.x, root.size.y])
	var session: RefCounted = screen.model.runner.session
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 1, "remaining": session.state.alive_seat_id_list()}
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	_clear_animations()
	var ids := [Fixture.C_EQ_HANBING, Fixture.C_EQ_QINGGANG, Fixture.C_EQ_BAGUA, Fixture.C_EQ_CHITU, 10007]
	ctx.check(Fixture.give(session, 1, ids), "fixture cards in hand")
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "card"), "first-round aura blocks other characters")
	ctx.check(not session.kernel.fairy.protected(session.kernel, 1, 1, "card"), "first-round aura preserves own cards")
	for id in ids:
		_clear_animations()
		screen._refresh(true)
		await process_frame
		var button: Button
		for child in screen.hand_scroll.get_child(0).get_children():
			if child is Button and int(child.get_meta("card_id", -1)) == id: button = child; break
		ctx.check(button != null, "real hand control exists")
		if button == null: continue
		screen.hand_scroll.ensure_control_visible(button)
		await process_frame
		await _tap(button)
		ctx.eq(screen.draft.get("card_id", -1), id, "real hand click selects equipment")
		ctx.check(not screen.action_root.get_node("Confirm").disabled, "confirm enabled")
		await _tap(screen.action_root.get_node("Confirm"))
		var result: RefCounted = session.advance()
		ctx.check(result.status != &"ERROR", "installation settles")
		screen._refresh(true)
		var destination: StringName = session.store.player(1).treasure_zone_id if id == 10007 else session.store.player(1).equipment_zone_id
		ctx.eq(session.store.card(id).current_zone_id, destination, "card installed after real controls")
		var name: String = session.catalog.display_name(session.store.card(id).definition_id)
		ctx.check(screen.own_root.get_node("Seat1").tooltip_text.contains(name), "own equipment display contains " + name)
		if id == Fixture.C_EQ_HANBING:
			ctx.eq(Fixture.attack_range_of(session, 1), 2, "cold sword range effective")
			await _capture("hanbing_installed_%dx%d" % [root.size.x, root.size.y])
		if id == Fixture.C_EQ_QINGGANG:
			ctx.eq(session.store.card(Fixture.C_EQ_HANBING).current_zone_id, session.kernel.zone_discard_pile(), "replaced sword discarded")
			ctx.check(not screen.own_root.get_node("Seat1").tooltip_text.contains("寒冰剑"), "old weapon removed from equipment display")
	ctx.eq(session.store.card(10006).current_zone_id, session.store.player(1).treasure_zone_id, "slipper remains with new equipment")
	ctx.check(screen.model.save().get("ok", false), "save equipped first-round fairy")
	var before := Full.summaries(session)
	screen._load_game()
	ctx.eq(Full.summaries(screen.model.runner.session), before, "loaded equipment and protection identical")
	await _capture("equipment_loaded_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()
