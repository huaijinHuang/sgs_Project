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

var _current_failures: PackedStringArray = PackedStringArray()
var _current_assertions: int = 0


## 开始一个套件。
func begin_suite(name: String) -> void:
	suite_name = name
	test_name = ""


## 开始一个用例。
func begin_test(name: String) -> void:
	test_name = name
	_current_failures = PackedStringArray()
	_current_assertions = 0


## 结束当前用例并归档。
func end_test() -> void:
	results.append({
		"suite": suite_name,
		"test": test_name,
		"assertions": _current_assertions,
		"failures": _current_failures.duplicate(),
	})
	test_name = ""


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
	var ok := result.ok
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
func all_passed() -> bool:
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
