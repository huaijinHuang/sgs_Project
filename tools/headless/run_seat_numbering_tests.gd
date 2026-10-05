extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const SUITES := [
	preload("res://tests/unit/test_seat_numbering.gd"),
	preload("res://tests/unit/test_f2_turn_flow.gd"),
	preload("res://tests/unit/test_f2_damage_dying.gd"),
	preload("res://tests/unit/test_f4a_halberd_targets.gd"),
	preload("res://tests/unit/test_f4a_chain_conduction.gd"),
	preload("res://tests/unit/test_f4b_control_records.gd"),
	preload("res://tests/unit/test_f4b_snapshot.gd"),
]

func _initialize() -> void:
	var ctx := Context.new()
	for script in SUITES:
		var label: String = script.resource_path.get_file().get_basename()
		script.new().run(ctx)
		if ctx.finished_case_count(label) == 0 or ctx.open_case_count(label) != 0:
			ctx.record_harness_failure(label, "套件未完整结束")
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0], FileAccess.WRITE) if not args.is_empty() else null
	if file == null: ctx.record_harness_failure("evidence", "需要可写证据路径")
	else:
		file.store_string(ctx.to_markdown("主公一号位与座次顺序定向回归", "B v1.3.11 / B-UI v1.1 / C-UI v1.3", "run_seat_numbering_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
