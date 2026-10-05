## F4-A 用例：方天画戟主动声明 1～3 个合法目标（T45／F4-I02；
## A v1.9 3.5.1 / 2.6 / B v1.3.2 15.2 GAP-F3-008；AUD-F4A-Q01 定向修复）。
##
## 断言目标：生成、预览与提交共用同一目标数量／范围／存活／非本人／去重校验；
## 使用者主动声明 1～3 个目标，取消内核自动补齐；非法数量、自身、重复、死亡、
## 范围内不足与「非最后手牌多目标」都被拒绝且零副作用。
## AUD-F4A-Q01 追加断言：本次适用的**杀多目标序列**按既定回合座次规范化
## （从使用者席位起逆时针，A 2.2 第 5 条 / A 2.6 第 5 步 / B 15.2），
## 原始点击顺序不改变规则；预览回显、提交、实际结算与事件记录使用同一序列；
## 只重排杀的多目标，不全局重排其它牌的目标（借刀杀人的辅助目标组合不受影响）。
extends RefCounted

const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const F4A = preload("res://tests/fixtures/f4a_fixture.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")

## 五人身份布局（显式指定，测试不依赖身份洗牌顺序）。
## `_lord_at(seat)` 只把主公挪到目标席位，其余身份保持 1 主公／1 忠臣／2 反贼／1 内奸。
static func _identities_lord_at(lord_seat: int) -> Dictionary:
	var map := {
		1: &"lord", 2: &"loyalist", 3: &"rebel", 4: &"rebel", 5: &"spy",
	}
	match lord_seat:
		1:
			return map
		3:
			return {1: &"spy", 2: &"loyalist", 3: &"lord", 4: &"rebel", 5: &"rebel"}
		4:
			return {1: &"spy", 2: &"loyalist", 3: &"rebel", 4: &"lord", 5: &"rebel"}
		_:
			return map


## T45-G 终局场景的身份布局（官方 5 人组成：1 主公／1 忠臣／2 反贼／1 内奸）。
## 主公在席位 5：其余存活者为席位 1（忠臣）与席位 3（反贼），席位 2（反贼）与
## 席位 4（内奸）已阵亡——因此席位 3 是最后一名非主公阵营成员，其阵亡立即终局。
## 席位 5 起逆时针为 5,4,3,2,1，声明目标 1、3 的规范顺序为 [3,1]（与升序 [1,3] 相反），
## 因此本场景同时守护「座次规范化」与「顺序影响后续结算」两件事。
const TERMINAL_IDENTITIES := {
	1: &"loyalist", 2: &"rebel", 3: &"rebel", 4: &"spy", 5: &"lord",
}


## 建立「席位 1 装备方天画戟 + 只持一张杀」的最后手牌场景（进入出牌阶段）。
func _halberd_last_card_scene(ctx: RefCounted, seed_value: int, card_id: int) -> RefCounted:
	var session: RefCounted = F4A.new_session(seed_value)
	if not Fixture.require_ready(session, ctx, "方天画戟场景"):
		return null
	ctx.expect_ok(Fixture.place_equipment(session, 1, Fixture.C_EQ_FANGTIAN), "置景：装备方天画戟")
	ctx.check(Fixture.give(session, 1, [card_id]), "置景：席位 1 持该杀")
	session.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	if not Fixture.advance_to_play(session):
		ctx.check(false, "应能推进到出牌阶段")
		return null
	return session


## 建立「指定席位为主公（因此由其开始回合）+ 装备方天画戟 + 只持一张杀」的场景，
## 并推进到出牌阶段。需要先改置景状态（体力／存活）的用例必须改用 `_fangtian_prepared`
## 再自行推进：出牌请求发布后改动被依赖状态会使请求令牌失效（B 第 10 章）。
func _halberd_scene_at(
	ctx: RefCounted, seed_value: int, seat_id: int, card_id: int, lord_seat: int
) -> RefCounted:
	var session: RefCounted = _fangtian_prepared(ctx, seed_value, seat_id, card_id, lord_seat)
	if session == null:
		return null
	if not Fixture.advance_to_play(session):
		ctx.check(false, "应能推进到出牌阶段")
		return null
	return session


