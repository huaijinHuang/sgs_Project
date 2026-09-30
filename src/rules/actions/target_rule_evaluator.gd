## 数据化目标规则求值（TargetRuleEvaluator）。
##
## 依据：A v1.6 3.1（目标规则必须数据化，使合法性校验由通用校验器完成，效果脚本只写结算逻辑）、
##       2.6（使用牌合法性校验清单：次数限制、距离限制、目标数量、目标状态）、
##       2.7（距离与攻击范围公式）、2.9（阵亡角色不能成为目标）、
##       3.9 第 2 条（目标合法性必须数据化，禁止在效果脚本里做合法性校验）、
##       B v1.0 第 3 章 ActionValidator（目标规则来自卡牌定义里数据化的 target_rule，
##       不得在效果代码里硬编码目标条件）。
##
## 本类只消费 CardDefinition.target_rule，不按牌名或 effect_id 分支。
## 本批（F2「黄金路径」）支持的目标规则词表，恰好覆盖 F2 已实现牌（杀/闪/桃）：
##   kind    ∈ { none, one, one_other }
##   range   ∈ { none, attack_range }
##   requires ⊆ { alive, wounded }
## 其余词表（self、one_or_two、all、all_others；distance_1；
## has_cards、has_hand_cards、has_equipped_weapon、has_legal_slash_target、
## trick_effect_in_response_window）属 F3 目标规则：本类不做近似判定，
## 一律显式判为「未在本批支持」，由调用方拒绝生成动作与拒绝提交（B 第 6 章：
## 不得用默认行为掩盖缺口）。F3 只需扩充本文件的词表，不需要改动 ActionValidator。
extends RefCounted

## 本批支持的 kind 词表。
const SUPPORTED_KINDS := ["none", "one", "one_other"]
## 本批支持的 range 词表。
const SUPPORTED_RANGES := ["none", "attack_range"]
## 本批支持的 requires 词表。
const SUPPORTED_REQUIRES := ["alive", "wounded"]

var _host: RefCounted
var _query: RefCounted


func _init(host: RefCounted, query: RefCounted) -> void:
	_host = host
	_query = query


## 解析一条 target_rule。返回：
##   supported : bool            本批是否支持该规则（false 时调用方必须显式拒绝）
##   reason    : String          不支持时的可定位原因
##   kind      : StringName      目标种类
##   count_min : int / count_max : int   目标数量区间（含端点）
##   range     : StringName      目标范围要求
##   requires  : Array           目标状态要求（String）
func parse(rule: Dictionary) -> Dictionary:
	var result := {
		"supported": false,
		"reason": "",
		"kind": &"",
		"count_min": 0,
		"count_max": 0,
		"range": &"",
		"requires": [],
	}
	if rule.is_empty():
		result["reason"] = "target_rule 为空"
		return result
	for required_key in ["kind", "count_min", "count_max", "range", "requires"]:
		if not rule.has(required_key):
			result["reason"] = "target_rule 缺少字段 %s" % required_key
			return result
	var kind := str(rule.get("kind", ""))
	if not SUPPORTED_KINDS.has(kind):
		result["reason"] = "target_rule.kind=%s 未在本批（F2）支持，属 F3" % kind
		return result
	var range_token := str(rule.get("range", ""))
	if not SUPPORTED_RANGES.has(range_token):
		result["reason"] = "target_rule.range=%s 未在本批（F2）支持，属 F3" % range_token
		return result
	var requires_value: Variant = rule.get("requires", null)
	if typeof(requires_value) != TYPE_ARRAY:
		result["reason"] = "target_rule.requires 不是数组"
		return result
	var requires: Array = []
	for token in requires_value:
		var require_token := str(token)
		if not SUPPORTED_REQUIRES.has(require_token):
			result["reason"] = "target_rule.requires 含未在本批（F2）支持的标签：%s（属 F3）" % require_token
			return result
		requires.append(require_token)
	var count_min := int(rule.get("count_min", -1))
	var count_max := int(rule.get("count_max", -1))
	if count_min < 0 or count_max < count_min:
		result["reason"] = "target_rule 数量区间非法：%d..%d" % [count_min, count_max]
		return result
	if kind == "none" and (count_min != 0 or count_max != 0):
		result["reason"] = "target_rule.kind=none 时数量必须为 0/0：实际 %d/%d" % [count_min, count_max]
		return result
	if kind != "none" and count_min < 1:
		result["reason"] = "target_rule.kind=%s 时至少需要 1 个目标：实际 %d/%d" % [
			kind, count_min, count_max,
		]
		return result
	result["supported"] = true
	result["kind"] = StringName(kind)
	result["count_min"] = count_min
	result["count_max"] = count_max
	result["range"] = StringName(range_token)
	result["requires"] = requires
	return result


