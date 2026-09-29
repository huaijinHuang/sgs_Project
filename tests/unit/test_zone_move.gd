## F1 单元测试：统一区域移动接口与原子性。
##
## 覆盖：A v1.6 2.4（一牌一区）、2.5（装备同类型顶替，旧装备进弃牌堆）、
##       3.0.4 DK-02；B v1.0 第 5 章 move_cards、第 6 章第 2 条（失败不留部分修改）；
##       附录 E 的 U-10 与 U-15 相关项。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ZoneMoveResultScript = preload("res://src/rules/zones/zone_move_result.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_zone_move")
	_test_single_move(ctx)
	_test_batch_move_preserves_order(ctx)
	_test_move_to_hand(ctx)
	_test_unknown_source_zone(ctx)
	_test_unknown_target_zone(ctx)
	_test_card_not_in_source(ctx)
	_test_duplicate_card_in_request(ctx)
	_test_same_zone(ctx)
	_test_empty_request(ctx)
	_test_unknown_card(ctx)
	_test_no_partial_modification(ctx)
	_test_equipment_slot_occupied(ctx)
	_test_equipment_replacement(ctx)


## 合法单张移动：两侧区域与实体记录一致。
func _test_single_move(ctx: RefCounted) -> void:
	ctx.begin_test("合法单张移动后两侧区域与实体记录一致")
	var session := Fixture.new_test_session()
	ctx.check(session.ready, "测试会话应建立成功：%s" % session.setup_error)
	if not session.ready:
		ctx.end_test()
		return
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 160, "开局主牌堆应为 160 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "开局弃牌堆应为 0 张")
	var card_id: int = session.zones.cards_in(ZoneIds.MAIN_DECK)[0]
	var revision_before: int = session.state.revision
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, [card_id], &"f1_test")
	)
	ctx.expect_ok(result, "主牌堆→弃牌堆单张移动")
	ctx.eq(result.moved_card_ids.size(), 1, "应移动 1 张")
	if not result.moved_card_ids.is_empty():
		ctx.eq(result.moved_card_ids[0], card_id, "应移动指定的实体牌")
	ctx.eq(session.state.revision, revision_before + 1, "成功提交后修订号应 +1")
	ctx.check(not session.zones.cards_in(ZoneIds.MAIN_DECK).has(card_id), "来源区域不应再含该牌")
	ctx.check(session.zones.cards_in(ZoneIds.DISCARD_PILE).has(card_id), "目标区域应含该牌")
	ctx.eq(
		String(session.store.card(card_id).current_zone_id), String(ZoneIds.DISCARD_PILE),
		"实体牌记录的当前区域应同步"
	)
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 159, "主牌堆应剩 159 张")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 1, "弃牌堆应为 1 张")
	ctx.check(
		session.zones.collect_invariant_violations().is_empty(),
		"移动后一牌一区不变量应成立"
	)
	ctx.end_test()


## 合法批量移动：顺序保持，两侧一致。
func _test_batch_move_preserves_order(ctx: RefCounted) -> void:
	ctx.begin_test("合法批量移动保持顺序且两侧一致")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "合法批量移动保持顺序且两侧一致"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var batch: Array = [deck_ids[0], deck_ids[1], deck_ids[2]]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, batch, &"f1_test")
	)
	ctx.expect_ok(result, "批量移动 3 张")
	ctx.eq_int_array(result.moved_card_ids, batch, "移动结果顺序应与请求顺序一致")
	ctx.eq_int_array(
		session.zones.cards_in(ZoneIds.DISCARD_PILE), batch, "弃牌堆内容与顺序应与请求一致"
	)
	ctx.eq(session.zones.cards_in(ZoneIds.MAIN_DECK).size(), 157, "主牌堆应剩 157 张")
	for card_id in batch:
		ctx.eq(
			String(session.store.card(card_id).current_zone_id), String(ZoneIds.DISCARD_PILE),
			"实体牌 %d 的当前区域应同步" % card_id
		)
	ctx.end_test()


