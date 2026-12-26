## 合法动作生成与校验（ActionValidator）。
##
## 依据：A v1.8 2.6（使用牌的标准流程与合法性校验清单：次数限制、距离限制、目标数量、
##       目标状态；响应窗口内的牌不能凭空使用）、2.7（距离与攻击范围公式）、
##       2.9（阵亡角色不能成为目标；距离按存活角色重算）、2.5（出牌阶段可使用基本牌、
##       锦囊牌、装备牌、手牌区宝物牌）、2.11（重铸：弃置此牌并摸一张牌，不产生任何效果结算）、
##       3.2（杀每回合默认 1 张；酒的出牌增伤每回合限 1 次，濒死自救不限次数且不占用增伤额度）、
##       3.3（铁索连环亦可重铸）、3.5.1（诸葛连弩锁定技：出牌阶段使用杀无次数限制）、
##       3.6.5 TR-17（任意角色在出牌阶段都可使用手牌区宝物牌）、3.9 第 2 条
##       （禁止在效果脚本里做合法性校验）、2.13 第 1、2、3、22 问；
##       B v1.2 第 3 章 ActionValidator（生成与校验使用、打出、重铸、发动技能等合法动作，
##       不依靠效果脚本偷偷放宽目标条件）、第 9 章（效果处理器只执行合法动作的效果）、
##       14.1（无懈候选与提交共用数据化校验）、14.2（酒的两模式与额度）。
##
## 目标规则来自卡牌定义里数据化的 target_rule（A 3.1），不得在效果代码里硬编码目标条件：
## 「使用牌」的目标生成（legal_targets）与提交校验（validate_use）都只经
## TargetRuleEvaluator 消费 target_rule，本文件不含任何按牌名分支的目标条件。
## 效果是否已实现由 EffectRegistry 的登记情况决定（B 第 3 章），不使用硬编码白名单。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const RulesQueryScript = preload("res://src/rules/queries/rules_query.gd")
const TargetRuleEvaluatorScript = preload("res://src/rules/actions/target_rule_evaluator.gd")

## 杀类牌名（普通杀 / 火杀 / 雷杀；A v1.8 3.2）。
const SLASH_DEFINITIONS := [&"sha", &"huosha", &"leisha"]
## 酒（A v1.8 3.2）：增伤模式每回合限 1 次；自救模式不限次数。
const WINE_DEFINITION := &"jiu"
## 可以重铸的牌（A 2.11 / 3.3：铁索连环亦可重铸；重铸=弃置此牌并摸一张牌）。
const RECAST_DEFINITIONS := [&"tiesuolianhuan"]
## 濒死救援通道使用的卡牌标签（A 2.9：桃可救援他人与自救；酒仅可自救）。
const RESCUE_TAGS := ["rescue", "self_rescue"]

# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var _host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null
var _query: RefCounted
var _target_rule: RefCounted


func _init(host: RefCounted) -> void:
	_host = host
	_query = RulesQueryScript.new(host)
	_target_rule = TargetRuleEvaluatorScript.new(host, _query)


## 规则查询服务（距离、攻击范围、装备位）。
func query() -> RefCounted:
	return _query


## 数据化目标规则求值器（F3 已扩全词表；效果代码不得绕过它）。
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


## 牌名是否为酒。
static func is_wine_definition(definition_id: StringName) -> bool:
	return definition_id == WINE_DEFINITION


## 牌名是否可重铸。
static func is_recastable(definition_id: StringName) -> bool:
	return RECAST_DEFINITIONS.has(definition_id)


## 该定义的效果是否已实现（按 EffectRegistry 的登记情况判定；B 第 3 章）。
func is_effect_implemented(definition_id: StringName, definition: RefCounted) -> bool:
	if definition == null:
		return false
	return _host.effect_registry().is_registered(definition.effect_id)


# ============================================================
# 出牌阶段的合法动作
# ============================================================

