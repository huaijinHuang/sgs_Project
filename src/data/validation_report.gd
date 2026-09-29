## 校验报告：结构化记录每一项校验的期望值、实际值与结论。
##
## 依据：A v1.6 3.8「引擎启动时必须逐项校验，任一项不符则拒绝开局并报出具体差异」；
##       B v1.0 第 9 章（正式内容校验失败则拒绝正常开局）。
extends RefCounted

## 报告标题。
var title: String = ""
## 依据声明（版本号等）。
var spec_reference: String = ""
## 每项校验：{id, spec, description, expected, actual, passed, details}
var checks: Array = []


## 追加一项校验结果。
func add_check(
	check_id: String,
	spec: String,
	description: String,
	expected: String,
	actual: String,
	passed: bool
) -> void:
	add_check_with_details(check_id, spec, description, expected, actual, passed, PackedStringArray())


## 追加一项带明细的校验结果。
func add_check_with_details(
	check_id: String,
	spec: String,
	description: String,
	expected: String,
	actual: String,
	passed: bool,
	details: PackedStringArray
) -> void:
	checks.append({
		"id": check_id,
		"spec": spec,
		"description": description,
		"expected": expected,
		"actual": actual,
		"passed": passed,
		"details": details,
	})


## 是否全部通过。没有任何校验项时不算通过（避免空报告被当成绿灯）。
func passed() -> bool:
	return checks.size() > 0 and fail_count() == 0


## 通过项数量。
func pass_count() -> int:
	var count := 0
	for check in checks:
		if check["passed"]:
			count += 1
	return count


## 失败项数量。
func fail_count() -> int:
	var count := 0
	for check in checks:
		if not check["passed"]:
			count += 1
	return count


## 失败项摘要。
func failure_summary() -> PackedStringArray:
	var lines := PackedStringArray()
	for check in checks:
		if not check["passed"]:
			lines.append("[%s] %s：期望 %s，实际 %s" % [
				check["id"], check["description"], check["expected"], check["actual"],
			])
	return lines


## 取某项结果；不存在返回空字典。
func check_by_id(check_id: String) -> Dictionary:
	for check in checks:
		if check["id"] == check_id:
			return check
	return {}


## 输出 Markdown 报告。
func to_markdown() -> String:
	var lines := PackedStringArray()
	lines.append("# %s" % title)
	lines.append("")
	if spec_reference != "":
		lines.append("依据：%s" % spec_reference)
		lines.append("")
	lines.append("- 校验项：%d" % checks.size())
	lines.append("- 通过：%d" % pass_count())
	lines.append("- 失败：%d" % fail_count())
	lines.append("- 结论：%s" % ("通过" if passed() else "不通过"))
	lines.append("")
	lines.append("| 编号 | 依据 | 校验项 | 期望 | 实际 | 结果 |")
	lines.append("|---|---|---|---|---|---|")
	for check in checks:
		lines.append("| %s | %s | %s | %s | %s | %s |" % [
			check["id"],
			check["spec"],
			check["description"],
			check["expected"],
			check["actual"],
			"通过" if check["passed"] else "**失败**",
		])
	var detail_lines := PackedStringArray()
	for check in checks:
		var details: PackedStringArray = check["details"]
		if details.size() > 0:
			detail_lines.append("### %s 明细" % check["id"])
			detail_lines.append("")
			for line in details:
				detail_lines.append("- %s" % line)
			detail_lines.append("")
	if detail_lines.size() > 0:
		lines.append("")
		lines.append("## 明细")
		lines.append("")
		for line in detail_lines:
			lines.append(line)
	return "\n".join(lines) + "\n"
