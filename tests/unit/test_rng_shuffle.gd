## F1 单元测试：统一随机源、洗牌与随机状态复现。
##
## 覆盖：A v1.6 7.3 的 DT-01/DT-02/DT-03/DT-04、3.0.4 的 DK-03；
##       B v1.0 第 3 章 RngService、第 8 章；附录 E 的 U-05。
extends RefCounted

const RngServiceScript = preload("res://src/rules/randomness/rng_service.gd")

## 允许持有随机数发生器的唯一文件。
const RNG_SERVICE_PATH := "res://src/rules/randomness/rng_service.gd"
## B §8/16.8: outer time measurement/display only; all RNG bans remain global.
const OUTER_CLOCK_PATHS := ["res://src/ai/sessions/session_runner.gd", "res://src/ai/sessions/self_play_lab.gd"]


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_rng_shuffle")
	_test_same_seed_same_shuffle(ctx)
	_test_different_seed_differs(ctx)
	_test_shuffle_is_permutation(ctx)
	_test_state_snapshot_restore(ctx)
	_test_no_global_randomness_in_source(ctx)
	_test_outer_clock_boundary(ctx)


## U-05：同种子两次洗牌结果完全一致。
func _test_same_seed_same_shuffle(ctx: RefCounted) -> void:
	ctx.begin_test("同种子两次洗牌结果一致（U-05 / DT-04）")
	var first := RngServiceScript.new()
	first.initialize(20260929)
	var second := RngServiceScript.new()
	second.initialize(20260929)
	var values: Array = []
	for index in range(60):
		values.append(index)
	var shuffle_a: Array = first.shuffled(values)
	var shuffle_b: Array = second.shuffled(values)
	ctx.eq_int_array(shuffle_a, shuffle_b, "同种子的洗牌结果应完全一致")
	ctx.eq(first.get_state(), second.get_state(), "同种子的随机状态应一致")
	ctx.eq(first.get_call_count(), second.get_call_count(), "同种子的随机调用次数应一致")
	ctx.check(shuffle_a != values, "洗牌结果应不同于原始顺序（否则洗牌无效）")
	ctx.end_test()


## 不同种子应产生不同结果（对固定种子对的确定性断言）。
func _test_different_seed_differs(ctx: RefCounted) -> void:
	ctx.begin_test("不同种子产生不同洗牌结果")
	var first := RngServiceScript.new()
	first.initialize(1)
	var second := RngServiceScript.new()
	second.initialize(2)
	var values: Array = []
	for index in range(60):
		values.append(index)
	var shuffle_a: Array = first.shuffled(values)
	var shuffle_b: Array = second.shuffled(values)
	ctx.check(shuffle_a != shuffle_b, "不同种子的洗牌结果应不同")
	ctx.check(first.get_state() != second.get_state(), "不同种子的随机状态应不同")
	ctx.end_test()


## 洗牌必须是排列：不增不减、不重复。
func _test_shuffle_is_permutation(ctx: RefCounted) -> void:
	ctx.begin_test("洗牌保持元素多重集不变")
	var rng := RngServiceScript.new()
	rng.initialize(777)
	var values: Array = []
	for index in range(160):
		values.append(index + 1)
	var shuffled: Array = rng.shuffled(values)
	ctx.eq(shuffled.size(), values.size(), "洗牌不应改变元素数量")
	var seen := {}
	var duplicated := 0
	for value in shuffled:
		if seen.has(value):
			duplicated += 1
		seen[value] = true
	ctx.eq(duplicated, 0, "洗牌不应产生重复元素")
	ctx.eq(seen.size(), 160, "洗牌后应包含全部元素")
	ctx.end_test()


## 随机状态可保存与恢复（B 第 8 章：快照必须含随机状态）。
func _test_state_snapshot_restore(ctx: RefCounted) -> void:
	ctx.begin_test("随机状态可快照与恢复")
	var rng := RngServiceScript.new()
	rng.initialize(424242)
	var first_sequence: Array = []
	for index in range(5):
		first_sequence.append(rng.next_int_in_range(1, 1000))
	var snapshot: Dictionary = rng.snapshot()
	var continued: Array = []
	for index in range(5):
		continued.append(rng.next_int_in_range(1, 1000))
	ctx.check(rng.restore(snapshot), "由快照恢复应成功")
	var replayed: Array = []
	for index in range(5):
		replayed.append(rng.next_int_in_range(1, 1000))
	ctx.eq_int_array(replayed, continued, "恢复后应产生与原来完全相同的后续序列")
	ctx.check(not rng.restore({"seed": 1}), "不完整快照必须被拒绝（B 第 8 章）")
	ctx.check(
		not rng.restore({"seed": "abc", "state": "def", "calls": "ghi"}),
		"类型不符的快照必须被拒绝，不能静默转成 0"
	)
	ctx.end_test()


