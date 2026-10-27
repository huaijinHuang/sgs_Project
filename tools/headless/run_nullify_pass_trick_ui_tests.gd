extends "res://tools/headless/run_nullify_chain_ui_tests.gd"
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
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("nullify_pass_one_trick")
	for seats in [5, 8]:
		for card in [Fixture.C_NANMAN, Fixture.C_WANJIAN]:
			await _skip_aoe(seats, card)
		await _insert_and_reuse(seats)
		await _save_policy(seats)
		await _ordinary_no(seats)
		await _skip_from_self(seats)
	ctx.begin_test("release UI audio resources")
	ctx.check(await AudioCleanup.dispose_screen(self, screen), "all UI audio released before exit")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("本张锦囊后续无懈选否回归", "real UI mouse input, per-use scope, own-target exceptions, nested counters, insertion and save/load", "run_nullify_pass_trick_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _begin_aoe(seats: int, card: int, held: bool = true) -> RefCounted:
	var session := _start(seats, card)
	if held: ctx.check(Fixture.give(session, 1, [Fixture.C_WUXIE_E]), "human holds legal nullify")
	ctx.check(Fixture.advance_to_play(session), "reach play boundary")
	# Put the human in the middle, with other targets before and after them.
	var targets: Array = [3, 4, 1, 5]
	for seat in range(6, seats + 1): targets.append(seat)
	_push_trick(session, card, 2, targets)
	ctx.check(_reach_nullify(session, 1), "first foreign-target prompt")
	return session

func _push_trick(session: RefCounted, card: int, source: int, targets: Array) -> void:
	ctx.check(Fixture.move_to_zone(session, card, &"zone:processing").ok, "trick enters processing")
	session.kernel.consume_pending_request()
	var frame := TrickFrame.new()
	frame.source_seat_id = source
	frame.target_seat_ids = targets
	frame.local["card_id"] = card
	session.kernel.push_frame(frame)

func _reach_nullify(session: RefCounted, seat: int) -> bool:
	for index in range(300):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": return false
		var request: RefCounted = session.pending_request()
		if request.context.get("phase", "") == "PLAY": return false
		if request.context.get("reason", "") == "nullify_window" and request.seat_id == seat:
			_expire_display()
			return true
		if not Fixture.cards_request(session, request.seat_id, []).accepted: return false
	return false

func _finish_trick(session: RefCounted) -> void:
	for index in range(600):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": return
		var request: RefCounted = session.pending_request()
		if request.context.get("phase", "") == "PLAY": return
		ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "finish remaining response")
	ctx.check(false, "trick must finish within bounded steps")

