## F1 单元测试：牌表校验（A v1.6 3.8 的 C1–C16 与定义契约 D1–D8）。
##
## 期望值来自 tests/fixtures/deck_expectation_from_a.json，与实际数据分开录入，
## 因此这些用例检验的是「实际数据是否符合规范」，而不是「实现是否与自己一致」。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const CardInstanceScript = preload("res://src/data/card_instance.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const GameSessionScript = preload("res://src/rules/state/game_session.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")

const DECK_CHECK_IDS := [
	"C1", "C2", "C3", "C4", "C5", "C6", "C7", "C8", "C9",
	"C10", "C11", "C12a", "C12b", "C13", "C14", "C15", "C16",
]
const DEFINITION_CHECK_IDS := ["D1", "D2", "D3", "D4", "D5", "D6", "D7", "D8"]


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_content_validator")
	_test_full_deck_passes(ctx)
	_test_missing_card_fails_c1(ctx)
	_test_wrong_suit_fails_c10(ctx)
	_test_wrong_definition_count_fails_c11(ctx)
	_test_face_mismatch_fails_c12b(ctx)
	_test_extra_duplicate_face_fails(ctx)
	_test_treasure_in_deck_fails_c13(ctx)
	_test_ex_marking_fails_c16(ctx)
	_test_definition_contract_fails(ctx)
	_test_formal_entry_rejects_test_content(ctx)
	_test_illegal_content_refuses_session(ctx)


## 完整牌表必须通过全部 C 与 D 校验项。
func _test_full_deck_passes(ctx: RefCounted) -> void:
	ctx.begin_test("160 张牌表通过全部 C1–C16 校验（A 3.8）")
	var content := Fixture.load_content(false)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], content["deck_instances"], content["expectation"]
	)
	var failures: PackedStringArray = report.failure_summary()
	ctx.check(report.passed(), "牌表校验应全部通过：%s" % "；".join(failures))
	for check_id in DECK_CHECK_IDS:
		var item: Dictionary = report.check_by_id(check_id)
		ctx.check(not item.is_empty(), "应存在校验项 %s" % check_id)
		if not item.is_empty():
			ctx.check(bool(item["passed"]), "校验项 %s 应通过：期望 %s，实际 %s" % [
				check_id, str(item["expected"]), str(item["actual"]),
			])
	ctx.eq(report.checks.size(), DECK_CHECK_IDS.size(), "牌表校验项数量")
	ctx.end_test()

	ctx.begin_test("牌名定义通过全部 D1–D8 校验（B 第 4 章）")
	var definition_report := ContentValidatorScript.validate_definitions(content["catalog"])
	ctx.check(
		definition_report.passed(),
		"定义校验应全部通过：%s" % "；".join(definition_report.failure_summary())
	)
	for check_id in DEFINITION_CHECK_IDS:
		var item: Dictionary = definition_report.check_by_id(check_id)
		ctx.check(not item.is_empty(), "应存在定义校验项 %s" % check_id)
		if not item.is_empty():
			ctx.check(bool(item["passed"]), "定义校验项 %s 应通过" % check_id)
	ctx.end_test()


## 缺一张牌必须被拒绝（C1）。
func _test_missing_card_fails_c1(ctx: RefCounted) -> void:
	ctx.begin_test("缺少一张牌时 C1 失败（A 3.8 C1）")
	var content := Fixture.load_content(false)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	instances.remove_at(instances.size() - 1)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "缺牌必须校验失败")
	ctx.check(not report.check_by_id("C1")["passed"], "C1 总张数应失败")
	ctx.end_test()


## 花色张数变化必须被拒绝（C10）。
func _test_wrong_suit_fails_c10(ctx: RefCounted) -> void:
	ctx.begin_test("花色张数不平衡时 C10 失败（A 3.8 C10）")
	var content := Fixture.load_content(false)
	var instances: Array = content["deck_instances"]
	var target: RefCounted = instances[0]
	var original_suit: int = target.suit
	target.suit = CardEnums.Suit.DIAMOND
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "花色张数变化必须校验失败")
	ctx.check(not report.check_by_id("C10")["passed"], "C10 每种花色各 40 张应失败")
	target.suit = original_suit
	var restored := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(restored.passed(), "恢复后应重新通过校验")
	ctx.end_test()


## 牌名数量变化必须被拒绝（C11）。
func _test_wrong_definition_count_fails_c11(ctx: RefCounted) -> void:
	ctx.begin_test("牌名数量不符时 C11 失败（A 3.8 C11）")
	var content := Fixture.load_content(false)
	var instances: Array = content["deck_instances"]
	var target: RefCounted = null
	for instance in instances:
		if instance.definition_id == &"sha":
			target = instance
			break
	ctx.check(target != null, "应能找到普通杀")
	if target == null:
		ctx.end_test()
		return
	var original_definition: StringName = target.definition_id
	target.definition_id = &"shan"
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "牌名数量变化必须校验失败")
	ctx.check(not report.check_by_id("C11")["passed"], "C11 各牌名数量应失败")
	target.definition_id = original_definition
	ctx.end_test()


## 牌面（花色点数）位移必须被拒绝（C12b）。
func _test_face_mismatch_fails_c12b(ctx: RefCounted) -> void:
	ctx.begin_test("牌面与 3.7 一览表不符时 C12b 失败（A 3.8 C12 / 3.7）")
	var content := Fixture.load_content(false)
	var instances: Array = content["deck_instances"]
	var target: RefCounted = instances[0]
	var original_rank: int = target.rank
	target.rank = CardEnums.RANK_MAX
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "牌面位移必须校验失败")
	ctx.check(not report.check_by_id("C12b")["passed"], "C12b 逐张牌面一致性应失败")
	target.rank = original_rank
	ctx.end_test()


