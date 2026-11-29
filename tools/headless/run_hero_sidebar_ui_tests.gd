extends "res://tools/headless/run_chain_harvest_ui_tests.gd"
const Enums = preload("res://src/data/f2_enums.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	ctx.begin_suite("hero_sidebar_and_direct_actions")
	for seats in [5, 8]:
		await _full_equipment(seats)
		await _vision_slash(seats)
		await _halberd(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("武将牌左栏、满装备与无行动小窗交互", "C-UI v1.6 / D-UI v1.3", "run_hero_sidebar_ui_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	await AudioCleanup.dispose_screen(self, screen)
	quit(0 if ctx.all_passed() else 1)

func _full_equipment(seats: int) -> void:
	ctx.begin_test("%d seats four slots, sidebar, scroll and actual portrait hit areas" % seats)
	_start(seats)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, [Fixture.C_TIESUO, Fixture.C_GUOHE]), "give selectable cards")
	for id in [Fixture.C_EQ_QINGLONG, Fixture.C_EQ_BAGUA, Fixture.C_EQ_ZHUAHUANG, Fixture.C_EQ_CHITU]:
		ctx.check(Fixture.place_equipment(session, 1, id).ok, "equip own slot")
	for id in [Fixture.C_EQ_CIXIONG, Fixture.C_EQ_BAIYIN, Fixture.C_EQ_JUEYING, Fixture.C_EQ_DAWAN]:
		ctx.check(Fixture.place_equipment(session, 2, id).ok, "equip opponent slot")
	ctx.check(Fixture.advance_to_play(session), "reach play request")
	screen.model.message = "满装备展示 · 左侧体力、武将名、身份；右侧逐件显示公开牌"
	screen._refresh(true)
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		screen.backdrop.set_background(null)
		await process_frame
		await process_frame
		ctx.check(not screen.side_root.visible, "no action-filter popup")
		var portraits: Array = [screen.own_root.get_node("Seat1")]
		for child in screen.table_root.get_children():
			if child is Button: portraits.append(child)
		for index in range(portraits.size()):
			var portrait: Button = portraits[index]
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(portrait.get_global_rect()), "entire portrait within resized viewport")
			ctx.check(not portrait.get_global_rect().intersects(screen.action_root.get_global_rect()), "portrait clear of confirm and pass buttons")
			for earlier in range(index): ctx.check(not portrait.get_global_rect().intersects(portraits[earlier].get_global_rect()), "resized portraits never overlap")
		for card in [screen.own_root.get_node("Seat1"), screen.table_root.get_node("Seat2")]:
			var health: Label = card.get_node("Health")
			var name_label: Label = card.get_node("HeroName")
			var identity: Label = card.get_node("Identity")
			ctx.check(health.position.x == name_label.position.x and name_label.position.x == identity.position.x, "role data shares left column")
			ctx.check(health.position.y + health.size.y < name_label.position.y and name_label.position.y + name_label.size.y < identity.position.y, "health, vertical name and identity in order")
			ctx.check(name_label.get_line_count() == 4, "test hero name has four visible vertical characters")
			var equipment: ScrollContainer = card.get_node("Equipment")
			var list: VBoxContainer = equipment.get_node("Rows")
			ctx.eq(list.get_child_count(), 4, "each equipped slot has its own row")
			ctx.check(equipment.position.x >= name_label.position.x + name_label.size.x, "public cards clear of role column")
			ctx.check(Rect2(Vector2.ZERO, card.size).encloses(Rect2(equipment.position, equipment.size)), "public cards inside portrait")
			var previous := Rect2()
			for row in list.get_children():
				var label: Label = row.get_node("Name")
				ctx.check(label.get_line_count() == 1, "long equipment name fully fits one row")
				ctx.check(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x <= label.size.x + 1, "full equipment name fits rendered width")
				ctx.check(equipment.get_global_rect().encloses(row.get_global_rect()), "all four rows visible without scrolling")
				ctx.check(not previous.intersects(row.get_global_rect()), "separate equipment rows")
				previous = row.get_global_rect()
			screen._card_clicked(Fixture.C_TIESUO)
			await _click_portrait(card)
			var seat := int(str(card.name).trim_prefix("Seat"))
			ctx.eq(screen.draft.get("targets", []), [seat], "clicking row area still selects portrait")
			screen._clear_draft()
			screen._refresh(true)
		ctx.eq(Full.summaries(session), before, "layout and mouse selection leave rules unchanged")
		await _capture("sidebar%d_full_%dx%d" % [seats, dimensions.x, dimensions.y])
	# Larger independent public zones use a scroll viewport without losing names.
	var treasure_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/treasure_test_cards.json"))
	for key in treasure_data.texts: screen.text_names[key] = treasure_data.texts[key]
	for id in [9001, 9002, 9003, 9004, 9005]: ctx.check(Fixture.place_treasure(session, 2, id).ok, "add test treasure")
	for id in [Fixture.C_LEBUSISHU, Fixture.C_BINGLIANG]: ctx.check(Fixture.place_judgment(session, 2, id, 1).ok, "add delayed trick")
	screen._refresh(true)
	await process_frame
	await process_frame
	var opponent: Button = screen.table_root.get_node("Seat2")
	var scroll: ScrollContainer = opponent.get_node("Equipment")
	var rows: VBoxContainer = scroll.get_node("Rows")
	ctx.eq(rows.get_child_count(), 11, "four equipment, five treasures and two judgments remain present")
	ctx.check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "overflow has a usable scroll bar")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await process_frame
	ctx.check(scroll.get_global_rect().encloses(rows.get_child(-1).get_global_rect()), "last delayed trick can be fully viewed")
	var scroll_before := scroll.scroll_vertical
	before = Full.summaries(session)
	screen._refresh(true)
	await process_frame
	ctx.eq(scroll.scroll_vertical, scroll_before, "refresh preserves public-card scroll position")
	ctx.eq(Full.summaries(session), before, "scrolling leaves all rules unchanged")
	await _capture("sidebar%d_overflow_compact" % seats)
	ctx.end_test()