## 出牌阶段该席位可执行的全部合法动作（含「结束出牌阶段」与可重铸牌的「重铸」动作）。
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
			# 未登记的效果：不产生「使用」动作（B 第 6 章：不得用默认行为掩盖缺口）。
			continue
		var target_sets: Array = declarable_target_sets_for_card(seat_id, int(card_id))
		# 装备牌与其它牌的目标由 target_rule 给出（self → 本人）；
		# 没有可声明的目标时不产生使用动作（不得用默认行为掩盖缺口）。
		if not target_sets.is_empty():
			if definition.effect_id == &"effect_jiedaosharen":
				# 借刀杀人（A 3.3 / B 14.5）：动作的角色目标列表只含被借刀者，
				# 辅助参数为 forced_slash_target_seat_id，由借刀使用者在声明时指定；
				# 因此每个（被借刀者，合法杀目标）组合各产生一个动作候选。
				for targets in target_sets:
					var borrowed_seat_id := int(targets[0])
					for forced_target in forced_slash_targets(borrowed_seat_id):
						actions.append(_host.make_use_card_action(
							int(card_id), [borrowed_seat_id], int(forced_target)
						))
			else:
				for targets in target_sets:
					actions.append(_host.make_use_card_action(int(card_id), targets))
		elif definition.is_treasure():
			# A 3.6.5 TR-17 / FAQ 37：任意角色在自己的出牌阶段都可使用手牌区的宝物牌，
			# 将其经处理区置入自己的宝物区；不要求其拥有引入宝物的技能。
			# 宝物的置入目的地固定为使用者本人的宝物区（default_destination=treasure）。
			actions.append(_host.make_use_card_action(int(card_id), [seat_id]))
		if is_recastable(instance.definition_id) and validate_recast(seat_id, int(card_id)) == "":
			# 重铸：弃置此牌并摸一张牌，不产生任何效果结算（A 2.11 / 3.3）。
			actions.append(_host.make_recast_action(int(card_id)))
	# 视为技（A 4.4）：丈八蛇矛——两张手牌当一张杀使用（A 3.5.1）。
	actions.append_array(_vision_slash_actions(seat_id))
	actions.append(_host.make_pass_action("结束出牌阶段"))
	return actions


## 完整可声明目标集合：固定目标牌保留一个动作；可选目标牌枚举合法组合。
## 候选集合与提交校验共用数据化规则，玩家明确选择某个动作后才声明这些目标。
func declarable_target_sets_for_card(seat_id: int, card_id: int) -> Array:
	var declared: Array = declared_targets_for_card(seat_id, card_id)
	if declared.is_empty(): return []
	var definition: RefCounted = _host.catalog.definition(_host.store.card(card_id).definition_id)
	var parsed: Dictionary = _target_rule.parse(definition.target_rule)
	if str(parsed.get("kind", "")) in ["self", "all", "all_others"]:
		return [declared]
	var candidates: Array = legal_targets(seat_id, card_id, F2Enums.ActionKind.USE_CARD)
	var result: Array = []
	var minimum := maxi(1, int(parsed.get("count_min", 1)))
	var maximum := mini(candidates.size(), max_targets_for_card(seat_id, card_id))
	for count in range(minimum, maximum + 1):
		_append_target_combinations(candidates, count, 0, [], result)
	var valid: Array = []
	for targets in result:
		if validate_use(seat_id, card_id, targets) == "": valid.append(targets)
	return valid


func _append_target_combinations(candidates: Array, count: int, start: int, chosen: Array, result: Array) -> void:
	if chosen.size() == count:
		result.append(chosen.duplicate())
		return
	for index in range(start, candidates.size() - (count - chosen.size()) + 1):
		chosen.append(int(candidates[index]))
		_append_target_combinations(candidates, count, index + 1, chosen, result)
		chosen.pop_back()


## 视为技「两张手牌当杀」的合法动作（A 3.5.1；目标来自杀的 target_rule）。
func _vision_slash_actions(seat_id: int) -> Array:
	var actions: Array = []
	if _query.weapon_definition_id(seat_id) != &"zhangbashemao":
		return actions
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return actions
	if vision_materials(seat_id).size() < 2:
		return actions
	var slash_definition: RefCounted = _host.catalog.definition(&"sha")
	if slash_definition == null:
		return actions
	var legal: Array = _target_rule.legal_targets(
		_target_rule.parse(slash_definition.target_rule), seat_id
	)
	if legal.is_empty():
		return actions
	if slash_limit_per_turn(seat_id) <= _host.slash_used_this_turn():
		return actions
	# 每个合法目标一个动作（视为技没有实体牌，card_id = -1）。
	for value in legal:
		actions.append(_host.make_vision_slash_action(int(value)))
	return actions


