extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const SUITES := [
	preload("res://tests/unit/test_aoe_playable_response.gd"),
	preload("res://tests/unit/test_aoe_response_order.gd"),
	preload("res://tests/unit/test_f3_tricks.gd"),
	preload("res://tests/unit/test_f3_equipment.gd"),
	preload("res://tests/unit/test_f6_ai.gd"),
]

func _initialize() -> void:
	var ctx := Context.new()
	for script in SUITES:
		var label: String = script.resource_path.get_file().get_basename()
		script.new().run(ctx)
		if ctx.finished_case_count(label) == 0 or ctx.open_case_count(label) != 0:
			ctx.record_harness_failure(label, "套件未完整结束")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null: ctx.record_harness_failure("evidence", "无法保存证据")
		else: file.store_string(ctx.to_markdown("南蛮／万箭实体响应回归", "A v1.10", "run_aoe_response_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