## 规则是否在本批支持。
func is_supported(parsed: Dictionary) -> bool:
	return bool(parsed.get("supported", false))


## 生成合法目标席位（升序；目标规则来自数据，不含任何牌名分支）。
## 规则不支持、kind=none、或可选目标数量不足 count_min 时返回空数组（不产生使用动作）。
func legal_targets(parsed: Dictionary, source_seat_id: int) -> Array:
	var result: Array = []
	if not is_supported(parsed):
		return result
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"none":
		return result
	for target_seat_id in _host.state.alive_seat_id_list():
		var seat_id := int(target_seat_id)
		if seat_id == source_seat_id and kind == &"one_other":
			continue
		if target_problem(parsed, source_seat_id, seat_id) != "":
			continue
		result.append(seat_id)
	result.sort()
	if result.size() < int(parsed.get("count_min", 0)):
		return []
	return result


## 校验整个目标集合（数量、重复、逐目标合法性）。返回空串表示合法。
func validate_targets(parsed: Dictionary, source_seat_id: int, targets: Array) -> String:
	if not is_supported(parsed):
		return str(parsed.get("reason", "target_rule 未在本批支持"))
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"none":
		return "该牌 target_rule.kind=none：没有可使用目标，本批不纳入主动使用通道（A 2.6）"
	var normalized: Array = []
	for value in targets:
		var seat_id := int(value)
		if normalized.has(seat_id):
			return "目标席位重复：%d" % seat_id
		normalized.append(seat_id)
	var count_min := int(parsed.get("count_min", 0))
	var count_max := int(parsed.get("count_max", 0))
	if normalized.size() < count_min or normalized.size() > count_max:
		return "目标数量不合法：%d（target_rule 允许 %d..%d）" % [
			normalized.size(), count_min, count_max,
		]
	for seat_id in normalized:
		var problem := target_problem(parsed, source_seat_id, int(seat_id))
		if problem != "":
			return problem
	return ""


## 单个目标席位是否满足该规则。返回空串表示满足；否则返回可定位原因。
## 供「使用牌」之外、同样以数据化目标规则为准的通道复用（如濒死救援的目标判定）。
func target_problem(parsed: Dictionary, source_seat_id: int, target_seat_id: int) -> String:
	if not is_supported(parsed):
		return str(parsed.get("reason", "target_rule 未在本批支持"))
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"none":
		return "该牌 target_rule.kind=none：没有可使用目标（响应/被动牌，A 2.6）"
	if kind == &"one_other" and target_seat_id == source_seat_id:
		return "该牌不能指定自己（target_rule.kind=one_other；A 2.13 第 22 问）"
	var target: RefCounted = _host.store.player(target_seat_id)
	if target == null:
		return "目标席位不存在：%d" % target_seat_id
	# A 2.6 / 2.9：已阵亡角色不是合法目标，任何目标规则都不得豁免这条基础约束。
	if not target.alive:
		return "已阵亡角色不是合法目标（A 2.6 / 2.9）：席位 %d" % target_seat_id
	var requires: Array = parsed.get("requires", [])
	for token in requires:
		match str(token):
			"alive":
				pass
			"wounded":
				if not target.is_wounded():
					return "目标必须是已受伤角色（target_rule.requires=wounded；A 3.2）：席位 %d 体力 %d/%d" % [
						target_seat_id, target.health, target.max_health,
					]
			_:
				return "target_rule.requires 含未在本批（F2）支持的标签：%s（属 F3）" % str(token)
	var range_token := StringName(str(parsed.get("range", "")))
	if range_token == &"attack_range":
		var distance: int = _query.distance_between(source_seat_id, target_seat_id)
		var attack_range: int = _query.attack_range_of_seat(source_seat_id)
		if distance < 0:
			return "距离不可用（任一座位不存在或已阵亡）：%d → %d（A 2.9）" % [
				source_seat_id, target_seat_id,
			]
		if distance > attack_range:
			return "目标 %d 距离 %d 超出攻击范围 %d（A 2.7）" % [
				target_seat_id, distance, attack_range,
			]
	return ""
