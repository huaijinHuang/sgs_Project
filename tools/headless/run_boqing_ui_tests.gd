extends "res://tools/headless/run_longgong_ui_tests.gd"
const Use = preload("res://src/rules/settlement/card_use_frame.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Boqing/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("boqing_actual_controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _bo_library()
		for seats in [5, 8]: await _bo_selection(seats)
		await _bo_controls()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("薄青控件交互验证", "合成鼠标事件点击真实控件；五/八人；1440x900、1100x800", "run_boqing_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _tap(control: Control) -> void:
	if capture: await RenderingServer.frame_post_draw
	await super._tap(control)

func _bo_library() -> void:
	ctx.begin_test("four chapter filters, Boqing details " + str(root.size))
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	library.search.text = "薄青"
	library.search.text_changed.emit("薄青")
	for chapter in ["gusha_rank_eight", "gusha_shadow_sect", "gusha_pseudo_venerables", "gusha_rainbow_squad"]:
		var index: int = library._chapter_ids.find(chapter)
		ctx.check(index > 0, "chapter filter " + chapter)
		library.chapter_filter.select(index)
		library.chapter_filter.item_selected.emit(index)
		await process_frame
		ctx.eq(library.sections.get_child_count(), 2, "only matching chapter")
		var grid: Control = library.sections.get_child(1)
		ctx.eq(grid.get_child_count(), 1, "unique Boqing entry")
		await _tap(grid.get_child(0))
		ctx.check(screen.modal_root.visible, "actual detail click")
		await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
		ctx.eq(screen.modal_content.get_node("DetailScroll/Body").get_child_count(), 10, "all five skills")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.dialog_box.get_global_rect()), "dialog fits")
		if chapter == "gusha_rainbow_squad": await _capture("boqing_skills_%dx%d" % [root.size.x, root.size.y])
		await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _bo_selection(seats: int) -> void:
	ctx.begin_test("random five candidates; actual Boqing selection and save/load " + str(seats) + str(root.size))
	ctx.check(_prepare_sampled_hero("boqing", seats, 20261014 + seats), "prepare")
	screen.setup_seats = seats
	screen._show_page("select")
	await process_frame
	await process_frame
	ctx.eq(screen.hero_buttons.size(), 5, "exactly five candidate controls")
	for id in screen.hero_buttons:
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.hero_buttons[id].get_global_rect()), "candidate in viewport " + id)
	await _capture("boqing_selection_%d_%dx%d" % [seats, root.size.x, root.size.y])
	await _tap(screen.hero_buttons.boqing)
	ctx.eq(screen.model.selected_hero, "boqing", "pointer selects Boqing")
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "table entered")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_id, &"boqing", "actual hero")
	ctx.eq(session.store.player(1).max_health, 5 if session.store.player(1).is_lord else 4, "4/4 base plus normal lord bonus")
	ctx.check(screen.model.save().get("ok", false), "save")
	var before := Full.summaries(session)
	ctx.check(screen.model.load_saved().get("ok", false), "load")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "identical restored game")
	screen._refresh(true)
	await _capture("boqing_opening_%d_%dx%d" % [seats, root.size.x, root.size.y])
	ctx.end_test()

func _give_bo(session: RefCounted, definition: StringName) -> int:
	for id in session.zones.cards_in(session.kernel.zone_main_deck()):
		if session.store.card(id).definition_id == definition:
			ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 1, [id], &"boqing_ui_fixture"), "give")
			return int(id)
	ctx.check(false, "missing fixture " + str(definition))
	return -1

func _click_hand_bo(id: int) -> void:
	var button: Button
	for child in screen.hand_scroll.get_child(0).get_children():
		if child is Button and int(child.get_meta("card_id", -1)) == id: button = child; break
	ctx.check(button != null, "real hand button")
	if button == null: return
	screen.hand_scroll.ensure_control_visible(button)
	await _tap(button)

func _bo_controls() -> void:
	ctx.begin_test("Jiandun real two-card selection, cancel and save; Quanjian draw option " + str(root.size))
	var session := _isolate()
	session.state.turn.begin_turn(1, 50)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	# Clear opening cards so the test controls exactly the two costs.
	var hand: Array = session.zones.cards_in(Zones.hand(1))
	if not hand.is_empty(): session.kernel.send_to_discard(hand, &"fixture_clear", {"seat_id": 1})
	var first := _give_bo(session, &"huosha")
	var second := _give_bo(session, &"leisha")
	var before: int = session.store.player(1).health
	session.kernel.start_damage(2, 1, 2, Cards.DamageAttribute.NORMAL, &"fixture")
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "boqing_jiandun", "Jiandun prompt")
	ctx.check(screen._request_hint(screen.obs.pending_request).contains("2点伤害"), "actual projected damage shown")
	ctx.check(screen.action_root.get_node("Confirm").disabled, "requires two")
	await _click_hand_bo(first)
	ctx.check(screen.action_root.get_node("Confirm").disabled, "one insufficient")
	await _click_hand_bo(second)
	await process_frame
	await process_frame
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "two ready")
	await _capture("boqing_jiandun_%dx%d" % [root.size.x, root.size.y])
	ctx.check(screen.model.save().get("ok", false), "save during Jiandun")
	ctx.check(screen.model.load_saved().get("ok", false), "load during Jiandun")
	session = screen.model.runner.session
	screen._clear_draft()
	screen._refresh(true)
	await _click_hand_bo(first)
	await _click_hand_bo(second)
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	ctx.eq(session.store.player(1).health, before, "real confirm prevented damage")
	ctx.eq(session.store.card(first).current_zone_id, Zones.DISCARD_PILE, "first cost discarded")
	ctx.eq(session.store.card(second).current_zone_id, Zones.DISCARD_PILE, "second cost discarded")
	_isolate()
	_give_bo(session, &"sha")
	_give_bo(session, &"leisha")
	session.kernel.start_damage(2, 1, 1, Cards.DamageAttribute.NORMAL, &"fixture")
	session.advance()
	screen._refresh(true)
	await process_frame
	var pass_button: Button = screen.action_root.get_node("Pass")
	await _tap(pass_button)
	session.advance()
	ctx.eq(session.store.player(1).health, before - 1, "real pass accepts damage")
	_isolate()
	session.state.turn.begin_turn(1, 51)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var id := _give_bo(session, &"sha")
	var frame := Use.new()
	frame.source_seat_id = 1
	frame.target_seat_ids = [2]
	frame.local = {"card_id": id}
	session.kernel.push_frame(frame)
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "boqing_draw_offer", "optional draw prompt")
	var hand_before: int = session.kernel.hand_count(1)
	await _capture("boqing_quanjian_%dx%d" % [root.size.x, root.size.y])
	await _click_option("摸一张牌")
	# Stop when the next frame is reached; no opponent automation needed.
	for _i in range(5):
		if session.kernel.hand_count(1) > hand_before: break
		session.kernel.step_once()
	ctx.eq(session.kernel.hand_count(1), hand_before + 1, "real option draws one")
	ctx.check(screen._request_hint({"context": {"reason": "slash_target_response", "required_responses": 2, "completed_responses": 1}}).contains("第2／2张"), "second response prompt")
	ctx.end_test()
