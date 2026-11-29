## 模式仓库：内置模式的唯一构造入口（静态、无状态）。
##
## 依据：A v1.6 2.2（人数与身份配置表：5 人局 主公 1、忠臣 1、反贼 2、内奸 1；
##       8 人局 主公 1、忠臣 2、反贼 4、内奸 1；主公体力上限加 1；起始手牌 4）、
##       2.2a（阵营划分：camp_lord = 主公 + 忠臣；camp_rebel = 反贼；camp_spy = 内奸）、
##       5.2.1（5 人局）、5.2.2（8 人局）、5.4（模式数据模型）；
##       B v1.0 第 3 章（VictoryService 调用可插拔胜负策略）、
##       第 9 章数据驱动与扩展边界（新增模式只允许新增身份组成、阵营映射、模式配置）。
##
## 约束：不依赖 Node / UI / 帧时间 / 系统时钟，不使用随机源（TC-02）。
## 模式数据全部落在 ModeConfig 字段里，引擎通用逻辑不出现模式名或身份名分支
## （A v1.6 5.5-M1 / M4）。
extends RefCounted

const ModeConfigScript = preload("res://src/data/mode_config.gd")

## 5 人局模式 ID。
const MODE_ID_5 := &"classic_identity_5"
## 8 人局模式 ID。
const MODE_ID_8 := &"classic_identity_8"
## 2v2 对抗模式 ID。
const MODE_ID_2V2 := &"team_2v2"
const MODE_ID_CONTRACT := &"contract_2v2"
const MODE_ID_LANDLORD := &"landlord_3"
const MODE_ID_LANDLORD_CONTRACT := &"landlord_contract_3"
## 经典身份局的胜负策略 ID（A v1.6 5.3.4 / 5.4）。
const VICTORY_STRATEGY_ID := &"classic_identity"
## 2v2 对抗胜负策略 ID。
const VICTORY_STRATEGY_2V2 := &"team_2v2"

## 身份 ID：主公（占主公位）。
const IDENTITY_LORD := &"lord"
## 身份 ID：忠臣。
const IDENTITY_LOYALIST := &"loyalist"
## 身份 ID：反贼。
const IDENTITY_REBEL := &"rebel"
## 身份 ID：内奸。
const IDENTITY_SPY := &"spy"

## 2v2 身份 ID：队伍一（1号位与4号位）。
const IDENTITY_TEAM_A := &"team_a"
## 2v2 身份 ID：队伍二（2号位与3号位）。
const IDENTITY_TEAM_B := &"team_b"

## 阵营 ID：主公阵营（A v1.6 2.2a）。
const CAMP_LORD := &"camp_lord"
## 阵营 ID：反贼阵营（A v1.6 2.2a）。
const CAMP_REBEL := &"camp_rebel"
## 阵营 ID：内奸阵营（A v1.6 2.2a）。
const CAMP_SPY := &"camp_spy"

## 2v2 阵营 ID：队伍一阵营。
const CAMP_TEAM_A := &"camp_team_a"
## 2v2 阵营 ID：队伍二阵营。
const CAMP_TEAM_B := &"camp_team_b"

const IDENTITY_LANDLORD := &"landlord"
const IDENTITY_FARMER := &"farmer"
const CAMP_LANDLORD := &"camp_landlord"
const CAMP_FARMER := &"camp_farmer"


## 经典身份局 5 人局（A v1.6 5.2.1 / 2.2 表）。
static func classic_identity_5() -> RefCounted:
	var mode: RefCounted = ModeConfigScript.new()
	mode.mode_id = MODE_ID_5
	mode.display_name = "经典身份局·5 人局"
	mode.min_players = 5
	mode.max_players = 5
	mode.starting_hand_size = 4
	mode.lord_max_health_bonus = 1
	mode.lord_identity_id = IDENTITY_LORD
	mode.identities = _identity_definitions()
	mode.camps = _camp_definitions()
	mode.identity_counts_by_players = {
		5: {
			IDENTITY_LORD: 1,
			IDENTITY_LOYALIST: 1,
			IDENTITY_REBEL: 2,
			IDENTITY_SPY: 1,
		},
	}
	mode.identity_to_camp = _identity_to_camp_map()
	mode.victory_strategy_id = VICTORY_STRATEGY_ID
	return mode


