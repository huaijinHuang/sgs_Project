extends "res://tools/headless/run_chain_harvest_ui_tests.gd"
const Catalog = preload("res://src/data/hero_catalog.gd")
const SelectionPool = preload("res://src/presentation/ui/hero_pool.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const Enums = preload("res://src/data/f2_enums.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/FairyHero/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("original_hero_library_and_gameplay")
	await _library()
	await _selection()
	await _private_choices()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("原创武将目录与技能界面验证", "芳菲仙子 初版", "run_fairy_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _tap(control: Control) -> void:
	await process_frame
	var point: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion_event := InputEventMouseMotion.new()
	motion_event.position = point
	root.push_input(motion_event)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event)
		await process_frame
	await process_frame

func _library() -> void:
	ctx.begin_test("world filters search formal and test isolation with responsive details")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._show_page("pool")
		await process_frame
		await process_frame
		var library: Control = screen.page_root.get_node("HeroLibrary")
		var catalog := Catalog.new()
		ctx.check(catalog.load_default(), "catalog valid")
		ctx.check(library.sections.get_child_count() == catalog.chapters().size() * 2, "catalog chapter sections and their hero grids")
		ctx.eq(library.sections.get_child(1).get_child_count(), catalog.heroes("", str(catalog.chapters()[0].chapter_id)).size(), "first chapter contains only its formal heroes")
		var tile: Button = library.sections.find_child("fangfei_xianzi", true, false)
		library.scroll.ensure_control_visible(tile)
		await process_frame
		ctx.check(tile.get_global_rect().end.x <= screen.size.x, "formal card fits screen")
		await _capture("library_%dx%d" % [dimensions.x, dimensions.y])
		await _tap(tile)
		ctx.check(screen.modal_root.visible, "physical card click opens details")
		var tabs: Control = screen.modal_content.get_node("DetailTabs")
		await _tap(tabs.get_node("Tab_skills"))
		await process_frame
		var scroll: ScrollContainer = screen.modal_content.get_node("DetailScroll")
		ctx.eq(scroll.get_node("Body").get_child_count(), 10, "all five skill titles and descriptions retained")
		ctx.check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "long skill descriptions scroll")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.dialog_box.get_global_rect()), "detail dialog inside screen")
		await _capture("skills_%dx%d" % [dimensions.x, dimensions.y])
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await process_frame
		ctx.check(scroll.get_global_rect().encloses(scroll.get_node("Body").get_child(-1).get_global_rect()), "last skill fully reachable")
		await _capture("skills_bottom_%dx%d" % [dimensions.x, dimensions.y])
		await _tap(screen.modal_content.get_node("DetailTabs/Tab_cards"))
		await _capture("exclusive_cards_%dx%d" % [dimensions.x, dimensions.y])
		await _tap(screen.dialog_box.get_node("Close"))
		library.search.text = "仙灵"
		library.search.text_changed.emit("仙灵")
		ctx.eq(library.sections.get_child(1).get_child_count(), 1, "search finds skill name")
		library.search.text_changed.emit("不存在")
		ctx.check(library.sections.has_node("EmptyState"), "search has empty state")
		library.search.text = ""
		library.search.text_changed.emit("")
		await _tap(library.testing)
		ctx.eq(library.sections.get_child(1).get_child_count(), 12, "test roles in separate view")
		ctx.check(library.world_filter.disabled and library.chapter_filter.disabled, "test view has no false story classification")
		await _tap(library.testing)
	ctx.end_test()

func _prepare_sampled_hero(hero_id: String, seats: int, first_seed: int, require_lord: bool = false) -> bool:
	for seed_value in range(first_seed, first_seed + 256):
		var sample: Array = SelectionPool.shuffled(seed_value, true, screen.model.dev_heroes_enabled).slice(0, 5)
		if not sample.any(func(hero: Dictionary): return hero.hero_id == hero_id): continue
		if not screen.model.prepare(seed_value, seats, "normal"): return false
		if not require_lord or screen.model.opening.identity == "lord": return true
	return false

