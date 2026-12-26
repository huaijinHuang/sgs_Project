## 区域服务：全部区域移动、装备顶替、宝物类型校验、批量弃牌分组、角色区域只读查询，并维持「一牌一区」。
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
var _effect_host_ref: WeakRef

func bind_effect_host(host: RefCounted) -> void:
	_effect_host_ref = weakref(host)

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
func move_cards(request: RefCounted, defer_zhouli: bool = false) -> RefCounted:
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

	# F4-A（B v1.3.2 15.5 DEF-02）：池操作与移牌同属一次提交，先在此完成全部校验；
	# 任一不符即整体拒绝，移牌与标签都不改变。
	var pool_problem := _pool_problem(request, source, target, moved)
	if pool_problem != "":
		problems.append(pool_problem)
		codes.append(ZoneMoveResultScript.ERROR_INVALID_ARGUMENT)

	if not problems.is_empty():
		var first_code: StringName = ZoneMoveResultScript.ERROR_INVALID_ARGUMENT
		if not codes.is_empty():
			first_code = StringName(str(codes[0]))
		result.fail(first_code, "；".join(problems), revision)
		return result

	# 全部校验通过：构造计划并一次性提交。
	var effect_host: RefCounted = _effect_host_ref.get_ref() if _effect_host_ref != null else null
	if effect_host != null and not effect_host.is_finished_session():
		var allowed: Array = effect_host.fairy.before_move(effect_host, request)
		allowed = effect_host.jiantian.before_move(effect_host, request, allowed)
		if source.kind == CardEnums.ZoneKind.TREASURE and request.reason != &"death":
			if request.reason != &"zedao":
				allowed.erase(effect_host.wushuai.COURT)
			if request.reason != &"rumeng" and effect_host.wushuai.is_fixed_treasure(effect_host.wushuai.PALACE):
				allowed.erase(effect_host.wushuai.PALACE)
		moved = moved.filter(func(instance: RefCounted): return allowed.has(instance.instance_id))
		if moved.is_empty():
			result.succeed(revision, int(_store.state.revision))
			return result
	var order: Array[int] = []
	for instance in moved:
		order.append(instance.instance_id)
	if effect_host != null:
		effect_host.fengjiuge.before_card_loss(effect_host, source, target, order, displaced, request.reason)
		if not defer_zhouli and target.kind == CardEnums.ZoneKind.HAND \
				and effect_host.fengjiuge.bonus_draw_available(effect_host, target.owner_seat_id, request.reason):
			draw_cards(target.owner_seat_id, order.size(), effect_host.fengjiuge.DOUBLE_GAIN, order)
	var plan: RefCounted = ZoneMovePlanScript.new()
	plan.source_zone_id = source.zone_id
	plan.target_zone_id = target.zone_id
	plan.moved_card_ids = order
	plan.displaced_card_ids = displaced
	plan.displaced_target_zone_id = ZoneIds.DISCARD_PILE if not displaced.is_empty() else &""
	plan.reason = request.reason
	plan.actor_seat_id = request.actor_seat_id
	plan.transient_pool_id = int(request.transient_pool_id)
	plan.transient_pool_mode = request.transient_pool_mode
	plan.pool_initial_card_ids = request.pool_initial_card_ids.duplicate()
	plan.pool_owner_frame_id = int(request.pool_owner_frame_id)
	plan.pool_source_card_id = int(request.pool_source_card_id)
	plan.pool_source_seat_id = int(request.pool_source_seat_id)
	plan.pool_scope_id = int(request.pool_scope_id)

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
	# P-007 v1.1 变更 6 第 6 条 / B v1.2 14.6：面朝下（秘密）移牌的 ZONE_MOVE 记录本身
	# 也必须遮蔽实体关联——不能只隐藏拼点摘要中的牌面。
	# 遮蔽规则：公共记录不含 card_ids；count 保留；cards_masked 显式标记；
	# 真实值只写入 authoritative_card_ids（供权威日志/调试），公共投影消费方不得读取。
	var payload := {
		"source_zone_id": String(source.zone_id),
		"target_zone_id": String(target.zone_id),
		"count": order.size(),
		"displaced_card_ids": Array(displaced),
		"reason": String(request.reason),
		"actor_seat_id": request.actor_seat_id,
		"context": request.context.duplicate(true),
		"masked_public_projection": request.masked_public_projection,
		"revision": int(_store.state.revision),
	}
	if request.masked_public_projection:
		payload["cards_masked"] = true
		payload["authoritative_card_ids"] = Array(order)
		payload["public_card_ids"] = []
		payload["public_projection_note"] = "面朝下移牌：公共记录不含实体 ID / 牌名 / 花色 / 点数"
	else:
		payload["card_ids"] = Array(order)
		payload["cards_masked"] = false
		payload["public_card_ids"] = Array(order)
		payload["public_projection_note"] = ""
	_journal.append(EventJournalScript.EVENT_ZONE_MOVE, payload)
	# 统一在成功提交后的真实装备离场处触发；覆盖拆除、获得、技能弃置与顶替。
	# 来源区域仍保留原归属，不能从已经移走的牌或移牌操作者推断回复对象。
	_notify_equipment_left(effect_host, source, order)
	_notify_equipment_left(effect_host, target, displaced)
	if effect_host != null:
		effect_host.wushuai.after_move(effect_host, source, target, order, request.reason)
	if effect_host != null: effect_host.fairy.after_move(effect_host, request, order)
	if effect_host != null: effect_host.wuyong.after_move(effect_host)
	if effect_host != null and not defer_zhouli:
		if target.kind == CardEnums.ZoneKind.HAND:
			effect_host.fengjiuge.note_gain(effect_host, target.owner_seat_id, order.size())
			if request.reason != &"yaowei_loot" and source.owner_seat_id != target.owner_seat_id:
				effect_host.wushuai.gain(effect_host, target.owner_seat_id, 10)
		effect_host.honglian.after_gain(effect_host, target, order)
	return result


