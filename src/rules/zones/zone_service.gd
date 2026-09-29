## 区域服务：全部区域移动、装备顶替、宝物类型校验、批量弃牌，并维持「一牌一区」。
##
## 依据：A v1.6 2.4（一张牌在同一时刻只能处于一个区域；宝物区只能置入宝物牌；
##       装备牌不得置入宝物区；宝物区没有数量上限）、2.5（同类型装备顶替）、
##       3.0.2 流转规则（洗牌、重洗、摸牌）、3.0.4 DK-01～DK-08、3.6.2 TR-01～TR-05、
##       3.6.5 TR-13～TR-18；B v1.0 第 3 章 ZoneService、第 5 章 move_cards、
##       第 6 章第 2 条（先完成合法性检查，再提交状态变化；失败不留部分修改）。
##
## 事务边界：move_cards 先完成全部校验并构造 ZoneMovePlan，再交给 StateStore 一次提交；
## 任一校验失败即整体拒绝，修订号与所有区域列表都不改变。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ZoneMovePlanScript = preload("res://src/rules/zones/zone_move_plan.gd")
const ZoneMoveRequestScript = preload("res://src/rules/zones/zone_move_request.gd")
const ZoneMoveResultScript = preload("res://src/rules/zones/zone_move_result.gd")
const DrawResultScript = preload("res://src/rules/zones/draw_result.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")

var _store: RefCounted
var _catalog: RefCounted
var _rng: RefCounted
var _journal: RefCounted


## 绑定状态仓、内容清单、随机服务与事件日志。
func _init(
	store: RefCounted,
	catalog: RefCounted,
	rng: RefCounted,
	journal: RefCounted
) -> void:
	_store = store
	_catalog = catalog
	_rng = rng
	_journal = journal


## 构造一个区域移动请求（便于调用方不必自行 preload 请求类型）。
func make_request(
	source_zone_id: StringName,
	target_zone_id: StringName,
	card_ids: Array,
	reason: StringName = &"unspecified",
	allow_equipment_replacement: bool = false
) -> RefCounted:
	var request: RefCounted = ZoneMoveRequestScript.new()
	request.setup(
		source_zone_id, target_zone_id, card_ids, reason, allow_equipment_replacement
	)
	return request


