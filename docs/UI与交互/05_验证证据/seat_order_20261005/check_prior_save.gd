extends SceneTree
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")

func _initialize() -> void:
	var ctx := Context.new()
	ctx.begin_suite("prior_save_numbering")
	for seats in [5, 8]:
		ctx.begin_test("%d 人本次修复前真实存档恢复并显示正确座次" % seats)
		var model := Model.new()
		model.slot = "res://.local/tao-self-fix/prototype/slot%d.json" % seats
		var loaded := model.load_saved()
		ctx.check(loaded.ok, "修复前已有存档可以直接恢复")
		if loaded.ok:
			var before := Full.summaries(model.runner.session)
			var observation := model.view()
			ctx.eq(observation.seat_order.size(), seats, "恢复已有对局完整座次")
			for player in observation.players:
				if player.is_lord: ctx.eq(player.seat_number, 1, "已有对局主公成为一号位")
			ctx.eq(Full.summaries(model.runner.session), before, "座次显示不改变存档规则摘要")
		model.close()
		ctx.end_test()
	var file := FileAccess.open("res://.local/seat-order-fix/prior_save.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("本次修复前存档兼容检查", "B v1.3.11 座次增量", "check_prior_save.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