## 经典身份局 8 人局（A v1.6 5.2.2 / 2.2 表）。
static func classic_identity_8() -> RefCounted:
	var mode: RefCounted = ModeConfigScript.new()
	mode.mode_id = MODE_ID_8
	mode.display_name = "经典身份局·8 人局"
	mode.min_players = 8
	mode.max_players = 8
	mode.starting_hand_size = 4
	mode.lord_max_health_bonus = 1
	mode.lord_identity_id = IDENTITY_LORD
	mode.identities = _identity_definitions()
	mode.camps = _camp_definitions()
	mode.identity_counts_by_players = {
		8: {
			IDENTITY_LORD: 1,
			IDENTITY_LOYALIST: 2,
			IDENTITY_REBEL: 4,
			IDENTITY_SPY: 1,
		},
	}
	mode.identity_to_camp = _identity_to_camp_map()
	mode.victory_strategy_id = VICTORY_STRATEGY_ID
	return mode


## 2v2 对抗模式（4 人局，两个队伍对抗，不分身份，1/4号位为队伍一，2/3号位为队伍二）。
static func team_2v2() -> RefCounted:
	var mode: RefCounted = ModeConfigScript.new()
	mode.mode_id = MODE_ID_2V2
	mode.display_name = "2v2 对抗模式"
	mode.min_players = 4
	mode.max_players = 4
	mode.starting_hand_size = 4
	mode.lord_max_health_bonus = 0
	mode.lord_identity_id = &""
	mode.identities = _identity_definitions_2v2()
	mode.camps = _camp_definitions_2v2()
	mode.identity_counts_by_players = {
		4: {
			IDENTITY_TEAM_A: 2,
			IDENTITY_TEAM_B: 2,
		},
	}
	mode.identity_to_camp = _identity_to_camp_map_2v2()
	mode.victory_strategy_id = VICTORY_STRATEGY_2V2
	return mode


static func contract_2v2() -> RefCounted:
	var mode := team_2v2()
	mode.mode_id = MODE_ID_CONTRACT
	mode.display_name = "契约场"
	return mode


static func landlord_3() -> RefCounted:
	var mode := ModeConfigScript.new()
	mode.mode_id = MODE_ID_LANDLORD
	mode.display_name = "斗地主场"
	mode.min_players = 3
	mode.max_players = 3
	mode.lord_max_health_bonus = 1
	mode.lord_identity_id = IDENTITY_LANDLORD
	mode.fixed_lord_seat_id = 1
	mode.identities = [
		{"identity_id": IDENTITY_LANDLORD, "label": "地主", "camp_id": CAMP_LANDLORD, "is_lord": true, "is_public": true},
		{"identity_id": IDENTITY_FARMER, "label": "农民", "camp_id": CAMP_FARMER, "is_lord": false, "is_public": true},
	]
	mode.camps = [
		{"camp_id": CAMP_LANDLORD, "label": "地主", "identity_ids": [IDENTITY_LANDLORD]},
		{"camp_id": CAMP_FARMER, "label": "农民", "identity_ids": [IDENTITY_FARMER]},
	]
	mode.identity_to_camp = {IDENTITY_LANDLORD: CAMP_LANDLORD, IDENTITY_FARMER: CAMP_FARMER}
	mode.identity_counts_by_players = {3: {IDENTITY_LANDLORD: 1, IDENTITY_FARMER: 2}}
	mode.victory_strategy_id = &"landlord"
	return mode


static func landlord_contract_3() -> RefCounted:
	var mode := landlord_3()
	mode.mode_id = MODE_ID_LANDLORD_CONTRACT
	mode.display_name = "斗地主·契约场"
	return mode


static func default_mode_id(seats: int, contract: bool = false) -> StringName:
	if contract:
		match seats:
			3: return MODE_ID_LANDLORD_CONTRACT
			4: return MODE_ID_CONTRACT
		return &""
	match seats:
		3: return MODE_ID_LANDLORD
		4: return MODE_ID_2V2
		5: return MODE_ID_5
		8: return MODE_ID_8
	return &""


static func is_team_mode(mode_id: StringName) -> bool:
	return mode_id in [MODE_ID_2V2, MODE_ID_CONTRACT]


static func is_landlord_mode(mode_id: StringName) -> bool:
	return mode_id in [MODE_ID_LANDLORD, MODE_ID_LANDLORD_CONTRACT]


static func is_contract_mode(mode_id: StringName) -> bool:
	return mode_id in [MODE_ID_CONTRACT, MODE_ID_LANDLORD_CONTRACT]