func _notify_equipment_left(effect_host: RefCounted, zone: RefCounted, card_ids: Array) -> void:
	if effect_host == null or effect_host.is_finished_session(): return
	if zone.kind != CardEnums.ZoneKind.EQUIPMENT or zone.owner_seat_id < 1: return
	for card_id in card_ids:
		var instance: RefCounted = _store.card(int(card_id))
		var definition: RefCounted = _catalog.definition(instance.definition_id) if instance != null else null
		# 类型与区域双重隔离：手牌中的装备、宝物区离场均不触发装备时机。
		if definition != null and definition.card_class == CardEnums.CardClass.EQUIPMENT:
			effect_host.on_equipment_left(int(card_id), int(zone.owner_seat_id))


## 按「实体牌当前所在区域」分组（纯查询：不改变任何状态、不写日志、不移动任何牌）。
## 依据：A v1.8 2.4（一张牌在同一时刻只能处于一个区域；移动来源由实体牌当前区域决定）、
##       B v1.2 第 5 章 move_cards（单次请求内来源区域必须一致，因此批量弃置前必须先分组）。
##
## 契约（由 SessionKernel.send_to_discard 消费，本服务不重复实现批量弃置的移动循环）：
##   - 返回 { zone_id（StringName）: Array[int] }，每个数组为该组的实体牌 ID，升序；
##   - 组间次序由调用方决定（内核按区域 ID 升序逐组原子提交，保证同输入同次序，A 7.3 DT-03）；
##   - 不校验合法性：合法性由每组各自的 move_cards 判定；
##   - 实体牌不存在、或未记录当前区域时归入 &"" 组，调用方移动该组会被 move_cards
##     以 UNKNOWN_SOURCE_ZONE / CARD_NOT_IN_SOURCE 显式拒绝，不会静默丢牌；
##   - 输入中的重复 ID 原样保留（同组内重复由 move_cards 的 ERROR_DUPLICATE_CARD_ID 拒绝），
##     纯查询不替调用方去重或改写次序。
func group_by_source_zone(card_ids: Array) -> Dictionary:
	var groups := {}
	for raw in card_ids:
		var card_id := int(raw)
		var instance: RefCounted = _store.card(card_id)
		var zone_id: StringName = &""
		if instance != null:
			zone_id = instance.current_zone_id
		if not groups.has(zone_id):
			groups[zone_id] = []
		groups[zone_id].append(card_id)
	for zone_id in groups.keys():
		var batch: Array = groups[zone_id]
		batch.sort()
	return groups


