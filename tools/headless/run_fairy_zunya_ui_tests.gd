extends "res://tools/headless/run_fairy_equipment_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/ZunyaSelfSkills/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("zunya_own_skill_actual_controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		ctx.check(_prepare_sampled_hero("fangfei_xianzi", 5, 20261014, true), "sample fairy as lord")
		screen._show_page("select")
		await process_frame
		await _tap(screen.hero_buttons.fangfei_xianzi)
		await _tap(screen.confirm_hero_button)
		await _zunya_controls()
		await _qi_option_controls()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("芳菲仙子技能与选项回归", "点击尊雅、芳华、莲步、仙灵及净魂仙气的真实控件，并检查存读档", "run_fairy_zunya_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _choose_option(value: String, expected_caption: String = "") -> void:
	await process_frame
	var index: int = screen.obs.get("pending_request", {}).get("options", []).find(value)
	var buttons: Array = screen.choices_root.find_children("*", "Button", true, false)
	ctx.check(index >= 0 and index < buttons.size(), "option control exists " + value)
	if index < 0 or index >= buttons.size(): return
	var button: Button = buttons[index]
	ctx.check(button.is_visible_in_tree(), "option visible " + value)
	ctx.eq(button.text.trim_prefix("✓ "), expected_caption if not expected_caption.is_empty() else screen._option_text(value), "option has current rendered label")
	var ancestor: Node = button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer: ancestor.ensure_control_visible(button)
		ancestor = ancestor.get_parent()
	await _tap(button)
	await _tap(screen.action_root.get_node("Confirm"))

func _zunya_controls() -> void:
	ctx.begin_test("zunya preserves own skills %dx%d" % [root.size.x, root.size.y])
	var session: RefCounted = screen.model.runner.session
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": session.state.alive_seat_id_list()}
	session.store.player(1).hero_runtime.zunya_used = false
	session.store.player(1).hero_runtime.zunya_round = 0
	session.store.player(1).health = 2
	_clear_animations()
	var hand: Array = session.zones.cards_in(session.store.player(1).hand_zone_id)
	if not hand.is_empty():
		ctx.check(session.zones.move_cards(session.zones.make_request(session.store.player(1).hand_zone_id, session.kernel.zone_main_deck(), hand, &"zunya_ui_fixture")).ok, "empty fixture hand")
	session.kernel.fairy.push(session.kernel, "zunya", 1, [1])
	session.advance()
	screen._refresh(true)
	await _choose_option("发动尊雅", "发动尊雅")
	session.advance()
	ctx.check(session.store.player(1).hero_runtime.zunya_used, "actual click activates limited skill")
	ctx.eq(session.store.player(1).hero_runtime.zunya_round, 2, "this round protected")
	var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
	var top: Array = []
	for suit in [0, 1, 2, 3, 0]:
		for id in deck.card_ids:
			if session.store.card(id).suit == suit and not top.has(id): top.append(id); break
	deck.card_ids.assign(top + Array(deck.card_ids).filter(func(id: int): return not top.has(id)))
	session.kernel.fairy.push(session.kernel, "fanghua", 1, [1])
	session.advance()
	screen._refresh(true)
	await _choose_option("发动芳华", "发动芳华")
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "fairy_fanghua_reveal", "own preparation skill remains reachable")
	if screen.fairy_choice_panel == null:
		ctx.end_test()
		return
	ctx.eq(screen.fairy_choice_panel.get_node("PrivateCards").get_child_count(), 5, "private cards displayed")
	ctx.check(screen.own_root.get_node("Seat1").tooltip_text.contains("尊雅"), "protection remains active during own skill")
	ctx.check(screen.model.save().get("ok", false), "save protected pending skill")
	var before := Full.summaries(session)
	screen._load_game()
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "protected pending skill restores identically")
	await _capture("zunya_fanghua_reveal_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.fairy_choice_panel.get_node("ConfirmFanghua"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.kernel.hand_count(1), 10, "actual confirm obtains five cards and draws five")
	ctx.eq(session.store.player(1).health, 3, "own skill heals through zunya")
	ctx.eq(session.store.player(1).hero_runtime.energy, 4, "own skill restores energy")
	ctx.eq(session.store.player(1).hero_runtime.xianling_level, 2, "own skill upgrades")
	_clear_animations()
	session.kernel.fairy.push(session.kernel, "lianbu", 1, [1])
	session.advance()
	screen._refresh(true)
	await _choose_option("获得无懈可击", "获得一张无懈可击")
	session.advance()
	ctx.eq(session.kernel.hand_count(1), 11, "own lotus skill acquisition works")
	_clear_animations()
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	await process_frame
	var button: Button
	for child in screen.own_root.get_node("SkillStrip").get_children():
		if child is Button and child.text.contains("无中生有"): button = child; break
	ctx.check(button != null, "own fairy action available")
	if button != null:
		await _tap(button)
		await _tap(screen.action_root.get_node("Confirm"))
		_settle_to_play(session)
		screen._refresh(true)
		ctx.eq(session.store.player(1).hero_runtime.energy, 3, "actual own skill executes and pays energy")
		ctx.eq(session.kernel.hand_count(1), 13, "own virtual draw resolves through zunya")
		await _capture("zunya_own_skills_resolved_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _qi_option_controls() -> void:
	ctx.begin_test("qi prompts identify each zone and state %dx%d" % [root.size.x, root.size.y])
	var session: RefCounted = screen.model.runner.session
	session.state.frames.clear()
	session.state.pending_request = null
	if session.store.card(10001).current_zone_id != session.store.player(1).hand_zone_id:
		ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 1, [10001], &"qi_ui_fixture"), "give qi to the observer")
	session.kernel.set_chained(1, true)
	session.kernel.set_flipped(1, true)
	session.kernel.fairy.push(session.kernel, "qi_offer", 1, [1])
	session.advance()
	_clear_animations()
	screen._refresh(true)
	await _choose_option("使用净魂仙气", "使用净魂仙气")
	var clear_captions := {"手牌区": "弃置所有手牌", "装备区": "弃置所有装备牌", "宝物区": "弃置所有宝物牌", "判定区": "弃置所有判定牌"}
	for zone: String in clear_captions:
		session.advance()
		_clear_animations()
		screen._refresh(true)
		var buttons: Array = screen.choices_root.find_children("*", "Button", true, false)
		ctx.eq(buttons.size(), 2, "two rendered choices for " + zone)
		if buttons.size() == 2:
			ctx.eq(buttons[0].text, clear_captions[zone], "clear choice explains which cards are discarded")
		await _choose_option("保留" + zone, "保留" + zone)
	session.advance()
	_clear_animations()
	screen._refresh(true)
	await _choose_option("消除横置与翻面", "解除横置并翻回正面")
	session.advance()
	ctx.check(not session.store.player(1).has_flag(Enums.StateFlag.CHAINED), "selected option removes chained state")
	ctx.check(not session.store.player(1).has_flag(Enums.StateFlag.FLIPPED), "selected option flips the player face up")
	ctx.end_test()
