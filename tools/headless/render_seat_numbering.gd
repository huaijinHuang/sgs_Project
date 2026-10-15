extends SceneTree
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Words = preload("res://src/presentation/prototype/prototype_words.gd")
var ctx: RefCounted = Context.new()
var output: String

func _initialize() -> void:
	call_deferred("_run")

func _seed_for(seats: int, own_lord: bool) -> int:
	var model := Model.new()
	for seed_value in range(1, 33):
		if model.prepare(seed_value, seats, "normal") and (model.opening.identity == "lord") == own_lord:
			return seed_value
	return -1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("seat_numbering_ui")
	for seats in [5, 8]:
		for own_lord in [true, false]:
			root.size = Vector2i(1440, 900)
			var screen := Screen.new()
			root.add_child(screen)
			screen.qa_pause = true
			screen.model.slot = output + "/slot_%d_%s.json" % [seats, own_lord]
			screen.setup_seed = _seed_for(seats, own_lord)
			var tag := "%d_%s" % [seats, "human_lord" if own_lord else "human_other"]
			ctx.begin_test(tag + " 开局、公开座次、目标引用与战况一致")
			ctx.check(screen.setup_seed > 0, "实际种子覆盖真人主公与非主公")
			screen._begin_mode(seats)
			ctx.eq(screen.model.opening.lord.seat_number, 1, "选将页主公座次为一号")
			var own_number: int = screen.model.opening.seat_number
			ctx.check((own_number == 1) == own_lord, "随机身份与真人座次一致")
			ctx.check(_has_text(screen.page_root, "主公位：1 号"), "选将页正确主公文案")
			ctx.check(_has_text(screen.page_root, "你操作 %d 号位" % own_number), "选将页显示真人实际座次")
			if not own_lord: await _capture(tag + "_selection")
			screen._select_hero(screen.model.candidates[0].hero_id)
			screen._confirm_hero()
			ctx.eq(screen.obs.observer_seat_number, own_number, "选将确认不会改变座次")
			ctx.check(screen.status_label.text.contains("你在%d号位" % own_number), "顶栏提示显示真人实际座次")
			screen.model.toggle_autoplay()
			ctx.eq(screen.model.message, Words.text("prototype.127") % own_number, "托管提示显示真人实际座次")
			screen.model.toggle_autoplay()
			ctx.eq(screen.model.message, Words.text("prototype.128") % own_number, "接管提示显示真人实际座次")
			screen.model.message = Words.text("prototype.119") % own_number
			screen._refresh(true)
			var before := Full.summaries(screen.model.runner.session)
			ctx.check(_has_text(screen.top_root, "1 号位 ·"), "首个真实回合在顶栏显示一号位")
			for player in screen.obs.players:
				var id: int = player.seat_id
				var number: int = player.seat_number
				ctx.check(_has_text(screen.own_root if id == 1 else screen.table_root,
					"%d 号 · %s" % [number, "你" if id == 1 else "AI"]), "将框显示统一座次")
				var line := screen._event_line({"type": "TURN_STARTED", "payload": {"seat_id": id}})
				ctx.check(line.begins_with("%d号位（%s）" % [number, player.label]), "战况使用相同座次与角色名")
				ctx.check(screen._event_line({"type": "DAMAGE_APPLIED", "payload": {"target_seat_id": id, "amount": 1}}).contains("对%d号位（%s）造成1点" % [number, player.label]), "伤害目标使用相同座次与角色名")
			var action := {"name": "use_card", "targets": [int(screen.obs.seat_order[0])],
				"forced_slash_target_seat_id": int(screen.obs.seat_order[1])}
			ctx.check(screen._action_text(action).contains(Words.text("prototype.094") % 1), "动作目标文案指向一号位")
			ctx.check(screen._action_text(action).ends_with(Words.text("prototype.095") % 2), "借刀辅助目标文案指向二号位")
			if own_lord:
				var target_id: int = screen.obs.seat_order[1]
				var target: Button = _seat_button(screen.table_root, "2 号 · AI")
				ctx.check(target != null, "二号位有真实可点击将框")
				if target != null:
					target.pressed.emit()
					ctx.eq(screen.selected_target, target_id, "点击二号位使用正确的内部角色引用")
				screen._clear_draft()
			await _check_positions(screen, tag + "_1440x900")
			ctx.eq(Full.summaries(screen.model.runner.session), before, "显示和目标选择不改变规则状态")
			ctx.end_test()
			if not own_lord:
				ctx.begin_test(tag + " 最小窗口座次顺序")
				root.size = Vector2i(1100, 800)
				await process_frame
				screen._layout()
				screen._refresh(true)
				await _check_positions(screen, tag + "_1100x800")
				ctx.eq(Full.summaries(screen.model.runner.session), before, "缩放不改变规则状态")
				ctx.end_test()
			screen.model.close()
			screen.queue_free()
			await process_frame
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "证据写入失败")
	else:
		file.store_string(ctx.to_markdown("主公一号位与座次顺序真实界面检查", "B-UI v1.1 / C-UI v1.3", "render_seat_numbering.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _check_positions(screen: Control, tag: String) -> void:
	var order: Array = screen.obs.seat_order
	var observer_index: int = order.find(1)
	var previous_x := INF
	for offset in range(1, order.size()):
		var id: int = order[(observer_index + offset) % order.size()]
		var center: Vector2 = screen.seat_centers[id]
		ctx.check(center.x <= previous_x, "从真人下家起按右→上→左的实际回合方向排列")
		previous_x = center.x
	await _capture(tag)

func _capture(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	ctx.eq(root.get_texture().get_image().save_png(output + "/" + tag + ".png"), OK, "真实窗口截图保存")

func _has_text(node: Node, fragment: String) -> bool:
	if node is Label and node.text.contains(fragment): return true
	for child in node.get_children():
		if _has_text(child, fragment): return true
	return false

func _seat_button(node: Node, fragment: String) -> Button:
	for child in node.get_children():
		if child is Button and _has_text(child, fragment): return child
	return null