## 只完成置景（装备、持牌、跳过摸牌），**不推进**：调用方可在推进前安全修改体力／存活。
func _fangtian_prepared(
	ctx: RefCounted, seed_value: int, seat_id: int, card_id: int, lord_seat: int
) -> RefCounted:
	return _fangtian_prepared_ids(
		ctx, seed_value, seat_id, card_id, _identities_lord_at(lord_seat)
	)


## 同上，但允许调用方给出完整身份布局（终局场景需要精确的存活阵营集合）。
func _fangtian_prepared_ids(
	ctx: RefCounted, seed_value: int, seat_id: int, card_id: int, identities: Dictionary
) -> RefCounted:
	var session: RefCounted = Fixture.new_session(seed_value, 5, &"classic_identity_5", {
		"identity_of_seat": identities,
	})
	if not Fixture.require_ready(session, ctx, "方天画戟跨席位场景"):
		return null
	ctx.expect_ok(Fixture.place_equipment(session, seat_id, Fixture.C_EQ_FANGTIAN),
		"置景：席位 %d 装备方天画戟" % seat_id)
	ctx.check(Fixture.give(session, seat_id, [card_id]), "置景：席位 %d 持该杀" % seat_id)
	session.kernel.add_skipped_phase(seat_id, F2Enums.Phase.DRAW)
	return session


func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f4a_halberd_targets")
	_test_seat_ring_contract(ctx)
	_test_declare_one_two_three_targets(ctx)
	_test_reject_self_duplicate_dead_and_over_count(ctx)
	_test_reject_out_of_range_and_non_last_hand(ctx)
	_test_preview_and_submit_share_validation(ctx)
	_test_counter_clockwise_seat_order(ctx)
	_test_slash_attribute_order_parity(ctx)
	_test_order_changes_subsequent_settlement(ctx)


func _declared_targets(session: RefCounted, card_id: int) -> Array:
	var declared: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_CARD_USED):
		if int(record.get("card_id", -1)) == card_id:
			declared = Array(record.get("targets", []))
	return declared


## 事件日志中某张杀的 SLASH_STARTED 目标序列。
func _slash_started_targets(session: RefCounted, card_id: int) -> Array:
	var targets: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_SLASH_STARTED):
		if int(record.get("card_id", -1)) == card_id:
			targets = Array(record.get("targets", []))
	return targets


## 移牌前捕获的最后手牌事实所记录的目标序列。
func _fangtian_capture_targets(session: RefCounted) -> Array:
	var targets: Array = []
	for record in Fixture.actions(session, "fangtianhuaji_last_hand_card_declared"):
		targets = Array(record.get("targets", []))
	return targets


## 实际伤害结算顺序（DAMAGE_APPLIED 的 target_seat_id 序列）。
func _damage_targets(session: RefCounted) -> Array:
	var result: Array = []
	for record in Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED):
		result.append(int(record.get("target_seat_id", -1)))
	return result


## 按已知座次环筛选所选目标（只用于构造期望值；座次环本身另有断言）。
func _ordered_by_ring(ring: Array, chosen: Array) -> Array:
	var ordered: Array = []
	for seat_id in ring:
		if chosen.has(int(seat_id)):
			ordered.append(int(seat_id))
	return ordered


