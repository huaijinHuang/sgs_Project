## F3 无界面测试入口（含 F1 与 F2 全量回归）。
##
## 运行：
##   godot --headless --path <项目根目录> --script res://tools/headless/run_f3_tests.gd
##   可用 `-- <输出路径>` 覆盖证据文件位置。
##
## 说明：本脚本是外层 Godot 启动入口（B v1.2 第 2 章允许「测试运行器或应用启动脚本
## 可以是外层 Godot 启动入口」）；规则对象本身不依赖节点树。
## 结论以 TestContext 的失败断言与运行期错误为准；引擎 SCRIPT ERROR 的外部包装
## 由 tools/checks/run_headless_check.ps1 负责。
## 退出码：0 表示全部通过，1 表示存在失败。
extends SceneTree

const TestContextScript = preload("res://tests/framework/test_context.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")

## F1 回归套件（保持 F1 全部回归通过）。
const F1_SUITES := [
	preload("res://tests/unit/test_card_model.gd"),
	preload("res://tests/unit/test_content_validator.gd"),
	preload("res://tests/unit/test_zone_move.gd"),
	preload("res://tests/unit/test_treasure_isolation.gd"),
	preload("res://tests/unit/test_invariants.gd"),
	preload("res://tests/unit/test_rng_shuffle.gd"),
	preload("res://tests/unit/test_deck_flow.gd"),
	preload("res://tests/unit/test_determinism.gd"),
]

## F2 黄金路径套件（保持 F2 全部回归通过）。
const F2_SUITES := [
	preload("res://tests/unit/test_f2_turn_flow.gd"),
	preload("res://tests/unit/test_f2_actions.gd"),
	preload("res://tests/unit/test_f2_damage_dying.gd"),
	preload("res://tests/unit/test_f2_death_victory.gd"),
	preload("res://tests/unit/test_f2_resolution.gd"),
]

## F3 新增套件（卡牌与机制全量：基本牌／锦囊／装备／宝物判定拼点／结算与跨机制）。
const F3_SUITES := [
	preload("res://tests/unit/test_f3_basic_cards.gd"),
	preload("res://tests/unit/test_f3_tricks.gd"),
	preload("res://tests/unit/test_f3_equipment.gd"),
	preload("res://tests/unit/test_f3_treasure_judgment_pindian.gd"),
	preload("res://tests/unit/test_f3_resolution.gd"),
]

const EVIDENCE_PATH := "res://archive/阶段实施与测试证据/F3_证据_测试结果.md"
const COMMAND := "godot --headless --path <项目根目录> --script res://tools/headless/run_f3_tests.gd"
const SPEC_REFERENCE := "F3 用例原依据：A v1.8（2.6/2.8～2.12/3.2～3.6/附录 E T31～T42）/ B v1.2（第 11/14 章）/ G v1.7 / P-007 v1.1 / F-SPEC-001 S-01、S-02、S-04、S-05；本次回归在现行规范下运行（A v1.10 / B v1.3.3 / G v1.16 / P-009 v1.0 / F-ARCH-003 v1.0）"


func _initialize() -> void:
	print("=== F3「卡牌与机制全量」· 无界面测试入口（含 F1/F2 全量回归）===")
	print("引擎版本：%s" % Engine.get_version_info()["string"])
	print("规则依据：%s" % VersionDeclaration.RULESET_VERSION)
	print("架构依据：%s" % VersionDeclaration.ARCHITECTURE_VERSION)
	print("缺口依据：%s" % VersionDeclaration.SPEC_GAP_VERSION)
	print("当前批次：%s" % VersionDeclaration.BATCH)
	print("内容版本：%s" % VersionDeclaration.CONTENT_VERSION)
	print("")

	var context: RefCounted = TestContextScript.new()
	_run_suites(context, F1_SUITES, "F1 回归")
	_run_suites(context, F2_SUITES, "F2 黄金路径回归")
	_run_suites(context, F3_SUITES, "F3 卡牌与机制全量")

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


## 依次运行一批套件，并检查「套件有产出」与「无用例异常中止」。
func _run_suites(context: RefCounted, suites: Array, label: String) -> void:
	print("---- %s ----" % label)
	for suite_script in suites:
		var suite: RefCounted = suite_script.new()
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


func _write_evidence(context: RefCounted) -> void:
	var text: String = context.to_markdown(
		"F3「卡牌与机制全量」测试结果证据（含 F1/F2 全量回归）",
		SPEC_REFERENCE,
		COMMAND
	)
	var header := "引擎版本：%s\n生成入口：%s\n内容版本：%s\n\n" % [
		str(Engine.get_version_info()["string"]), COMMAND,
		VersionDeclaration.CONTENT_VERSION,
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
