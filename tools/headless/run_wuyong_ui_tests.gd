extends "res://tools/headless/run_qinbaisheng_ui_tests.gd"
const Session = preload("res://src/rules/state/game_session.gd")
const Slash = preload("res://src/rules/settlement/slash_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Wuyong/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("wuyong_actual_controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _library_wu()
		await _selection_wu()
		await _wind_controls()
		await _yinren_controls()
		await _ren_controls()
		await _forced_controls()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("武庸真实控件验证", "合成鼠标事件点击Godot控件；1440x900、1100x800", "run_wuyong_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _library_wu() -> void:
	ctx.begin_test("Wu library chapters and six skills " + str(root.size))
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	for chapter in ["gusha_rank_eight", "gusha_fate_war", "gusha_southern_border"]:
		var index: int = library._chapter_ids.find(chapter)
		ctx.check(index > 0, "chapter " + chapter)
		library.chapter_filter.select(index)
		library.chapter_filter.item_selected.emit(index)
		await process_frame
		var tile: Button = library.sections.find_child("wuyong", true, false)
		ctx.check(tile != null, "Wu tile")
		if tile == null: continue
		library.scroll.ensure_control_visible(tile)
		await _tap(tile)
		ctx.check(screen.modal_root.visible, "actual tile click opens details")
		await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
		ctx.eq(screen.modal_content.get_node("DetailScroll/Body").get_child_count(), 12, "six complete skill names and descriptions")
		await _capture("wuyong_skills_%s_%dx%d" % [chapter, root.size.x, root.size.y])
		await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _selection_wu() -> void:
	ctx.begin_test("select Wu and persist original runtime " + str(root.size))
	ctx.check(_prepare_sampled_hero("wuyong", 5, 20261014, true), "sample Wu with lord identity")
	screen._show_page("select")
	await process_frame
	ctx.check(screen.hero_buttons.has("wuyong"), "Wu in choice")
	await _tap(screen.hero_buttons.wuyong)
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "table reached")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_id, &"wuyong", "formal hero active")
	ctx.check(session.store.player(1).is_lord, "lord fixture")
	ctx.eq(session.store.player(1).max_health, 5, "normal lord bonus")
	ctx.check(screen.model.save().ok, "save")
	ctx.check(screen.model.load_saved().ok, "load")
	ctx.eq(screen.model.runner.session.store.player(1).hero_runtime.faction_ids, ["wujia", "nanmeng"], "dual faction restored")
	ctx.end_test()

func _ren_fixture(session: RefCounted, count: int) -> Array:
	var ids: Array = session.zones.cards_in(session.kernel.zone_main_deck()).slice(0, count)
	ctx.check(session.zones.move_cards(session.kernel.make_masked_move_request(session.kernel.zone_main_deck(), session.kernel.wuyong.ren_zone(1), ids, &"ui_ren_fixture")).ok, "Ren fixture")
	return ids

