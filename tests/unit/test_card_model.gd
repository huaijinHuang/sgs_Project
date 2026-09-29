## F1 单元测试：卡牌定义与实体模型。
##
## 覆盖：A v1.6 3.1（数据与效果分离、花色点数不写在牌名数据中）、3.8 C12（实体 ID 唯一、
##       牌面重复允许，GAP-006）、3.6.3/TR-10（宝物无花色无点数）、附录 E 的 U-15。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const CardInstanceScript = preload("res://src/data/card_instance.gd")
const CardDefinitionScript = preload("res://src/data/card_definition.gd")
const ContentCatalogScript = preload("res://src/data/content_catalog.gd")
const ContentValidatorScript = preload("res://src/data/content_validator.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_card_model")
	_test_duplicate_faces_allowed(ctx)
	_test_treasure_has_no_face(ctx)
	_test_unknown_definition_rejected(ctx)
	_test_duplicate_instance_id_rejected(ctx)
	_test_invalid_suit_token_rejected(ctx)
	_test_invalid_definition_token_rejected(ctx)


## U-15：符合牌表的重复牌面必须被接受。
func _test_duplicate_faces_allowed(ctx: RefCounted) -> void:
	ctx.begin_test("合法重复牌面被接受（A 3.8 C12 / U-15）")
	var content := Fixture.load_content(false)
	var instances: Array = content["deck_instances"]
	var faces := {}
	for instance in instances:
		var key: String = instance.face_key()
		faces[key] = int(faces.get(key, 0)) + 1
	var duplicate_groups := 0
	for key in faces.keys():
		if int(faces[key]) > 1:
			duplicate_groups += 1
	ctx.check(duplicate_groups > 0, "160 张牌表中应存在重复牌面，实际 %d 组" % duplicate_groups)
	ctx.check(
		Fixture.instance_id_by_face(instances, &"sha", CardEnums.Suit.SPADE, 8) > 0,
		"应存在黑桃8的普通杀（同牌名同花色同点数的重复牌面）"
	)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(report.passed(), "含重复牌面的合法牌表必须通过牌表校验")

	# 实体 ID 互不相同（真正要求唯一的是实体 ID，而不是牌面）。
	var ids := {}
	var duplicate_ids := 0
	for instance in instances:
		if ids.has(instance.instance_id):
			duplicate_ids += 1
		ids[instance.instance_id] = true
	ctx.eq(duplicate_ids, 0, "实体 ID 不得重复")
	ctx.eq(ids.size(), 160, "应有 160 个唯一实体 ID")
	ctx.end_test()


## TR-10 / 3.6.3：宝物牌无花色、无点数，且不以 0 伪装。
func _test_treasure_has_no_face(ctx: RefCounted) -> void:
	ctx.begin_test("宝物牌无花色无点数，且定义不含装备位与攻击范围（TR-10 / 3.6.3）")
	var content := Fixture.load_content(true)
	var catalog: RefCounted = content["catalog"]
	var test_instances: Array = content["test_instances"]
	ctx.check(test_instances.size() > 0, "测试宝物数据应当加载成功")
	for instance in test_instances:
		ctx.check(not instance.has_suit(), "宝物 %d 不应有花色" % instance.instance_id)
		ctx.check(not instance.has_rank(), "宝物 %d 不应有点数" % instance.instance_id)
		ctx.eq(instance.suit, CardEnums.SUIT_NONE, "宝物花色应为 SUIT_NONE(-1) 而不是 0")
		ctx.eq(instance.rank, CardEnums.RANK_NONE, "宝物点数应为 RANK_NONE(-1) 而不是 0")
		ctx.check(instance.face_key().ends_with("|-1|-1"), "宝物牌面键应显式为无花色无点数")
		var definition: RefCounted = catalog.definition(instance.definition_id)
		ctx.check(definition != null, "宝物定义应存在")
		if definition == null:
			continue
		ctx.check(definition.is_treasure(), "宝物定义的大类应为宝物牌")
		ctx.check(not definition.has_equip_slot(), "宝物牌不适用装备位字段")
		ctx.eq(definition.attack_range, -1, "宝物牌不改变攻击范围")
		ctx.check(definition.is_test_only, "测试宝物定义必须带测试标记")
	ctx.end_test()


