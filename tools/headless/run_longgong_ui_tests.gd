extends "res://tools/headless/run_fairy_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Longgong/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("longgong_actual_controls")
	await _longgong_library()
	for seats in [5, 8]: await _longgong_selection(seats)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _shang_emblem()
		for suits in [[0, 1, 2], [0, 1, 0]]: await _sanqi_controls(suits)
		await _sanqi_treasure_display()
		await _round_header()
		await _longzu_controls()
	await _other_shang_emblem()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("龙公控件交互验证", "合成鼠标事件点击真实控件；1440x900、1100x800", "run_longgong_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _longgong_library() -> void:
	ctx.begin_test("separate chapter filters and seven skill details")
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	for chapter in ["gusha_pseudo_venerables", "gusha_fate_war"]:
		var index: int = library._chapter_ids.find(chapter)
		ctx.check(index > 0, "chapter exists independently")
		library.chapter_filter.select(index)
		library.chapter_filter.item_selected.emit(index)
		await process_frame
		ctx.eq(library.sections.get_child_count(), 2, "only filtered chapter and its grid")
		var tile: Button = library.sections.get_child(1).get_child(0)
		await _tap(tile)
		ctx.check(screen.modal_root.visible, "hero tile physical click")
		await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
		var body: Node = screen.modal_content.get_node("DetailScroll/Body")
		ctx.eq(body.get_child_count(), 14, "all seven skill names and descriptions")
		await _capture("longgong_skills_" + chapter)
		await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _longgong_selection(seats: int) -> void:
	ctx.begin_test("longgong select and save-load " + str(seats))
	ctx.check(_prepare_sampled_hero("longgong", seats, 20261013 + seats), "prepare")
	screen._show_page("select")
	await process_frame
	ctx.check(screen.hero_buttons.has("longgong"), "longgong in five candidates")
	ctx.eq(screen.hero_buttons.size(), 5, "exact five sampled candidates")
	await _tap(screen.hero_buttons.longgong)
	ctx.eq(screen.model.selected_hero, "longgong", "physical candidate click")
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "enters table")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_id, &"longgong", "correct rule hero")
	ctx.eq(session.store.player(1).faction_id, &"tianting", "faction preserved")
	ctx.check(screen.model.save().get("ok", false), "save game")
	var before := Full.summaries(session)
	ctx.check(screen.model.load_saved().get("ok", false), "load game")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "same game after load")
	await _capture("longgong_opening_%d" % seats)
	ctx.end_test()

func _option_button(value: String) -> Button:
	for button in screen.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text.trim_prefix("✓ ") == value: return button
	return null

func _click_option(value: String) -> void:
	var button := _option_button(value)
	ctx.check(button != null, "option exists " + value)
	if button == null: return
	# Real pointer input requires the option to be in its scroll viewport.
	var ancestor: Node = button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer: ancestor.ensure_control_visible(button)
		ancestor = ancestor.get_parent()
	await _tap(button)
	await _tap(screen.action_root.get_node("Confirm"))

func _isolate() -> RefCounted:
	var session: RefCounted = screen.model.runner.session
	session.state.pending_request = null
	session.state.frames.clear()
	session.state.story_runtime = {"round": 2, "remaining": session.state.alive_seat_id_list()}
	screen._reset_plays()
	# These are separate scenes; do not replay prior fixtures' animation history.
	if not screen.model.events.is_empty(): screen.play_cursor = int(screen.model.events[-1].seq)
	screen._clear_draft()
	return session

