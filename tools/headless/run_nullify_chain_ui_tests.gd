extends "res://tools/headless/run_judgment_ui_tests.gd"
const TrickFrame = preload("res://src/rules/settlement/trick_frame.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const ChainAudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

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
	ctx.begin_suite("nullify_chain_conditions_and_insertions")
	for seats in [5, 8]:
		for layers in range(1, 5):
			for use in [false, true]: await _multi_nullify(seats, layers, use)
		await _resumed_branch(seats)
		await _inserted_trick(seats)
		await _inserted_rescue(seats)
		await _aoe_targets(seats)
		await _long_history(seats)
		for trick in [Fixture.C_LEBUSISHU, Fixture.C_BINGLIANG, Fixture.C_SHANDIAN]:
			for suit in range(4):
				for rank in (range(1, 14) if trick == Fixture.C_SHANDIAN else [7]):
					_condition_matrix(seats, trick, suit, rank)
		for choice in [[Fixture.C_LEBUSISHU, "heart", 7], [Fixture.C_LEBUSISHU, "spade", 7], [Fixture.C_BINGLIANG, "club", 7], [Fixture.C_BINGLIANG, "diamond", 7], [Fixture.C_SHANDIAN, "spade", 2], [Fixture.C_SHANDIAN, "spade", 9], [Fixture.C_SHANDIAN, "spade", 10], [Fixture.C_SHANDIAN, "heart", 7]]:
			await _treasure_result(seats, int(choice[0]), str(choice[1]), int(choice[2]))
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write report")
	else: file.store_string(ctx.to_markdown("多人无懈、插入结算与判定条件 UI 回归", "actual mouse, public scope history, exact outcomes and all lightning suit/rank combinations", "run_nullify_chain_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	await ChainAudioCleanup.dispose_screen(self, screen)
	quit(0 if ctx.all_passed() else 1)

func _expire_display() -> void:
	screen._judgment_hold = 0
	screen._refresh(true)

func _to_seat(session: RefCounted, seat: int) -> bool:
	for index in range(100):
		var boundary: RefCounted = session.advance()
		if str(boundary.status) != "NEED_INPUT": return false
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("reason", "") != "nullify_window": return false
		if request.seat_id == seat:
			_expire_display()
			return true
		if not Fixture.cards_request(session, request.seat_id, []).accepted: return false
	return false

func _assert_window(session: RefCounted, depth: int, source: int, trick: int, target: int = 1) -> void:
	var window: Dictionary = screen.obs.nullify_window
	ctx.eq(window.depth, depth, "exact active chain depth")
	ctx.eq(window.source_seat_id, source, "current response card owner")
	ctx.eq(window.trick_face.card_id, trick, "original trick retained")
	ctx.eq(window.target_seat_id, target, "current affected target retained")
	ctx.eq(window.expected_effective, depth % 2 == 0, "if no further nullify, exact pending outcome")
	ctx.eq(window.use_effective, depth % 2 == 1, "human effective nullify has opposite outcome")
	ctx.check(screen.judgment_panel.get_node("ExpectedEffect").text.contains("生效" if depth % 2 == 0 else "失效"), "pending effect visible")
	ctx.check(screen.judgment_panel.get_node("UseEffect").text.contains("恢复原锦囊效果" if depth % 2 == 1 else "抵消原锦囊效果"), "human intent visible before selecting hand")
	ctx.check(screen.judgment_panel.get_node("UseEffect").text.contains("若生效"), "intent is conditional on later counters")
	ctx.check(screen.judgment_panel.get_node("Prompt").text.contains("本次只影响当前目标"), "single target scope explicit")
	if depth > 0:
		ctx.check(screen.judgment_panel.get_node("RespondingTo").text.contains(screen._settlement_player(source)), "full owner name in responding prompt")
		ctx.check(screen.judgment_panel.get_node("RespondingTo").text.contains(screen._settlement_player(source)), "text identifies responding nullify owner")
	for id in session.zones.cards_in(session.store.player(2).hand_zone_id):
		ctx.check(not screen.faces.has(id), "other unplayed response cards remain private")
	var spectator := Observe.build(session.kernel, -2, "spectator")
	ctx.eq(spectator.nullify_window, window, "only public history projected")
	ctx.check(not spectator.pending_request.has("card_candidates"), "spectator has no private response candidates")

func _multi_nullify(seats: int, layers: int, use_human: bool) -> void:
	ctx.begin_test("%d seats %d foreign layers, human use=%s" % [seats, layers, use_human])
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	var ids := [Fixture.C_WUXIE_A, Fixture.C_WUXIE_B, Fixture.C_WUXIE_C, Fixture.C_WUXIE_D]
	for index in range(layers): ctx.check(Fixture.give(session, index + 2, [ids[index]]), "give separate player a response card")
	await _click(_panel_button("No"))
	for index in range(layers):
		ctx.check(_to_seat(session, index + 2), "reach designated foreign responder")
		ctx.check(Fixture.cards_request(session, index + 2, [ids[index]]).accepted, "foreign player uses physical nullify")
		ctx.check(_to_seat(session, 1), "reach human at exact new layer")
		_assert_window(session, index + 1, index + 2, Fixture.C_LEBUSISHU)
		ctx.eq(screen.obs.nullify_window.history.size(), index + 1, "one row for each physical card")
		if index + 1 < layers: await _click(_panel_button("No"))
	var before := Full.summaries(session)
	if layers == 4 and not use_human:
		for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.set_process(false)
			_assert_window(session, 4, 5, Fixture.C_LEBUSISHU)
			ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.judgment_panel.get_global_rect()), "deep panel fits viewport")
			ctx.check(not screen.judgment_panel.get_global_rect().intersects(screen.hand_root.get_global_rect()), "deep panel leaves hand usable")
			await _capture("chain%d_depth4_%dx%d" % [seats, dimensions.x, dimensions.y])
		ctx.eq(Full.summaries(session), before, "layout preserves rules and RNG")
		ctx.check(screen.model.save().ok, "save four nested nullifies")
		screen._load_game()
		screen.set_process(false)
		session = screen.model.runner.session
		ctx.eq(Full.summaries(session), before, "nested load preserves authoritative state")
		_assert_window(session, 4, 5, Fixture.C_LEBUSISHU)
	if use_human:
		await _click(_panel_button("Yes"))
		await _click(_hand(Fixture.C_WUXIE_E))
		_assert_window(session, layers, layers + 1, Fixture.C_LEBUSISHU)
		await _click(_panel_button("Use"))
	else: await _click(_panel_button("No"))
	_drive_to_play(session)
	var effective := (layers + (1 if use_human else 0)) % 2 == 0
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 1 if effective else 0, "actual delayed effect agrees with predicted final chain")
	for index in range(layers): ctx.eq(session.store.card(ids[index]).current_zone_id, &"zone:discard_pile", "every used foreign card cleaned up")
	ctx.eq(session.store.card(Fixture.C_WUXIE_E).current_zone_id, &"zone:discard_pile" if use_human else session.store.player(1).hand_zone_id, "only selected human card used")
	screen._refresh(true)
	screen._sync_plays()
	var result := _closed_display(Fixture.C_LEBUSISHU, 1)
	ctx.check(not result.is_empty(), "closed window publishes a final display")
	if not result.is_empty():
		screen._show_play(result)
		ctx.eq(screen._judgment_result.window.trick_nullified, not effective, "final conclusion uses resolved scope")
		ctx.check(screen.judgment_panel.get_node("Title").text.contains("未被抵消" if effective else "已失效"), "final conclusion visible")
		ctx.check(_panel_button("Yes") == null, "closed window cannot be answered again")
		if layers == 4 and not use_human: await _capture("chain%d_final" % seats)
	ctx.end_test()