func _vision_slash(seats: int) -> void:
	ctx.begin_test("%d seats spear without action popup" % seats)
	_start(seats)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_ZHANGBA).ok, "equip spear")
	ctx.check(Fixture.give(session, 1, [Fixture.C_JIU_A, Fixture.C_JIU_B, Fixture.C_SHAN_HEART]), "give three materials")
	session.kernel.add_skipped_phase(1, Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(session), "reach spear play request")
	screen._refresh(true)
	await process_frame
	var button: Button = screen.own_root.get_node("SkillStrip/VisionSlash")
	ctx.check(not button.get_global_rect().intersects(Rect2(screen._public_anchor(), Vector2(226, 170))), "spear button clear of reserved public-card area")
	ctx.check(not button.get_global_rect().intersects(screen.hand_root.get_global_rect()), "spear button clear of hand viewport")
	button.pressed.emit()
	var confirm: Button = screen.action_root.get_node("Confirm")
	ctx.eq(confirm.text, "确定出杀", "spear uses a single explicit confirmation")
	ctx.check(confirm.disabled, "spear cannot confirm without cards and target")
	ctx.check(not screen.side_root.visible, "spear has no popup")
	var target := -1
	for action in screen.obs.pending_request.actions:
		if action.get("name", "") == "use_vision_slash":
			target = int(action.targets[0])
			break
	ctx.check(target >= 0, "authoritative spear target exists")
	var portrait: Button = screen.table_root.get_node("Seat%d" % target)
	var materials: Dictionary = {}
	for card in screen.hand_scroll.get_child(0).get_children():
		materials[card.get_meta("card_id")] = card
	var first: Button = materials[Fixture.C_JIU_A]
	var second: Button = materials[Fixture.C_JIU_B]
	var third: Button = materials[Fixture.C_SHAN_HEART]
	var seq: int = session.state.input_seq
	await _click_portrait(portrait)
	ctx.eq(screen.draft.targets, [], "cannot target before choosing materials")
	first.pressed.emit()
	await _click_portrait(portrait)
	ctx.eq(screen.draft.targets, [], "one material cannot select a target")
	second.pressed.emit()
	ctx.check(confirm.disabled and third.disabled, "two materials open target choice and close further material selection")
	await _click_portrait(screen.own_root.get_node("Seat1"))
	ctx.eq(screen.draft.targets, [], "self remains an illegal spear target")
	await _click_portrait(portrait)
	ctx.check(not confirm.disabled and not screen.seat_menu.visible, "two cards plus target enables confirmation directly")
	second.pressed.emit()
	ctx.eq(screen.draft.targets, [], "changing materials clears the target")
	ctx.check(confirm.disabled and not third.disabled, "can now choose a replacement material")
	third.pressed.emit()
	ctx.check(confirm.disabled, "replacement requires choosing the target again")
	screen.action_root.get_node("Cancel").pressed.emit()
	ctx.check(screen.draft.is_empty() and confirm.disabled, "cancel discards the spear draft")
	screen.own_root.get_node("SkillStrip/VisionSlash").pressed.emit()
	first.pressed.emit()
	third.pressed.emit()
	await _click_portrait(portrait)
	ctx.eq(session.state.input_seq, seq, "material and target clicks submit nothing before confirmation")
	var request: Dictionary = screen.obs.pending_request
	ctx.check(session.preview_decision(str(request.request_id), Codec.encode(request, screen._payload())).ok, "spear draft passes actual preview")
	confirm.pressed.emit()
	ctx.eq(session.state.input_seq, seq + 1, "spear confirmation accepted once")
	var boundary: RefCounted = session.advance()
	ctx.eq(str(boundary.status), "NEED_INPUT", "spear enters normal slash settlement")
	var response: RefCounted = session.pending_request()
	ctx.eq(response.context.get("reason"), "slash_target_response", "goes straight to the target's dodge response")
	ctx.eq(int(response.seat_id), target, "response belongs to the designated target")
	var uses := Fixture.events(session, &"CARD_USED")
	ctx.eq(uses.size(), 1, "one slash declaration after confirmation")
	if not uses.is_empty():
		ctx.eq(uses[0].get("definition_id"), "sha", "declares an actual slash")
		ctx.eq(uses[0].get("targets"), [target], "slash uses the selected target")
		var chosen_cards := [Fixture.C_JIU_A, Fixture.C_SHAN_HEART]
		chosen_cards.sort()
		ctx.eq(uses[0].get("source_card_ids"), chosen_cards, "slash consumes the chosen materials")
	ctx.check(Fixture.cards_request(session, target, []).accepted, "target declines to dodge")
	_settle_to_play(session)
	var discarded: Array = session.zones.cards_in(session.kernel.zone_discard_pile())
	ctx.check(discarded.has(Fixture.C_JIU_A) and discarded.has(Fixture.C_SHAN_HEART), "both materials are discarded after settlement")
	ctx.check(session.zones.cards_in(session.store.player(1).hand_zone_id).has(Fixture.C_JIU_B), "replaced material remains in hand")
	ctx.end_test()