## 座次契约前置：五人局各席位的逆时针环（A 2.2 第 5 条 / 内核既有查询）。
func _test_seat_ring_contract(ctx: RefCounted) -> void:
	ctx.begin_test("T45-0：逆时针座次契约（内核既有座次查询前置）")
	var session: RefCounted = F4A.new_session(7820)
	if not Fixture.require_ready(session, ctx, "座次契约用例"):
		ctx.end_test()
		return
	ctx.eq_int_array(session.kernel.alive_ring_counter_clockwise(1), [1, 5, 4, 3, 2],
		"席位 1 起逆时针应为 1,5,4,3,2")
	ctx.eq_int_array(session.kernel.alive_ring_counter_clockwise(3), [3, 2, 1, 5, 4],
		"席位 3 起逆时针应为 3,2,1,5,4")
	ctx.eq_int_array(session.kernel.alive_ring_counter_clockwise(4), [4, 3, 2, 1, 5],
		"席位 4 起逆时针应为 4,3,2,1,5")
	ctx.end_test()


## 1／2／3 个目标分别声明并全部结算；内核不补齐；声明集合与序列均按座次规范化。
func _test_declare_one_two_three_targets(ctx: RefCounted) -> void:
	ctx.begin_test("T45-A：最后手牌杀按使用者声明 1／2／3 个目标结算且不自动补齐（F4-I02）")
	for count in [1, 2, 3]:
		var session: RefCounted = _halberd_last_card_scene(ctx, 7830 + count, Fixture.C_SHA_BLACK)
		if session == null:
			ctx.end_test()
			return
		var legal: Array = session.kernel.action_validator().legal_targets(
			1, Fixture.C_SHA_BLACK, F2Enums.ActionKind.USE_CARD
		)
		ctx.eq_int_array(legal, [2, 3, 4, 5], "攻击范围 4：四个存活席位都合法（%d 目标用例）" % count)
		var chosen: Array = []
		for index in range(count):
			chosen.append(int(legal[index]))
		# 席位 1 起逆时针为 1,5,4,3,2；声明序列按该座次规范化（AUD-F4A-Q01）。
		var expected: Array = _ordered_by_ring([1, 5, 4, 3, 2], chosen)
		ctx.check(Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, chosen).accepted,
			"声明 %d 个合法目标应被接受" % count)
		session.advance()
		var declared: Array = _declared_targets(session, Fixture.C_SHA_BLACK)
		ctx.eq_int_array(declared, expected,
			"声明 %d 个目标时记录序列必须与提交集合的座次规范化一致（不得自动补齐）" % count)
		var sorted_declared: Array = declared.duplicate()
		sorted_declared.sort()
		var sorted_chosen: Array = chosen.duplicate()
		sorted_chosen.sort()
		ctx.eq_int_array(sorted_declared, sorted_chosen,
			"声明 %d 个目标时目标集合必须与提交完全一致" % count)
		ctx.eq(F4A.action_count(session, "fangtianhuaji_extra_targets"), 0,
			"声明 %d 个目标时不得出现内核自动补齐记录" % count)
		ctx.eq(F4A.action_count(session, "fangtianhuaji_last_hand_card_declared"), 1,
			"应在移牌前捕获一次最后手牌事实（%d 目标用例）" % count)
		var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
		ctx.eq(str(driven["stop_reason"]), "stop_at_turn", "%d 目标路径应收敛" % count)
		ctx.eq(Fixture.event_count(session, EventJournalScript.EVENT_DAMAGE_APPLIED), count,
			"应恰好结算 %d 次伤害" % count)
		ctx.eq_int_array(_damage_targets(session), expected,
			"%d 目标用例的实际结算顺序应与规范化序列一致" % count)
		for seat_id in chosen:
			ctx.check(int(session.store.player(int(seat_id)).health) < 4,
				"被声明的目标 %d 应结算伤害" % int(seat_id))
	ctx.end_test()


