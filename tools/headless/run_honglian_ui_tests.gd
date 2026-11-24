extends "res://tools/headless/run_qinbaisheng_ui_tests.gd"
const CleanupH = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Honglian/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("honglian_actual_controls")
	await _h_library_ui()
	for seats in [5, 8]: await _h_selection_ui(seats)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800), Vector2i(1280, 720)]:
		root.min_size = Vector2i.ZERO
		root.size = dimensions
		screen.mobile_layout = dimensions == Vector2i(1280, 720)
		await process_frame
		await _h_huiwu_ui()
		await _h_stone_ui()
		await _h_zhouli_ui()
		await _h_guangyin_ui()
	ctx.begin_test("screen resources released")
	ctx.check(await CleanupH.dispose_screen(self, screen), "cleanup")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("红莲魔尊真实控件验证", "合成鼠标事件点击真实按钮、手牌、岛和目标；1440x900、1100x800及1280x720移动布局", "run_honglian_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _h_library_ui() -> void:
	ctx.begin_test("formal ninth-rank demon chapter and all eight skill descriptions")
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	library.testing.set_pressed_no_signal(false)
	library.state.test_only = false
	library._refresh()
	library.search.text = "红莲魔尊"
	library.search.text_changed.emit("红莲魔尊")
	var index: int = library._chapter_ids.find("gusha_demon_venerables")
	ctx.check(index > 0, "chapter filter")
	library.chapter_filter.select(index)
	library.chapter_filter.item_selected.emit(index)
	await process_frame
	ctx.eq(library.sections.get_child(1).get_child_count(), 1, "one hero")
	await _tap(library.sections.get_child(1).get_child(0))
	await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
	ctx.eq(screen.modal_content.get_node("DetailScroll/Body").get_child_count(), 16, "eight names and descriptions")
	await _capture("honglian_library")
	await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _h_selection_ui(seats: int) -> void:
	ctx.begin_test("natural random-five selection and opening save/load " + str(seats))
	screen.model.dev_heroes_enabled = true
	ctx.check(_prepare_sampled_hero("honglian_mozun", seats, 20261025 + seats), "natural sampling")
	screen._show_page("select")
	await process_frame
	ctx.eq(screen.hero_buttons.size(), 5, "still exactly5")
	await _tap(screen.hero_buttons.honglian_mozun)
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "starts actual game")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_runtime.fortune, 9, "fortune9 actual game")
	ctx.check(screen.model.save().get("ok", false), "save")
	var before := Full.summaries(session)
	ctx.check(screen.model.load_saved().get("ok", false), "load")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "identical rule state")
	screen._refresh(true)
	await _capture("honglian_opening_%d" % seats)
	ctx.end_test()

func _h_ui_scene(awakened: bool = false) -> RefCounted:
	ctx.check(screen.model.start(20261025, 5, "normal", [{"seat_id": 1, "hero_id": "honglian_mozun"}]), "fresh UI game")
	screen._show_page("table")
	var session := _isolate()
	for seat in session.state.seat_id_list():
		var ids: Array = session.zones.cards_in(session.store.player(seat).hand_zone_id)
		if not ids.is_empty(): session.kernel.send_to_discard(ids, &"fixture")
	session.state.turn.begin_turn(1, 7)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	if awakened:
		session.state.story_runtime.round = 10
		session.kernel.honglian.turn_start(session.kernel, 1)
	screen._layout()
	return session

func _h_play_ui(session: RefCounted) -> void:
	var frame := Play.new()
	frame.local = {"seat_id": 1}
	session.kernel.push_frame(frame)
	session.advance()
	screen._refresh(true)
	await process_frame

func _h_button(id: String) -> Button:
	return screen.own_root.get_node("SkillStrip/Skill_" + id)

func _h_activate_ui(id: String) -> void:
	ctx.check(not _h_button(id).disabled, "skill enabled " + id)
	await _tap(_h_button(id))
	ctx.eq(screen.draft.get("action_kind", ""), id, "button selects legal skill")
	await _tap(screen.action_root.get_node("Confirm"))
	screen.model.runner.session.advance()
	screen._refresh(true)
	await process_frame

func _h_verify_strip() -> void:
	await process_frame
	var previous: Button = null
	for id in ["huiwu", "shilian", "zhouli", "guangyin"]:
		var button := _h_button(id)
		ctx.check(button.is_visible_in_tree(), "fixed button visible " + id)
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(button.get_global_rect()), "in screen " + id)
		ctx.check(not button.get_global_rect().intersects(screen.hand_root.get_global_rect()), "outside hand area " + id)
		ctx.check(not button.get_global_rect().intersects(screen.action_root.get_global_rect()), "outside confirm controls " + id)
		if previous != null: ctx.check(previous.get_global_rect().end.y <= button.get_global_rect().position.y, "ordered without overlap")
		previous = button

