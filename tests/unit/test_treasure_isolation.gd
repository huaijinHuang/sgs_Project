## F1 单元测试：宝物区与装备区的类型隔离与容量规则。
##
## 覆盖：A v1.6 3.6.2 的 TR-01/TR-02/TR-03/TR-05/TR-07/TR-09/TR-18、3.6.5 的 TR-13；
##       附录 E 的 U-11、U-12、U-13、U-16。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ZoneMoveResultScript = preload("res://src/rules/zones/zone_move_result.gd")
const GameSessionScript = preload("res://src/rules/state/game_session.gd")
const Fixture = preload("res://tests/fixtures/f1_fixture.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_treasure_isolation")
	_test_equipment_into_treasure_refused(ctx)
	_test_treasure_into_equipment_refused(ctx)
	_test_treasure_no_capacity_limit(ctx)
	_test_treasure_hand_counting(ctx)
	_test_equipment_four_slots(ctx)
	_test_judgment_zone_type(ctx)
	_test_zone_isolation(ctx)


## U-11 / TR-01：装备牌不得置入宝物区。
func _test_equipment_into_treasure_refused(ctx: RefCounted) -> void:
	ctx.begin_test("装备牌置入宝物区被拒绝（TR-01 / U-11）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "装备牌置入宝物区被拒绝（TR-01 / U-11）"):
		ctx.end_test()
		return
	var weapon_ids: Array = Fixture.instance_ids_by_slot(
		session.deck_instances, session.catalog, CardEnums.EquipSlot.WEAPON
	)
	ctx.check(weapon_ids.size() > 0, "基础牌堆应含武器")
	if weapon_ids.is_empty():
		ctx.end_test()
		return
	var signature_before: String = session.state_signature()
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, ZoneIds.treasure(1), [weapon_ids[0]], &"f1_test"
		)
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_TYPE_NOT_ALLOWED, "装备牌→宝物区")
	ctx.eq(session.zones.treasure_count(1), 0, "宝物区应仍为空")
	ctx.eq(session.state_signature(), signature_before, "被拒操作不得改变状态")
	ctx.end_test()


## U-12 / TR-02：宝物牌不得置入装备区。
func _test_treasure_into_equipment_refused(ctx: RefCounted) -> void:
	ctx.begin_test("宝物牌置入装备区被拒绝（TR-02 / U-12）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "宝物牌置入装备区被拒绝（TR-02 / U-12）"):
		ctx.end_test()
		return
	var treasure_ids: Array = test_treasure_ids(session)
	ctx.check(treasure_ids.size() > 0, "应存在测试宝物数据")
	if treasure_ids.is_empty():
		ctx.end_test()
		return
	var signature_before: String = session.state_signature()
	var result: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.out_of_game(GameSessionScript.TEST_OUT_OF_GAME_SOURCE),
			ZoneIds.equipment(1),
			[treasure_ids[0]],
			&"f1_test"
		)
	)
	ctx.expect_fail(result, ZoneMoveResultScript.ERROR_TYPE_NOT_ALLOWED, "宝物牌→装备区")
	ctx.eq(session.zones.equipment_count(1), 0, "装备区应仍为空")
	ctx.eq(session.state_signature(), signature_before, "被拒操作不得改变状态")
	ctx.end_test()


