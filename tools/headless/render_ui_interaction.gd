extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
var screen: Control
var output: String
var layout: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1, 2]:
		quit(1)
		return
	output = args[0]
	if FileAccess.file_exists(output + "/lobby.png"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.model.slot = output + "/render_slot.json"
	if args.size() == 2 and args[1] == "hero_detail":
		screen._show_page("pool")
		screen._open_hero_detail(preload("res://src/presentation/ui/hero_pool.gd").all()[0])
		await _capture("hero_detail")
		screen.model.close()
		quit()
		return
	await _capture("lobby")
	screen._show_page("pool")
	await _capture("hero_pool")
	screen.setup_seed = 3
	screen._begin_mode(5)
	await _capture("transition_unselected")
	screen._select_hero(screen.model.candidates[2].hero_id)
	await _capture("transition_selected")
	screen._confirm_hero()
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	screen._refresh(true)
	await _capture("table5")
	for action in screen.obs.get("pending_request", {}).get("actions", []):
		if action.name == "use_card" and action.get("targets", []).size() > 0:
			screen._card_clicked(int(action.card_id))
			screen._seat_clicked(int(action.targets[0]))
			screen._choose_action(action)
			break
	await _capture("selected_card_target")
	screen._clear_draft()
	screen._refresh(true)
	screen.model.set_speed(3, false)
	screen.model.toggle_autoplay()
	screen.model.step()
	screen._refresh(true)
	await _capture("ai_waiting")
	screen.model.toggle_autoplay()
	screen._refresh(true)
	screen._open_modal("settings")
	await _capture("settings_operation")
	screen.modal_tab = "match"
	screen._open_modal("settings")
	await _capture("settings_match")
	screen._close_modal()
	screen._open_modal("tracker")
	await _capture("tracker")
	screen._close_modal()
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	var response := false
	for tick in range(6000):
		if screen.model.human_waiting():
			var view: Dictionary = screen.model.view()
			if screen.recent_cards.size() == 3 and view.pending_request.kind_token != "CHOOSE_ACTION":
				response = true
				break
			var choice: Dictionary = AI.new().choose(view, view.pending_request)
			if not choice.get("ok", false): break
			screen.model.submit(choice.payload)
		else: screen.model.step()
		screen._refresh()
		screen._sync_plays()
		while not screen.play_queue.is_empty(): screen._show_play(screen.play_queue.pop_front())
		if screen.obs.victory.get("finished", false): break
	await create_timer(0.3).timeout
	await _capture("three_cards_response" if response else "three_cards")
	screen._open_modal("tracker")
	await _capture("tracker_after_play")
	screen._close_modal()
	# Freeze actual request/card state for the minimum-window inspection.
	root.size = Vector2i(1100, 800)
	await process_frame
	screen._layout()
	await _capture("table5_min")
	screen._return_lobby()
	await _capture("lobby_min")
	screen.setup_seed = 2
	screen._begin_mode(8)
	await _capture("transition8_min")
	screen._select_hero(screen.model.candidates[0].hero_id)
	screen._confirm_hero()
	screen.model.delay_ms = 0
	screen.model.runner.set_presentation_delay(0)
	screen._refresh(true)
	await _capture("table8_min")
	root.size = Vector2i(1440, 900)
	await process_frame
	screen._layout()
	await _capture("table8")
	for tick in range(6000):
		if screen.model.human_waiting():
			var view: Dictionary = screen.model.view()
			var choice: Dictionary = AI.new().choose(view, view.pending_request)
			if not choice.get("ok", false): break
			screen.model.submit(choice.payload)
		else: screen.model.step()
		screen._refresh()
		screen._sync_plays()
		while not screen.play_queue.is_empty(): screen._show_play(screen.play_queue.pop_front())
		if screen.obs.victory.get("finished", false): break
	await create_timer(0.3).timeout
	await _capture("terminal8")
	screen._open_modal("log")
	await _capture("public_log")
	screen._close_modal()
	var saved_slot: String = screen.model.slot
	screen.model.slot = output + "/missing.json"
	screen._load_game()
	screen.model.slot = saved_slot
	await _capture("failed_load_retains_table")
	var file := FileAccess.open(output + "/layout.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(layout, "\t"))
	file.close()
	screen.model.close()
	quit()

func _capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var result := img.save_png(output + "/" + name + ".png")
	var seats := {}
	for node in screen.table_root.get_children():
		if node is Button: seats[str(node.tooltip_text)] = {"position": [node.global_position.x, node.global_position.y], "size": [node.size.x, node.size.y]}
	layout[name] = {"viewport": [root.size.x, root.size.y], "screen": [screen.size.x, screen.size.y],
		"seats": seats, "page": screen.page, "request_kind": screen.obs.get("pending_request", {}).get("kind_token", ""),
		"public_cards": screen.recent_cards.size(), "result": result}
	print("CAPTURE %s result=%d" % [name, result])