## 主牌堆 → 手牌。
func _test_move_to_hand(ctx: RefCounted) -> void:
	ctx.begin_test("主牌堆→手牌移动后手牌数正确")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "主牌堆→手牌移动后手牌数正确"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var batch: Array = [deck_ids[0], deck_ids[1]]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.hand(2), batch, &"f1_test")
	)
	ctx.expect_ok(result, "主牌堆→手牌")
	ctx.eq(session.zones.hand_count(2), 2, "席位 2 的手牌数应为 2")
	ctx.eq(session.zones.hand_count(1), 0, "席位 1 的手牌数应为 0")
	ctx.end_test()


## 非法来源区域。
func _test_unknown_source_zone(ctx: RefCounted) -> void:
	ctx.begin_test("非法来源区域被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "非法来源区域被拒绝"):
		ctx.end_test()
		return
	var card_id: int = session.zones.cards_in(ZoneIds.MAIN_DECK)[0]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(&"zone:not_exist", ZoneIds.DISCARD_PILE, [card_id], &"f1_test")
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_UNKNOWN_SOURCE_ZONE, "来源区域不存在")
	ctx.end_test()


## 非法目标区域。
func _test_unknown_target_zone(ctx: RefCounted) -> void:
	ctx.begin_test("非法目标区域被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "非法目标区域被拒绝"):
		ctx.end_test()
		return
	var card_id: int = session.zones.cards_in(ZoneIds.MAIN_DECK)[0]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, &"zone:not_exist", [card_id], &"f1_test")
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_UNKNOWN_TARGET_ZONE, "目标区域不存在")
	ctx.end_test()


## 牌不在来源区域。
func _test_card_not_in_source(ctx: RefCounted) -> void:
	ctx.begin_test("实体牌不在来源区域时被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "实体牌不在来源区域时被拒绝"):
		ctx.end_test()
		return
	var card_id: int = session.zones.cards_in(ZoneIds.MAIN_DECK)[0]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.DISCARD_PILE, ZoneIds.hand(1), [card_id], &"f1_test")
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_CARD_NOT_IN_SOURCE, "实体牌不在声明的来源区域")
	ctx.end_test()


## 同一请求内重复指定同一张牌（重复移动请求）。
func _test_duplicate_card_in_request(ctx: RefCounted) -> void:
	ctx.begin_test("同一请求内重复指定实体牌时被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "同一请求内重复指定实体牌时被拒绝"):
		ctx.end_test()
		return
	var card_id: int = session.zones.cards_in(ZoneIds.MAIN_DECK)[0]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, [card_id, card_id], &"f1_test"
		)
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_DUPLICATE_CARD_ID, "重复移动请求")
	ctx.end_test()


## 来源与目标相同。
func _test_same_zone(ctx: RefCounted) -> void:
	ctx.begin_test("来源与目标区域相同时被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "来源与目标区域相同时被拒绝"):
		ctx.end_test()
		return
	var card_id: int = session.zones.cards_in(ZoneIds.MAIN_DECK)[0]
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.MAIN_DECK, [card_id], &"f1_test"
		)
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_SAME_ZONE, "来源与目标相同")
	ctx.end_test()


## 空请求。
func _test_empty_request(ctx: RefCounted) -> void:
	ctx.begin_test("空移动请求被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "空移动请求被拒绝"):
		ctx.end_test()
		return
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, [], &"f1_test")
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_EMPTY_REQUEST, "未指定任何实体牌")
	ctx.end_test()


## 不存在的实体牌。
func _test_unknown_card(ctx: RefCounted) -> void:
	ctx.begin_test("不存在的实体牌被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "不存在的实体牌被拒绝"):
		ctx.end_test()
		return
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, [999999], &"f1_test"
		)
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_UNKNOWN_CARD, "实体牌不存在")
	ctx.end_test()