## 空的成功移动结果（不执行任何移动、不改变修订号）。
## 供「批量弃置的输入为空」这类不需要移动、但调用方仍需一个带 ok 的结果对象的场合使用：
## 返回 ZoneMoveResult 而不是 ZoneMoveRequest，避免把请求对象当结果对象使用。
func make_empty_success(zone_id: StringName, reason: StringName = &"noop") -> RefCounted:
	var result: RefCounted = ZoneMoveResultScript.new()
	var revision := int(_store.state.revision)
	result.setup_zones(zone_id, zone_id)
	result.succeed(revision, revision)
	result.message = "无待移动的牌（%s）" % String(reason)
	return result


## 弃牌堆重洗入主牌堆（A v1.6 3.0.2 第 3 条）。
## 只在没有可摸的主牌堆牌时重洗；已指定给当前牌效的牌保持在原区。
func reshuffle_discard_into_main_deck(reason: StringName = &"reshuffle", reserved: Array = []) -> RefCounted:
	var result: RefCounted = ZoneMoveResultScript.new()
	result.setup_zones(ZoneIds.DISCARD_PILE, ZoneIds.MAIN_DECK)
	var revision := int(_store.state.revision)
	var deck: RefCounted = _store.zone(ZoneIds.MAIN_DECK)
	var discard: RefCounted = _store.zone(ZoneIds.DISCARD_PILE)
	if deck == null or discard == null:
		result.fail(ZoneMoveResultScript.ERROR_INVALID_ARGUMENT, "主牌堆或弃牌堆区域不存在", revision)
		return result
	if deck.size() > 0 and (reserved.is_empty() or not deck.card_ids.all(func(id: int): return reserved.has(id))):
		result.fail(
			ZoneMoveResultScript.ERROR_INVALID_ARGUMENT,
			"主牌堆非空（%d 张）：规范只在主牌堆为空且仍需摸牌时重洗弃牌堆" % deck.size(),
			revision
		)
		return result

	var discard_before: int = discard.size()
	var available: Array[int] = discard.card_ids_copy()
	if not reserved.is_empty():
		available.assign(available.filter(func(id: int): return not reserved.has(id)))
	if available.is_empty():
		# 两堆皆空：没有可重洗的牌（不报错，照常记录日志）。
		_journal.append(EventJournalScript.EVENT_SHUFFLE, {
			"discard_before": discard_before,
			"deck_after": deck.size(),
			"moved": 0,
			"skipped": true,
			"reason": String(reason),
		})
		result.succeed(revision, revision)
		return result

	var shuffled: Array[int] = _rng.shuffled_ints(available)
	var plan: RefCounted = ZoneMovePlanScript.new()
	plan.source_zone_id = ZoneIds.DISCARD_PILE
	plan.target_zone_id = ZoneIds.MAIN_DECK
	plan.moved_card_ids = shuffled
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
func draw_cards(seat_id: int, count: int, reason: StringName = &"draw", reserved: Array = []) -> RefCounted:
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

	var effect_host: RefCounted = _effect_host_ref.get_ref() if _effect_host_ref != null else null
	if count > 0 and effect_host != null and effect_host.fengjiuge.bonus_draw_available(effect_host, seat_id, reason):
		var stock: int = _store.zone_size(ZoneIds.MAIN_DECK) + _store.zone_size(ZoneIds.DISCARD_PILE)
		# 命歌在原摸牌前结算。牌不足时优先保留原摸牌数量。
		var bonus_count := mini(count, maxi(0, stock - count))
		if bonus_count > 0:
			draw_cards(seat_id, bonus_count, effect_host.fengjiuge.DOUBLE_GAIN)
	var remaining := count
	var deck: RefCounted = _store.zone(ZoneIds.MAIN_DECK)
	while remaining > 0:
		var batch := _draw_candidates(deck, remaining, reserved)
		if batch.is_empty():
			var reshuffle := reshuffle_discard_into_main_deck(&"auto_reshuffle_before_draw", reserved)
			if not reshuffle.ok:
				result.ok = false
				result.error_code = reshuffle.error_code
				result.message = reshuffle.message
				break
			if reshuffle.moved_card_ids.size() > 0:
				result.reshuffle_count += 1
				batch = _draw_candidates(deck, remaining, reserved)
		if batch.is_empty():
			# 主牌堆与弃牌堆同时为空：摸牌不产生牌，不报错（A 3.0.2 第 4 条 / DK-06）。
			result.empty_draw_count += remaining
			_journal.append(EventJournalScript.EVENT_DRAW_EMPTY, {
				"seat_id": seat_id,
				"requested": remaining,
				"reason": String(reason),
			})
			break

		var request := make_request(ZoneIds.MAIN_DECK, player.hand_zone_id, batch, reason)
		request.actor_seat_id = seat_id
		var move := move_cards(request, true)
		if not move.ok:
			result.ok = false
			result.error_code = move.error_code
			result.message = move.message
			break
		for card_id in move.moved_card_ids:
			result.drawn_card_ids.append(card_id)
		remaining -= batch.size()

	# 跨洗牌的多次移动仍是同一次摸牌。摸完再弃置，避免提前消耗宙离或把刚弃的牌洗回。
	if effect_host != null:
		effect_host.honglian.after_gain(effect_host, _store.zone(player.hand_zone_id), result.drawn_card_ids)
	result.revision_after = int(_store.state.revision)
	if not result.ok: return result
	_journal.append(EventJournalScript.EVENT_CARDS_DRAWN, {
		"seat_id": seat_id,
		"requested": count,
		"count": result.drawn_card_ids.size(),
		"card_ids": Array(result.drawn_card_ids),
		"reshuffle_count": result.reshuffle_count,
		"empty_draw_count": result.empty_draw_count,
		"reason": String(reason),
	})
	if effect_host != null:
		effect_host.fengjiuge.note_gain(effect_host, seat_id, result.drawn_card_ids.size())
		if not result.drawn_card_ids.is_empty() and reason != &"starting_hand":
			effect_host.wushuai.gain(effect_host, seat_id, 10)
		result.revision_after = int(_store.state.revision)
	return result


