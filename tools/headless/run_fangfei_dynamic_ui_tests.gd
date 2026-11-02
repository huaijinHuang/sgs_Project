extends "res://tools/headless/run_fairy_ui_tests.gd"
const Dynamic = preload("res://src/presentation/ui/hero_dynamic_effect.gd")
const Settings = preload("res://src/presentation/ui/ui_session.gd")
const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	output = "res://.local/FangfeiEffects"
	capture = OS.get_cmdline_user_args().has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.model.set_hero_dynamics_enabled(true, false)
	ctx.begin_suite("fangfei_player_dynamic_effect")
	for seats in [5, 8]:
		await _real_card(seats)
	await _real_skill()
	_negative_events()
	await _toggle_and_lifecycle()
	await AudioCleanup.dispose_screen(self, screen)
	var file := FileAccess.open(output + "/dynamic-results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("芳菲仙子玩家动态特效", "真实出牌、技能、开关和生命周期", "run_fangfei_dynamic_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _dynamic_match(seats: int, hero_seat: int = 1) -> RefCounted:
	screen.model.start(20261102 + seats, seats, "normal", [{"seat_id": hero_seat, "hero_id": "fangfei_xianzi"}])
	var session: RefCounted = screen.model.runner.session
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": range(1, seats + 1)}
	session.state.turn.turn_seat_id = 1
	session.state.turn.phase = Enums.Phase.PLAY
	Fixture.give(session, 1, [Fixture.C_SHA_BLACK, Fixture.C_WUZHONG])
	var play: RefCounted = load("res://src/rules/turns/play_frame.gd").new()
	play.local["seat_id"] = 1
	session.kernel.push_frame(play)
	session.advance()
	screen._reset_plays()
	screen._show_page("table")
	screen._refresh(true)
	screen._sync_plays()
	screen.play_queue.clear()
	return session

func _drain_dynamic() -> void:
	while not screen.play_queue.is_empty(): screen._show_play(screen.play_queue.pop_front())

func _real_card(seats: int) -> void:
	ctx.begin_test("%d seats own real basic card, no duplicate or historical replay" % seats)
	var session := _dynamic_match(seats)
	var count: int = screen.hero_dynamic_effect.presentation_count
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "real Slash accepted")
	session.advance()
	screen._refresh(true)
	screen._sync_plays()
	ctx.check(screen.play_queue.any(func(p: Dictionary): return p.get("dynamic", "") == "基本牌"), "public used-card queues cut-in")
	_drain_dynamic()
	ctx.eq(screen.hero_dynamic_effect.presentation_count, count + 1, "one cut-in for real use")
	ctx.check(screen.hero_dynamic_effect.player.stream != null, "video resource loads")
	ctx.check(screen.hero_dynamic_effect.player.is_playing(), "native video starts")
	ctx.eq(screen.hero_dynamic_effect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "overlay cannot intercept target or card input")
	var before := Full.summaries(session)
	screen.hero_dynamic_effect.advance(0.5)
	await create_timer(0.4).timeout
	await _capture("dynamic_%d_seats" % seats)
	ctx.check(screen.hero_dynamic_effect.player.get_video_texture() != null, "video produces texture")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		ctx.eq(screen.hero_dynamic_effect.get_rect(), Rect2(Vector2.ZERO, screen.size), "effect covers viewport after resize")
		ctx.eq(screen.hero_dynamic_effect.player.size, screen.size, "video has no outside margins")
		ctx.eq(screen.hero_dynamic_effect.get_child_count(), 1, "scene has no frame or caption strip")
		await _capture("fullscreen_%d_seats_%dx%d" % [seats, dimensions.x, dimensions.y])
	root.size = Vector2i(1440, 900)
	await process_frame
	screen._layout()
	ctx.eq(Full.summaries(session), before, "video leaves rules and RNG unchanged")
	screen._sync_plays()
	ctx.check(screen.play_queue.is_empty(), "refresh cannot repeat event")
	screen.hero_dynamic_effect.present("仙灵", screen._dynamic_effect_rect())
	ctx.eq(screen.hero_dynamic_effect.presentation_count, count + 1, "rapid triggers share active clip")
	screen.hero_dynamic_effect.advance(4.0)
	ctx.check(not screen.hero_dynamic_effect.visible, "cut-in expires")
	ctx.check(screen.model.save().get("ok", false), "save pending real resolution")
	screen._load_game()
	screen._sync_plays()
	ctx.check(not screen.play_queue.any(func(p: Dictionary): return p.has("dynamic")), "load skips historical dynamic effects")
	ctx.end_test()

func _real_skill() -> void:
	ctx.begin_test("own real Zunya and Xianling skill events")
	var session := _dynamic_match(5)
	session.state.frames.clear()
	session.state.pending_request = null
	session.kernel.fairy.push(session.kernel, "zunya", 1, [1])
	session.advance()
	var view := Observe.build(session.kernel, 1)
	ctx.check(session.submit_decision(1, Codec.encode(view.pending_request, {"option": "发动尊雅"})).accepted, "real skill choice accepted")
	session.advance()
	screen._refresh(true)
	screen._sync_plays()
	ctx.check(screen.play_queue.any(func(p: Dictionary): return p.get("dynamic", "") == "尊雅"), "settled Zunya queues cut-in")
	_drain_dynamic()
	screen.hero_dynamic_effect.clear_effect()
	session.state.frames.clear()
	session.state.pending_request = null
	session.kernel.fairy.push(session.kernel, "xianling", 1, [], {"cost": 1})
	session.advance()
	screen._refresh(true)
	screen._sync_plays()
	ctx.check(screen.play_queue.any(func(p: Dictionary): return p.get("dynamic", "") == "仙灵" and p.has("face")), "virtual trick from Xianling queues one cut-in with card")
	_drain_dynamic()
	ctx.end_test()

