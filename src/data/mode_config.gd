## 模式配置（纯数据 + 只读查询）。
##
## 依据：A v1.6 2.2（人数与身份配置表、身份由模式配置表定义而不在引擎中硬编码）、
##       2.2a（阵营系统：阵营是身份的归并集合，由模式配置定义）、
##       5.4（模式数据模型：模式 ID、显示名、人数范围、身份组成、阵营划分、胜负策略、
##       起始手牌数、主公体力上限加成）、5.5（M1 禁止硬编码身份名；M2 用主公位字段而非
##       身份名判断；M3 阵营数量变化不得写死胜负逻辑；M4 模式差异必须落在配置字段里）、
##       5.3.4（胜负策略必须可插拔，能输出面向玩家的胜利条件文案）；
##       B v1.0 第 4 章核心数据契约（PlayerState 的「身份与阵营分开」）、
##       第 9 章数据驱动与扩展边界（新增模式只允许新增身份组成、阵营映射、模式配置）。
##
## 约束：不依赖 Node / UI / 帧时间 / 系统时钟，不使用任何随机源（TC-02）。
## 本类只回答「这个模式是什么」；「谁获胜」由可插拔胜负策略负责
## （B v1.0 第 3 章 VictoryService；见 src/rules/victory/ 下的策略实现）。
extends RefCounted

## 模式 ID（A v1.6 5.4「模式 ID：唯一标识」）。
var mode_id: StringName = &""
## 面向玩家的模式名（A v1.6 5.4「显示名」）。
var display_name: String = ""
## 允许的最小人数（A v1.6 5.4「人数范围」）。
var min_players: int = 0
## 允许的最大人数。
var max_players: int = 0
## 起始手牌数（A v1.6 2.2 开局流程第 4 条、5.2.1 / 5.2.2「起始手牌 4 张」）。
var starting_hand_size: int = 4
## 主公体力上限加成（A v1.6 2.2 关键设定、5.2.1 / 5.2.2「武主体力上限加 1」）。
var lord_max_health_bonus: int = 1
## 占据主公位的身份 ID（A v1.6 5.5-M2：用主公位字段而非身份名判断）。
var lord_identity_id: StringName = &""
## 需要固定引擎席位时指定。0 表示由身份洗牌决定。
var fixed_lord_seat_id: int = 0
## 身份定义列表，元素为身份定义 Dictionary（A v1.6 2.2「每个身份包含：身份 ID、显示名、
## 所属阵营、是否占据主公位」）：
## {"identity_id": StringName, "label": String, "camp_id": StringName,
##  "is_lord": bool, "is_public": bool}
var identities: Array = []
## 阵营定义列表，元素为阵营定义 Dictionary（A v1.6 2.2a）：
## {"camp_id": StringName, "label": String, "identity_ids": Array}
var camps: Array = []
## 按人数给出的身份组成：int(人数) -> {StringName(身份 ID): int(数量)}（A v1.6 2.2 表）。
var identity_counts_by_players: Dictionary = {}
## 身份到阵营的映射：StringName(身份 ID) -> StringName(阵营 ID)（A v1.6 2.2a）。
var identity_to_camp: Dictionary = {}
## 胜负策略 ID（A v1.6 5.4「胜负策略：引用一个可插拔的胜负判定实现」）。
var victory_strategy_id: StringName = &"classic_identity"


## 指定人数的身份组成；返回 {StringName(身份 ID): int} 的新副本。
## 不支持的人数返回空字典（不返回 null，也不返回内部字典的引用）。
func identity_count(player_count: int) -> Dictionary:
	var result: Dictionary = {}
	if not identity_counts_by_players.has(player_count):
		return result
	var source: Dictionary = identity_counts_by_players[player_count]
	for identity_id in source.keys():
		result[StringName(identity_id)] = int(source[identity_id])
	return result


## 人数是否在模式范围内且该人数有身份配置（A v1.6 2.2 表只给出 3 至 8 人）。
func supports_player_count(player_count: int) -> bool:
	if player_count < min_players or player_count > max_players:
		return false
	return not identity_count(player_count).is_empty()


## 身份所属阵营；未映射返回空 StringName（A v1.6 2.2a：引擎只认阵营）。
func camp_of_identity(identity_id: StringName) -> StringName:
	if identity_to_camp.has(identity_id):
		return StringName(identity_to_camp[identity_id])
	return &""


## 经典身份的内奸投向反贼，双阵营玩法直接取另一阵营。
func opposing_camp(camp: StringName) -> StringName:
	if victory_strategy_id == &"classic_identity":
		return &"camp_lord" if camp == &"camp_rebel" else &"camp_rebel"
	var ids := camp_ids()
	if ids.size() == 2 and ids.has(String(camp)):
		return StringName(ids[1] if String(camp) == ids[0] else ids[0])
	return camp


