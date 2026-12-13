## F3 装备牌测试（22 个装备牌名）—— 正常置装与固定数值、同类型顶替边界、装备时机效果。
##
## 依据：A v1.8 3.5.1（武器 11：诸葛连弩／雌雄双股剑／青釭剑／寒冰剑／古锭刀／青龙偃月刀／
##       丈八蛇矛／贯石斧／方天画戟／朱雀羽扇／麒麟弓）、3.5.2（防具 4：八卦阵／藤甲／
##       仁王盾／白银狮子）、3.5.3（坐骑 7：的卢／绝影／爪黄飞电／骅骝／赤兔／大宛／紫骍）、
##       2.4／2.5（使用装备牌置入装备区，同类型顶替，旧装备进弃牌堆）、2.7（攻击范围与距离）、
##       3.6.2 TR-01／TR-02（类型与区域双重隔离）；B v1.2 第 7 章（装备时机）。
##
## 覆盖牌名（22 个装备牌名）：
##   正常（置入装备区 + 槽位／攻击范围／定义查询，EQUIPMENT_CASES 全表循环）：
##     zhugeliannu、cixiongshuanggujian、qinggangjian、hanbingjian、gudingdao、
##     qinglongyanyuedao、zhangbashemao、guanshifu、fangtianhuaji、zhuqueyushan、qilingong、
##     baguazhen、tengjia、renwangdun、baiyinshizi、dilu、jueying、zhuahuangfeidian、hualiu、
##     chitu、dawan、zixing
##   边界（同类型顶替把旧装备移入弃牌堆，仍为 22 个牌名全表循环）
##   时机效果：zhugeliannu（无次数限制）、gudingdao（无手牌加伤）、
##     guanshifu（弃两张牌令杀仍造成伤害）、qinglongyanyuedao（闪抵消后继续杀，见基本牌套件）、
##     cixiongshuanggujian（异性别目标二选一）、baguazhen（判定红色视为闪）、tengjia（免疫与火伤加 1）、
##     renwangdun（黑色杀无效）、baiyinshizi（防止多余伤害）、hanbingjian（防止伤害改为弃两张牌）、
##     qilingong（弃置目标一匹坐骑）
##   时机效果：已实现并由用例断言的有 zhugeliannu／gudingdao／guanshifu／qinglongyanyuedao／
##     cixiongshuanggujian／baguazhen／tengjia／renwangdun／baiyinshizi／hanbingjian／qilingong
##     与青釭剑（_test_qinggangjian_ignores_armor）；方天画戟的「最后一张手牌杀追加至多两个
##     合法目标」已由 `_test_fangtian_last_hand_card_extra_targets` 与
##     `_test_fangtian_slash_class_and_limits` 直接断言（含火杀／雷杀与 +2 上限），
##     F4 才实施的「声明阶段主动选择 1～3 个目标」仍按 P-008 待确认（GAP-F3-008）；
##     丈八蛇矛、朱雀羽扇的时机效果本批无对应断言，其牌名同样只覆盖置装与固定数值。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const ZoneMoveResultScript = preload("res://src/rules/zones/zone_move_result.gd")


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f3_equipment")
	_test_all_equipment_slots_and_ranges(ctx)
	_test_equipment_same_slot_replacement(ctx)
	_test_equipment_type_isolation(ctx)
	_test_use_equipment_from_hand_zhugeliannu(ctx)
	_test_renwangdun_black_and_red_slash(ctx)
	_test_tengjia_immunity_and_fire_bonus(ctx)
	_test_tengjia_multi_target_and_weapons(ctx)
	_test_baiyinshizi_excess_prevented(ctx)
	_test_gudingdao_bonus(ctx)
	_test_mounts_distance(ctx)
	_test_baguazhen_judgment(ctx)
	_test_guanshifu_force_damage(ctx)
	_test_cixiongshuanggujian_choice(ctx)
	_test_hanbingjian_and_qilingong_alternatives(ctx)
	_test_hanbingjian_discard_count(ctx)
	_test_qinggangjian_ignores_armor(ctx)
	_test_fangtian_last_hand_card_extra_targets(ctx)
	_test_fangtian_slash_class_and_limits(ctx)
	_test_cixiong_no_hand_forgery_path(ctx)
	_test_cixiong_discard_normal_path(ctx)


## 正常：22 张装备牌都能置入装备区，槽位与攻击范围与牌面数据一致（A 3.5 / 2.7）。
## 覆盖牌名：EQUIPMENT_CASES 全表 22 个装备牌名。
func _test_all_equipment_slots_and_ranges(ctx: RefCounted) -> void:
	ctx.begin_test("正常：22 张装备牌的槽位与攻击范围与数据一致（A 3.5 / 2.7）")
	var session: RefCounted = Fixture.new_session(7601)
	if not Fixture.require_ready(session, ctx, "装备全表用例"):
		ctx.end_test()
		return
	ctx.eq(Fixture.EQUIPMENT_CASES.size(), 22, "装备牌名应为 22 个（A 3.5 全量）")
	var seat_of_slot := {
		CardEnums.EquipSlot.WEAPON: 1,
		CardEnums.EquipSlot.ARMOR: 2,
		CardEnums.EquipSlot.MOUNT_PLUS: 3,
		CardEnums.EquipSlot.MOUNT_MINUS: 3,
	}
	for entry in Fixture.EQUIPMENT_CASES:
		var item: Dictionary = entry
		var card_id := int(item["instance_id"])
		var definition_id := StringName(str(item["definition_id"]))
		var slot := int(item["slot"])
		var seat_id := int(seat_of_slot[slot])
		ctx.check(session.catalog.has_definition(definition_id),
			"牌定义 %s 应存在于内容清单" % String(definition_id))
		ctx.eq(session.catalog.equip_slot_of(definition_id), slot,
			"%s 的装备位应与 A 3.5 一致" % String(definition_id))
		ctx.eq(session.catalog.attack_range_of(definition_id), int(item["range"]),
			"%s 的攻击范围应与 A 3.5 一致" % String(definition_id))
		var move: RefCounted = Fixture.place_equipment(session, seat_id, card_id)
		ctx.check(move.ok, "%s 应能置入装备区：%s" % [String(definition_id), move.message])
		ctx.eq(Fixture.equip_slot_of(session, card_id), slot,
			"%s 实际占据的装备位应与定义一致" % String(definition_id))
		if slot == CardEnums.EquipSlot.WEAPON:
			ctx.eq(String(session.kernel.rules_query().weapon_definition_id(seat_id)),
				String(definition_id), "当前武器应为刚置入的 %s" % String(definition_id))
			ctx.eq(Fixture.attack_range_of(session, seat_id), int(item["range"]),
				"席位攻击范围应等于当前武器的攻击范围（A 2.7）")
		elif slot == CardEnums.EquipSlot.ARMOR:
			ctx.eq(String(session.kernel.rules_query().armor_definition_id(seat_id)),
				String(definition_id), "当前防具应为刚置入的 %s" % String(definition_id))
		else:
			ctx.eq(session.kernel.rules_query().count_equipment_in_slot(seat_id, slot), 1,
				"坐骑位应恰有 1 张牌：%s" % String(definition_id))
	ctx.eq(Fixture.equipment_definitions(session, 1).size(), 1,
		"多次置入武器后席位 1 的装备区应只剩当前武器")
	ctx.end_test()


