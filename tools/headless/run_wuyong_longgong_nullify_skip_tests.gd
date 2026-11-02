extends "res://tools/headless/run_nullify_pass_trick_ui_tests.gd"
const SlashFrame = preload("res://src/rules/settlement/slash_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/test_nullify_skip"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("wuyong_longgong_nullify_skip")
	await _test_hero_nullify_skip("wuyong", "wuyong_tiewan_response")
	await _test_hero_nullify_skip("longgong", "longgong_sangong")
	await _test_non_nullify_response("wuyong", "wuyong_tiewan_response")
	await _test_non_nullify_response("longgong", "longgong_sangong")
	ctx.begin_test("release UI audio resources")
	ctx.check(await AudioCleanup.dispose_screen(self, screen), "all UI audio released before exit")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("武庸与龙公响应无懈自动跳过验证", "tiewan_response and sangong auto-pass when nullify is skipped", "run_wuyong_longgong_nullify_skip_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _start_hero(hero_id: String) -> RefCounted:
	if screen.model.runner != null: screen.model.close()
	screen.model.start(20261014, 5)
	var config := {
		"identity_of_seat": {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"},
		"original_heroes": [
			{"seat_id": 1, "hero_id": hero_id},
			{"seat_id": 4, "hero_id": "jiantian_tazhu" if hero_id == "longgong" else "wuyong"}
		],
	}
	screen.model.runner.attach(Fixture.new_session(20261014, 5, &"classic_identity_5", config))
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	screen.set_process(false)
	var session: RefCounted = screen.model.runner.session
	session.state.turn.turn_seat_id = 2
	return session

func _test_hero_nullify_skip(hero_id: String, skill_reason: String) -> void:
	ctx.begin_test("%s auto-skips response skill and nullify on subsequent foreign targets" % hero_id)
	var session := _start_hero(hero_id)
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUXIE_E]), "human holds legal nullify")
	ctx.check(Fixture.give(session, 4, [Fixture.C_WUXIE_A]), "ally holds nullify")
	session.state.turn.turn_seat_id = 2
	var targets: Array = [3, 4, 1, 5]
	_push_trick(session, Fixture.C_NANMAN, 2, targets)

	# Reach target 3: first foreign target
	var reached := false
	for _i in range(100):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": break
		var req: RefCounted = session.pending_request()
		if req.seat_id == 1:
			reached = true
			break
		Fixture.cards_request(session, req.seat_id, [])

	ctx.check(reached, "reached seat 1 prompt for target 3")
	_expire_display()
	ctx.eq(session.pending_request().context.get("reason", ""), skill_reason, "skill intercepts nullify")
	ctx.check(not screen.model.auto_pass_nullify(screen.obs), "not yet skipped on first prompt")

	# Seat 1 chooses "自行响应"
	screen.model.submit({"option": "自行响应"})
	session.advance()
	_expire_display()
	ctx.eq(session.pending_request().context.get("reason", ""), "nullify_window", "restored nullify request")

	# Seat 1 selects "此锦囊后续选否"
	var trick_frame_id: int = int(screen.obs.nullify_window.trick_frame_id)
	var request_id: String = screen.obs.pending_request.request_id
	screen._nullify_pass_remaining(request_id)
	ctx.check(screen.model.nullify_pass_tricks.has(trick_frame_id), "trick marked in nullify_pass_tricks")

	# Target 4, 1, 5 loop
	var target_4_auto_skipped := false
	var target_1_asked := false
	var target_5_auto_skipped := false

	for _i in range(300):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": break
		var req: RefCounted = session.pending_request()
		if req.context.get("phase", "") == "PLAY": break
		_expire_display()

		if req.seat_id == 1:
			var reason: String = str(req.context.get("reason", ""))
			var orig_reason: String = str(req.context.get("original_reason", ""))
			var is_nullify: bool = reason == "nullify_window" or orig_reason == "nullify_window"
			if not is_nullify:
				# Non-nullify prompts (e.g. Nanman asking for sha)
				if reason == skill_reason:
					screen.model.submit({"option": "自行响应"})
				else:
					screen.model.submit({"pass": true})
				continue

			var window_target: int = int(screen.obs.get("nullify_window", {}).get("target_seat_id", -1))
			if window_target < 0:
				var suspended: Array = screen.obs.get("suspended_nullify_windows", [])
				if not suspended.is_empty():
					window_target = int(suspended[0].get("target_seat_id", -1))

			if window_target == 4:
				target_4_auto_skipped = screen.model.auto_pass_nullify(screen.obs)
				screen.model.step()
			elif window_target == 1:
				target_1_asked = true
				ctx.check(not screen.model.auto_pass_nullify(screen.obs), "own target never auto-passed")
				if reason == skill_reason:
					screen.model.submit({"option": "自行响应"})
				elif reason == "nullify_window":
					screen.model.submit({"pass": true})
			elif window_target == 5:
				target_5_auto_skipped = screen.model.auto_pass_nullify(screen.obs)
				screen.model.step()
			else:
				screen.model.step()
		else:
			Fixture.cards_request(session, req.seat_id, [])

	ctx.check(target_4_auto_skipped, "target 4 skill + nullify auto-passed")
	ctx.check(target_1_asked, "target 1 asked human decision")
	ctx.check(target_5_auto_skipped, "target 5 skill + nullify auto-passed")
	screen.model.view()
	ctx.check(screen.model.nullify_pass_tricks.is_empty(), "preference pruned after trick")
	ctx.end_test()

func _test_non_nullify_response(hero_id: String, skill_reason: String) -> void:
	ctx.begin_test("%s does not auto-skip when responding to slash (shan)" % hero_id)
	var session := _start_hero(hero_id)
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHAN_HEART]), "give human shan")
	ctx.check(Fixture.give(session, 4, [Fixture.C_SHAN_HEART]), "give ally shan")
	# Fake a trick in nullify_pass_tricks to make sure it doesn't cross over
	screen.model.nullify_pass_tricks[9999] = true

	var slash := SlashFrame.new()
	slash.source_seat_id = 2
	slash.target_seat_ids = [1]
	slash.local = {"definition_id": "sha"}
	session.kernel.push_frame(slash)

	for _i in range(50):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": break
		var req: RefCounted = session.pending_request()
		if req.seat_id == 1: break

	_expire_display()
	ctx.eq(session.pending_request().context.get("reason", ""), skill_reason, "skill intercepts slash")
	ctx.check(not screen.model.auto_pass_nullify(screen.obs), "non-nullify response is NOT auto-passed")
	ctx.eq(screen.model.step().status, "HUMAN_WAITING", "awaits human decision")
	screen.model.close()
	ctx.end_test()
