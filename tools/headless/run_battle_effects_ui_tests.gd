extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
const Effects = preload("res://src/presentation/ui/battle_effects.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Settings = preload("res://src/presentation/ui/ui_session.gd")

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
	screen.model.slot = output + "/slot.json"
	screen.model.set_effects_enabled(true, false)
	screen.battle_effects.set_enabled(true)
	ctx.begin_suite("battle_effects_public_events")
	for seats in [5, 8]:
		await _slash_path(seats, false)
		await _slash_path(seats, true)
		await _element_damage_and_heal(seats)
		await _art_gallery(seats)
	await _settings_and_lifecycle()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("云庭兵锋：真实出牌、公开结算与美术预览", "UI art and event-driven effects", "run_battle_effects_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	# Let the audio thread consume stop commands before tearing down SceneTree.
	screen.ui_audio.reset()
	await create_timer(0.06).timeout
	root.remove_child(screen)
	screen.queue_free()
	await process_frame
	quit(0 if ctx.all_passed() else 1)

func _slash_path(seats: int, dodge: bool) -> void:
	ctx.begin_test("%d seats real mouse slash, dodge=%s" % [seats, dodge])
	var session := _start(seats, Fixture.C_SHA_BLACK)
	ctx.check(Fixture.advance_to_play(session), "reach real play request")
	screen._refresh(true)
	await _click(_hand(Fixture.C_SHA_BLACK))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, "确认出牌"))
	ctx.check(_wait_for(session, "slash_target_response"), "target can respond before damage")
	screen._refresh(true)
	screen._sync_plays()
	ctx.check(screen.play_queue.any(func(play: Dictionary): return play.has("face") and int(play.face.card_id) == Fixture.C_SHA_BLACK), "real public use queues flight")
	_drain_display()
	ctx.check(not screen.battle_effects.active.any(func(effect: Dictionary): return effect.kind == "feedback"), "use alone cannot assert damage")
	var hp: int = session.store.player(2).health
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHAN_HEART] if dodge else []).accepted, "target submits legal response")
	_drive_to_play(session)
	screen._refresh(true)
	screen._sync_plays()
	var health_plays: Array = screen.play_queue.filter(func(play: Dictionary): return play.has("feedback"))
	ctx.eq(health_plays.size(), 0 if dodge else 1, "only actual damage queues floating number")
	ctx.eq(session.store.player(2).health, hp if dodge else hp - 1, "real result matches damage feedback")
	_drain_display()
	var before := Full.summaries(session)
	screen.battle_effects.advance(0.28)
	await _capture("slash%d_%s" % [seats, "dodged" if dodge else "damage"])
	screen._sync_plays()
	ctx.check(screen.play_queue.is_empty(), "repeated sync does not duplicate effects")
	screen.battle_effects.advance(1.2)
	ctx.check(screen.battle_effects.active.is_empty(), "ephemeral effects expire")
	ctx.eq(Full.summaries(session), before, "animation cannot mutate rules or RNG")
	ctx.end_test()

func _element_damage_and_heal(seats: int) -> void:
	ctx.begin_test("%d seats actual fire, thunder and recovery events" % seats)
	var session := _start(seats, Fixture.C_TAO_HEART)
	ctx.check(Fixture.give(session, 1, [Fixture.C_TAO_HEART]), "give own Tao after opponent setup")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	screen._sync_plays()
	screen.play_queue.clear()
	for attribute in [Cards.DamageAttribute.FIRE, Cards.DamageAttribute.THUNDER]:
		Fixture.deal_damage(session, 2, 1, 1, attribute)
		_drive_to_play(session)
		screen._refresh(true)
		screen._sync_plays()
		var feedbacks: Array = screen.play_queue.filter(func(play: Dictionary): return play.has("feedback"))
		ctx.eq(feedbacks.size(), 1, "one positive settled damage")
		if not feedbacks.is_empty(): ctx.eq(int(feedbacks[0].feedback.attribute), attribute, "public damage attribute retained")
		_drain_display()
		screen.battle_effects.advance(0.23)
		await _capture("element%d_%s" % [seats, "fire" if attribute == Cards.DamageAttribute.FIRE else "thunder"])
		screen.battle_effects.clear_effects()
	var hp: int = session.store.player(1).health
	await _click(_hand(Fixture.C_TAO_HEART))
	await _click(_button_text(screen.action_root, "确认出牌"))
	_drive_to_play(session)
	screen._refresh(true)
	screen._sync_plays()
	var recovery: Array = screen.play_queue.filter(func(play: Dictionary): return play.has("feedback") and play.recovery)
	ctx.eq(recovery.size(), 1, "real Tao queues one recovery")
	ctx.eq(session.store.player(1).health, hp + 1, "real Tao heals")
	_drain_display()
	screen.battle_effects.advance(0.23)
	await _capture("element%d_heal" % seats)
	for id in session.zones.cards_in(session.store.player(2).hand_zone_id): ctx.check(not screen.faces.has(id), "opponent hand stays hidden")
	ctx.check(screen.model.save().ok, "save after real damage and healing")
	var before := Full.summaries(session)
	screen._load_game()
	screen.set_process(false)
	screen._sync_plays()
	ctx.check(not screen.play_queue.any(func(play: Dictionary): return play.has("feedback")), "load skips actual historical health events")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "restoring visuals preserves saved rules")
	ctx.end_test()

