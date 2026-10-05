## P-010：桃自用目标、濒死救援、存档与 AI 的定向回归。
extends SceneTree

const Context = preload("res://tests/framework/test_context.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")
const SUITES := [
	preload("res://tests/unit/test_f2_actions.gd"),
	preload("res://tests/unit/test_f2_damage_dying.gd"),
	preload("res://tests/unit/test_f3_basic_cards.gd"),
	preload("res://tests/unit/test_f4b_snapshot.gd"),
	preload("res://tests/unit/test_f6_ai.gd"),
]

func _initialize() -> void:
	var ctx := Context.new()
	for script in SUITES:
		var label: String = script.resource_path.get_file().get_basename()
		script.new().run(ctx)
		if ctx.finished_case_count(label) == 0 or ctx.open_case_count(label) != 0:
			ctx.record_harness_failure(label, "套件没有完成全部已开始用例")
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		ctx.record_harness_failure("evidence", "请通过 -- 指定证据文件路径")
	else:
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			ctx.record_harness_failure("evidence", "证据文件写入失败")
		else:
			file.store_string(ctx.to_markdown("P-010 桃目标修复定向回归",
				VersionDeclaration.RULESET_VERSION + " / " + VersionDeclaration.ARCHITECTURE_VERSION,
				"run_tao_self_tests.gd"))
			file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
