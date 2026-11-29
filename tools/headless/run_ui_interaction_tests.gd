extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Tracker = preload("res://src/presentation/ui/public_tracker.gd")
const UIModel = preload("res://src/presentation/ui/ui_session.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")
var ctx: RefCounted = Context.new()
var answers: int = 0
var play_count: int = 0
var settings_before: String = ""
var had_settings: bool = false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or FileAccess.file_exists(args[0] + "/results.md"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0]))
	had_settings = FileAccess.file_exists(UIModel.SETTINGS_PATH)
	if had_settings: settings_before = FileAccess.get_file_as_string(UIModel.SETTINGS_PATH)
	ctx.begin_suite("UI-01 actual signals, secrecy, timing and complete games")
	ctx.begin_test("pool sampling and public counter recycle semantics")
	ctx.eq(Pool.test_all().size(), 12, "explicit developer pool remains separate from originals")
	var first := Pool.shuffled(20261004, false)
	ctx.eq(first, Pool.shuffled(20261004, false), "UI sampling reproducible")
	var sampled_ids := []
	for hero in first: sampled_ids.append(hero.hero_id)
	ctx.eq(sampled_ids, ["ui_test_08", "ui_test_05", "ui_test_04", "ui_test_11",
		"ui_test_03", "ui_test_09", "ui_test_12", "ui_test_06",
		"ui_test_10", "ui_test_02", "ui_test_07", "ui_test_01"],
		"RngService migration preserves the previously recorded hero order")
	ctx.check(first != Pool.shuffled(20261005, false), "different UI stream")
	var unique := {}
	for hero in first: unique[hero.hero_id] = true
	ctx.eq(unique.size(), 12, "without replacement")
	var tracker := Tracker.new()
	var public := {"discard_pile": [], "main_deck_count": 140, "discard_pile_count": 0}
	ctx.eq(tracker.counter(public).total, 160, "no visible faces means all source cards are unseen")
	ctx.eq(tracker.counter(public).suits, [40, 40, 40, 40], "source deck starts with 40 of each suit")
	public.discard_pile = [tracker.cards[1], tracker.cards[43]]
	ctx.eq(tracker.counter(public).total, 158, "subtract current discard by original IDs")
	public.discard_pile = [tracker.cards[1]]
	ctx.eq(tracker.counter(public).total, 159, "recycled card returns to count without history leakage")
	public.discard_pile.clear()
	ctx.eq(tracker.counter(public).total, 160, "empty discard after shuffle resets counter")
	public["harvest_pools"] = [{"remaining_card_ids": [1, 10001]}]
	ctx.eq(tracker.counter(public).total, 159, "outside card in harvest is not part of the original 160-card deck")
	public.erase("harvest_pools")
	ctx.end_test()
	for seats in [5, 8]:
		ctx.begin_test("%d seats lobby, selection, actual controls, full game" % seats)
		var table := Screen.new()
		root.add_child(table)
		table.qa_pause = true
		table.model.slot = args[0] + "/slot%d.json" % seats
		table.model.set_speed(3, false)
		ctx.eq(table.page, "lobby", "default is lobby")
		ctx.check(table.model.runner == null, "no game before selection")
		ctx.check(_press(table.page_root, UI.text("pool")), "pool entry real signal")
		ctx.eq(table.page, "pool", "pool page")
		ctx.check(_press(table.page_root, ""), "hero detail tile signal")
		ctx.check(table.modal_root.visible and table.modal_kind == "hero", "detail window shown")
		table._close_modal()
		ctx.check(_press(table.page_root, UI.text("back")), "back from pool")
		table.setup_seed = 3 if seats == 5 else 2
		var mode_title := UI.text("five") if seats == 5 else UI.text("eight")
		ctx.check(_press_prefix(table.page_root, mode_title), "mode entry signal")
		ctx.eq(table.page, "select", "mandatory transition")
		ctx.eq(table.model.candidates.size(), 5, "exactly five randomly sampled candidates")
		ctx.check(table.model.runner == null, "no advance before confirmation")
		ctx.check(table.confirm_hero_button.disabled, "unselected confirm disabled")
		var identity: String = table.model.opening.identity
		ctx.check(not table.model.choose_hero("invalid"), "unknown hero rejected")
		var chosen: String = table.model.candidates[2].hero_id
		table.hero_buttons[chosen].pressed.emit()
		ctx.check(not table.confirm_hero_button.disabled, "selection enables confirm")
		ctx.check(_press(table.page_root, UI.text("confirm_hero")), "confirm real signal")
		ctx.eq(table.page, "table", "selected hero enters table")
		ctx.eq(table.obs.players[0].hero_id, chosen, "selected hero applied through factory")
		ctx.eq(table.obs.players[0].identity_id, identity, "preview identity preserved")
		for player in table.obs.players:
			ctx.check(not player.has("hand_card_ids") and not player.has("hand"), "opponent hand excluded")
			if player.seat_id != 1 and not player.is_lord: ctx.eq(player.identity_id, "", "opponent identity hidden")
		ctx.check(_press(table.top_root, UI.text("settings")), "settings entry")
		var before := Full.summaries(table.model.runner.session)
		var slider: HSlider = table.modal_content.get_node("AISpeed")
		ctx.eq(slider.value, 3.0, "default medium")
		slider.value = 5
		ctx.eq(table.model.delay_ms, 350, "slider applies fast")
		for controller in table.model.runner.registry.controllers.values():
			if controller.has_method("public_event_cursor"): ctx.eq(controller.think_delay_ms, 350, "every AI updated")
		table._process(1.0)
		ctx.eq(Full.summaries(table.model.runner.session), before, "modal blocks progression")
		ctx.check(_press(table.modal_content, UI.text("match")), "extensible match tab")
		ctx.check(is_instance_valid(table.seed_input), "seed control present")
		ctx.check(_press(table.modal_content, UI.text("new_seed")), "new seed real signal")
		ctx.check(table.setup_seed >= 1 and table.setup_seed <= 999999999, "new seed stays within input range")
		ctx.eq(int(table.seed_input.value), table.setup_seed, "new seed updates the input")
		ctx.eq(Full.summaries(table.model.runner.session), before, "lobby seed generation leaves the active session unchanged")
		var rng_before: Dictionary = table.model.runner.session.rng.snapshot()
		Pool.shuffled(table.setup_seed)
		ctx.eq(table.model.runner.session.rng.snapshot(), rng_before, "hero sampling never advances session RNG")
		table._close_modal()
		ctx.check(_press(table.top_root, UI.text("tracker")), "counter entry")
		ctx.eq(table._counter_labels.size(), 6, "total, four suits, deck counts")
		ctx.eq(table.tracker.counter(table.obs).total, 160 - table.obs.own_hand.size(), "own hand excluded, opponents' hidden hands remain unknown")
		table._close_modal()
		# Full signal integration uses zero waits; timing tested separately below.
		table.model.delay_ms = 0
		table.model.runner.set_presentation_delay(0)
		var finished := false
		var saw_card := false
		for tick in range(12000):
			if table.model.human_waiting():
				# Advance past the presentation hold without changing rule state.
				table._judgment_hold = 0
				table._refresh(true)
				var observation: Dictionary = table.model.view()
				var choice: Dictionary = AI.new().choose(observation, observation.pending_request)
				ctx.check(choice.get("ok", false), "legal visible human draft exists")
				if not choice.get("ok", false): break
				var payload: Dictionary = choice.payload
				var seq: int = table.model.runner.session.state.input_seq
				var staged := _stage(table, payload, observation.pending_request)
				ctx.check(staged, "actual choice signals: %s / %s / %s" % [observation.pending_request.kind_token, observation.pending_request.get("context", {}).get("reason", ""), str(payload)])
				if not staged: break
				var passing: bool = payload.get("pass", false) or payload.get("action_kind", "") == "pass"
				var title: String = UI.text("end_phase") if observation.pending_request.kind_token == "CHOOSE_ACTION" else UI.text("pass")
				if not passing: title = UI.text("play") if observation.pending_request.kind_token == "CHOOSE_ACTION" else UI.text("respond")
				if not passing and observation.pending_request.get("context", {}).get("reason", "") == "discard_phase": title = "确认弃牌"
				# Target picks and bagua panel buttons commit immediately. Other
				# choices stage a draft and require the normal confirmation bar.
				if not table._is_target_pick(observation.pending_request) and not table._is_baguazhen(observation.pending_request):
					var command: Button = table.action_root.get_node_or_null("Pass" if passing else "Confirm")
					var committed: bool = command != null and command.is_visible_in_tree() and not command.disabled
					if committed: command.pressed.emit()
					ctx.check(committed, "hand-above command signal: " + title + " / " + str(observation.pending_request.get("context", {}).get("reason", "")) + " / " + str(payload))
					if not committed: break
				ctx.eq(table.model.runner.session.state.input_seq, seq + 1, "one accepted input per signal")
				if table.model.runner.session.state.input_seq != seq + 1: break
				answers += 1
			else:
				ctx.check(table.model.step().get("ok", false), "AI wrapper continues")
			table._refresh()
			table._sync_plays()
			while not table.play_queue.is_empty():
				var play: Dictionary = table.play_queue.pop_front()
				table._show_play(play)
				if play.has("feedback"):
					var original_feedback: Dictionary = table.model.runner.session.journal.events[int(play.seq) - 1]
					ctx.eq(play.feedback.amount, original_feedback.amount, "health feedback equals settled amount")
					ctx.check(str(original_feedback.type) in ["DAMAGE_APPLIED", "HEALTH_RECOVERED"], "feedback only from actual settlement")
					continue
				if play.has("judgment"):
					ctx.eq(table._judgment_result, play.judgment, "actual public judgment displayed")
					continue
				ctx.check(table.recent_cards.size() <= 3, "three-card maximum")
				ctx.eq(table.recent_cards[-1].face.card_id, play.face.card_id, "actual public played card displayed")
				var definition: RefCounted = table.model.runner.session.catalog.definition(StringName(str(play.face.definition_id)))
				var usage: Label = table.recent_cards[-1].node.get_node("UsageLabel")
				if play.get("reveal", false):
					ctx.check(usage.text.ends_with("火攻展示"), "revealed hand card has a distinct public caption")
				elif play.get("discarded", false):
					ctx.check(usage.text.ends_with("过河拆桥弃置"), "public discarded card has a distinct discard caption")
				elif definition != null and not definition.tags.has("aoe"):
					ctx.check(usage.text.contains("对 ") and not usage.text.contains("未指定对象"), "actual non-AOE card displays its designated object: " + usage.text)
				else:
					ctx.check(usage.text.ends_with("使用"), "AOE caption does not enumerate targets")
				var original: Dictionary = table.model.runner.session.journal.events[int(play.seq) - 1]
				if str(original.type) == "CARD_USED" and not original.get("targets", []).is_empty():
					ctx.eq(play.targets, original.targets, "public projection retains actual declared targets")
				if original.has("dying_seat_id"):
					ctx.eq(play.targets, [original.dying_seat_id], "actual rescue displays the dying character")
				if str(original.type) == "CARD_USED" and str(original.get("definition_id", "")) == "wuxiekeji":
					ctx.check(not play.effect_target.is_empty(), "nullify displays a concrete public effect object")
					var scope: RefCounted = table.model.runner.session.kernel.scope(int(original.effect_scope_id))
					ctx.eq(play.effect_target.get("seat_id", -1), int(scope.source_seat_id), "nullify object names the actual opposing card owner")
					ctx.eq(play.effect_target.get("card_id", -1), int(scope.source_card_id), "nullify object identifies the actual opposing card")
				if not play.get("reveal", false):
					ctx.check(not table.obs.own_hand_card_ids.has(play.face.card_id) or play.seat != 1, "own played card leaves hand")
				play_count += 1
				saw_card = true
			var counter: Dictionary = table.tracker.counter(table.obs)
			var visible_ids := {}
			for key in ["discard_pile", "own_hand", "processing"]:
				for face in table.obs.get(key, []):
					if table.tracker.cards.has(int(face.card_id)): visible_ids[int(face.card_id)] = true
			for player in table.obs.players:
				for zone in ["equipment", "judgment", "treasure"]:
					for face in player.get(zone, []):
						if table.tracker.cards.has(int(face.card_id)): visible_ids[int(face.card_id)] = true
			for pool in table.obs.get("harvest_pools", []):
				for id in pool.remaining_card_ids:
					if table.tracker.cards.has(int(id)): visible_ids[int(id)] = true
			ctx.eq(counter.total, 160 - visible_ids.size(), "current visible cards excluded throughout game")
			ctx.eq(counter.total, counter.suits.reduce(func(a: int, b: int): return a + b, 0), "suit counts sum to total")
			if table.obs.victory.get("finished", false):
				finished = true
				break
			if tick % 100 == 0: await process_frame
		ctx.check(finished and saw_card, "complete real GUI game with card effects")
		ctx.eq(table.recent_cards.size(), 3, "last three persist")
		var summaries := Full.summaries(table.model.runner.session)
		ctx.check(_press(table.top_root, Words_text("prototype.008")), "save signal")
		ctx.check(_press(table.top_root, Words_text("prototype.009")), "load signal")
		ctx.eq(Full.summaries(table.model.runner.session), summaries, "load preserves three rule summaries")
		ctx.check(table.recent_cards.is_empty(), "load clears stale visual cards")
		table._clear_draft()
		table.draft = {"action_kind": "invalid"}
		table.selected_card = 1
		table._refresh(true)
		ctx.check(_press(table.action_root, UI.text("cancel")), "cancel real signal")
		ctx.check(table.draft.is_empty() and table.selected_card == -1, "cancel clears only UI draft")
		ctx.eq(Full.summaries(table.model.runner.session), summaries, "cancel has no rule changes")
		ctx.check(_press(table.top_root, UI.text("back")), "return lobby signal")
		ctx.check(table.model.runner == null and table.page == "lobby", "table released and lobby restored")
		root.remove_child(table)
		table.queue_free()
		await process_frame
		ctx.end_test()
	ctx.begin_test("AI nonblocking wait and changing current speed")
	var timing := UIModel.new()
	timing.set_speed(3, false)
	timing.prepare(3, 5, "normal")
	timing.choose_hero(timing.candidates[0].hero_id)
	timing.confirm_hero()
	timing.toggle_autoplay()
	var waited := false
	for tick in range(20):
		var answer: Dictionary = timing.step()
		if answer.get("waiting", false):
			waited = true
			break
	ctx.check(waited, "AI starts a real timed wait")
	var seq: int = timing.runner.session.state.input_seq
	ctx.check(timing.step().get("waiting", false), "immediate repeat stays nonblocking waiting")
	ctx.eq(timing.runner.session.state.input_seq, seq, "no input during wait")
	timing.set_speed(5, false)
	ctx.check(timing.step().get("waiting", false), "speed change respects new wait")
	var deadline := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < deadline: await process_frame
	ctx.check(timing.step().get("ok", false), "decision after actual elapsed fast delay")
	ctx.eq(timing.runner.session.state.input_seq, seq + 1, "one AI input only after delay")
	timing.close()
	ctx.end_test()
	if had_settings:
		var setting_file := FileAccess.open(UIModel.SETTINGS_PATH, FileAccess.WRITE)
		setting_file.store_string(settings_before)
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(UIModel.SETTINGS_PATH))
	var file := FileAccess.open(args[0] + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("UI-01 真实控件与整局自验", "A-UI / B-UI / C-UI / D-UI v1.0", "run_ui_interaction_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	print("HUMAN_ANSWERS=%d PUBLIC_CARD_EFFECTS=%d" % [answers, play_count])
	quit(0 if ctx.all_passed() else 1)

func Words_text(key: String) -> String:
	return preload("res://src/presentation/prototype/prototype_words.gd").text(key)

func _stage(table: Control, payload: Dictionary, request: Dictionary) -> bool:
	if payload.get("pass", false) or payload.get("action_kind", "") == "pass": return true
	match request.kind_token:
		"CHOOSE_ACTION":
			for action in request.actions:
				var matched: bool = payload.get("action_kind") == action.name
				for key in ["card_id", "targets", "effect_scope_id", "forced_slash_target_seat_id"]:
					if action.has(key) and payload.get(key) != action[key]: matched = false
				if not matched: continue
				if action.name == "use_vision_slash":
					if not _press(table.own_root, "丈八蛇矛"): return false
					var materials: Array = table.obs.get("own_hand_card_ids", []).slice(0, 2)
					for card in table.hand_scroll.get_child(0).get_children():
						if materials.has(card.get_meta("card_id")) and not card.disabled:
							card.pressed.emit()
					for seat in action.get("targets", []):
						if not _press_seat(table, int(seat)): return false
				elif action.has("skill_id"):
					if not _press(table.own_root, str(action.get("skill_label", action.skill_id))): return false
				elif action.has("card_id"):
					if not _press(table.hand_root, table._card_text(int(action.card_id)).replace(" ", "\n\n")): return false
					if action.name == "recast":
						if not _press(table.action_root, "重铸"): return false
					elif table._is_collateral_selection():
						if not _press_seat(table, int(action.targets[0])): return false
						if not _press_seat(table, int(action.forced_slash_target_seat_id)): return false
					elif table._is_chain_selection() or table._is_variable_target_selection() or table.draft.is_empty():
						for seat in action.get("targets", []):
							if not _press_seat(table, int(seat)): return false
				else:
					if not _press(table.own_root, str(action.get("skill_label", action.get("skill_id", "")))): return false
				ctx.check(not table.side_root.visible, "play choices use hand, portraits and action bar without popup")
				for card in payload.get("card_ids", []):
					if not _press(table.hand_root, table._card_text(card).replace(" ", "\n\n")): return false
				return true
			return false
		"CHOOSE_CARDS":
			if request.get("context", {}).get("reason", "") == "nullify_window":
				if not _press(table.judgment_root, "是 · 选择无懈可击"): return false
				for card in payload.get("card_ids", []):
					if not _press(table.hand_root, table._card_text(int(card)).replace(" ", "\n\n")): return false
				return true
			for card in payload.get("card_ids", []):
				if request.get("context", {}).get("reason", "") == "harvest_choose":
					if not table.harvest_buttons.has(int(card)) or table.harvest_buttons[int(card)].disabled: return false
					table.harvest_buttons[int(card)].pressed.emit()
				elif not _press(table.choices_root, table._card_text(card)): return false
		"CHOOSE_TARGETS":
			for seat in payload.targets:
				if not _press_seat(table, int(seat)) and not _press(table.choices_root, Words_text("prototype.086") % table._seat_number(int(seat))): return false
		_:
			if table._is_baguazhen(request):
				var option := str(payload.get("option", ""))
				if option not in ["use_baguazhen", "decline"] or not is_instance_valid(table.judgment_panel): return false
				var node_name := "BaguaYes" if option == "use_baguazhen" else "BaguaNo"
				var responses: HBoxContainer = table.judgment_panel.get_node_or_null("Responses")
				if responses == null or str(responses.get_meta("request_id", "")) != str(request.request_id): return false
				var button: Button = responses.get_node_or_null(NodePath(node_name))
				if button == null or not button.is_visible_in_tree() or button.disabled: return false
				button.pressed.emit()
				return true
			if table._is_target_pick(request):
				var option := str(payload.get("option", ""))
				var node_name := "HandBack1" if option == "random_hand" else "PublicCard" + option.trim_prefix("card:")
				for button in table.target_pick_buttons:
					if button.name == node_name and not button.disabled:
						button.pressed.emit()
						return true
				return false
			if not _press(table.choices_root, table._option_text(payload.get("option"))): return false
			if payload.has("rank"): table.draft["rank"] = payload.rank
	return true

func _press_seat(table: Control, seat: int) -> bool:
	var parent: Control = table.own_root if seat == 1 else table.table_root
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