## 统一区域移动接口：全部校验通过后一次性提交。
func move_cards(request: RefCounted) -> RefCounted:
	var result: RefCounted = ZoneMoveResultScript.new()
	result.setup_zones(request.source_zone_id, request.target_zone_id)
	var revision := int(_store.state.revision)

	var problems: PackedStringArray = PackedStringArray()
	var codes: Array = []

	var source: RefCounted = _store.zone(request.source_zone_id)
	var target: RefCounted = _store.zone(request.target_zone_id)

	if source == null:
		problems.append("来源区域不存在：%s" % String(request.source_zone_id))
		codes.append(ZoneMoveResultScript.ERROR_UNKNOWN_SOURCE_ZONE)
	if target == null:
		problems.append("目标区域不存在：%s" % String(request.target_zone_id))
		codes.append(ZoneMoveResultScript.ERROR_UNKNOWN_TARGET_ZONE)
	if request.card_ids.is_empty():
		problems.append("请求未指定任何实体牌")
		codes.append(ZoneMoveResultScript.ERROR_EMPTY_REQUEST)
	if source != null and target != null and source.zone_id == target.zone_id:
		problems.append("来源与目标区域相同：%s" % String(source.zone_id))
		codes.append(ZoneMoveResultScript.ERROR_SAME_ZONE)

	# 同一请求内重复指定实体牌（重复移动请求）。
	var requested := {}
	for card_id in request.card_ids:
		if requested.has(card_id):
			problems.append("同一请求内重复指定实体牌：%d" % card_id)
			codes.append(ZoneMoveResultScript.ERROR_DUPLICATE_CARD_ID)
		requested[card_id] = true

	# 每张牌必须存在且当前位于来源区域。
	var moved: Array = []
	if source != null:
		for card_id in request.card_ids:
			var instance: RefCounted = _store.card(card_id)
			if instance == null:
				problems.append("实体牌不存在：%d" % card_id)
				codes.append(ZoneMoveResultScript.ERROR_UNKNOWN_CARD)
				continue
			if instance.current_zone_id != source.zone_id or not source.has_card(card_id):
				problems.append("实体牌 %d 当前不在来源区域 %s（实际 %s）" % [
					card_id, String(source.zone_id), String(instance.current_zone_id),
				])
				codes.append(ZoneMoveResultScript.ERROR_CARD_NOT_IN_SOURCE)
				continue
			moved.append(instance)

	# 目标区域的类型约束（TR-01 / TR-02 / A 2.4 判定区）。
	var displaced: Array[int] = []
	if target != null:
		for instance in moved:
			var type_problem := _type_problem(target, instance)
			if type_problem != "":
				problems.append(type_problem)
				codes.append(ZoneMoveResultScript.ERROR_TYPE_NOT_ALLOWED)
		if target.kind == CardEnums.ZoneKind.EQUIPMENT:
			var capacity_problems := _equipment_capacity_problems(target, moved, request, codes, displaced)
			for message in capacity_problems:
				problems.append(message)

	if not problems.is_empty():
		var first_code: StringName = ZoneMoveResultScript.ERROR_INVALID_ARGUMENT
		if not codes.is_empty():
			first_code = StringName(str(codes[0]))
		result.fail(first_code, "；".join(problems), revision)
		return result

	# 全部校验通过：构造计划并一次性提交。
	var order: Array[int] = []
	for instance in moved:
		order.append(instance.instance_id)
	var plan: RefCounted = ZoneMovePlanScript.new()
	plan.source_zone_id = source.zone_id
	plan.target_zone_id = target.zone_id
	plan.moved_card_ids = order
	plan.displaced_card_ids = displaced
	plan.displaced_target_zone_id = ZoneIds.DISCARD_PILE if not displaced.is_empty() else &""
	plan.reason = request.reason
	plan.actor_seat_id = request.actor_seat_id

	if not _store.apply_move_plan(plan):
		result.fail(
			ZoneMoveResultScript.ERROR_INVALID_ARGUMENT,
			"内部一致性检查未通过，未提交任何修改",
			revision
		)
		return result

	result.moved_card_ids.assign(order)
	result.displaced_card_ids.assign(displaced)
	result.succeed(revision, int(_store.state.revision))
	_journal.append(EventJournalScript.EVENT_ZONE_MOVE, {
		"source_zone_id": String(source.zone_id),
		"target_zone_id": String(target.zone_id),
		"card_ids": Array(order),
		"count": order.size(),
		"displaced_card_ids": Array(displaced),
		"reason": String(request.reason),
		"actor_seat_id": request.actor_seat_id,
		"context": request.context.duplicate(true),
		"revision": int(_store.state.revision),
	})
	return result


