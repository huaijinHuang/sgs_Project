## 技能定义与实例（SkillDefinition / SkillInstance）—— F3 技能基础接口。
##
## 依据：A v1.8 4.3（武将数据模型）、4.4（技能七分类：触发技 / 主动技 / 视为技 / 锁定技 /
##       限定技 / 觉醒技 / 君主技；技能定义字段：技能 ID、显示名、类型、触发时机列表、
##       是否强制、使用次数上限、是否公开、技能描述、效果脚本）、
##       4.5（技能实现接口要求：时机注册、强制触发、玩家询问、结算插入、状态查询、
##       状态修改、势力检索、阵营检索、宝物区操作、区域查询、距离与范围查询、技能替换、
##       体力上限变更）、4.6（编码红线 R1～R5：禁止直接改状态字段、禁止读写输入、
##       禁止改写胜负、禁止挂载未声明时机、随机必须走统一随机源）；
##       B v1.2 第 3 章 EffectRegistry（按效果或技能定义 ID 绑定独立处理器；不靠武将名、
##       身份名写特殊分支）、第 4 章 SkillInstance 契约、第 7 章时机表与分发契约、
##       第 9 章（正式武将内容由需求方提供；测试技能桩只用于验证通用接口）。
##
## 边界：F3 只交付**通用接口与测试入口**，不创作任何正式武将或技能效果。
##       正式原创技能由需求方定义后接入；测试技能桩必须带显式测试标识，
##       不得混入正式武将池（GAP-008 / B 第 9 章）。
extends RefCounted

## 技能七分类（A v1.8 4.4；顺序即枚举顺序，供数据层记号映射）。
enum SkillType {
	TRIGGERED,  ## 触发技：在特定时机自动询问是否发动
	ACTIVE,     ## 主动技：出牌阶段主动发动
	VISION,     ## 视为技：将某张牌当作另一张牌使用或打出
	LOCKED,     ## 锁定技：条件满足时必须触发，无选择权
	LIMITED,    ## 限定技：整局仅 1 次
	AWAKENING,  ## 觉醒技：满足条件时强制发动并改变技能与体力
	LORD,       ## 君主技：仅当该武将处于主公位时可用
}

## 技能类型记号表（数据层使用）。
const SKILL_TYPE_TOKENS := {
	"triggered": SkillType.TRIGGERED,
	"active": SkillType.ACTIVE,
	"vision": SkillType.VISION,
	"locked": SkillType.LOCKED,
	"limited": SkillType.LIMITED,
	"awakening": SkillType.AWAKENING,
	"lord": SkillType.LORD,
}

## 使用次数上限（A 4.4「是否强制」与「使用次数上限」字段）。
enum UsageLimit {
	UNLIMITED,        ## 不限
	ONCE_PER_TURN,    ## 每回合 1 次
	ONCE_PER_PHASE,   ## 每阶段 1 次
	ONCE_PER_GAME,    ## 整局限 1 次
}

const USAGE_LIMIT_TOKENS := {
	"unlimited": UsageLimit.UNLIMITED,
	"once_per_turn": UsageLimit.ONCE_PER_TURN,
	"once_per_phase": UsageLimit.ONCE_PER_PHASE,
	"once_per_game": UsageLimit.ONCE_PER_GAME,
}

## 引擎已声明的技能时机（B v1.2 第 7 章时机注册表）。
## 未登记时机的技能必须在加载校验期拒绝，不允许开局后才静默忽略（B 第 7 章）。
const DECLARED_TIMINGS := [
	"PHASE_START", "PHASE_END", "ON_DRAW", "CARD_USING", "CARD_USE_FINISHED",
	"CARD_RESPONDING", "CARD_RESPONDED", "TARGET_CONFIRMED", "BEFORE_CAUSE_DAMAGE",
	"BEFORE_RECEIVE_DAMAGE", "AFTER_RECEIVE_DAMAGE", "BEFORE_JUDGMENT_EFFECTIVE",
	"AFTER_JUDGMENT_EFFECTIVE", "ON_DEATH", "AFTER_LEAVING_EQUIPMENT", "AFTER_SLASH_DODGED",
]