func _skip_aoe(seats: int, card: int) -> void:
	ctx.begin_test("%d seats card %d skip other targets but keep own responses and counters" % [seats, card])
	var session := _begin_aoe(seats, card)
	var frame_id: int = screen.obs.nullify_window.trick_frame_id
	var own_hp: int = session.store.player(1).health
	var foreign_hp: int = session.store.player(3).health
	var request_id: String = screen.obs.pending_request.request_id
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		await process_frame
		for button in screen.judgment_panel.get_node("Responses").get_children():
			ctx.check(screen.judgment_panel.get_global_rect().encloses(button.get_global_rect()), "all three response buttons fit panel")
		ctx.check(_panel_button("PassRemaining").tooltip_text.contains("自己"), "own-target exception explained")
		await _capture("skip_%d_%d_%dx%d" % [seats, card, dimensions.x, dimensions.y])
	var before := Full.summaries(session)
	screen._nullify_pass_remaining("expired-request")
	ctx.eq(Full.summaries(session), before, "stale UI request cannot skip anything")
	await _click(_panel_button("PassRemaining"))
	ctx.check(screen.model.nullify_pass_tricks.has(frame_id), "accepted option belongs to original trick use")
	var accepted: int = session.state.input_seq
	screen._nullify_pass_remaining(request_id)
	ctx.eq(session.state.input_seq, accepted, "double click cannot submit again")
	# A counterspell for someone else inherits the same use ID and auto-passes.
	ctx.check(Fixture.give(session, seats, [Fixture.C_WUXIE_A]), "foreign nullify available")
	ctx.check(_reach_nullify(session, seats), "foreign responder reached")
	ctx.check(Fixture.cards_request(session, seats, [Fixture.C_WUXIE_A]).accepted, "foreign nullify used")
	ctx.check(_reach_nullify(session, 1), "nested foreign-target counter prompt reached")
	ctx.eq(screen.obs.nullify_window.trick_frame_id, frame_id, "nested scope retains original use")
	_auto_pass(session)
	var auto_count := 1
	var own_count := 0
	for index in range(600):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": break
		var request: RefCounted = session.pending_request()
		if request.context.get("phase", "") == "PLAY": break
		_expire_display()
		if request.context.get("reason", "") == "nullify_window" and request.seat_id == 1:
			if int(screen.obs.nullify_window.target_seat_id) == 1:
				own_count += 1
				var state_before := Full.summaries(session)
				ctx.eq(screen.model.step().status, "HUMAN_WAITING", "own target always requires human decision")
				ctx.eq(Full.summaries(session), state_before, "own prompt untouched by preference")
				ctx.check(_panel_button("No") != null and _panel_button("Yes") != null, "own yes/no controls shown")
				if own_count == 1:
					await _click(_panel_button("Yes"))
					await _click(_hand(Fixture.C_WUXIE_E))
					await _click(_panel_button("Use"))
				else:
					ctx.check(int(screen.obs.nullify_window.depth) > 0, "own counter-nullify still asks")
					await _click(_panel_button("No"))
			else:
				auto_count += 1
				_auto_pass(session)
		else:
			ctx.check(Fixture.cards_request(session, request.seat_id, []).accepted, "ordinary responses still handled normally")
	ctx.check(auto_count >= seats - 2, "later foreign targets automatically decline")
	ctx.eq(own_count, 2, "own target asks both initial and nested nullify")
	ctx.eq(session.store.player(1).health, own_hp, "human could protect self from AOE")
	ctx.eq(session.store.player(3).health, foreign_hp, "foreign nullify still protects its target")
	ctx.eq(session.store.player(4).health, 3, "automatic decline permits normal AOE damage")
	ctx.eq(session.store.player(5).health, 3, "skip resumes after own target")
	screen.model.view()
	ctx.check(screen.model.nullify_pass_tricks.is_empty(), "preference expires when trick completes")
	ctx.end_test()

func _auto_pass(session: RefCounted) -> void:
	ctx.check(screen.model.auto_pass_nullify(screen.obs), "only marked foreign-target nullify is automatic")
	ctx.check(_panel_button("No") == null and _panel_button("PassRemaining") == null, "no response controls flash for skipped prompts")
	var reference := Full.restore(Full.export_session(session))
	ctx.check(reference.ok, "reference restored for manual pass comparison")
	if not reference.ok: return
	ctx.check(Fixture.cards_request(reference.session, 1, []).accepted, "reference manually declines")
	var seq: int = session.state.input_seq
	ctx.check(screen.model.step().ok, "UI session automatically submits normal pass")
	ctx.eq(session.state.input_seq, seq + 1, "automatic pass recorded exactly once")
	ctx.eq(Full.summaries(session), Full.summaries(reference.session), "automatic pass matches manual decline including RNG")
	reference.session.close()