## 弃牌堆重洗入主牌堆（A v1.6 3.0.2 第 3 条）。
## 只允许在主牌堆为空时调用：规范只在「主牌堆张数为 0 且仍需摸牌」时定义重洗。
func reshuffle_discard_into_main_deck(reason: StringName = &"reshuffle") -> RefCounted:
	var result: RefCounted = ZoneMoveResultScript.new()
	result.setup_zones(ZoneIds.DISCARD_PILE, ZoneIds.MAIN_DECK)
	var revision := int(_store.state.revision)
	var deck: RefCounted = _store.zone(ZoneIds.MAIN_DECK)
	var discard: RefCounted = _store.zone(ZoneIds.DISCARD_PILE)
	if deck == null or discard == null:
		result.fail(ZoneMoveResultScript.ERROR_INVALID_ARGUMENT, "主牌堆或弃牌堆区域不存在", revision)
		return result
	if deck.size() > 0:
		result.fail(
			ZoneMoveResultScript.ERROR_INVALID_ARGUMENT,
			"主牌堆非空（%d 张）：规范只在主牌堆为空且仍需摸牌时重洗弃牌堆" % deck.size(),
			revision
		)
		return result

	var discard_before := discard.size()
	if discard_before == 0:
		# 两堆皆空：没有可重洗的牌（不报错，照常记录日志）。
		_journal.append(EventJournalScript.EVENT_SHUFFLE, {
			"discard_before": 0,
			"deck_after": deck.size(),
			"moved": 0,
			"skipped": true,
			"reason": String(reason),
		})
		result.succeed(revision, revision)
		return result

	var shuffled: Array[int] = _rng.shuffled_ints(discard.card_ids_copy())
	var plan: RefCounted = ZoneMovePlanScript.new()
	plan.source_zone_id = ZoneIds.DISCARD_PILE
	plan.target_zone_id = ZoneIds.MAIN_DECK
	plan.moved_card_ids = shuffled
	plan.displaced_card_ids = []
	plan.displaced_target_zone_id = &""
	plan.reason = &"reshuffle"
	plan.actor_seat_id = -1
	if not _store.apply_move_plan(plan):
		result.fail(ZoneMoveResultScript.ERROR_INVALID_ARGUMENT, "内部一致性检查未通过，未提交任何修改", revision)
		return result

	result.moved_card_ids.assign(shuffled)
	result.succeed(revision, int(_store.state.revision))
	# DK-04：至少记录洗牌前的弃牌堆张数与洗牌后的主牌堆张数。
	_journal.append(EventJournalScript.EVENT_SHUFFLE, {
		"discard_before": discard_before,
		"deck_after": deck.size(),
		"moved": shuffled.size(),
		"skipped": false,
		"reason": String(reason),
	})
	return result


## 摸牌：从主牌堆顶依次取牌进入手牌区。
## 主牌堆为空时先用弃牌堆重洗（A 3.0.2 第 3 条）；两堆皆空时不产生牌且不报错（第 4 条 / DK-06）。
func draw_cards(seat_id: int, count: int, reason: StringName = &"draw") -> RefCounted:
	var result: RefCounted = DrawResultScript.new()
	result.revision_before = int(_store.state.revision)

	if count < 0:
		result.ok = false
		result.error_code = ZoneMoveResultScript.ERROR_INVALID_ARGUMENT
		result.message = "摸牌数量不能为负数：%d" % count
		result.revision_after = result.revision_before
		return result
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		result.ok = false
		result.error_code = ZoneMoveResultScript.ERROR_INVALID_ARGUMENT
		result.message = "席位不存在：%d" % seat_id
		result.revision_after = result.revision_before
		return result

	var remaining := count
	while remaining > 0:
		var deck: RefCounted = _store.zone(ZoneIds.MAIN_DECK)
		if deck.size() == 0:
			var reshuffle := reshuffle_discard_into_main_deck(&"auto_reshuffle_before_draw")
			if not reshuffle.ok:
				result.ok = false
				result.error_code = reshuffle.error_code
				result.message = reshuffle.message
				result.revision_after = int(_store.state.revision)
				return result
			if reshuffle.moved_card_ids.size() > 0:
				result.reshuffle_count += 1
		if deck.size() == 0:
			# 主牌堆与弃牌堆同时为空：摸牌不产生牌，不报错（A 3.0.2 第 4 条 / DK-06）。
			result.empty_draw_count += remaining
			_journal.append(EventJournalScript.EVENT_DRAW_EMPTY, {
				"seat_id": seat_id,
				"requested": remaining,
				"reason": String(reason),
			})
			break

		var take: int = mini(remaining, deck.size())
		var batch: Array[int] = deck.peek_top(take)
		var request := make_request(ZoneIds.MAIN_DECK, player.hand_zone_id, batch, reason)
		request.actor_seat_id = seat_id
		var move := move_cards(request)
		if not move.ok:
			result.ok = false
			result.error_code = move.error_code
			result.message = move.message
			result.revision_after = int(_store.state.revision)
			return result
		for card_id in move.moved_card_ids:
			result.drawn_card_ids.append(card_id)
		remaining -= take

	result.revision_after = int(_store.state.revision)
	_journal.append(EventJournalScript.EVENT_CARDS_DRAWN, {
		"seat_id": seat_id,
		"requested": count,
		"count": result.drawn_card_ids.size(),
		"card_ids": Array(result.drawn_card_ids),
		"reshuffle_count": result.reshuffle_count,
		"empty_draw_count": result.empty_draw_count,
		"reason": String(reason),
	})
	return result


