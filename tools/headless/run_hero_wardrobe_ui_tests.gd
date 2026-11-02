extends "res://tools/headless/run_fangfei_dynamic_ui_tests.gd"

func _run() -> void:
	output = "res://.local/HeroWardrobe"
	capture = OS.get_cmdline_user_args().has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var had_settings := FileAccess.file_exists(Settings.SETTINGS_PATH)
	var old_settings := FileAccess.get_file_as_string(Settings.SETTINGS_PATH) if had_settings else ""
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.model.set_fangfei_skin("", false)
	await process_frame
	await process_frame
	ctx.begin_suite("hero_information_and_wardrobe")
	for seats in [5, 8]:
		await _menus_and_information(seats)
		await _skins(seats)
		await _polished_cards(seats)
	await AudioCleanup.dispose_screen(self, screen)
	if had_settings:
		var settings_file := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
		settings_file.store_string(old_settings)
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.SETTINGS_PATH))
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("武将信息与芳菲衣橱", "真实点击、滚动、原画轮换、动态外观、偏好保存与选目标", "run_hero_wardrobe_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _all_text(node: Node) -> String:
	var result := str(node.text) + "\n" if node is Label or node is RichTextLabel else ""
	for child in node.get_children(): result += _all_text(child)
	return result

func _menus_and_information(seats: int) -> void:
	ctx.begin_test("%d seats hero menu and scrollable public information" % seats)
	var session := _dynamic_match(seats)
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_QINGGANG).ok, "equip real public weapon")
	screen._refresh(true)
	var before := Full.summaries(session)
	await process_frame
	await process_frame
	await _tap(screen.own_root.get_node("Seat1"))
	ctx.check(screen.seat_menu.visible, "hero click opens two-button menu")
	ctx.eq(screen.seat_menu.get_child_count(), 2, "only info and wardrobe buttons")
	for button in screen.seat_menu.get_children():
		ctx.check(Rect2(Vector2.ZERO, screen.seat_menu.size).encloses(button.get_rect()), "menu button stays within its bounds")
		ctx.check(button.get_combined_minimum_size().x <= button.size.x and button.get_combined_minimum_size().y <= button.size.y, "icon and label fit without clipping")
		ctx.eq(button.get_rect().end.y, screen.seat_menu.size.y, "menu buttons share one bottom edge")
	ctx.check(not screen.seat_menu.get_node("Info").get_rect().intersects(screen.seat_menu.get_node("Wardrobe").get_rect()), "floating buttons have a clear gap")
	ctx.check(not screen.seat_menu.get_node("Wardrobe").disabled, "fairy wardrobe enabled")
	await _capture("hero_menu_%d" % seats)
	await _tap(screen.seat_menu.get_node("Info"))
	ctx.eq(screen.modal_kind, "match_hero", "info button opens information window")
	var scroll: ScrollContainer = screen.modal_content.get_node("MatchHeroScroll")
	await process_frame
	await process_frame
	var text := _all_text(scroll)
	for term in ["芳菲仙子", "芳华", "仙灵", "莲步", "尊雅", "青釭剑", "攻击范围 2", "无视其防具", "琉璃白玉屐"]:
		ctx.check(text.contains(term), "information includes " + term)
	ctx.check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "long information scrolls vertically")
	await _capture("hero_info_top_%d" % seats)
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await process_frame
	await _capture("hero_info_bottom_%d" % seats)
	ctx.check(scroll.get_global_rect().encloses(scroll.get_node("Body").get_child(-1).get_global_rect()), "last treasure description reachable")
	ctx.eq(Full.summaries(session), before, "information never changes rules, hidden hands or RNG")
	await _tap(screen.dialog_box.get_node("Close"))
	await _tap(screen.table_root.get_node("Seat2"))
	ctx.check(screen.seat_menu.visible and screen.seat_menu.get_node("Wardrobe").disabled, "other heroes retain inactive wardrobe button")
	await _tap(screen.seat_menu.get_node("Info"))
	ctx.check(_all_text(screen.modal_content).contains("暂无技能"), "test hero has clear skill empty state")
	await _tap(screen.dialog_box.get_node("Close"))
	# Looking up a hero must not break ordinary targeting.
	screen._clear_draft()
	screen._card_clicked(Fixture.C_SHA_BLACK)
	await _tap(screen.table_root.get_node("Seat2"))
	ctx.eq(screen.selected_target, 2, "hero click still chooses Slash target")
	var selected: Dictionary = screen.draft.duplicate(true)
	await _tap(screen.seat_menu.get_node("Info"))
	await _tap(screen.dialog_box.get_node("Close"))
	ctx.eq(screen.draft, selected, "inspection preserves card draft")
	ctx.eq(screen.selected_target, 2, "inspection preserves selected target")
	screen._close_seat_menu()
	ctx.end_test()

