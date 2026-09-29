## 卡牌定义（牌名级数据）。
##
## 依据：A v1.6 3.1 卡牌数据模型（数据与效果分离）；B v1.0 第 4 章核心数据契约。
## 职责边界：只做「牌名」级数据；每张实体牌的花色与点数由 CardInstance 记录，
## 同一牌名在牌堆中允许有多张不同或相同的牌面（A v1.6 3.1 / 3.8 C12）。
##
## 本文件不实现任何效果结算；effect_id 只是声明，供 F3 的效果注册表绑定。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")

## 定义 ID（如 sha / wuxiekeji），供规则与日志引用。唯一。
var definition_id: StringName = &""
## 文案键；面向玩家的显示名外置在 data/text/（A v1.6 TC-12 / 7.6）。
var text_key: StringName = &""
## 大类，CardEnums.CardClass。
var card_class: int = -1
## 锦囊时序，CardEnums.TrickTiming；非锦囊牌为 NOT_APPLICABLE。
var trick_timing: int = CardEnums.TrickTiming.NOT_APPLICABLE
## 装备位，CardEnums.EquipSlot；宝物牌不适用此字段（A v1.6 3.6.3）。
var equip_slot: int = CardEnums.EquipSlot.NOT_APPLICABLE
## 默认置入目的地，CardEnums.ZoneKind（A v1.6 3.1 / B v1.0 第 4 章）。
var default_destination: int = -1
## 攻击范围，仅武器适用；-1 表示不适用。
var attack_range: int = -1
## 伤害属性，CardEnums.DamageAttribute。
var damage_attribute: int = CardEnums.DamageAttribute.NONE
## 目标规则声明（数据化，A v1.6 3.1）；本批只登记声明，不执行合法性校验。
var target_rule: Dictionary = {}
## 效果 ID 声明；本批不注册处理器。
var effect_id: StringName = &""
## 供技能/查询使用的标签。
var tags: PackedStringArray = PackedStringArray()
## 是否为测试数据（GAP-008 / P-003）；正式内容入口必须拒绝测试定义。
var is_test_only: bool = false
## 解析过程中发现的问题；非空表示这条定义不可用。
var parse_errors: PackedStringArray = PackedStringArray()


## 从 JSON 字典填充本实例；记号非法时记录到 parse_errors，不抛异常、不做部分生效判定。
## 重复调用会先清空解析结果与标签，避免残留上一次调用的错误（parse_errors 只描述本次数据）。
func load_from_dict(data: Dictionary, test_only: bool = false) -> void:
	parse_errors = PackedStringArray()
	tags = PackedStringArray()
	is_test_only = test_only
	definition_id = StringName(str(data.get("definition_id", "")))
	text_key = StringName(str(data.get("text_key", "")))
	effect_id = StringName(str(data.get("effect_id", "")))

	if definition_id == &"":
		parse_errors.append("definition_id 缺失")
	if text_key == &"":
		parse_errors.append("text_key 缺失")

	var class_token := str(data.get("card_class", ""))
	card_class = CardEnums.card_class_from_token(class_token)
	if card_class < 0:
		parse_errors.append("未知 card_class：%s" % class_token)

	var timing_value: Variant = data.get("trick_timing", null)
	if timing_value == null:
		trick_timing = CardEnums.TrickTiming.NOT_APPLICABLE
	else:
		trick_timing = CardEnums.trick_timing_from_token(str(timing_value))
		if trick_timing < 0:
			parse_errors.append("未知 trick_timing：%s" % str(timing_value))

	var slot_value: Variant = data.get("equip_slot", null)
	if slot_value == null:
		equip_slot = CardEnums.EquipSlot.NOT_APPLICABLE
	else:
		equip_slot = CardEnums.equip_slot_from_token(str(slot_value))
		if equip_slot < 0:
			parse_errors.append("未知 equip_slot：%s" % str(slot_value))

	var destination_token := str(data.get("default_destination", ""))
	default_destination = CardEnums.zone_kind_from_token(destination_token)
	if default_destination < 0:
		parse_errors.append("未知 default_destination：%s" % destination_token)

	var range_value: Variant = data.get("attack_range", null)
	if range_value == null:
		attack_range = -1
	else:
		attack_range = int(range_value)

	damage_attribute = CardEnums.damage_attribute_from_token(
		str(data.get("damage_attribute", "none"))
	)
	if damage_attribute < 0:
		parse_errors.append("未知 damage_attribute")

	var rule_value: Variant = data.get("target_rule", null)
	if typeof(rule_value) == TYPE_DICTIONARY:
		var rule_dict: Dictionary = rule_value
		target_rule = rule_dict.duplicate(true)
	else:
		parse_errors.append("target_rule 缺失或不是对象")

	var tags_value: Variant = data.get("tags", null)
	if typeof(tags_value) == TYPE_ARRAY:
		var tag_list: Array = tags_value
		for tag in tag_list:
			tags.append(str(tag))
	else:
		parse_errors.append("tags 缺失或不是数组")


## 大类标签。
func card_class_label() -> String:
	return CardEnums.card_class_label(card_class)


## 是否为宝物牌。
func is_treasure() -> bool:
	return card_class == CardEnums.CardClass.TREASURE


## 是否为装备牌。
func is_equipment() -> bool:
	return card_class == CardEnums.CardClass.EQUIPMENT


## 是否为延时锦囊。
func is_delayed_trick() -> bool:
	return card_class == CardEnums.CardClass.TRICK \
		and trick_timing == CardEnums.TrickTiming.DELAYED


## 是否声明了有效装备位（解析失败的 -1 不算有效）。
func has_equip_slot() -> bool:
	return equip_slot >= CardEnums.EquipSlot.WEAPON \
		and equip_slot <= CardEnums.EquipSlot.MOUNT_MINUS


## 序列化（用于报告与排查）。
func to_dict() -> Dictionary:
	return {
		"definition_id": String(definition_id),
		"text_key": String(text_key),
		"card_class": card_class,
		"trick_timing": trick_timing,
		"equip_slot": equip_slot,
		"default_destination": default_destination,
		"attack_range": attack_range,
		"damage_attribute": damage_attribute,
		"target_rule": target_rule.duplicate(true),
		"effect_id": String(effect_id),
		"tags": Array(tags),
		"is_test_only": is_test_only,
	}