## 边界：同类型装备顶替旧装备，旧装备进入弃牌堆；最终每个槽位恰好一张（A 2.4 / 2.5）。
## 覆盖牌名：EQUIPMENT_CASES 全表 22 个装备牌名。
func _test_equipment_same_slot_replacement(ctx: RefCounted) -> void:
	ctx.begin_test("边界：同类型装备顶替，旧装备进弃牌堆（A 2.4 / 2.5）")
	var session: RefCounted = Fixture.new_session(7602)
	if not Fixture.require_ready(session, ctx, "装备顶替用例"):
		ctx.end_test()
		return
	var occupant := {}
	var displacement_count := 0
	for entry in Fixture.EQUIPMENT_CASES:
		var item: Dictionary = entry
		var card_id := int(item["instance_id"])
		var slot := int(item["slot"])
		var move: RefCounted = Fixture.place_equipment(session, 1, card_id)
		ctx.check(move.ok, "%s 置入装备区应成功" % str(item["definition_id"]))
		if occupant.has(slot):
			ctx.eq(str(move.displaced_card_ids), str([int(occupant[slot])]),
				"同类型顶替应把旧装备列为被顶替牌（%s）" % str(item["definition_id"]))
			ctx.eq(String(Fixture.zone_of(session, int(occupant[slot]))), "zone:discard_pile",
				"被顶替的旧装备应进入弃牌堆（A 2.5）")
			displacement_count += 1
		else:
			ctx.eq(move.displaced_card_ids.size(), 0,
				"空槽位不应产生顶替（%s）" % str(item["definition_id"]))
		occupant[slot] = card_id
	ctx.eq(displacement_count, 18, "22 张装备牌按槽位置入应产生 18 次顶替")
	var final_ids: Array = session.zones.cards_in(session.store.player(1).equipment_zone_id)
	ctx.eq(final_ids.size(), 4, "装备区应有四个槽位的四张牌")
	ctx.eq(Fixture.equipment_definitions(session, 1).size(), 4, "装备区定义数应为 4")
	ctx.end_test()


## 边界：类型与区域双重隔离（TR-01／TR-02）——宝物不能进装备区，装备不能进宝物区。
## 覆盖牌名：（装备大类整体边界；与宝物套件互为正反例）。
func _test_equipment_type_isolation(ctx: RefCounted) -> void:
	ctx.begin_test("边界：宝物不能进装备区、装备不能进宝物区（TR-01 / TR-02）")
	var session: RefCounted = Fixture.new_session(7603)
	if not Fixture.require_ready(session, ctx, "类型隔离用例"):
		ctx.end_test()
		return
	var player: RefCounted = session.store.player(1)
	var treasure_move: RefCounted = session.zones.move_cards(session.zones.make_request(
		Fixture.test_treasure_zone(), player.equipment_zone_id, [9001], &"test_isolation", false
	))
	ctx.expect_fail(treasure_move, ZoneMoveResultScript.ERROR_TYPE_NOT_ALLOWED,
		"宝物牌不得置入装备区（TR-02）")
	var equipment_move: RefCounted = session.zones.move_cards(session.zones.make_request(
		ZoneIds.MAIN_DECK, player.treasure_zone_id, [Fixture.C_EQ_BAGUA], &"test_isolation", false
	))
	ctx.expect_fail(equipment_move, ZoneMoveResultScript.ERROR_TYPE_NOT_ALLOWED,
		"装备牌不得置入宝物区（TR-01）")
	var treasure_ok: RefCounted = session.zones.move_cards(session.zones.make_request(
		Fixture.test_treasure_zone(), player.treasure_zone_id, [9001], &"test_isolation", false
	))
	ctx.expect_ok(treasure_ok, "宝物牌置入宝物区应成功")
	var equipment_ok: RefCounted = Fixture.place_equipment(session, 1, Fixture.C_EQ_BAGUA)
	ctx.expect_ok(equipment_ok, "装备牌置入装备区应成功")
	ctx.end_test()


## 正常：从手牌使用装备牌置入装备区；诸葛连弩使杀的次数不受限（A 2.5 / 3.5.1）。
## 覆盖牌名：zhugeliannu（诸葛连弩，正常：使用路径＋无次数限制）。
func _test_use_equipment_from_hand_zhugeliannu(ctx: RefCounted) -> void:
	ctx.begin_test("正常：使用诸葛连弩置入装备区且出杀无次数限制（A 2.5 / 3.5.1）")
	var session: RefCounted = Fixture.new_session(7604)
	if not Fixture.require_ready(session, ctx, "诸葛连弩用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(session, 1, [Fixture.C_EQ_ZHUGELIANNU, 21, 23, 26]),
		"测试置景：席位 1 持诸葛连弩与三张杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_EQ_ZHUGELIANNU, [1]).accepted,
		"从手牌使用装备牌应被接受（A 2.5）")
	session.advance()
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_EQ_ZHUGELIANNU)),
		String(session.store.player(1).equipment_zone_id), "装备牌应置入自己的装备区")
	ctx.check(session.kernel.action_validator().slash_limit_per_turn(1) > 1,
		"诸葛连弩应解除杀的每回合次数限制（A 3.5.1）")
	for card_id in [21, 23, 26]:
		ctx.check(Fixture.use_card(session, 1, int(card_id), [2]).accepted,
			"装备诸葛连弩后第 %d 张杀应被接受" % int(card_id))
		session.advance()
		ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
		session.advance()
	ctx.eq(int(session.state.turn.slash_used_this_turn), 3, "本回合应已使用 3 张杀")
	ctx.eq(int(session.store.player(2).health), 1, "三张杀应共造成 3 点伤害")
	ctx.end_test()


## 规范断言：青釭剑锁定技在用杀指定目标后无视其防具（A 3.5.1 / 3.6.4）。
## 覆盖牌名：qinggangjian（青釭剑）、renwangdun（仁王盾，作为应被无视的防具）。
## 本用例守护该条文（引擎已实现）：防止「无视防具」标记未接入伤害路径的回归。
func _test_qinggangjian_ignores_armor(ctx: RefCounted) -> void:
	ctx.begin_test("规范：青釭剑无视防具，黑色杀应命中仁王盾目标（A 3.5.1）")
	var session: RefCounted = Fixture.new_session(7605)
	if not Fixture.require_ready(session, ctx, "青釭剑用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_QINGGANG).ok, "测试置景：席位 1 装备青釭剑")
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_RENWANG).ok, "测试置景：席位 2 装备仁王盾")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持黑色杀")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	var result: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "青釭剑路径应收敛")
	ctx.eq(Fixture.actions(session, "qinggangjian_ignore_armor").size(), 1,
		"青釭剑应在指定目标后登记无视防具（B 第 7 章 TARGET_CONFIRMED）")
	ctx.eq(int(session.store.player(2).health), 3,
		"被无视防具的目标应受到 1 点伤害（A 3.5.1 锁定技）")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 1,
		"应产生一次伤害结算")
	ctx.end_test()