## 重复牌面数量与牌表不符必须被拒绝（C12b / C12 的文字要求）。
func _test_extra_duplicate_face_fails(ctx: RefCounted) -> void:
	ctx.begin_test("重复牌面数量不符时被拒绝（A 3.8 C12）")
	var content := Fixture.load_content(false)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	var extra: RefCounted = CardInstanceScript.new()
	var source: RefCounted = instances[0]
	extra.load_from_dict({
		"instance_id": 95001,
		"definition_id": String(source.definition_id),
		"suit": CardEnums.suit_label(source.suit),
		"rank": CardEnums.rank_label(source.rank),
	})
	instances.append(extra)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "多出一张重复牌面必须校验失败")
	ctx.check(not report.check_by_id("C1")["passed"], "C1 总张数应失败")
	ctx.check(not report.check_by_id("C12b")["passed"], "C12b 牌面重复数量应失败")
	ctx.end_test()


## 基础牌堆含宝物牌必须被拒绝（C13 / A 3.6.1）。
func _test_treasure_in_deck_fails_c13(ctx: RefCounted) -> void:
	ctx.begin_test("基础牌堆混入宝物牌时 C13 失败（A 3.6.1）")
	var content := Fixture.load_content(true)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	var treasure: RefCounted = content["test_instances"][0]
	instances.append(treasure)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "混入宝物牌必须校验失败")
	ctx.check(not report.check_by_id("C13")["passed"], "C13 基础牌堆不得含宝物牌")
	ctx.end_test()


## EX 来源标记与附录 C.5 不符必须被拒绝（C16）。
func _test_ex_marking_fails_c16(ctx: RefCounted) -> void:
	ctx.begin_test("EX 来源标记不符时 C16 失败（附录 C.5）")
	var content := Fixture.load_content(false)
	var instances: Array = content["deck_instances"]
	var ex_instance: RefCounted = null
	for instance in instances:
		if String(instance.source_set) == "ex":
			ex_instance = instance
			break
	ctx.check(ex_instance != null, "应存在标记为 ex 的实体牌")
	if ex_instance == null:
		ctx.end_test()
		return
	ex_instance.source_set = &"base"
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "EX 标记缺失必须校验失败")
	ctx.check(not report.check_by_id("C16")["passed"], "C16 EX 牌面与来源标记应失败")
	ex_instance.source_set = &"ex"
	ctx.end_test()


## 定义契约不满足时必须被拒绝（D7 / D5）。
func _test_definition_contract_fails(ctx: RefCounted) -> void:
	ctx.begin_test("定义契约不满足时 D5/D7 失败（B 第 4 章 / A 3.1）")
	var content := Fixture.load_content(true)
	var catalog: RefCounted = content["catalog"]
	var sha: RefCounted = catalog.definition(&"sha")
	if sha == null:
		ctx.check(false, "定义表中找不到 sha，无法进行 D7 篡改测试")
		ctx.end_test()
		return
	var original_destination: int = sha.default_destination
	sha.default_destination = CardEnums.ZoneKind.TREASURE
	var report := ContentValidatorScript.validate_definitions(catalog)
	ctx.check(not report.passed(), "基本牌置入宝物区必须被拒绝")
	ctx.check(not report.check_by_id("D7")["passed"], "D7 默认置入目的地应失败")
	sha.default_destination = original_destination

	var treasure_definition: RefCounted = catalog.definition(&"test_baowu_jia")
	if treasure_definition == null:
		ctx.check(false, "定义表中找不到 test_baowu_jia，无法进行 D5 篡改测试")
		ctx.end_test()
		return
	var original_slot: int = treasure_definition.equip_slot
	treasure_definition.equip_slot = CardEnums.EquipSlot.WEAPON
	var slot_report := ContentValidatorScript.validate_definitions(catalog)
	ctx.check(not slot_report.passed(), "宝物牌带装备位必须被拒绝")
	ctx.check(not slot_report.check_by_id("D5")["passed"], "D5 装备位约束应失败")
	treasure_definition.equip_slot = original_slot
	ctx.end_test()


## 正式入口拒绝测试内容（B 第 5 章 / GAP-008）。
func _test_formal_entry_rejects_test_content(ctx: RefCounted) -> void:
	ctx.begin_test("正式入口拒绝测试内容（B 第 5 章 create_session）")
	var content := Fixture.load_content(true)
	var session: RefCounted = GameSessionScript.new()
	var ok: bool = session.create_session(
		content["catalog"], content["deck_instances"], content["expectation"], 11
	)
	ctx.check(not ok, "正式入口不得接受含测试定义的清单")
	ctx.check(not session.ready, "被拒绝的会话不应 ready")
	ctx.check(
		session.setup_error.contains("测试"),
		"应给出明确的拒绝原因，实际：%s" % session.setup_error
	)
	ctx.end_test()


## 内容校验失败必须拒绝开局（A 3.8 / 7.6）。
func _test_illegal_content_refuses_session(ctx: RefCounted) -> void:
	ctx.begin_test("牌表校验失败时拒绝开局（A 3.8 / 7.6）")
	var content := Fixture.load_content(false)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	instances.remove_at(0)
	var session: RefCounted = GameSessionScript.new()
	var ok: bool = session.create_session(
		content["catalog"], instances, content["expectation"], 12
	)
	ctx.check(not ok, "牌表不完整必须拒绝开局")
	ctx.check(not session.ready, "失败会话不应 ready")
	ctx.check(session.content_report != null, "应保留内容校验报告")
	if session.content_report != null:
		ctx.check(not session.content_report.passed(), "内容校验报告应为不通过")
	ctx.end_test()
