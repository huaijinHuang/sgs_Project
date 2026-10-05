extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const Suite = preload("res://tests/unit/test_f6_uniform_ai.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or FileAccess.file_exists(args[0] + "/tests.md"):
		push_error("New output root required")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0])) != OK:
		quit(1)
		return
	var ctx := Context.new()
	var suite := Suite.new()
	suite.root = args[0]
	suite.run(ctx)
	if ctx.finished_case_count("test_f6_uniform_ai") != 7 or ctx.open_case_count("test_f6_uniform_ai") != 0: ctx.record_harness_failure("test_f6_uniform_ai", "seven completed cases required")
	var file := FileAccess.open(args[0] + "/tests.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "open failed")
	else:
		file.store_string(ctx.to_markdown("F6 uniform-visible:1 managed RNG and real file four paths", "A v1.10 / B v1.3.8", "run_f6_random_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
