## 数据化目标规则求值（TargetRuleEvaluator）。
##
## 依据：A v1.8 3.1（目标规则必须数据化，使合法性校验由通用校验器完成，效果脚本只写结算逻辑）、
##       2.6（使用牌合法性校验清单：次数限制、距离限制、目标数量、目标状态）、
##       2.7（距离与攻击范围公式）、2.9（阵亡角色不能成为目标）、
##       3.9 第 2 条（目标合法性必须数据化，禁止在效果脚本里做合法性校验）、
##       B v1.2 第 3 章 ActionValidator（目标规则来自卡牌定义里数据化的 target_rule，
##       不得在效果代码里硬编码目标条件）、14.1（F3 效果对象目标规则 kind=one_effect：
##       无懈的目标必须是当前活动锦囊效果，角色目标列表必须为空；候选生成与提交校验
##       共同消费 target_rule，确认作用域所属帧存在、正处于该锦囊无懈窗口、请求令牌有效、
##       响应者存活及所用牌合法）。
##
## 本类只消费 CardDefinition.target_rule，不按牌名或 effect_id 分支。
## F3 支持的目标规则词表：
##   kind    ∈ { none, self, one, one_other, one_or_two, all, all_others, one_effect }
##   range   ∈ { none, distance_1, attack_range }
##   requires ⊆ { alive, wounded, has_cards, has_hand_cards, has_equipped_weapon,
##                has_legal_slash_target, trick_effect_in_response_window }
## F2 未支持的词表在 F3 全部落地；真正的非法词表仍显式判为「未支持」，由调用方拒绝生成动作
## 与拒绝提交（B 第 6 章：不得用默认行为掩盖缺口）。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")

## 本批支持的 kind 词表（B 14.1 增加 one_effect）。
const SUPPORTED_KINDS := [
	"none", "self", "one", "one_other", "one_or_two", "all", "all_others", "one_effect",
]
## 本批支持的 range 词表。
const SUPPORTED_RANGES := ["none", "distance_1", "attack_range"]
## 本批支持的 requires 词表（A 已明示的目标附加条件）。
const SUPPORTED_REQUIRES := [
	"alive", "wounded", "has_cards", "has_hand_cards", "has_equipped_weapon",
	"has_legal_slash_target", "trick_effect_in_response_window",
]

## 效果对象目标规则：目标不是角色席位，而是「当前活动锦囊效果作用域」（B 14.1）。
const KIND_ONE_EFFECT := &"one_effect"

# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var _host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null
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
		result["reason"] = "target_rule.kind=%s 未支持" % kind
		return result
	var range_token := str(rule.get("range", ""))
	if not SUPPORTED_RANGES.has(range_token):
		result["reason"] = "target_rule.range=%s 未支持" % range_token
		return result
	var requires_value: Variant = rule.get("requires", null)
	if typeof(requires_value) != TYPE_ARRAY:
		result["reason"] = "target_rule.requires 不是数组"
		return result
	var requires: Array = []
	for token in requires_value:
		var require_token := str(token)
		if not SUPPORTED_REQUIRES.has(require_token):
			result["reason"] = "target_rule.requires 含未支持的标签：%s" % require_token
			return result
		requires.append(require_token)
	var count_min := int(rule.get("count_min", -1))
	var count_max := int(rule.get("count_max", -1))
	if kind == "none":
		# 被动牌（闪）：没有可使用目标，数量必须为 0/0，不受「至少 1 个目标」约束。
		if count_min != 0 or count_max != 0:
			result["reason"] = "target_rule.kind=none 时数量必须为 0/0：实际 %d/%d" % [count_min, count_max]
			return result
	elif kind == "all" or kind == "all_others":
		# 全体类目标的真正数量由运行时存活角色决定。数据上允许两种等价表达：
		#   -1/-1（不限；A 3.3 南蛮入侵 / 万箭齐发 / 桃园结义 / 五谷丰登的实际数据）
		#   1/1（至少一名其他角色；content_validator 同口径）
		var counts_ok: bool = (count_min == -1 and count_max == -1) \
			or (count_min == 1 and count_max == 1)
		if not counts_ok:
			result["reason"] = "target_rule.kind=%s 时数量必须为 -1/-1 或 1/1：实际 %d/%d" % [
				kind, count_min, count_max,
			]
			return result
	elif count_min < 1 or count_max < count_min:
		result["reason"] = "target_rule 数量区间非法：%d..%d" % [count_min, count_max]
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


## 该规则是否为效果对象目标（无懈可击；B 14.1）。效果对象的目标数量按单个有效作用域计算。
static func is_effect_object(parsed: Dictionary) -> bool:
	return StringName(str(parsed.get("kind", ""))) == KIND_ONE_EFFECT