## 自身、重复、死亡、超过 3 个目标一律拒绝且零副作用。
func _test_reject_self_duplicate_dead_and_over_count(ctx: RefCounted) -> void:
	ctx.begin_test("T45-B：自身／重复／死亡／第四目标拒绝且零副作用")
	var cases: Array = [
		{"label": "自身", "targets": [2, 1]},
		{"label": "重复", "targets": [2, 3, 2]},
		{"label": "第四目标", "targets": [2, 3, 4, 5]},
		{"label": "不存在的席位", "targets": [2, 9]},
	]
	for index in range(cases.size()):
		var item: Dictionary = cases[index]
		var session: RefCounted = _halberd_last_card_scene(ctx, 7840 + index, Fixture.C_SHA_BLACK)
		if session == null:
			ctx.end_test()
			return
		var before: Dictionary = F4A.state_fingerprint(session)
		var decision: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, item["targets"])
		ctx.check(not decision.accepted, "%s 的目标集合应被拒绝" % str(item["label"]))
		var after: Dictionary = F4A.state_fingerprint(session)
		ctx.eq(str(after), str(before), "%s 被拒绝后状态、区域、日志、RNG 与游标必须不变" % str(item["label"]))

	# 重复项在座次规范化后仍必须被拒绝（规范化保留重复元素，不吞掉重复事实）。
	var dup_session: RefCounted = _halberd_scene_at(ctx, 7851, 3, Fixture.C_SHA_BLACK, 3)
	if dup_session == null:
		ctx.end_test()
		return
	var dup_before: Dictionary = F4A.state_fingerprint(dup_session)
	var dup_decision: RefCounted = Fixture.use_card(dup_session, 3, Fixture.C_SHA_BLACK, [1, 2, 1])
	ctx.check(not dup_decision.accepted, "席位 3 提交含重复项的集合应被拒绝")
	ctx.eq(str(F4A.state_fingerprint(dup_session)), str(dup_before),
		"座次规范化不得吞掉重复项：拒绝后状态必须不变")

	# 死亡目标：先阵亡席位 3，再尝试声明它。
	var dead_session: RefCounted = _halberd_last_card_scene(ctx, 7850, Fixture.C_SHA_BLACK)
	if dead_session == null:
		ctx.end_test()
		return
	dead_session.store.player(3).alive = false
	var legal_after_death: Array = dead_session.kernel.action_validator().legal_targets(
		1, Fixture.C_SHA_BLACK, F2Enums.ActionKind.USE_CARD
	)
	ctx.check(not legal_after_death.has(3), "阵亡角色不得留在合法目标池内（A 2.9）")
	var before_death: Dictionary = F4A.state_fingerprint(dead_session)
	var dead_decision: RefCounted = Fixture.use_card(dead_session, 1, Fixture.C_SHA_BLACK, [2, 3])
	ctx.check(not dead_decision.accepted, "包含阵亡目标的声明应被拒绝")
	ctx.eq(str(F4A.state_fingerprint(dead_session)), str(before_death),
		"阵亡目标被拒绝后状态必须不变")
	ctx.end_test()