func _draw_candidates(deck: RefCounted, count: int, reserved: Array) -> Array[int]:
	var cards: Array[int] = deck.peek_top(count + reserved.size())
	if not reserved.is_empty():
		cards.assign(cards.filter(func(id: int): return not reserved.has(id)))
	return cards.slice(0, count)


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


## 某实体牌在其所属席位装备区中「实际占据」的装备位（CardEnums.EquipSlot）。
## 依据：A v1.8 2.4（装备区武器/防具/加一马/减一马各限 1 张）、2.5（同类型顶替）、
##       3.6.2 TR-15（「是否为装备牌」与「是否位于装备区」必须分开判断）。
##
## 与 equip_slot_of 的区别：本接口要求实体牌当前确实位于某个装备区，
## 因此可用于「按区域推导实际槽位」；实体牌不存在、不在装备区、或定义无有效装备位时返回 NOT_APPLICABLE。
## 实时由「定义 + 当前所在区域」推导，不读取也不写任何缓存。
func equipment_real_slot_of(card_id: int) -> int:
	var instance: RefCounted = _store.card(card_id)
	if instance == null:
		return CardEnums.EquipSlot.NOT_APPLICABLE
	var zone: RefCounted = _store.zone(instance.current_zone_id)
	if zone == null or zone.kind != CardEnums.ZoneKind.EQUIPMENT:
		return CardEnums.EquipSlot.NOT_APPLICABLE
	if not zone.has_card(card_id):
		return CardEnums.EquipSlot.NOT_APPLICABLE
	return _catalog.equip_slot_of(instance.definition_id)


## 某角色的判定区是否已有同名（同一定义 ID）的延时锦囊。
## 依据：A v1.8 2.6 合法性校验清单「判定区限制：同一角色的判定区不能有 2 张同名延时锦囊」、
##       2.13 第 7 问（不能放置同名延时锦囊）。只读查询：不改变判定区，也不判定是否合法目标。
func judgment_has_same_definition(seat_id: int, definition_id: StringName) -> bool:
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		return false
	for card_id in cards_in(player.judgment_zone_id):
		var instance: RefCounted = _store.card(card_id)
		if instance != null and instance.definition_id == definition_id:
			return true
	return false


## 某角色四个角色区域（手牌、装备区、宝物区、判定区）的全部实体牌，带区域归属。
## 依据：A v1.8 2.4（角色区域=手牌/装备区/宝物区/判定区）、3.6.2 TR-07（「该角色的牌」含宝物区）。
##
## 返回 Array[Dictionary]，元素键固定为 card_id（int）/ zone_id（StringName）/ zone_kind（CardEnums.ZoneKind），
## 按 card_id 升序。调用方据 zone_kind 区分可见性：手牌随机、装备区/宝物区/判定区可见
## （A v1.8 2.4 区域可见性表；B v1.2 第 5 章观察投影）。席位不存在时返回空数组。
func all_character_cards(seat_id: int) -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		return empty
	var result: Array[Dictionary] = []
	for zone_id in player.character_zone_ids():
		var zone: RefCounted = _store.zone(zone_id)
		if zone == null:
			continue
		for card_id in cards_in(zone_id):
			result.append({
				"card_id": int(card_id),
				"zone_id": zone_id,
				"zone_kind": int(zone.kind),
			})
	result.sort_custom(func(a, b): return int(a["card_id"]) < int(b["card_id"]))
	return result