## 转入某阵营时使用该阵营的普通身份；只有一种身份的阵营使用其唯一身份。
func member_identity_for_camp(camp: StringName) -> StringName:
	for definition in camps:
		if definition.camp_id != camp:
			continue
		var ids: Array = definition.identity_ids
		for id in ids:
			if ids.size() == 1 or not is_lord_identity(id):
				return StringName(id)
	return &""


## 是否占据主公位的身份（走 lord_identity_id 字段，不比对身份名；A v1.6 5.5-M2）。
func is_lord_identity(identity_id: StringName) -> bool:
	if identity_id == &"" or lord_identity_id == &"":
		return false
	return identity_id == lord_identity_id


func is_public_identity(identity_id: StringName) -> bool:
	for definition in identities:
		if definition.identity_id == identity_id:
			return bool(definition.is_public)
	return false


## 身份显示名（A v1.6 2.2「显示名」）；未定义时给出可读的兜底文案。
func identity_label(identity_id: StringName) -> String:
	if identity_id == &"ambitious": return "野心家"
	for definition in identities:
		if StringName(definition["identity_id"]) == identity_id:
			return String(definition["label"])
	return "未知身份(%s)" % String(identity_id)


## 阵营显示名（A v1.6 2.2a「阵营名」）；未定义时给出可读的兜底文案。
func camp_label(camp_id: StringName) -> String:
	if String(camp_id).begins_with("camp_ambitious_"): return "野心家"
	for definition in camps:
		if StringName(definition["camp_id"]) == camp_id:
			return String(definition["label"])
	return "未知阵营(%s)" % String(camp_id)


## 全部阵营 ID，升序 StringName 数组（去重；比较按字符串码点，结果确定）。
func camp_ids() -> Array:
	var seen: Dictionary = {}
	var texts: Array = []
	for definition in camps:
		var camp_id := StringName(definition["camp_id"])
		var text := String(camp_id)
		if seen.has(text):
			continue
		seen[text] = true
		texts.append(text)
	texts.sort()
	return _string_names_of(texts)


## 全部身份 ID，升序 StringName 数组（去重；比较按字符串码点，结果确定）。
func identity_ids() -> Array:
	var seen: Dictionary = {}
	var texts: Array = []
	for definition in identities:
		var identity_id := StringName(definition["identity_id"])
		var text := String(identity_id)
		if seen.has(text):
			continue
		seen[text] = true
		texts.append(text)
	texts.sort()
	return _string_names_of(texts)


## 序列化：键一律转为 String / int 基本类型，便于 JSON 与快照记录。
func to_dict() -> Dictionary:
	var camp_map: Dictionary = {}
	var camp_keys: Array = _sorted_strings(identity_to_camp.keys())
	for key in camp_keys:
		camp_map[key] = String(identity_to_camp[StringName(key)])
	var counts: Dictionary = {}
	var count_keys: Array = _sorted_ints(identity_counts_by_players.keys())
	for count_key in count_keys:
		var mapping: Dictionary = identity_counts_by_players[count_key]
		var by_identity: Dictionary = {}
		for identity_key in _sorted_strings(mapping.keys()):
			by_identity[identity_key] = int(mapping[StringName(identity_key)])
		counts[str(count_key)] = by_identity
	return {
		"mode_id": String(mode_id),
		"display_name": display_name,
		"min_players": min_players,
		"max_players": max_players,
		"starting_hand_size": starting_hand_size,
		"lord_max_health_bonus": lord_max_health_bonus,
		"lord_identity_id": String(lord_identity_id),
		"fixed_lord_seat_id": fixed_lord_seat_id,
		"identities": identities.duplicate(true),
		"camps": camps.duplicate(true),
		"identity_counts_by_players": counts,
		"identity_to_camp": camp_map,
		"victory_strategy_id": String(victory_strategy_id),
	}


## 把字符串列表转成 StringName 数组。
static func _string_names_of(texts: Array) -> Array:
	var result: Array = []
	for text in texts:
		result.append(StringName(text))
	return result


## 任意键列表 -> 升序 String 列表。
static func _sorted_strings(values: Array) -> Array:
	var texts: Array = []
	for value in values:
		texts.append(String(value))
	texts.sort()
	return texts


## 任意键列表 -> 升序 int 列表。
static func _sorted_ints(values: Array) -> Array:
	var numbers: Array = []
	for value in values:
		numbers.append(int(value))
	numbers.sort()
	return numbers