func _sanqi_controls(suits: Array) -> void:
	ctx.begin_test("sanqi actual choices and retained public judgments %dx%d %s" % [root.size.x, root.size.y, suits])
	var session := _isolate()
	var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
	var chosen: Array = []
	for suit in suits:
		for id in deck.card_ids:
			if session.store.card(id).suit == suit and not chosen.has(id): chosen.append(id); break
	deck.card_ids.assign(chosen + Array(deck.card_ids).filter(func(id: int): return not chosen.has(id)))
	session.kernel.longgong.push(session.kernel, "sanqi", 1)
	session.advance()
	screen._refresh(true)
	await _click_option("发动三气归来")
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "longgong_sanqi_result", "physical activate reaches result")
	ctx.check(screen.longgong_judgment_panel.visible, "public result panel")
	ctx.eq(screen.longgong_judgment_panel.get_node("Cards").get_child_count(), 3, "all three judgments retained")
	ctx.eq(Observe.build(session.kernel, 2).longgong_judgments.size(), 3, "judgment results public")
	var count := 2 if suits[2] == 0 else 3
	ctx.check(screen.longgong_judgment_panel.get_node("Result").text.begins_with("两种花色" if count == 2 else "三种花色"), "summary matches displayed suits")
	# Recreate a previous single judgment still waiting in the animation queue.
	screen._judgment_result = {"reason": "longgong_sanqi", "face": {"suit": 1, "rank": 1}}
	screen._judgment_hold = 2
	screen.play_queue.append({"judgment": screen._judgment_result.duplicate(true)})
	screen._refresh(true)
	ctx.check(not screen.judgment_root.visible, "aggregate does not share screen with stale single judgment")
	ctx.check(screen.play_queue.is_empty(), "stale sanqi animation drained")
	ctx.check(not screen.longgong_judgment_panel.get_node("ConfirmSanqi").disabled, "aggregate confirm not held by stale animation")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.longgong_judgment_panel.get_global_rect()), "panel within viewport")
	var paused := Full.summaries(session)
	for _i in range(3): session.advance()
	ctx.eq(Full.summaries(session), paused, "result waits for explicit confirm")
	ctx.check(screen.model.save().get("ok", false), "save result")
	ctx.check(screen.model.load_saved().get("ok", false), "load result")
	session = screen.model.runner.session
	screen._refresh(true)
	await _capture("sanqi_result_%d_suits_%dx%d" % [count, root.size.x, root.size.y])
	var hp_before: int = session.store.player(1).health
	var hand_before: int = session.kernel.hand_count(1)
	await _tap(screen.longgong_judgment_panel.get_node("ConfirmSanqi"))
	if count == 2:
		for _i in range(10):
			if session.state.frames.is_empty(): break
			session.kernel.step_once()
		screen._refresh(true)
		ctx.eq(session.kernel.hand_count(1), hand_before + 2, "two suits draw two cards through real confirm")
		ctx.eq(session.store.player(1).health, mini(session.store.player(1).max_health, hp_before + 1), "two suits heal")
		ctx.check(session.state.pending_request == null, "two suits never request another hand target")
		ctx.end_test()
		return
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.kind_token(), "CHOOSE_TARGETS", "targets requested")
	ctx.check(not session.state.pending_request.target_candidates.has(1), "cannot select self")
	for seat in [2, 3, 4]:
		await _tap(screen.table_root.get_node("Seat%d" % seat))
		ctx.eq(screen.draft.targets.size(), seat - 1, "physical target toggled")
		ctx.eq(screen.action_root.get_node("Confirm").disabled, seat != 4, "confirm requires three targets")
	await _capture("sanqi_targets_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	await _click_option("黑桃")
	session.advance()
	screen._refresh(true)
	ctx.check(session.kernel.stack.top().target_cursor >= 1, "physical suit choice resolved")
	ctx.end_test()

func _sanqi_treasure_display() -> void:
	ctx.begin_test("treasure chosen suit is visible without rank %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
	var chosen: Array = []
	for suit in [0, 1]:
		for id in deck.card_ids:
			if session.store.card(id).suit == suit: chosen.append(id); break
	var treasure: RefCounted = session.store.card(10006)
	ctx.check(session.zones.move_cards(session.kernel.make_move_request(treasure.current_zone_id, session.kernel.zone_main_deck(), [10006], &"fixture_recycled_treasure")).ok, "recycled white jade clogs")
	chosen.append(10006)
	deck.card_ids.assign(chosen + Array(deck.card_ids).filter(func(id: int): return not chosen.has(id)))
	session.kernel.longgong.push(session.kernel, "sanqi", 1)
	session.advance()
	screen._refresh(true)
	await _click_option("发动三气归来")
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "treasure_judgment_choice", "choose treasure suit")
	await _click_option(screen._option_text("club"))
	screen._refresh(true)
	ctx.eq(screen.judgment_panel.get_node("JudgmentCard/SuitRank").text, "♣ 无点数", "chosen suit displayed despite absent rank")
	ctx.check(not screen.judgment_panel.get_node("Prompt").text.contains("请选择"), "chosen treasure no longer asks for its suit")
	await _capture("sanqi_treasure_chosen_%dx%d" % [root.size.x, root.size.y])
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.suit_count, 3, "three final suits")
	ctx.check(screen.longgong_judgment_panel.get_node("Cards").get_child(2).text.contains("♣（本次判定）"), "treasure final suit in aggregate")
	ctx.check(screen.longgong_judgment_panel.get_node("Result").text.begins_with("三种花色"), "three-suit effect shown")
	await _capture("sanqi_treasure_result_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.longgong_judgment_panel.get_node("ConfirmSanqi"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "longgong_sanqi_targets", "three-suit treasure selects others")
	ctx.end_test()

func _round_header() -> void:
	ctx.begin_test("header shows match round instead of turn total %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	session.state.turn.turn_number = 27
	session.state.story_runtime.round = 4
	screen._refresh(true)
	ctx.check(screen.phase_note.text.begins_with("第 4 轮"), "round displayed from match state")
	ctx.check(not screen.phase_note.text.contains("27"), "turn total not in header")
	await _capture("match_round_header_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _shang_emblem() -> void:
	ctx.begin_test("public shang badge on emblem and save restore %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	session.store.player(1).hero_runtime.shang_count = 0
	screen._refresh(true)
	var badge: Label = screen.own_root.get_node("Seat1/ShangMark")
	ctx.eq(badge.text, "殇 0", "zero mark visible on hero emblem")
	var before: Array = session.zones.cards_in(session.kernel.zone_main_deck()).duplicate()
	session.kernel.longgong.add_shang(session.kernel, 1, 4)
	screen._refresh(true)
	badge = screen.own_root.get_node("Seat1/ShangMark")
	ctx.eq(badge.text, "殇 4", "four marks update actual emblem")
	ctx.eq(session.zones.cards_in(session.kernel.zone_main_deck()), before, "badge gain does not remove cards")
	ctx.check(screen.own_root.get_node("Seat1/HeroArt").portrait_rect.encloses(badge.get_rect()), "badge lies in emblem portrait")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(badge.get_global_rect()), "badge inside viewport")
	ctx.check(screen.model.save().get("ok", false), "save marks")
	ctx.check(screen.model.load_saved().get("ok", false), "restore marks")
	session = screen.model.runner.session
	screen._refresh(true)
	ctx.eq(screen.own_root.get_node("Seat1/ShangMark").text, "殇 4", "emblem survives reload")
	ctx.eq(Observe.build(session.kernel, 2).players[0].hero_runtime.shang_count, 4, "other roles observe public mark")
	await _capture("shang_emblem_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _longzu_controls() -> void:
	ctx.begin_test("longzu actual skill action and confirmation %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	session.state.turn.turn_seat_id = 1
	session.state.turn.phase = Enums.Phase.PLAY
	session.store.player(1).hero_runtime.longzu_used = false
	var play: RefCounted = load("res://src/rules/turns/play_frame.gd").new()
	play.local["seat_id"] = 1
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	await process_frame
	var button: Button
	for child in screen.own_root.get_node("SkillStrip").get_children():
		if child is Button and child.text.contains("龙人寂灭"): button = child
	ctx.check(button != null, "legal skill button")
	if button != null: await _tap(button)
	ctx.eq(screen.draft.get("action_kind", ""), "longzu", "physical skill action selected")
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "longgong_longzu", "limited activation confirmation")
	await _capture("longzu_confirm_%dx%d" % [root.size.x, root.size.y])
	await _click_option("发动龙人寂灭")
	session.advance()
	screen._refresh(true)
	ctx.check(session.store.player(1).hero_runtime.longzu_used, "limited usage committed")
	ctx.check(not screen.own_root.get_node("SkillStrip").get_children().any(func(child: Node): return child is Button and child.text.contains("龙人寂灭")), "used action disappears")
	ctx.end_test()

func _other_shang_emblem() -> void:
	ctx.begin_test("other role's marks stay on crowded emblem")
	ctx.check(screen.model.start(20261014, 5, "normal", [{"seat_id": 2, "hero_id": "longgong"}]), "start with other role longgong")
	var session := _isolate()
	session.kernel.longgong.add_shang(session.kernel, 2, 12)
	var fixture: RefCounted = load("res://tests/fixtures/f3_fixture.gd").new()
	for definition in ["qinggangjian", "baguazhen", "dilu", "chitu", "lebusishu", "shandian"]:
		var id := -1
		for card_id in session.zones.cards_in(session.kernel.zone_main_deck()):
			if String(session.store.card(card_id).definition_id) == definition: id = int(card_id); break
		ctx.check(id >= 0, "public card fixture " + definition)
		if id < 0: continue
		ctx.check((fixture.place_judgment(session, 2, id) if definition in ["lebusishu", "shandian"] else fixture.place_equipment(session, 2, id)).ok, "crowded public rows")
	screen._refresh(true)
	await process_frame
	var card: Control = screen.table_root.get_node("Seat2")
	var badge: Label = card.get_node("ShangMark")
	ctx.eq(badge.text, "殇 12", "other player's mark visible")
	ctx.check(card.get_node("HeroArt").portrait_rect.encloses(badge.get_rect()), "crowded emblem retains badge")
	ctx.check(not card.get_node("HeroEmblem").get_rect().intersects(badge.get_rect()), "glyph and mark do not overlap")
	await _capture("shang_other_crowded")
	ctx.end_test()
