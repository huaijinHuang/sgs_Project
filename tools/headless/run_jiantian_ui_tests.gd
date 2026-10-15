extends "res://tools/headless/run_longgong_ui_tests.gd"
const Use = preload("res://src/rules/settlement/card_use_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Jiantian/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("jiantian_actual_controls")
	await _tower_library()
	for seats in [5, 8]: await _tower_selection(seats)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _tower_peek()
		await _tower_hand()
		await _tower_mingbai()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("监天塔主控件交互验证", "合成鼠标事件点击真实控件；1440x900、1100x800；私密观看和命败", "run_jiantian_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _tower_library() -> void:
	ctx.begin_test("rank eight chapter and all three skill descriptions")
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	var index: int = library._chapter_ids.find("gusha_rank_eight")
	ctx.check(index > 0, "new chapter filter")
	library.chapter_filter.select(index)
	library.chapter_filter.item_selected.emit(index)
	await process_frame
	await _tap(library.sections.get_child(1).get_child(0))
	ctx.check(screen.modal_root.visible, "hero details physical click")
	await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
	ctx.eq(screen.modal_content.get_node("DetailScroll/Body").get_child_count(), 6, "all three names and descriptions")
	await _capture("jiantian_skills")
	await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _tap(control: Control) -> void:
	if capture: await RenderingServer.frame_post_draw
	await super._tap(control)

func _tower_selection(seats: int) -> void:
	ctx.begin_test("select hero and save-load " + str(seats))
	ctx.check(_prepare_sampled_hero("jiantian_tazhu", seats, 20261013 + seats), "prepare")
	screen._show_page("select")
	await process_frame
	ctx.check(screen.hero_buttons.has("jiantian_tazhu"), "available among five candidates")
	await _tap(screen.hero_buttons.jiantian_tazhu)
	ctx.eq(screen.model.selected_hero, "jiantian_tazhu", "physical hero choice")
	var pressed := {"count": 0}
	screen.confirm_hero_button.pressed.connect(func(): pressed.count += 1)
	await _tap(screen.confirm_hero_button)
	ctx.eq(pressed.count, 1, "confirm received one physical click")
	ctx.eq(screen.page, "table", "table")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_id, &"jiantian_tazhu", "correct rule hero")
	ctx.eq(session.store.card(10007).current_zone_id, session.store.player(1).treasure_zone_id, "tower placed")
	ctx.eq(session.store.card(10007).durability, 5, "initial5")
	ctx.check(screen.model.save().get("ok", false), "save")
	var before := Full.summaries(session)
	ctx.check(screen.model.load_saved().get("ok", false), "load")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "same state")
	screen._refresh(true)
	await _capture("jiantian_opening_%d" % seats)
	ctx.end_test()

