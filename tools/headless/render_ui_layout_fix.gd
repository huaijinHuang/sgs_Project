extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Version = preload("res://src/version_declaration.gd")
var screen: Control
var output: String
var layout: Dictionary = {}
var ctx: RefCounted = Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	output = args[0]
	if FileAccess.file_exists(output + "/results.md"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1100, 800)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.model.slot = output + "/layout_slot.json"
	ctx.begin_suite("UI-01 HF-01/HF-02 actual rendered geometry")
	for seats in [5, 8]:
		screen.setup_seed = 3 if seats == 5 else 2
		screen._begin_mode(seats)
		screen._select_hero(screen.model.candidates[0].hero_id)
		screen._confirm_hero()
		screen.model.delay_ms = 0
		screen.model.runner.set_presentation_delay(0)
		await _capture("table%d_min_empty" % seats)
		for tick in range(6000):
			if screen.model.human_waiting():
				var view: Dictionary = screen.model.view()
				var choice: Dictionary = AI.new().choose(view, view.pending_request)
				if not choice.get("ok", false): break
				screen.model.submit(choice.payload)
			else: screen.model.step()
			screen._refresh()
			screen._sync_plays()
			while not screen.play_queue.is_empty():
				screen._show_play(screen.play_queue.pop_front())
				if screen.recent_cards.size() == 1 and not layout.has("table%d_min_one" % seats):
					screen.position_recent_cards(false)
					await _capture("table%d_min_one" % seats)
			if screen.recent_cards.size() == 3 and screen.model.human_waiting(): break
		ctx.check(screen.recent_cards.size() == 3, "three real public plays in %d-seat game" % seats)
		var before := Full.summaries(screen.model.runner.session)
		for dimensions in [Vector2i(1100, 800), Vector2i(1200, 800), Vector2i(1440, 800), Vector2i(1100, 900), Vector2i(1440, 900)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.position_recent_cards(false)
			await _capture("table%d_%dx%d_three" % [seats, dimensions.x, dimensions.y])
		ctx.eq(Full.summaries(screen.model.runner.session), before, "resize and display preserve all rule summaries")
		await _extra_checks(seats)
		screen._return_lobby()
		root.size = Vector2i(1100, 800)
		await process_frame
		screen._layout()
	var file := FileAccess.open(output + "/layout.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(layout, "\t"))
	file.close()
	file = FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("UI 布局、文字与滚动自验", "%s / %s / %s" % [Version.UI_ARCHITECTURE_VERSION, Version.UI_LAYOUT_VERSION, Version.UI_ASSETS_VERSION], str(get_script().resource_path)))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _extra_checks(_seats: int) -> void:
	pass

func _bounds(node: Control) -> Rect2:
	return Rect2(node.global_position, node.size)

func _record(node: Control) -> Dictionary:
	return {"position": [node.global_position.x, node.global_position.y], "size": [node.size.x, node.size.y]}

func _capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	ctx.begin_test(name)
	var caption: Control = screen.table_root.get_node("PublicAreaLabel")
	var title: Control = screen.phase_title
	var note: Control = screen.phase_note
	var viewport := Rect2(Vector2.ZERO, Vector2(root.size))
	for text in [caption, title, note]:
		ctx.check(viewport.encloses(_bounds(text)), "information fully within viewport")
	ctx.check(not _bounds(title).intersects(_bounds(note)), "phase and deck text separated")
	for child in screen.top_root.get_children():
		if child == title or child == note: continue
		if child is Control:
			ctx.check(not _bounds(title).intersects(_bounds(child)), "phase clear of top controls")
			ctx.check(not _bounds(note).intersects(_bounds(child)), "deck text clear of top controls")
	var obstacles: Array = [screen.action_root, screen.hand_root, screen.own_root]
	if screen.side_root.visible: obstacles.append(screen.side_root)
	for child in screen.table_root.get_children():
		if child is Button: obstacles.append(child)
	for obstacle in obstacles:
		ctx.check(not _bounds(caption).intersects(_bounds(obstacle)), "public caption clear of seats and interactive regions")
	var cards: Array = []
	for play in screen.recent_cards:
		var card: Control = play.node
		cards.append(_record(card))
		ctx.check(viewport.encloses(_bounds(card)), "public card fully within viewport")
		for text in [caption, title, note]:
			ctx.check(not _bounds(card).intersects(_bounds(text)), "public cards do not cover information")
		for obstacle in obstacles:
			ctx.check(not _bounds(card).intersects(_bounds(obstacle)), "public cards clear of seats and interactive regions")
	ctx.check(_bounds(caption).end.y <= screen._public_anchor().y, "caption sits above actual public cards")
	var result := root.get_texture().get_image().save_png(output + "/" + name + ".png")
	ctx.eq(result, OK, "actual GPU screenshot saved")
	layout[name] = {"viewport": [root.size.x, root.size.y], "phase_title": _record(title), "phase_note": _record(note),
		"public_label": _record(caption), "public_cards": cards, "action_bar": _record(screen.action_root),
		"request_kind": screen.obs.get("pending_request", {}).get("kind_token", ""), "result": result}
	ctx.end_test()
	print("CAPTURE %s result=%d" % [name, result])
