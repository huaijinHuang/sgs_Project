extends "res://tools/headless/run_fire_collateral_ui_tests.gd"
## Synthetic viewport mouse input and actual rule-terminal fixtures; not OS input.
const DeathFixture = preload("res://tests/fixtures/f2_fixture.gd")
const Result = preload("res://src/presentation/ui/match_result.gd")
const Settings = preload("res://src/presentation/ui/ui_session.gd")
const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var had_settings := FileAccess.file_exists(Settings.SETTINGS_PATH)
	var settings_before := FileAccess.get_file_as_string(Settings.SETTINGS_PATH) if had_settings else ""
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.model.set_sound(true, 0.55, false)
	screen.ui_audio.configure(true, 0.55)
	ctx.begin_suite("visual_refresh_audio_and_terminal")
	await _pages_and_audio()
	for seats in [5, 8]:
		for camp in ["camp_lord", "camp_rebel", "camp_spy"]:
			await _terminal(seats, camp)
	await _repeated_audio_lifecycle()
	ctx.begin_test("audio buffers released before engine shutdown")
	ctx.check(await AudioCleanup.dispose_screen(self, screen), "all synthesized audio buffers are released")
	ctx.end_test()
	if had_settings:
		var restore := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
		restore.store_string(settings_before)
		restore.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.SETTINGS_PATH))
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("全流程视觉、音效与终局结算验证", "Synthetic viewport input; real death settlement fixtures; GPU captures when requested", "run_visual_refresh_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _repeated_audio_lifecycle() -> void:
	ctx.begin_test("repeated matches retain a fixed audio bank and release stopped playback")
	var voice_ids: Array = []
	var stream_ids: Dictionary = {}
	for voice in screen.ui_audio.voices: voice_ids.append(voice.get_instance_id())
	for cue in screen.ui_audio.streams: stream_ids[cue] = screen.ui_audio.streams[cue].get_instance_id()
	for cycle in range(12):
		var seats := 5 if cycle % 2 == 0 else 8
		ctx.check(screen.model.start(20261015 + cycle, seats), "start match %d" % cycle)
		screen._reset_plays()
		screen._show_page("table")
		for cue in ["deal", "slash", "damage", "heal", "victory", "defeat", "fire", "thunder"]:
			screen._play_sound(cue)
		var playbacks := AudioCleanup.playback_references(screen.ui_audio)
		ctx.eq(playbacks.size(), 8, "exercise all audio voices")
		screen._return_lobby()
		ctx.check(await AudioCleanup.wait_for_release(self, playbacks), "stopped playback released after returning to lobby")
		ctx.eq(screen.page, "lobby", "returned to lobby")
		ctx.eq(screen.ui_audio.get_child_count(), 8, "voice node count stays bounded")
		ctx.eq(screen.ui_audio.streams.size(), 17, "audio bank stays bounded")
		var current_voice_ids: Array = []
		for voice in screen.ui_audio.voices: current_voice_ids.append(voice.get_instance_id())
		ctx.eq(current_voice_ids, voice_ids, "matches reuse the same voice nodes")
		for cue in stream_ids:
			ctx.eq(screen.ui_audio.streams[cue].get_instance_id(), stream_ids[cue], "matches reuse audio buffer " + cue)
	ctx.end_test()

func _pages_and_audio() -> void:
	ctx.begin_test("lobby selection library settings and audio controls")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._show_page("lobby")
		await _settle()
		for button in [screen.page_root.find_child("Mode5", true, false), screen.page_root.find_child("Mode8", true, false)]:
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(button.get_global_rect()), "mode tile fits")
		await _capture("lobby_%dx%d" % [dimensions.x, dimensions.y])
		await _click(screen.page_root.find_child("Mode5", true, false))
		ctx.eq(screen.page, "select", "lobby tile routes through actual viewport input")
		await _settle()
		await _capture("selection_%dx%d" % [dimensions.x, dimensions.y])
		screen._return_lobby()
	screen._show_page("pool")
	await _settle()
	await _capture("library")
	screen._return_lobby()
	screen.modal_tab = "audio"
	screen._open_modal("settings")
	await _settle()
	var toggle: CheckButton = screen.modal_content.get_node("SoundToggle")
	var slider: HSlider = screen.modal_content.get_node("SoundVolume")
	ctx.check(screen.dialog_box.get_global_rect().encloses(slider.get_global_rect()), "audio slider fits dialog")
	await _capture("audio_settings")
	slider.value = 31
	ctx.eq(screen.ui_audio.volume, 0.31, "slider applies audio volume")
	# Toggle via control input. CheckButton derives Button and uses the same routing.
	await _click(toggle)
	ctx.check(not screen.ui_audio.enabled, "mute control disables audio")
	var counts: Dictionary = screen.ui_audio.played_counts.duplicate()
	screen._play_sound("damage")
	ctx.eq(screen.ui_audio.played_counts, counts, "muting suppresses playback")
	var restored := Settings.new()
	ctx.check(not restored.sound_enabled and is_equal_approx(restored.sound_volume, 0.31), "audio preferences survive restart")
	await _click(toggle)
	screen.ui_audio.last_played.clear()
	await _click(screen.modal_content.get_node("PreviewSound"))
	ctx.check(int(screen.ui_audio.played_counts.get("heal", 0)) > 0, "preview button plays sound")
	ctx.eq(screen.ui_audio.streams.size(), 17, "all cues synthesized")
	for cue in screen.ui_audio.streams:
		var stream: AudioStreamWAV = screen.ui_audio.streams[cue]
		ctx.check(stream.get_length() > 0.04 and stream.data.size() > 0, "valid audio stream " + cue)
	# Save two original sounds as reviewable artifacts, from exactly the runtime bank.
	ctx.eq(screen.ui_audio.streams.victory.save_to_wav(output + "/victory.wav"), OK, "export actual victory cue")
	ctx.eq(screen.ui_audio.streams.slash.save_to_wav(output + "/slash.wav"), OK, "export actual slash cue")
	screen._close_modal()
	ctx.end_test()