func _open_real_wardrobe() -> void:
	await _tap(screen.own_root.get_node("Seat1"))
	await _tap(screen.seat_menu.get_node("Wardrobe"))
	await process_frame
	await process_frame

func _polished_cards(seats: int) -> void:
	ctx.begin_test("%d seats full-size artwork and tidy compact equipment dock" % seats)
	screen.model.set_fangfei_skin("divine", false)
	var session := _dynamic_match(seats, 2)
	for id in [Fixture.C_EQ_QINGGANG, Fixture.C_EQ_BAGUA, Fixture.C_EQ_DILU, Fixture.C_EQ_CHITU]:
		ctx.check(Fixture.place_equipment(session, 2, id).ok, "public equipment stress fixture")
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		for mode in ["divine", "dynamic"]:
			screen.model.set_fangfei_skin(mode, false)
			screen._table_visual_key = ""
			screen._refresh(true)
			await process_frame
			await process_frame
			var card: Control = screen.table_root.get_node("Seat2")
			var skin: Control = card.get_node("HeroSkin")
			ctx.check(skin.size.x > card.size.x * 0.92 and skin.size.y > card.size.y * 0.92, "art remains full-card size")
			var boxes: Array[Rect2] = []
			for node_name in ["SeatLabel", "HandCount", "Health", "HeroName", "IdentityNote", "SeatState", "Equipment"]:
				var item: Control = card.get_node(node_name)
				if not item.visible: continue
				var rect := item.get_rect()
				ctx.check(Rect2(Vector2.ZERO, card.size).encloses(rect), "information fits card: " + node_name)
				ctx.check(not boxes.any(func(other: Rect2): return other.intersects(rect)), "information does not collide: " + node_name)
				boxes.append(rect)
			var equipment: ScrollContainer = card.get_node("Equipment")
			ctx.check(equipment.position.y >= card.size.y * 0.60, "equipment stays below face and torso")
			ctx.check(equipment.get_v_scroll_bar().max_value > equipment.get_v_scroll_bar().page, "many equipment rows remain scrollable")
			var row_list: VBoxContainer = equipment.get_node("Rows")
			ctx.eq(row_list.get_child_count(), 5, "four equipment and treasure retained")
			ctx.check(not card.get_node("SeatState").text.contains("目标"), "unselected fairy has actual state")
			await create_timer(0.1).timeout
			await _capture("polished_ai_%d_%s_%dx%d" % [seats, mode, dimensions.x, dimensions.y])
	ctx.eq(Full.summaries(session), before, "layout and motion do not change match state")
	# Reusing the same seat for a default appearance must remove skin decoration.
	screen.model.set_fangfei_skin("", false)
	screen._table_visual_key = ""
	screen._refresh(true)
	ctx.check(not screen.table_root.get_node("Seat2/SkinChrome").visible, "default appearance hides skin chrome")
	ctx.check(screen.table_root.get_node("Seat2/HeroArt").visible, "default portrait restored")
	ctx.end_test()

