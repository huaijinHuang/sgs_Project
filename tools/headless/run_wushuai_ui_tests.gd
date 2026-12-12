extends "res://tools/headless/run_fairy_ui_tests.gd"

const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")


func _run() -> void:
	output = "res://.local/Wushuai/UI"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.dev_heroes_enabled = false
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("wushuai_ui")
	ctx.begin_test("八转篇图鉴")
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	var tile: Button = library.sections.find_child("wushuai", true, false)
	ctx.check(tile != null, "吴帅 in library")
	if tile != null:
		library.scroll.ensure_control_visible(tile)
		await process_frame
		await _tap(tile)
		for tab in ["skills", "cards"]:
			await _tap(screen.modal_content.get_node("DetailTabs/Tab_" + tab))
			var body: Control = screen.modal_content.get_node("DetailScroll/Body")
			ctx.eq(body.get_child_count(), 16 if tab == "skills" else 4, tab)
		await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()
	ctx.begin_test("实际选将、道心与存档")
	ctx.check(_prepare_sampled_hero("wushuai", 5, 500), "offered")
	screen._show_page("select")
	await process_frame
	await _tap(screen.hero_buttons.wushuai)
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "entered")
	var session: RefCounted = screen.model.runner.session
	var seat: int = screen.model.player_seat
	var p: RefCounted = session.store.player(seat)
	ctx.eq(p.hero_id, &"wushuai", "selected")
	ctx.eq(p.hero_runtime.daoxin, 10, "initial cards excluded")
	ctx.check(screen.model.save().get("ok", false), "save")
	ctx.check(screen.model.load_saved().get("ok", false), "load")
	session = screen.model.runner.session
	session.kernel.wushuai.gain(session.kernel, seat, 75)
	var marked_id: int = session.zones.cards_in(session.store.player(seat).hand_zone_id)[0]
	session.kernel.wushuai.mark(session.kernel, seat, marked_id)
	for dimensions in [Vector2i(1440, 900), Vector2i(1280, 720)]:
		screen.mobile_layout = dimensions.x == 1280
		root.size = dimensions
		await process_frame
		screen._layout()
		screen._refresh(true)
		await process_frame
		ctx.check(screen._hand_card_tooltip(marked_id, false).contains("龙庭标记"), "marked tooltip")
		var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
		ctx.check(strip.get_children().any(func(node): return node is Label and node.text == "道心 85/99"), "tracker")
		var card: Control = screen.own_root.get_node("Seat%d" % seat)
		ctx.eq(card.get_node("Identity").text, "野心家", "identity")
		ctx.check(card.tooltip_text.contains("龙宫"), "equipped")
	ctx.end_test()
	ctx.begin_test("cleanup")
	ctx.check(await Cleanup.dispose_screen(self, screen), "release")
	ctx.end_test()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