## 默认声明模板（固定目标完整，可选目标只取一个）；不代表完整动作列表。
## 完整候选由 declarable_target_sets_for_card 枚举；返回空数组表示不可使用。
func declared_targets_for_card(seat_id: int, card_id: int) -> Array:
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return []
	var definition: RefCounted = _host.catalog.definition(instance.definition_id)
	if definition == null:
		return []
	if not is_effect_implemented(instance.definition_id, definition):
		return []
	if _use_limit_problem(seat_id, card_id, definition) != "":
		return []
	# 立即切换到固定效果（任意类型）。
	if definition.effect_id == &"effect_jiu":
		return [seat_id]
	if definition.effect_id == &"effect_wuzhongshengyou":
		return [seat_id]
	var parsed: Dictionary = _target_rule.parse(definition.target_rule)
	if not _target_rule.is_supported(parsed):
		return []
	var candidates: Array = legal_targets(seat_id, card_id, F2Enums.ActionKind.USE_CARD)
	if candidates.is_empty():
		return []
	# F4-A（A v1.9 3.5.1 / B v1.3.2 15.2 GAP-F3-008）：取消内核自动补齐。
	# 默认模板不补齐 1+2 个目标；完整动作列表提供可明确选择的 1～3 人组合，
	# 实际目标集合仍由使用者选择并提交，不自动追加。
	var declared: Array = declared_targets(parsed, seat_id, candidates)
	# 声明的目标必须全部落在合法候选池内（不得由动作生成放宽目标条件）。
	for value in declared:
		if not candidates.has(int(value)):
			return []
	return declared


## 该牌动作可声明的最大目标数（出牌询问的 max_targets；A 2.6 / 3.3 铁索连环一至两名；
## 方天画戟 A 3.5.1 在「最后一张手牌」时最多三个）。
func max_targets_for_card(seat_id: int, card_id: int) -> int:
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return 1
	var definition: RefCounted = _host.catalog.definition(instance.definition_id)
	if definition == null:
		return 1
	var player: RefCounted = _host.store.player(seat_id)
	if player != null and fangtian_bonus_available(
			seat_id, instance.definition_id, _host.zones.cards_in(player.hand_zone_id).size()):
		return 3
	var parsed: Dictionary = _target_rule.parse(definition.target_rule)
	var maximum: int = max_declarable_targets(parsed)
	if maximum < 1:
		maximum = 1
	return maximum


## 该牌在该动作种类下的合法目标席位（升序）。
## 目标条件完全来自卡牌定义里数据化的 target_rule（A 3.1 / B 第 3 章）；
## 使用次数限制（A 2.6「次数限制」）与目标规则分开处理。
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
		return []
	# 延时锦囊：同一角色的判定区不能有 2 张同名延时锦囊（A 2.6 判定区限制 / FAQ 7）。
	if definition.is_delayed_trick():
		return _legal_delayed_targets(parsed, seat_id, instance.definition_id)
	return _target_rule.legal_targets(parsed, seat_id)


## 该牌动作应声明的目标集合（A 2.6 第 2 步「指定目标」）。
## 「合法目标候选池」（legal_targets）与「本次动作声明的目标」不是同一件事：
##   - kind=self        → [使用者本人]
##   - kind=all         → 全部存活角色（含使用者；A 3.3 桃园结义 / 五谷丰登）
##   - kind=all_others  → 除使用者外的全部存活角色（A 3.3 南蛮入侵 / 万箭齐发）
##   - one / one_other / one_effect → 恰 1 个
##   - one_or_two       → 默认 1 个（玩家可在 max_targets 范围内追加；A 3.3 铁索连环）
## 目标合法性一律来自数据化 target_rule；本函数只决定「动作声明几个目标」。
func declared_targets(parsed: Dictionary, seat_id: int, candidates: Array) -> Array:
	if not _target_rule.is_supported(parsed):
		return []
	var kind := StringName(str(parsed.get("kind", "")))
	match kind:
		&"none":
			return []
		&"self":
			return [seat_id]
		&"all":
			return _host.state.alive_seat_id_list()
		&"all_others":
			var others: Array = []
			for value in _host.state.alive_seat_id_list():
				if int(value) != seat_id:
					others.append(int(value))
			return others
		&"one_effect":
			return []
		_:
			if candidates.is_empty():
				return []
			return [int(candidates[0])]