## 技能定义（数据层对象；只读）。
var definition_id: StringName = &""
## 显示名（文案键；文案外置在 data/text/）。
var text_key: StringName = &""
## 技能名（面向玩家的中文名；正式内容由需求方填写）。
var display_name: String = ""
## 技能分类（SkillType）。
var skill_type: int = SkillType.TRIGGERED
## 触发时机列表（仅触发技 / 锁定技 / 觉醒技必填）。
var timings: PackedStringArray = PackedStringArray()
## 是否强制发动（锁定技为真；A 4.4「跳过询问」）。
var mandatory: bool = false
## 使用次数上限（UsageLimit）。
var usage_limit: int = UsageLimit.UNLIMITED
## 技能对其他人是否可见（A 4.4「是否公开」）。
var is_public: bool = true
## 面向玩家的技能描述（作为唯一文案来源）。
var description: String = ""
## 效果脚本 ID（F3 只登记声明；正式效果由需求方内容提供）。
var effect_id: StringName = &""
## 是否需要主公位（君主技）。
var requires_lord: bool = false
## 是否为测试技能桩（GAP-008 / B 第 9 章：不得进入正式武将池）。
var is_test_only: bool = false
## 解析过程中的问题。
var parse_errors: PackedStringArray = PackedStringArray()


## 由数据字典填充（`tests/fixtures` 或未来的正式武将内容）。
func load_from_dict(data: Dictionary) -> void:
	parse_errors = PackedStringArray()
	timings = PackedStringArray()
	definition_id = StringName(str(data.get("skill_id", "")))
	text_key = StringName(str(data.get("text_key", "")))
	display_name = str(data.get("display_name", ""))
	description = str(data.get("description", ""))
	effect_id = StringName(str(data.get("effect_id", "")))
	is_test_only = bool(data.get("test_only", false))
	if definition_id == &"":
		parse_errors.append("skill_id 缺失")
	var type_token := str(data.get("skill_type", "triggered"))
	if not SKILL_TYPE_TOKENS.has(type_token):
		parse_errors.append("未知 skill_type：%s" % type_token)
	else:
		skill_type = int(SKILL_TYPE_TOKENS[type_token])
	var limit_token := str(data.get("usage_limit", "unlimited"))
	if not USAGE_LIMIT_TOKENS.has(limit_token):
		parse_errors.append("未知 usage_limit：%s" % limit_token)
	else:
		usage_limit = int(USAGE_LIMIT_TOKENS[limit_token])
	mandatory = bool(data.get("mandatory", skill_type == SkillType.LOCKED))
	requires_lord = bool(data.get("requires_lord", skill_type == SkillType.LORD))
	var timing_value: Variant = data.get("timings", [])
	if timing_value is Array:
		for token in timing_value:
			var timing := str(token)
			if not DECLARED_TIMINGS.has(timing):
				# B 第 7 章：未登记时机的技能在加载校验期拒绝，不得开局后静默忽略。
				parse_errors.append("未登记的技能时机：%s" % timing)
				continue
			timings.append(timing)
	if skill_type == SkillType.TRIGGERED or skill_type == SkillType.LOCKED \
			or skill_type == SkillType.AWAKENING:
		if timings.is_empty():
			parse_errors.append("触发技／锁定技／觉醒技必须声明至少一个触发时机")


## 类型记号。
func type_token() -> String:
	for token in SKILL_TYPE_TOKENS.keys():
		if int(SKILL_TYPE_TOKENS[token]) == skill_type:
			return String(token)
	return "unknown"


## 次数上限记号。
func usage_limit_token() -> String:
	for token in USAGE_LIMIT_TOKENS.keys():
		if int(USAGE_LIMIT_TOKENS[token]) == usage_limit:
			return String(token)
	return "unknown"


## 序列化。
func to_dict() -> Dictionary:
	return {
		"skill_id": String(definition_id),
		"text_key": String(text_key),
		"display_name": display_name,
		"skill_type": type_token(),
		"timings": Array(timings),
		"mandatory": mandatory,
		"usage_limit": usage_limit_token(),
		"is_public": is_public,
		"description": description,
		"effect_id": String(effect_id),
		"requires_lord": requires_lord,
		"is_test_only": is_test_only,
	}