func _art_gallery(seats: int) -> void:
	ctx.begin_test("%d seats art gallery and small viewport" % seats)
	var fire := int(Fixture.card_ids_of(&"huosha")[0])
	var session := _start(seats, fire)
	var ids := [Fixture.C_SHA_BLACK, int(Fixture.card_ids_of(&"leisha")[0]), Fixture.C_WUZHONG, Fixture.C_TIESUO, Fixture.C_TAO_HEART]
	ctx.check(Fixture.give(session, 1, ids), "give six distinct visible own cards")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		screen.backdrop.set_background(null)
		await _capture("table%d_%dx%d" % [seats, dimensions.x, dimensions.y])
		# Explicit art-only preview; real rule events are separately covered above.
		for definition in ["huosha", "leisha", "tiesuolianhuan", "wuxiekeji"]:
			screen._reset_plays()
			var id := int(Fixture.card_ids_of(StringName(definition))[0])
			screen._show_play({"face": Observe.card_face(session.kernel, id), "seat": 1, "targets": [2], "seq": 1})
			screen.position_recent_cards(false)
			screen.battle_effects.advance(0.34)
			ctx.eq(screen.battle_effects.mouse_filter, Control.MOUSE_FILTER_IGNORE, "effects never intercept target selection")
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.recent_cards[-1].node.get_global_rect()), "played paper card fits screen")
			await _capture("preview%d_%s_%dx%d" % [seats, definition, dimensions.x, dimensions.y])
	ctx.eq(Full.summaries(session), before, "gallery and resizing preserve state and RNG")
	if seats == 8 and capture: await _animated_preview(session)
	ctx.end_test()

func _animated_preview(session: RefCounted) -> void:
	root.size = Vector2i(1440, 900)
	await process_frame
	screen._layout()
	screen.set_process(false)
	screen.backdrop.set_background(null)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output + "/frames"))
	for definition in ["sha", "huosha", "leisha", "tao"]:
		screen._reset_plays()
		var id := int(Fixture.card_ids_of(StringName(definition))[0])
		screen._show_play({"face": Observe.card_face(session.kernel, id), "seat": 1, "targets": [2], "seq": 1})
		for frame in range(20):
			# Drive the production frame update while QA keeps AI input paused.
			screen._process(0.05)
			await _capture("frames/%s_%02d" % [definition, frame])
		screen.battle_effects.advance(1.0)

func _settings_and_lifecycle() -> void:
	ctx.begin_test("settings persistence, pause, reset and reduced effects")
	screen.battle_effects.feedback("heal", screen.seat_centers[1], 1, true)
	var had_settings := FileAccess.file_exists(Settings.SETTINGS_PATH)
	var old := FileAccess.get_file_as_string(Settings.SETTINGS_PATH) if had_settings else ""
	screen.modal_tab = "effects"
	screen._open_modal("settings")
	await process_frame
	var toggle: CheckButton = screen.modal_content.get_node("BattleEffectsToggle")
	ctx.check(screen.dialog_box.get_global_rect().encloses(toggle.get_global_rect()), "setting fits modal")
	await _capture("effects_settings")
	var before_age: float = screen.battle_effects.active[0].age
	screen._process(0.25)
	ctx.eq(screen.battle_effects.active[0].age, before_age, "settings pause animation")
	toggle.button_pressed = false
	ctx.check(not screen.model.effects_enabled and screen.battle_effects.active.is_empty(), "switch clears current effects")
	var loaded := Settings.new()
	ctx.check(not loaded.effects_enabled, "switch persists on restart")
	loaded.set_speed(4)
	ctx.check(not Settings.new().effects_enabled, "speed save preserves effects preference")
	screen.battle_effects.feedback("fire", Vector2(100, 100), 1, false)
	ctx.check(screen.battle_effects.active.is_empty(), "disabled effects cannot enqueue new drawings")
	screen._close_modal()
	screen.model.set_effects_enabled(true, false)
	screen.battle_effects.set_enabled(true)
	for index in range(30): screen.battle_effects.feedback("heal", Vector2(100, 100), 1, true)
	ctx.check(screen.battle_effects.active.size() <= Effects.MAX_EFFECTS, "fast playback has bounded effects")
	ctx.check(screen.model.save().ok, "save real session with transient overlay")
	screen._load_game()
	screen.set_process(false)
	ctx.check(screen.battle_effects.active.is_empty(), "loading clears overlay")
	screen._sync_plays()
	ctx.check(not screen.play_queue.any(func(play: Dictionary): return play.has("feedback")), "load does not replay historical health feedback")
	screen._reset_plays()
	ctx.check(screen.battle_effects.active.is_empty(), "new game and load reset stale effects")
	screen.battle_effects.feedback("heal", Vector2(100, 100), 1, true)
	screen._show_page("lobby")
	ctx.check(screen.battle_effects.active.is_empty() and not screen.battle_effects.visible, "leaving table clears and hides overlay")
	if had_settings:
		var file := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
		file.store_string(old)
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.SETTINGS_PATH))
	ctx.end_test()

func _drain_display() -> void:
	while not screen.play_queue.is_empty(): screen._show_play(screen.play_queue.pop_front())
	screen.position_recent_cards(false)