func _tower_peek() -> void:
	ctx.begin_test("deck peek real controls and save while viewing %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	# Each viewport starts with a fresh tower resource; the prior case intentionally exhausted it.
	session.store.card(10007).durability = 5
	if session.store.card(10007).current_zone_id != session.store.player(1).treasure_zone_id:
		ctx.check(session.zones.move_cards(session.kernel.make_move_request(session.store.card(10007).current_zone_id, session.store.player(1).treasure_zone_id, [10007], &"ui_fixture_reset")).ok, "reset tower fixture")
	session.store.player(1).max_health = 5 if session.store.player(1).is_lord else 4
	session.store.player(1).health = session.store.player(1).max_health
	session.kernel.jiantian.boundary(session.kernel, 2, "before_turn")
	session.advance()
	screen._refresh(true)
	await _click_option("观看")
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "jiantian_view", "actual option opens view")
	ctx.check(screen.fairy_choice_panel.visible, "private panel visible")
	var row: Node = screen.fairy_choice_panel.get_node("PrivateScroll/PrivateCards")
	ctx.eq(row.get_child_count(), 5, "all five cards")
	ctx.check(screen.fairy_choice_panel.get_node("Title").text.begins_with("监天"), "own title")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.fairy_choice_panel.get_global_rect()), "panel fits")
	ctx.check(not Observe.build(session.kernel, 2).pending_request.get("context", {}).has("private_faces"), "other seat cannot view")
	var paused := Full.summaries(session)
	for _i in range(3): session.advance()
	ctx.eq(Full.summaries(session), paused, "waits for explicit confirmation")
	ctx.check(screen.model.save().get("ok", false), "save peek")
	ctx.check(screen.model.load_saved().get("ok", false), "load peek")
	session = screen.model.runner.session
	screen._refresh(true)
	await _capture("jiantian_top5_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.fairy_choice_panel.get_node("ConfirmJiantian"))
	for _i in range(6):
		if session.state.frames.is_empty(): break
		session.kernel.step_once()
	screen._refresh(true)
	ctx.check(session.state.pending_request == null, "physical confirm closes peek")
	ctx.end_test()

func _tower_hand() -> void:
	ctx.begin_test("entire hand horizontal scroll, suitless card and empty hand %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	var deck: Array = session.zones.cards_in(session.kernel.zone_main_deck())
	for id in deck.slice(0, 10): ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 2, [id], &"ui_fixture"), "give hand")
	if session.store.card(10001).current_zone_id != session.store.player(2).hand_zone_id:
		ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 2, [10001], &"ui_fixture"), "suitless hand card")
	session.kernel.jiantian.boundary(session.kernel, 2, "after_turn")
	session.advance()
	screen._refresh(true)
	await _click_option("观看")
	session.advance()
	screen._refresh(true)
	await process_frame
	var scroll: ScrollContainer = screen.fairy_choice_panel.get_node("PrivateScroll")
	var row: Node = scroll.get_node("PrivateCards")
	ctx.eq(row.get_child_count(), session.kernel.hand_count(2), "all actual hand cards")
	ctx.check(scroll.get_h_scroll_bar().max_value > scroll.get_h_scroll_bar().page, "overflow scrollable")
	await _capture("jiantian_hand_%dx%d" % [root.size.x, root.size.y])
	scroll.scroll_horizontal = int(scroll.get_h_scroll_bar().max_value)
	await process_frame
	ctx.check(scroll.get_global_rect().encloses(row.get_child(-1).get_global_rect()), "last card fully reachable")
	await _capture("jiantian_hand_end_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.fairy_choice_panel.get_node("ConfirmJiantian"))
	for _i in range(6):
		if session.state.frames.is_empty(): break
		session.kernel.step_once()
	ctx.check(session.state.pending_request == null, "hand view closed")
	ctx.check(session.kernel.send_to_discard(session.zones.cards_in(session.store.player(3).hand_zone_id), &"ui_fixture_empty_hand").ok, "empty hand fixture")
	session.kernel.jiantian.boundary(session.kernel, 3, "after_turn")
	session.advance()
	screen._reset_plays()
	screen._refresh(true)
	await _click_option("观看")
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(screen.fairy_choice_panel.get_node("PrivateScroll/PrivateCards").get_child_count(), 0, "empty view shows no invented cards")
	ctx.check(screen.fairy_choice_panel.get_node("Result").text.begins_with("没有手牌"), "empty hand explained")
	await _capture("jiantian_empty_hand_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.fairy_choice_panel.get_node("ConfirmJiantian"))
	for _i in range(6):
		if session.state.frames.is_empty(): break
		session.kernel.step_once()
	ctx.check(session.state.pending_request == null, "empty hand confirm closes")
	ctx.end_test()

func _tower_mingbai() -> void:
	ctx.begin_test("Mingbai physical option spends last charge and displays exhaustion %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	session.store.card(10007).durability = 1
	session.state.turn.begin_turn(2, 3)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var slash := -1
	for id in session.zones.cards_in(session.kernel.zone_main_deck()):
		if session.store.card(id).definition_id == &"sha": slash = int(id); break
	ctx.check(slash > 0, "fixture slash")
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 2, [slash], &"ui_fixture"), "give slash")
	var frame := Use.new()
	frame.source_seat_id = 2
	frame.target_seat_ids = [1]
	frame.local = {"card_id": slash}
	session.kernel.push_frame(frame)
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "jiantian_mingbai", "actual rule offer")
	await _capture("jiantian_mingbai_%dx%d" % [root.size.x, root.size.y])
	var before: int = session.store.player(1).max_health
	await _click_option("发动命败")
	# Step only to the next real response; all force-hit defense requests should be absent.
	for _i in range(100):
		if session.state.frames.is_empty() or session.state.pending_request != null: break
		var result: RefCounted = session.kernel.step_once()
		ctx.check(result.status != &"ERROR", "settle physical skill")
	ctx.eq(session.store.card(10007).durability, 0, "last charge consumed")
	ctx.eq(session.store.card(10007).current_zone_id, session.kernel.zone_discard_pile(), "forced discard")
	ctx.eq(session.store.player(1).max_health, before - 1, "Siming cost")
	ctx.check(session.state.pending_request == null, "no defensive response request")
	screen._refresh(true)
	await _capture("jiantian_exhausted_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()
