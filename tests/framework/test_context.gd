## 测试上下文：极小的自包含断言与计数框架。
##
## 依据：A v1.6 7.8（L1 单元 / L2 结算 / L3 场景 / L4 整局回归）与 B v1.0 第 11 章。
## 说明：本框架只用纯 GDScript，不引入外部插件；测试必须由 tools/headless 入口运行。
extends RefCounted

## 当前套件名。
var suite_name: String = ""
## 当前用例名。
var test_name: String = ""
## 全部用例结果：{suite, test, assertions, failures}
var results: Array = []
## 断言总数。
var assertion_count: int = 0
## 失败断言总数。
var failed_assertion_count: int = 0
## 运行期错误计数（引擎 SCRIPT ERROR / 解析错误 / 运行期异常）。
## 运行期错误不会让断言失败计数增加，却会让用例静默跳过后面的断言，
## 因此必须单独统计并纳入 all_passed()（F2 审计 H-1）。
var runtime_error_count: int = 0

var _current_failures: PackedStringArray = PackedStringArray()
var _current_assertions: int = 0
## 每个套件已开始 / 已结束的用例数。两者不等即表示有用例在运行期异常中止，
## 该用例不会进入 results，因此必须单独检测，否则会出现「有用例没跑完却报全部通过」。
var _case_started: Dictionary = {}
var _case_finished: Dictionary = {}
## 当前是否有用例尚未 end_test()。
var _open_case: String = ""


## 开始一个套件。
func begin_suite(name: String) -> void:
	suite_name = name
	test_name = ""
	if not _case_started.has(name):
		_case_started[name] = 0
	if not _case_finished.has(name):
		_case_finished[name] = 0


## 开始一个用例。
func begin_test(name: String) -> void:
	test_name = name
	_open_case = name
	_case_started[suite_name] = int(_case_started.get(suite_name, 0)) + 1
	_current_failures = PackedStringArray()
	_current_assertions = 0


## 结束当前用例并归档。
func end_test() -> void:
	_case_finished[suite_name] = int(_case_finished.get(suite_name, 0)) + 1
	_open_case = ""
	results.append({
		"suite": suite_name,
		"test": test_name,
		"assertions": _current_assertions,
		"failures": _current_failures.duplicate(),
	})
	test_name = ""


## 某个套件里开始但未结束的用例数（正常为 0）。
func open_case_count(suite_name_text: String) -> int:
	return int(_case_started.get(suite_name_text, 0)) - int(_case_finished.get(suite_name_text, 0))


## 某个套件已归档的用例数。
func finished_case_count(suite_name_text: String) -> int:
	return int(_case_finished.get(suite_name_text, 0))


## 当前是否存在未结束的用例。
func has_open_case() -> bool:
	return _open_case != ""


## 由运行器登记一条框架级失败（用例中止、套件没有产生任何用例等）。
func record_harness_failure(suite_name_text: String, message: String) -> void:
	var failures := PackedStringArray()
	failures.append(message)
	results.append({
		"suite": suite_name_text,
		"test": "（运行器检查）",
		"assertions": 0,
		"failures": failures,
	})
	failed_assertion_count += 1


## 断言为真。
func check(condition: bool, message: String) -> void:
	_current_assertions += 1
	assertion_count += 1
	if not condition:
		_current_failures.append(message)
		failed_assertion_count += 1


## 断言相等。
func eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s（期望 %s，实际 %s）" % [message, str(expected), str(actual)])


## 断言两个整数数组相等。
func eq_int_array(actual: Array, expected: Array, message: String) -> void:
	var actual_text := _int_array_text(actual)
	var expected_text := _int_array_text(expected)
	check(actual_text == expected_text, "%s（期望 [%s]，实际 [%s]）" % [
		message, expected_text, actual_text,
	])


## 断言区域移动成功。
func expect_ok(result: RefCounted, message: String) -> void:
	check(result.ok, "%s：应成功，实际失败 [%s] %s" % [
		message, String(result.error_code), result.message,
	])


