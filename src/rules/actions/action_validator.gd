## 合法动作生成与校验（ActionValidator）。
##
## 依据：A v1.6 2.6（使用牌的标准流程与合法性校验清单：次数限制、距离限制、目标数量、
##       目标状态；响应窗口内的牌不能凭空使用）、2.7（距离与攻击范围公式）、
##       2.9（阵亡角色不能成为目标；距离按存活角色重算）、
##       2.13 第 1、2、3、22 问（满体力不可对自己使用桃；闪只能被动打出；
##       杀每回合默认 1 张；杀不能指定自己）、3.1（目标规则必须数据化，供通用校验器使用）、
##       3.9 第 2 条（禁止在效果脚本里做合法性校验）；
##       B v1.0 第 3 章 ActionValidator（生成与校验使用、打出、发动技能等合法动作，
##       不依靠效果脚本偷偷放宽目标条件）。
##
## 目标规则来自卡牌定义里数据化的 target_rule（A 3.1），不得在效果代码里硬编码目标条件：
## 「使用牌」的目标生成（legal_targets）与提交校验（validate_use）都只经
## TargetRuleEvaluator 消费 target_rule，本文件不含任何按牌名分支的目标条件。
##
## 本批范围：只生成基本牌中「杀 / 闪 / 桃」的合法动作。其余牌（锦囊、装备：酒、无中生有、
## 诸葛连弩等）的效果属 F3 全量牌效，本批不产生对应动作，也绝不静默放宽其目标条件。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const RulesQueryScript = preload("res://src/rules/queries/rules_query.gd")
const TargetRuleEvaluatorScript = preload("res://src/rules/actions/target_rule_evaluator.gd")

## F2 已实现效果的牌（effect_id）。其余 effect_id 一律视为「未实现的效果」。
const IMPLEMENTED_EFFECTS := [&"effect_sha", &"effect_huosha", &"effect_leisha", &"effect_shan", &"effect_tao"]

## 杀类牌名（普通杀 / 火杀 / 雷杀；A v1.6 3.2）。
const SLASH_DEFINITIONS := [&"sha", &"huosha", &"leisha"]

## 濒死救援通道使用的卡牌标签（A 2.9：桃可救援他人与自救；酒的自救属 F3，见 3.2）。
const RESCUE_TAGS := ["rescue", "self_rescue"]

var _host: RefCounted
var _query: RefCounted
var _target_rule: RefCounted


func _init(host: RefCounted) -> void:
	_host = host
	_query = RulesQueryScript.new(host)
	_target_rule = TargetRuleEvaluatorScript.new(host, _query)


## 规则查询服务（距离、攻击范围、装备位）。
func query() -> RefCounted:
	return _query


## 数据化目标规则求值器（F3 扩充词表只需改它；S-04 的软性建议，不作为门禁）。
func target_rule_evaluator() -> RefCounted:
	return _target_rule


## 牌名是否为杀（普通 / 火 / 雷）。
static func is_slash_definition(definition_id: StringName) -> bool:
	return SLASH_DEFINITIONS.has(definition_id)


## 牌名是否为闪。
static func is_dodge_definition(definition_id: StringName) -> bool:
	return definition_id == &"shan"


## 牌名是否为桃。
static func is_heal_definition(definition_id: StringName) -> bool:
	return definition_id == &"tao"


## 该定义的效果是否已在本批实现。
static func is_effect_implemented(definition_id: StringName, definition: RefCounted) -> bool:
	if definition == null:
		return false
	return IMPLEMENTED_EFFECTS.has(definition.effect_id)


# ============================================================
# 出牌阶段的合法动作
# ============================================================

