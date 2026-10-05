extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const Suite = preload("res://tests/unit/test_f6_ai.gd")

func _initialize() -> void:
	var ctx := Context.new()
	Suite.new().run(ctx)
	if ctx.finished_case_count("test_f6_ai") != 19 or ctx.open_case_count("test_f6_ai") != 0: ctx.record_harness_failure("test_f6_ai", "expected 19 complete cases")
	var args := OS.get_cmdline_user_args()
	var path := str(args[0]) if not args.is_empty() else "res://.local/F6/unit_tests.md"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "write failed")
	else:
		file.store_string(ctx.to_markdown("F6 AI 定向功能自验", "A v1.10 / B v1.3.6 outer AI / difficulty-visible:2", "run_f6_unit_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