func _closed_display(trick: int, target: int) -> Dictionary:
	for play in screen.play_queue:
		var state: Dictionary = play.get("judgment", {})
		if state.get("nullify_result", false) and int(state.window.trick_face.card_id) == trick and int(state.window.target_seat_id) == target: return play
	return {}

func _resumed_branch(seats: int) -> void:
	ctx.begin_test("%d seats countered branch resumes original window with history" % seats)
	var session := _start(seats, Fixture.C_LEBUSISHU)
	ctx.check(Fixture.place_judgment(session, 1, Fixture.C_LEBUSISHU, 2).ok, "foreign original delayed source")
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "foreign nullify")
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUXIE_B, Fixture.C_WUXIE_E]), "human counters and later re-nullify")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "foreign first nullify")
	ctx.check(_to_seat(session, 1), "human counter question")
	_assert_window(session, 1, 2, Fixture.C_LEBUSISHU)
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	await _click(_panel_button("Use"))
	for index in range(50):
		session.advance()
		_expire_display()
		if session.pending_request().seat_id == 1 and int(screen.obs.nullify_window.depth) == 0: break
		ctx.check(Fixture.cards_request(session, session.pending_request().seat_id, []).accepted, "pass until original window resumes")
	_assert_window(session, 0, 2, Fixture.C_LEBUSISHU)
	ctx.eq(screen.obs.nullify_window.history.size(), 2, "previous branch retained")
	ctx.check(screen.obs.nullify_window.history[0].nullified, "foreign first nullify explicitly countered")
	ctx.check(not screen.obs.nullify_window.history[0].active, "countered branch is outside active path")
	var first: Label = screen.judgment_panel.get_node("NullifyHistory").find_child("Layer1", true, false)
	ctx.check(first != null and first.text.contains("已被抵消"), "retired branch visibly marked countered")
	await _capture("branch%d_resumed" % seats)
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_B))
	await _click(_panel_button("Use"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 0, "new nullify cancels original after prior countered branch")
	ctx.end_test()

func _inserted_trick(seats: int) -> void:
	ctx.begin_test("%d seats inserted trick owns independent nullify chain and restores outer response" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "outer foreign nullify")
	await _click(_panel_button("No"))
	ctx.check(_to_seat(session, 2), "outer responder")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_WUXIE_A]).accepted, "outer nullify")
	ctx.check(_to_seat(session, 1), "outer human counter")
	var outer_id := str(screen.obs.pending_request.request_id)
	var outer_scope: int = screen.obs.nullify_window.scope_id
	var outer_cursor: int = session.kernel.scope(outer_scope).cursor
	ctx.check(Fixture.move_to_zone(session, Fixture.C_WUZHONG, &"zone:processing").ok, "inserted trick public card")
	session.kernel.consume_pending_request()
	var inner := TrickFrame.new()
	inner.source_seat_id = 3
	inner.target_seat_ids = [3]
	inner.local["card_id"] = Fixture.C_WUZHONG
	session.kernel.push_frame(inner)
	ctx.check(_to_seat(session, 1), "human responds to inserted trick")
	_assert_window(session, 0, 3, Fixture.C_WUZHONG, 3)
	ctx.eq(screen.obs.suspended_nullify_windows.size(), 1, "one suspended outer chain")
	ctx.eq(screen.obs.suspended_nullify_windows[0].scope_id, outer_scope, "outer scope retained")
	ctx.check(screen.judgment_panel.get_node("Condition").text.contains("外层暂停：乐不思蜀"), "outer context displayed during insertion")
	ctx.check(screen.judgment_panel.get_node("RespondingTo").text.contains(screen._settlement_player(3)), "response clearly refers to inner source")
	await _capture("insert%d_inner" % seats)
	var before := Full.summaries(session)
	screen._nullify_reply(outer_id, true)
	ctx.eq(Full.summaries(session), before, "old outer response cannot answer insertion")
	ctx.check(screen.model.save().ok, "save inserted trick over open outer chain")
	screen._load_game()
	screen.set_process(false)
	session = screen.model.runner.session
	ctx.eq(Full.summaries(session), before, "inserted load preserves both stacks")
	ctx.eq(screen.obs.suspended_nullify_windows[0].scope_id, outer_scope, "load restores suspended context")
	var inner_id := str(screen.obs.pending_request.request_id)
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	await _click(_panel_button("Use"))
	for index in range(100):
		session.advance()
		var pending: RefCounted = session.pending_request()
		if pending.seat_id == 1 and int(pending.context.get("effect_scope_id", -1)) == outer_scope: break
		ctx.check(Fixture.cards_request(session, pending.seat_id, []).accepted, "finish inserted counter window")
	_expire_display()
	ctx.eq(int(session.pending_request().context.get("effect_scope_id", -1)), outer_scope, "outer human response reissued")
	_assert_window(session, 1, 2, Fixture.C_LEBUSISHU)
	ctx.eq(screen.obs.nullify_window.scope_id, outer_scope, "exact outer scope restored")
	ctx.eq(screen.obs.suspended_nullify_windows.size(), 0, "insertion completed")
	ctx.eq(session.kernel.scope(outer_scope).cursor, outer_cursor, "outer ask cursor preserved")
	before = Full.summaries(session)
	screen._nullify_reply(inner_id, false)
	ctx.eq(Full.summaries(session), before, "old inner response cannot answer restored outer")
	await _capture("insert%d_restored" % seats)
	screen._sync_plays()
	var result := _closed_display(Fixture.C_WUZHONG, 3)
	ctx.check(not result.is_empty(), "insertion final result exists")
	if not result.is_empty():
		screen._show_play(result)
		ctx.check(screen._judgment_result.window.trick_nullified, "inner trick was canceled")
		ctx.check(_hand(Fixture.C_WUXIE_E) == null or _hand(Fixture.C_WUXIE_E).disabled, "result hold blocks response hand")
		before = Full.summaries(session)
		screen._nullify_reply(str(screen.obs.pending_request.request_id), false)
		ctx.eq(Full.summaries(session), before, "cannot answer restored question behind result display")
		_expire_display()
	await _click(_panel_button("No"))
	_drive_to_play(session)
	ctx.eq(Fixture.actions(session, "judgment_effective").size(), 0, "inner nullify does not cancel outer foreign nullify")
	ctx.end_test()

