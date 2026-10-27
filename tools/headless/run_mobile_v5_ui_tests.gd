extends "res://tools/headless/run_honglian_ui_tests.gd"

func _h_verify_strip() -> void:
	await process_frame
	var previous: Button = null
	for id in ["huiwu", "shilian", "zhouli", "guangyin"]:
		var button := _h_button(id)
		ctx.check(button.is_visible_in_tree(), "fixed button visible " + id)
		ctx.check(screen._safe_rect().encloses(button.get_global_rect()), "safe button " + id)
		ctx.check(not button.get_global_rect().intersects(screen.hand_root.get_global_rect()), "outside hand " + id)
		ctx.check(not button.get_global_rect().intersects(screen.action_root.get_global_rect()), "outside actions " + id)
		if previous != null:
			ctx.check(previous.get_global_rect().end.x <= button.global_position.x, "horizontal buttons do not overlap")
		previous = button

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/mobile_v5_ui"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	screen = Screen.new()
	screen.mobile_layout = true
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("mobile_v5_controls")
	for dimensions in [Vector2i(1280,720), Vector2i(1200,540), Vector2i(1200,900)]:
		root.min_size = Vector2i.ZERO
		root.size = dimensions
		await process_frame
		await process_frame
		await _h_library_ui()
		for seats in [5,8]:
			await _h_selection_ui(seats)
			ctx.begin_test("mobile bands %s %d seats" % [dimensions, seats])
			await process_frame
			await process_frame
			var safe: Rect2 = screen._safe_rect()
			for control in [screen.top_root,screen.table_root,screen.action_root,screen.hand_root,screen.own_root]:
				ctx.check(safe.encloses(control.get_global_rect()), "core region in safe area")
			ctx.check(screen.table_root.get_global_rect().end.y <= screen.action_root.global_position.y, "table above actions")
			ctx.check(screen.action_root.get_global_rect().end.y <= screen.hand_root.global_position.y, "actions above hand")
			ctx.check(not screen.own_root.get_global_rect().intersects(screen.hand_root.get_global_rect()), "hand and hero separate")
			var strip: Control = screen.own_root.get_node("SkillStrip")
			ctx.check(strip.is_visible_in_tree(), "new hero skills visible")
			ctx.check(safe.encloses(strip.get_global_rect()), "skill strip in safe area")
			ctx.check(not strip.get_global_rect().intersects(screen.action_root.get_global_rect()), "skills separate from actions")
			for child in strip.get_children():
				ctx.check(strip.get_global_rect().encloses(child.get_global_rect()), "skill content fits band")
			await _capture("mobile_%dx%d_%d" % [dimensions.x, dimensions.y,seats])
			ctx.end_test()
		await _h_huiwu_ui()
		await _h_stone_ui()
		await _h_zhouli_ui()
		await _h_guangyin_ui()
	ctx.begin_test("cleanup")
	ctx.check(await CleanupH.dispose_screen(self,screen), "resources released")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("Mobile v5 actual controls", "Godot viewport mouse input and actual rectangles; three aspect ratios, five/eight seats, new hero abilities, save/load and cleanup.", "run_mobile_v5_ui_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
