extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const SUITES := [
	preload("res://tests/unit/test_team_2v2_mode.gd"),
	preload("res://tests/unit/test_team_2v2_ai.gd"),
	preload("res://tests/unit/test_seat_numbering.gd"),
]

func _initialize() -> void:
	var ctx := Context.new()
	for script in SUITES:
		var label: String = script.resource_path.get_file().get_basename()
		script.new().run(ctx)
		if ctx.finished_case_count(label) == 0 or ctx.open_case_count(label) != 0:
			ctx.record_harness_failure(label, "套件未完整结束")
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