## 攻击范围外的目标与非最后手牌的多目标都被拒绝。
func _test_reject_out_of_range_and_non_last_hand(ctx: RefCounted) -> void:
	ctx.begin_test("T45-C：范围外目标与非最后手牌多目标拒绝")
	# 8 人局：方天画戟范围 4；给席位 5 加一马后距离为 5，超出攻击范围。
	var wide: RefCounted = Fixture.new_session(7860, 8, &"classic_identity_8")
	if not Fixture.require_ready(wide, ctx, "方天画戟范围用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(wide, 1, Fixture.C_EQ_FANGTIAN), "置景：装备方天画戟")
	ctx.expect_ok(Fixture.place_equipment(wide, 5, Fixture.C_EQ_DILU), "置景：席位 5 加一马")
	ctx.check(Fixture.give(wide, 1, [Fixture.C_SHA_BLACK]), "置景：席位 1 持杀")
	wide.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(wide), "应能推进到出牌阶段")
	ctx.eq(Fixture.distance_between(wide, 1, 5), 5, "席位 5 有加一马时距离应为 5")
	ctx.eq(Fixture.attack_range_of(wide, 1), 4, "方天画戟攻击范围应为 4")
	var legal: Array = wide.kernel.action_validator().legal_targets(
		1, Fixture.C_SHA_BLACK, F2Enums.ActionKind.USE_CARD
	)
	ctx.check(not legal.has(5), "超出攻击范围的席位 5 不得是合法目标")
	var before: Dictionary = F4A.state_fingerprint(wide)
	var decision: RefCounted = Fixture.use_card(wide, 1, Fixture.C_SHA_BLACK, [2, 4, 5])
	ctx.check(not decision.accepted, "包含范围外目标的声明应被拒绝")
	ctx.eq(str(F4A.state_fingerprint(wide)), str(before), "范围外目标被拒绝后状态必须不变")

	# 非最后手牌：只能声明 1 个目标。
	var pair: RefCounted = F4A.new_session(7861)
	if not Fixture.require_ready(pair, ctx, "非最后手牌用例"):
		ctx.end_test()
		return
	ctx.expect_ok(Fixture.place_equipment(pair, 1, Fixture.C_EQ_FANGTIAN), "置景：装备方天画戟")
	ctx.check(Fixture.give(pair, 1, [Fixture.C_SHA_BLACK, Fixture.C_SHAN_HEART]),
		"置景：席位 1 持杀与另一张手牌")
	pair.kernel.add_skipped_phase(1, F2Enums.Phase.DRAW)
	ctx.check(Fixture.advance_to_play(pair), "应能推进到出牌阶段")
	ctx.eq(pair.kernel.action_validator().max_targets_for_card(1, Fixture.C_SHA_BLACK), 1,
		"非最后手牌时杀的目标上限应保持 1")
	var pair_before: Dictionary = F4A.state_fingerprint(pair)
	var pair_decision: RefCounted = Fixture.use_card(pair, 1, Fixture.C_SHA_BLACK, [2, 3])
	ctx.check(not pair_decision.accepted, "非最后手牌声明 2 个目标应被拒绝")
	ctx.eq(str(F4A.state_fingerprint(pair)), str(pair_before), "拒绝后状态必须不变")
	var single: RefCounted = Fixture.use_card(pair, 1, Fixture.C_SHA_BLACK, [2])
	ctx.check(single.accepted, "非最后手牌声明 1 个目标应被接受")
	pair.advance()
	ctx.eq_int_array(_declared_targets(pair, Fixture.C_SHA_BLACK), [2], "只声明 1 个目标时不得补齐")
	ctx.end_test()


## 预览与最终提交复用同一无副作用核心：预览不改状态，且判定与提交一致。
func _test_preview_and_submit_share_validation(ctx: RefCounted) -> void:
	ctx.begin_test("T45-D：预览与提交共用目标校验且预览无副作用（B 16.3）")
	var session: RefCounted = _halberd_last_card_scene(ctx, 7870, Fixture.C_SHA_BLACK)
	if session == null:
		ctx.end_test()
		return
	var request: RefCounted = Fixture.play_request(session)
	ctx.check(request != null, "应在出牌阶段收到动作询问")
	if request == null:
		ctx.end_test()
		return
	var before: Dictionary = F4A.state_fingerprint(session)
	var legal_preview: Dictionary = session.preview_decision(String(request.request_id), {
		"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": Fixture.C_SHA_BLACK,
		"targets": [2, 3, 4],
	})
	ctx.check(bool(legal_preview.get("ok", false)), "预览 3 个合法目标应判定为可确认")
	ctx.check(bool(legal_preview.get("can_confirm", false)), "预览应给出可确认状态")
	ctx.eq_int_array(Array(legal_preview.get("selected_targets", [])), [4, 3, 2],
		"预览应回显按座次规范化后的已选目标序列")
	var overflow_preview: Dictionary = session.preview_decision(String(request.request_id), {
		"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": Fixture.C_SHA_BLACK,
		"targets": [2, 3, 4, 5],
	})
	ctx.check(not bool(overflow_preview.get("ok", true)), "预览超量目标应判定为非法")
	ctx.check(not bool(overflow_preview.get("can_confirm", true)), "非法预览不得可确认")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before),
		"预览不得改变状态、区域、日志、RNG、修订与输入游标")
	# 提交层使用同一核心：同样的非法集合必须被最终校验拒绝。
	var rejected: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2, 3, 4, 5])
	ctx.check(not rejected.accepted, "提交层必须以同一核心拒绝同一非法集合")
	ctx.eq(str(F4A.state_fingerprint(session)), str(before), "被拒绝后状态仍必须不变")
	var accepted: RefCounted = Fixture.use_card(session, 1, Fixture.C_SHA_BLACK, [2, 3, 4])
	ctx.check(accepted.accepted, "同一预览判定为合法的集合提交应被接受")
	ctx.eq_int_array(Array(accepted.decision.get("targets", [])), [4, 3, 2],
		"提交结果必须与预览回显使用同一规范化序列")
	session.advance()
	ctx.eq_int_array(_declared_targets(session, Fixture.C_SHA_BLACK), [4, 3, 2],
		"记录中的目标序列必须与预览／提交一致")
	ctx.end_test()


