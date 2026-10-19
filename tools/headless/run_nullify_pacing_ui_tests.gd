extends "res://tools/headless/run_nullify_chain_ui_tests.gd"

const Request = preload("res://src/rules/settlement/choice_request.gd")
const AIController = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const SessionRunner = preload("res://src/ai/sessions/session_runner.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("nullify_pacing")
	_scope_and_speed()
	for seats in [5, 8]:
		for speed in [1, 3, 5]: await _empty_responses(seats, speed)
		await _held_response(seats)
		_human_counter(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("AI 无懈等待专项回归", "real UI process, response order, human controls, delay settings and deterministic inputs", "run_nullify_pacing_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _scope_and_speed() -> void:
	ctx.begin_test("only nullify uses accelerated AI waits at all five settings")
	var runner := SessionRunner.new()
	var controller := AIController.new()
	var request := Request.new()
	request.kind = F2Enums.ChoiceKind.CHOOSE_CARDS
	request.can_pass = true
	request.min_count = 1
	for speed in range(1, 6):
		screen.model.set_speed(speed, false)
		var configured: int = screen.model.delay_ms
		ctx.eq(configured, [1800, 1400, 1000, 650, 350][speed - 1], "original player speed setting retained")
		controller.configure("normal", configured)
		for reason in ["slash_target_response", "trick_target_response", "rescue_dying", "discard_phase"]:
			request.context = {"reason": reason}
			ctx.eq(runner._presentation_delay_ms(request, controller), configured, "other response/turn delays unchanged: " + reason)
		request.context = {"reason": "nullify_window"}
		request.card_candidates = []
		ctx.eq(runner._presentation_delay_ms(request, controller), 0, "empty nullify has no artificial wait")
		request.card_candidates = [Fixture.C_WUXIE_A]
		ctx.eq(runner._presentation_delay_ms(request, controller), 120, "held nullify capped at 120 ms")
	controller.think_delay_ms = 0
	ctx.eq(runner._presentation_delay_ms(request, controller), 0, "zero-delay simulation preserved")
	runner.close()
	ctx.end_test()

func _empty_responses(seats: int, speed: int) -> void:
	ctx.begin_test("%d seats speed %d real UI completes every empty AI response without timers" % [seats, speed])
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	screen.model.set_speed(speed, false)
	screen._reset_plays()
	var before := Full.summaries(session)
	screen.model.step()
	ctx.eq(Full.summaries(session), before, "human prompt is never auto-passed")
	_panel_button("No").pressed.emit()
	var accepted: int = session.state.input_seq
	var started := Time.get_ticks_msec()
	screen.qa_pause = false
	for index in range(seats + 2):
		screen._process(1.0 / 60.0)
		if not Fixture.actions(session, "trick_nullify_window_closed").is_empty(): break
		ctx.eq(screen.model.runner._wait_request_id, "", "no timer on an empty AI nullify prompt")
		await process_frame
	screen.qa_pause = true
	ctx.check(not Fixture.actions(session, "trick_nullify_window_closed").is_empty(), "window closes through actual UI process")
	ctx.eq(session.state.input_seq - accepted, seats - 1, "every AI pass still recorded exactly once")
	var order: Array = []
	for event in Fixture.actions(session, "nullify_ask"): order.append(int(event.seat_id))
	ctx.eq(order, session.kernel.seat_ring_counter_clockwise(1), "original response order preserved")
	print("empty AI nullify responses: seats=%d speed=%d elapsed_ms=%d" % [seats, speed, Time.get_ticks_msec() - started])
	ctx.end_test()

func _held_response(seats: int) -> void:
	ctx.begin_test("%d seats held response and changing speed preserve cap and decisions" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	ctx.check(Fixture.give(session, seats, [Fixture.C_WUXIE_A]), "next AI has a legal nullify")
	screen.model.set_speed(1, false)
	_panel_button("No").pressed.emit()
	var runner: RefCounted = screen.model.runner
	ctx.check(runner.tick().get("waiting", false), "AI with legal card uses nonblocking wait")
	var original_deadline: int = runner._wait_deadline_ms
	ctx.check(original_deadline - Time.get_ticks_msec() <= 120, "slow setting still capped")
	var before := Full.summaries(session)
	screen.model.set_speed(3, false)
	ctx.check(runner._wait_deadline_ms - Time.get_ticks_msec() <= 120, "mid-wait speed update retains nullify cap")
	ctx.check(runner.tick().get("waiting", false), "AI input not submitted before deadline")
	ctx.eq(Full.summaries(session), before, "presentation wait does not alter rules or RNG")
	var reference := SessionRunner.new()
	ctx.check(reference.load_snapshot(runner.snapshot()).ok, "same request restored for zero-delay reference")
	reference.set_presentation_delay(0)
	ctx.eq(reference.tick().status, "ACCEPTED", "reference chooses immediately")
	await create_timer(0.14).timeout
	ctx.eq(runner.tick().status, "ACCEPTED", "AI chooses after short wait")
	ctx.eq(Full.summaries(session), Full.summaries(reference.session), "same authoritative result and RNG as zero-delay reference")
	ctx.eq(runner.registry.controllers[seats].think_delay_ms, 1000, "normal turn speed remains the selected setting")
	reference.close()
	ctx.end_test()

func _human_counter(seats: int) -> void:
	ctx.begin_test("%d seats nested counter still waits for human control" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "foreign counter available")
	_panel_button("No").pressed.emit()
	ctx.check(_to_seat(session, 2), "reach foreign responder")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "foreign counter used")
	ctx.check(_to_seat(session, 1), "nested counter returns to human")
	var before := Full.summaries(session)
	for index in range(3): screen.model.step()
	ctx.eq(Full.summaries(session), before, "nested human request remains unanswered")
	ctx.check(_panel_button("Yes") != null and not _panel_button("Yes").disabled, "human may choose to counter")
	ctx.check(_panel_button("No") != null, "human may decline")
	ctx.end_test()