## 某目标规则可声明的最大目标数（供出牌询问的 max_targets；-1 表示不限）。
func max_declarable_targets(parsed: Dictionary) -> int:
	if not _target_rule.is_supported(parsed):
		return 0
	var kind := StringName(str(parsed.get("kind", "")))
	if kind == &"all" or kind == &"all_others":
		return _host.state.alive_seat_id_list().size()
	if kind == &"none" or kind == &"one_effect":
		return 0
	return int(parsed.get("count_max", 1))


## 延时锦囊的合法目标：先按目标规则生成，再排除判定区已有同名延时锦囊的角色。
## 闪电的 target_rule.kind=self（置于自己的判定区），同样受同名限制。
func _legal_delayed_targets(parsed: Dictionary, seat_id: int, definition_id: StringName) -> Array:
	var candidates: Array = _target_rule.legal_targets(parsed, seat_id)
	var result: Array = []
	for value in candidates:
		var target_seat_id := int(value)
		if _host.zones.judgment_has_same_definition(target_seat_id, definition_id):
			continue
		if _host.boqing != null and _host.boqing.is_immune_indulgence(_host, target_seat_id, definition_id):
			continue
		result.append(target_seat_id)
	result.sort()
	return result


## 使用次数限制（A 2.6「次数限制」/ 3.2 / 3.5.1）。返回空串表示本次使用未被次数限制拦住。
## 注意：本检查只处理次数与持牌，不涉及任何目标条件（目标条件一律来自 target_rule）。
func _use_limit_problem(seat_id: int, card_id: int, definition: RefCounted) -> String:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return "席位不存在或已阵亡（A 2.9）：%d" % seat_id
	if not _host.zones.cards_in(player.hand_zone_id).has(card_id):
		return "牌 %d 不在席位 %d 的手牌区" % [card_id, seat_id]
	if definition == null:
		return ""
	if is_slash_definition(definition.definition_id):
		var limit := slash_limit_per_turn(seat_id)
		if _host.slash_used_this_turn() >= limit and not _host.wushuai.free_slash(_host, seat_id, card_id):
			return "本回合已使用 %d 次杀，超出上限 %d（A 2.6 次数限制）" % [
				_host.slash_used_this_turn(), limit,
			]
	if definition.definition_id == WINE_DEFINITION:
		# A v1.8 3.2 / B 14.2：出牌阶段的酒为增伤模式，每回合每角色最多 1 次。
		# 注意：只对增伤检查次数；自救走濒死救援通道，完全不检查、不消耗、不重置该额度。
		if _host.jiu_boost_used(seat_id) and not _host.fairy.has_skill(_host, seat_id, "yaowei"):
			return "本回合已使用过增伤酒（A v1.8 3.2 / B 14.2：增伤每回合限 1 次）：席位 %d" % seat_id
	return ""


## 杀的每回合使用次数上限（A 2.6：默认 1 次，斗地主地主的跋扈额外增加 1 次）。
func slash_limit_per_turn(seat_id: int) -> int:
	if _host.fairy.has_skill(_host, seat_id, "boqing_quanjian"): return 5
	var weapon_id: int = _query.weapon_card_id(seat_id)
	if weapon_id >= 0:
		var instance: RefCounted = _host.store.card(weapon_id)
		if instance != null and instance.definition_id == &"zhugeliannu":
			# 诸葛连弩：锁定技，你于出牌阶段内使用杀无次数限制（A 3.5.1）。
			return 1 << 30
	return 1 + int(_host.landlord.bahu_slash_bonus(_host, seat_id))


