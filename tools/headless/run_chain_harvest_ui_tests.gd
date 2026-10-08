extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Harvest = preload("res://tests/unit/test_f4a_harvest_pool.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Cards = preload("res://src/data/card_enums.gd")
var ctx: RefCounted = Context.new()
var screen: Control
var output: String
var capture: bool = false

func _initialize() -> void:
	call_deferred("_run")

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
	ctx.begin_suite("chain_harvest_ui")
	for seats in [5, 8]:
		ctx.begin_test("%d seats real iron-chain state lifecycle" % seats)
		_start(seats)
		var session: RefCounted = screen.model.runner.session
		var second_chain := int(Fixture.card_ids_of(&"tiesuolianhuan")[1])
		ctx.check(Fixture.give(session, 1, [Fixture.C_TIESUO, second_chain]), "give two chain cards")
		ctx.check(Fixture.advance_to_play(session), "reach play request")
		ctx.check(Fixture.use_card(session, 1, Fixture.C_TIESUO, [1, 2]).accepted, "chain self and opponent")
		_settle_to_play(session)
		screen._refresh(true)
		ctx.check(screen.own_root.get_node("Seat1").has_node("ChainOverlay"), "own hero bound")
		ctx.check(screen.table_root.get_node("Seat2").has_node("ChainOverlay"), "opponent hero bound")
		ctx.check(not screen.table_root.get_node("Seat3").has_node("ChainOverlay"), "unaffected hero has no chain")
		var before := Full.summaries(session)
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.set_process(false)
			ctx.check(screen.table_root.get_node("Seat2").has_node("ChainOverlay"), "chain persists across resize and refresh")
			ctx.eq(screen.table_root.get_node("Seat2/ChainOverlay").mouse_filter, Control.MOUSE_FILTER_IGNORE, "chain does not block target input")
			await _capture("chain%d_%dx%d" % [seats, dimensions.x, dimensions.y])
		ctx.eq(Full.summaries(session), before, "drawing never mutates rules")
		ctx.check(Fixture.use_card(session, 1, second_chain, [2]).accepted, "second chain resets opponent")
		_settle_to_play(session)
		screen._refresh(true)
		ctx.check(not screen.table_root.get_node("Seat2").has_node("ChainOverlay"), "reset by chain removes decoration")
		ctx.check(screen.own_root.get_node("Seat1").has_node("ChainOverlay"), "other chain remains")
		Fixture.deal_damage(session, 2, 1, 1, Cards.DamageAttribute.FIRE)
		_settle_to_play(session)
		screen._refresh(true)
		ctx.check(not screen.own_root.get_node("Seat1").has_node("ChainOverlay"), "elemental damage reset removes decoration")
		ctx.end_test()

		ctx.begin_test("%d seats real harvest selection, AI, save/load, cleanup" % seats)
		_start(seats)
		session = screen.model.runner.session
		var next_harvest := int(Fixture.card_ids_of(&"wugufengdeng")[1])
		ctx.check(Fixture.give(session, 1, [next_harvest]), "give second harvest before publishing play candidates")
		var helper := Harvest.new()
		var request: RefCounted = helper._start_harvest_until_choose(session, ctx, "UI harvest")
		ctx.check(request != null, "first harvest chooser reached")
		if request == null:
			ctx.end_test()
			continue
		screen._refresh(true)
		ctx.check(screen.harvest_root.visible and not screen.modal_root.visible, "harvest display allows game progression")
		ctx.eq(screen.harvest_buttons.size(), seats, "all initially revealed cards visible")
		var initial: Array = screen.harvest_buttons.keys()
		var first := int(request.card_candidates[0])
		var second := int(request.card_candidates[-1])
		before = Full.summaries(session)
		screen.harvest_buttons[first].pressed.emit()
		ctx.eq(screen.draft.get("card_ids"), [first], "card signal edits human draft")
		screen.harvest_buttons[second].pressed.emit()
		ctx.eq(screen.draft.get("card_ids"), [second], "switch replaces one-card selection")
		ctx.eq(Full.summaries(session), before, "draft does not grant a card")
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.set_process(false)
			_check_geometry()
			await _capture("harvest%d_initial_%dx%d" % [seats, dimensions.x, dimensions.y])
		ctx.check(_press(screen.action_root, "确认选择"), "real confirm button grants card")
		request = helper._drive_to_choose(session)
		screen._refresh(true)
		ctx.eq(screen.harvest_buttons.keys(), initial, "picked card keeps its original position")
		_check_picked(second, 1)
		ctx.check(screen.harvest_buttons.values().all(func(button: Button): return button.disabled), "AI turn has no selectable cards for human")
		before = Full.summaries(session)
		screen._harvest_card_clicked(second)
		ctx.eq(Full.summaries(session), before, "claimed or out-of-turn click cannot submit")
		await _capture("harvest%d_first_picked" % seats)
		ctx.check(screen.model.save().get("ok", false), "mid-pool save")
		screen._load_game()
		screen.set_process(false)
		session = screen.model.runner.session
		ctx.eq(Full.summaries(session), before, "mid-pool load preserves rule state")
		ctx.check(screen.harvest_root.visible, "mid-pool load restores display")
		_check_picked(second, 1)
		ctx.eq(screen.harvest_buttons.keys(), initial, "load restores full original reveal")
		# Use the actual AI runner for the next pick; the rest uses explicit legal
		# choices so the display can be checked at every settlement boundary.
		screen.model.delay_ms = 0
		screen.model.runner.set_presentation_delay(0)
		ctx.check(screen.model.step().get("ok", false), "AI runner submits a harvest choice")
		request = helper._drive_to_choose(session)
		screen._refresh(true)
		ctx.eq(screen.obs.harvest_pools[0].picked_by.size(), 2, "AI pick publicly annotated")
		var gained := 2
		while request != null and gained < seats:
			var id := int(request.card_candidates[-1])
			var seat := int(request.seat_id)
			ctx.check(Fixture.cards_request(session, seat, [id]).accepted, "legal later player pick")
			# Submit accepts input; the resolving advance records public ownership.
			if gained + 1 == seats:
				_settle_to_play(session)
				request = null
			else: request = helper._drive_to_choose(session)
			gained += 1
			screen._refresh(true)
			if gained < seats:
				ctx.check(screen.harvest_root.visible, "display remains until everyone finishes")
				ctx.eq(screen.harvest_buttons.size(), seats, "claimed cards never removed early")
				_check_picked(id, seat)
				var projection := Observe.build(session.kernel, -2, "spectator")
				ctx.eq(projection.harvest_pools[0].picked_by, screen.obs.harvest_pools[0].picked_by, "only public picker information for every observer")
				if gained == seats - 1: await _capture("harvest%d_last_waiting" % seats)
		ctx.eq(gained, seats, "every player selected exactly once")
		ctx.check(not screen.harvest_root.visible and screen.harvest_buttons.is_empty(), "display closes when settlement completes")
		ctx.check(screen.obs.harvest_pools.is_empty(), "closed pool absent from public projection")
		# Second use must create a fresh display with no previous annotations.
		ctx.check(Fixture.advance_to_play(session), "play request refreshed")
		ctx.check(Fixture.use_card(session, 1, next_harvest, session.state.alive_seat_id_list()).accepted, "second harvest use")
		request = helper._drive_to_choose(session)
		screen._refresh(true)
		ctx.check(not screen.obs.harvest_pools.is_empty(), "second harvest has active pool")
		if not screen.obs.harvest_pools.is_empty():
			ctx.eq(screen.obs.harvest_pools[0].picked_by.size(), 0, "fresh pool has no stale names")
		ctx.eq(screen.harvest_buttons.size(), seats, "fresh pool has new reveal")
		screen._return_lobby()
		ctx.check(not screen.harvest_root.visible, "return lobby clears harvest display")
		ctx.end_test()

		ctx.begin_test("%d seats harvest keeps human nullify response reachable" % seats)
		_start(seats)
		session = screen.model.runner.session
		ctx.check(Fixture.give(session, 1, [Fixture.C_WUGU, Fixture.C_WUXIE_A]), "own harvest and nullify")
		ctx.check(Fixture.advance_to_play(session), "play phase")
		ctx.check(Fixture.use_card(session, 1, Fixture.C_WUGU, session.state.alive_seat_id_list()).accepted, "use harvest")
		session.advance()
		screen._refresh(true)
		ctx.eq(screen.obs.pending_request.get("context", {}).get("reason", ""), "nullify_window", "own nullify window")
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.set_process(false)
			_check_geometry()
			# UI-06 moved nullify from the generic side list to its own public panel.
			ctx.check(screen.judgment_root.visible, "dedicated nullify choices stay visible")
			var response: Control = screen.judgment_panel.get_node("Responses")
			ctx.check(screen.judgment_root.get_index() > screen.harvest_root.get_index(), "nullify controls drawn above harvest pool")
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(response.get_global_rect()), "response region within viewport")
			ctx.check(not response.get_global_rect().intersects(screen.hand_root.get_global_rect()), "nullify buttons do not cover hand")
			ctx.check(not screen.judgment_panel.get_node("Responses/No").disabled, "nullify pass available")
			await _capture("harvest%d_nullify_%dx%d" % [seats, dimensions.x, dimensions.y])
		ctx.check(_press(screen.action_root, "放弃响应"), "human can pass nullify via real signal")
		ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else:
		file.store_string(ctx.to_markdown("铁索连环 / 五谷丰登交互回归", "UI card interactions", "run_chain_harvest_ui_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _start(seats: int) -> void:
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261007, seats)
	var heroes: Array = []
	var pool: Array = preload("res://src/presentation/ui/hero_pool.gd").all()
	for seat in range(1, seats + 1):
		heroes.append({"seat_id": seat, "hero_id": pool[seat - 1].hero_id, "label": pool[seat - 1].label, "max_health": 4})
	screen.model.runner.attach(Fixture.new_session(20261007, seats, StringName("classic_identity_%d" % seats), {"test_heroes": heroes}))
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)

