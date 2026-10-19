extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
const Play = preload("res://src/rules/turns/play_frame.gd")
const Enums = preload("res://src/data/f2_enums.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/SlashAvailability"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("slash_availability_ui")
	for seats in [5, 8]: await _availability(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("杀置灰原因与攻击范围回归", "芳菲仙子、气墙与真实控件鼠标输入", "run_slash_availability_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _availability(seats: int) -> void:
	ctx.begin_test("%d seats no targets, equip weapon, use Slash and exhaust quota" % seats)
	screen.model.close()
	screen.model.start(20261016, seats)
	var session: RefCounted = Fixture.new_session(20261016, seats, StringName("classic_identity_%d" % seats), {
		"original_heroes": [{"seat_id": 1, "hero_id": "fangfei_xianzi"}, {"seat_id": 2, "hero_id": "longgong"}, {"seat_id": seats, "hero_id": "jiantian_tazhu"}]
	})
	ctx.check(session.started, "formal heroes start")
	screen.model.runner.attach(session)
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": []}
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var slashes: Array = [Fixture.C_SHA_RED, Fixture.C_SHA_BLACK, Fixture.card_ids_of(&"huosha")[0], Fixture.card_ids_of(&"leisha")[0]]
	ctx.check(Fixture.give(session, 1, slashes + [Fixture.C_EQ_QINGGANG]), "four Slashes and range-two weapon")
	var play := Play.new()
	play.local["seat_id"] = 1
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	ctx.eq(session.kernel.slash_used_this_turn(), 0, "no Slash used")
	ctx.eq(session.kernel.rules_query().attack_range_of_seat(1), 1, "unarmed range is one")
	for seat in [2, seats]: ctx.eq(session.kernel.rules_query().distance_between(1, seat), 2, "adjacent Tianting role has Qiqiang distance two")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		for id in slashes:
			var button := _hand(id)
			ctx.check(button != null and button.disabled, "no-target Slash is grey")
			if button == null: continue
			ctx.eq(button.get_node("CardState").text, "无攻击目标", "visible card reason")
			ctx.check(button.tooltip_text.contains("气墙"), "tooltip explains distance skills")
		ctx.check(screen.hand_root.get_node("HandHint").text.contains("无攻击目标"), "hand hint explains grey cards")
		await _capture("no_targets_%d_%dx%d" % [seats, dimensions.x, dimensions.y])
	root.size = Vector2i(1440, 900)
	await process_frame
	screen._layout()
	await _click(_hand(Fixture.C_EQ_QINGGANG))
	await _click(screen.action_root.get_node("Confirm"))
	_drive_to_play(session)
	screen._refresh(true)
	for id in slashes: ctx.check(not _hand(id).disabled, "equipping weapon enables Slash")
	var before: int = session.store.player(3).health
	await _click(_hand(Fixture.C_SHA_RED))
	await _click(_hero(3))
	await _click(screen.action_root.get_node("Confirm"))
	ctx.check(_wait_for(session, "jiantian_mingbai"), "tower owner gets normal Mingbai choice")
	ctx.check(session.submit_decision(seats, Codec.encode(Observe.build(session.kernel, seats).pending_request, {"option": "pass"})).accepted, "tower owner declines Mingbai")
	ctx.check(_wait_for(session, "slash_target_response"), "actual Slash asks target for Dodge")
	ctx.check(Fixture.cards_request(session, 3, []).accepted, "target declines Dodge")
	_drive_to_play(session)
	screen._refresh(true)
	ctx.eq(session.store.player(3).health, before - 1, "actual Slash deals one damage")
	ctx.eq(session.kernel.slash_used_this_turn(), 1, "actual use consumes one quota")
	for id in slashes.slice(1):
		var button := _hand(id)
		ctx.check(button.disabled, "second Slash is grey")
		ctx.eq(button.get_node("CardState").text, "次数已用尽", "quota gets a distinct reason")
		ctx.check(button.tooltip_text.contains("已使用1次杀"), "quota tooltip has actual count")
	await _capture("quota_used_%d" % seats)
	# The same grey button changes reason when the authoritative quota changes.
	var retained := _hand(Fixture.C_SHA_BLACK)
	ctx.check(Fixture.move_to_zone(session, Fixture.C_EQ_QINGGANG, &"zone:discard_pile").ok, "remove range weapon")
	session.state.turn.begin_turn(1, 2)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	session.state.pending_request = null
	play.step_cursor = 1
	session.advance()
	screen._refresh(true)
	ctx.check(_hand(Fixture.C_SHA_BLACK) == retained, "existing card control retained")
	ctx.eq(retained.get_node("CardState").text, "无攻击目标", "grey reason refreshes even when disabled stays true")
	ctx.check(not retained.tooltip_text.contains("已使用1次杀"), "quota tooltip expires")
	ctx.end_test()