func _inserted_rescue(seats: int) -> void:
	ctx.begin_test("%d seats dying insertion shows paused trick and reasks exact response" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU, [Fixture.C_WUXIE_E])
	var before_scope: int = screen.obs.nullify_window.scope_id
	Fixture.damage_into_dying(session, 3, 1, 2, 1)
	screen._refresh(true)
	ctx.eq(screen.obs.pending_request.get("context", {}).get("reason", ""), "rescue_dying", "rescue owns the current request")
	ctx.check(not screen.obs.suspended_nullify_windows.is_empty(), "outer chain paused during rescue")
	ctx.check(screen.judgment_panel.has_node("SuspendedNotice"), "paused context notice displayed")
	var resumed := Fixture.auto(session, {"stop_at_reason": "nullify_window"})
	ctx.eq(str(resumed.stop_reason), "stop_at_reason", "resume outer nullify after rescue")
	_expire_display()
	ctx.eq(screen.obs.nullify_window.scope_id, before_scope, "original scope restored")
	ctx.eq(screen.obs.nullify_window.source_seat_id, 1, "restored owner correct")
	ctx.end_test()

func _aoe_targets(seats: int) -> void:
	ctx.begin_test("%d seats AOE cancels only current target, then resets next target" % seats)
	var session := _start(seats, Fixture.C_NANMAN)
	ctx.check(Fixture.give(session, 1, [Fixture.C_WUXIE_E]), "human can protect current AOE target")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_NANMAN, range(2, seats + 1)).accepted, "use AOE")
	session.advance()
	_expire_display()
	var target: int = screen.obs.nullify_window.target_seat_id
	_assert_window(session, 0, 1, Fixture.C_NANMAN, target)
	ctx.eq(screen.obs.nullify_window.target_count, seats - 1, "all AOE targets listed in progress")
	ctx.eq(screen.obs.nullify_window.target_index, 1, "first target progress")
	var hp: int = session.store.player(target).health
	await _click(_panel_button("Yes"))
	await _click(_hand(Fixture.C_WUXIE_E))
	await _click(_panel_button("Use"))
	ctx.check(_to_seat(session, 1), "own counter window")
	await _click(_panel_button("No"))
	ctx.check(_to_seat(session, 1), "next target own initial window")
	ctx.check(int(screen.obs.nullify_window.target_seat_id) != target, "next target is a different character")
	ctx.eq(screen.obs.nullify_window.target_index, 2, "second target progress")
	ctx.check(screen.obs.nullify_window.history.is_empty(), "no old target's nullify history mixed in")
	ctx.eq(session.store.player(target).health, hp, "first canceled target takes no AOE damage")
	await _capture("aoe%d_next_target" % seats)
	ctx.end_test()

