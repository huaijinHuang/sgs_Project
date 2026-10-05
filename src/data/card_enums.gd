## 卡牌与区域的枚举常量（纯数据，无副作用）。
##
## 依据：A v1.6 第 3 章（3.1 卡牌数据模型、3.6 宝物牌）；B v1.0 第 4 章核心数据契约。
## 约束：不依赖 Node / Control / UI / 帧时间 / 系统时钟（TC-02）。
##
## 无花色与无点数的表示：宝物牌「花色与点数为明确的无，不以 0 伪装」（B v1.0 第 4 章），
## 因此用 SUIT_NONE = -1 与 RANK_NONE = -1 表示「无」，并提供 has_suit() / has_rank() 判断。
extends RefCounted

## 牌的大类。宝物牌是第四个并列大类（A v1.6 3.6.1）。
enum CardClass {
	BASIC,      ## 基本牌
	TRICK,      ## 锦囊牌
	EQUIPMENT,  ## 装备牌
	TREASURE,   ## 宝物牌
}

## 锦囊时序，仅锦囊牌适用（A v1.6 3.1）。
enum TrickTiming {
	NOT_APPLICABLE,  ## 非锦囊牌
	INSTANT,         ## 普通（即时）锦囊
	DELAYED,         ## 延时锦囊
}

## 装备位，仅装备牌适用；宝物牌不适用此字段（A v1.6 3.1 / 3.6.3）。
enum EquipSlot {
	NOT_APPLICABLE,
	WEAPON,       ## 武器
	ARMOR,        ## 防具
	MOUNT_PLUS,   ## 加一马（防御马）
	MOUNT_MINUS,  ## 减一马（进攻马）
}

## 伤害属性（A v1.6 2.8）。
enum DamageAttribute {
	NONE,
	NORMAL,   ## 普通（无色）
	FIRE,     ## 火焰
	THUNDER,  ## 雷电
}

## 花色。取值为 0..3，SUIT_NONE = -1 表示「无花色」。
enum Suit {
	SPADE,    ## 黑桃
	HEART,    ## 红桃
	CLUB,     ## 梅花
	DIAMOND,  ## 方块
}

const SUIT_NONE := -1
const RANK_NONE := -1
const RANK_MIN := 1   ## A
const RANK_MAX := 13  ## K

## 区域种类（A v1.6 2.4 / 3.0；B v1.0 第 4 章 ZoneState）。
enum ZoneKind {
	MAIN_DECK,      ## 主牌堆
	DISCARD_PILE,   ## 弃牌堆
	PROCESSING,     ## 处理区
	OUT_OF_GAME,    ## 场外牌堆（DK-05：允许存在多份）
	HAND,           ## 手牌区
	EQUIPMENT,      ## 装备区
	TREASURE,       ## 宝物区
	JUDGMENT,       ## 判定区
}

## 装备区容量：四个槽位（B v1.0 第 4 章「装备区保留四个槽位」）。
const EQUIPMENT_SLOT_COUNT := 4
## 宝物区容量：没有数量上限（A v1.6 TR-05 / B v1.0 第 4 章）。-1 表示不限。
const CAPACITY_UNLIMITED := -1

const CARD_CLASS_TOKENS := {
	"basic": CardClass.BASIC,
	"trick": CardClass.TRICK,
	"equipment": CardClass.EQUIPMENT,
	"treasure": CardClass.TREASURE,
}

const TRICK_TIMING_TOKENS := {
	"instant": TrickTiming.INSTANT,
	"delayed": TrickTiming.DELAYED,
}

const EQUIP_SLOT_TOKENS := {
	"weapon": EquipSlot.WEAPON,
	"armor": EquipSlot.ARMOR,
	"mount_plus": EquipSlot.MOUNT_PLUS,
	"mount_minus": EquipSlot.MOUNT_MINUS,
}

const DAMAGE_ATTRIBUTE_TOKENS := {
	"none": DamageAttribute.NONE,
	"normal": DamageAttribute.NORMAL,
	"fire": DamageAttribute.FIRE,
	"thunder": DamageAttribute.THUNDER,
}

const ZONE_KIND_TOKENS := {
	"main_deck": ZoneKind.MAIN_DECK,
	"discard_pile": ZoneKind.DISCARD_PILE,
	"processing": ZoneKind.PROCESSING,
	"out_of_game": ZoneKind.OUT_OF_GAME,
	"hand": ZoneKind.HAND,
	"equipment": ZoneKind.EQUIPMENT,
	"treasure": ZoneKind.TREASURE,
	"judgment": ZoneKind.JUDGMENT,
}

## A v1.6 3.7 与附录 C 使用的花色记号。
const SUIT_TOKENS := {
	"黑桃": Suit.SPADE,
	"红桃": Suit.HEART,
	"梅花": Suit.CLUB,
	"方块": Suit.DIAMOND,
}

