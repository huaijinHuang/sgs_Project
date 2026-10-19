extends "res://tools/headless/run_fairy_zunya_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/XianlingFinish/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("first_round_real_harvest_finish")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		for zunya in [false, true]:
			for upgraded in [false, true]: await _first_round(zunya, upgraded)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("首轮仙灵等级与实际结束阶段", "真实选将、三四花色等级提示、仙灵按钮及等级日志、结束出牌和弃牌控件；有无尊雅", "run_fairy_finish_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _first_round(zunya: bool, upgraded: bool) -> void:
	ctx.begin_test("first-round harvest finish level=%d zunya=%s %dx%d" % [2 if upgraded else 1, zunya, root.size.x, root.size.y])
	ctx.check(_prepare_sampled_hero("fangfei_xianzi", 5, 20261014, true), "fairy lord sampled")
	screen._show_page("select")
	await process_frame
	await _tap(screen.hero_buttons.fangfei_xianzi)
	await _tap(screen.confirm_hero_button)
	var session: RefCounted = screen.model.runner.session
	var deck: RefCounted = session.store.zone(session.kernel.zone_main_deck())
	var top: Array = []
	for suit in ([0, 1, 2, 3, 0] if upgraded else [0, 1, 2, 0, 1]):
		for id in deck.card_ids:
			if session.store.card(id).suit == suit and not top.has(id): top.append(id); break
	deck.card_ids.assign(top + Array(deck.card_ids).filter(func(id: int): return not top.has(id)))
	for _i in range(100):
		session.advance()
		screen._refresh(true)
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION and request.seat_id == 1: break
		_clear_animations()
		screen._refresh(true)
		match str(request.context.get("reason", "")):
			"fairy_fanghua": await _choose_option("发动芳华")
			"fairy_fanghua_reveal": await _tap(screen.fairy_choice_panel.get_node("ConfirmFanghua"))
			"fairy_zunya": await _choose_option("发动尊雅" if zunya else "pass")
			_: await _choose_option("pass")
	ctx.eq(session.state.story_runtime.round, 1, "actual first round")
	ctx.eq(session.store.player(1).hero_runtime.xianling_level, 2 if upgraded else 1, "only four suits upgrade the actual skill")
	ctx.eq(session.store.player(1).hero_runtime.zunya_used, zunya, "requested protection branch exercised")
	_clear_animations()
	screen._refresh(true)
	await process_frame
	var button: Button
	for child in screen.own_root.get_node("SkillStrip").get_children():
		if child is Button and child.text.contains("五谷丰登"): button = child; break
	ctx.check(button != null, "five-grain skill control exists")
	if button == null: ctx.end_test(); return
	var grade := "二级仙灵" if upgraded else "一级仙灵"
	ctx.check(button.text.contains(grade), "actual level directly visible on skill button")
	ctx.check(button.tooltip_text.contains("结束阶段追加摸牌"), "reward boundary explained in tooltip")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(button.get_global_rect()), "two-line graded button fits viewport")
	await _capture("first_round_skill_level_%d_zunya_%s_%dx%d" % [2 if upgraded else 1, zunya, root.size.x, root.size.y])
	await _tap(button)
	await _tap(screen.action_root.get_node("Confirm"))
	for _i in range(200):
		session.advance()
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION and request.seat_id == 1: break
		var view := Observe.build(session.kernel, request.seat_id)
		var payload := {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)}
		ctx.check(session.submit_decision(request.seat_id, Codec.encode(view.pending_request, payload)).accepted, "opponent harvest/nullify fixture response")
	var gains := 5
	ctx.eq(Fixture.actions(session, "harvest_gained").size(), gains, "own harvest pick resolves with or without zunya")
	var reward := gains if upgraded else 0
	ctx.eq(session.store.player(1).hero_runtime.bonus.size(), reward, "only actual level two records finish rewards")
	screen._refresh(true)
	var uses: Array = screen.model.events.filter(func(event: Dictionary): return event.type == "CARD_USED" and event.payload.get("skill_id", "") == "xianling")
	ctx.eq(uses.size(), 1, "one public virtual skill use recorded")
	if uses.size() == 1:
		ctx.eq(uses[0].payload.xianling_level, 2 if upgraded else 1, "public event retains level at use time")
		ctx.check(screen._event_line(uses[0]).contains(grade), "battle log identifies actual grade")
	_clear_animations()
	screen._refresh(true)
	await _tap(screen.action_root.get_node("Pass"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "discard_phase", "ending play enters actual discard phase")
	var chosen: Array = session.state.pending_request.card_candidates.slice(0, session.state.pending_request.min_count)
	for id in chosen:
		var card: Button
		for child in screen.hand_scroll.get_child(0).get_children():
			if child is Button and int(child.get_meta("card_id", -1)) == id: card = child; break
		ctx.check(card != null, "discard hand control exists")
		if card == null: continue
		screen.hand_scroll.ensure_control_visible(card)
		await process_frame
		await _tap(card)
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	var draws: Array = Fixture.events(session, &"CARDS_DRAWN").filter(func(event: Dictionary): return event.get("reason", "") == "xianling_finish_draw")
	ctx.eq(draws.size(), reward, "finish draws match actual grade")
	ctx.eq(session.store.player(1).hero_runtime.bonus, [], "reward queue consumed once")
	ctx.eq(session.kernel.hand_count(1), int(session.store.player(1).health) + reward, "actual reward added after mandatory discard")
	ctx.eq(screen.obs.own_hand.size(), session.kernel.hand_count(1), "visible hand reflects finish reward")
	ctx.eq(screen.hand_root.get_child(0).text, "你的手牌 · %d" % session.kernel.hand_count(1), "visible hand counter reflects reward")
	await _capture("first_round_finish_level_%d_zunya_%s_%dx%d" % [2 if upgraded else 1, zunya, root.size.x, root.size.y])
	ctx.end_test()
