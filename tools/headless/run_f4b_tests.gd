## F4-B 无界面测试入口（含 F1／F2／F3／F4-A 全量回归）。
##
## 运行：
##   godot --headless --path <项目根目录> --script res://tools/headless/run_f4b_tests.gd
##   可用 `-- <输出路径>` 覆盖证据文件位置。
##
## 说明：本脚本是外层 Godot 启动入口（B v1.3.2 第 2 章允许「测试运行器或应用启动脚本
## 可以是外层 Godot 启动入口」）；规则对象本身不依赖节点树。
## 结论以 TestContext 的失败断言与运行期错误为准；引擎 SCRIPT ERROR 的外部包装
## 由 tools/checks/run_headless_check.ps1 负责。
## 退出码：0 表示全部通过，1 表示存在失败。
extends SceneTree

const TestContextScript = preload("res://tests/framework/test_context.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")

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

const F2_SUITES := [
	preload("res://tests/unit/test_f2_turn_flow.gd"),
	preload("res://tests/unit/test_f2_actions.gd"),
	preload("res://tests/unit/test_f2_damage_dying.gd"),
	preload("res://tests/unit/test_f2_death_victory.gd"),
	preload("res://tests/unit/test_f2_resolution.gd"),
]

const F3_SUITES := [
	preload("res://tests/unit/test_f3_basic_cards.gd"),
	preload("res://tests/unit/test_f3_tricks.gd"),
	preload("res://tests/unit/test_f3_equipment.gd"),
	preload("res://tests/unit/test_f3_treasure_judgment_pindian.gd"),
	preload("res://tests/unit/test_f3_resolution.gd"),
]

## F4-A 新增套件（T43～T50 / F4-I01～I05 / DEF-04）。
const F4A_SUITES := [
	preload("res://tests/unit/test_session_lifecycle.gd"),
	preload("res://tests/unit/test_f4a_judgment_no_result.gd"),
	preload("res://tests/unit/test_f4a_halberd_targets.gd"),
	preload("res://tests/unit/test_f4a_chain_conduction.gd"),
	preload("res://tests/unit/test_f4a_dual_sword.gd"),
	preload("res://tests/unit/test_f4a_harvest_pool.gd"),
	preload("res://tests/unit/test_f4a_input_protocol.gd"),
	preload("res://tests/unit/test_f4a_frame_codec.gd"),
]

const F4B_SUITES := [preload("res://tests/unit/test_f4b_control_records.gd"), preload("res://tests/unit/test_f4b_snapshot.gd")]

## Current Windows engine cannot write this project's Chinese delivery path.
## Produce evidence in ASCII staging; the handoff archives identical bytes in DeepSeek交付.
const EVIDENCE_PATH := "res://.local/F4-B/final_tests.md"
const COMMAND := "godot --headless --path <项目根目录> --script res://tools/headless/run_f4b_tests.gd"
const SPEC_REFERENCE := "A v1.10（2.6/2.10/2.11/3.3/3.5.1/附录 E T43～T57）/ B v1.3.3 + B v1.3.4（F4-B 增量）/ G v1.24 / P-009 v1.0（继承 P-008 v1.0）/ F-ARCH-003 v1.0"


func _initialize() -> void:
	var staging_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.local/F4-B"))
	if staging_error != OK:
		push_error("F4-B evidence staging directory failed: %d" % staging_error)
		quit(1)
		return
	print("=== F4-B「控制器与记录」· 无界面测试入口（含 F1/F2/F3 全量回归）===")
	print("引擎版本：%s" % Engine.get_version_info()["string"])
	print("规则依据：%s" % VersionDeclaration.RULESET_VERSION)
	print("架构依据：%s" % VersionDeclaration.ARCHITECTURE_VERSION)
	print("缺口依据：%s" % VersionDeclaration.SPEC_GAP_VERSION)
	print("补丁依据：%s" % VersionDeclaration.SPEC_PATCH_VERSION)
	print("当前批次：%s" % VersionDeclaration.BATCH)
	print("内容版本：%s" % VersionDeclaration.CONTENT_VERSION)
	print("协议版本：%s" % VersionDeclaration.PROTOCOL_VERSION)
	print("")

	var context: RefCounted = TestContextScript.new()
	_run_suites(context, F1_SUITES, "F1 回归")
	_run_suites(context, F2_SUITES, "F2 黄金路径回归")
	_run_suites(context, F3_SUITES, "F3 卡牌与机制全量回归")
	_run_suites(context, F4A_SUITES, "F4-A 规则补丁与统一交互")

	_run_suites(context, F4B_SUITES, "F4-B 控制器与记录")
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
		"F4-B「控制器与记录」测试结果证据（含 F1/F2/F3 全量回归）",
		SPEC_REFERENCE,
		COMMAND
	)
	var header := "引擎版本：%s\n生成入口：%s\n内容版本：%s\n协议版本：%s\n\n" % [
		str(Engine.get_version_info()["string"]), COMMAND,
		VersionDeclaration.CONTENT_VERSION, VersionDeclaration.PROTOCOL_VERSION,
	]
	var path := resolve_evidence_path(EVIDENCE_PATH)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("警告：无法写入证据文件 %s（错误码 %d）；可用 `-- <输出路径>` 指定可写位置。" % [
			path, FileAccess.get_open_error(),
		])
		context.record_harness_failure("evidence", "证据文件无法写入：" + path)
		return
	file.store_string(header + text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		context.record_harness_failure("evidence", "证据文件写入失败：" + path)
		return
	print("证据文件：%s" % path)


func resolve_evidence_path(default_path: String) -> String:
	var user_args := OS.get_cmdline_user_args()
	if user_args.size() > 0 and String(user_args[0]) != "":
		return String(user_args[0])
	return default_path