## 断言区域移动失败并带指定错误码。
func expect_fail(result: RefCounted, error_code: StringName, message: String) -> void:
	var ok: bool = result.ok
	check(
		(not ok) and result.error_code == error_code,
		"%s：应失败且错误码为 %s，实际 ok=%s code=%s" % [
			message, String(error_code), str(ok), String(result.error_code),
		]
	)


## 断言区域移动失败（不限错误码）。
func expect_any_fail(result: RefCounted, message: String) -> void:
	check(not result.ok, "%s：应被拒绝，实际成功" % message)


## 用例总数。
func test_count() -> int:
	return results.size()


## 通过用例数。
func passed_test_count() -> int:
	var count := 0
	for item in results:
		var failures: PackedStringArray = item["failures"]
		if failures.is_empty():
			count += 1
	return count


## 失败用例数。
func failed_test_count() -> int:
	return test_count() - passed_test_count()


## 是否全部通过。
## 必须同时满足：至少跑过一个用例与一条断言、没有失败断言、没有未结束的用例、
## 且没有运行期错误（运行期错误会造成断言静默跳过，只查失败断言会漏判）。
func all_passed() -> bool:
	if results.is_empty() or assertion_count == 0:
		return false
	if has_open_case():
		return false
	if runtime_error_count != 0:
		return false
	for suite_key in _case_started.keys():
		if open_case_count(String(suite_key)) != 0:
			return false
	return failed_assertion_count == 0


## 失败明细。
func failure_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for item in results:
		var failures: PackedStringArray = item["failures"]
		for failure in failures:
			lines.append("[%s / %s] %s" % [item["suite"], item["test"], failure])
	return lines


## 控制台摘要。
func summary_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append("套件数：%d，用例数：%d，断言数：%d" % [
		_count_suites(), test_count(), assertion_count,
	])
	lines.append("通过用例：%d，失败用例：%d，失败断言：%d" % [
		passed_test_count(), failed_test_count(), failed_assertion_count,
	])
	lines.append("运行期错误：%d" % runtime_error_count)
	if has_open_case():
		lines.append("警告：存在未结束的用例：%s（该用例在运行期异常中止）" % _open_case)
	for suite_key in _case_started.keys():
		var open_count := open_case_count(String(suite_key))
		if open_count != 0:
			lines.append("警告：套件 %s 有 %d 个用例未正常结束" % [String(suite_key), open_count])
	return lines


## Markdown 证据报告。
func to_markdown(title: String, spec_reference: String, command: String) -> String:
	var lines := PackedStringArray()
	lines.append("# %s" % title)
	lines.append("")
	lines.append("- 依据：%s" % spec_reference)
	lines.append("- 执行命令：`%s`" % command)
	lines.append("- 结果：%s" % ("全部通过" if all_passed() else "存在失败"))
	lines.append("- 套件数：%d" % _count_suites())
	lines.append("- 用例数：%d（通过 %d，失败 %d）" % [
		test_count(), passed_test_count(), failed_test_count(),
	])
	lines.append("- 断言数：%d（失败 %d）" % [assertion_count, failed_assertion_count])
	lines.append("- 运行期错误：%d（引擎 SCRIPT ERROR；任一存在即视为失败）" % runtime_error_count)
	lines.append("")
	lines.append("| 套件 | 用例 | 断言 | 结果 |")
	lines.append("|---|---|---|---|")
	for item in results:
		var failures: PackedStringArray = item["failures"]
		lines.append("| %s | %s | %d | %s |" % [
			item["suite"], item["test"], int(item["assertions"]),
			"通过" if failures.is_empty() else "**失败**",
		])
	var fails := failure_lines()
	if fails.size() > 0:
		lines.append("")
		lines.append("## 失败明细")
		lines.append("")
		for failure in fails:
			lines.append("- %s" % failure)
	return "\n".join(lines) + "\n"


func _count_suites() -> int:
	var seen := {}
	for item in results:
		seen[str(item["suite"])] = true
	return seen.size()


func _int_array_text(values: Array) -> String:
	var parts := PackedStringArray()
	for value in values:
		parts.append(str(value))
	return ",".join(parts)
