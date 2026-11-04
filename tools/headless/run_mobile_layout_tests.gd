extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")
var ctx: RefCounted = Context.new()
var screen: Control
var output := "res://.local/android/layout_tests"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): output = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("Android profile and desktop layout")
	for mobile in [false, true]:
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1440, 900)
		screen = Screen.new()
		screen.mobile_layout = mobile
		root.add_child(screen)
		screen.qa_pause = true
		screen.set_process(false)
		screen.model.slot = output + "/slot.json"
		screen.ui_audio.configure(false, 0)
		for dimensions in [Vector2i(1280, 720), Vector2i(1200, 540), Vector2i(1200, 900)] if mobile else [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			await process_frame
			screen._layout()
			for seats in [5, 8]:
				ctx.begin_test("mobile=%s %s %d seats" % [mobile, dimensions, seats])
				screen._return_lobby()
				await process_frame
				_check(screen.page_root.find_child("Mode%d" % seats, true, false), "mode entry")
				screen.setup_seed = 20261023
				screen._begin_mode(seats)
				await process_frame
				ctx.eq(screen.model.candidates.size(), 5, "exactly five random candidates")
				for button in screen.hero_buttons.values(): _check(button, "hero candidate")
				_check(screen.confirm_hero_button, "confirm hero")
				screen._select_hero(screen.model.candidates[0].hero_id)
				screen._confirm_hero()
				await process_frame
				await process_frame
				_check(screen.hand_root, "hand area")
				_check(screen.own_root, "own hero")
				_check(screen.action_root, "response actions")
				ctx.check(not screen.hand_root.get_global_rect().intersects(screen.own_root.get_global_rect()), "hand and own hero do not overlap")
				var own_seat: int = int(screen.obs.get("observer_seat_id", 1))
				for player in screen.obs.players:
					if int(player.seat_id) != own_seat:
						_check(screen.table_root.get_node("Seat%d" % int(player.seat_id)), "opponent")
				var before := Full.summaries(screen.model.runner.session)
				screen._layout()
				ctx.eq(Full.summaries(screen.model.runner.session), before, "layout preserves rule state and RNG")
				if args.has("capture"):
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(output + "/%s_%dx%d_%d.png" % ["mobile" if mobile else "desktop", dimensions.x, dimensions.y, seats])
				ctx.end_test()
		ctx.begin_test("audio and model cleanup")
		ctx.check(await Cleanup.dispose_screen(self, screen), "audio resources released")
		ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("Android layout foundation", "Actual Godot controls; geometry and state checks. Device input is verified separately with ADB.", "run_mobile_layout_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _check(control: Control, description: String) -> void:
	ctx.check(control != null and Rect2(screen.global_position, screen.size).encloses(control.get_global_rect()), description + " stays in viewport")