## AUD-F4A-Q01：非席位 1 起逆时针规范化、跨座次环、不同点击排列得到同一序列。
func _test_counter_clockwise_seat_order(ctx: RefCounted) -> void:
	ctx.begin_test("T45-E：非席位 1／跨环／不同点击排列的杀多目标座次规范化（AUD-F4A-Q01）")
	# 席位 3 为主公（先行动）。席位 3 起逆时针为 3,2,1,5,4。
	var cases: Array = [
		{"seat": 3, "lord": 3, "ring": [3, 2, 1, 5, 4], "clicked": [1, 2], "expected": [2, 1], "seed": 7900},
		{"seat": 3, "lord": 3, "ring": [3, 2, 1, 5, 4], "clicked": [2, 1], "expected": [2, 1], "seed": 7901},
		{"seat": 3, "lord": 3, "ring": [3, 2, 1, 5, 4], "clicked": [2, 4], "expected": [2, 4], "seed": 7902},
		{"seat": 4, "lord": 4, "ring": [4, 3, 2, 1, 5], "clicked": [5, 1], "expected": [1, 5], "seed": 7903},
		{"seat": 4, "lord": 4, "ring": [4, 3, 2, 1, 5], "clicked": [1, 5], "expected": [1, 5], "seed": 7904},
		{"seat": 4, "lord": 4, "ring": [4, 3, 2, 1, 5], "clicked": [5, 2, 3], "expected": [3, 2, 5], "seed": 7905},
	]
	for item in cases:
		var seat_id := int(item["seat"])
		var session: RefCounted = _halberd_scene_at(
			ctx, int(item["seed"]), seat_id, Fixture.C_SHA_BLACK, int(item["lord"])
		)
		if session == null:
			ctx.end_test()
			return
		var clicked: Array = item["clicked"]
		var expected: Array = item["expected"]
		ctx.eq_int_array(session.kernel.alive_ring_counter_clockwise(seat_id), item["ring"],
			"席位 %d 起逆时针座次应为 %s" % [seat_id, str(item["ring"])])
		var decision: RefCounted = Fixture.use_card(session, seat_id, Fixture.C_SHA_BLACK, clicked)
		ctx.check(decision.accepted, "席位 %d 声明 %s 应被接受" % [seat_id, str(clicked)])
		session.advance()
		ctx.eq_int_array(_declared_targets(session, Fixture.C_SHA_BLACK), expected,
			"席位 %d 点击 %s 应规范化为 %s" % [seat_id, str(clicked), str(expected)])
		ctx.eq_int_array(_fangtian_capture_targets(session), expected,
			"席位 %d 的移牌前捕获应记录同一规范化序列" % seat_id)
		ctx.eq_int_array(_slash_started_targets(session, Fixture.C_SHA_BLACK), expected,
			"席位 %d 的杀帧起始记录应使用同一规范化序列" % seat_id)
		var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
		ctx.eq(str(driven["stop_reason"]), "stop_at_turn", "席位 %d 路径应收敛" % seat_id)
		ctx.eq_int_array(_damage_targets(session), expected,
			"席位 %d 的实际伤害顺序应为 %s" % [seat_id, str(expected)])
	ctx.end_test()