## DT-02 / DT-03：除 RngService 外，规则代码不得使用全局随机、Array.shuffle、时间与对象地址。
func _test_no_global_randomness_in_source(ctx: RefCounted) -> void:
	ctx.begin_test("规则源码不使用全局随机与不确定来源（DT-02 / DT-03）")
	var files: Array = []
	_collect_gd_files("res://src", files)
	ctx.check(files.size() > 0, "应扫描到 src 下的 GDScript 文件")
	var forbidden := [
		{"pattern": "\\brandi\\(", "description": "全局 randi()"},
		{"pattern": "\\brandf\\(", "description": "全局 randf()"},
		{"pattern": "\\brandi_range\\(", "description": "全局 randi_range()（类内同名调用会被全局函数截获）"},
		{"pattern": "\\brandomize\\(", "description": "randomize()"},
		{"pattern": "\\.shuffle\\(", "description": "Array.shuffle（走全局随机）"},
		{"pattern": "\\bRandomNumberGenerator\\b", "description": "自建随机数发生器（应只由 RngService 持有）"},
		{"pattern": "\\bTime\\.", "description": "系统时钟 Time", "clock_only": true},
		{"pattern": "\\bOS\\.get_ticks", "description": "OS 计时", "clock_only": true},
		{"pattern": "\\bCallable\\s*\\(", "description": "动态 Callable 调用"},
		{"pattern": "\\bcallv?\\s*\\(", "description": "动态方法调用"},
		{"pattern": "\\bhash\\s*\\(", "description": "对象哈希充当随机源"},
		{"pattern": "\\bget_instance_id\\s*\\(", "description": "对象实例 ID 充当随机源"},
		{"pattern": "\\bget_ticks_(?:msec|usec)\\s*\\(", "description": "系统计时", "clock_only": true},
	]
	var violations: PackedStringArray = PackedStringArray()
	for file_path in files:
		if String(file_path) == RNG_SERVICE_PATH:
			continue
		# 先去掉注释与字符串，避免注释里提到 Time. 或 Array.shuffle( 造成误报。
		var text: String = _strip_comments_and_strings(_read_text(String(file_path)))
		for rule in forbidden:
			if _outer_clock_allowed(String(file_path), bool(rule.get("clock_only", false))): continue
			var regex := RegEx.new()
			regex.compile(str(rule["pattern"]))
			if regex.search(text) != null:
				violations.append("%s 使用了 %s" % [String(file_path), str(rule["description"])])
	ctx.check(
		violations.is_empty(),
		"规则源码出现被禁止的随机或时间调用：%s" % "；".join(violations)
	)
	ctx.check(
		_read_text(RNG_SERVICE_PATH).contains("RandomNumberGenerator"),
		"RngService 应是唯一持有随机数发生器的地方"
	)
	ctx.end_test()


func _outer_clock_allowed(path: String, clock_only: bool) -> bool:
	return clock_only and path in OUTER_CLOCK_PATHS

func _test_outer_clock_boundary(ctx: RefCounted) -> void:
	ctx.begin_test("outer display and measurement clock exemption never allows rule/AI clocks or global RNG")
	ctx.check(_outer_clock_allowed(OUTER_CLOCK_PATHS[0], true), "outer display timer allowed")
	ctx.check(_outer_clock_allowed(OUTER_CLOCK_PATHS[1], true), "outer statistics timer allowed")
	ctx.check(not _outer_clock_allowed("res://src/rules/state/session_kernel.gd", true), "kernel clock forbidden")
	ctx.check(not _outer_clock_allowed("res://src/ai/controllers/difficulty_ai_controller.gd", true), "strategy clock forbidden")
	ctx.check(not _outer_clock_allowed(OUTER_CLOCK_PATHS[0], false), "global RNG and object-address rules still apply to outer adapter")
	ctx.end_test()

func _collect_gd_files(dir_path: String, out: Array) -> void:
	var directory := DirAccess.open(dir_path)
	if directory == null:
		return
	for file_name in directory.get_files():
		if file_name.ends_with(".gd"):
			out.append(dir_path.path_join(file_name))
	for sub_directory in directory.get_directories():
		_collect_gd_files(dir_path.path_join(sub_directory), out)


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


## 把注释与字符串内容替换为空白（保留换行），使源码扫描只看真正的代码。
func _strip_comments_and_strings(text: String) -> String:
	var parts := PackedStringArray()
	var index := 0
	var quote := ""
	while index < text.length():
		var character := text[index]
		if quote != "":
			if character == "\\" and index + 1 < text.length():
				parts.append("  ")
				index += 2
				continue
			if character == quote:
				quote = ""
			parts.append("\n" if character == "\n" else " ")
			index += 1
			continue
		if character == "\"" or character == "'":
			quote = character
			parts.append(" ")
			index += 1
			continue
		if character == "#":
			while index < text.length() and text[index] != "\n":
				parts.append(" ")
				index += 1
			continue
		parts.append(character)
		index += 1
	return "".join(parts)
