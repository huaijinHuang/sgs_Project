extends "res://tools/headless/run_hero_wardrobe_ui_tests.gd"

const HeroPool = preload("res://src/presentation/ui/hero_pool.gd")

func _run() -> void:
	output = "res://.local/mobile_verify_screens"
	capture = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	
	ctx.begin_suite("mobile_wardrobe_dynamic_in_game_verification")
	
	# Test direct wardrobe entrances on mobile (Lobby / Pool / Detail / Selection)
	ctx.begin_test("mobile_wardrobe_global_entrances")
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(960, 520)
	screen = Screen.new()
	screen.mobile_layout = true
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot_entrances.json"
	await process_frame
	await process_frame
	
	# 1. Lobby entrance
	screen._show_page("lobby")
	await process_frame
	var lobby_wardrobe: Button = screen.page_root.find_child("LobbyWardrobeButton", true, false)
	ctx.check(lobby_wardrobe != null, "lobby has direct wardrobe button")
	if lobby_wardrobe != null:
		await _tap(lobby_wardrobe)
		ctx.check(screen.modal_root.visible and screen.modal_kind == "wardrobe", "lobby button opens wardrobe")
		screen._close_modal()
		ctx.check(not screen.modal_root.visible, "closing wardrobe returns to lobby")
	
	# 2. Pool entrance
	screen._show_page("pool")
	await process_frame
	var pool_wardrobe: Button = screen.page_root.find_child("PoolWardrobeButton", true, false)
	ctx.check(pool_wardrobe != null, "hero pool has direct wardrobe button")
	if pool_wardrobe != null:
		await _tap(pool_wardrobe)
		ctx.check(screen.modal_root.visible and screen.modal_kind == "wardrobe", "pool button opens wardrobe")
		screen._close_modal()
		ctx.check(not screen.modal_root.visible, "closing wardrobe returns to pool")
	
	# 3. Hero Detail wardrobe tab
	var fangfei_hero: Dictionary = HeroPool.find("fangfei_xianzi")
	screen._open_hero_detail(fangfei_hero)
	await process_frame
	var tabs: HFlowContainer = screen.modal_content.find_child("DetailTabs", true, false)
	ctx.check(tabs != null and tabs.has_node("Tab_wardrobe"), "hero detail has wardrobe tab for fangfei")
	if tabs != null and tabs.has_node("Tab_wardrobe"):
		await _tap(tabs.get_node("Tab_wardrobe"))
		await process_frame
		var detail_btn: Button = screen.modal_content.find_child("OpenWardrobeFromDetail", true, false)
		ctx.check(detail_btn != null, "wardrobe tab has open button")
		if detail_btn != null:
			await _tap(detail_btn)
			ctx.check(screen.modal_root.visible and screen.modal_kind == "wardrobe", "detail button opens wardrobe")
			screen._close_modal()
	
	await AudioCleanup.dispose_screen(self, screen)
	ctx.end_test()

	for seats in [5, 8]:
		ctx.begin_test("mobile_%d_seats_wardrobe_and_dynamic" % seats)
		root.min_size = Vector2i.ZERO
		root.size = Vector2i(960, 520)
		screen = Screen.new()
		screen.mobile_layout = true
		root.add_child(screen)
		screen.qa_pause = true
		screen.set_process(false)
		screen.model.slot = output + "/slot_%d.json" % seats
		screen.model.set_hero_dynamics_enabled(true, false)
		screen.model.set_fangfei_skin("divine", false)
		
		var session := _dynamic_match(seats)
		ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_QINGGANG).ok, "equip real weapon")
		screen._refresh(true)
		await process_frame
		await process_frame
		
		var seat1: Control = screen.own_root.get_node("Seat1")
		ctx.check(seat1.has_node("HeroSkin"), "Seat1 has HeroSkin node")
		var skin: Control = seat1.get_node("HeroSkin")
		ctx.check(skin.visible, "Seat1 HeroSkin visible")
		
		# Test tap seat 1 opens quick menu
		await _tap(seat1)
		ctx.check(screen.seat_menu.visible, "tap hero opens seat quick menu")
		var wardrobe_btn: Button = screen.seat_menu.get_node("Wardrobe")
		ctx.check(not wardrobe_btn.disabled, "wardrobe button is enabled for fairy")
		
		# Open wardrobe dialog
		await _tap(wardrobe_btn)
		ctx.check(screen.modal_root.visible and screen.modal_kind == "wardrobe", "wardrobe dialog opens")
		var choices: HBoxContainer = screen.modal_content.get_node("SkinChoices")
		ctx.eq(choices.get_child_count(), 3, "wardrobe contains 3 skin options")
		ctx.check(screen.dialog_box.get_global_rect().encloses(choices.get_global_rect()), "skin choices fit dialog on mobile")
		
		var preview_video: VideoStreamPlayer = choices.get_node("Skin_dynamic/Preview").video
		ctx.check(preview_video.is_playing(), "dynamic skin preview video is playing")
		
		# Choose dynamic skin
		await _tap(choices.get_node("Skin_dynamic"))
		ctx.check(not screen.modal_root.visible, "choosing skin closes wardrobe modal")
		ctx.eq(Settings.new().fangfei_skin, "dynamic", "persisted dynamic skin in settings")
		ctx.check(skin.video.is_playing() and skin.video.loop, "Seat1 hero skin is playing dynamic video")
		
		# Test full-screen dynamic cut-in effect
		session = _dynamic_match(seats)
		var count: int = screen.hero_dynamic_effect.presentation_count
		var use_res = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2])
		ctx.check(use_res.accepted, "real Slash accepted")
		session.advance()
		screen._refresh(true)
		screen._sync_plays()
		_drain_dynamic()
		ctx.eq(screen.hero_dynamic_effect.presentation_count, count + 1, "dynamic cut-in presented for slash")
		ctx.check(screen.hero_dynamic_effect.visible and screen.hero_dynamic_effect.playing, "fullscreen dynamic cutin is playing")
		
		screen.hero_dynamic_effect.advance(4.0)
		ctx.check(not screen.hero_dynamic_effect.visible, "fullscreen dynamic effect completes cleanly")
		
		await AudioCleanup.dispose_screen(self, screen)
		ctx.end_test()
	
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