func _insert_and_reuse(seats: int) -> void:
	ctx.begin_test("%d seats inserted trick and reused same physical card have independent prompts" % seats)
	var session := _begin_aoe(seats, Fixture.C_NANMAN)
	var outer: int = screen.obs.nullify_window.trick_frame_id
	await _click(_panel_button("PassRemaining"))
	ctx.check(_reach_nullify(session, 1), "next outer target")
	_push_trick(session, Fixture.C_WUZHONG, 3, [3])
	ctx.check(_reach_nullify(session, 1), "inserted trick prompts human")
	ctx.check(int(screen.obs.nullify_window.trick_frame_id) != outer, "inserted trick has different use ID")
	ctx.check(not screen.model.auto_pass_nullify(screen.obs), "outer preference cannot affect insertion")
	ctx.eq(screen.model.step().status, "HUMAN_WAITING", "inserted trick waits for human")
	await _click(_panel_button("No"))
	ctx.check(_reach_nullify(session, 1), "outer trick resumes")
	ctx.eq(screen.obs.nullify_window.trick_frame_id, outer, "outer use identity restored")
	_auto_pass(session)
	_finish_trick(session)
	screen.model.view()
	ctx.check(screen.model.nullify_pass_tricks.is_empty(), "finished outer preference cleared")
	ctx.check(Fixture.move_to_zone(session, Fixture.C_NANMAN, &"zone:discard_pile").ok, "finished physical card can be recycled")
	_push_trick(session, Fixture.C_NANMAN, 2, [3])
	ctx.check(_reach_nullify(session, 1), "same physical card used again")
	ctx.check(int(screen.obs.nullify_window.trick_frame_id) != outer, "recycled card gets fresh use ID")
	ctx.eq(screen.model.step().status, "HUMAN_WAITING", "next use of same card asks normally")
	ctx.end_test()

func _save_policy(seats: int) -> void:
	ctx.begin_test("%d seats option works without cards, persists active use, and clears on lifecycle" % seats)
	var session := _begin_aoe(seats, Fixture.C_WANJIAN, false)
	ctx.check(_panel_button("Yes").disabled, "human holds no nullify")
	ctx.check(not _panel_button("PassRemaining").disabled, "skip option available without a card")
	await _click(_panel_button("PassRemaining"))
	ctx.check(_reach_nullify(session, 1), "next target before saving")
	var before := Full.summaries(session)
	ctx.check(screen.model.save().ok, "save active preference")
	ctx.check(screen.model.load_saved().ok, "restore active preference")
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "presentation preference does not change saved rules")
	_expire_display()
	_auto_pass(session)
	ctx.check(screen.model.save().ok, "save again")
	# An older save lacks personal auto-pass metadata and must ask normally.
	var data: Dictionary = screen.model.runner.snapshot()
	ctx.check(screen.model.SnapshotFiles.write_file(screen.model.slot, data).ok, "write legacy-compatible snapshot")
	ctx.check(screen.model.load_saved().ok, "older save loads")
	ctx.check(screen.model.nullify_pass_tricks.is_empty(), "older save cannot inherit current skip")
	session = _begin_aoe(seats, Fixture.C_NANMAN)
	await _click(_panel_button("PassRemaining"))
	screen._return_lobby()
	ctx.check(screen.model.nullify_pass_tricks.is_empty(), "lobby clears session preference")
	ctx.end_test()

func _ordinary_no(seats: int) -> void:
	ctx.begin_test("%d seats ordinary no continues asking on next target" % seats)
	var session := _begin_aoe(seats, Fixture.C_NANMAN)
	await _click(_panel_button("No"))
	ctx.check(screen.model.nullify_pass_tricks.is_empty(), "ordinary no creates no preference")
	ctx.check(_reach_nullify(session, 1), "next foreign target still asks")
	ctx.eq(screen.model.step().status, "HUMAN_WAITING", "normal no applies only to current question")
	ctx.check(_panel_button("PassRemaining") != null, "new option stays available")
	ctx.end_test()

func _skip_from_self(seats: int) -> void:
	ctx.begin_test("%d seats choosing skip on own effect still asks own nested counters" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, seats, [Fixture.C_WUXIE_A]), "opponent can nullify own delayed trick")
	await _click(_panel_button("PassRemaining"))
	ctx.check(_to_seat(session, seats), "reach foreign nullify user")
	ctx.check(Fixture.cards_request(session, seats, [Fixture.C_WUXIE_A]).accepted, "foreign nullify played")
	ctx.check(_to_seat(session, 1), "own nested prompt reached after choosing skip")
	var before := Full.summaries(session)
	ctx.eq(screen.model.step().status, "HUMAN_WAITING", "self exception also applies after choosing option on self")
	ctx.eq(Full.summaries(session), before, "own counter remains undecided")
	ctx.check(_panel_button("Yes") != null, "own counter retains yes control")
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	await _click(_panel_button("Use"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 1, "human counter can restore delayed effect")
	ctx.end_test()