func _terminal(seats: int, camp: String) -> void:
	ctx.begin_test("%d seats %s real terminal result" % [seats, camp])
	screen._close_modal()
	screen.model.start(20261015, seats)
	var session := DeathFixture.new_session(20261015, seats, StringName("classic_identity_%d" % seats), {"deal_starting_hands": false})
	screen.model.runner.attach(session)
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	screen._show_page("table")
	ctx.check(DeathFixture.advance_to_play(session), "real session reaches play")
	screen._refresh(true)
	for player in screen.obs.players:
		if int(player.seat_id) != 1 and not player.is_lord: ctx.eq(player.identity_id, "", "unfinished hidden identities stay hidden")
	screen._maybe_show_result()
	ctx.eq(screen.page, "table", "no premature result")
	await _settle()
	await _capture("table%d" % seats)
	var targets: Array = []
	if camp == "camp_rebel": targets = [1]
	elif camp == "camp_lord":
		for seat in range(2, seats + 1): targets.append(seat)
	else:
		for seat in range(2, seats): targets.append(seat)
		targets.append(1)
	for target in targets:
		DeathFixture.damage_into_dying(session, int(target), 1, -1)
		DeathFixture.drive_rescue(session, -1)
		session.advance()
	ctx.check(session.state.victory != null, "actual death settlement produces terminal state")
	if session.state.victory == null:
		ctx.end_test()
		return
	screen._refresh(true)
	ctx.eq(str(screen.obs.victory.winning_camp), camp, "expected camp wins")
	var before := Full.summaries(session)
	var original: Dictionary = screen.obs.duplicate(true)
	for player in original.players:
		var perspective := original.duplicate(true)
		perspective.observer_seat_id = player.seat_id
		ctx.eq(Result.player_won(perspective), str(player.camp_id) == camp, "camp determines outcome including eliminated teammates")
	screen.display_hold = 0.5
	screen._maybe_show_result()
	ctx.eq(screen.page, "table", "last feedback completes before result")
	screen.display_hold = 0
	screen._open_modal("log")
	screen._maybe_show_result()
	ctx.eq(screen.page, "table", "open modal delays result")
	screen._close_modal()
	screen._sync_plays()
	ctx.check(not screen.play_queue.is_empty(), "actual terminal events are queued for presentation")
	var damage_sounds := int(screen.ui_audio.played_counts.get("damage", 0))
	for tick in range(100):
		if screen.page != "table": break
		screen._process(10.0)
	ctx.check(int(screen.ui_audio.played_counts.get("damage", 0)) > damage_sounds, "settled health events play damage audio")
	ctx.eq(screen.page, "result", "terminal automatically opens result")
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await _settle()
		var result: Control = screen.page_root.get_node("MatchResult")
		ctx.eq(result.get_node("Outcome").text, "胜  利" if camp == "camp_lord" else "惜  败", "personal outcome shown")
		var panel: Control = result.get_node("Standings")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(panel.get_global_rect()), "standings fit viewport")
		var scroll: ScrollContainer = result.find_child("PlayersScroll", true, false)
		ctx.eq(scroll.get_child(0).get_child_count(), seats, "all players present")
		for child in result.get_node("Commands").get_children():
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(child.get_global_rect()), "result action reachable")
		await _capture("result%d_%s_%dx%d" % [seats, camp, dimensions.x, dimensions.y])
		scroll.scroll_vertical = 9999
		await process_frame
		ctx.check(scroll.get_global_rect().encloses(scroll.get_child(0).get_child(seats - 1).get_global_rect()), "last player reachable by scrolling")
	ctx.eq(Full.summaries(session), before, "result resize and scrolling do not change rules or RNG")
	await _click(screen.page_root.find_child("ReviewLog", true, false))
	ctx.check(screen.modal_root.visible, "log opens from result")
	screen._close_modal()
	await _click(screen.page_root.find_child("ReviewTable", true, false))
	ctx.eq(screen.page, "table", "review returns to terminal table")
	screen._maybe_show_result()
	ctx.eq(screen.page, "table", "result does not reopen repeatedly")
	await _click(screen.top_root.get_node("ShowResult"))
	ctx.eq(screen.page, "result", "result can be reopened")
	ctx.check(screen.model.save().ok, "terminal save succeeds")
	screen._load_game()
	screen.set_process(false)
	screen._sync_plays()
	var audio_before: Dictionary = screen.ui_audio.played_counts.duplicate()
	while not screen.play_queue.is_empty(): screen._show_play(screen.play_queue.pop_front())
	ctx.eq(screen.ui_audio.played_counts, audio_before, "load never replays historical event audio")
	screen.display_hold = 0
	screen._judgment_hold = 0
	screen._maybe_show_result()
	ctx.eq(screen.page, "result", "completed save opens result")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "result and terminal reload preserve rules")
	await _click(screen.page_root.find_child("Rematch", true, false))
	ctx.eq(screen.page, "select", "rematch enters hero selection")
	ctx.eq(int(screen.model.opening.seats), seats, "rematch retains player count")
	ctx.check(not screen._result_presented, "new match resets terminal presentation")
	screen._return_lobby()
	ctx.end_test()

func _settle() -> void:
	var pointer := InputEventMouseMotion.new()
	pointer.position = Vector2(8, 8)
	pointer.global_position = pointer.position
	root.push_input(pointer, false)
	await process_frame
	await process_frame
	await create_timer(0.24).timeout