func _skins(seats: int) -> void:
	ctx.begin_test("%d seats skin gallery, original rotation and animated hero card" % seats)
	var session := _dynamic_match(seats)
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		await _open_real_wardrobe()
		ctx.eq(screen.modal_kind, "wardrobe", "real wardrobe button opens gallery")
		var choices: HBoxContainer = screen.modal_content.get_node("SkinChoices")
		ctx.eq(choices.get_child_count(), 3, "exactly two originals and one dynamic skin")
		var previous := Rect2()
		for tile in choices.get_children():
			ctx.check(screen.dialog_box.get_global_rect().encloses(tile.get_global_rect()), "skin fits centered window")
			ctx.check(not previous.intersects(tile.get_global_rect()), "skin options are side by side")
			previous = tile.get_global_rect()
			ctx.check(tile.get_node("SkinName").text != "", "skin name beneath each picture")
		ctx.check(choices.get_node("Skin_dynamic/Preview").video.is_playing(), "dynamic gallery preview really plays")
		await create_timer(0.25).timeout
		await _capture("wardrobe_%d_%dx%d" % [seats, dimensions.x, dimensions.y])
		var movie: VideoStreamPlayer = choices.get_node("Skin_dynamic/Preview").video
		await _tap(screen.dialog_box.get_node("Close"))
		ctx.check(movie.paused, "closing gallery pauses hidden preview")
	root.size = Vector2i(1440, 900)
	await process_frame
	screen._layout()
	for mode in ["real", "divine"]:
		await _open_real_wardrobe()
		await _tap(screen.modal_content.get_node("SkinChoices/Skin_" + mode))
		ctx.check(not screen.modal_root.visible, "choosing skin returns to match")
		ctx.eq(Settings.new().fangfei_skin, mode, "skin preference survives settings reload")
		var card: Control = screen.own_root.get_node("Seat1")
		var art: Control = card.get_node("HeroSkin")
		art.set_process(false)
		ctx.check(art.visible and art.picture.texture != null, "selected original replaces hero background")
		ctx.check(not card.get_node("HeroEmblem").visible and not card.get_node("HeroArt").visible, "placeholder art hidden")
		ctx.eq(art.art_index, 1 if mode == "divine" else 0, "selection starts on chosen original")
		var original: int = art.art_index
		art.advance(4.01)
		ctx.eq(art.art_index, 1 - original, "four seconds rotates to other original")
		art.advance(4.01)
		ctx.eq(art.art_index, original, "rotation returns to first original")
		art.advance(4.01)
		await _open_real_wardrobe()
		await _tap(screen.modal_content.get_node("SkinChoices/Skin_" + mode))
		ctx.eq(art.art_index, original, "selecting same skin restarts from chosen original")
		await _capture("skin_%s_%d" % [mode, seats])
	await _open_real_wardrobe()
	await _tap(screen.modal_content.get_node("SkinChoices/Skin_dynamic"))
	var skin: Control = screen.own_root.get_node("Seat1/HeroSkin")
	ctx.check(skin.video.is_playing() and skin.video.loop, "dynamic skin loops within hero card")
	ctx.check(not skin.picture.visible, "dynamic selection stops original rotation display")
	ctx.eq(Settings.new().fangfei_skin, "dynamic", "dynamic selection persists")
	ctx.check(not screen.hero_dynamic_effect.playing, "choosing skin never triggers fullscreen special")
	var old_effects: bool = screen.model.hero_dynamics_enabled
	screen.model.set_hero_dynamics_enabled(false, false)
	ctx.check(skin.video.is_playing(), "wardrobe loop independent of fullscreen trigger setting")
	screen.model.set_hero_dynamics_enabled(old_effects, false)
	await create_timer(0.3).timeout
	await _capture("skin_dynamic_%d" % seats)
	ctx.check(screen.model.save().get("ok", false), "save match with dynamic skin")
	screen._load_game()
	ctx.check(screen.own_root.get_node("Seat1/HeroSkin").video.is_playing(), "load retains selected appearance")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "wardrobe and animation leave rules and RNG unchanged")
	screen._show_page("lobby")
	ctx.check(screen.own_root.get_node("Seat1/HeroSkin").video.paused, "leaving table pauses hero movie")
	ctx.check(not screen.seat_menu.visible, "leaving table closes quick menu")
	ctx.end_test()