## TR-05 / U-13：宝物区没有数量上限，置入新宝物不顶替、不移除已有宝物。
func _test_treasure_no_capacity_limit(ctx: RefCounted) -> void:
	ctx.begin_test("宝物区无容量上限，叠加多张不顶替（TR-05 / U-13）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "宝物区无容量上限，叠加多张不顶替（TR-05 / U-13）"):
		ctx.end_test()
		return
	var treasure_ids: Array = test_treasure_ids(session)
	ctx.eq(treasure_ids.size(), 5, "测试宝物应为 5 张")
	var source := ZoneIds.out_of_game(GameSessionScript.TEST_OUT_OF_GAME_SOURCE)
	for card_id in treasure_ids:
		ctx.expect_ok(
			session.zones.move_cards(
				session.zones.make_request(source, ZoneIds.hand(1), [card_id], &"gain_treasure")
			),
			"宝物从场外牌堆进入手牌"
		)
	for card_id in treasure_ids:
		ctx.expect_ok(
			session.zones.move_cards(
				session.zones.make_request(
					ZoneIds.hand(1), ZoneIds.treasure(1), [card_id], &"place_treasure"
				)
			),
			"手牌宝物置入宝物区"
		)
	ctx.eq(session.zones.treasure_count(1), 5, "宝物区应保留全部 5 张")
	ctx.eq(session.zones.equipment_count(1), 0, "宝物不占用装备区槽位")
	ctx.eq(session.zones.cards_in(ZoneIds.DISCARD_PILE).size(), 0, "置入宝物不得产生弃牌")
	ctx.eq_int_array(
		session.zones.cards_in(ZoneIds.treasure(1)), treasure_ids, "宝物区次序应为置入顺序"
	)
	ctx.check(
		session.zones.collect_invariant_violations().is_empty(), "叠加后不变量应成立"
	)
	ctx.end_test()


## TR-09 / TR-18 / U-16：手牌区宝物计入手牌数，置入宝物区后不再计入，并可作为弃牌候选。
func _test_treasure_hand_counting(ctx: RefCounted) -> void:
	ctx.begin_test("手牌区宝物计入手牌数并可被弃置（TR-09 / TR-18 / U-16）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "手牌区宝物计入手牌数并可被弃置（TR-09 / TR-18 / U-16）"):
		ctx.end_test()
		return
	var treasure_ids: Array = test_treasure_ids(session)
	var source := ZoneIds.out_of_game(GameSessionScript.TEST_OUT_OF_GAME_SOURCE)
	var deck_ids: Array = session.zones.cards_in(ZoneIds.MAIN_DECK)
	var normal_cards: Array = [deck_ids[0], deck_ids[1]]
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, ZoneIds.hand(1), normal_cards, &"f1_test")
		),
		"两张普通牌进入手牌"
	)
	var treasures_to_hand: Array = [treasure_ids[0], treasure_ids[1]]
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(source, ZoneIds.hand(1), treasures_to_hand, &"f1_test")
		),
		"两张宝物进入手牌"
	)
	ctx.eq(session.zones.hand_count(1), 4, "手牌数应包含手牌区的宝物牌")
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.hand(1), ZoneIds.treasure(1), [treasure_ids[0]], &"place_treasure"
			)
		),
		"手牌宝物置入宝物区"
	)
	ctx.eq(session.zones.hand_count(1), 3, "置入宝物区后该牌不再计入手牌数")
	ctx.eq(session.zones.treasure_count(1), 1, "宝物区应有 1 张")
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.hand(1), ZoneIds.DISCARD_PILE, [treasure_ids[1]], &"f1_test"
			)
		),
		"手牌区的宝物牌可以作为弃牌候选人"
	)
	ctx.eq(session.zones.hand_count(1), 2, "弃置一张宝物后手牌数应为 2")
	ctx.check(
		session.zones.cards_in(ZoneIds.DISCARD_PILE).has(treasure_ids[1]),
		"被弃置的宝物应进入弃牌堆"
	)
	ctx.end_test()


## 装备区保留四个槽位（B 第 4 章 / A 2.4）。
func _test_equipment_four_slots(ctx: RefCounted) -> void:
	ctx.begin_test("装备区四个槽位各限一张")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "装备区四个槽位各限一张"):
		ctx.end_test()
		return
	var catalog: RefCounted = session.catalog
	var deck: Array = session.deck_instances
	var weapon_ids: Array = Fixture.instance_ids_by_slot(deck, catalog, CardEnums.EquipSlot.WEAPON)
	var armor_ids: Array = Fixture.instance_ids_by_slot(deck, catalog, CardEnums.EquipSlot.ARMOR)
	var plus_ids: Array = Fixture.instance_ids_by_slot(deck, catalog, CardEnums.EquipSlot.MOUNT_PLUS)
	var minus_ids: Array = Fixture.instance_ids_by_slot(deck, catalog, CardEnums.EquipSlot.MOUNT_MINUS)
	ctx.check(
		weapon_ids.size() > 1 and armor_ids.size() > 0 and plus_ids.size() > 0 and minus_ids.size() > 0,
		"基础牌堆应含四个槽位各自的牌"
	)
	if weapon_ids.size() < 2 or armor_ids.is_empty() or plus_ids.is_empty() or minus_ids.is_empty():
		ctx.end_test()
		return
	var equip_zone := ZoneIds.equipment(1)
	var four: Array = [weapon_ids[0], armor_ids[0], plus_ids[0], minus_ids[0]]
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, equip_zone, four, &"equip")
		),
		"四个槽位各置入一张"
	)
	ctx.eq(session.zones.equipment_count(1), 4, "装备区应有 4 张")
	var fifth: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, equip_zone, [weapon_ids[1]], &"equip"
		)
	)
	ctx.expect_fail(fifth, ZoneMoveResultScript.ERROR_CAPACITY_FULL, "武器槽位已占用")
	ctx.check(
		session.zones.collect_invariant_violations().is_empty(), "装备区不变量应成立"
	)
	ctx.end_test()