## 方天画戟条件（A 3.5.1）：使用杀 + 装备方天画戟 + 该杀是使用者的最后一张手牌。
## 「杀」按 A 3.1 的杀类别判定（普通杀／火杀／雷杀一体适用），不按单一牌名 `sha` 判定。
## 满足时允许至多额外指定 2 个目标（仍须是该杀的合法目标；A 2.7）。
## 调用时机为「该杀仍在使用者手牌区」的声明阶段（hand_count 计入该杀本身），
## 因此「最后一张手牌」恰为 hand_count == 1。
func fangtian_bonus_available(seat_id: int, definition_id: StringName, hand_count: int) -> bool:
	if not is_slash_definition(definition_id):
		return false
	if _query.weapon_definition_id(seat_id) != &"fangtianhuaji":
		return false
	# 该杀是最后一张手牌：手牌区（含该杀）数量恰为 1。
	return hand_count == 1


## F4-A（B v1.3.2 15.2 GAP-F3-008）：本次提交是否按方天画戟把目标上限由 1 扩为 3。
## 判定事实必须与声明阶段一致：该实体杀**仍在使用者手牌区**，且手牌区恰为这一张
## （移牌后 hand_count==0 的判断会误判任何一张杀，禁止使用）。
func fangtian_target_limit_applies(seat_id: int, card_id: int) -> bool:
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return false
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return false
	var hand: Array = _host.zones.cards_in(player.hand_zone_id)
	if hand.size() != 1 or int(hand[0]) != card_id:
		return false
	return fangtian_bonus_available(seat_id, instance.definition_id, 1)


## 方天画戟允许的最大声明目标数：在通用杀目标规则上限之上追加至多 2 个（B 15.2）。
func fangtian_declarable_max(parsed: Dictionary) -> int:
	var base_max := int(parsed.get("count_max", 1))
	if base_max < 0:
		return -1
	return base_max + 2


## 借刀杀人（A 3.3 / B 14.5）：对被借刀者声明的合法辅助杀目标集合。
## 该集合按「被借刀者作为杀来源」计算（消费杀的目标规则与距离服务），不由效果脚本放宽。
func forced_slash_targets(forced_seat_id: int) -> Array:
	return _target_rule.forced_slash_target_candidates(forced_seat_id)


## 借刀杀人的辅助目标参数是否合法（B 14.5：提交时必须验证该参数确实属于同一合法集合，
## 不能只验证「存在某个合法目标」而接受另一个非法席位）。
func forced_slash_target_problem(forced_seat_id: int, target_seat_id: int) -> String:
	var legal: Array = forced_slash_targets(forced_seat_id)
	if not legal.has(target_seat_id):
		return "借刀杀人的辅助杀目标 %d 不在被借刀者 %d 的合法杀目标集合内：%s（A 3.3 / B 14.5）" % [
			target_seat_id, forced_seat_id, str(legal),
		]
	return ""


## 校验一次「使用牌」的完整合法性。返回空串表示合法；否则返回可定位的原因。
## 前置校验（席位/回合/阶段/持牌/效果已登记/次数限制）之外，目标合法性一律由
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
		return "牌「%s」的效果没有登记的处理（B 第 3 章 EffectRegistry）：不得按默认行为结算" % String(
			instance.definition_id
		)
	var limit_problem := _use_limit_problem(seat_id, card_id, definition)
	if limit_problem != "":
		return limit_problem
	var parsed: Dictionary = _target_rule.parse(definition.target_rule)
	if not _target_rule.is_supported(parsed):
		return "牌「%s」的目标规则未支持：%s" % [
			String(instance.definition_id), str(parsed.get("reason", "")),
		]
	if definition.is_delayed_trick():
		var legal: Array = _legal_delayed_targets(parsed, seat_id, instance.definition_id)
		for value in targets:
			var target_seat := int(value)
			if _host.boqing != null and _host.boqing.is_immune_indulgence(_host, target_seat, instance.definition_id):
				return "目标席位 %d 始终免疫「乐不思蜀」（锁定技【慧剑】）" % target_seat
			if not legal.has(target_seat):
				return "牌「%s」的目标 %d 不是合法目标（判定区同名限制或目标规则）：%s" % [
					String(instance.definition_id), target_seat, str(parsed.get("reason", "")),
				]
		return _target_rule.validate_targets(parsed, seat_id, targets)
	var target_problem: String = _target_rule.validate_targets(parsed, seat_id, targets)
	if target_problem != "":
		# 方天画戟（A 3.5.1）：若该杀是使用者的最后一张手牌，允许在数据化规则之上
		# 追加至多 2 个**合法**目标（目标本身仍须满足杀的 target_rule 与距离限制）。
		if fangtian_bonus_available(seat_id, instance.definition_id,
				_host.zones.cards_in(player.hand_zone_id).size()) \
				and _fangtian_extra_targets_legal(parsed, seat_id, targets):
			return ""
		return "牌「%s」目标不合法：%s" % [String(instance.definition_id), target_problem]
	return ""


