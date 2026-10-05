extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const Versions = preload("res://src/version_declaration.gd")
const SUITES := [
	preload("res://tests/unit/test_f4a_harvest_pool.gd"),
	preload("res://tests/unit/test_f6_harvest_short_deck.gd"),
	preload("res://tests/unit/test_f3_tricks.gd"),
	preload("res://tests/unit/test_f4b_snapshot.gd"),
	preload("res://tests/unit/test_seat_numbering.gd"),
]

func _initialize() -> void:
	var ctx := Context.new()
	for script in SUITES:
		var label: String = script.resource_path.get_file().get_basename()
		script.new().run(ctx)
		if ctx.finished_case_count(label) == 0 or ctx.open_case_count(label) != 0:
			ctx.record_harness_failure(label, "套件未完成所有已开始用例")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			ctx.record_harness_failure("evidence", "证据文件写入失败")
		else:
			file.store_string(ctx.to_markdown("五谷丰登选牌顺序定向回归",
				Versions.RULESET_VERSION + " / " + Versions.ARCHITECTURE_VERSION,
				"run_harvest_order_tests.gd"))
			file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