## 普通／火／雷杀一体适用同一规范化（B 15.2：火杀与雷杀同属杀类别）。
func _test_slash_attribute_order_parity(ctx: RefCounted) -> void:
	ctx.begin_test("T45-F：普通／火／雷杀多目标规范化一致且属性正确")
	var definition_ids: Array = [&"sha", &"huosha", &"leisha"]
	var attribute_of := {
		"sha": CardEnums.DamageAttribute.NORMAL,
		"huosha": CardEnums.DamageAttribute.FIRE,
		"leisha": CardEnums.DamageAttribute.THUNDER,
	}
	for index in range(definition_ids.size()):
		var definition_id: StringName = definition_ids[index]
		var ids: Array = Fixture.card_ids_of(definition_id)
		ctx.check(not ids.is_empty(), "牌表中应存在「%s」的实体牌" % String(definition_id))
		if ids.is_empty():
			continue
		var card_id := int(ids[0])
		var session: RefCounted = _halberd_scene_at(ctx, 7910 + index, 3, card_id, 3)
		if session == null:
			ctx.end_test()
			return
		var decision: RefCounted = Fixture.use_card(session, 3, card_id, [1, 2])
		ctx.check(decision.accepted, "席位 3 用最后手牌「%s」声明 1、2 应被接受" % String(definition_id))
		session.advance()
		ctx.eq_int_array(_declared_targets(session, card_id), [2, 1],
			"「%s」声明序列应为 2,1（席位 3 起逆时针）" % String(definition_id))
		var driven: Dictionary = Fixture.auto(session, {"stop_at_turn": 2})
		ctx.eq(str(driven["stop_reason"]), "stop_at_turn", "「%s」路径应收敛" % String(definition_id))
		ctx.eq_int_array(_damage_targets(session), [2, 1],
			"「%s」实际伤害顺序应为 2,1" % String(definition_id))
		ctx.eq(F4A.action_count(session, "fangtianhuaji_extra_targets"), 0,
			"「%s」不得出现内核自动补齐" % String(definition_id))
		ctx.eq(F4A.action_count(session, "fangtianhuaji_last_hand_card_declared"), 1,
			"「%s」应捕获一次最后手牌事实" % String(definition_id))
		var expected_attribute := int(attribute_of[String(definition_id)])
		var applied_attribute := -1
		for record in Fixture.events(session, EventJournalScript.EVENT_DAMAGE_APPLIED):
			applied_attribute = int(record.get("attribute", -1))
		ctx.eq(applied_attribute, expected_attribute,
			"「%s」伤害属性应为 %d" % [String(definition_id), expected_attribute])
	ctx.end_test()