## 出牌阶段该席位可执行的全部合法动作（含「结束出牌阶段」）。
## 顺序确定：先按手牌顺序遍历，因此同种子同输入必然得到同一候选序列（A 7.3 DT-03）。
func play_phase_actions(seat_id: int) -> Array:
	var actions: Array = []
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return actions
	if int(_host.state.turn.turn_seat_id) != seat_id:
		return actions
	if int(_host.state.turn.phase) != F2Enums.Phase.PLAY:
		return actions
	for card_id in _host.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance == null:
			continue
		var definition: RefCounted = _host.catalog.definition(instance.definition_id)
		if definition == null:
			continue
		if not is_effect_implemented(instance.definition_id, definition):
			# 未实现的效果：不产生「使用」动作（B 第 6 章：不得用默认行为掩盖缺口）。
			continue
		var targets: Array = legal_targets(seat_id, card_id, F2Enums.ActionKind.USE_CARD)
		if targets.is_empty():
			continue
		actions.append(_host.make_use_card_action(card_id, targets))
	actions.append(_host.make_pass_action("结束出牌阶段"))
	return actions


## 该牌在该动作种类下的合法目标席位（升序）。
## 目标条件完全来自卡牌定义里数据化的 target_rule（A 3.1 / B 第 3 章）；
## 使用次数限制（A 2.6「次数限制」）与目标规则分开处理。
## 规则未在本批支持、效果未实现、次数已用尽或无可选目标时返回空数组。
func legal_targets(seat_id: int, card_id: int, action_kind: int) -> Array:
	if action_kind != F2Enums.ActionKind.USE_CARD:
		# 响应通道（打出）不选目标；候选牌由 response_card_candidates 决定（A 2.6）。
		return []
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return []
	var definition: RefCounted = _host.catalog.definition(instance.definition_id)
	if not is_effect_implemented(instance.definition_id, definition):
		return []
	if _use_limit_problem(seat_id, card_id, definition) != "":
		return []
	var parsed: Dictionary = _target_rule.parse(definition.target_rule)
	if not _target_rule.is_supported(parsed):
		# F3 目标规则：不生成动作，也不做近似判定（B 第 6 章：不得用默认行为掩盖缺口）。
		return []
	return _target_rule.legal_targets(parsed, seat_id)


## 使用次数限制（A 2.6「次数限制」）：杀每回合默认限 1 次；
## 连弩类武器、咆哮类技能不受限（属 F3 效果）。返回空串表示本次使用未被次数限制拦住。
## 注意：本检查只处理次数与持牌，不涉及任何目标条件（目标条件一律来自 target_rule）。
func _use_limit_problem(seat_id: int, card_id: int, definition: RefCounted) -> String:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return "席位不存在或已阵亡（A 2.9）：%d" % seat_id
	if not _host.zones.cards_in(player.hand_zone_id).has(card_id):
		return "牌 %d 不在席位 %d 的手牌区" % [card_id, seat_id]
	if definition != null and is_slash_definition(definition.definition_id):
		var limit := slash_limit_per_turn(seat_id)
		if _host.slash_used_this_turn() >= limit:
			return "本回合已使用 %d 次杀，超出上限 %d（A 2.6 次数限制）" % [
				_host.slash_used_this_turn(), limit,
			]
	return ""


## 杀的每回合使用次数上限。A 2.6：默认 1 次；连弩类武器与咆哮类技能不受限（F3 效果）。
func slash_limit_per_turn(seat_id: int) -> int:
	return 1


## 校验一次「使用牌」的完整合法性。返回空串表示合法；否则返回可定位的原因。
## 前置校验（席位/回合/阶段/持牌/效果已实现/次数限制）之外，目标合法性一律由
## target_rule 求值（数量、范围、状态），本函数不含任何按牌名分支的目标条件。
func validate_use(seat_id: int, card_id: int, targets: Array) -> String:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return "席位不存在：%d" % seat_id
	if not player.alive:
		return "已阵亡的角色不能使用牌（A 2.9）：席位 %d" % seat_id
	if int(_host.state.turn.turn_seat_id) != seat_id:
		return "不是当前回合角色，不能使用牌：席位 %d" % seat_id
	if int(_host.state.turn.phase) != F2Enums.Phase.PLAY:
		return "只有出牌阶段可以使用牌（A 2.5）：当前阶段 %s" % F2Enums.phase_label(
			int(_host.state.turn.phase)
		)
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return "实体牌不存在：%d" % card_id
	if not _host.zones.cards_in(player.hand_zone_id).has(card_id):
		return "牌 %d 不在席位 %d 的手牌区" % [card_id, seat_id]
	var definition: RefCounted = _host.catalog.definition(instance.definition_id)
	if definition == null:
		return "牌定义不存在：%s" % String(instance.definition_id)
	if not is_effect_implemented(instance.definition_id, definition):
		return "牌「%s」的效果未在本批实现（属 F3 全量牌效）：不得按默认行为结算" % String(
			instance.definition_id
		)
	var limit_problem := _use_limit_problem(seat_id, card_id, definition)
	if limit_problem != "":
		return limit_problem
	var parsed: Dictionary = _target_rule.parse(definition.target_rule)
	if not _target_rule.is_supported(parsed):
		return "牌「%s」的目标规则未在本批（F2）支持，属 F3：%s" % [
			String(instance.definition_id), str(parsed.get("reason", "")),
		]
	var target_problem: String = _target_rule.validate_targets(parsed, seat_id, targets)
	if target_problem != "":
		return "牌「%s」目标不合法：%s" % [String(instance.definition_id), target_problem]
	return ""


