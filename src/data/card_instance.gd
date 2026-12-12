## 实体牌（牌面实例）。
##
## 依据：A v1.6 3.1（花色与点数不写在牌名数据中；牌堆由「牌面实例表」构成）、
##       3.8 C12（每张实体牌 ID 唯一；花色与点数组合允许重复）、
##       B v1.0 第 4 章 CardInstance（实体 ID 唯一；当前区域独立记录）。
##
## 宝物牌「花色与点数为明确的无」：suit = CardEnums.SUIT_NONE(-1)、
## rank = CardEnums.RANK_NONE(-1)，并用 has_suit() / has_rank() 判断，不以 0 伪装。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")

## 实体 ID，全局唯一。
var instance_id: int = -1
## 所属牌名定义 ID。
var printed_definition_id: StringName = &""
var view_as: StringName = &""
var definition_id: StringName:
	get: return printed_definition_id if view_as == &"" else view_as
	set(value):
		printed_definition_id = value
		view_as = &""
## 花色，CardEnums.Suit 或 SUIT_NONE。
var suit: int = CardEnums.SUIT_NONE
## 点数，1..13 或 RANK_NONE。
var rank: int = CardEnums.RANK_NONE
## 当前所在区域 ID；空表示尚未置入任何区域。
var current_zone_id: StringName = &""
## 来源集合标记（ex / base）。A v1.6 附录 C.5 要求实现时标注 EX 来源；
## 附录 C.5 以外的牌标记为 base。
var source_set: StringName = &""
## 运行期专属池标签（F4-A / B v1.3.2 15.5 DEF-02）：本实体当前所属的 transient_pool_id；
## 0 表示不属于任何亮出池。它不是内容数据，只用于「成员属于本池、区域为 processing、
## 标签等于 pool_id」的三重一致性校验，禁止据区域 ID 反推池成员。
var transient_pool_id: int = 0
## Persistent physical-card resource; -1 means this card has no durability.
var durability: int = -1
## 解析过程中发现的问题。
var parse_errors: PackedStringArray = PackedStringArray()


## 从 JSON 字典填充；重复调用会先清空解析结果，避免残留上一次调用的错误。
func load_from_dict(data: Dictionary) -> void:
	parse_errors = PackedStringArray()
	instance_id = int(data.get("instance_id", -1))
	definition_id = StringName(str(data.get("definition_id", "")))
	source_set = StringName(str(data.get("source_set", "")))
	durability = 5 if definition_id == &"jiantian_ta" else -1
	if instance_id < 0:
		parse_errors.append("instance_id 缺失或非法：%s" % str(data.get("instance_id", null)))
	if definition_id == &"":
		parse_errors.append("definition_id 缺失")

	var suit_value: Variant = data.get("suit", null)
	if suit_value == null:
		suit = CardEnums.SUIT_NONE
	else:
		suit = CardEnums.suit_from_token(str(suit_value))
		if suit == CardEnums.SUIT_NONE:
			parse_errors.append("未知花色记号：%s" % str(suit_value))

	var rank_value: Variant = data.get("rank", null)
	if rank_value == null:
		rank = CardEnums.RANK_NONE
	else:
		rank = CardEnums.rank_from_token(str(rank_value))
		if rank == CardEnums.RANK_NONE:
			parse_errors.append("未知点数记号：%s" % str(rank_value))

	# 花色与点数必须同时存在或同时为「无」（A v1.6 3.6.3：宝物牌两者皆无）。
	if has_suit() != has_rank():
		parse_errors.append("花色与点数必须同时存在或同时为无")


## 是否有花色。
func has_suit() -> bool:
	return CardEnums.is_valid_suit(suit)


## 是否有点数。
func has_rank() -> bool:
	return CardEnums.is_valid_rank(rank)


## 牌面键：牌名 + 花色 + 点数。用于统计「包含牌名在内的牌面重复数量」（A v1.6 3.8 C12）。
func face_key() -> String:
	return "%s|%d|%d" % [String(definition_id), suit, rank]


## 人类可读的牌面描述，例如「黑桃7 杀」。
func face_label(display_name: String) -> String:
	return "%s%s %s" % [CardEnums.suit_label(suit), CardEnums.rank_label(rank), display_name]


## 序列化。
func to_dict() -> Dictionary:
	return {
		"instance_id": instance_id,
		"definition_id": String(definition_id),
		"suit": suit,
		"rank": rank,
		"current_zone_id": String(current_zone_id),
		"source_set": String(source_set),
		"transient_pool_id": transient_pool_id,
		"durability": durability,
	}
