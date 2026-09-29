## 内容清单：牌名定义与文案的只读索引。
##
## 依据：B v1.0 第 2 章数据层（ContentCatalog / ContentValidator：不运行对局，不依赖规则、AI 或界面）、
##       第 4 章 CardDefinition 契约；A v1.6 3.1 / 3.6.3 / TC-12。
##
## 职责边界：只持有定义与文案，不做校验判定（校验在 ContentValidator），不改动对局状态。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")

## 内容清单标识，便于报告与排查。
var catalog_id: StringName = &""
## 定义 ID -> CardDefinition。
var definitions: Dictionary = {}
## 文案键 -> 文案。
var texts: Dictionary = {}
## 加载期发现的错误（重复定义 ID、解析失败等）。
var load_errors: PackedStringArray = PackedStringArray()


## 加入一条定义；重复 ID 记入 load_errors 并保留先到者。
func add_definition(definition: RefCounted) -> void:
	var key: StringName = definition.definition_id
	if key == &"":
		load_errors.append("存在 definition_id 为空的定义")
		return
	if definitions.has(key):
		load_errors.append("定义 ID 重复：%s" % String(key))
		return
	definitions[key] = definition
	for message in definition.parse_errors:
		load_errors.append("定义 %s：%s" % [String(key), message])


## 加入文案键。
func add_text(key: StringName, value: String) -> void:
	if texts.has(key):
		load_errors.append("文案键重复：%s" % String(key))
		return
	texts[key] = value


## 取定义；不存在返回 null。
func definition(definition_id: StringName) -> RefCounted:
	if definitions.has(definition_id):
		return definitions[definition_id]
	return null


## 是否存在该定义。
func has_definition(definition_id: StringName) -> bool:
	return definitions.has(definition_id)


## 定义数量。
func definition_count() -> int:
	return definitions.size()


## 取文案；不存在返回空串。
func text_for(text_key: StringName) -> String:
	if texts.has(text_key):
		return String(texts[text_key])
	return ""


## 取定义显示名；缺失时回退为定义 ID，便于报告定位。
func display_name(definition_id: StringName) -> String:
	var item := definition(definition_id)
	if item == null:
		return String(definition_id)
	var name_text := text_for(item.text_key)
	if name_text == "":
		return String(definition_id)
	return name_text


## 取大类；未定义返回 -1。
func card_class_of(definition_id: StringName) -> int:
	var item := definition(definition_id)
	if item == null:
		return -1
	return item.card_class


## 取装备位；未定义返回 NOT_APPLICABLE。
func equip_slot_of(definition_id: StringName) -> int:
	var item := definition(definition_id)
	if item == null:
		return CardEnums.EquipSlot.NOT_APPLICABLE
	return item.equip_slot


## 取默认置入目的地；未定义返回 -1。
func default_destination_of(definition_id: StringName) -> int:
	var item := definition(definition_id)
	if item == null:
		return -1
	return item.default_destination


## 取攻击范围；不适用返回 -1。
func attack_range_of(definition_id: StringName) -> int:
	var item := definition(definition_id)
	if item == null:
		return -1
	return item.attack_range


## 是否为延时锦囊。
func is_delayed_trick(definition_id: StringName) -> bool:
	var item := definition(definition_id)
	if item == null:
		return false
	return item.is_delayed_trick()


## 取锦囊时序；未定义或非锦囊返回 NOT_APPLICABLE。
func trick_timing_of(definition_id: StringName) -> int:
	var item := definition(definition_id)
	if item == null:
		return CardEnums.TrickTiming.NOT_APPLICABLE
	return item.trick_timing


## 是否为宝物牌。
func is_treasure(definition_id: StringName) -> bool:
	var item := definition(definition_id)
	if item == null:
		return false
	return item.is_treasure()


## 取标签。
func tags_of(definition_id: StringName) -> PackedStringArray:
	var item := definition(definition_id)
	if item == null:
		return PackedStringArray()
	return item.tags


## 是否包含任何测试专用定义（GAP-008 / B 第 9 章）。
func contains_test_definitions() -> bool:
	for key in definitions.keys():
		if definitions[key].is_test_only:
			return true
	return false


## 测试专用定义 ID 列表（升序，字符串形式）。
func test_definition_ids() -> Array:
	var result: Array = []
	for key in definitions.keys():
		if definitions[key].is_test_only:
			result.append(String(key))
	result.sort()
	return result


## 全部定义 ID（升序，字符串形式）。
func definition_ids() -> Array:
	var result: Array = []
	for key in definitions.keys():
		result.append(String(key))
	result.sort()
	return result


## 显示名 -> 定义 ID。显示名重复时必须报错并让该名字不可解析（不留下 &"" 这类假键）。
func display_name_index() -> Dictionary:
	var index := {}
	for key in definitions.keys():
		var name_text := display_name(key)
		if index.has(name_text):
			load_errors.append("文案显示名重复：%s（定义 %s 与 %s）" % [
				name_text, String(index[name_text]), String(key),
			])
			index.erase(name_text)
		else:
			index[name_text] = key
	return index
