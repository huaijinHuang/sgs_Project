## 合法动作生成与校验（ActionValidator）。
##
## 依据：A v1.6 2.6（使用牌的标准流程与合法性校验清单：次数限制、距离限制、目标数量、
##       目标状态；响应窗口内的牌不能凭空使用）、2.7（距离与攻击范围公式）、
##       2.13 第 1、2、3、22 问（满体力不可对自己使用桃；闪只能被动打出；
##       杀每回合默认 1 张；杀不能指定自己）；
##       B v1.0 第 3 章 ActionValidator（生成与校验使用、打出、发动技能等合法动作，
##       不依靠效果脚本偷偷放宽目标条件）。
##
## 目标规则来自卡牌定义里数据化的 target_rule（A 3.1），不得在效果代码里硬编码目标条件。
##
## 本批范围：只生成基本牌中「杀 / 闪 / 桃」的合法动作。其余牌（锦囊、装备：酒、无中生有、
## 诸葛连弩等）的效果属 F3 全量牌效，本批不产生对应动作，也绝不静默放宽其目标条件。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const RulesQueryScript = preload("res://src/rules/queries/rules_query.gd")

## F2 已实现效果的牌（effect_id）。其余 effect_id 一律视为「未实现的效果」。
const IMPLEMENTED_EFFECTS := [&"effect_sha", &"effect_huosha", &"effect_leisha", &"effect_shan", &"effect_tao"]

## 杀类牌名（普通杀 / 火杀 / 雷杀；A v1.6 3.2）。
const SLASH_DEFINITIONS := [&"sha", &"huosha", &"leisha"]

var _host: RefCounted
var _query: RefCounted


func _init(host: RefCounted) -> void:
	_host = host
	_query = RulesQueryScript.new(host)


## 规则查询服务（距离、攻击范围、装备位）。
func query() -> RefCounted:
	return _query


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
func legal_targets(seat_id: int, card_id: int, action_kind: int) -> Array:
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null:
		return []
	if is_slash_definition(instance.definition_id):
		return slash_targets(seat_id, card_id)
	if is_heal_definition(instance.definition_id):
		return heal_targets(seat_id, card_id, action_kind == F2Enums.ActionKind.USE_CARD)
	return []


## 杀的合法目标（A 2.7：目标必须存活，且距离不大于攻击范围；A 2.13 第 22 问：不能指定自己）。
func slash_targets(seat_id: int, card_id: int) -> Array:
	var result: Array = []
	if not can_use_slash(seat_id, card_id):
		return result
	var attack_range: int = _query.attack_range_of_seat(seat_id)
	for target_seat_id in _host.state.alive_seat_id_list():
		if int(target_seat_id) == seat_id:
			continue
		if _query.distance_between(seat_id, int(target_seat_id)) <= attack_range:
			result.append(int(target_seat_id))
	result.sort()
	return result


## 是否还能使用杀（A 2.6 次数限制：杀每回合默认限 1 次；连弩类、咆哮类除外——属 F3 技能与装备效果）。
func can_use_slash(seat_id: int, card_id: int) -> bool:
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null or not is_slash_definition(instance.definition_id):
		return false
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return false
	if not _host.zones.cards_in(player.hand_zone_id).has(card_id):
		return false
	if _host.slash_used_this_turn() >= slash_limit_per_turn(seat_id):
		return false
	return true


## 杀的每回合使用次数上限。A 2.6：默认 1 次；连弩类武器与咆哮类技能不受限（F3 效果）。
func slash_limit_per_turn(seat_id: int) -> int:
	return 1


## 桃的合法目标（A v1.6 3.2：出牌阶段对已受伤角色（含自己）使用，回复 1 点体力；
## A 2.13 第 1 问：满体力时不能对自己使用桃）。
## 濒死救援中的合法性由濒死帧单独判定（A 2.9：濒死角色本人可使用桃自救；
## 桃园结义等锦囊的回复不在此通道，属 F3）。
func heal_targets(seat_id: int, card_id: int, require_own_hand: bool = true) -> Array:
	var result: Array = []
	var instance: RefCounted = _host.store.card(card_id)
	if instance == null or not is_heal_definition(instance.definition_id):
		return result
	var owner: RefCounted = _host.store.player(seat_id)
	if owner == null or not owner.alive:
		return result
	if require_own_hand and not _host.zones.cards_in(owner.hand_zone_id).has(card_id):
		return result
	for target_seat_id in _host.state.alive_seat_id_list():
		var target: RefCounted = _host.store.player(int(target_seat_id))
		if target != null and target.is_wounded():
			result.append(int(target_seat_id))
	result.sort()
	return result


## 校验一次「使用牌」的完整合法性。返回空串表示合法；否则返回可定位的原因。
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
	if is_slash_definition(instance.definition_id):
		var limit := slash_limit_per_turn(seat_id)
		if _host.slash_used_this_turn() >= limit:
			return "本回合已使用 %d 次杀，超出上限 %d（A 2.6 次数限制）" % [
				_host.slash_used_this_turn(), limit,
			]
		if targets.size() != 1:
			return "杀必须且只能指定 1 个目标（A 3.2）：实际 %d" % targets.size()
		var target_seat_id := int(targets[0])
		if target_seat_id == seat_id:
			return "杀不能指定自己（A 2.13 第 22 问）"
		var target: RefCounted = _host.store.player(target_seat_id)
		if target == null:
			return "目标席位不存在：%d" % target_seat_id
		if not target.alive:
			return "已阵亡角色不是合法目标（A 2.6 目标状态）：席位 %d" % target_seat_id
		var distance: int = _query.distance_between(seat_id, target_seat_id)
		var attack_range: int = _query.attack_range_of_seat(seat_id)
		if distance > attack_range:
			return "目标 %d 距离 %d 超出攻击范围 %d（A 2.7）" % [
				target_seat_id, distance, attack_range,
			]
		return ""
	if is_heal_definition(instance.definition_id):
		if targets.size() != 1:
			return "桃必须且只能指定 1 个目标（A 3.2）：实际 %d" % targets.size()
		var heal_target_seat_id := int(targets[0])
		var heal_target: RefCounted = _host.store.player(heal_target_seat_id)
		if heal_target == null:
			return "目标席位不存在：%d" % heal_target_seat_id
		if not heal_target.alive:
			return "已阵亡角色不是合法目标（A 2.6）：席位 %d" % heal_target_seat_id
		if not heal_target.is_wounded():
			return "桃的目标必须是已受伤角色（A 2.13 第 1 问）：席位 %d 体力 %d/%d" % [
				heal_target_seat_id, heal_target.health, heal_target.max_health,
			]
		return ""
	return "该牌的使用未在本批实现：%s" % String(instance.definition_id)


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


## 濒死救援的合法候选牌：桃（任何角色均可对濒死角色使用）；
## 濒死角色本人另可用桃自救（A 2.9 第 2 条）。
## 酒的自救属 F3 机制（A 2.11 / 3.2），本批不产生该候选。
func rescue_card_candidates(seat_id: int, dying_seat_id: int) -> Array:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null or not player.alive:
		return []
	var result: Array = []
	for card_id in _host.zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance != null and is_heal_definition(instance.definition_id):
			result.append(card_id)
	result.sort()
	return result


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