## AUD-F4A-Q01：顺序影响后续结算——先结算的目标死亡触发终局 → 后续目标不再受伤。
func _test_order_changes_subsequent_settlement(ctx: RefCounted) -> void:
	ctx.begin_test("T45-G：结算顺序改变后续结算（终局截断后续目标；A 2.6 第 5 步 / B 14.4）")
	# 主公在席位 5；席位 2（反贼）与席位 4（内奸）已阵亡，因此席位 3（反贼）是
	# 最后一名非主公阵营成员：其阵亡立即终局（判定表第 1 行）。席位 1 是忠臣。
	# 席位 5 起逆时针（存活席位 1、3、5）为 5,3,1：点击 [1,3] 必须规范化为 [3,1]，
	# 于是先结算席位 3 → 终局 → 后结算的席位 1 不应受伤（修复前按升序会先结算 1）。
	# 置景（阵亡／体力）必须在出牌请求发布**之前**完成，否则请求令牌会因依赖状态变化而失效。
	var terminal: RefCounted = _fangtian_prepared_ids(
		ctx, 7920, 5, Fixture.C_SHA_BLACK, TERMINAL_IDENTITIES
	)
	if terminal == null:
		ctx.end_test()
		return
	terminal.store.player(2).alive = false
	terminal.store.player(4).alive = false
	terminal.store.player(3).health = 1
	var health_before_1: int = int(terminal.store.player(1).health)
	ctx.check(Fixture.advance_to_play(terminal), "应能推进到出牌阶段（终局场景）")
	ctx.eq_int_array(terminal.kernel.alive_ring_counter_clockwise(5), [5, 3, 1],
		"存活席位环应为 5,3,1（席位 2、4 已阵亡）")
	var decision: RefCounted = Fixture.use_card(terminal, 5, Fixture.C_SHA_BLACK, [1, 3])
	ctx.check(decision.accepted, "先结算者终局的场景声明 1、3 应被接受")
	terminal.advance()
	ctx.eq_int_array(_declared_targets(terminal, Fixture.C_SHA_BLACK), [3, 1],
		"点击 1、3 应按座次规范化为 3、1")
	var driven: Dictionary = Fixture.auto(terminal, {"stop_at_turn": 2})
	ctx.check(str(driven["stop_reason"]).begins_with("no_request"),
		"先结算目标触发终局后应收敛（实际 %s）" % str(driven["stop_reason"]))
	ctx.eq_int_array(_damage_targets(terminal), [3],
		"终局发生后不得再结算后续目标：只应有席位 3 的伤害")
	ctx.eq(int(terminal.store.player(1).health), health_before_1,
		"后结算的席位 1 不得受伤（不得因顺序不同而改变结果）")
	ctx.eq(Fixture.event_count(terminal, EventJournalScript.EVENT_GAME_FINISHED), 1,
		"杀死最后一名非主公阵营成员应产生一次终局")
	ctx.check(terminal.state.frames.is_empty(), "终局技术收尾后不得残留结算帧")
	var damage_after: int = Fixture.event_count(terminal, EventJournalScript.EVENT_DAMAGE_APPLIED)
	var advance: RefCounted = terminal.advance()
	ctx.eq(String(advance.status), "FINISHED", "终局后推进应直接返回 FINISHED")
	ctx.eq(Fixture.event_count(terminal, EventJournalScript.EVENT_DAMAGE_APPLIED), damage_after,
		"终局后不得再产生伤害")
	ctx.check(terminal.pending_request() == null, "终局后不得再产生待答请求")

	# 对照：同一座次与身份（但内奸仍存活、首目标不被击杀）→ 两个目标都按 [3,1] 依次结算。
	var control: RefCounted = _fangtian_prepared_ids(
		ctx, 7921, 5, Fixture.C_SHA_BLACK, TERMINAL_IDENTITIES
	)
	if control == null:
		ctx.end_test()
		return
	control.store.player(2).alive = false
	control.store.player(3).health = 4
	ctx.check(Fixture.advance_to_play(control), "应能推进到出牌阶段（对照场景）")
	var control_decision: RefCounted = Fixture.use_card(control, 5, Fixture.C_SHA_BLACK, [1, 3])
	ctx.check(control_decision.accepted, "对照场景声明 1、3 应被接受")
	control.advance()
	var control_driven: Dictionary = Fixture.auto(control, {"stop_at_turn": 2})
	ctx.eq(str(control_driven["stop_reason"]), "stop_at_turn", "对照场景应收敛")
	ctx.eq_int_array(_damage_targets(control), [3, 1],
		"对照场景应按规范化顺序依次结算 3、1")
	ctx.eq(int(control.store.player(1).health), health_before_1 - 1,
		"对照场景中后结算目标必须实际受伤（证明截断确由终局造成）")
	ctx.eq(Fixture.event_count(control, EventJournalScript.EVENT_GAME_FINISHED), 0,
		"对照场景不应触发终局")
	ctx.end_test()
