## 区域 ID 的规范化构造与固定区域常量。
##
## 依据：A v1.6 2.4 游戏区域（主牌堆/弃牌堆/场外牌堆/手牌/装备区/宝物区/判定区/处理区）、
##       3.0.4 DK-01（主牌堆与弃牌堆是两个独立区域对象）、DK-05（场外牌堆允许存在多份）、
##       DK-08（宝物区必须是独立区域对象）；B v1.0 第 4 章 ZoneState。
##
## 区域 ID 只是标识；区域的种类、归属角色与来源记录在 ZoneState 上，不靠解析字符串推断。
extends RefCounted

## 主牌堆。
const MAIN_DECK := &"zone:main_deck"
## 弃牌堆。
const DISCARD_PILE := &"zone:discard_pile"
## 处理区（正在结算中的牌）。
const PROCESSING := &"zone:processing"


## 场外牌堆（按来源区分；DK-05 允许存在多份）。
static func out_of_game(source_id: StringName) -> StringName:
	return StringName("zone:out_of_game:%s" % String(source_id))


## 某席位的装备区。
static func equipment(seat_id: int) -> StringName:
	return StringName("zone:equipment:%d" % seat_id)


## 某席位的手牌区。
static func hand(seat_id: int) -> StringName:
	return StringName("zone:hand:%d" % seat_id)


## 某席位的宝物区。
static func treasure(seat_id: int) -> StringName:
	return StringName("zone:treasure:%d" % seat_id)


## 某席位的判定区。
static func judgment(seat_id: int) -> StringName:
	return StringName("zone:judgment:%d" % seat_id)


## 某席位的四个角色区域 ID（A v1.6 2.4：手牌、装备区、宝物区、判定区）。
static func character_zone_ids(seat_id: int) -> Array:
	return [hand(seat_id), equipment(seat_id), treasure(seat_id), judgment(seat_id)]


## 与席位无关的固定区域 ID。
static func fixed_zone_ids() -> Array:
	return [MAIN_DECK, DISCARD_PILE, PROCESSING]