## 方天画戟追加目标的合法性：总数不超过「数据化上限 + 2」，且每个目标都满足基础目标规则。
## F4-A 说明：本函数只校验**使用者已声明的**目标集合，不再由内核补齐任何目标
## （A v1.9 3.5.1 / B v1.3.2 15.2）；数量、顺序与牌引用一次性声明和校验后提交。
func _fangtian_extra_targets_legal(parsed: Dictionary, seat_id: int, targets: Array) -> bool:
	var base_max := int(parsed.get("count_max", 1))
	if base_max < 0:
		return false
	if targets.size() > base_max + 2:
		return false
	var seen := {}
	for value in targets:
		var target_seat_id := int(value)
		if seen.has(target_seat_id):
			return false
		seen[target_seat_id] = true
		if _target_rule.target_problem(parsed, seat_id, target_seat_id) != "":
			return false
	return targets.size() >= int(parsed.get("count_min", 1))


## 校验「视为杀」（丈八蛇矛：两张手牌当一张杀使用；A 3.5.1）。
## 目标合法性仍由杀的数据化 target_rule 与距离服务判定，不由视为技放宽。
func vision_materials(seat_id: int) -> Array:
	var hand: Array = _host.zones.cards_in(_host.store.player(seat_id).hand_zone_id)
	return hand.filter(func(id): return _host.store.card(id).view_as == &"")


func validate_vision_slash(seat_id: int, targets: Array, materials: Variant = null) -> String:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return "席位不存在或已阵亡（A 2.9）：%d" % seat_id
	if int(_host.state.turn.turn_seat_id) != seat_id or int(_host.state.turn.phase) != F2Enums.Phase.PLAY:
		return "只有自己的出牌阶段可以使用视为技（A 2.5 / 4.4）"
	if _query.weapon_definition_id(seat_id) != &"zhangbashemao":
		return "未装备丈八蛇矛（A 3.5.1）：席位 %d" % seat_id
	var hand := vision_materials(seat_id)
	if hand.size() < 2:
		return "丈八蛇矛需要两张手牌（A 3.5.1）：当前手牌 %d 张" % hand.size()
	if materials != null:
		if materials.size() != 2 or materials[0] == materials[1]:
			return "丈八蛇矛须选择两张不同的手牌"
		for card_id in materials:
			if not hand.has(card_id):
				return "牌 %d 不在使用者手牌区" % card_id
	if slash_limit_per_turn(seat_id) <= _host.slash_used_this_turn():
		return "本回合已使用 %d 次杀，超出上限（A 2.6 次数限制）" % _host.slash_used_this_turn()
	var legal: Array = _target_rule.legal_targets(_target_rule.parse(
		_host.catalog.definition(&"sha").target_rule
	), seat_id)
	if targets.size() != 1 or not legal.has(int(targets[0])):
		return "视为杀的目标必须恰为 1 个且在该席位攻击范围内：提交 %s，合法 %s（A 2.7 / 3.5.1）" % [
			str(targets), str(legal),
		]
	return ""