## 某席位装备区中某个装备位上占用的实体牌；空槽返回 -1。
## 依据：A v1.8 2.5（同类型装备只能有 1 张）。这是 _slot_occupant 的公开只读入口，
## 内部校验与顶替逻辑继续复用同一实现（避免同一查询出现两份判定）。
func strip_equipment_slot(seat_id: int, slot: int) -> int:
	var player: RefCounted = _store.player(seat_id)
	if player == null:
		return -1
	var equipment: RefCounted = _store.zone(player.equipment_zone_id)
	if equipment == null:
		return -1
	return _slot_occupant(equipment, slot)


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


## 池操作的校验（F4-A / B v1.3.2 15.5 DEF-02）。返回空串表示合法。
## 处理区不能据区域 ID 自动推断池成员：必须同时满足「成员属于本池、当前区域为 processing、
## 实体标签等于 pool_id」；候选生成、最终答复与清池共用本校验。
func _pool_problem(
	request: RefCounted,
	source: RefCounted,
	target: RefCounted,
	moved: Array
) -> String:
	var pool_id: int = int(request.transient_pool_id)
	var mode := String(request.transient_pool_mode)
	if pool_id <= 0 or mode == "":
		return ""
	if source == null or target == null:
		return ""
	var processing_id: StringName = ZoneIds.PROCESSING
	if mode == "create":
		if source.zone_id != ZoneIds.MAIN_DECK or target.zone_id != processing_id:
			return "池创建必须由主牌堆亮出到处理区（B 15.5）"
		if Array(request.pool_initial_card_ids).size() != moved.size():
			return "池创建的初始成员与本次亮出的牌不一致（B 15.5）"
		return ""
	if mode not in ["take", "clear", "extend"]:
		return "未知的池操作模式：%s" % mode
	var pool: RefCounted = _store.state.transient_pool(pool_id)
	if pool == null:
		return "专属池不存在：%d（禁止扫描 processing 推断成员）" % pool_id
	if bool(pool.closed):
		return "专属池已关闭：%d" % pool_id
	if mode == "extend":
		if source.zone_id != ZoneIds.MAIN_DECK or target.zone_id != processing_id:
			return "池续亮只允许主牌堆到处理区"
		if pool.initial_card_ids.size() != pool.remaining_card_ids.size() or pool.owner_frame_id != request.pool_owner_frame_id or pool.source_card_id != request.pool_source_card_id or pool.source_seat_id != request.pool_source_seat_id or pool.scope_id != request.pool_scope_id:
			return "池续亮只能用于同一未开始取牌的创建过程"
		if request.pool_initial_card_ids.size() != moved.size(): return "池续亮成员与移动不一致"
		for instance in moved:
			if pool.initial_card_ids.has(instance.instance_id) or instance.transient_pool_id != 0 or not request.pool_initial_card_ids.has(instance.instance_id): return "池续亮成员重复或标签不一致"
		return ""
	if source.zone_id != processing_id:
		return "池成员只能从处理区移出：来源 %s" % String(source.zone_id)
	if mode == "take" and target.kind != CardEnums.ZoneKind.HAND:
		return "取牌的目标必须是手牌区：%s" % String(target.zone_id)
	if mode == "clear" and target.zone_id != ZoneIds.DISCARD_PILE:
		return "清池的目标必须是弃牌堆：%s" % String(target.zone_id)
	for instance in moved:
		var card_id: int = int(instance.instance_id)
		if not pool.has_member(card_id):
			return "实体牌 %d 不是池 %d 的剩余成员（B 15.5）" % [card_id, pool_id]
		if int(instance.transient_pool_id) != pool_id:
			return "实体牌 %d 的池标签 %d 与池 %d 不一致（B 15.5）" % [
				card_id, int(instance.transient_pool_id), pool_id,
			]
		if instance.current_zone_id != processing_id:
			return "池成员 %d 当前不在处理区：%s" % [card_id, String(instance.current_zone_id)]
	return ""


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