## 生成合法目标席位（升序；目标规则来自数据，不含任何牌名分支）。
## 规则不支持、kind=none、kind=one_effect（目标不是席位）或可选目标数量不足 count_min 时
## 返回空数组（不产生「使用牌」动作；效果对象目标由无懈询问通道按当前作用域直接给出）。
func legal_targets(parsed: Dictionary, source_seat_id: int) -> Array:
	var result: Array = []
	if not is_supported(parsed):
		return result
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"none" or kind == KIND_ONE_EFFECT:
		return result
	# kind=self：唯一合法目标就是使用者本人（P-010 桃；A 3.1 / 3.3：无中生有、装备、宝物、闪电、酒）。
	if kind == &"self":
		if target_problem(parsed, source_seat_id, source_seat_id) == "":
			result.append(source_seat_id)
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


## 该牌的「牌效目标序列」（A 2.6 第 5 步：按目标顺序依次结算）。
## 与 legal_targets 的区别：本函数允许 kind=none（无目标牌效）与 kind=one_effect，
## 返回的是**牌效实际作用的目标**，不是玩家可选的候选：
##   - none        → []（无目标牌效，如闪）
##   - self        → [使用者本人]
##   - all         → 全部存活角色
##   - all_others  → 从使用者下家起，逆时针的全部其他存活角色
##   - one / one_other / one_or_two → 由调用方传入的已声明目标（声明阶段已校验）
## 调用方必须先经 validate_targets 校验声明目标，本函数不再重复放宽条件。
func resolve_targets(parsed: Dictionary, source_seat_id: int, declared_targets: Array) -> Array:
	if not is_supported(parsed):
		return []
	var kind := StringName(str(parsed.get("kind", "")))
	match kind:
		&"none", KIND_ONE_EFFECT:
			return []
		&"self":
			return [source_seat_id]
		&"all":
			return _host.state.alive_seat_id_list()
		&"all_others":
			var others: Array = []
			# 南蛮／万箭逐目标结算沿实际回合方向，从使用者下家开始。
			# 声明目标是集合；内部 ID 升序及提交排列都不能决定响应顺序。
			for seat_id in _host.alive_ring_counter_clockwise(source_seat_id):
				if int(seat_id) != source_seat_id:
					others.append(int(seat_id))
			return others
		_:
			var normalized: Array = []
			for value in declared_targets:
				if not normalized.has(int(value)):
					normalized.append(int(value))
			return normalized


## 校验整个目标集合（数量、重复、逐目标合法性）。返回空串表示合法。
func validate_targets(parsed: Dictionary, source_seat_id: int, targets: Array) -> String:
	if not is_supported(parsed):
		return str(parsed.get("reason", "target_rule 未支持"))
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"none":
		return "该牌 target_rule.kind=none：没有可使用目标，本批不纳入主动使用通道（A 2.6）"
	if kind == KIND_ONE_EFFECT:
		# 效果对象目标不使用角色目标列表：角色目标必须为空，作用域引用走 effect_scope_id
		# （B 14.1：作用域引用为 effect_scope_id，角色目标列表必须为空）。
		return "该牌 target_rule.kind=one_effect：目标为当前活动锦囊效果作用域，角色目标列表必须为空（B 14.1）"
	var normalized: Array = []
	for value in targets:
		var seat_id := int(value)
		if normalized.has(seat_id):
			return "目标席位重复：%d" % seat_id
		normalized.append(seat_id)
	var count_min := int(parsed.get("count_min", 0))
	var count_max := int(parsed.get("count_max", 0))
	# count_min = count_max = -1 表示「目标数量由规则决定」（A 3.3 全体类：南蛮入侵 /
	# 万箭齐发 / 桃园结义 / 五谷丰登）：实际数量由运行时存活角色集合决定，
	# 调用方给出的集合必须与 resolve_targets 推得的集合一致，不做区间比较。
	if count_min == -1 and count_max == -1:
		var expected: Array = resolve_targets(parsed, source_seat_id, targets)
		# 这里只比较目标集合，不要求声明排列等于牌效结算顺序。
		expected.sort()
		var normalized_sorted: Array = []
		normalized_sorted.assign(normalized)
		normalized_sorted.sort()
		if str(normalized_sorted) != str(expected):
			return "全体类目标集合与规则推得的目标不一致：声明 %s，规则推得 %s" % [
				str(normalized_sorted), str(expected),
			]
		return ""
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
## 供「使用牌」之外、同样以数据化目标规则为准的通道复用（濒死救援、借刀辅助目标等）。
func target_problem(parsed: Dictionary, source_seat_id: int, target_seat_id: int) -> String:
	if not is_supported(parsed):
		return str(parsed.get("reason", "target_rule 未支持"))
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"none":
		return "该牌 target_rule.kind=none：没有可使用目标（响应/被动牌，A 2.6）"
	if kind == KIND_ONE_EFFECT:
		return "该牌 target_rule.kind=one_effect：目标为效果作用域而非角色席位（B 14.1）"
	# kind=self：只能指定使用者本人（A 3.1；A 3.3 无中生有 / 3.4 闪电 / 3.2 酒）。
	if kind == &"self" and target_seat_id != source_seat_id:
		return "该牌 target_rule.kind=self：只能指定使用者本人（A 3.1）：收到席位 %d" % target_seat_id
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
		var problem := _require_problem(str(token), source_seat_id, target_seat_id)
		if problem != "":
			return problem
	if _host.fairy.has_skill(_host, source_seat_id, "duzun"): return ""
	var range_token := StringName(str(parsed.get("range", "")))
	if range_token == &"attack_range":
		if _host.longgong.has_skill(_host, source_seat_id, "longya"): return ""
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
	elif range_token == &"distance_1":
		var distance_1: int = _query.distance_between(source_seat_id, target_seat_id)
		if distance_1 < 0:
			return "距离不可用（任一座位不存在或已阵亡）：%d → %d（A 2.9）" % [
				source_seat_id, target_seat_id,
			]
		if distance_1 > 1:
			return "目标 %d 距离 %d 超过 1（target_rule.range=distance_1；A 3.3 顺手牵羊 / 3.4 兵粮寸断）" % [
				target_seat_id, distance_1,
			]
	return ""


