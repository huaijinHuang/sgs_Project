## 席位（角色）状态 —— 角色属性 + 四个角色区域。
##
## 依据：A v1.6 2.4（角色属性：身份、武将、势力、性别、体力值、体力上限、技能、状态标记；
##       角色区域指手牌、装备区、宝物区、判定区四个区域）、2.2（主公身份明置、其余暗置）、
##       2.2a（阵营与势力是两个独立字段；身份与阵营不因观察者权限而从权威状态中删除）、
##       2.9（阵亡角色不再参与任何结算）、B v1.0 第 4 章 PlayerState 契约。
##
## 本类是纯数据；写入一律经 StateStore / SessionKernel 的规则步骤
## （B v1.0 第 2 章：规则层是唯一合法状态写入者）。
##
## 未实现字段的说明：翻面、横置（铁索）、酒、额外回合等状态标记属 F3/F4 机制，
## 本批不创建没有实际用途的占位字段（A v1.6 2.11）。
extends RefCounted

const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")

## 稳定席位 ID；面向玩家的一号／二号座次由内核从主公起沿回合方向编号。
var seat_id: int = -1
## 席位的显示标签（正式武将与原创武将内容由需求方提供；见 GAP-008 的测试占位边界）。
var label: StringName = &""
## 手牌区 ID。
var hand_zone_id: StringName = &""
## 装备区 ID。
var equipment_zone_id: StringName = &""
## 宝物区 ID。
var treasure_zone_id: StringName = &""
## 判定区 ID。
var judgment_zone_id: StringName = &""

## ---- F2 角色属性（A v1.6 2.4）----
## 武将 ID；F2 允许为空（正式武将池由需求方提供，本批不伪造武将记录）。
var hero_id: StringName = &""
## 身份 ID；由模式配置表定义，不在引擎中硬编码（A v1.6 2.2）。
var identity_id: StringName = &""
## 阵营 ID；由身份映射而来，胜负逻辑只认阵营（A v1.6 2.2a / 2.3）。
var camp_id: StringName = &""
## 势力 ID；与阵营正交的武将属性（A v1.6 2.2a 第 4 条）。
var faction_id: StringName = &""
## 性别（A v1.6 2.4）；0=未指定，1=男，2=女。
var gender: int = 0
## 是否占据主公位（A v1.6 2.2；用主公位字段而非身份名判断，见 A 5.5 M2）。
var is_lord: bool = false
## 身份牌明置状态（F2Enums.IdentityReveal）。
var identity_reveal: int = F2Enums.IdentityReveal.HIDDEN
## 当前体力值；可降至 0 以下（濒死期间记录为负值，A v1.6 2.8）。
var health: int = 0
## 体力上限（A v1.6 2.4；手牌上限依据）。
var max_health: int = 0
## 是否存活。
var alive: bool = true
## 是否处于濒死结算中（A v1.6 2.9）。
var dying: bool = false
## 状态标记集合，键为 F2Enums.StateFlag 的 Token，值为 true。
var flags: Dictionary = {}
## Public resource state. Private peeked faces live only in the owning frame.
var hero_runtime: Dictionary = {}


## 初始化席位与四个角色区域 ID。
func setup(p_seat_id: int, p_label: StringName) -> void:
	seat_id = p_seat_id
	label = p_label
	hand_zone_id = ZoneIds.hand(p_seat_id)
	equipment_zone_id = ZoneIds.equipment(p_seat_id)
	treasure_zone_id = ZoneIds.treasure(p_seat_id)
	judgment_zone_id = ZoneIds.judgment(p_seat_id)


## 设置体力上限并把当前体力补满（开局装配用）。
func setup_health(p_max_health: int) -> void:
	max_health = p_max_health
	health = p_max_health


## 四个角色区域 ID。
func character_zone_ids() -> Array:
	return [
		hand_zone_id, equipment_zone_id, treasure_zone_id, judgment_zone_id,
	]


## 是否已受伤（A v1.6 2.13 第 1 问：使用桃的目标必须是已受伤角色）。
func is_wounded() -> bool:
	return alive and health < max_health


## 某状态标记是否成立。
func has_flag(flag: int) -> bool:
	return flags.has(F2Enums.state_flag_token(flag))


## 设置状态标记。
func set_flag(flag: int, value: bool = true) -> void:
	var key := F2Enums.state_flag_token(flag)
	if value:
		flags[key] = true
	else:
		flags.erase(key)


## 序列化（排序输出，保证确定性比对不依赖字典遍历顺序；A v1.6 7.3 DT-03）。
func to_dict() -> Dictionary:
	var flag_keys: Array = flags.keys()
	flag_keys.sort()
	return {
		"seat_id": seat_id,
		"label": String(label),
		"hero_id": String(hero_id),
		"identity_id": String(identity_id),
		"camp_id": String(camp_id),
		"faction_id": String(faction_id),
		"gender": gender,
		"is_lord": is_lord,
		"identity_reveal": identity_reveal,
		"health": health,
		"max_health": max_health,
		"alive": alive,
		"dying": dying,
		"flags": flag_keys,
		"hero_runtime": hero_runtime.duplicate(true),
		"hand_zone_id": String(hand_zone_id),
		"equipment_zone_id": String(equipment_zone_id),
		"treasure_zone_id": String(treasure_zone_id),
		"judgment_zone_id": String(judgment_zone_id),
	}
