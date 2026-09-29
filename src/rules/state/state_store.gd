## 状态仓：权威状态的唯一写入者。
##
## 依据：B v1.0 第 2 章（GameKernel 唯一合法状态写入者）、第 3 章 StateStore
##       （持有权威对局状态；只接受经校验的规则操作）、第 6 章第 2 条
##       （先校验后提交，失败不留部分修改）。
##
## 分工：ZoneService 负责一切校验并产出 ZoneMovePlan；StateStore 只负责按计划提交，
## 提交阶段不再做「可能失败」的判断，因此不存在「已从来源移除但未进入目标」的中间态。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ZoneStateScript = preload("res://src/rules/zones/zone_state.gd")
const PlayerStateScript = preload("res://src/rules/state/player_state.gd")

## 权威状态对象。
var state: RefCounted


## 绑定权威状态。
func _init(p_state: RefCounted) -> void:
	state = p_state


## 建立固定区域（主牌堆、弃牌堆、处理区）。
func create_fixed_zones() -> void:
	create_zone(ZoneIds.MAIN_DECK, CardEnums.ZoneKind.MAIN_DECK)
	create_zone(ZoneIds.DISCARD_PILE, CardEnums.ZoneKind.DISCARD_PILE)
	create_zone(ZoneIds.PROCESSING, CardEnums.ZoneKind.PROCESSING)


## 建立一个区域；ID 重复时返回 null。
func create_zone(
	zone_id: StringName,
	kind: int,
	owner_seat_id: int = -1,
	source_id: StringName = &""
) -> RefCounted:
	if state.zones.has(zone_id):
		push_error("区域 ID 重复：%s" % String(zone_id))
		return null
	var zone: RefCounted = ZoneStateScript.new()
	zone.setup(zone_id, kind, owner_seat_id, source_id)
	state.zones[zone_id] = zone
	return zone


## 建立场外牌堆区域（DK-05：允许存在多份）。
func create_out_of_game_zone(source_id: StringName) -> RefCounted:
	return create_zone(ZoneIds.out_of_game(source_id), CardEnums.ZoneKind.OUT_OF_GAME, -1, source_id)


## 建立一个席位及其四个角色区域。
func create_player(seat_id: int, label: StringName) -> RefCounted:
	if state.players.has(seat_id):
		push_error("席位 ID 重复：%d" % seat_id)
		return null
	var player: RefCounted = PlayerStateScript.new()
	player.setup(seat_id, label)
	state.players[seat_id] = player
	create_zone(player.hand_zone_id, CardEnums.ZoneKind.HAND, seat_id)
	create_zone(player.equipment_zone_id, CardEnums.ZoneKind.EQUIPMENT, seat_id)
	create_zone(player.treasure_zone_id, CardEnums.ZoneKind.TREASURE, seat_id)
	create_zone(player.judgment_zone_id, CardEnums.ZoneKind.JUDGMENT, seat_id)
	return player


## 登记一张实体牌；ID 重复或已被登记时返回 false。
func register_card(instance: RefCounted) -> bool:
	if instance == null:
		return false
	if state.cards.has(instance.instance_id):
		push_error("实体牌 ID 重复：%d" % instance.instance_id)
		return false
	state.cards[instance.instance_id] = instance
	instance.current_zone_id = &""
	return true


## 取区域。
func zone(zone_id: StringName) -> RefCounted:
	return state.zone(zone_id)


## 取实体牌。
func card(instance_id: int) -> RefCounted:
	return state.card(instance_id)


## 取席位。
func player(seat_id: int) -> RefCounted:
	return state.player(seat_id)


## 初始化放置：把一批牌放入某个区域，并同步实体牌的当前区域。
## 只用于开局装配（不是规则移动，不产生移动事件，也不增加修订号）。
func place_initial_cards(instances: Array, zone_id: StringName) -> bool:
	var target := zone(zone_id)
	if target == null:
		push_error("初始放置的目标区域不存在：%s" % String(zone_id))
		return false
	for instance in instances:
		if instance.current_zone_id != &"":
			push_error("实体牌 %d 已被放置到 %s" % [instance.instance_id, String(instance.current_zone_id)])
			return false
	for instance in instances:
		target.append_card(instance.instance_id)
		instance.current_zone_id = target.zone_id
	return true


## 提交一个区域移动计划；计划不自洽时整体拒绝、不做任何修改。
func apply_move_plan(plan: RefCounted) -> bool:
	if not _plan_is_consistent(plan):
		return false
	var source := zone(plan.source_zone_id)
	var target := zone(plan.target_zone_id)

	for card_id in plan.moved_card_ids:
		source.remove_card(card_id)
	for card_id in plan.displaced_card_ids:
		target.remove_card(card_id)
	for card_id in plan.moved_card_ids:
		target.append_card(card_id)
		card(card_id).current_zone_id = target.zone_id
	if not plan.displaced_card_ids.is_empty():
		var displaced_target := zone(plan.displaced_target_zone_id)
		for card_id in plan.displaced_card_ids:
			displaced_target.append_card(card_id)
			card(card_id).current_zone_id = displaced_target.zone_id

	state.revision += 1
	return true


## 提交前的自洽性检查：区域存在、来源含全部待移牌、目标含全部被顶替牌、无重复 ID。
func _plan_is_consistent(plan: RefCounted) -> bool:
	var source := zone(plan.source_zone_id)
	var target := zone(plan.target_zone_id)
	if source == null or target == null:
		push_error("移动计划的区域不存在")
		return false
	if plan.moved_card_ids.is_empty():
		push_error("移动计划没有待移动的牌")
		return false
	var seen := {}
	for card_id in plan.moved_card_ids:
		if seen.has(card_id):
			push_error("移动计划内重复指定实体牌：%d" % card_id)
			return false
		seen[card_id] = true
		if not source.has_card(card_id):
			push_error("移动计划的来源区域不含实体牌 %d" % card_id)
			return false
		var instance := card(card_id)
		if instance == null or instance.current_zone_id != source.zone_id:
			push_error("移动计划与实体牌 %d 的当前区域不一致" % card_id)
			return false
	for card_id in plan.displaced_card_ids:
		if seen.has(card_id):
			push_error("被顶替牌与待移入牌重复：%d" % card_id)
			return false
		if card(card_id) == null:
			push_error("被顶替牌 %d 不是已登记的实体牌" % card_id)
			return false
		if not target.has_card(card_id):
			push_error("被顶替牌 %d 不在目标区域" % card_id)
			return false
	if not plan.displaced_card_ids.is_empty() and zone(plan.displaced_target_zone_id) == null:
		push_error("被顶替牌的处置区域不存在")
		return false
	return true


## 某个区域内实体牌的数量。
func zone_size(zone_id: StringName) -> int:
	var target := zone(zone_id)
	if target == null:
		return -1
	return target.size()