## 批量请求中有一张非法时，整体拒绝且状态不发生任何修改。
func _test_no_partial_modification(ctx: RefCounted) -> void:
	ctx.begin_test("批量请求含非法项时整体拒绝且不留下部分修改")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "批量请求含非法项时整体拒绝且不留下部分修改"):
		ctx.end_test()
		return
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var valid_card: int = deck_ids[0]
	var signature_before: String = session.state_signature()
	var revision_before: int = session.state.revision
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, [valid_card, 999999], &"f1_test"
		)
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_UNKNOWN_CARD, "批量请求含不存在的实体牌")
	ctx.eq(session.state.revision, revision_before, "失败不得改变修订号")
	ctx.eq(session.state_signature(), signature_before, "失败不得改变任何区域、实体记录或日志")
	ctx.check(
		session.zones.cards_in(ZoneIds.MAIN_DECK).has(valid_card),
		"合法牌也必须留在原区域（整体拒绝）"
	)
	ctx.check(
		session.zones.cards_in(ZoneIds.DISCARD_PILE).is_empty(),
		"目标区域不得出现任何部分移动的牌"
	)
	ctx.end_test()


## 装备位已占用且未允许顶替时被拒绝（U-10 的前置约束）。
func _test_equipment_slot_occupied(ctx: RefCounted) -> void:
	ctx.begin_test("装备位已占用且未允许顶替时被拒绝")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "装备位已占用且未允许顶替时被拒绝"):
		ctx.end_test()
		return
	var weapons: Array = Fixture.instance_ids_by_definition(session.deck_instances, &"zhugeliannu")
	ctx.eq(weapons.size(), 2, "诸葛连弩应有 2 张（梅花A、方块A）")
	if weapons.size() < 2:
		ctx.end_test()
		return
	var equip_zone := ZoneIds.equipment(1)
	var first: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, equip_zone, [weapons[0]], &"equip")
	)
	ctx.expect_ok(first, "置入第一张武器")
	var signature_before: String = session.state_signature()
	var second: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, equip_zone, [weapons[1]], &"equip")
	)
	ctx.expect_fail(second, ZoneMoveResultScript.ERROR_CAPACITY_FULL, "同槽位第二张武器")
	ctx.eq(session.state_signature(), signature_before, "被拒的装备操作不得改变状态")
	ctx.end_test()


## 装备同类型顶替：旧装备进入弃牌堆（A 2.5 / U-10）。
func _test_equipment_replacement(ctx: RefCounted) -> void:
	ctx.begin_test("装备同类型顶替时旧装备进入弃牌堆")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "装备同类型顶替时旧装备进入弃牌堆"):
		ctx.end_test()
		return
	var weapons: Array = Fixture.instance_ids_by_definition(session.deck_instances, &"zhugeliannu")
	if weapons.size() < 2:
		ctx.check(false, "需要两张同槽位武器用于顶替测试")
		ctx.end_test()
		return
	var equip_zone := ZoneIds.equipment(1)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, equip_zone, [weapons[0]], &"equip")
		),
		"置入第一张武器"
	)
	var replaced: RefCounted = session.zones.move_cards(
		session.zones.make_request(ZoneIds.MAIN_DECK, equip_zone, [weapons[1]], &"equip", true)
	)
	ctx.expect_ok(replaced, "允许顶替时应成功")
	ctx.eq_int_array(replaced.displaced_card_ids, [weapons[0]], "被顶替的牌应为第一张武器")
	ctx.check(
		session.zones.cards_in(ZoneIds.DISCARD_PILE).has(weapons[0]),
		"被顶替的装备应进入弃牌堆"
	)
	ctx.eq(session.zones.equipment_count(1), 1, "装备区应只剩 1 张")
	ctx.eq(
		String(session.store.card(weapons[1]).current_zone_id), String(equip_zone),
		"新装备的当前区域应为装备区"
	)
	ctx.eq(
		String(session.store.card(weapons[0]).current_zone_id), String(ZoneIds.DISCARD_PILE),
		"被顶替装备的当前区域应为弃牌堆"
	)
	ctx.check(
		session.zones.collect_invariant_violations().is_empty(),
		"顶替后不变量应成立"
	)
	ctx.end_test()
