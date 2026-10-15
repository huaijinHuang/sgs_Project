extends SceneTree
## Independent Art & UI/UX Review Automation Driver for SGS Project
## Runs GUI games (5-player & 8-player), captures window states, tests scaling, targeted scenarios, and FX frames.

const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Tracker = preload("res://src/presentation/ui/public_tracker.gd")
const UIModel = preload("res://src/presentation/ui/ui_session.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const UniformAI = preload("res://src/ai/controllers/uniform_ai_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const PlayerController = preload("res://src/presentation/controllers/player_controller.gd")

var output_dir: String = ""
var capture_manifest: Dictionary = {}
var table: Control

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		output_dir = args[0]
	else:
		output_dir = "res://UI与交互/04_Gemini审查/independent_review_20261011"
	
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	print("OUTPUT_DIR: %s" % output_dir)
	
	root.size = Vector2i(1440, 900)
	table = Screen.new()
	root.add_child(table)
	table.qa_pause = true
	table.model.slot = output_dir + "/review_slot.json"
	
	print("--- PART 1: FIVE-PLAYER MATCH ---")
	await _run_five_player_match()
	
	print("--- PART 2: EIGHT-PLAYER MATCH ---")
	await _run_eight_player_match()
	
	print("--- PART 3: TARGETED UI SCENARIOS ---")
	await _run_targeted_ui_scenarios()
	
	print("--- PART 4: DYNAMIC FX CONSECUTIVE FRAMES ---")
	await _run_fx_consecutive_frames()
	
	# Save manifest
	var file := FileAccess.open(output_dir + "/capture_manifest.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(capture_manifest, "\t"))
		file.close()
	
	print("INDEPENDENT_REVIEW_COMPLETE. Total captures: %d" % capture_manifest.size())
	table.model.close()
	quit(0)

func _capture(image_name: String) -> void:
	for i in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	var filename := "%s.png" % image_name
	var filepath := output_dir + "/" + filename
	var err := img.save_png(filepath)
	
	var info := {
		"filename": filename,
		"viewport_size": [root.size.x, root.size.y],
		"image_size": [img.get_width(), img.get_height()],
		"page": table.page,
		"pending_request": table.obs.get("pending_request", {}).get("kind_token", ""),
		"recent_cards_count": table.recent_cards.size(),
		"result_code": err
	}
	capture_manifest[image_name] = info
	print("CAPTURED: %s (%dx%d, code=%d)" % [filename, img.get_width(), img.get_height(), err])

func _settle() -> void:
	for i in range(3):
		await process_frame
	table._layout()
	for i in range(2):
		await process_frame

func _run_five_player_match() -> void:
	root.size = Vector2i(1440, 900)
	table._show_page("lobby")
	await _settle()
	await _capture("01_match5_lobby_1440x900")
	
	# Pool modal inspection
	table._show_page("pool")
	await _settle()
	table._open_hero_detail(Pool.all()[0])
	await _settle()
	await _capture("02_match5_pool_modal_1440x900")
	table._close_modal()
	table._return_lobby()
	await _settle()
	
	# 5-player mode entry
	table.setup_seed = 20261011
	_press_prefix(table.page_root, UI.text("five"))
	await _settle()
	await _capture("03_match5_select_initial_1440x900")
	
	# Hero selection
	var chosen: String = table.model.candidates[1].hero_id
	table.hero_buttons[chosen].pressed.emit()
	await _settle()
	await _capture("04_match5_select_chosen_1440x900")
	
	# Confirm hero
	_press(table.page_root, UI.text("confirm_hero"))
	await _settle()
	await _capture("05_match5_table_initial_1440x900")
	
	# Modals inspection on table
	_press(table.top_root, UI.text("settings"))
	await _settle()
	await _capture("06_match5_settings_operation_1440x900")
	
	# Switch to FX tab
	_press(table.modal_content, "特效")
	await _settle()
	await _capture("07_match5_settings_fx_1440x900")
	
	# Switch to match tab
	_press(table.modal_content, UI.text("match"))
	await _settle()
	await _capture("08_match5_settings_match_1440x900")
	table._close_modal()
	await _settle()
	
	# Tracker
	_press(table.top_root, UI.text("tracker"))
	await _settle()
	await _capture("09_match5_tracker_1440x900")
	table._close_modal()
	await _settle()
	
	# Battle Log
	_press(table.top_root, UI.text("log"))
	await _settle()
	await _capture("10_match5_log_1440x900")
	table._close_modal()
	await _settle()
	
	# Interactive match progression
	table.model.delay_ms = 0
	table.model.runner.set_presentation_delay(0)
	
	var captured_staged := false
	var captured_flight := false
	var captured_feedback := false
	var captured_response := false
	
	for tick in range(12000):
		if table.model.human_waiting():
			table._judgment_hold = 0
			table._refresh(true)
			var observation: Dictionary = table.model.view()
			var req: Dictionary = observation.pending_request
			
			if not captured_response and req.kind_token in ["CHOOSE_CARDS", "CHOOSE_TARGETS"] and req.get("context", {}).get("reason", "") != "harvest_choose":
				await _capture("15_match5_response_prompt_1440x900")
				captured_response = true
			
			var choice: Dictionary = AI.new().choose(observation, req)
			if not choice.get("ok", false):
				choice = UniformAI.new().choose(observation, req)
			if not choice.get("ok", false) and req.get("can_pass", false):
				choice = {"ok": true, "payload": {"kind": req.kind_token, "pass": true}}
			if not choice.get("ok", false) and req.kind_token == "CHOOSE_ACTION":
				choice = {"ok": true, "payload": {"kind": "CHOOSE_ACTION", "action_kind": "pass"}}
			if not choice.get("ok", false):
				print("AI choose fallback failed on human wait: ", req)
				table.model.step()
				continue
			var payload: Dictionary = choice.payload
			
			var staged := _stage(table, payload, req)
			if not staged:
				table.model.submit(payload)
			else:
				if not captured_staged and req.kind_token == "CHOOSE_ACTION" and payload.get("action_kind") == "use_card":
					table._refresh(true)
					await _settle()
					await _capture("11_match5_action_staged_1440x900")
					captured_staged = true
				
				var passing: bool = payload.get("pass", false) or payload.get("action_kind", "") == "pass"
				var title: String = UI.text("end_phase") if req.kind_token == "CHOOSE_ACTION" else UI.text("pass")
				if not passing:
					title = UI.text("play") if req.kind_token == "CHOOSE_ACTION" else UI.text("respond")
				var pressed := false
				if not table._is_target_pick(req) and not table._is_baguazhen(req):
					pressed = _press(table.action_root, title)
				if not pressed:
					table.model.submit(payload)
		else:
			table.model.step()
		
		table._refresh()
		table._sync_plays()
		while not table.play_queue.is_empty():
			var play: Dictionary = table.play_queue.pop_front()
			table._show_play(play)
			if not captured_flight and play.has("face"):
				table.battle_effects.advance(0.12)
				await _capture("12_match5_card_flight_1440x900")
				captured_flight = true
			if not captured_feedback and play.has("feedback") and not play.recovery:
				table.battle_effects.advance(0.25)
				await _capture("13_match5_damage_feedback_1440x900")
				captured_feedback = true
		
		if table.obs.victory.get("finished", false):
			break
		if tick % 60 == 0:
			await process_frame
	
	# End of 5-player game
	table._refresh(true)
	await _settle()
	await _capture("14_match5_settlement_finished_1440x900")
	
	# Scaling test on 5-player table: 1100x800
	root.size = Vector2i(1100, 800)
	await _settle()
	await _capture("16_match5_table_1100x800")
	
	# Fullscreen test
	table._toggle_fullscreen()
	await _settle()
	await _capture("17_match5_table_fullscreen")
	table._toggle_fullscreen()
	root.size = Vector2i(1440, 900)
	await _settle()

func _run_eight_player_match() -> void:
	root.size = Vector2i(1440, 900)
	table._return_lobby()
	await _settle()
	
	table.setup_seed = 20261012
	_press_prefix(table.page_root, UI.text("eight"))
	await _settle()
	
	# Select hero
	var chosen: String = table.model.candidates[0].hero_id
	table.hero_buttons[chosen].pressed.emit()
	_press(table.page_root, UI.text("confirm_hero"))
	await _settle()
	await _capture("18_match8_table_initial_1440x900")
	
	# 1100x800 scaling check for 8-player table
	root.size = Vector2i(1100, 800)
	await _settle()
	await _capture("19_match8_table_initial_1100x800")
	root.size = Vector2i(1440, 900)
	await _settle()
	
	table.model.delay_ms = 0
	table.model.runner.set_presentation_delay(0)
	
	var captured_mid := false
	for tick in range(16000):
		if table.model.human_waiting():
			table._judgment_hold = 0
			table._refresh(true)
			var observation: Dictionary = table.model.view()
			var req: Dictionary = observation.pending_request
			var choice: Dictionary = AI.new().choose(observation, req)
			if not choice.get("ok", false):
				choice = UniformAI.new().choose(observation, req)
			if not choice.get("ok", false) and req.get("can_pass", false):
				choice = {"ok": true, "payload": {"kind": req.kind_token, "pass": true}}
			if not choice.get("ok", false) and req.kind_token == "CHOOSE_ACTION":
				choice = {"ok": true, "payload": {"kind": "CHOOSE_ACTION", "action_kind": "pass"}}
			if not choice.get("ok", false):
				print("AI choose 8p fallback failed on human wait: ", req)
				table.model.step()
				continue
			var payload: Dictionary = choice.payload
			_stage(table, payload, req)
			var passing: bool = payload.get("pass", false) or payload.get("action_kind", "") == "pass"
			var title: String = UI.text("end_phase") if req.kind_token == "CHOOSE_ACTION" else UI.text("pass")
			if not passing:
				title = UI.text("play") if req.kind_token == "CHOOSE_ACTION" else UI.text("respond")
			var pressed := false
			if not table._is_target_pick(req) and not table._is_baguazhen(req):
				pressed = _press(table.action_root, title)
			if not pressed:
				table.model.submit(payload)
		else:
			table.model.step()
		
		table._refresh()
		table._sync_plays()
		while not table.play_queue.is_empty():
			table._show_play(table.play_queue.pop_front())
		
		if not captured_mid and tick > 150 and table.recent_cards.size() >= 2:
			await _settle()
			await _capture("20_match8_midgame_1440x900")
			captured_mid = true
		
		if table.obs.victory.get("finished", false):
			break
		if tick % 60 == 0:
			await process_frame
	
	table._refresh(true)
	await _settle()
	await _capture("21_match8_settlement_finished_1440x900")
	
	# 8-player settlement at 1100x800
	root.size = Vector2i(1100, 800)
	await _settle()
	await _capture("22_match8_settlement_finished_1100x800")
	root.size = Vector2i(1440, 900)
	await _settle()

func _run_targeted_ui_scenarios() -> void:
	root.size = Vector2i(1440, 900)
	
	# Scenario A: Baguazhen prompt and judgment
	var session_bagua := _start_fixture_session(5, Fixture.C_SHA_BLACK)
	Fixture.give(session_bagua, 2, [Fixture.C_SHA_BLACK])
	Fixture.place_equipment(session_bagua, 1, Fixture.C_EQ_BAGUA)
	Fixture.give(session_bagua, 1, [Fixture.C_SHAN_HEART])
	for turn in range(2, 7):
		var adv: Dictionary = Fixture.auto(session_bagua, {"stop_at_turn": turn})
		if session_bagua.pending_request() != null and session_bagua.pending_request().seat_id == 2: break
	Fixture.advance_to_play(session_bagua)
	Fixture.set_deck_top_matching(session_bagua, "red")
	Fixture.use_card(session_bagua, 2, Fixture.C_SHA_BLACK, [1])
	session_bagua.advance()
	table.model.runner.registry.register(1, PlayerController.new())
	table._refresh(true)
	await _settle()
	await _capture("23_targeted_bagua_prompt_1440x900")
	
	# Reply yes to Bagua
	if is_instance_valid(table.judgment_panel):
		var btn: Button = table.judgment_panel.get_node_or_null("Responses/BaguaYes") as Button
		if btn != null:
			btn.pressed.emit()
	session_bagua.advance()
	table._refresh(true)
	table._sync_plays()
	while not table.play_queue.is_empty():
		table._show_play(table.play_queue.pop_front())
	await _settle()
	await _capture("24_targeted_bagua_result_1440x900")
	
	# Scenario B: Multi-layer Wuxie Chain
	var session_wuxie := _start_fixture_session(5, Fixture.C_LEBUSISHU)
	Fixture.place_judgment(session_wuxie, 1, Fixture.C_LEBUSISHU, 1)
	Fixture.give(session_wuxie, 1, [Fixture.C_WUXIE_E])
	Fixture.place_on_deck_top(session_wuxie, Fixture.C_SHA_BLACK)
	session_wuxie.advance()
	table.model.runner.registry.register(1, PlayerController.new())
	table._refresh(true)
	await _settle()
	await _capture("25_targeted_wuxie_chain_1440x900")
	
	# Scenario C: Harvest (五谷丰登) pool
	var session_harvest := _start_fixture_session(5, Fixture.C_WUGU)
	var harvest_helper = preload("res://tests/unit/test_f4a_harvest_pool.gd").new()
	var dummy_ctx = Context.new()
	harvest_helper._start_harvest_until_choose(session_harvest, dummy_ctx, "harvest review")
	table.model.runner.registry.register(1, PlayerController.new())
	table._refresh(true)
	await _settle()
	await _capture("26_targeted_harvest_pool_1440x900")
	
	# Scenario D: Delayed Trick Judgment (闪电判定)
	var session_delayed := _start_fixture_session(5, Fixture.C_SHANDIAN)
	Fixture.place_judgment(session_delayed, 1, Fixture.C_SHANDIAN, 1)
	Fixture.place_on_deck_top(session_delayed, Fixture.C_SHA_BLACK)
	session_delayed.advance()
	Fixture.cards_request(session_delayed, 1, [])
	session_delayed.advance()
	table._refresh(true)
	table._sync_plays()
	while not table.play_queue.is_empty():
		table._show_play(table.play_queue.pop_front())
	await _settle()
	await _capture("27_targeted_judgment_display_1440x900")
	
	# Scenario E: Target Pick (顺手牵羊 / 过河拆桥)
	var session_pick := _start_fixture_session(5, Fixture.C_GUOHE)
	Fixture.give(session_pick, 1, [Fixture.C_GUOHE])
	Fixture.give(session_pick, 2, [Fixture.C_SHA_RED, Fixture.C_SHAN_HEART])
	Fixture.place_equipment(session_pick, 2, Fixture.C_EQ_BAGUA)
	Fixture.advance_to_play(session_pick)
	table._refresh(true)
	table._card_clicked(Fixture.C_GUOHE)
	table._seat_clicked(2)
	_press(table.action_root, "确认出牌")
	for i in range(10):
		session_pick.advance()
		table._refresh(true)
		if table._is_target_pick(table.obs.pending_request): break
		var req: RefCounted = session_pick.pending_request()
		if req != null and req.context.get("reason", "") == "nullify_window":
			if req.seat_id == 1: _press(table.action_root, "放弃响应")
			else: Fixture.cards_request(session_pick, req.seat_id, [])
	table.model.runner.registry.register(1, PlayerController.new())
	table._refresh(true)
	await _settle()
	await _capture("28_targeted_target_pick_1440x900")
	
	root.size = Vector2i(1100, 800)
	await _settle()
	await _capture("29_targeted_target_pick_1100x800")
	root.size = Vector2i(1440, 900)
	await _settle()

func _run_fx_consecutive_frames() -> void:
	root.size = Vector2i(1440, 900)
	table._return_lobby()
	await _settle()
	table.setup_seed = 20261011
	_press_prefix(table.page_root, UI.text("five"))
	await _settle()
	var chosen: String = table.model.candidates[0].hero_id
	table.hero_buttons[chosen].pressed.emit()
	_press(table.page_root, UI.text("confirm_hero"))
	await _settle()
	table.battle_effects.set_enabled(true)
	
	var origin := Vector2(720, 750)
	var destination := Vector2(720, 480)
	var targets := [Vector2(950, 240)]
	var center := Vector2(950, 240)
	
	# Slash
	table.battle_effects.clear_effects()
	table.battle_effects.play_card("slash", origin, destination, targets)
	for f in range(8):
		table.battle_effects.advance(0.09)
		await _settle()
		await _capture("fx_slash_f%02d" % f)
	
	# Fire
	table.battle_effects.clear_effects()
	table.battle_effects.play_card("fire", origin, destination, targets)
	for f in range(8):
		table.battle_effects.advance(0.09)
		await _settle()
		await _capture("fx_fire_f%02d" % f)
	
	# Thunder
	table.battle_effects.clear_effects()
	table.battle_effects.play_card("thunder", origin, destination, targets)
	for f in range(8):
		table.battle_effects.advance(0.09)
		await _settle()
		await _capture("fx_thunder_f%02d" % f)
	
	# Ward (Shan)
	table.battle_effects.clear_effects()
	table.battle_effects.play_card("ward", origin, destination, targets)
	for f in range(8):
		table.battle_effects.advance(0.09)
		await _settle()
		await _capture("fx_ward_f%02d" % f)
	
	# Heal (Peach)
	table.battle_effects.clear_effects()
	table.battle_effects.play_card("heal", origin, destination, targets)
	for f in range(8):
		table.battle_effects.advance(0.09)
		await _settle()
		await _capture("fx_heal_f%02d" % f)
	
	# Damage feedback text
	table.battle_effects.clear_effects()
	table.battle_effects.feedback("slash", center, 1, false)
	for f in range(8):
		table.battle_effects.advance(0.11)
		await _settle()
		await _capture("fx_damage_feedback_f%02d" % f)
	
	# Heal feedback text
	table.battle_effects.clear_effects()
	table.battle_effects.feedback("heal", center, 1, true)
	for f in range(8):
		table.battle_effects.advance(0.11)
		await _settle()
		await _capture("fx_heal_feedback_f%02d" % f)

# --- Helper Setup Methods ---

func _start_fixture_session(seats: int, trick: int) -> RefCounted:
	if table.model.runner != null: table.model.close()
	table.model.start(20261007, seats)
	table.model.runner.attach(Fixture.new_session(20261007, seats, StringName("classic_identity_%d" % seats)))
	table.model._cursor = 0
	table.model.events.clear()
	table._reset_plays()
	table._show_page("table")
	table.set_process(false)
	var session: RefCounted = table.model.runner.session
	Fixture.give(session, 1, [trick])
	Fixture.give(session, 2, [Fixture.C_SHA_RED, Fixture.C_SHAN_HEART, Fixture.C_TAO_HEART])
	return session

# --- Button & Signal Simulation ---

func _press_seat(tbl: Control, seat: int) -> bool:
	var parent: Control = tbl.own_root if seat == 1 else tbl.table_root
	for child in parent.get_children():
		if child is Button and child.name == "Seat%d" % seat:
			child.pressed.emit()
			return true
	return false

func _press(node: Node, label: String) -> bool:
	if node is Button and node.text == label and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press(child, label): return true
	return false

func _press_prefix(node: Node, label: String) -> bool:
	if node is Button and node.text.begins_with(label) and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if _press_prefix(child, label): return true
	return false

func Words_text(key: String) -> String:
	return preload("res://src/presentation/prototype/prototype_words.gd").text(key)

func _stage(tbl: Control, payload: Dictionary, request: Dictionary) -> bool:
	if payload.get("pass", false) or payload.get("action_kind", "") == "pass": return true
	match request.kind_token:
		"CHOOSE_ACTION":
			for action in request.actions:
				var matched: bool = payload.get("action_kind") == action.name
				for key in ["card_id", "targets", "effect_scope_id", "forced_slash_target_seat_id"]:
					if action.has(key) and payload.get(key) != action[key]: matched = false
				if not matched: continue
				if action.name == "use_vision_slash":
					if not _press(tbl.own_root, "丈八蛇矛"): return false
					for seat in action.get("targets", []):
						if not _press_seat(tbl, int(seat)): return false
				elif action.has("card_id"):
					if not _press(tbl.hand_root, tbl._card_text(int(action.card_id)).replace(" ", "\n\n")): return false
					if action.name == "recast":
						if not _press(tbl.action_root, "重铸"): return false
					elif tbl._is_collateral_selection():
						if not _press_seat(tbl, int(action.targets[0])): return false
						if not _press_seat(tbl, int(action.forced_slash_target_seat_id)): return false
					elif tbl._is_chain_selection() or tbl._is_variable_target_selection() or tbl.draft.is_empty():
						for seat in action.get("targets", []):
							if not _press_seat(tbl, int(seat)): return false
				else:
					if not _press(tbl.own_root, str(action.get("skill_label", action.get("skill_id", "")))): return false
				for card in payload.get("card_ids", []):
					if not _press(tbl.hand_root, tbl._card_text(card).replace(" ", "\n\n")): return false
				return true
			return false
		"CHOOSE_CARDS":
			if request.get("context", {}).get("reason", "") == "nullify_window":
				if not _press(tbl.judgment_root, "是 · 选择无懈可击"): return false
				for card in payload.get("card_ids", []):
					if not _press(tbl.hand_root, tbl._card_text(int(card)).replace(" ", "\n\n")): return false
				return true
			for card in payload.get("card_ids", []):
				if request.get("context", {}).get("reason", "") == "harvest_choose":
					if not tbl.harvest_buttons.has(int(card)) or tbl.harvest_buttons[int(card)].disabled: return false
					tbl.harvest_buttons[int(card)].pressed.emit()
				else:
					if not _press(tbl.choices_root, tbl._card_text(card)):
						if not _press(tbl.hand_root, tbl._card_text(int(card)).replace(" ", "\n\n")): return false
		"CHOOSE_TARGETS":
			for seat in payload.targets:
				if not _press(tbl.choices_root, Words_text("prototype.086") % tbl._seat_number(int(seat))): return false
		_:
			if tbl._is_baguazhen(request):
				var option := str(payload.get("option", ""))
				if option not in ["use_baguazhen", "decline"] or not is_instance_valid(tbl.judgment_panel): return false
				var node_name := "BaguaYes" if option == "use_baguazhen" else "BaguaNo"
				var responses: HBoxContainer = tbl.judgment_panel.get_node_or_null("Responses")
				if responses == null or str(responses.get_meta("request_id", "")) != str(request.request_id): return false
				var btn: Button = responses.get_node_or_null(NodePath(node_name))
				if btn == null or not btn.is_visible_in_tree() or btn.disabled: return false
				btn.pressed.emit()
				return true
			if tbl._is_target_pick(request):
				var option := str(payload.get("option", ""))
				var node_name := "HandBack1" if option == "random_hand" else "PublicCard" + option.trim_prefix("card:")
				for btn in tbl.target_pick_buttons:
					if btn.name == node_name and not btn.disabled:
						btn.pressed.emit()
						return true
				return false
			if not _press(tbl.choices_root, tbl._option_text(payload.get("option"))): return false
			if payload.has("rank"): tbl.draft["rank"] = payload.rank
	return true
