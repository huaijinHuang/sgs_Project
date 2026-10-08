extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const SUITES := [
	preload("res://tests/unit/test_chain_across_card_uses.gd"),
	preload("res://tests/unit/test_f4a_chain_conduction.gd"),
	preload("res://tests/unit/test_f3_basic_cards.gd"),
	preload("res://tests/unit/test_f3_tricks.gd"),
	preload("res://tests/unit/test_f4b_snapshot.gd"),
]

func _initialize() -> void:
	var ctx := Context.new()
	for script in SUITES:
		script.new().run(ctx)
		var label: String = script.resource_path.get_file().get_basename()
		if ctx.finished_case_count(label) == 0 or ctx.open_case_count(label) != 0:
			ctx.record_harness_failure(label, "suite did not finish")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0].get_base_dir()))
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null: ctx.record_harness_failure("evidence", "cannot write results")
		else: file.store_string(ctx.to_markdown("跨铁索牌的全场传导回归", "global chained state", "run_global_chain_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