## 非法数据：引用不存在的牌名必须被拒绝。
func _test_unknown_definition_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("引用未定义牌名的实体牌被拒绝（C14）")
	var content := Fixture.load_content(false)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	var bad: RefCounted = CardInstanceScript.new()
	bad.load_from_dict({
		"instance_id": 90001,
		"definition_id": "not_a_real_card",
		"suit": "黑桃",
		"rank": "A",
	})
	instances.append(bad)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "含未定义牌名的牌表必须校验失败")
	ctx.check(not report.check_by_id("C14")["passed"], "C14 引用完整性应失败")
	ctx.end_test()


## 非法数据：实体 ID 重复必须被拒绝（C12a）。
func _test_duplicate_instance_id_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("重复实体 ID 被拒绝（C12a / GAP-006）")
	var content := Fixture.load_content(false)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	instances.append(content["deck_instances"][0])
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "实体 ID 重复必须校验失败")
	ctx.check(not report.check_by_id("C12a")["passed"], "C12a 实体 ID 唯一性应失败")
	ctx.end_test()


## 非法数据：花色记号非法必须在数据层被记录，并导致校验失败。
func _test_invalid_suit_token_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("非法花色记号的实体牌被拒绝（C14）")
	var instance: RefCounted = CardInstanceScript.new()
	instance.load_from_dict({
		"instance_id": 90002,
		"definition_id": "sha",
		"suit": "红桃5",
		"rank": "3",
	})
	ctx.check(instance.parse_errors.size() > 0, "非法花色记号应产生解析错误")
	ctx.check(not instance.has_suit(), "非法花色不应被当成有效花色")

	var content := Fixture.load_content(false)
	var instances: Array = []
	instances.assign(content["deck_instances"])
	instances.append(instance)
	var report := ContentValidatorScript.validate_base_deck(
		content["catalog"], instances, content["expectation"]
	)
	ctx.check(not report.passed(), "含非法花色记号的牌表必须校验失败")
	ctx.check(not report.check_by_id("C14")["passed"], "C14 应记录解析错误")
	ctx.end_test()


## 非法数据：定义字段非法必须被拒绝（D1/D3/D5）。
func _test_invalid_definition_token_rejected(ctx: RefCounted) -> void:
	ctx.begin_test("非法牌名定义被拒绝（D1/D3/D5）")
	var catalog: RefCounted = ContentCatalogScript.new()
	catalog.catalog_id = &"tampered"
	var definition: RefCounted = CardDefinitionScript.new()
	definition.load_from_dict({
		"definition_id": "bad_relic",
		"text_key": "card.bad_relic",
		"card_class": "relic",
		"trick_timing": null,
		"equip_slot": "weapon",
		"default_destination": "treasure",
		"attack_range": 3,
		"damage_attribute": "none",
		"target_rule": {"kind": "self", "count_min": 1, "count_max": 1, "range": "none", "requires": []},
		"effect_id": "effect_bad",
		"tags": ["test"],
	}, false)
	ctx.check(definition.parse_errors.size() > 0, "非法大类应产生解析错误")
	catalog.add_definition(definition)
	var report := ContentValidatorScript.validate_definitions(catalog)
	ctx.check(not report.passed(), "含非法定义的清单必须校验失败")
	ctx.check(not report.check_by_id("D1")["passed"], "D1 应记录加载错误")
	ctx.check(not report.check_by_id("D3")["passed"], "D3 大类合法性应失败")
	ctx.check(not report.check_by_id("D5")["passed"], "D5 装备位约束应失败")
	ctx.end_test()