# ============================================================
# 响应窗口的合法选项
# ============================================================

## 需要打出某张牌时的合法候选牌（响应窗口内的牌不能凭空使用；A 2.6 响应窗口与优先权）。
## definition_id 为需要的牌名（闪 / 杀）。
func response_card_candidates(seat_id: int, definition_id: StringName) -> Array:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return []
	var result: Array = []
	for card_id in _host.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance == null:
			continue
		if definition_id == &"shan" and is_dodge_definition(instance.definition_id):
			result.append(card_id)
		elif definition_id == &"sha" and is_slash_definition(instance.definition_id):
			result.append(card_id)
	result.sort()
	return result


## 濒死救援的合法候选牌（A 2.9 第 2 条：任何角色均可对濒死角色使用桃；
## 濒死角色本人可使用桃或酒自救）。
## 候选 = 手牌中「效果已实现」且「带数据化救援标签」且「target_rule 允许该濒死目标」的牌：
## 救援他人要求标签 rescue；本人自救另接受 self_rescue。
## 酒的自救属 F3 机制（A 2.11 / 3.2）：effect_jiu 未实现，按本批纪律不产生候选。
func rescue_card_candidates(seat_id: int, dying_seat_id: int) -> Array:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return []
	var result: Array = []
	for card_id in _host.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance == null:
			continue
		var definition: RefCounted = _host.catalog.definition(instance.definition_id)
		if not is_effect_implemented(instance.definition_id, definition):
			continue
		if not _has_rescue_tag(definition, seat_id == dying_seat_id):
			continue
		var parsed: Dictionary = _target_rule.parse(definition.target_rule)
		if not _target_rule.is_supported(parsed):
			continue
		if _target_rule.target_problem(parsed, seat_id, dying_seat_id) != "":
			continue
		result.append(card_id)
	result.sort()
	return result


## 定义是否带救援标签（标签来自卡牌数据，A 3.1）。
## p_allow_self_rescue 为 true 时（询问对象就是濒死者本人）额外接受 self_rescue。
func _has_rescue_tag(definition: RefCounted, p_allow_self_rescue: bool) -> bool:
	if definition == null:
		return false
	for tag in definition.tags:
		var token := str(tag)
		if not RESCUE_TAGS.has(token):
			continue
		if token == "rescue" or p_allow_self_rescue:
			return true
	return false


## 校验一次「打出牌」的合法性。
func validate_play(seat_id: int, card_id: int, definition_id: StringName) -> String:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return "席位不存在：%d" % seat_id
	if not player.alive:
		return "已阵亡的角色不能打出牌（A 2.9）：席位 %d" % seat_id
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return "实体牌不存在：%d" % card_id
	if not _host.zones.cards_in(player.hand_zone_id).has(card_id):
		return "牌 %d 不在席位 %d 的手牌区" % [card_id, seat_id]
	if definition_id == &"shan" and not is_dodge_definition(instance.definition_id):
		return "需要打出闪，实际牌为「%s」" % String(instance.definition_id)
	if definition_id == &"sha" and not is_slash_definition(instance.definition_id):
		return "需要打出杀，实际牌为「%s」" % String(instance.definition_id)
	return ""