func _wind_controls() -> void:
	ctx.begin_test("Wind real skill button, forced discard, save/load and private count " + str(root.size))
	var session := _isolate()
	ctx.check(session.kernel.send_to_discard(session.zones.cards_in(session.store.player(1).hand_zone_id), &"ui_empty_hand").ok, "empty hand activation fixture")
	session.store.player(1).max_health = 4
	session.store.player(1).health = 4
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	_ren_fixture(session, 3)
	session.store.player(1).hero_runtime.qibing_awakened = true
	session.store.player(1).hero_runtime.skills.append_array(["songyoufeng", "wuxianfeng"])
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	await process_frame
	var button: Button
	for child in screen.own_root.get_node("SkillStrip").get_children():
		if child is Button and child.text.contains("无限风"): button = child
	ctx.check(button != null, "real Wind button available")
	if button == null: ctx.end_test(); return
	await _tap(button)
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.kernel.hand_count(1), 4, "real activation fills to four max HP")
	ctx.eq(session.store.player(1).hero_runtime.wuxianfeng_remaining, 10, "ten own turns")
	session.zones.draw_cards(1, 3, &"ui_surplus_fixture")
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "wuyong_wuxianfeng_discard", "interrupt play request for immediate discard")
	ctx.eq(screen.obs.pending_request.context.hand_limit, 4, "discard hint receives the dynamic hand limit")
	ctx.check(screen.action_root.get_node("Pass").disabled, "no cancel/pass")
	ctx.check(screen.action_root.get_node("Confirm").disabled, "cannot confirm empty")
	ctx.check(screen.model.save().ok, "save mandatory Wind discard")
	screen._load_game()
	session = screen.model.runner.session
	var chosen: Array = session.state.pending_request.card_candidates.slice(0, 3)
	for id in chosen: await _click_hand_qin(id)
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "three real cards selected")
	await _capture("wuyong_wind_discard_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	ctx.eq(session.kernel.hand_count(1), 4, "actual discard returns to max HP")
	ctx.eq(session.state.pending_request.kind_token(), "CHOOSE_ACTION", "suspended play request refreshed")
	screen._refresh(true)
	await _capture("wuyong_wind_active_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _yinren_controls() -> void:
	ctx.begin_test("Yinren hand card controls only select Slashes " + str(root.size))
	var session := _isolate()
	session.store.player(1).hero_runtime.wuxianfeng_remaining = 0
	var slash := _give_qin(session, &"sha")
	var dodge := _give_qin(session, &"shan")
	session.kernel.wuyong.push(session.kernel, "turn_end", 1)
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(screen.obs.pending_request.context.reason, "wuyong_yinren_cards", "Yinren shows hand choice")
	ctx.check(not screen.obs.pending_request.card_candidates.has(dodge), "Dodge stays outside the candidates")
	await _click_hand_qin(slash)
	ctx.eq(screen.draft.get("card_ids", []), [slash], "clicked Slash selected")
	await _tap(screen.action_root.get_node("Confirm"))
	for _i in range(4):
		if session.state.frames.is_empty(): break
		session.kernel.step_once()
	ctx.check(session.zones.cards_in(session.kernel.wuyong.ren_zone(1)).has(slash), "selected Slash is stored")
	ctx.check(session.zones.cards_in(session.store.player(1).hand_zone_id).has(dodge), "Dodge kept in hand")
	ctx.end_test()

func _ren_controls() -> void:
	ctx.begin_test("Songyoufeng actual target and exact private Xiao card controls " + str(root.size))
	var session := _isolate()
	session.store.player(1).hero_runtime.wuxianfeng_remaining = 0
	var ren := _ren_fixture(session, 6)
	session.state.turn.turn_seat_id = 1
	for player in session.state.players.values():
		if player.seat_id != 1: player.health = 2
	session.kernel.wuyong.push(session.kernel, "songyoufeng", 1)
	session.advance()
	screen._refresh(true)
	await process_frame
	var target: int = session.state.pending_request.target_candidates[0]
	await _tap(screen.table_root.get_node("Seat%d" % target))
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.check(screen.fairy_choice_panel.visible, "private Xiao panel visible")
	ctx.check(screen.fairy_choice_panel.get_node("Title").text.contains("送友风"), "correct panel title")
	ctx.eq(screen.obs.pending_request.min_count, 4, "four Xiao required")
	for id in ren.slice(0, 4):
		var scroll: ScrollContainer = screen.fairy_choice_panel.get_node("PrivateScroll")
		var button: Button = scroll.get_node("PrivateCards/PrivateCard%d" % id)
		scroll.ensure_control_visible(button)
		await _tap(button)
		if screen.draft.get("card_ids", []).size() < 4:
			ctx.check(screen.action_root.get_node("Confirm").disabled, "cannot submit partial payment")
	ctx.eq(screen.draft.get("card_ids", []).size(), 4, "exactly four Xiao clicked")
	await _capture("wuyong_songyoufeng_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	# The isolated root skill completes without starting an unrelated new turn.
	for _i in range(4):
		if session.state.frames.is_empty(): break
		session.kernel.step_once()
	ctx.eq(session.zones.cards_in(session.kernel.wuyong.wind_zone(target)).size(), 4, "four selected Xiao moved")
	ctx.end_test()

func _forced_controls() -> void:
	ctx.begin_test("human forced responder has no cancel control " + str(root.size))
	var session := Session.new()
	ctx.check(session.create_default_test_f2_session(20261014, 5, &"classic_identity_5", {"identity_of_seat": {1: "loyalist", 2: "lord", 3: "rebel", 4: "rebel", 5: "spy"}, "deal_starting_hands": false, "original_heroes": [{"seat_id": 2, "hero_id": "wuyong"}]}), "ally human fixture")
	screen.model.runner.session.close()
	screen.model.runner.session = session
	screen.model._cursor = 0
	screen.model.events.clear()
	session.state.frames.clear()
	session.state.turn.begin_turn(3, 1)
	var help := _give_qin(session, &"shan")
	var slash := Slash.new()
	slash.source_seat_id = 3
	slash.target_seat_ids = [2]
	slash.local = {"definition_id": "sha"}
	session.kernel.push_frame(slash)
	session.advance()
	var view := Observe.build(session.kernel, 2)
	ctx.check(session.submit_decision(2, Codec.encode(view.pending_request, {"option": "发动铁腕"})).accepted, "Wu activation fixture")
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.seat_id, 1, "human must supply")
	ctx.eq(session.state.pending_request.context.reason, "wuyong_tiewan_forced", "mandatory prompt")
	ctx.check(screen.action_root.get_node("Pass").disabled, "pass disabled")
	ctx.check(not screen.action_root.get_node("Pass").visible, "refusal control absent")
	ctx.check(not screen.action_root.get_node("Cancel").visible, "cancel control absent")
	ctx.check(screen._request_hint(screen.obs.pending_request).contains("不能拒绝"), "forced rule visible")
	await _click_hand_qin(help)
	await _capture("wuyong_tiewan_forced_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	for _i in range(15):
		if session.state.frames.is_empty(): break
		session.kernel.step_once()
	ctx.eq(session.store.card(help).current_zone_id, session.kernel.zone_discard_pile(), "real selected helper card consumed")
	ctx.eq(session.store.player(2).health, 5, "Wu dodged")
	ctx.end_test()
