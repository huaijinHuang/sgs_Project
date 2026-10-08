extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const F3 = preload("res://tests/fixtures/f3_fixture.gd")
const F2 = preload("res://tests/fixtures/f2_fixture.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Player = preload("res://src/presentation/controllers/player_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")
var ctx: RefCounted = Context.new()

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	var output: String = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("target_choice_controls")
	for seats in [5, 8]:
		ctx.begin_test("%d 人非主公真人：实际鼠标选择四种牌的每个合法目标、切换、取消及确认" % seats)
		root.size = Vector2i(1440, 900)
		var screen := Screen.new()
		root.add_child(screen)
		screen.qa_pause = true
		var identities: Dictionary = (F2.FIXED_IDENTITIES_5 if seats == 5 else F2.FIXED_IDENTITIES_8).duplicate()
		identities[1] = identities[3]
		identities[3] = &"lord"
		var session: RefCounted = F3.new_session(20261005, seats, StringName("classic_identity_%d" % seats), {"identity_of_seat": identities})
		ctx.check(F3.give(session, 1, [F3.C_SHA_BLACK, F3.C_LEBUSISHU, F3.C_GUOHE, F3.C_JUEDOU]), "截图中四类牌在真人手中")
		for seat in range(2, seats + 1): F3.give(session, seat, [50 + seat])
		var reached := false
		for _step in range(100):
			session.advance()
			var request: RefCounted = session.pending_request()
			if request == null: break
			if request.kind_token() == "CHOOSE_ACTION" and request.seat_id == 1:
				reached = true
				break
			var answer: Dictionary = F2.pass_answer(session) if request.kind_token() == "CHOOSE_ACTION" else F2.cards_answer(session, request.card_candidates.slice(0, request.min_count))
			ctx.check(session.submit_decision(request.seat_id, answer).accepted, "真实回合推进至真人出牌")
		ctx.check(reached, "真人出牌阶段到达")
		screen.model.runner = Runner.new()
		screen.model.runner.registry.register(1, Player.new())
		screen.model.runner.attach(session)
		screen.model.slot = output + "/slot%d.json" % seats
		screen._show_page("table")
		ctx.eq(screen.obs.observer_seat_number, 3, "真人三号位复现截图座次")
		var before := Full.summaries(session)
		var input_seq_before: int = session.state.input_seq
		for card_id in [F3.C_SHA_BLACK, F3.C_LEBUSISHU, F3.C_GUOHE, F3.C_JUEDOU]:
			var cancel := _button_text(screen.action_root, UI.text("cancel"))
			if cancel != null and not cancel.disabled: await _click(cancel)
			await _click(_button_text(screen.hand_root, screen._card_text(card_id).replace(" ", "\n\n")))
			ctx.eq(screen.selected_card, card_id, "鼠标选择指定手牌")
			var legal: Array = session.kernel.action_validator().legal_targets(1, card_id, Enums.ActionKind.USE_CARD)
			var visible := 0
			for action in screen.obs.pending_request.actions:
				if int(action.get("card_id", -1)) == card_id and action.name == "use_card": visible += 1
			ctx.eq(visible, legal.size(), "界面收到该牌全部合法目标动作")
			for target in legal:
				await _click(_seat_button(screen.table_root, "%d 号 · AI" % screen._seat_number(int(target))))
				ctx.eq(screen.draft.get("targets", []), [int(target)], "实际鼠标点击每个合法将框后草稿更新")
				ctx.eq(screen.draft.get("card_id", -1), card_id, "目标切换保留所选牌")
			ctx.eq(Full.summaries(session), before, "选择目标不提前出牌")
		# 残留目标筛选不会阻止选择新的合法将框，连续切牌不用清空。
		await _click(_button_text(screen.hand_root, screen._card_text(F3.C_GUOHE).replace(" ", "\n\n")))
		await _click(_seat_button(screen.table_root, "1 号 · AI"))
		ctx.eq(screen.draft.get("targets", []), [3], "从上家切到主公，引用是主公内部 ID")
		await _click(_button_text(screen.hand_root, screen._card_text(F3.C_JUEDOU).replace(" ", "\n\n")))
		ctx.eq(screen.draft.get("targets", []), [3], "连续换牌可保留仍合法的目标")
		if args.size() > 1 and args[1] == "capture":
			await process_frame
			await RenderingServer.frame_post_draw
			ctx.eq(root.get_texture().get_image().save_png(output + "/target%d.png" % seats), OK, "真实界面截图保存")
		await _click(_button_text(screen.action_root, UI.text("play")))
		ctx.eq(session.state.input_seq, input_seq_before + 1, "确认只提交一次")
		session.advance()
		var used: Array = session.journal.by_type(&"CARD_USED")
		ctx.check(not used.is_empty(), "实际进入牌使用结算")
		if not used.is_empty():
			ctx.eq(used[-1].card_id, F3.C_JUEDOU, "确认使用决斗")
			ctx.eq(used[-1].targets, [3], "实际结算目标是主公，非固定上家")
		screen.model.close()
		screen.queue_free()
		await process_frame
		ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "无法保存结果")
	else: file.store_string(ctx.to_markdown("完整目标选择真实鼠标回归", "B v1.3.13", "render_target_choices.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _click(button: Button) -> void:
	ctx.check(button != null, "存在可点击真实控件")
	if button == null: return
	await process_frame
	ctx.check(not button.disabled, "真实控件可用")
	if button.disabled: return
	var point: Vector2 = root.get_final_transform() * button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, false)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, false)
	await process_frame

func _button_text(node: Node, value: String) -> Button:
	if node is Button and node.text == value: return node
	for child in node.get_children():
		var found := _button_text(child, value)
		if found != null: return found
	return null

func _seat_button(node: Node, value: String) -> Button:
	for child in node.get_children():
		if child is Button:
			for label in child.get_children():
				if label is Label and label.text == value: return child
	return null