func _long_history(seats: int) -> void:
	ctx.begin_test("%d seats all 7 nullifies remain readable and scrollable" % seats)
	var session := _setup_judgment(seats, Fixture.C_LEBUSISHU)
	var ids: Array = []
	for id in session.state.card_id_list():
		if str(session.store.card(int(id)).definition_id) == "wuxiekeji": ids.append(int(id))
	for index in range(ids.size()): ctx.check(Fixture.give(session, 1 + index % seats, [ids[index]]), "distribute full physical nullify deck")
	session.kernel.consume_pending_request()
	for index in range(ids.size()):
		var owner := 1 + index % seats
		ctx.check(_to_seat(session, owner), "reach long chain responder")
		ctx.check(Fixture.cards_request(session, owner, [ids[index]]).accepted, "extend long chain")
	ctx.check(_to_seat(session, 1), "human receives seventh-layer question")
	ctx.eq(screen.obs.nullify_window.depth, ids.size(), "full physical chain depth")
	ctx.eq(screen.obs.nullify_window.history.size(), ids.size(), "all uses retained")
	await process_frame
	var scroll: ScrollContainer = screen.judgment_panel.get_node("NullifyHistory")
	ctx.check(scroll.get_v_scroll_bar().max_value > scroll.size.y, "long history scrolls instead of clipping")
	ctx.check(scroll.scroll_vertical > 0, "latest layer visible by default")
	await _capture("long%d_history" % seats)
	ctx.end_test()

