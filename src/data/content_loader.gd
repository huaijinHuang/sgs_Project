## 内容加载：从 data/ 与 tests/fixtures/ 读取 JSON 并构造定义与实体牌。
##
## 依据：B v1.0 第 2 章（数据层不运行对局）、第 9 章（正式内容与测试内容分离）；
##       A v1.6 7.6（启动时必须执行牌表校验）、TC-04（数据与逻辑分离）。
##
## 测试内容必须显式带 test_only 标记，且只经测试入口加载（GAP-008 / P-003）。
##
## 出参约定：错误列表一律用 Array（引用类型）作为出参，调用方与本文件共享同一个对象，
## 因此加载期错误能被调用方看到。不要改用 PackedStringArray：它是值类型，
## 在被调函数内的 append 不会回传给调用方（见 F1 实施记录「评审修复」）。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const CardDefinitionScript = preload("res://src/data/card_definition.gd")
const CardInstanceScript = preload("res://src/data/card_instance.gd")
const ContentCatalogScript = preload("res://src/data/content_catalog.gd")

## 正式内容路径。
const BASE_DEFINITIONS_PATH := "res://data/cards/card_definitions.json"
const BASE_DECK_PATH := "res://data/cards/basic_deck_160.json"
const BASE_TEXT_PATH := "res://data/text/card_text_zh.json"
const FAIRY_CARDS_PATH := "res://data/cards/fairy_outside_cards.json"
## 测试内容路径（不进入正式内容清单）。
const TREASURE_TEST_PATH := "res://tests/fixtures/treasure_test_cards.json"
## 期望值路径（牌表校验用；来源为 A 的表格，不是实际数据）。
const EXPECTATION_PATH := "res://tests/fixtures/deck_expectation_from_a.json"

## 契约场最多四人持有司命。额外的监天塔作为场外牌登记。
static func contract_tower_instances() -> Array:
	var instances: Array = []
	for id in range(10008, 10011):
		var tower := CardInstanceScript.new()
		tower.load_from_dict({"instance_id": id, "definition_id": "jiantian_ta", "source_set": "gusha"})
		instances.append(tower)
	return instances

## 读取 JSON 对象；失败时把原因写入 errors 并返回空字典。
static func read_json_object(path: String, errors: Array) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("文件不存在：%s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("无法打开文件：%s（错误码 %d）" % [path, FileAccess.get_open_error()])
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser := JSON.new()
	var error: int = parser.parse(text)
	if error != OK:
		errors.append("JSON 解析失败：%s 第 %d 行：%s" % [
			path, parser.get_error_line(), parser.get_error_message(),
		])
		return {}
	if typeof(parser.data) != TYPE_DICTIONARY:
		errors.append("JSON 根节点不是对象：%s" % path)
		return {}
	return parser.data


## 读取一批定义并加入 catalog。
static func load_definitions_into(
	catalog: RefCounted,
	path: String,
	test_only: bool,
	errors: Array
) -> void:
	var data := read_json_object(path, errors)
	if data.is_empty():
		return
	var rows: Variant = data.get("definitions", null)
	if typeof(rows) != TYPE_ARRAY:
		errors.append("定义文件缺少 definitions 数组：%s" % path)
		return
	var row_list: Array = rows
	for row in row_list:
		if typeof(row) != TYPE_DICTIONARY:
			errors.append("定义条目不是对象：%s" % path)
			continue
		var row_dict: Dictionary = row
		var definition: RefCounted = CardDefinitionScript.new()
		definition.load_from_dict(row_dict, test_only)
		catalog.add_definition(definition)


## 读取一批文案并加入 catalog。
static func load_texts_into(
	catalog: RefCounted,
	path: String,
	errors: Array
) -> void:
	var data := read_json_object(path, errors)
	if data.is_empty():
		return
	var rows: Variant = data.get("texts", null)
	if typeof(rows) != TYPE_DICTIONARY:
		errors.append("文案文件缺少 texts 对象：%s" % path)
		return
	var row_dict: Dictionary = rows
	for key in row_dict.keys():
		catalog.add_text(StringName(str(key)), str(row_dict[key]))


## 读取一批实体牌（不校验数量与花色，校验交给 ContentValidator）。
static func load_card_instances(path: String, errors: Array) -> Array:
	var data := read_json_object(path, errors)
	if data.is_empty():
		return []
	var rows: Variant = data.get("cards", data.get("instances", null))
	if typeof(rows) != TYPE_ARRAY:
		errors.append("实体牌文件缺少 cards/instances 数组：%s" % path)
		return []
	var row_list: Array = rows
	var result: Array = []
	for row in row_list:
		if typeof(row) != TYPE_DICTIONARY:
			errors.append("实体牌条目不是对象：%s" % path)
			continue
		var row_dict: Dictionary = row
		var instance: RefCounted = CardInstanceScript.new()
		instance.load_from_dict(row_dict)
		result.append(instance)
	return result


## 加载正式基础内容（不含任何测试定义）。
static func load_base_catalog(errors: Array) -> RefCounted:
	var catalog: RefCounted = ContentCatalogScript.new()
	catalog.catalog_id = &"base_definitions_160"
	load_definitions_into(catalog, BASE_DEFINITIONS_PATH, false, errors)
	load_texts_into(catalog, BASE_TEXT_PATH, errors)
	load_definitions_into(catalog, FAIRY_CARDS_PATH, false, errors)
	load_texts_into(catalog, FAIRY_CARDS_PATH, errors)
	return catalog


## 加载显式标记的测试夹具（宝物测试数据），返回其实体牌。
static func apply_test_fixture(
	catalog: RefCounted,
	path: String,
	errors: Array
) -> Array:
	var data := read_json_object(path, errors)
	if data.is_empty():
		return []
	if not bool(data.get("test_only", false)):
		errors.append("测试夹具缺少 test_only 标记，拒绝加载：%s" % path)
		return []
	load_definitions_into(catalog, path, true, errors)
	load_texts_into(catalog, path, errors)
	return load_card_instances(path, errors)


## 读取牌表期望值（A 3.2–3.5 与 3.7 的独立录入）。
static func load_expectation(errors: Array) -> Dictionary:
	return read_json_object(EXPECTATION_PATH, errors)


## 一次性加载 F1 所需的全部内容。
## include_test_fixture 为 true 时额外加载测试宝物数据（只允许测试入口使用）。
static func load_f1_content(
	include_test_fixture: bool,
	errors: Array
) -> Dictionary:
	var catalog := load_base_catalog(errors)
	var deck_instances := load_card_instances(BASE_DECK_PATH, errors)
	var test_instances: Array = []
	if include_test_fixture:
		test_instances = apply_test_fixture(catalog, TREASURE_TEST_PATH, errors)
	var expectation := load_expectation(errors)
	return {
		"catalog": catalog,
		"outside_instances": load_card_instances(FAIRY_CARDS_PATH, errors),
		"deck_instances": deck_instances,
		"test_instances": test_instances,
		"expectation": expectation,
		"errors": errors,
	}