## 单条 requires 的判定。返回空串表示满足。
func _require_problem(token: String, source_seat_id: int, target_seat_id: int) -> String:
	var target: RefCounted = _host.store.player(target_seat_id)
	match token:
		"alive":
			return ""
		"wounded":
			if not target.is_wounded():
				return "目标必须是已受伤角色（target_rule.requires=wounded；A 3.2）：席位 %d 体力 %d/%d" % [
					target_seat_id, target.health, target.max_health,
				]
		"has_cards":
			# A 2.13 第 23 问：四个角色区域皆空才不是合法目标（宝物区计入「该角色的牌」）。
			if _character_card_count(target_seat_id) <= 0:
				return "目标必须有牌（target_rule.requires=has_cards；A 2.13 第 23 问）：席位 %d 四个角色区域皆空" % target_seat_id
		"has_hand_cards":
			if _host.hand_count(target_seat_id) <= 0:
				return "目标必须有手牌（target_rule.requires=has_hand_cards；A 3.3 火攻）：席位 %d" % target_seat_id
		"has_equipped_weapon":
			if _query.weapon_card_id(target_seat_id) < 0:
				return "目标必须装备武器（target_rule.requires=has_equipped_weapon；A 3.3 借刀杀人）：席位 %d" % target_seat_id
		"has_legal_slash_target":
			if not has_legal_slash_target(target_seat_id):
				return "目标攻击范围内没有合法杀目标（target_rule.requires=has_legal_slash_target；A 3.3 借刀杀人）：席位 %d" % target_seat_id
		"trick_effect_in_response_window":
			# 无懈可击专用：由无懈通道按当前活动作用域独立校验（B 14.1），此处不做席位判定。
			return ""
		_:
			return "target_rule.requires 含未支持的标签：%s" % token
	return ""


## 某席位攻击范围内是否存在合法杀目标（A 3.3 借刀杀人：目标的攻击范围内须存在合法角色）。
## 该查询消费杀的目标规则与距离服务（B 14.5），不自行放宽范围。
func has_legal_slash_target(seat_id: int) -> bool:
	var slash_def: RefCounted = _host.catalog.definition(&"sha")
	if slash_def == null:
		return false
	var parsed: Dictionary = parse(slash_def.target_rule)
	if not is_supported(parsed):
		return false
	return not legal_targets(parsed, seat_id).is_empty()


## 借刀杀人的辅助目标候选（被借刀者作为杀来源的合法杀目标集合；B 14.5）。
func forced_slash_target_candidates(forced_seat_id: int) -> Array:
	return legal_targets(parse(_host.catalog.definition(&"sha").target_rule), forced_seat_id)


## 某席位四个角色区域的牌数合计。
func _character_card_count(seat_id: int) -> int:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return 0
	var total := 0
	for zone_id in player.character_zone_ids():
		var cards: Array = _host.zones.cards_in(zone_id)
		if zone_id == player.treasure_zone_id:
			cards = cards.filter(func(id: int): return not _host.wushuai.is_fixed_treasure(id))
		total += cards.size()
	return total