static func has_public_camps(mode_id: StringName) -> bool:
	return is_team_mode(mode_id) or is_landlord_mode(mode_id)


## 按模式 ID 取模式；未知 ID 返回 null。
static func by_id(mode_id: StringName) -> RefCounted:
	match mode_id:
		MODE_ID_5:
			return classic_identity_5()
		MODE_ID_8:
			return classic_identity_8()
		MODE_ID_2V2:
			return team_2v2()
		MODE_ID_CONTRACT:
			return contract_2v2()
		MODE_ID_LANDLORD:
			return landlord_3()
		MODE_ID_LANDLORD_CONTRACT:
			return landlord_contract_3()
	return null


## 全部内置模式 ID（升序，供界面与校验枚举）。
static func mode_ids() -> Array:
	return [MODE_ID_2V2, MODE_ID_5, MODE_ID_8, MODE_ID_CONTRACT, MODE_ID_LANDLORD, MODE_ID_LANDLORD_CONTRACT]


## 身份定义（A v1.6 2.2 开局流程第 2 条：仅主公身份明置 is_public=true，其余暗置）。
## 每次调用返回新的 Array 与新的 Dictionary，调用方修改不会污染其它模式实例。
static func _identity_definitions() -> Array:
	return [
		{
			"identity_id": IDENTITY_LORD,
			"label": "主公",
			"camp_id": CAMP_LORD,
			"is_lord": true,
			"is_public": true,
		},
		{
			"identity_id": IDENTITY_LOYALIST,
			"label": "忠臣",
			"camp_id": CAMP_LORD,
			"is_lord": false,
			"is_public": false,
		},
		{
			"identity_id": IDENTITY_REBEL,
			"label": "反贼",
			"camp_id": CAMP_REBEL,
			"is_lord": false,
			"is_public": false,
		},
		{
			"identity_id": IDENTITY_SPY,
			"label": "内奸",
			"camp_id": CAMP_SPY,
			"is_lord": false,
			"is_public": false,
		},
	]


## 阵营定义（A v1.6 2.2a 阵营划分表）。
static func _camp_definitions() -> Array:
	return [
		{
			"camp_id": CAMP_LORD,
			"label": "主公阵营",
			"identity_ids": [IDENTITY_LORD, IDENTITY_LOYALIST],
		},
		{
			"camp_id": CAMP_REBEL,
			"label": "反贼阵营",
			"identity_ids": [IDENTITY_REBEL],
		},
		{
			"camp_id": CAMP_SPY,
			"label": "内奸阵营",
			"identity_ids": [IDENTITY_SPY],
		},
	]


## 身份到阵营的映射，由阵营定义的 identity_ids 反推，避免两份数据静默分叉。
static func _identity_to_camp_map() -> Dictionary:
	var mapping: Dictionary = {}
	for camp in _camp_definitions():
		var camp_id := StringName(camp["camp_id"])
		var identity_ids: Array = camp["identity_ids"]
		for identity_id in identity_ids:
			mapping[StringName(identity_id)] = camp_id
	return mapping


## 2v2 身份定义（不分身份，两队公开对抗，全员明置）。
static func _identity_definitions_2v2() -> Array:
	return [
		{
			"identity_id": IDENTITY_TEAM_A,
			"label": "队伍一",
			"camp_id": CAMP_TEAM_A,
			"is_lord": false,
			"is_public": true,
		},
		{
			"identity_id": IDENTITY_TEAM_B,
			"label": "队伍二",
			"camp_id": CAMP_TEAM_B,
			"is_lord": false,
			"is_public": true,
		},
	]


## 2v2 阵营定义。
static func _camp_definitions_2v2() -> Array:
	return [
		{
			"camp_id": CAMP_TEAM_A,
			"label": "队伍一阵营",
			"identity_ids": [IDENTITY_TEAM_A],
		},
		{
			"camp_id": CAMP_TEAM_B,
			"label": "队伍二阵营",
			"identity_ids": [IDENTITY_TEAM_B],
		},
	]


## 2v2 身份到阵营映射。
static func _identity_to_camp_map_2v2() -> Dictionary:
	var mapping: Dictionary = {}
	for camp in _camp_definitions_2v2():
		var camp_id := StringName(camp["camp_id"])
		var identity_ids: Array = camp["identity_ids"]
		for identity_id in identity_ids:
			mapping[StringName(identity_id)] = camp_id
	return mapping

