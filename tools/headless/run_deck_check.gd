## F1 无界面牌表校验入口：逐张核对并输出可审阅的证据。
##
## 运行：
##   godot --headless --path <项目根目录> --script res://tools/headless/run_deck_check.gd
##
## 输出：
##   1. 控制台逐项校验结果（C1–C16 / D1–D8 / T1–T5）与 160 张牌逐张清单；
##   2. Markdown 证据文件 res://archive/阶段实施与测试证据/F1_证据_牌表校验.md。
## 退出码：0 表示全部通过，1 表示存在失败。
extends SceneTree

const CardEnums = preload("res://src/data/card_enums.gd")
const ContentLoaderScript = preload("res://src/data/content_loader.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")

const EVIDENCE_PATH := "res://archive/阶段实施与测试证据/F1_证据_牌表校验.md"
const COMMAND := "godot --headless --path <项目根目录> --script res://tools/headless/run_deck_check.gd"
const SPEC_REFERENCE := "A v1.6 3.2–3.7 / 3.8 C1–C12 / 附录 C.5；B v1.0 第 11 章 F1"


func _initialize() -> void:
	print("=== F1 基础牌堆逐张核对 ===")
	print("引擎版本：%s" % Engine.get_version_info()["string"])
	print("规则依据：%s" % VersionDeclaration.RULESET_VERSION)
	print("")

	var errors: Array = []
	var content := ContentLoaderScript.load_f1_content(true, errors)
	if not errors.is_empty():
		print("内容加载错误：")
		for message in errors:
			print("  %s" % message)
		quit(1)
		return

	var catalog: RefCounted = content["catalog"]
	var deck_instances: Array = content["deck_instances"]
	var test_instances: Array = content["test_instances"]
	var expectation: Dictionary = content["expectation"]

	var definition_report := ContentValidatorScript.validate_definitions(catalog)
	var deck_report := ContentValidatorScript.validate_base_deck(catalog, deck_instances, expectation)
	var treasure_report := ContentValidatorScript.validate_test_treasures(catalog, test_instances)

	_print_report("牌名定义校验", definition_report)
	_print_report("基础牌堆校验", deck_report)
	_print_report("测试宝物数据校验", treasure_report)
	_print_listing(catalog, deck_instances)
	_print_distribution(catalog, deck_instances)

	var all_passed: bool = definition_report.passed() and deck_report.passed() and treasure_report.passed()
	_write_evidence(catalog, deck_instances, test_instances, definition_report, deck_report, treasure_report)
	print("")
	print("结论：%s" % ("全部通过" if all_passed else "存在失败"))
	quit(0 if all_passed else 1)


func _print_report(title: String, report: RefCounted) -> void:
	print("--- %s ---" % title)
	print("校验项 %d，通过 %d，失败 %d，结论：%s" % [
		report.checks.size(), report.pass_count(), report.fail_count(),
		"通过" if report.passed() else "不通过",
	])
	for check in report.checks:
		print("  [%s] %s：期望 %s；实际 %s => %s" % [
			str(check["id"]), str(check["description"]), str(check["expected"]),
			str(check["actual"]), "通过" if bool(check["passed"]) else "失败",
		])
		var details: PackedStringArray = check["details"]
		for detail in details:
			print("      - %s" % detail)
	print("")


func _print_listing(catalog: RefCounted, deck_instances: Array) -> void:
	print("--- 160 张牌逐张清单（按现状区域顺序无关，仅按实体 ID 升序）---")
	var ordered: Array = []
	ordered.assign(deck_instances)
	ordered.sort_custom(func(a, b): return int(a.instance_id) < int(b.instance_id))
	for instance in ordered:
		print("  %3d  %s%s  %s（%s）" % [
			int(instance.instance_id),
			CardEnums.suit_label(int(instance.suit)),
			CardEnums.rank_label(int(instance.rank)),
			catalog.display_name(instance.definition_id),
			"EX" if String(instance.source_set) == "ex" else "base",
		])
	print("")


func _print_distribution(catalog: RefCounted, deck_instances: Array) -> void:
	var by_definition := {}
	var by_suit := {}
	for instance in deck_instances:
		var key := String(instance.definition_id)
		by_definition[key] = int(by_definition.get(key, 0)) + 1
		if instance.has_suit():
			var suit_label: String = CardEnums.suit_label(int(instance.suit))
			by_suit[suit_label] = int(by_suit.get(suit_label, 0)) + 1
	print("--- 各牌名张数 ---")
	var keys: Array = by_definition.keys()
	keys.sort()
	for key in keys:
		print("  %s：%d" % [catalog.display_name(StringName(str(key))), int(by_definition[key])])
	print("--- 各花色张数 ---")
	for suit_label in CardEnums.SUIT_LABELS:
		print("  %s：%d" % [suit_label, int(by_suit.get(suit_label, 0))])
	print("  合计：%d" % deck_instances.size())
	print("")


func _write_evidence(
	catalog: RefCounted,
	deck_instances: Array,
	test_instances: Array,
	definition_report: RefCounted,
	deck_report: RefCounted,
	treasure_report: RefCounted
) -> void:
	var lines := PackedStringArray()
	lines.append("# F1「状态与区域」牌表校验证据")
	lines.append("")
	lines.append("- 依据：%s" % SPEC_REFERENCE)
	lines.append("- 执行命令：`%s`" % COMMAND)
	lines.append("- 引擎版本：%s" % str(Engine.get_version_info()["string"]))
	lines.append("- 基础牌堆张数：%d" % deck_instances.size())
	lines.append("- 测试宝物张数：%d（显式测试数据，不计入 160 张）" % test_instances.size())
	lines.append("")
	lines.append(definition_report.to_markdown())
	lines.append(deck_report.to_markdown())
	lines.append(treasure_report.to_markdown())
	lines.append("## 160 张逐张清单")
	lines.append("")
	lines.append("| 实体 ID | 花色 | 点数 | 牌名 | 来源 |")
	lines.append("|---|---|---|---|---|")
	var ordered: Array = []
	ordered.assign(deck_instances)
	ordered.sort_custom(func(a, b): return int(a.instance_id) < int(b.instance_id))
	for instance in ordered:
		lines.append("| %d | %s | %s | %s | %s |" % [
			int(instance.instance_id),
			CardEnums.suit_label(int(instance.suit)),
			CardEnums.rank_label(int(instance.rank)),
			catalog.display_name(instance.definition_id),
			"EX" if String(instance.source_set) == "ex" else "base",
		])
	lines.append("")
	lines.append("## 各牌名张数")
	lines.append("")
	lines.append("| 牌名 | 张数 |")
	lines.append("|---|---|")
	var by_definition := {}
	for instance in deck_instances:
		var key := String(instance.definition_id)
		by_definition[key] = int(by_definition.get(key, 0)) + 1
	var keys: Array = by_definition.keys()
	keys.sort()
	for key in keys:
		lines.append("| %s | %d |" % [
			catalog.display_name(StringName(str(key))), int(by_definition[key]),
		])
	var path := _resolve_evidence_path(EVIDENCE_PATH)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("警告：无法写入证据文件 %s（错误码 %d）；可用 `-- <输出路径>` 指定可写位置。" % [
			path, FileAccess.get_open_error(),
		])
		return
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("证据文件：%s" % path)


## 证据输出路径：命令行 `-- <路径>` 可覆盖默认位置（受限环境或 CI 下便于重定向）。
func _resolve_evidence_path(default_path: String) -> String:
	var user_args := OS.get_cmdline_user_args()
	if user_args.size() > 0 and String(user_args[0]) != "":
		return String(user_args[0])
	return default_path
