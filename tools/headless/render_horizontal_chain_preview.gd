extends "res://tools/headless/run_chain_harvest_ui_tests.gd"
## Render the actual chained hero cards, including the smallest full-equipment portrait.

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
	screen.model.slot = output + "/preview_slot.json"
	ctx.begin_suite("horizontal_chain_preview")
	for seats in [5, 8]:
		for equipped in [false, true]:
			ctx.begin_test("%d seats, full equipment=%s" % [seats, equipped])
			_start(seats)
			var session: RefCounted = screen.model.runner.session
			Fixture.set_chained(session, 1, true)
			Fixture.set_chained(session, 2, true)
			if equipped:
				for id in [Fixture.C_EQ_QINGLONG, Fixture.C_EQ_BAGUA, Fixture.C_EQ_ZHUAHUANG, Fixture.C_EQ_CHITU]:
					ctx.check(Fixture.place_equipment(session, 1, id).ok, "place own equipment")
				for id in [Fixture.C_EQ_CIXIONG, Fixture.C_EQ_BAIYIN, Fixture.C_EQ_JUEYING, Fixture.C_EQ_DAWAN]:
					ctx.check(Fixture.place_equipment(session, 2, id).ok, "place opponent equipment")
			ctx.check(Fixture.advance_to_play(session), "reach play")
			screen._refresh(true)
			for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
				root.size = dimensions
				await process_frame
				screen._layout()
				screen.set_process(false)
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var title := "chain%d_%s_%dx%d" % [seats, "equipped" if equipped else "plain", dimensions.x, dimensions.y]
				var rendered := root.get_texture().get_image()
				ctx.eq(rendered.save_png(output + "/" + title + ".png"), OK, "save table")
				for entry in [{"card": screen.own_root.get_node("Seat1"), "suffix": "own"}, {"card": screen.table_root.get_node("Seat2"), "suffix": "opponent"}]:
					var card: Control = entry.card
					var rect := Rect2i(card.global_position - Vector2(4, 4), card.size + Vector2(8, 8))
					ctx.eq(rendered.get_region(rect).save_png(output + "/" + title + "_" + str(entry.suffix) + ".png"), OK, "save hero detail")
			ctx.end_test()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)
