## F1 无界面测试入口。
##
## 运行：
##   godot --headless --path <项目根目录> --script res://tools/headless/run_f1_tests.gd
##
## 说明：本脚本是外层 Godot 启动入口（B v1.0 第 2 章允许「测试运行器或应用启动脚本
## 可以是外层 Godot 启动入口」）；规则对象本身不依赖节点树。
## 退出码：0 表示全部通过，1 表示存在失败。
extends SceneTree

const TestContextScript = preload("res://tests/framework/test_context.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")

const SUITES := [
	preload("res://tests/unit/test_card_model.gd"),
	preload("res://tests/unit/test_content_validator.gd"),
	preload("res://tests/unit/test_zone_move.gd"),
	preload("res://tests/unit/test_treasure_isolation.gd"),
	preload("res://tests/unit/test_invariants.gd"),
	preload("res://tests/unit/test_rng_shuffle.gd"),
	preload("res://tests/unit/test_deck_flow.gd"),
	preload("res://tests/unit/test_determinism.gd"),
]

const EVIDENCE_PATH := "res://archive/阶段实施与测试证据/F1_证据_测试结果.md"
const COMMAND := "godot --headless --path <项目根目录> --script res://tools/headless/run_f1_tests.gd"
const SPEC_REFERENCE := "A v1.6 / B v1.0（第 11 章 F1）/ G v1.3 / F-ARCH-001"


func _initialize() -> void:
	print("=== F1 状态与区域 · 无界面测试入口 ===")
	print("引擎版本：%s" % Engine.get_version_info()["string"])
	print("规则依据：%s" % VersionDeclaration.RULESET_VERSION)
	print("架构依据：%s" % VersionDeclaration.ARCHITECTURE_VERSION)
	print("当前批次：%s" % VersionDeclaration.BATCH)
	print("")

	var context: RefCounted = TestContextScript.new()
	for suite_script in SUITES:
		var suite: RefCounted = suite_script.new()
		# 套件名与 tests/unit 下的文件名一致（各套件在 run() 里用 begin_suite 声明同名）。
		var suite_label: String = String(suite_script.resource_path).get_file().get_basename()
		var finished_before: int = context.finished_case_count(suite_label)
		suite.run(context)
		var finished_after: int = context.finished_case_count(suite_label)
		if finished_after == finished_before:
			context.record_harness_failure(
				suite_label, "套件没有产生任何用例（整体可能在运行期异常中止）"
			)
		var open_count: int = context.open_case_count(suite_label)
		if open_count != 0:
			context.record_harness_failure(
				suite_label,
				"有 %d 个用例未正常结束（运行期异常中止，未进入用例统计）" % open_count
			)

	for line in context.summary_lines():
		print(line)
	var failures: PackedStringArray = context.failure_lines()
	if failures.size() > 0:
		print("")
		print("失败明细：")
		for failure in failures:
			print("  %s" % failure)
	_write_evidence(context)
	print("")
	print("结论：%s" % ("全部通过" if context.all_passed() else "存在失败"))
	quit(0 if context.all_passed() else 1)


func _write_evidence(context: RefCounted) -> void:
	var text: String = context.to_markdown(
		"F1「状态与区域」测试结果证据",
		SPEC_REFERENCE,
		COMMAND
	)
	var header := "引擎版本：%s\n生成入口：%s\n\n" % [
		str(Engine.get_version_info()["string"]), COMMAND,
	]
	var path := resolve_evidence_path(EVIDENCE_PATH)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("警告：无法写入证据文件 %s（错误码 %d）；可用 `-- <输出路径>` 指定可写位置。" % [
			path, FileAccess.get_open_error(),
		])
		return
	file.store_string(header + text)
	file.close()
	print("证据文件：%s" % path)


## 证据输出路径：命令行 `-- <路径>` 可覆盖默认位置（受限环境或 CI 下便于重定向）。
func resolve_evidence_path(default_path: String) -> String:
	var user_args := OS.get_cmdline_user_args()
	if user_args.size() > 0 and String(user_args[0]) != "":
		return String(user_args[0])
	return default_path