## 边界：仁王盾只对黑色的杀生效（A 3.5.2）。
## 覆盖牌名：renwangdun（仁王盾，正常＋边界）。
func _test_renwangdun_black_and_red_slash(ctx: RefCounted) -> void:
	ctx.begin_test("边界：仁王盾免疫黑色杀、不免疫红色杀（A 3.5.2）")
	var black: RefCounted = Fixture.new_session(7606)
	if not Fixture.require_ready(black, ctx, "仁王盾黑色杀用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(black, 2, Fixture.C_EQ_RENWANG).ok, "测试置景：席位 2 装备仁王盾")
	ctx.check(Fixture.give(black, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持黑桃 7 杀")
	ctx.check(Fixture.advance_to_play(black), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(black, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用黑色杀应被接受")
	var black_result: Dictionary = Fixture.auto(black, {"stop_at_turn": 2})
	ctx.eq(str(black_result["stop_reason"]), "stop_at_turn", "仁王盾路径应收敛")
	ctx.eq(int(black.store.player(2).health), 4, "黑色杀应被仁王盾完全防止")
	ctx.eq(Fixture.event_count(black, EventJournalScript.EVENT_DAMAGE_APPLIED), 0,
		"被防止的伤害不得扣减体力")

	var red: RefCounted = Fixture.new_session(7607)
	if not Fixture.require_ready(red, ctx, "仁王盾红色杀用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(red, 2, Fixture.C_EQ_RENWANG).ok, "测试置景：席位 2 装备仁王盾")
	ctx.check(Fixture.give(red, 1, [Fixture.C_SHA_RED]), "测试置景：席位 1 持方块 7 杀")
	ctx.check(Fixture.advance_to_play(red), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(red, 1, Fixture.C_SHA_RED, [2]).accepted, "使用红色杀应被接受")
	var red_result: Dictionary = Fixture.auto(red, {"stop_at_turn": 2})
	ctx.eq(str(red_result["stop_reason"]), "stop_at_turn", "红色杀路径应收敛")
	ctx.eq(int(red.store.player(2).health), 3, "红色的杀不受仁王盾影响，应造成 1 点伤害")
	ctx.end_test()


## 正常／边界：藤甲免疫普通杀与南蛮／万箭，且受到火焰伤害时伤害 +1（A 3.5.2）。
## 覆盖牌名：tengjia（藤甲，正常＋边界）。
func _test_tengjia_immunity_and_fire_bonus(ctx: RefCounted) -> void:
	ctx.begin_test("正常＋边界：藤甲免疫普通杀与南蛮；火焰伤害 +1（A 3.5.2）")
	var normal: RefCounted = Fixture.new_session(7608)
	if not Fixture.require_ready(normal, ctx, "藤甲普通杀用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(normal, 2, Fixture.C_EQ_TENGJIA).ok, "测试置景：席位 2 装备藤甲")
	ctx.check(Fixture.give(normal, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持普通杀")
	ctx.check(Fixture.give(normal, 2, [Fixture.C_SHAN_HEART]), "测试置景：藤甲目标持闪")
	ctx.check(Fixture.advance_to_play(normal), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(normal, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用普通杀应被接受")
	Fixture.auto(normal, {"stop_at_turn": 2})
	ctx.eq(int(normal.store.player(2).health), 4, "普通杀对藤甲目标无效（A 3.5.2）")
	ctx.eq(Fixture.first_request_index_for(normal, "slash_target_response", 2), -1,
		"普通杀对藤甲无效，不能先询问闪")
	ctx.eq(Fixture.event_count(normal, EventJournalScript.EVENT_DAMAGE_STARTED), 0,
		"无效的普通杀不能进入伤害流程")
	ctx.eq(Fixture.event_count(normal, EventJournalScript.EVENT_SLASH_DODGED), 0,
		"藤甲免疫不能视为打出闪")
	ctx.eq(String(Fixture.zone_of(normal, Fixture.C_SHAN_HEART)),
		String(normal.store.player(2).hand_zone_id), "藤甲目标的闪应保留在手牌中")

	var fire: RefCounted = Fixture.new_session(7609)
	if not Fixture.require_ready(fire, ctx, "藤甲火焰用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(fire, 2, Fixture.C_EQ_TENGJIA).ok, "测试置景：席位 2 装备藤甲")
	ctx.check(Fixture.give(fire, 1, [52]), "测试置景：席位 1 持火杀")
	ctx.check(Fixture.advance_to_play(fire), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(fire, 1, 52, [2]).accepted, "使用火杀应被接受")
	Fixture.auto(fire, {"stop_at_turn": 2})
	ctx.eq(int(fire.store.player(2).health), 2, "藤甲使火焰伤害 +1，应共失去 2 点体力")
	var applied: Array = Fixture.events(fire, EventJournalScript.EVENT_DAMAGE_APPLIED)
	if applied.size() == 1:
		ctx.eq(int((applied[0] as Dictionary).get("amount", -1)), 2, "火焰伤害应为 1+1=2")
		ctx.eq(int((applied[0] as Dictionary).get("declared_amount", -1)), 1, "声明伤害仍为 1")

	var aoe: RefCounted = Fixture.new_session(7610)
	if not Fixture.require_ready(aoe, ctx, "藤甲南蛮用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(aoe, 2, Fixture.C_EQ_TENGJIA).ok, "测试置景：席位 2 装备藤甲")
	ctx.check(Fixture.give(aoe, 1, [Fixture.C_NANMAN]), "测试置景：席位 1 持南蛮入侵")
	ctx.check(Fixture.advance_to_play(aoe), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(aoe, 1, Fixture.C_NANMAN, [2, 3, 4, 5]).accepted, "使用南蛮应被接受")
	Fixture.auto(aoe, {"stop_at_turn": 2})
	ctx.eq(int(aoe.store.player(2).health), 4, "南蛮入侵对藤甲目标无效（A 3.5.2）")
	ctx.eq(int(aoe.store.player(3).health), 3, "其他角色应正常受到南蛮伤害")
	ctx.end_test()


## 藤甲仅跳过当前目标；无效的杀不触发闪后的武器效果。
func _test_tengjia_multi_target_and_weapons(ctx: RefCounted) -> void:
	ctx.begin_test("藤甲普通杀无效：多目标杀继续结算其他目标，且不触发闪后武器")
	var multi: RefCounted = Fixture.new_session(7630)
	if not Fixture.require_ready(multi, ctx, "藤甲多目标用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(multi, 1, Fixture.C_EQ_FANGTIAN), "来源装备方天画戟")
	ctx.expect_ok(Fixture.place_equipment(multi, 3, Fixture.C_EQ_TENGJIA), "中间目标装备藤甲")
	ctx.check(Fixture.give(multi, 1, [Fixture.C_SHA_BLACK]), "来源持最后一张普通杀")
	multi.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(multi), "进入出牌阶段")
	ctx.check(Fixture.use_card(multi, 1, Fixture.C_SHA_BLACK, [2, 3, 5]).accepted, "合法声明三个目标")
	var outcome := Fixture.auto(multi, {"stop_at_turn": 2})
	ctx.eq(str(outcome.stop_reason), "stop_at_turn", "多目标杀完整收敛")
	ctx.eq(Fixture.first_request_index_for(multi, "slash_target_response", 3), -1, "藤甲目标不被询问闪")
	for seat in [2, 5]:
		ctx.check(Fixture.first_request_index_for(multi, "slash_target_response", seat) >= 0, "其他目标正常询问闪")
		ctx.eq(int(multi.store.player(seat).health), 3, "其他目标正常受到普通杀伤害")
	ctx.eq(int(multi.store.player(3).health), 4, "藤甲目标体力不变")
	ctx.eq(Fixture.event_count(multi, EventJournalScript.EVENT_DAMAGE_APPLIED), 2, "仅两名非藤甲目标受到伤害")
	ctx.eq(String(Fixture.zone_of(multi, Fixture.C_SHA_BLACK)), "zone:discard_pile", "多目标杀结算后弃置")
	for weapon in [Fixture.C_EQ_GUANSHI, Fixture.C_EQ_QINGLONG]:
		var session: RefCounted = Fixture.new_session(7631 + weapon)
		if not Fixture.require_ready(session, ctx, "藤甲闪后武器用例"): continue
		ctx.expect_ok(Fixture.place_equipment(session, 1, weapon), "来源装备闪后武器")
		ctx.expect_ok(Fixture.place_equipment(session, 2, Fixture.C_EQ_TENGJIA), "目标装备藤甲")
		ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK, Fixture.C_SHA_RED, Fixture.C_TAO_HEART]), "来源有续杀及弃牌候选")
		ctx.check(Fixture.give(session, 2, [Fixture.C_SHAN_HEART]), "目标有闪")
		ctx.check(Fixture.advance_to_play(session), "进入出牌阶段")
		ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "普通杀声明合法")
		session.advance()
		for reason in ["slash_target_response", "qinglong_continue_slash", "guanshifu_discard_two"]:
			for seat in [1, 2]:
				ctx.eq(Fixture.first_request_index_for(session, reason, seat), -1, "藤甲免疫不产生闪或闪后武器请求")
		ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_STARTED), 0, "不进入伤害流程")
		ctx.eq(int(session.store.player(2).health), 4, "目标保持体力")
		ctx.eq(String(Fixture.zone_of(session, Fixture.C_SHAN_HEART)), String(session.store.player(2).hand_zone_id), "保留闪")
	ctx.end_test()


## 正常：白银狮子防止大于 1 的多余伤害（A 3.5.2）。
## 覆盖牌名：baiyinshizi（白银狮子）。
func _test_baiyinshizi_excess_prevented(ctx: RefCounted) -> void:
	ctx.begin_test("正常：白银狮子把大于 1 的伤害防止为 1（A 3.5.2）")
	var session: RefCounted = Fixture.new_session(7611)
	if not Fixture.require_ready(session, ctx, "白银狮子用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_BAIYIN).ok, "测试置景：席位 2 装备白银狮子")
	Fixture.deal_damage(session, 1, 2, 3, CardEnums.DamageAttribute.NORMAL, &"test_damage")
	ctx.eq(int(session.store.player(2).health), 3, "3 点伤害应被防止为 1 点")
	var applied: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED)
	ctx.eq(applied.size(), 1, "应记录一次伤害结算")
	if applied.size() == 1:
		ctx.eq(int((applied[0] as Dictionary).get("amount", -1)), 1, "实际扣减应为 1")
		ctx.eq(int((applied[0] as Dictionary).get("declared_amount", -1)), 3, "声明伤害应为 3")
	ctx.eq(Fixture.actions(session, "excess_damage_prevented").size(), 0,
		"防止多余伤害记录在 DAMAGE_TIMING 事件中，不在 PHASE_ACTION")
	var timing: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_TIMING)
	var prevented := false
	for record in timing:
		if str((record as Dictionary).get("action", "")) == "excess_damage_prevented":
			prevented = true
	ctx.check(prevented, "应记录防止多余伤害的时机事件")
	ctx.end_test()


## 正常：古锭刀在目标没有手牌时使杀的伤害 +1（A 3.5.1）。
## 覆盖牌名：gudingdao（古锭刀）。
func _test_gudingdao_bonus(ctx: RefCounted) -> void:
	ctx.begin_test("正常：古锭刀对无手牌目标造成 2 点伤害（A 3.5.1）")
	var session: RefCounted = Fixture.new_session(7612)
	if not Fixture.require_ready(session, ctx, "古锭刀用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_GUDING).ok, "测试置景：席位 1 装备古锭刀")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.eq(session.zones.hand_count(2), 0, "用例前置：目标席位 2 无手牌")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(int(session.store.player(2).health), 2, "古锭刀应使伤害变为 2")
	ctx.eq(Fixture.actions(session, "gudingdao_bonus").size(), 1, "应记录一次古锭刀加伤")
	var applied: Array = Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED)
	if applied.size() == 1:
		ctx.eq(int((applied[0] as Dictionary).get("amount", -1)), 2, "实际伤害应为 2")
	ctx.end_test()


## 正常：加一马增加他人到自己的距离、减一马减少自己到他人的距离（A 2.7 / 3.5.3）。
## 覆盖牌名：dilu、chitu（距离效果）；jueying、zhuahuangfeidian、hualiu、dawan、zixing（定义一致性）。
func _test_mounts_distance(ctx: RefCounted) -> void:
	ctx.begin_test("正常：加一马／减一马按定义修正距离（A 2.7 / 3.5.3）")
	var session: RefCounted = Fixture.new_session(7613)
	if not Fixture.require_ready(session, ctx, "坐骑距离用例"):
		ctx.end_test()
		return
	ctx.eq(Fixture.distance_between(session, 1, 3), 2, "无坐骑时 1 到 3 的距离应为 2")
	ctx.check(Fixture.place_equipment(session, 3, Fixture.C_EQ_DILU).ok, "测试置景：席位 3 装备的卢（加一马）")
	ctx.eq(Fixture.distance_between(session, 1, 3), 3, "加一马应使他人到其的距离 +1")
	ctx.check(Fixture.place_equipment(session, 4, Fixture.C_EQ_CHITU).ok, "测试置景：席位 4 装备赤兔（减一马）")
	ctx.eq(Fixture.distance_between(session, 4, 1), 1, "减一马应使其到他人的距离 -1 且下限为 1")
	for entry in Fixture.EQUIPMENT_CASES:
		var item: Dictionary = entry
		var slot := int(item["slot"])
		if slot != CardEnums.EquipSlot.MOUNT_PLUS and slot != CardEnums.EquipSlot.MOUNT_MINUS:
			continue
		var definition_id := StringName(str(item["definition_id"]))
		ctx.eq(session.catalog.equip_slot_of(definition_id), slot,
			"坐骑 %s 的槽位应与数据一致" % String(definition_id))
	ctx.end_test()


## 正常／边界：八卦阵判定为红色时视为打出闪，黑色时仍需自行打出闪（A 3.5.2）。
## 覆盖牌名：baguazhen（八卦阵，正常＋边界）。
func _test_baguazhen_judgment(ctx: RefCounted) -> void:
	ctx.begin_test("正常＋边界：八卦阵判定红色视为闪、黑色仍需出闪（A 3.5.2）")
	var red: RefCounted = Fixture.new_session(7614)
	if not Fixture.require_ready(red, ctx, "八卦阵红色用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(red, 2, Fixture.C_EQ_BAGUA).ok, "测试置景：席位 2 装备八卦阵")
	ctx.check(Fixture.give(red, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.advance_to_play(red), "应能推进到出牌阶段")
	# 判定牌必须在摸牌阶段之后再置顶：判定发生在出牌阶段内的杀结算里，晚于本回合的摸牌。
	# 只移动牌堆内的牌，保证出牌阶段询问的请求令牌不因手牌变化而失效。
	ctx.check(Fixture.set_deck_top_matching(red, "red") >= 0, "测试置景：牌堆顶置红色判定牌")
	ctx.check(Fixture.use_card(red, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	var red_result: Dictionary = Fixture.auto(red, {
		"option_plan": [{"seat": 2, "option": "use_baguazhen"}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(red_result["stop_reason"]), "stop_at_turn", "八卦阵红色路径应收敛")
	ctx.eq(str(Fixture.ask_seats(red_result["asks"], "baguazhen_confirm")), str([2]),
		"需要闪时应询问是否发动八卦阵（A 3.5.2）")
	ctx.eq(Fixture.event_count(red, EventJournalScript.EVENT_SLASH_DODGED), 1,
		"红色判定应视为打出了一张闪")
	ctx.eq(Fixture.event_count(red, EventJournalScript.EVENT_DAMAGE_APPLIED), 0, "视为闪后不造成伤害")
	var red_judgments: Array = Fixture.actions(red, "baguazhen_judgment")
	if red_judgments.size() == 1:
		ctx.check(bool((red_judgments[0] as Dictionary).get("is_red", false)), "判定结果应为红色")

	var black: RefCounted = Fixture.new_session(7615)
	if not Fixture.require_ready(black, ctx, "八卦阵黑色用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(black, 2, Fixture.C_EQ_BAGUA).ok, "测试置景：席位 2 装备八卦阵")
	ctx.check(Fixture.give(black, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.advance_to_play(black), "应能推进到出牌阶段")
	ctx.check(Fixture.set_deck_top_matching(black, "black") >= 0, "测试置景：牌堆顶置黑色判定牌")
	ctx.check(Fixture.use_card(black, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	var black_result: Dictionary = Fixture.auto(black, {
		"option_plan": [{"seat": 2, "option": "use_baguazhen"}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(black_result["stop_reason"]), "stop_at_turn", "八卦阵黑色路径应收敛")
	ctx.eq(str(Fixture.ask_seats(black_result["asks"], "slash_target_response")), str([2]),
		"黑色判定后仍应询问目标打出闪（A 3.5.2）")
	ctx.eq(int(black.store.player(2).health), 3, "未打出闪应受到 1 点伤害")
	ctx.end_test()


## 正常：贯石斧在杀被闪抵消后可弃置两张牌令此杀依然造成伤害（A 3.5.1）。
## 覆盖牌名：guanshifu（贯石斧）。
func _test_guanshifu_force_damage(ctx: RefCounted) -> void:
	ctx.begin_test("正常：贯石斧弃两张牌令被闪抵消的杀仍造成伤害（A 3.5.1）")
	var session: RefCounted = Fixture.new_session(7616)
	if not Fixture.require_ready(session, ctx, "贯石斧用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_GUANSHI).ok, "测试置景：席位 1 装备贯石斧")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK, 23, 26]), "测试置景：席位 1 持一杀与两张弃牌")
	ctx.check(Fixture.give(session, 2, [Fixture.C_SHAN_HEART]), "测试置景：席位 2 持闪")
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	session.advance()
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHAN_HEART]).accepted, "打出闪应被接受")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and str(request.context.get("reason", "")) == "guanshifu_discard_two",
		"闪抵消后应询问是否弃置两张牌（A 3.5.1）")
	if request == null:
		ctx.end_test()
		return
	ctx.check(Fixture.cards_request(session, 1, [23, 26]).accepted, "弃置两张牌应被接受")
	session.advance()
	ctx.eq(Fixture.actions(session, "guanshifu_force_damage").size(), 1, "应记录一次贯石斧强制伤害")
	ctx.eq(int(session.store.player(2).health), 3, "此杀仍应造成 1 点伤害")
	ctx.eq(String(Fixture.zone_of(session, 23)), "zone:discard_pile", "弃置的第一张牌应进入弃牌堆")
	ctx.eq(String(Fixture.zone_of(session, 26)), "zone:discard_pile", "弃置的第二张牌应进入弃牌堆")
	ctx.end_test()


## 正常：雌雄双股剑在指定异性别目标后，令其选择弃一张手牌或令使用者摸一张（A 3.5.1）。
## 覆盖牌名：cixiongshuanggujian（雌雄双股剑）。
func _test_cixiongshuanggujian_choice(ctx: RefCounted) -> void:
	ctx.begin_test("正常：雌雄双股剑异性别目标二选一（A 3.5.1）")
	var session: RefCounted = Fixture.new_session(7617)
	if not Fixture.require_ready(session, ctx, "雌雄双股剑用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(session, 1, Fixture.C_EQ_CIXIONG).ok, "测试置景：席位 1 装备雌雄双股剑")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	session.store.player(1).gender = 1
	session.store.player(2).gender = 2
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "对异性别目标使用杀应被接受")
	session.advance()
	# F4-A（B v1.3.2 15.4 / A v1.9 3.5.1）：先由使用者决定是否发动，发动后才询问目标。
	ctx.check(Fixture.answer_cixiong_confirm(session, 1, true), "使用者应能选择发动雌雄双股剑")
	session.advance()
	var result: Dictionary = Fixture.auto(session, {
		"option_plan": [{"seat": 2, "option": "let_source_draw_one"}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(result["stop_reason"]), "stop_at_turn", "雌雄双股剑路径应收敛")
	ctx.eq(str(Fixture.ask_seats(result["asks"], "cixiongshuangguijian_choice")), str([2]),
		"应询问目标二选一（A 3.5.1）")
	var drawn := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_CARDS_DRAWN):
		if str((record as Dictionary).get("reason", "")) == "cixiongshuangguijian":
			drawn += 1
	ctx.eq(drawn, 1, "选择令使用者摸牌时应记录一次摸牌")
	ctx.eq(int(session.store.player(2).health), 3, "该杀仍应正常结算（未打出闪则受伤）")
	ctx.end_test()


## 正常：寒冰剑可防止本次伤害改为弃置目标两张牌；麒麟弓可弃置目标装备区的一匹坐骑
## （A 3.5.1；「造成伤害时」的武器替代效果）。
## 覆盖牌名：hanbingjian（寒冰剑）、qilingong（麒麟弓）。
func _test_hanbingjian_and_qilingong_alternatives(ctx: RefCounted) -> void:
	ctx.begin_test("正常：寒冰剑弃两张牌防止伤害；麒麟弓弃置坐骑（A 3.5.1）")
	var ice: RefCounted = Fixture.new_session(7618)
	if not Fixture.require_ready(ice, ctx, "寒冰剑用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(ice, 1, Fixture.C_EQ_HANBING).ok, "测试置景：席位 1 装备寒冰剑")
	ctx.check(Fixture.give(ice, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(ice, 2, [Fixture.C_SHAN_HEART, Fixture.C_TAO_HEART]),
		"测试置景：席位 2 持两张手牌")
	ctx.check(Fixture.advance_to_play(ice), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(ice, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	var ice_result: Dictionary = Fixture.auto(ice, {
		"option_plan": [{"seat": 1, "option": "hanbingjian_discard_two"}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(ice_result["stop_reason"]), "stop_at_turn", "寒冰剑路径应收敛")
	ctx.eq(str(Fixture.ask_seats(ice_result["asks"], "weapon_damage_alternative")), str([1]),
		"持有寒冰剑时应在造成伤害时询问替代效果（A 3.5.1）")
	ctx.eq(int(ice.store.player(2).health), 4, "选择弃两张牌后应防止本次伤害")
	ctx.eq(Fixture.event_count(ice, EventJournalScript.EVENT_DAMAGE_APPLIED), 0,
		"防止伤害后不得扣减体力")
	ctx.eq(String(Fixture.zone_of(ice, Fixture.C_SHAN_HEART)), "zone:discard_pile",
		"目标的第一张牌应被弃置")
	ctx.eq(String(Fixture.zone_of(ice, Fixture.C_TAO_HEART)), "zone:discard_pile",
		"目标的第二张牌应被弃置")

	var bow: RefCounted = Fixture.new_session(7619)
	if not Fixture.require_ready(bow, ctx, "麒麟弓用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.place_equipment(bow, 1, Fixture.C_EQ_QILIN).ok, "测试置景：席位 1 装备麒麟弓")
	ctx.check(Fixture.place_equipment(bow, 2, Fixture.C_EQ_DILU).ok, "测试置景：席位 2 装备的卢")
	ctx.check(Fixture.give(bow, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.advance_to_play(bow), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(bow, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	var bow_result: Dictionary = Fixture.auto(bow, {
		"option_plan": [{"seat": 1, "option": "qilingong_discard_mount"}],
		"stop_at_turn": 2,
	})
	ctx.eq(str(bow_result["stop_reason"]), "stop_at_turn", "麒麟弓路径应收敛")
	ctx.eq(str(Fixture.ask_seats(bow_result["asks"], "weapon_damage_alternative")), str([1]),
		"持有麒麟弓时应在造成伤害时询问替代效果（A 3.5.1）")
	ctx.eq(String(Fixture.zone_of(bow, Fixture.C_EQ_DILU)), "zone:discard_pile",
		"目标装备区的坐骑应被弃置")
	ctx.eq(int(bow.store.player(2).health), 3, "麒麟弓只弃置坐骑，伤害仍应结算")
	ctx.end_test()


func _test_hanbingjian_discard_count(ctx: RefCounted) -> void:
	var cases := [
		{"label": "无牌", "hand": [], "equipment": [], "expected": [], "can_activate": false},
		{"label": "仅一张手牌", "hand": [Fixture.C_TAO_HEART], "equipment": [],
			"expected": [Fixture.C_TAO_HEART]},
		{"label": "仅一张装备", "hand": [], "equipment": [Fixture.C_EQ_QINGGANG],
			"expected": [Fixture.C_EQ_QINGGANG]},
		{"label": "一张手牌与一张装备", "hand": [Fixture.C_TAO_HEART],
			"equipment": [Fixture.C_EQ_QINGGANG], "expected": [Fixture.C_EQ_QINGGANG, Fixture.C_TAO_HEART]},
		{"label": "三张牌", "hand": [Fixture.C_TAO_HEART],
			"equipment": [Fixture.C_EQ_QINGGANG, Fixture.C_EQ_CHITU],
			"picks": ["card:%d" % Fixture.C_EQ_CHITU, "random_hand"],
			"expected": [Fixture.C_TAO_HEART, Fixture.C_EQ_CHITU]},
		{"label": "放弃发动", "hand": [Fixture.C_TAO_HEART], "equipment": [],
			"expected": [], "option": "accept_damage"},
	]
	for index in range(cases.size()):
		var scenario: Dictionary = cases[index]
		ctx.begin_test("寒冰剑弃牌数量：%s" % scenario["label"])
		var session: RefCounted = Fixture.new_session(7630 + index)
		if not Fixture.require_ready(session, ctx, "寒冰剑弃牌数量"):
			ctx.end_test()
			continue
		ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_HANBING), "席位 1 装备寒冰剑")
		ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "席位 1 持杀")
		if not scenario["hand"].is_empty():
			ctx.check(Fixture.give(session, 2, scenario["hand"]), "放置目标手牌")
		for card_id in scenario["equipment"]:
			ctx.expect_ok(Fixture.place_equipment(session, 2, card_id), "放置目标装备")
		ctx.check(Fixture.advance_to_play(session), "推进到出牌阶段")
		ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "对席位 2 使用杀")
		var option := str(scenario.get("option", "hanbingjian_discard_two"))
		var option_plan := [{"seat": 1, "option": option}]
		for pick in scenario.get("picks", []):
			option_plan.append({"seat": 1, "option": pick})
		var result: Dictionary = Fixture.auto(session, {
			"option_plan": option_plan,
			"stop_at_turn": 2,
		})
		ctx.eq(result["stop_reason"], "stop_at_turn", "寒冰剑选项应正常结算")
		var can_activate := bool(scenario.get("can_activate", true))
		var expected_ask := [1] if can_activate else []
		ctx.eq_int_array(Fixture.ask_seats(result["asks"], "weapon_damage_alternative"), expected_ask,
			"目标有可弃置的牌时才询问是否发动")
		var expected_pickers: Array = []
		for _card_id in scenario["expected"]:
			expected_pickers.append(1)
		ctx.eq_int_array(Fixture.ask_seats(result["asks"], "hanbingjian_pick"), expected_pickers,
			"发动者逐张选择弃置的牌")
		var damage := 0 if can_activate and option == "hanbingjian_discard_two" else 1
		ctx.eq(int(session.store.player(2).health), 4 - damage, "未发动时正常扣血")
		ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), damage,
			"伤害事件应与发动选择一致")
		var discarded: Array = []
		for card_id in scenario["hand"] + scenario["equipment"]:
			if Fixture.zone_of(session, card_id) == ZoneIds.DISCARD_PILE:
				discarded.append(card_id)
		discarded.sort()
		ctx.eq_int_array(discarded, scenario["expected"], "弃置对应的手牌和装备")
		ctx.end_test()


## 规范：方天画戟在「该杀为使用者最后一张手牌」时由使用者**主动声明** 1～3 个合法目标并全部结算
## （A v1.9 3.5.1 / B v1.3.2 15.2 GAP-F3-008：取消内核自动补齐）。
## 覆盖牌名：fangtianhuaji（方天画戟，最后手牌分支实际触发）。
func _test_fangtian_last_hand_card_extra_targets(ctx: RefCounted) -> void:
	ctx.begin_test("规范：方天画戟最后手牌杀由使用者声明 3 个合法目标并全部结算（A v1.9 3.5.1 / B 15.2）")
	var session: RefCounted = Fixture.new_session(7620)
	if not Fixture.require_ready(session, ctx, "方天画戟最后手牌用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_FANGTIAN),
		"测试置景：席位 1 装备方天画戟")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持实体杀 21")
	session.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.eq(session.zones.hand_count(1), 1, "用例前置：该杀是席位 1 最后一张手牌")
	var legal: Array = session.kernel.action_validator().legal_targets(
		1, Fixture.C_SHA_BLACK, F2Enums.ActionKind.USE_CARD
	)
	ctx.eq_int_array(legal, [2, 3, 4, 5],
		"攻击范围 4 时其余四个存活角色都应是杀的合法目标（A 2.7）")
	# F4-A：使用者一次性声明 3 个互不重复的合法目标（不再由内核补齐）。
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2, 4, 5]).accepted,
		"声明 3 个合法目标应被接受（方天画戟上限由 1 扩为 3）")
	session.advance()
	var declared: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_CARD_USED):
		if int(record.get("card_id", -1)) == Fixture.C_SHA_BLACK:
			declared = record.get("targets", [])
	# AUD-F4A-Q01：声明序列按既定回合座次规范化（席位 1 起逆时针为 1,5,4,3,2），
	# 因此提交 [2,4,5] 的记录序列为 [5,4,2]；目标集合不变、不得追加或改写。
	ctx.eq_int_array(declared, [5, 4, 2],
		"声明的目标序列必须按座次规范化（AUD-F4A-Q01：席位 1 起逆时针）")
	var declared_sorted: Array = declared.duplicate()
	declared_sorted.sort()
	var submitted_sorted: Array = [2, 4, 5]
	submitted_sorted.sort()
	ctx.eq_int_array(declared_sorted, submitted_sorted,
		"声明的目标集合必须与提交完全一致（内核不得追加或改写目标）")
	ctx.eq(Fixture.actions(session, "fangtianhuaji_extra_targets").size(), 0,
		"F4-A 起不再记录内核自动补齐（B 15.2：不在效果帧中补目标）")
	var captured: Array = Fixture.actions(session, "fangtianhuaji_last_hand_card_declared")
	ctx.eq(captured.size(), 1, "应在移牌前捕获一次「最后一张手牌」事实")
	if captured.size() == 1:
		ctx.check(bool((captured[0] as Dictionary).get("captured_before_move", false)),
			"最后手牌事实必须在移牌前捕获（禁止用移牌后的 hand_count==0 判断）")
	for value in declared:
		var seat_id := int(value)
		ctx.check(seat_id != 1, "声明目标不得是使用者本人（目标 %d）" % seat_id)
		ctx.check(session.store.player(seat_id).alive, "声明目标必须存活（目标 %d）" % seat_id)
		ctx.check(
			Fixture.distance_between(session, 1, seat_id) <= Fixture.attack_range_of(session, 1),
			"声明目标必须在攻击范围内（目标 %d）" % seat_id
		)
		ctx.check(legal.has(seat_id), "声明目标必须来自杀的通用合法目标池（目标 %d）" % seat_id)
	var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
	ctx.eq(str(driven["stop_reason"]), "stop_at_turn", "方天画戟路径应收敛")
	for seat_id in [2, 4, 5]:
		ctx.eq(int(session.store.player(int(seat_id)).health), 3,
			"被声明的目标 %d 应实际受到 1 点伤害" % int(seat_id))
	ctx.eq(int(session.store.player(3).health), 4, "未被声明的席位 3 不应受到伤害")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), 3,
		"三个目标应各产生一次伤害结算")

	# 单目标声明必须保持单目标：内核不得补齐（T45 的「不强制追加」）。
	var single: RefCounted = Fixture.new_session(7629)
	if not Fixture.require_ready(single, ctx, "方天画戟单目标用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(single, 1, Fixture.C_EQ_FANGTIAN), "测试置景：装备方天画戟")
	ctx.check(Fixture.give(single, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	single.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(single), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(single, 1, Fixture.C_SHA_BLACK, [2]).accepted, "只声明 1 个目标应被接受")
	single.advance()
	var single_declared: Array = []
	for record in Fixture.events(single, EventJournalScript.EVENT_CARD_USED):
		if int(record.get("card_id", -1)) == Fixture.C_SHA_BLACK:
			single_declared = record.get("targets", [])
	ctx.eq_int_array(single_declared, [2], "声明 1 个目标时内核不得自动补齐（B 15.2）")
	ctx.end_test()


## 规范：方天画戟按杀类别适用（普通杀／火杀／雷杀；A 3.1「火杀与雷杀复用杀的逻辑」），
## 并受「最后一张手牌」与「数据化上限 + 2」约束（A 3.5.1）。
## 覆盖牌名：fangtianhuaji（方天画戟，正常：火杀／雷杀）与边界：非最后手牌／未装备／超上限。
func _test_fangtian_slash_class_and_limits(ctx: RefCounted) -> void:
	ctx.begin_test("规范：方天画戟适用于火杀／雷杀且受最后手牌与 +2 上限约束（A 3.1 / 3.5.1）")
	for scenario in [
		{"seed": 7621, "definition": &"huosha", "label": "火杀"},
		{"seed": 7622, "definition": &"leisha", "label": "雷杀"},
	]:
		var item: Dictionary = scenario
		var label := str(item["label"])
		var definition_id: StringName = item["definition"]
		var session: RefCounted = Fixture.new_session(int(item["seed"]))
		if not Fixture.require_ready(session, ctx, "方天画戟%s用例" % label):
			ctx.end_test()
			return
		ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_FANGTIAN), "测试置景：装备方天画戟")
		var ids: Array = Fixture.give_definition(session, 1, definition_id, 1)
		ctx.eq(ids.size(), 1, "测试置景：应取得 1 张%s实体牌" % label)
		if ids.is_empty():
			ctx.end_test()
			return
		session.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
		ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
		ctx.eq(session.zones.hand_count(1), 1, "%s 应是最后一张手牌" % label)
		# F4-A：由使用者显式声明 3 个合法目标（火杀／雷杀同样按杀类别适用方天画戟）。
		var legal_ids: Array = session.kernel.action_validator().legal_targets(
			1, int(ids[0]), F2Enums.ActionKind.USE_CARD
		)
		ctx.check(legal_ids.size() >= 3, "%s 应至少有 3 个合法目标（A 2.7）" % label)
		if legal_ids.size() < 3:
			ctx.end_test()
			return
		var declared_targets: Array = [int(legal_ids[0]), int(legal_ids[1]), int(legal_ids[2])]
		ctx.check(Fixture.use_card(session, 1, int(ids[0]), declared_targets).accepted,
			"声明 3 个目标使用%s应被接受" % label)
		session.advance()
		var declared: Array = []
		for record in Fixture.events(session, EventJournalScript.EVENT_CARD_USED):
			if int(record.get("card_id", -1)) == int(ids[0]):
				declared = record.get("targets", [])
		# AUD-F4A-Q01：记录序列按席位 1 起逆时针（1,5,4,3,2）规范化，集合仍与提交一致。
		ctx.eq_int_array(declared, [4, 3, 2],
			"%s 的声明序列必须按座次规范化（AUD-F4A-Q01）" % label)
		var declared_sorted: Array = declared.duplicate()
		declared_sorted.sort()
		var submitted_sorted: Array = declared_targets.duplicate()
		submitted_sorted.sort()
		ctx.eq_int_array(declared_sorted, submitted_sorted,
			"%s 的声明目标集合必须与提交完全一致（A 3.1 / B 15.2）" % label)
		ctx.eq(Fixture.actions(session, "fangtianhuaji_extra_targets").size(), 0,
			"%s 不得出现内核自动补齐目标" % label)
		ctx.eq(Fixture.actions(session, "fangtianhuaji_last_hand_card_declared").size(), 1,
			"%s 应在移牌前捕获最后手牌事实" % label)

	var two_cards: RefCounted = Fixture.new_session(7623)
	if not Fixture.require_ready(two_cards, ctx, "方天画戟非最后手牌用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(two_cards, 1, Fixture.C_EQ_FANGTIAN), "测试置景：装备方天画戟")
	ctx.check(Fixture.give(two_cards, 1, [Fixture.C_SHA_BLACK, Fixture.C_SHAN_HEART]),
		"测试置景：席位 1 持杀与另一张手牌")
	two_cards.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(two_cards), "应能推进到出牌阶段")
	ctx.eq(two_cards.zones.hand_count(1), 2, "用例前置：该杀不是最后一张手牌")
	ctx.check(Fixture.use_card(two_cards, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	two_cards.advance()
	var two_declared: Array = []
	for record in Fixture.events(two_cards, EventJournalScript.EVENT_CARD_USED):
		if int(record.get("card_id", -1)) == Fixture.C_SHA_BLACK:
			two_declared = record.get("targets", [])
	ctx.eq_int_array(two_declared, [2], "非最后一张手牌的杀不得声明多个目标")
	ctx.eq(Fixture.actions(two_cards, "fangtianhuaji_extra_targets").size(), 0,
		"非最后一张手牌不得出现内核补齐目标")
	ctx.eq(Fixture.actions(two_cards, "fangtianhuaji_last_hand_card_declared").size(), 0,
		"非最后一张手牌不得记录最后手牌事实")

	var plain: RefCounted = Fixture.new_session(7624)
	if not Fixture.require_ready(plain, ctx, "未装备方天画戟用例"):
		ctx.end_test()
		return
	ctx.check(Fixture.give(plain, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 只持杀（无武器）")
	plain.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(plain), "应能推进到出牌阶段")
	ctx.eq_int_array(
		plain.kernel.action_validator().legal_targets(1, Fixture.C_SHA_BLACK, F2Enums.ActionKind.USE_CARD),
		[2, 5], "无武器时攻击范围为 1，合法目标应只有 2 号与 5 号（A 2.7）"
	)
	ctx.check(Fixture.use_card(plain, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	plain.advance()
	ctx.eq(Fixture.actions(plain, "fangtianhuaji_extra_targets").size(), 0,
		"未装备方天画戟时不得出现内核补齐目标")
	var plain_legal: int = plain.kernel.action_validator().max_targets_for_card(1, Fixture.C_SHA_BLACK)
	ctx.eq(plain_legal, 1, "未装备方天画戟时杀的目标上限应保持 1（A 3.5.1 / B 15.2）")

	var limits: RefCounted = Fixture.new_session(7625)
	if not Fixture.require_ready(limits, ctx, "方天画戟上限用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(limits, 1, Fixture.C_EQ_FANGTIAN), "测试置景：装备方天画戟")
	ctx.check(Fixture.give(limits, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 只持杀")
	limits.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(limits), "应能推进到出牌阶段")
	var validator: RefCounted = limits.kernel.action_validator()
	ctx.check(validator.fangtian_bonus_available(1, &"sha", 1), "普通杀为最后手牌时应满足方天条件")
	ctx.check(validator.fangtian_bonus_available(1, &"huosha", 1), "火杀为最后手牌时应满足方天条件（A 3.1）")
	ctx.check(validator.fangtian_bonus_available(1, &"leisha", 1), "雷杀为最后手牌时应满足方天条件（A 3.1）")
	ctx.check(not validator.fangtian_bonus_available(1, &"tao", 1), "非杀不适用方天条件")
	ctx.check(not validator.fangtian_bonus_available(1, &"sha", 2), "非最后手牌不适用方天条件")
	ctx.eq(validator.validate_use(1, Fixture.C_SHA_BLACK, [2, 3, 4]), "",
		"最后手牌杀声明 3 个目标应合法（上限由 1 扩为 3）")
	ctx.eq(validator.validate_use(1, Fixture.C_SHA_BLACK, [2]), "",
		"最后手牌杀只声明 1 个目标同样合法（不强制追加）")
	ctx.check(validator.validate_use(1, Fixture.C_SHA_BLACK, [2, 3, 4, 5]) != "",
		"声明 4 个目标（超出 +2 上限）应被拒绝")
	ctx.check(validator.validate_use(1, Fixture.C_SHA_BLACK, [2, 1]) != "",
		"声明目标仍不得包含使用者本人")
	ctx.check(validator.validate_use(1, Fixture.C_SHA_BLACK, [2, 3, 2]) != "",
		"声明目标不得重复")
	ctx.eq(validator.fangtian_declarable_max(
		validator.target_rule_evaluator().parse(Fixture.definition_of(limits, &"sha").target_rule)), 3,
		"方天画戟的可声明上限应为通用杀上限 + 2")
	ctx.end_test()


## 边界：雌雄双股剑的无手牌目标只剩「令使用者摸一张牌」，空弃牌答复必须被拒绝
## （A v1.8 3.5.1；AUD-F3-Q02）。
## 覆盖牌名：cixiongshuanggujian（雌雄双股剑，边界：无手牌）。
func _test_cixiong_no_hand_forgery_path(ctx: RefCounted) -> void:
	ctx.begin_test("边界：雌雄双股剑无手牌目标只剩令使用者摸牌，空弃牌答复被拒绝（AUD-F3-Q02）")
	var session: RefCounted = Fixture.new_session(7626)
	if not Fixture.require_ready(session, ctx, "雌雄双股剑无手牌用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_CIXIONG),
		"测试置景：席位 1 装备雌雄双股剑")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	session.store.player(1).gender = 1
	session.store.player(2).gender = 2
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	for value in session.zones.cards_in(session.store.player(2).hand_zone_id):
		Fixture.move_to_zone(session, int(value), session.kernel.zone_discard_pile())
	ctx.eq(session.zones.hand_count(2), 0, "用例前置：目标席位 2 没有手牌")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted,
		"对异性别目标使用杀应被接受")
	session.advance()
	ctx.check(Fixture.answer_cixiong_confirm(session, 1, true),
		"F4-A：使用者应先收到发动询问并选择发动（B 15.4）")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null and request.kind_token() == "CHOOSE_OPTION",
		"发动后应先询问目标二选一（A 3.5.1）")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(str(request.options), str(["let_source_draw_one"]),
		"无手牌目标不得获得「弃置一张手牌」选项（修复前为两个选项）")
	var revision_before := int(session.state.revision)
	var draws_before_forgery: int = Fixture.event_count(session, EventJournalScript.EVENT_CARDS_DRAWN)
	var forged: RefCounted = session.submit_decision(2, Fixture.answer(session, {
		"kind": "CHOOSE_OPTION", "option": "discard_one_card",
	}))
	ctx.check(not forged.accepted, "无手牌目标提交弃牌选项应被拒绝")
	ctx.eq(int(session.state.revision), revision_before, "被拒绝的答复不得改变修订号")
	ctx.check(session.pending_request() != null, "被拒绝后原请求应仍然待答")
	ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_CARDS_DRAWN), draws_before_forgery,
		"被拒绝的答复不得使任何人摸牌")
	var source_hand_before: int = int(session.zones.hand_count(1))
	var accepted: RefCounted = session.submit_decision(2, Fixture.answer(session, {
		"kind": "CHOOSE_OPTION", "option": "let_source_draw_one",
	}))
	ctx.check(accepted.accepted, "无手牌目标选择令使用者摸牌应被接受")
	session.advance()
	ctx.eq(session.zones.hand_count(1), source_hand_before + 1,
		"选择该分支时使用者应摸一张牌（修复前空弃牌可免去此代价）")
	var draws := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_CARDS_DRAWN):
		if str((record as Dictionary).get("reason", "")) == "cixiongshuangguijian":
			draws += 1
	ctx.eq(draws, 1, "应记录一次雌雄双股剑的令使用者摸牌")
	var choice_index := Fixture.first_request_index_for(session, "cixiongshuangguijian_choice", 2)
	var dodge_index := Fixture.first_request_index_for(session, "slash_target_response", 2)
	ctx.check(choice_index >= 0, "应记录过目标二选一询问")
	ctx.check(dodge_index > choice_index, "必须先处理该选择、后询问闪（A 3.5.1）")
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.eq(int(session.store.player(2).health), 3, "该杀仍应正常结算为 1 点伤害")

	# 提交校验与候选生成共同消费同一数据化条件：候选发布后目标失去手牌，弃牌选项仍被拒绝。
	var stale: RefCounted = Fixture.new_session(7627)
	if not Fixture.require_ready(stale, ctx, "雌雄双股剑陈旧答复用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(stale, 1, Fixture.C_EQ_CIXIONG), "测试置景：装备雌雄双股剑")
	ctx.check(Fixture.give(stale, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(stale, 2, [Fixture.C_TAO_HEART]), "测试置景：席位 2 持一张手牌")
	stale.store.player(1).gender = 1
	stale.store.player(2).gender = 2
	ctx.check(Fixture.advance_to_play(stale), "应能推进到出牌阶段")
	ctx.check(Fixture.use_card(stale, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	stale.advance()
	ctx.check(Fixture.answer_cixiong_confirm(stale, 1, true), "使用者应能选择发动雌雄双股剑")
	stale.advance()
	var stale_request: RefCounted = stale.pending_request()
	ctx.check(stale_request != null
		and str(stale_request.context.get("reason", "")) == "cixiongshuangguijian_choice",
		"应先询问目标二选一")
	if stale_request == null:
		ctx.end_test()
		return
	ctx.eq(str(stale_request.options), str(["discard_one_card", "let_source_draw_one"]),
		"有手牌目标应同时获得两个选项")
	var requirement_context := {
		"option_requirements": {"discard_one_card": {"seat_id": 2, "hand_min": 1}},
	}
	ctx.eq(stale.kernel.option_requirement_problem(requirement_context, "discard_one_card"), "",
		"有手牌时数据化附加条件应通过")
	for value in stale.zones.cards_in(stale.store.player(2).hand_zone_id):
		Fixture.move_to_zone(stale, int(value), stale.kernel.zone_discard_pile())
	ctx.check(stale.kernel.option_requirement_problem(requirement_context, "discard_one_card") != "",
		"无手牌时数据化附加条件应拒绝该选项")
	ctx.eq(str(stale.kernel.feasible_options(
			requirement_context, ["discard_one_card", "let_source_draw_one"])),
		str(["let_source_draw_one"]), "可行选项应只剩令使用者摸牌")
	var stale_revision := int(stale.state.revision)
	var stale_answer: RefCounted = stale.submit_decision(2, Fixture.answer(stale, {
		"kind": "CHOOSE_OPTION", "option": "discard_one_card",
	}))
	ctx.check(not stale_answer.accepted, "候选包含但当前不可行的选项必须在提交校验被拒绝")
	ctx.eq(int(stale.state.revision), stale_revision, "被拒绝的答复不得改变修订号")
	ctx.check(stale.pending_request() != null, "被拒绝后请求应仍然待答")
	ctx.end_test()


## 正常：雌雄双股剑目标选择弃置一张手牌时使用者不摸牌；空答复与候选外答复都被拒绝，
## 且该选择先于询问闪（A v1.8 3.5.1）。
## 覆盖牌名：cixiongshuanggujian（雌雄双股剑，正常：弃一张手牌）。
func _test_cixiong_discard_normal_path(ctx: RefCounted) -> void:
	ctx.begin_test("正常：雌雄双股剑目标弃一张手牌，使用者不摸牌（A 3.5.1 / AUD-F3-Q02）")
	var session: RefCounted = Fixture.new_session(7628)
	if not Fixture.require_ready(session, ctx, "雌雄双股剑弃牌用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_CIXIONG),
		"测试置景：席位 1 装备雌雄双股剑")
	ctx.check(Fixture.give(session, 1, [Fixture.C_SHA_BLACK]), "测试置景：席位 1 持杀")
	ctx.check(Fixture.give(session, 2, [Fixture.C_TAO_HEART]), "测试置景：席位 2 持一张手牌")
	session.store.player(1).gender = 1
	session.store.player(2).gender = 2
	ctx.check(Fixture.advance_to_play(session), "应能推进到出牌阶段")
	ctx.eq(session.zones.hand_count(2), 1, "用例前置：目标席位 2 有一张手牌")
	ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2]).accepted, "使用杀应被接受")
	session.advance()
	ctx.check(Fixture.answer_cixiong_confirm(session, 1, true), "使用者应能选择发动雌雄双股剑")
	session.advance()
	var request: RefCounted = session.pending_request()
	ctx.check(request != null
		and str(request.context.get("reason", "")) == "cixiongshuangguijian_choice",
		"指定目标后应先询问二选一")
	if request == null:
		ctx.end_test()
		return
	ctx.eq(str(request.options), str(["discard_one_card", "let_source_draw_one"]),
		"有手牌目标应同时获得两个选项")
	ctx.check(session.submit_decision(2, Fixture.answer(session, {
		"kind": "CHOOSE_OPTION", "option": "discard_one_card",
	})).accepted, "选择弃置一张手牌应被接受")
	session.advance()
	var discard_request: RefCounted = session.pending_request()
	ctx.check(discard_request != null
		and str(discard_request.context.get("reason", "")) == "cixiongshuangguijian_discard",
		"应接着由目标选择要弃置的手牌")
	if discard_request == null:
		ctx.end_test()
		return
	ctx.eq_int_array(discard_request.card_candidates, [Fixture.C_TAO_HEART],
		"候选应恰为该目标的手牌")
	ctx.check(not Fixture.cards_request(session, 2, []).accepted,
		"空弃牌答复应被拒绝（min_count=1 且不允许放弃）")
	ctx.check(not Fixture.cards_request(session, 2, [Fixture.C_SHA_BLACK]).accepted,
		"候选之外的牌应被拒绝")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_TAO_HEART]).accepted,
		"弃置一张手牌应被接受")
	session.advance()
	ctx.eq(String(Fixture.zone_of(session, Fixture.C_TAO_HEART)), "zone:discard_pile",
		"被弃置的手牌应进入弃牌堆")
	var cixiong_draws := 0
	for record in Fixture.events(session, EventJournalScript.EVENT_CARDS_DRAWN):
		if str((record as Dictionary).get("reason", "")) == "cixiongshuangguijian":
			cixiong_draws += 1
	ctx.eq(cixiong_draws, 0, "选择弃牌时使用者不得摸牌")
	var next_request: RefCounted = session.pending_request()
	ctx.check(next_request != null
		and str(next_request.context.get("reason", "")) == "slash_target_response",
		"处理该选择之后才询问闪（A 3.5.1）")
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "放弃闪应被接受")
	session.advance()
	ctx.eq(int(session.store.player(2).health), 3, "该杀仍应正常结算为 1 点伤害")
	ctx.end_test()