func _h_huiwu_ui() -> void:
	ctx.begin_test("Huiwu actual record/restore, stable four-button placement " + str(root.size))
	var session := _h_ui_scene()
	await _h_play_ui(session)
	await _h_verify_strip()
	ctx.check(_h_button("huiwu").disabled, "unawakened Huiwu disabled")
	ctx.check(_h_button("zhouli").disabled, "unawakened Zhouli disabled")
	var runtime: Dictionary = session.store.player(1).hero_runtime
	runtime.huiwu_awakened = true
	runtime.skills.insert(4, "huiwu")
	_give_qin(session, &"sha")
	_give_qin(session, &"shan")
	session.state.frames.clear()
	session.state.pending_request = null
	await _h_play_ui(session)
	await _h_activate_ui("huiwu")
	await _click_option("记录当前状态")
	session.advance()
	screen._refresh(true)
	ctx.eq(runtime.huiwu_record.hand, 2, "real click records hand count")
	session.store.player(1).health = 1
	session.kernel.send_to_discard(session.zones.cards_in(session.store.player(1).hand_zone_id).slice(0, 1), &"fixture")
	session.state.frames.clear()
	session.state.pending_request = null
	await _h_play_ui(session)
	await _h_activate_ui("huiwu")
	await _click_option("恢复上次记录")
	session.advance()
	screen._refresh(true)
	ctx.eq(session.kernel.hand_count(1), 2, "restores actual cards")
	ctx.eq(session.store.player(1).health, int(runtime.huiwu_record.health), "restores hp")
	await _h_verify_strip()
	await _capture("honglian_huiwu_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _h_stone_ui() -> void:
	ctx.begin_test("Stone Lotus preparation button and red-hand island deposit " + str(root.size))
	var session := _h_ui_scene()
	var red := _give_qin(session, &"tao")
	var black := _give_qin(session, &"sha")
	session.kernel.honglian.push(session.kernel, "islands", 1)
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "honglian_islands", "end-of-play island choice")
	ctx.check(not session.state.pending_request.card_candidates.has(black) or session.store.card(black).suit in [1, 3], "only red candidates")
	await _click_hand_qin(red)
	await _capture("honglian_islands_%dx%d" % [root.size.x, root.size.y])
	ctx.check(not _h_button("shilian").disabled, "island skill button enables after red selection")
	await _tap(_h_button("shilian"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.zones.cards_in(session.kernel.honglian.island_zone(1)).size(), 1, "actual island deposited")
	session.state.frames.clear()
	session.state.pending_request = null
	var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
	var order: Array = []
	for suit in [1, 3, 3]:
		var ids: Array = deck.card_ids.filter(func(id): return session.store.card(int(id)).suit == suit and not order.has(id))
		ctx.check(not ids.is_empty(), "red judgment fixture exists")
		if ids.is_empty(): ctx.end_test(); return
		order.append(ids[0])
	for id in order: deck.card_ids.erase(id)
	var next_card := int(deck.card_ids[0])
	deck.card_ids.assign(order + deck.card_ids)
	var before: int = session.kernel.hand_count(1)
	var event_start: int = session.journal.events.size()
	session.kernel.honglian.push(session.kernel, "shilian", 1)
	session.advance()
	screen._refresh(true)
	ctx.check(not _h_button("shilian").disabled, "prepare skill button enabled")
	ctx.check(_h_button("shilian").tooltip_text.contains("第三张红色牌"), "tooltip counts both red suits")
	ctx.check(screen._request_hint(screen.obs.pending_request).contains("第三张红色牌"), "prompt counts both red suits")
	await _tap(_h_button("shilian"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.kernel.hand_count(1), before + 3, "real button stops at heart plus two diamonds")
	for id in order: ctx.eq(session.store.card(int(id)).current_zone_id, session.store.player(1).hand_zone_id, "third red acquired")
	ctx.eq(session.zones.cards_in(session.kernel.zone_main_deck())[0], next_card, "fourth card remains on deck")
	ctx.eq(session.journal.events.slice(event_start).filter(func(e): return e.get("action", "") == "judgment_revealed").size(), 3, "no fourth judgment after third red")
	ctx.end_test()

func _h_zhouli_ui() -> void:
	ctx.begin_test("Zhouli physical island panel, draw, target, localized card name and save/load " + str(root.size))
	var session := _h_ui_scene(true)
	var islands: Array = session.zones.cards_in(session.kernel.zone_main_deck()).filter(func(id): return session.store.card(int(id)).suit in [1, 3]).slice(0, 2)
	ctx.check(session.zones.move_cards(session.kernel.make_masked_move_request(session.kernel.zone_main_deck(), session.kernel.honglian.island_zone(1), islands, &"fixture")).ok, "island fixture")
	var opponent_shan: int = session.zones.cards_in(session.kernel.zone_main_deck()).filter(func(id): return session.kernel.instance_definition_id(id) == &"shan")[0]
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 3, [opponent_shan], &"fixture"), "target holds a Shan")
	await _h_play_ui(session)
	await _h_verify_strip()
	ctx.check(_h_button("shilian").disabled, "Stone Lotus expired")
	await _h_activate_ui("zhouli")
	ctx.eq(session.state.pending_request.context.reason, "honglian_zhouli_islands", "private islands request")
	ctx.check(screen.fairy_choice_panel.visible, "island picker visible")
	ctx.check(screen.fairy_choice_panel.get_node("Title").text.contains("宙离"), "correct island title")
	ctx.check(screen.model.save().get("ok", false), "mid-pick save")
	ctx.check(screen.model.load_saved().get("ok", false), "mid-pick load")
	session = screen.model.runner.session
	screen._refresh(true)
	var row: Control = screen.fairy_choice_panel.get_node("PrivateScroll/PrivateCards")
	await _tap(row.get_node("PrivateCard%d" % int(islands[0])))
	ctx.eq(screen.draft.get("card_ids", []).size(), 1, "island selected")
	await _capture("honglian_zhouli_pick_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.kernel.hand_count(1), 2, "one island draws2")
	ctx.eq(session.state.pending_request.context.reason, "honglian_zhouli_target", "optional follow-up")
	await _tap(screen.table_root.get_node("Seat3"))
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "honglian_zhouli_name", "name prompt")
	var picker: Control = screen.zhouli_name_picker
	ctx.check(picker.is_visible_in_tree() and not screen.side_root.visible, "standalone picker replaces side choices")
	var panel: Panel = picker.get_node("Dialog")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(panel.get_global_rect()), "picker stays within viewport")
	ctx.check(panel.size.x >= screen.side_root.size.x * 2, "picker has at least twice the width of the side choices")
	ctx.eq(picker.find_children("Name_*", "Button", true, false).size(), session.state.pending_request.options.size(), "each legal definition appears once")
	var option: Button = panel.find_child("Name_shan", true, false)
	var other: Button = panel.find_child("Name_jiantian_ta", true, false)
	var scroll: ScrollContainer = panel.find_child("CardNames", true, false)
	var confirm: Button = panel.find_child("ConfirmName", true, false)
	ctx.eq(option.text, "闪", "localized name")
	ctx.check(confirm.disabled, "declaration requires a selection")
	await process_frame
	scroll.ensure_control_visible(other)
	await process_frame
	await _tap(other)
	ctx.eq(screen.draft.get("option", ""), "jiantian_ta", "treasure name at the bottom can be selected")
	scroll.ensure_control_visible(option)
	await process_frame
	await _tap(option)
	ctx.eq(screen.draft.get("option", ""), "shan", "real name button selects raw definition")
	ctx.check(option.button_pressed and not other.button_pressed and not confirm.disabled, "single selection enables confirmation")
	await _capture("honglian_name_picker_%dx%d" % [root.size.x, root.size.y])
	await _tap(confirm)
	session.advance()
	screen._refresh(true)
	ctx.check(not picker.visible, "picker closes after resolving the choice")
	ctx.eq(session.store.card(opponent_shan).current_zone_id, session.kernel.zone_discard_pile(), "actual declaration discards target's matching hand card")
	ctx.check(screen.model.events.any(func(event): return screen._event_line(event).contains("因【宙离】弃置1张牌")), "battle log identifies the immediate discard")
	ctx.check(session.store.player(3).hero_runtime.get("zhouli_pending", []).has("shan"), "mark actually applied: " + str(session.state.pending_request.context if session.state.pending_request != null else {}) + " draft=" + str(screen.draft) + " runtime=" + str(session.store.player(3).hero_runtime) + " message=" + screen.model.message)
	await _capture("honglian_four_skills_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _h_guangyin_ui() -> void:
	ctx.begin_test("Guangyin actual extra-turn option and target " + str(root.size))
	var session := _h_ui_scene(true)
	var target := -1
	for seat in session.state.seat_id_list():
		if session.kernel.seat_number(seat) > session.kernel.seat_number(1): target = seat; break
	# Ensure a later position even when the human was sampled into the last seat.
	if target < 0:
		session.store.player(1).is_lord = true
		for seat in session.state.seat_id_list():
			if seat != 1: session.store.player(seat).is_lord = false
		target = 3
	await _h_play_ui(session)
	await _h_activate_ui("guangyin")
	await _click_option("后有来者")
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "honglian_guangyin_target", "target choice")
	await _tap(screen.table_root.get_node("Seat%d" % target))
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.turn.turn_seat_id, target, "actual extra turn begins")
	await _capture("honglian_guangyin_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()