## 手牌数：按当前区域统计，手牌区的宝物牌同样计入（A v1.6 TR-09 / TR-18）。
func hand_count(seat_id: int) -> int:
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		return -1
	return _store.zone_size(player.hand_zone_id)


## 宝物区牌数（无上限；TR-05）。
func treasure_count(seat_id: int) -> int:
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		return -1
	return _store.zone_size(player.treasure_zone_id)


## 装备区牌数（最多四个槽位）。
func equipment_count(seat_id: int) -> int:
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		return -1
	return _store.zone_size(player.equipment_zone_id)


## 某个区域内的实体牌（有序副本）。
func cards_in(zone_id: StringName) -> Array[int]:
	var zone: RefCounted = _store.zone(zone_id)
	if zone == null:
		return []
	return zone.card_ids_copy()


## 某张牌占据的装备位；非装备牌返回 NOT_APPLICABLE。
func equip_slot_of(instance_id: int) -> int:
	var instance: RefCounted = _store.card(instance_id)
	if instance == null:
		return CardEnums.EquipSlot.NOT_APPLICABLE
	return _catalog.equip_slot_of(instance.definition_id)


## 全部区域内的牌数合计（牌张守恒的分母）。
func total_cards_in_zones() -> int:
	var total := 0
	for zone_id in _store.state.zones.keys():
		var zone: RefCounted = _store.zone(zone_id)
		total += zone.size()
	return total


## 一牌一区与区域一致性、类型隔离、容量限制的不变量检查。
## 返回空数组表示全部成立；否则返回可定位的问题描述。
func collect_invariant_violations() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var located := {}

	for zone_id in _store.state.zones.keys():
		var zone: RefCounted = _store.zone(zone_id)
		var local := {}
		for card_id in zone.card_ids:
			if local.has(card_id):
				problems.append("区域 %s 内重复出现实体牌 %d" % [String(zone_id), card_id])
			local[card_id] = true
			var instance: RefCounted = _store.card(card_id)
			if instance == null:
				problems.append("区域 %s 引用了不存在的实体牌 %d" % [String(zone_id), card_id])
				continue
			if instance.current_zone_id != zone.zone_id:
				problems.append("实体牌 %d 记录的当前区域 %s 与所在区域 %s 不一致" % [
					card_id, String(instance.current_zone_id), String(zone.zone_id),
				])
			if located.has(card_id):
				problems.append("实体牌 %d 同时存在于区域 %s 与 %s（违反一牌一区）" % [
					card_id, String(located[card_id]), String(zone.zone_id),
				])
			located[card_id] = zone.zone_id

	for card_id in _store.state.cards.keys():
		if not located.has(card_id):
			problems.append("实体牌 %d 不属于任何区域" % card_id)

	for seat_id in _store.state.players.keys():
		problems.append_array(_character_zone_violations(seat_id))
	return problems


## 席位区域的类型与容量不变量。
func _character_zone_violations(seat_id: int) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		problems.append("席位 %d 不存在" % seat_id)
		return problems

	var equipment: RefCounted = _store.zone(player.equipment_zone_id)
	if equipment == null:
		problems.append("席位 %d 缺少装备区" % seat_id)
	else:
		if equipment.size() > CardEnums.EQUIPMENT_SLOT_COUNT:
			problems.append("装备区 %s 超过 %d 个槽位：%d 张" % [
				String(equipment.zone_id), CardEnums.EQUIPMENT_SLOT_COUNT, equipment.size(),
			])
		var slots := {}
		for card_id in equipment.card_ids:
			var instance: RefCounted = _store.card(card_id)
			if instance == null:
				continue
			var slot: int = _catalog.equip_slot_of(instance.definition_id)
			if slot == CardEnums.EquipSlot.NOT_APPLICABLE:
				problems.append("装备区 %s 含非装备牌 %d" % [String(equipment.zone_id), card_id])
				continue
			if slots.has(slot):
				problems.append("装备区 %s 的装备位 %s 出现多张牌" % [
					String(equipment.zone_id), CardEnums.EQUIP_SLOT_LABELS[slot],
				])
			slots[slot] = card_id

	var treasure: RefCounted = _store.zone(player.treasure_zone_id)
	if treasure == null:
		problems.append("席位 %d 缺少宝物区" % seat_id)
	else:
		for card_id in treasure.card_ids:
			var instance: RefCounted = _store.card(card_id)
			if instance == null:
				continue
			if not _catalog.is_treasure(instance.definition_id):
				problems.append("宝物区 %s 含非宝物牌 %d" % [String(treasure.zone_id), card_id])

	var judgment: RefCounted = _store.zone(player.judgment_zone_id)
	if judgment == null:
		problems.append("席位 %d 缺少判定区" % seat_id)
	else:
		for card_id in judgment.card_ids:
			var instance: RefCounted = _store.card(card_id)
			if instance == null:
				continue
			if not _catalog.is_delayed_trick(instance.definition_id):
				problems.append("判定区 %s 含非延时锦囊 %d" % [String(judgment.zone_id), card_id])

	if _store.zone(player.hand_zone_id) == null:
		problems.append("席位 %d 缺少手牌区" % seat_id)
	return problems