func _halberd(seats: int) -> void:
	ctx.begin_test("%d seats halberd one to three direct targets" % seats)
	_start(seats)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_FANGTIAN).ok, "equip halberd")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "give last hand card")
	session.kernel.add_skipped_phase(1, Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(session), "reach halberd play request")
	screen._refresh(true)
	await process_frame
	screen._card_clicked(Fixture.C_SHA_BLACK)
	var three: Array = []
	for action in screen.obs.pending_request.actions:
		if int(action.get("card_id", -1)) == Fixture.C_SHA_BLACK and action.get("targets", []).size() == 3:
			three = action.targets.duplicate()
			break
	ctx.eq(three.size(), 3, "real three-target candidate exists")
	for index in range(three.size()):
		screen._seat_clicked(int(three[index]))
		ctx.eq(screen.draft.get("targets", []).size(), index + 1, "direct clicks grow selected target set")
	var request: Dictionary = screen.obs.pending_request
	ctx.check(session.preview_decision(str(request.request_id), Codec.encode(request, screen._payload())).ok, "three-target draft legal")
	screen._seat_clicked(int(three[0]))
	ctx.eq(screen.draft.get("targets", []).size(), 2, "clicking a selected target cancels it")
	screen._seat_clicked(int(three[0]))
	ctx.eq(screen.draft.get("targets", []).size(), 3, "target can be added again")
	ctx.check(not screen.side_root.visible, "multi-target slash has no popup")
	var seq: int = session.state.input_seq
	screen.action_root.get_node("Confirm").pressed.emit()
	ctx.eq(session.state.input_seq, seq + 1, "one actual multi-target slash submitted")
	ctx.end_test()

func _click_portrait(card: Button) -> void:
	await process_frame
	var point: Vector2 = root.get_final_transform() * card.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, false)
	await process_frame

func _capture(name: String) -> void:
	await super._capture(name)
	if not capture: return
	var rendered := root.get_texture().get_image()
	for seat in [1, 2]:
		var card: Button = (screen.own_root if seat == 1 else screen.table_root).get_node("Seat%d" % seat)
		var rect := Rect2i(card.global_position - Vector2(8, 8), card.size + Vector2(16, 16))
		ctx.eq(rendered.get_region(rect).save_png(output + "/" + name + ("_own.png" if seat == 1 else "_opponent.png")), OK, "save native portrait detail")