func _condition_matrix(seats: int, trick: int, suit: int, rank: int) -> void:
	ctx.begin_test("%d seats judgment %d / suit %d rank %d" % [seats, trick, suit, rank])
	var session := _setup_judgment(seats, trick)
	var judge := -1
	for id in session.state.card_id_list():
		var card: RefCounted = session.store.card(int(id))
		if card.suit == suit and card.rank == rank and int(id) != trick:
			judge = int(id)
			break
	ctx.check(judge > 0 and Fixture.place_on_deck_top(session, judge), "set actual requested suit/rank")
	var hp: int = session.store.player(1).health
	ctx.check(Fixture.cards_request(session, 1, []).accepted, "decline nullify before judgment")
	_drive_to_play(session)
	_sync_display()
	ctx.eq(screen._judgment_result.face.card_id, judge, "display actual judged entity")
	ctx.eq(screen._judgment_result.face.suit, suit, "display judged suit")
	ctx.eq(screen._judgment_result.face.rank, rank, "display judged rank")
	ctx.eq(screen.judgment_panel.get_node("Condition").text, screen._judgment_condition(screen._judgment_result.trick_face), "visible condition corresponds to this trick")
	var events: Array
	var note: String = screen.judgment_panel.get_node("Prompt").text
	if trick == Fixture.C_LEBUSISHU:
		events = Fixture.actions(session, "indulgence_judgment")
		ctx.eq(events[0].passed, suit == 1, "heart only passes indulgence")
		ctx.eq(note, "判定结果：红桃，不跳过出牌阶段。" if suit == 1 else "判定结果：非红桃，跳过出牌阶段。", "indulgence UI agrees with rule result")
	elif trick == Fixture.C_BINGLIANG:
		events = Fixture.actions(session, "supply_shortage_judgment")
		ctx.eq(events[0].passed, suit == 2, "club only passes supply shortage")
		ctx.eq(note, "判定结果：梅花，不跳过摸牌阶段。" if suit == 2 else "判定结果：非梅花，跳过摸牌阶段。", "supply UI agrees with rule result")
	else:
		var triggered := suit == 0 and rank >= 2 and rank <= 9
		ctx.eq(session.store.player(1).health, hp - (3 if triggered else 0), "exact inclusive lightning trigger")
		ctx.eq(note, "判定结果：黑桃 2–9，受到 3 点雷电伤害。" if triggered else "判定结果：闪电未触发，传至下家判定区。", "lightning UI agrees with rule result")
	ctx.end_test()

func _treasure_result(seats: int, trick: int, suit: String, rank: int) -> void:
	ctx.begin_test("%d seats treasure judgment %d choice %s %d" % [seats, trick, suit, rank])
	var session := _setup_judgment(seats, trick)
	ctx.check(Fixture.place_on_deck_top(session, 9001), "put treasure on deck top")
	ctx.check(Fixture.cards_request(session, 1, []).accepted, "pass initial nullify")
	for index in range(50):
		session.advance()
		if session.pending_request().kind_token() == "JUDGMENT_CHOICE": break
		ctx.check(Fixture.cards_request(session, session.pending_request().seat_id, []).accepted, "other players pass nullify")
	_expire_display()
	var option := _button_text(screen.choices_root, screen._option_text(suit))
	await process_frame
	if option != null: screen.choice_scroll.ensure_control_visible(option)
	await process_frame
	await _click(option)
	if trick == Fixture.C_SHANDIAN:
		var ranks: Array = screen.choices_root.find_children("*", "SpinBox", true, false)
		ctx.eq(ranks.size(), 1, "lightning treasure needs rank")
		if not ranks.is_empty(): ranks[0].value = rank
	await _click(_button_text(screen.action_root, UI.text("respond")))
	_drive_to_play(session)
	_sync_display()
	ctx.eq(screen._judgment_result.face.card_id, 9001, "treasure displayed as judgment card")
	ctx.eq(screen._judgment_result.face.suit, ["spade", "heart", "club", "diamond"].find(suit), "chosen suit used in result")
	if trick == Fixture.C_SHANDIAN: ctx.eq(screen._judgment_result.face.rank, rank, "chosen rank used in result")
	ctx.eq(session.store.card(9001).suit, -1, "choice never modifies physical treasure suit")
	ctx.eq(session.store.card(9001).rank, -1, "choice never modifies physical treasure rank")
	ctx.end_test()