## 目标区域是否接受该牌的大类（TR-01 / TR-02 / A v1.6 2.4）。
func _type_problem(zone: RefCounted, instance: RefCounted) -> String:
	var card_class: int = _catalog.card_class_of(instance.definition_id)
	var label: String = _catalog.display_name(instance.definition_id)
	if zone.kind == CardEnums.ZoneKind.TREASURE:
		if card_class != CardEnums.CardClass.TREASURE:
			return "宝物区只能置入宝物牌（TR-01）：实体 %d「%s」是%s" % [
				instance.instance_id, label, CardEnums.card_class_label(card_class),
			]
	elif zone.kind == CardEnums.ZoneKind.EQUIPMENT:
		if card_class != CardEnums.CardClass.EQUIPMENT:
			return "装备区只能置入装备牌（TR-02）：实体 %d「%s」是%s" % [
				instance.instance_id, label, CardEnums.card_class_label(card_class),
			]
	elif zone.kind == CardEnums.ZoneKind.JUDGMENT:
		if not _catalog.is_delayed_trick(instance.definition_id):
			return "判定区只能置入延时锦囊（A 2.4）：实体 %d「%s」不是延时锦囊" % [
				instance.instance_id, label,
			]
	return ""


## 装备区容量与顶替校验；把问题写入 problems，把需要顶替的牌写入 displaced。
func _equipment_capacity_problems(
	equipment: RefCounted,
	moved: Array,
	request: RefCounted,
	codes: Array,
	displaced: Array[int]
) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var claimed := {}
	for instance in moved:
		var slot: int = _catalog.equip_slot_of(instance.definition_id)
		if slot == CardEnums.EquipSlot.NOT_APPLICABLE:
			continue
		if claimed.has(slot):
			problems.append("同一请求内有多张牌要占用同一装备位：%s" % CardEnums.EQUIP_SLOT_LABELS[slot])
			codes.append(ZoneMoveResultScript.ERROR_EQUIPMENT_SLOT_CONFLICT)
			continue
		claimed[slot] = instance.instance_id
		var occupant := _slot_occupant(equipment, slot)
		if occupant < 0:
			continue
		if request.allow_equipment_replacement:
			# 同类型顶替：旧装备进入弃牌堆（A v1.6 2.5）。
			displaced.append(occupant)
		else:
			problems.append("装备位 %s 已被实体牌 %d 占用，且本次移动未允许顶替" % [
				CardEnums.EQUIP_SLOT_LABELS[slot], occupant,
			])
			codes.append(ZoneMoveResultScript.ERROR_CAPACITY_FULL)
	return problems


## 装备区中占用某槽位的实体牌；空槽返回 -1。
func _slot_occupant(equipment: RefCounted, slot: int) -> int:
	for card_id in equipment.card_ids:
		var instance: RefCounted = _store.card(card_id)
		if instance == null:
			continue
		if _catalog.equip_slot_of(instance.definition_id) == slot:
			return card_id
	return -1