func _selection() -> void:
	ctx.begin_test("first hero selectable in five and eight player matches")
	for seats in [5, 8]:
		ctx.check(_prepare_sampled_hero("fangfei_xianzi", seats, 20261012 + seats), "prepare match")
		screen._show_page("select")
		await process_frame
		ctx.check(screen.hero_buttons.has("fangfei_xianzi"), "seed samples fairy among five candidates")
		await _tap(screen.hero_buttons.fangfei_xianzi)
		ctx.eq(screen.model.selected_hero, "fangfei_xianzi", "real candidate click chooses hero")
		await _tap(screen.confirm_hero_button)
		ctx.eq(screen.page, "table", "confirm enters actual game")
		ctx.eq(screen.model.runner.session.store.player(1).hero_id, &"fangfei_xianzi", "kernel uses original hero")
		ctx.eq(screen.model.runner.session.store.player(1).hero_runtime.energy, 3, "resource loaded into rule state")
		ctx.check(screen.own_root.get_node("Seat1").tooltip_text.contains("琉璃白玉屐"), "starting treasure named in public display")
		await _capture("fairy_opening_%d" % seats)
		ctx.check(screen.model.save().get("ok", false), "save actual hero game")
		var before := Full.summaries(screen.model.runner.session)
		ctx.check(screen.model.load_saved().get("ok", false), "load hero game")
		ctx.eq(Full.summaries(screen.model.runner.session), before, "saved state matches loaded state")
	ctx.end_test()

func _private_choices() -> void:
	ctx.begin_test("private fanghua controls and legal xianling action")
	var session: RefCounted = screen.model.runner.session
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5, 6, 7, 8]}
	var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
	var top: Array = []
	for suit in [0, 1, 0, 1, 0]:
		for id in deck.card_ids:
			if session.store.card(id).suit == suit and not top.has(id): top.append(id); break
	deck.card_ids.assign(top + Array(deck.card_ids).filter(func(id: int): return not top.has(id)))
	session.kernel.fairy.push(session.kernel, "fanghua", 1, [1])
	session.advance()
	var own := Observe.build(session.kernel, 1)
	session.submit_decision(1, Codec.encode(own.pending_request, {"option": "发动芳华"}))
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.check(screen.fairy_choice_panel.has_node("ConfirmFanghua"), "all branches first show confirmable private reveal")
	await _tap(screen.fairy_choice_panel.get_node("ConfirmFanghua"))
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.check(screen.fairy_choice_panel.visible, "owner gets private five-card panel")
	ctx.eq(screen.fairy_choice_panel.get_node("PrivateCards").get_child_count(), 5, "all peeked cards shown")
	var request: RefCounted = session.state.pending_request
	var chosen := int(request.card_candidates[0])
	await _tap(screen.fairy_choice_panel.get_node("PrivateCards/PrivateCard%d" % chosen))
	ctx.eq(screen.draft.card_ids, [chosen], "actual private card click selects legal card")
	await _capture("fanghua_private_pick")
	await _tap(screen.action_root.get_node("Confirm"))
	ctx.check(session.kernel.accepted_inputs().size() > 0, "confirm submitted real choice")
	# Continue from a real play-phase request to exercise the skill action strip.
	session.state.pending_request = null
	session.state.frames.clear()
	session.state.turn.turn_seat_id = 1
	session.state.turn.phase = Enums.Phase.PLAY
	var play: RefCounted = load("res://src/rules/turns/play_frame.gd").new()
	play.local["seat_id"] = 1
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	await process_frame
	var button: Button
	for child in screen.own_root.get_node("SkillStrip").get_children():
		if child is Button and child.text.contains("无中生有"): button = child
	ctx.check(button != null, "legal skill action available")
	await _tap(button)
	ctx.eq(screen.draft.action_kind, "xianling_1", "skill button chooses actual action")
	await _capture("xianling_action")
	var energy_before := int(session.store.player(1).hero_runtime.energy)
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	ctx.eq(session.store.player(1).hero_runtime.energy, energy_before - 1, "confirm pays fairy energy once")
	ctx.end_test()