## 校验一次「重铸」（A 2.11 / 3.3：弃置此牌并摸一张牌，不产生任何效果结算）。
func validate_recast(seat_id: int, card_id: int) -> String:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return "席位不存在：%d" % seat_id
	if not player.alive:
		return "已阵亡的角色不能重铸（A 2.9）：席位 %d" % seat_id
	if int(_host.state.turn.turn_seat_id) != seat_id or int(_host.state.turn.phase) != F2Enums.Phase.PLAY:
		return "只有自己的出牌阶段可以重铸（A 2.5 / 2.11）"
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return "实体牌不存在：%d" % card_id
	if not is_recastable(instance.definition_id):
		return "牌「%s」不可重铸（A 2.11：重铸为牌面预留词条）" % String(instance.definition_id)
	if not _host.zones.cards_in(player.hand_zone_id).has(card_id):
		return "牌 %d 不在席位 %d 的手牌区" % [card_id, seat_id]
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
			result.append(int(card_id))
		elif definition_id == &"sha" and is_slash_definition(instance.definition_id):
			result.append(int(card_id))
	result.sort()
	return result


## 濒死救援的合法候选牌（A 2.9 第 2 条 / B 14.2 / CONF-F3-002）：
##   任何角色均可对濒死角色使用桃（回复 1 点体力）；
##   **只有轮到濒死者本人时**，其合法候选才额外包含酒（自救，回复 1 点体力，不限次数）。
##   「他救没有酒候选」；酒不可救他人（A 2.13 第 10 问）。
##   龙人寂灭（longren_jimie）期间只剔除「桃」的候选，酒的自救候选保留。
## P-010：rescue 标签允许在救援通道将 self 目标切换为当前濒死者；
## 其余 target_rule 条件仍由通用求值器检查，不修改牌定义或出牌阶段规则。
func rescue_card_candidates(seat_id: int, dying_seat_id: int) -> Array:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return []
	var dying_player: RefCounted = _host.store.player(dying_seat_id)
	if dying_player == null or not dying_player.alive or int(dying_player.health) > 0:
		return []
	# 龙人寂灭：只防止「桃」的效果，濒死者本人仍可用酒自救（他救没有酒候选，因此他救必然为空）。
	var jimie: bool = bool(dying_player.hero_runtime.get("longren_jimie", false))
	var result: Array = []
	var is_self: bool = seat_id == dying_seat_id
	for card_id in _host.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance == null:
			continue
		var definition: RefCounted = _host.catalog.definition(instance.definition_id)
		if not is_effect_implemented(instance.definition_id, definition):
			continue
		if jimie and not is_wine_definition(instance.definition_id):
			continue
		if not _has_rescue_tag(definition, is_self):
			continue
		var parsed: Dictionary = _target_rule.parse(definition.target_rule)
		if not _target_rule.is_supported(parsed):
			continue
		# 救援的目标判定：桃对已受伤／濒死角色成立；酒的自救不适用「wounded」以外的目标条件。
		if is_wine_definition(instance.definition_id):
			result.append(int(card_id))
			continue
		if definition.tags.has("rescue") and parsed.get("kind") == &"self":
			parsed["kind"] = &"one"
		if _target_rule.target_problem(parsed, seat_id, dying_seat_id) != "":
			# 桃的 target_rule 要求 wounded：濒死角色体力 ≤ 0 时必然已受伤；若规则不成立则不产生候选。
			continue
		result.append(int(card_id))
	result.sort()
	return result


## 定义是否带救援标签（标签来自卡牌数据，A 3.1）。
## p_is_self 为 true 时（询问对象就是濒死者本人）额外接受 self_rescue（酒）。
func _has_rescue_tag(definition: RefCounted, p_is_self: bool) -> bool:
	if definition == null:
		return false
	for tag in definition.tags:
		var token := str(tag)
		if not RESCUE_TAGS.has(token):
			continue
		if token == "rescue" or p_is_self:
			return true
	return false


## 校验一次「打出牌」的合法性。
func validate_play(seat_id: int, card_id: int, definition_id: StringName) -> String:
	var player: RefCounted = _host.store.player(_host.wuyong.provider(_host, seat_id, card_id))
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