## 判定区只接受延时锦囊（A 2.4）。
func _test_judgment_zone_type(ctx: RefCounted) -> void:
	ctx.begin_test("判定区只接受延时锦囊")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "判定区只接受延时锦囊"):
		ctx.end_test()
		return
	var instant_ids: Array = Fixture.instance_ids_by_definition(
		session.deck_instances, &"wuzhongshengyou"
	)
	var delayed_ids: Array = Fixture.instance_ids_by_definition(session.deck_instances, &"lebusishu")
	ctx.check(instant_ids.size() > 0 and delayed_ids.size() > 0, "应存在普通锦囊与延时锦囊")
	if instant_ids.is_empty() or delayed_ids.is_empty():
		ctx.end_test()
		return
	var judgment_zone := ZoneIds.judgment(1)
	var refused: RefCounted = session.zones.move_cards(
		session.zones.make_request(
			ZoneIds.MAIN_DECK, judgment_zone, [instant_ids[0]], &"f1_test"
		)
	)
	ctx.expect_fail(refused, ZoneMoveResultScript.ERROR_TYPE_NOT_ALLOWED, "普通锦囊→判定区")
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.MAIN_DECK, judgment_zone, [delayed_ids[0]], &"place_delayed"
			)
		),
		"延时锦囊→判定区"
	)
	ctx.eq(session.zones.cards_in(judgment_zone).size(), 1, "判定区应有 1 张延时锦囊")
	ctx.end_test()


## TR-03 / TR-04：类型与区域双重隔离，宝物不影响装备区。
func _test_zone_isolation(ctx: RefCounted) -> void:
	ctx.begin_test("宝物区与装备区互不影响（TR-03 / TR-04）")
	var session := Fixture.new_test_session()
	if not Fixture.require_ready(session, ctx, "宝物区与装备区互不影响（TR-03 / TR-04）"):
		ctx.end_test()
		return
	var treasure_ids: Array = test_treasure_ids(session)
	var equip_zone := ZoneIds.equipment(1)
	var weapon_ids: Array = Fixture.instance_ids_by_slot(
		session.deck_instances, session.catalog, CardEnums.EquipSlot.WEAPON
	)
	if treasure_ids.is_empty() or weapon_ids.is_empty():
		ctx.check(false, "缺少测试宝物或武器，无法进行区域隔离测试")
		ctx.end_test()
		return
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(ZoneIds.MAIN_DECK, equip_zone, [weapon_ids[0]], &"equip")
		),
		"先装备一张武器"
	)
	var equipment_before: Array = session.zones.cards_in(equip_zone)
	ctx.expect_ok(
		session.zones.move_cards(
			session.zones.make_request(
				ZoneIds.out_of_game(GameSessionScript.TEST_OUT_OF_GAME_SOURCE),
				ZoneIds.treasure(1),
				[treasure_ids[0]],
				&"place_treasure"
			)
		),
		"置入一张宝物"
	)
	ctx.eq_int_array(
		session.zones.cards_in(equip_zone), equipment_before, "宝物置入不得改变装备区内容"
	)
	ctx.eq(
		session.zones.equip_slot_of(treasure_ids[0]), CardEnums.EquipSlot.NOT_APPLICABLE,
		"宝物牌没有装备位"
	)
	ctx.eq(session.zones.treasure_count(1), 1, "宝物区应有 1 张")
	ctx.eq(session.zones.equipment_count(1), 1, "装备区仍应为 1 张")
	ctx.end_test()


## 测试宝物的实体牌 ID 列表。
func test_treasure_ids(session: RefCounted) -> Array:
	var result: Array = []
	for instance in session.test_instances:
		result.append(instance.instance_id)
	return result