func _negative_events() -> void:
	ctx.begin_test("only player's fairy basics and five skills are eligible")
	var own := {"players": [{"seat_id": 1, "hero_id": "fangfei_xianzi"}, {"seat_id": 2, "hero_id": "fangfei_xianzi"}]}
	for type in ["CARD_USED", "CARD_RESPONDED"]:
		for id in ["sha", "huosha", "leisha", "shan", "tao", "jiu"]:
			ctx.check(Dynamic.event_caption({"type": type, "payload": {"seat_id": 1, "definition_id": id}}, own, screen.card_rules) != "", "own basic eligible: " + type + id)
		for id in ["wuzhongshengyou", "wuxiekeji", "zhugeliannu", "liuli_baiyuji"]:
			ctx.eq(Dynamic.event_caption({"type": type, "payload": {"seat_id": 1, "definition_id": id}}, own, screen.card_rules), "", "non-basic excluded: " + id)
	ctx.eq(Dynamic.event_caption({"type": "CARD_USED", "payload": {"seat_id": 2, "definition_id": "sha"}}, own, screen.card_rules), "", "AI fairy excluded")
	ctx.eq(Dynamic.event_caption({"type": "CARD_USED", "payload": {"seat_id": 1, "definition_id": "sha"}}, {"players": [{"seat_id": 1, "hero_id": "longgong"}]}, screen.card_rules), "", "other own hero excluded")
	for action in ["zunya_activated", "fanghua_resolved", "fairy_effect_prevented"]:
		ctx.check(Dynamic.event_caption({"type": "PHASE_ACTION", "payload": {"seat_id": 1, "action": action}}, own, screen.card_rules) != "", "fairy skill effect eligible: " + action)
		ctx.eq(Dynamic.event_caption({"type": "PHASE_ACTION", "payload": {"seat_id": 2, "action": action}}, own, screen.card_rules), "", "AI skill excluded: " + action)
	ctx.eq(Dynamic.event_caption({"type": "ZONE_MOVE", "payload": {"seat_id": 1, "target_owner": 1, "reason": "lianbu"}}, own, screen.card_rules), "莲步", "Lianbu gain eligible")
	ctx.end_test()

func _toggle_and_lifecycle() -> void:
	ctx.begin_test("persistent pool toggle, disable, autoplay, modal and exit cleanup")
	var had := FileAccess.file_exists(Settings.SETTINGS_PATH)
	var saved := FileAccess.get_file_as_string(Settings.SETTINGS_PATH) if had else ""
	screen._show_page("pool")
	await process_frame
	var toggle: CheckButton = screen.page_root.get_node("HeroDynamicsToggle")
	await _tap(toggle)
	ctx.check(not screen.model.hero_dynamics_enabled, "real pool toggle disables")
	ctx.check(not Settings.new().hero_dynamics_enabled, "disabled preference survives model reload")
	await _capture("dynamic_pool_toggle")
	await _tap(toggle)
	ctx.check(Settings.new().hero_dynamics_enabled, "enabled preference survives model reload")
	var session := _dynamic_match(5)
	screen.model.set_hero_dynamics_enabled(false, false)
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "basic use succeeds with effects off")
	session.advance()
	screen._refresh(true)
	screen._sync_plays()
	ctx.check(not screen.play_queue.any(func(p: Dictionary): return p.has("dynamic")), "off prevents queued dynamic")
	screen.model.set_hero_dynamics_enabled(true, false)
	screen.hero_dynamic_effect.present("芳华", screen._dynamic_effect_rect())
	screen.hero_dynamic_effect.advance(0.5, true)
	ctx.eq(screen.hero_dynamic_effect.age, 0.0, "modal pause retains age")
	ctx.check(screen.hero_dynamic_effect.player.paused, "modal pauses decoder")
	screen.hero_dynamic_effect.advance(0.5, false)
	ctx.check(not screen.hero_dynamic_effect.player.paused, "closing modal resumes decoder")
	screen.model.autoplay = true
	screen._show_play({"seq": 999999, "dynamic": "仙灵"})
	var count: int = screen.hero_dynamic_effect.presentation_count
	screen._process(0.0)
	ctx.check(not screen.hero_dynamic_effect.playing, "player autoplay clears cut-in")
	ctx.eq(screen.hero_dynamic_effect.presentation_count, count, "autoplay cannot trigger")
	screen.model.autoplay = false
	screen.hero_dynamic_effect.present("芳华", screen._dynamic_effect_rect())
	screen._show_page("lobby")
	ctx.check(not screen.hero_dynamic_effect.visible and screen.hero_dynamic_effect.player.stream == null, "exit hides clip and releases stream")
	if had:
		var file := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(saved)
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.SETTINGS_PATH))
	ctx.end_test()
