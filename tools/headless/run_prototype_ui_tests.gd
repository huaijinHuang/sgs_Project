extends SceneTree
const Table = preload("res://src/presentation/prototype/prototype_table.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Words = preload("res://src/presentation/prototype/prototype_words.gd")
const Model = preload("res://src/presentation/prototype/prototype_session.gd")
var ctx: RefCounted = Context.new()
var kinds: Dictionary = {}
var answers: int = 0
var refresh_times: Array = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or FileAccess.file_exists(args[0] + "/results.md"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0]))
	ctx.begin_suite("prototype_actual_control_signals")
	for seats in [5, 8]:
		ctx.begin_test("%d seats actual controls and complete human game" % seats)
		var table := Table.new()
		root.add_child(table)
		table.qa_pause = true
		table.model.slot = args[0] + "/slot%d.json" % seats
		table.model.delay_ms = 0
		table.setup_seats = seats
		# Public seat-1 role only: ensure the GUI suite exercises an opening action,
		# rather than only responses followed by an early death. No experiment seeds.
		var chosen_seed := 0
		for seed_value in range(1, 65):
			var probe := Model.new()
			probe.delay_ms = 0
			probe.start(seed_value, seats, "normal")
			var lord: bool = probe.view().players[0].is_lord
			probe.close()
			if lord:
				chosen_seed = seed_value
				break
		ctx.check(chosen_seed > 0, "public human-lord opening found for UI coverage")
		print("GUI_COVERAGE seats=%d seed=%d human_lord=true" % [seats, chosen_seed])
		table.seed_input.value = chosen_seed
		table.seat_picker.select(1 if seats == 8 else 0)
		ctx.check(_press(table.settings_root, Words.text("prototype.059")), "start button signal")
		await process_frame
		var seed_widget: Object = table.seed_input
		var finished := false
		for tick in range(10000):
			if table.model.human_waiting():
				table._refresh(true)
				var observation: Dictionary = table.model.view()
				var choice: Dictionary = AI.new().choose(observation, observation.pending_request)
				ctx.check(choice.ok, "visible suggested legal payload exists")
				if not choice.ok: break
				var payload: Dictionary = choice.payload
				var request: Dictionary = observation.pending_request
				kinds[request.kind_token] = true
				var staged := _stage(table, payload, request)
				ctx.check(staged, "actual choice control signal selected")
				if not staged: break
				var seq: int = table.model.runner.session.state.input_seq
				if payload.get("pass", false) or payload.get("action_kind", "") == "pass":
					ctx.check(_press(table.choices_root, Words.text("prototype.066")), "pass button signal")
				else: ctx.check(_press(table.choices_root, Words.text("prototype.065")), "confirm button signal")
				ctx.eq(table.model.runner.session.state.input_seq, seq + 1, "GUI input accepted exactly once")
				answers += 1
			else:
				var step: Dictionary = table.model.step()
				ctx.check(step.get("ok", false), "AI continues through same wrapper")
				if not step.get("ok", false): break
			var started := Time.get_ticks_usec()
			table._refresh()
			refresh_times.append(Time.get_ticks_usec() - started)
			if table.model.view().victory.get("finished", false):
				finished = true
				break
			if tick % 50 == 0: await process_frame
		ctx.check(finished, "complete actual GUI-human game")
		ctx.check(table.seed_input == seed_widget, "settings control retained across all game refreshes")
		ctx.check(_press(table, Words.text("prototype.008")), "save button signal")
		ctx.check(_press(table, Words.text("prototype.009")), "load button signal")
		ctx.check(_press(table, Words.text("prototype.010")), "autoplay button signal")
		ctx.check(table.model.autoplay, "real UI toggles controller")
		ctx.check(_press(table, Words.text("prototype.011")), "takeover button signal")
		ctx.check(not table.model.autoplay, "real UI takes over")
		table.model.close()
		root.remove_child(table)
		table.queue_free()
		await process_frame
		ctx.end_test()
	ctx.begin_test("actual request coverage")
	ctx.check(kinds.has("CHOOSE_ACTION") and kinds.has("CHOOSE_CARDS"), "actual actions and responses exercised")
	ctx.end_test()
	var timings := refresh_times.duplicate()
	timings.sort()
	var metrics := {"human_answers": answers, "request_kinds": kinds.keys(), "refresh_samples": timings.size(),
		"refresh_p95_us": timings[int(timings.size() * 0.95)] if not timings.is_empty() else 0,
		"refresh_max_us": timings[-1] if not timings.is_empty() else 0,
		"note": "Headless actual Control signal integration; not a human subjective latency measurement"}
	var json_file := FileAccess.open(args[0] + "/metrics.json", FileAccess.WRITE)
	json_file.store_string(JSON.stringify(metrics, "\t"))
	json_file.close()
	var file := FileAccess.open(args[0] + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("可玩原型真实控件信号整局验证", "B v1.3.9 / C-PROTOTYPE v1.0", "run_prototype_ui_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	print(JSON.stringify(metrics))
	quit(0 if ctx.all_passed() else 1)

func _stage(table: Control, payload: Dictionary, request: Dictionary) -> bool:
	if payload.get("pass", false) or payload.get("action_kind", "") == "pass": return true
	match request.kind_token:
		"CHOOSE_ACTION":
			for action in request.actions:
				var matched: bool = payload.get("action_kind") == action.name
				for key in ["card_id", "targets", "effect_scope_id", "forced_slash_target_seat_id"]:
					if action.has(key) and payload.get(key) != action[key]: matched = false
				if not matched: continue
				if not _press(table.choices_root, table._action_text(action)): return false
				for card in payload.get("card_ids", []):
					if not _press(table.hand_root, table._card_text(card).replace(" ", "\n\n")): return false
				return true
			return false
		"CHOOSE_CARDS":
			for card in payload.card_ids:
				if not _press(table.choices_root, table._card_text(card)): return false
		"CHOOSE_TARGETS":
			for seat in payload.targets:
				if not _press(table.choices_root, Words.text("prototype.086") % table._seat_number(int(seat))): return false
		_:
			if not _press(table.choices_root, table._option_text(payload.get("option"))): return false
			if payload.has("rank"): table.draft["rank"] = payload.rank
	return true

func _press(node: Node, label: String) -> bool:
	if node is Button and node.text == label and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press(child, label): return true
	return false