func _settle_to_play(session: RefCounted) -> void:
	for index in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null: return
		if request.context.get("phase", "") == "PLAY": return
		if request.context.get("reason", "") == "nullify_window":
			ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "pass intervening nullify")
		else:
			ctx.check(false, "unexpected settlement request: " + str(request.context))
			return
	ctx.check(false, "settlement did not reach play")

func _check_picked(card: int, seat: int) -> void:
	var button: Button = screen.harvest_buttons[card]
	ctx.check(button.disabled and button.has_node("PickedShade"), "picked card darkened and disabled")
	ctx.eq(button.get_node("PickerName").text, screen._harvest_player_name(seat), "picker name printed on the card")

func _check_geometry() -> void:
	var viewport := Rect2(Vector2.ZERO, screen.size)
	var panel := Rect2(screen.harvest_panel.global_position, screen.harvest_panel.size)
	ctx.check(viewport.encloses(panel), "entire pool panel within viewport")
	ctx.check(not panel.intersects(Rect2(screen.action_root.global_position, screen.action_root.size)), "confirmation bar remains uncovered")
	var previous := Rect2()
	for button in screen.harvest_buttons.values():
		var bounds := Rect2(button.global_position, button.size)
		ctx.check(panel.encloses(bounds), "revealed card stays in panel")
		ctx.check(not previous.intersects(bounds), "revealed cards have no overlap")
		previous = bounds

func _press(node: Node, title: String) -> bool:
	if node is Button and node.text == title and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press(child, title): return true
	return false

func _capture(title: String) -> void:
	if not capture: return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	ctx.eq(root.get_texture().get_image().save_png(output + "/" + title + ".png"), OK, "save rendered evidence")