## A v1.6 3.7 与附录 C 使用的点数记号。
const RANK_TOKENS := {
	"A": 1,
	"2": 2,
	"3": 3,
	"4": 4,
	"5": 5,
	"6": 6,
	"7": 7,
	"8": 8,
	"9": 9,
	"10": 10,
	"J": 11,
	"Q": 12,
	"K": 13,
}

const SUIT_LABELS := ["黑桃", "红桃", "梅花", "方块"]
const CARD_CLASS_LABELS := ["基本牌", "锦囊牌", "装备牌", "宝物牌"]
const EQUIP_SLOT_LABELS := ["不适用", "武器", "防具", "加一马", "减一马"]
const ZONE_KIND_LABELS := [
	"主牌堆", "弃牌堆", "处理区", "场外牌堆", "手牌区", "装备区", "宝物区", "判定区",
]
## 目标规则 kind 的合法取值（A v1.6 3.1「目标规则必须数据化」的声明式取值）。
## F3 按 B v1.2 14.1 增补 one_effect：效果对象目标规则，目标为当前活动效果作用域
## （无懈可击使用）；其目标数量按该单个有效作用域计算，不按角色席位计数。
const TARGET_KIND_TOKENS := [
	"none", "self", "one", "one_other", "one_or_two", "all", "all_others", "one_effect",
]
## 目标规则 range 的合法取值。
const TARGET_RANGE_TOKENS := [
	"none", "distance_1", "attack_range",
]
## 目标规则 requires 的合法标签集合（仅登记 A 中已明示的目标附加条件）。
const TARGET_REQUIRE_TOKENS := [
	"alive",
	"wounded",
	"has_cards",
	"has_hand_cards",
	"has_equipped_weapon",
	"has_legal_slash_target",
	"trick_effect_in_response_window",
]


## 由 JSON 记号取大类；未知记号返回 -1。
static func card_class_from_token(token: String) -> int:
	return int(CARD_CLASS_TOKENS.get(token, -1))


## 由 JSON 记号取锦囊时序；未知记号返回 -1。
static func trick_timing_from_token(token: String) -> int:
	return int(TRICK_TIMING_TOKENS.get(token, -1))


## 由 JSON 记号取装备位；未知记号返回 -1。
static func equip_slot_from_token(token: String) -> int:
	return int(EQUIP_SLOT_TOKENS.get(token, -1))


## 由 JSON 记号取伤害属性；未知记号返回 -1。
static func damage_attribute_from_token(token: String) -> int:
	return int(DAMAGE_ATTRIBUTE_TOKENS.get(token, -1))


## 由 JSON 记号取区域种类；未知记号返回 -1。
static func zone_kind_from_token(token: String) -> int:
	return int(ZONE_KIND_TOKENS.get(token, -1))


## 由 JSON 记号取花色；未知记号返回 SUIT_NONE。
static func suit_from_token(token: String) -> int:
	return int(SUIT_TOKENS.get(token, SUIT_NONE))


## 由 JSON 记号取点数；未知记号返回 RANK_NONE。
static func rank_from_token(token: String) -> int:
	return int(RANK_TOKENS.get(token, RANK_NONE))


## 花色是否有效。
static func is_valid_suit(suit: int) -> bool:
	return suit >= Suit.SPADE and suit <= Suit.DIAMOND


## 点数是否有效。
static func is_valid_rank(rank: int) -> bool:
	return rank >= RANK_MIN and rank <= RANK_MAX


## 是否为角色区域（手牌、装备区、宝物区、判定区；A v1.6 2.4）。
static func is_character_zone(kind: int) -> bool:
	return kind == ZoneKind.HAND or kind == ZoneKind.EQUIPMENT \
		or kind == ZoneKind.TREASURE or kind == ZoneKind.JUDGMENT


## 大类的中文标签。
static func card_class_label(card_class: int) -> String:
	if card_class < 0 or card_class >= CARD_CLASS_LABELS.size():
		return "未知大类(%d)" % card_class
	return CARD_CLASS_LABELS[card_class]


## 区域种类的中文标签。
static func zone_kind_label(kind: int) -> String:
	if kind < 0 or kind >= ZONE_KIND_LABELS.size():
		return "未知区域(%d)" % kind
	return ZONE_KIND_LABELS[kind]


## 花色标签；无花色时返回「无花色」。
static func suit_label(suit: int) -> String:
	if not is_valid_suit(suit):
		return "无花色"
	return SUIT_LABELS[suit]


## 点数标签；无点数时返回「无点数」。
static func rank_label(rank: int) -> String:
	if not is_valid_rank(rank):
		return "无点数"
	for token in RANK_TOKENS.keys():
		if int(RANK_TOKENS[token]) == rank:
			return String(token)
	return "?%d" % rank
