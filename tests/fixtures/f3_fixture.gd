## F3 测试夹具：在 F2 夹具之上补充 F3 全量卡牌机制所需的置景、驱动与查询辅助。
##
## 依据：F3 实施交接单 v1.2「F3 实施范围与交付要求」；archive/阶段实施与测试证据/F3_实施记录.md 第 1 节
##       （冻结的公共接口契约）；A v1.8 2.6（逐目标无懈与先无懈后目标响应）／2.8～2.12／
##       3.2～3.6／附录 E（T31～T42）；B v1.2 第 11 章 F3 范围与第 14 章增量契约；
##       P-007 v1.1 变更 1～6；GAP-008（测试占位数据只经专用测试入口）。
##
## 说明：
## - 测试一律经 F2Fixture.new_session → create_default_test_f2_session（专用测试入口）建立会话，
##   使用 GAP-008 已获准的测试占位角色与 tests/fixtures/treasure_test_cards.json 测试宝物，
##   不进入正式武将池与正式内容清单。
## - 本夹具只组合调用 F2Fixture，不修改 F2 夹具；不引入 class_name；不使用动态调用。
## - 所有辅助保持确定性：只在固定种子上置景，比较前先排序，不依赖字典遍历顺序。
extends RefCounted

const F2Fixture = preload("res://tests/fixtures/f2_fixture.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const VersionDeclaration = preload("res://src/version_declaration.gd")
const GameSessionScript = preload("res://src/rules/state/game_session.gd")

## F3 测试默认种子（确定性；A 7.3 DT-01～DT-04）。
const DEFAULT_SEED := 20260930
## F3 测试默认席位数（经典身份局 5 人局）。
const DEFAULT_SEATS := 5

## ============================================================
## 固定实体牌（entity instance）常量：来自 data/cards/basic_deck_160.json
## 录入顺序为 花色（黑桃→红桃→梅花→方块）× 点数（A→K），instance_id 即录入序号。
## 置景使用固定实体 ID，保证用例不依赖洗牌顺序。
## ============================================================

## 基本牌实体。
const C_SHA_BLACK := 21          ## 黑桃7 杀（黑色杀；仁王盾判定用）
const C_SHA_RED := 140           ## 方块7 杀（红色杀）
const C_SHAN_HEART := 44         ## 红桃2 闪
const C_TAO_HEART := 47          ## 红桃3 桃
const C_JIU_A := 10              ## 黑桃3 酒
const C_JIU_B := 28              ## 黑桃9 酒

## 无懈可击实体（黑桃J／黑桃K／红桃A／梅花Q／梅花K）。
const C_WUXIE_A := 32
const C_WUXIE_B := 40
const C_WUXIE_C := 43
const C_WUXIE_D := 116
const C_WUXIE_E := 119

## 普通锦囊实体。
const C_GUOHE := 8               ## 黑桃3 过河拆桥
const C_TIESUO := 34             ## 黑桃J 铁索连环
const C_SHUNSHOU := 9            ## 黑桃3 顺手牵羊
const C_WUZHONG := 60            ## 红桃7 无中生有
const C_JUEDOU := 2              ## 黑桃A 决斗
const C_NANMAN := 20             ## 黑桃7 南蛮入侵
const C_HUOGONG := 46            ## 红桃2 火攻
const C_JIEDAO := 115            ## 梅花Q 借刀杀人
const C_WUGU := 48               ## 红桃3 五谷丰登
const C_WANJIAN := 42            ## 红桃A 万箭齐发
const C_TAOYUAN := 41            ## 红桃A 桃园结义

## 延时锦囊实体。
const C_LEBUSISHU := 17          ## 黑桃6 乐不思蜀
const C_BINGLIANG := 31          ## 黑桃10 兵粮寸断
const C_SHANDIAN := 1            ## 黑桃A 闪电

## 判定牌实体（置顶主牌堆以固定判定结果）。
const C_JUDGE_SPADE_A := 1       ## 黑桃A：乐/兵粮失败、闪电不触发
const C_JUDGE_SPADE_2 := 4       ## 黑桃2：闪电触发（黑桃 2～9）、八卦阵黑色
const C_JUDGE_HEART := 44        ## 红桃2：乐不思蜀通过、八卦阵红色
const C_JUDGE_DIAMOND := 124     ## 方块2：八卦阵红色
const C_JUDGE_CLUB := 81         ## 梅花A：兵粮寸断通过

## 装备牌实体（11 武器 + 4 防具 + 4 加一马 + 3 减一马 = 22 个牌名）。
const C_EQ_ZHUGELIANNU := 81     ## 梅花A 诸葛连弩（武器，范围 1）
const C_EQ_CIXIONG := 5          ## 黑桃2 雌雄双股剑（武器，范围 2）
const C_EQ_QINGGANG := 18        ## 黑桃6 青釭剑（武器，范围 2）
const C_EQ_HANBING := 6          ## 黑桃2 寒冰剑（武器，范围 2）
const C_EQ_GUDING := 3           ## 黑桃A 古锭刀（武器，范围 2）
const C_EQ_QINGLONG := 14        ## 黑桃5 青龙偃月刀（武器，范围 3）
const C_EQ_ZHANGBA := 35         ## 黑桃Q 丈八蛇矛（武器，范围 3）
const C_EQ_GUANSHI := 134        ## 方块5 贯石斧（武器，范围 3）
const C_EQ_FANGTIAN := 155       ## 方块Q 方天画戟（武器，范围 4）
const C_EQ_ZHUQUE := 123         ## 方块A 朱雀羽扇（武器，范围 4）
const C_EQ_QILIN := 53           ## 红桃5 麒麟弓（武器，范围 5）
const C_EQ_BAGUA := 4            ## 黑桃2 八卦阵（防具）
const C_EQ_TENGJIA := 7          ## 黑桃2 藤甲（防具）
const C_EQ_RENWANG := 86         ## 梅花2 仁王盾（防具）
const C_EQ_BAIYIN := 83          ## 梅花A 白银狮子（防具）
const C_EQ_DILU := 94            ## 梅花5 的卢（加一马）
const C_EQ_JUEYING := 15         ## 黑桃5 绝影（加一马）
const C_EQ_ZHUAHUANG := 78       ## 红桃K 爪黄飞电（加一马）
const C_EQ_HUALIU := 160         ## 方块K 骅骝（加一马）
const C_EQ_CHITU := 54           ## 红桃5 赤兔（减一马）
const C_EQ_DAWAN := 38           ## 黑桃K 大宛（减一马）
const C_EQ_ZIXING := 159         ## 方块K 紫骍（减一马）

## 22 张装备牌名的完整置景表：{instance_id, definition_id, slot, attack_range 或 -1}。
## 覆盖 A v1.8 3.5 全部装备牌名（3.5.1 武器 11 / 3.5.2 防具 4 / 3.5.3 坐骑 7）。
const EQUIPMENT_CASES := [
	{"instance_id": C_EQ_ZHUGELIANNU, "definition_id": "zhugeliannu", "slot": CardEnums.EquipSlot.WEAPON, "range": 1},
	{"instance_id": C_EQ_CIXIONG, "definition_id": "cixiongshuanggujian", "slot": CardEnums.EquipSlot.WEAPON, "range": 2},
	{"instance_id": C_EQ_QINGGANG, "definition_id": "qinggangjian", "slot": CardEnums.EquipSlot.WEAPON, "range": 2},
	{"instance_id": C_EQ_HANBING, "definition_id": "hanbingjian", "slot": CardEnums.EquipSlot.WEAPON, "range": 2},
	{"instance_id": C_EQ_GUDING, "definition_id": "gudingdao", "slot": CardEnums.EquipSlot.WEAPON, "range": 2},
	{"instance_id": C_EQ_QINGLONG, "definition_id": "qinglongyanyuedao", "slot": CardEnums.EquipSlot.WEAPON, "range": 3},
	{"instance_id": C_EQ_ZHANGBA, "definition_id": "zhangbashemao", "slot": CardEnums.EquipSlot.WEAPON, "range": 3},
	{"instance_id": C_EQ_GUANSHI, "definition_id": "guanshifu", "slot": CardEnums.EquipSlot.WEAPON, "range": 3},
	{"instance_id": C_EQ_FANGTIAN, "definition_id": "fangtianhuaji", "slot": CardEnums.EquipSlot.WEAPON, "range": 4},
	{"instance_id": C_EQ_ZHUQUE, "definition_id": "zhuqueyushan", "slot": CardEnums.EquipSlot.WEAPON, "range": 4},
	{"instance_id": C_EQ_QILIN, "definition_id": "qilingong", "slot": CardEnums.EquipSlot.WEAPON, "range": 5},
	{"instance_id": C_EQ_BAGUA, "definition_id": "baguazhen", "slot": CardEnums.EquipSlot.ARMOR, "range": -1},
	{"instance_id": C_EQ_TENGJIA, "definition_id": "tengjia", "slot": CardEnums.EquipSlot.ARMOR, "range": -1},
	{"instance_id": C_EQ_RENWANG, "definition_id": "renwangdun", "slot": CardEnums.EquipSlot.ARMOR, "range": -1},
	{"instance_id": C_EQ_BAIYIN, "definition_id": "baiyinshizi", "slot": CardEnums.EquipSlot.ARMOR, "range": -1},
	{"instance_id": C_EQ_DILU, "definition_id": "dilu", "slot": CardEnums.EquipSlot.MOUNT_PLUS, "range": -1},
	{"instance_id": C_EQ_JUEYING, "definition_id": "jueying", "slot": CardEnums.EquipSlot.MOUNT_PLUS, "range": -1},
	{"instance_id": C_EQ_ZHUAHUANG, "definition_id": "zhuahuangfeidian", "slot": CardEnums.EquipSlot.MOUNT_PLUS, "range": -1},
	{"instance_id": C_EQ_HUALIU, "definition_id": "hualiu", "slot": CardEnums.EquipSlot.MOUNT_PLUS, "range": -1},
	{"instance_id": C_EQ_CHITU, "definition_id": "chitu", "slot": CardEnums.EquipSlot.MOUNT_MINUS, "range": -1},
	{"instance_id": C_EQ_DAWAN, "definition_id": "dawan", "slot": CardEnums.EquipSlot.MOUNT_MINUS, "range": -1},
	{"instance_id": C_EQ_ZIXING, "definition_id": "zixing", "slot": CardEnums.EquipSlot.MOUNT_MINUS, "range": -1},
]

## 基础牌堆 43 个牌名（6 基本 + 12 普通锦囊 + 3 延时锦囊 + 22 装备）。
## 覆盖矩阵由各用例注释标注；本常量供「牌名全集」一致性用例使用。
const BASIC_NAMES := ["sha", "huosha", "leisha", "shan", "tao", "jiu"]
const INSTANT_TRICK_NAMES := [
	"wuxiekeji", "guohechaiqiao", "tiesuolianhuan", "shunshouqianyang", "wuzhongshengyou",
	"juedou", "nanmanruqin", "huogong", "jiedaosharen", "wugufengdeng", "wanjianqifa",
	"taoyuanjieyi",
]
const DELAYED_TRICK_NAMES := ["lebusishu", "bingliangcunduan", "shandian"]
const EQUIPMENT_NAMES := [
	"zhugeliannu", "cixiongshuanggujian", "qinggangjian", "hanbingjian", "gudingdao",
	"qinglongyanyuedao", "zhangbashemao", "guanshifu", "fangtianhuaji", "zhuqueyushan",
	"qilingong", "baguazhen", "tengjia", "renwangdun", "baiyinshizi", "dilu", "jueying",
	"zhuahuangfeidian", "hualiu", "chitu", "dawan", "zixing",
]


# ============================================================
# 会话与置景
# ============================================================

## 建立 F3 测试会话（专用测试入口；默认不发起始手牌，保证置景确定性）。
static func new_session(
	seed_value: int = DEFAULT_SEED,
	seat_count: int = DEFAULT_SEATS,
	mode_id: StringName = &"classic_identity_5",
	options: Dictionary = {}
) -> RefCounted:
	var merged: Dictionary = {"deal_starting_hands": false}
	for key in options.keys():
		merged[key] = options[key]
	return F2Fixture.new_session(seed_value, seat_count, mode_id, merged)


## 断言会话已建立（转发 F2 夹具）。
static func require_ready(session: RefCounted, ctx: RefCounted, label: String) -> bool:
	return F2Fixture.require_ready(session, ctx, label)


## 生成对当前待答请求的答复字典（转发 F2 夹具；CHOOSE_OPTION 等语义答复构造用）。
static func answer(session: RefCounted, payload: Dictionary) -> Dictionary:
	return F2Fixture.answer(session, payload)


## 把指定实体牌强制放入某席位手牌（开局装配；不产生规则效果）。
static func give(session: RefCounted, seat_id: int, card_ids: Array) -> bool:
	return F2Fixture.force_move_to_hand(session, seat_id, card_ids)


## 取某牌名在 160 张牌表中的全部实体牌 ID（升序）。
static func card_ids_of(definition_id: StringName) -> Array:
	return F2Fixture.deck_card_ids_by_definition(0, definition_id)


## 把某牌名的前 count 张实体牌放入某席位手牌；返回实际放入的牌 ID（升序）。
static func give_definition(
	session: RefCounted, seat_id: int, definition_id: StringName, count: int = 1
) -> Array:
	var ids: Array = card_ids_of(definition_id)
	var take: Array = []
	for index in range(mini(count, ids.size())):
		take.append(int(ids[index]))
	if not take.is_empty():
		give(session, seat_id, take)
	take.sort()
	return take


## 把一张牌移动到某个区域（通用置景；allow_replacement 只在装备区有意义）。
static func move_to_zone(
	session: RefCounted, card_id: int, target_zone_id: StringName,
	allow_replacement: bool = false
) -> RefCounted:
	var instance: RefCounted = session.store.card(card_id)
	if instance == null:
		return session.zones.make_request(&"", &"", [], &"test_setup").duplicate()
	return session.zones.move_cards(session.zones.make_request(
		instance.current_zone_id, target_zone_id, [card_id], &"test_setup", allow_replacement
	))


## 把一张装备牌放入某席位装备区（同类型顶替需 allow_replacement=true）。
static func place_equipment(
	session: RefCounted, seat_id: int, card_id: int
) -> RefCounted:
	var player: RefCounted = session.store.player(seat_id)
	return move_to_zone(session, card_id, player.equipment_zone_id, true)


## 把一张延时锦囊放入某席位判定区，并登记原始使用者锚点（B 14.1）。
## p_origin_seat 为 -1 时不登记锚点（用于验证缺少锚点的显式错误出口）。
static func place_judgment(
	session: RefCounted, seat_id: int, card_id: int, origin_seat: int = -1
) -> RefCounted:
	var player: RefCounted = session.store.player(seat_id)
	var move: RefCounted = move_to_zone(session, card_id, player.judgment_zone_id, false)
	if move.ok and origin_seat >= 0:
		session.kernel.note_effect_origin(card_id, origin_seat)
	return move


## 把一张宝物牌放入某席位宝物区（TR-05：无上限、不顶替）。
static func place_treasure(session: RefCounted, seat_id: int, card_id: int) -> RefCounted:
	var player: RefCounted = session.store.player(seat_id)
	return move_to_zone(session, card_id, player.treasure_zone_id, false)


## 把一张牌置为主牌堆顶（判定自然翻出用；A 2.10 第 1 步）。
## 目标牌已在堆顶时不做任何移动；否则**只改牌堆内部次序**（把目标牌与堆顶牌交换位置）。
## 这样不会把牌堆其它牌移入弃牌堆，因而不会触发「弃牌堆重洗回主牌堆」（A 3.0.2 第 3 条），
## 避免判定牌在观察点被重洗回牌堆造成的假失败。
static func place_on_deck_top(session: RefCounted, card_id: int) -> bool:
	var deck: RefCounted = session.store.zone(ZoneIds.MAIN_DECK)
	if deck == null or deck.size() == 0:
		return false
	var ids: Array = []
	for value in deck.card_ids_copy():
		ids.append(int(value))
	var index: int = ids.find(card_id)
	if index == 0:
		return true
	if index < 0:
		# 该牌不在主牌堆（例如测试宝物来自场外牌堆 `zone:out_of_game:*`）：
		# 先把它移入主牌堆**堆尾**，再与堆顶互换。牌堆其它牌不动，因此不会触发
		# 「弃牌堆重洗回主牌堆」（A 3.0.2 第 3 条）。
		var instance: RefCounted = session.store.card(card_id)
		if instance == null:
			return false
		var into_deck: RefCounted = session.zones.move_cards(session.zones.make_request(
			instance.current_zone_id, ZoneIds.MAIN_DECK, [card_id],
			&"test_setup_deck_top", false
		))
		if not into_deck.ok:
			return false
		ids = []
		for value in deck.card_ids_copy():
			ids.append(int(value))
		index = ids.find(card_id)
		if index <= 0:
			return index == 0
	# 堆内交换：目标牌与堆顶互换，牌堆张数与其它区域均不变。
	var top_card_id := int(ids[0])
	deck.card_ids[0] = card_id
	deck.card_ids[index] = top_card_id
	return true


## 直接设置体力（测试置景：精确构造濒死与受伤；规范写入入口为伤害帧/heal）。
static func set_health(session: RefCounted, seat_id: int, health: int) -> void:
	var player: RefCounted = session.store.player(seat_id)
	if player != null:
		player.health = health


## 在牌堆中按条件选一张牌置为堆顶（判定自然翻出用）。
## 只移动牌堆内的牌，不改变任何角色的手牌与体力，因此不会使已发布的待答请求令牌失效
## （请求令牌由依赖卡牌与依赖席位的实时事实派生，B 第 10 章）。
## p_mode ∈ {"red", "black", "not_heart", "not_club", "not_spade_2_9"}；
## 返回选中的实体牌 ID，无匹配返回 -1。
static func set_deck_top_matching(session: RefCounted, mode: String) -> int:
	var deck: RefCounted = session.store.zone(ZoneIds.MAIN_DECK)
	if deck == null:
		return -1
	var ids: Array = []
	for value in deck.card_ids_copy():
		ids.append(int(value))
	for index in range(ids.size()):
		var card_id := int(ids[index])
		if not _judgment_card_matches(session, card_id, mode):
			continue
		if index > 0:
			var above: Array = []
			for offset in range(index):
				above.append(int(ids[offset]))
			var move: RefCounted = session.zones.move_cards(session.zones.make_request(
				ZoneIds.MAIN_DECK, ZoneIds.DISCARD_PILE, above, &"test_setup_deck_top", false
			))
			if not move.ok:
				return -1
		return card_id
	return -1


## 判定牌候选是否满足条件记号（花色与点数条件）。
static func _judgment_card_matches(session: RefCounted, card_id: int, mode: String) -> bool:
	var instance: RefCounted = session.store.card(card_id)
	if instance == null or not instance.has_suit():
		return false
	var suit := int(instance.suit)
	var rank := int(instance.rank)
	var is_red: bool = suit == CardEnums.Suit.HEART or suit == CardEnums.Suit.DIAMOND
	var is_spade_2_9: bool = suit == CardEnums.Suit.SPADE and rank >= 2 and rank <= 9
	match mode:
		"red":
			return is_red
		"black":
			return not is_red
		"not_heart":
			return suit != CardEnums.Suit.HEART
		"not_club":
			return suit != CardEnums.Suit.CLUB
		"not_spade_2_9":
			return not is_spade_2_9
		_:
			return false


## 设置横置状态（走内核统一入口）。
static func set_chained(session: RefCounted, seat_id: int, value: bool) -> void:
	session.kernel.set_chained(seat_id, value)


## 设置翻面状态（走内核统一入口）。
static func set_flipped(session: RefCounted, seat_id: int, value: bool) -> void:
	session.kernel.set_flipped(seat_id, value)


## 取某牌名定义（内容清单）。
static func definition_of(session: RefCounted, definition_id: StringName) -> RefCounted:
	return session.catalog.definition(definition_id)


# ============================================================
# 查询
# ============================================================

## 当前帧栈游标清单（转发 F2 夹具）。
static func frame_cursors(session: RefCounted) -> Array:
	return F2Fixture.frame_cursors(session)


## 按帧 ID 取栈内帧；不存在返回 null。
static func find_frame(session: RefCounted, frame_id: int) -> RefCounted:
	return session.kernel.stack.find(frame_id)


## 按帧 ID 取游标状态字典；不存在返回空字典。
static func cursor_of(session: RefCounted, frame_id: int) -> Dictionary:
	var frame: RefCounted = find_frame(session, frame_id)
	if frame == null:
		return {}
	return frame.cursor_state()


## 全部效果作用域 ID（升序）。
static func scope_ids(session: RefCounted) -> Array:
	var ids: Array = []
	for key in session.state.effect_scopes.keys():
		ids.append(int(key))
	ids.sort()
	return ids


## 某事件类型的全部记录（按提交顺序）。
static func events(session: RefCounted, event_type: StringName) -> Array:
	return session.journal.by_type(event_type)


## 某事件类型的条数。
static func event_count(session: RefCounted, event_type: StringName) -> int:
	return session.journal.by_type(event_type).size()


## 事件类型序列（提交顺序）。
static func event_types(session: RefCounted) -> Array:
	return F2Fixture.event_types(session)


## 取 PHASE_ACTION 事件中 action 字段等于给定值的事件（按提交顺序）。
static func actions(session: RefCounted, action: String) -> Array:
	var result: Array = []
	for record in events(session, EventJournalScript.EVENT_PHASE_ACTION):
		if str(record.get("action", "")) == action:
			result.append(record)
	return result


## 按原因标记取「真实发布过」的 CHOICE_REQUESTED 事件（按发布顺序）。
## 与自动驱动的 asks 不同：日志对每个请求只记录一次，因此不会把「上一轮已记录、
## 尚未答复」的同一请求重复计数（跨轮或分段驱动时必须用它统计真实询问次数）。
static func published_requests(session: RefCounted, reason: String) -> Array:
	var result: Array = []
	for record in events(session, EventJournalScript.EVENT_CHOICE_REQUESTED):
		var item: Dictionary = record
		if str((item.get("context", {}) as Dictionary).get("reason", "")) == reason:
			result.append(item)
	return result


## 从已发布请求记录中筛选上下文某字段等于给定值的记录（不改变发布顺序）。
static func requests_where(requests: Array, field: String, value: Variant) -> Array:
	var result: Array = []
	for record in requests:
		var item: Dictionary = record
		if (item.get("context", {}) as Dictionary).get(field, null) == value:
			result.append(item)
	return result


## 从已发布请求记录中取接收席位序列（按发布顺序）。
static func request_seats(requests: Array) -> Array:
	var result: Array = []
	for record in requests:
		result.append(int((record as Dictionary).get("seat_id", -1)))
	return result


## PHASE_ACTION 事件中 action 与某字段值同时命中的条数。
static func action_count_where(
	session: RefCounted, action: String, field: String, value: Variant
) -> int:
	var count := 0
	for record in actions(session, action):
		if (record as Dictionary).get(field, null) == value:
			count += 1
	return count


## 某事件类型在日志中的下标序列（用于断言先后顺序，不依赖字典顺序）。
static func event_indexes(session: RefCounted, event_type: StringName) -> Array:
	var result: Array = []
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) == String(event_type):
			result.append(index)
	return result


## 首个满足 action 的事件在日志中的下标；不存在返回 -1。
static func first_action_index(
	session: RefCounted, action: String, seat_id: int = -1
) -> int:
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) != "PHASE_ACTION":
			continue
		if str(record.get("action", "")) != action:
			continue
		if seat_id >= 0 and int(record.get("seat_id", -1)) != seat_id:
			continue
		return index
	return -1


## 首个满足 action 与目标席位的事件下标；不存在返回 -1。
static func first_action_index_for_target(
	session: RefCounted, action: String, target_seat_id: int
) -> int:
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) != "PHASE_ACTION":
			continue
		if str(record.get("action", "")) != action:
			continue
		if int(record.get("target_seat_id", -1)) != target_seat_id:
			continue
		return index
	return -1


## PHASE_ACTION 事件中 action 与某字段值同时命中的首个下标；不存在返回 -1。
static func action_index_where(
	session: RefCounted, action: String, field: String, value: Variant
) -> int:
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) != "PHASE_ACTION":
			continue
		if str(record.get("action", "")) != action:
			continue
		if record.get(field, null) != value:
			continue
		return index
	return -1


## 某事件类型中 target_seat_id 命中给定席位的首个下标；不存在返回 -1。
static func first_event_index_for_target(
	session: RefCounted, event_type: StringName, target_seat_id: int
) -> int:
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) != String(event_type):
			continue
		if int(record.get("target_seat_id", -1)) != target_seat_id:
			continue
		return index
	return -1


## 首个 CHOICE_REQUESTED 中上下文原因与接收席位同时命中的下标；不存在返回 -1。
static func first_request_index_for(
	session: RefCounted, reason: String, seat_id: int
) -> int:
	for index in range(session.journal.events.size()):
		var record: Dictionary = session.journal.events[index]
		if str(record.get("type", "")) != "CHOICE_REQUESTED":
			continue
		if int(record.get("seat_id", -1)) != seat_id:
			continue
		var context: Dictionary = record.get("context", {})
		if str(context.get("reason", "")) != reason:
			continue
		return index
	return -1


## 从「询问记录」中取第 n 个满足原因标记的席位；不存在返回 -1。
static func ask_seat(asks: Array, reason: String, occurrence: int = 0) -> int:
	var found := 0
	for record in asks:
		var item: Dictionary = record
		if str(item.get("reason", "")) != reason:
			continue
		if found == occurrence:
			return int(item.get("seat_id", -1))
		found += 1
	return -1


## 从「询问记录」中取全部满足原因标记的席位（提交顺序）。
static func ask_seats(asks: Array, reason: String) -> Array:
	var result: Array = []
	for record in asks:
		var item: Dictionary = record
		if str(item.get("reason", "")) == reason:
			result.append(int(item.get("seat_id", -1)))
	return result


## 从「询问记录」中取某个受影响目标的全部无懈询问席位（提交顺序）。
static func asks_for_affected(asks: Array, affected_seat_id: int) -> Array:
	var result: Array = []
	for record in asks:
		var item: Dictionary = record
		if str(item.get("reason", "")) != "nullify_window":
			continue
		if int((item.get("context", {}) as Dictionary).get("affected_seat_id", -1)) != affected_seat_id:
			continue
		result.append(int(item.get("seat_id", -1)))
	return result


## 取某受影响目标的原锦囊作用域（TRICK_TARGET；scope_id 最小者）。
static func scope_of_affected(session: RefCounted, affected_seat_id: int) -> RefCounted:
	for scope_id in scope_ids(session):
		var scope: RefCounted = session.kernel.scope(int(scope_id))
		if scope == null:
			continue
		if scope.kind_token() != "TRICK_TARGET":
			continue
		if int(scope.affected_seat_id) == affected_seat_id:
			return scope
	return null


## 取第一个指定种类的作用域（scope_id 最小者）。
static func scope_of_kind(session: RefCounted, kind_token: String) -> RefCounted:
	for scope_id in scope_ids(session):
		var scope: RefCounted = session.kernel.scope(int(scope_id))
		if scope != null and scope.kind_token() == kind_token:
			return scope
	return null


## 从「询问记录」中取全部满足原因标记的上下文（提交顺序）。
static func ask_contexts(asks: Array, reason: String) -> Array:
	var result: Array = []
	for record in asks:
		var item: Dictionary = record
		if str(item.get("reason", "")) == reason:
			result.append((item.get("context", {}) as Dictionary).duplicate(true))
	return result


## 手牌中某牌名的实体牌 ID（升序）。
static func hand_ids_of(
	session: RefCounted, seat_id: int, definition_id: StringName
) -> Array:
	return F2Fixture.hand_card_ids_of(session, seat_id, definition_id)


# ============================================================
# 自动驱动（确定性；只经统一询问入口 submit_decision）
# ============================================================

## 自动推进直到无请求 / 终局 / 预算耗尽 / 遇到未处理请求。
## p_opts 支持的键：
##   nullify_plan   ：Array[Dictionary]，元素 {"seat": int, "card_id": int（可省，缺省用首个候选）}；
##                    轮到该席位询问无懈时使用该牌，否则放弃。计划用尽后一律放弃。
##   response_plan  ：Array[Dictionary]，元素 {"seat": int, "card_id": int（可省）}；
##                    目标响应（出杀/出闪/借刀命令/决斗）使用该牌，否则放弃。
##   rescue_plan    ：Array[Dictionary]，元素 {"seat": int, "card_id": int} 或
##                    {"seat": int, "prefer": "jiu"/"tao"}；救援询问使用该牌，否则放弃。
##   option_plan    ：Array[Dictionary]，元素 {"seat": int, "option": String}；
##                    选项类询问提交该选项，否则取候选首项。
##   pin_dian_plan  ：Array[Dictionary]，元素 {"seat": int, "card_id": int（可省）}。
##   judgment_suit  ：宝物判定的花色记号（默认 "spade"）。
##   judgment_rank  ：宝物判定的点数（默认 7）。
##   stop_at_turn   ：>=0 时，到达该回合序号的第一个请求时立即停止（不再答复）。
##   stop_at_reason ：非空时，遇到该原因标记的请求时立即停止（不再答复）。
## 返回 {"asks": Array, "stop_reason": String, "request": RefCounted}。
static func auto(session: RefCounted, p_opts: Dictionary = {}, limit: int = 300) -> Dictionary:
	var asks: Array = []
	var stop_reason := ""
	var nullify_plan: Array = p_opts.get("nullify_plan", [])
	var response_plan: Array = p_opts.get("response_plan", [])
	var rescue_plan: Array = p_opts.get("rescue_plan", [])
	var option_plan: Array = p_opts.get("option_plan", [])
	var pin_dian_plan: Array = p_opts.get("pin_dian_plan", [])
	var p_harvest_plan: Array = p_opts.get("harvest_plan", [])
	var judgment_suit := str(p_opts.get("judgment_suit", "spade"))
	var judgment_rank := int(p_opts.get("judgment_rank", 7))
	var stop_at_turn := int(p_opts.get("stop_at_turn", -1))
	var stop_at_reason := str(p_opts.get("stop_at_reason", ""))
	var guard := 0
	while guard < limit:
		guard += 1
		var advance: RefCounted = session.advance()
		var request: RefCounted = session.pending_request()
		if request == null:
			# 明确区分「正常收敛（无请求）」与「引擎错误」：把错误码与消息带进停止原因，
			# 便于测试直接看到失败位置（不是靠猜）。
			if String(advance.status) == "ERROR" or String(advance.status) == "SPEC_GAP":
				stop_reason = "no_request:%s:%s:%s" % [
					String(advance.status), String(advance.error_code), advance.message,
				]
			else:
				stop_reason = "no_request:%s" % str(advance.status)
			break
		var record := {
			"seat_id": int(request.seat_id),
			"kind": request.kind_token(),
			"reason": str(request.context.get("reason", "")),
			"frame_id": int(request.frame_id),
			"turn_number": int(session.state.turn.turn_number) if session.state.turn != null else 0,
			"context": request.context.duplicate(true),
			"request_id": String(request.request_id),
			"advance_status": str(advance.status),
		}
		asks.append(record)
		if stop_at_turn >= 0 and int(record["turn_number"]) >= stop_at_turn:
			stop_reason = "stop_at_turn"
			break
		if stop_at_reason != "" and str(record["reason"]) == stop_at_reason:
			stop_reason = "stop_at_reason"
			break
		var payload: Dictionary = _plan_payload(
			session, request, str(record["reason"]),
			nullify_plan, response_plan, rescue_plan, option_plan, pin_dian_plan,
			judgment_suit, judgment_rank, p_harvest_plan
		)
		if payload.is_empty():
			stop_reason = "unhandled:%s" % str(record["reason"])
			break
		var decision: RefCounted = session.submit_decision(
			int(request.seat_id), F2Fixture.answer(session, payload)
		)
		if not decision.accepted:
			stop_reason = "rejected:%s:%s" % [str(decision.error_code), str(decision.message)]
			break
	return {"asks": asks, "stop_reason": stop_reason, "request": session.pending_request()}


## 由询问记录构造答复负载（空字典表示「不处理，停止驱动」）。
static func _plan_payload(
	session: RefCounted,
	request: RefCounted,
	reason: String,
	nullify_plan: Array,
	response_plan: Array,
	rescue_plan: Array,
	option_plan: Array,
	pin_dian_plan: Array,
	judgment_suit: String,
	judgment_rank: int,
	p_harvest_plan: Array = []
) -> Dictionary:
	var seat_id := int(request.seat_id)
	var kind := String(request.kind_token())
	if reason == "nullify_window":
		var token: Dictionary = _take_token(nullify_plan, seat_id)
		if token.is_empty():
			return {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
		var card_id := int(token.get("card_id", -1))
		if card_id < 0:
			card_id = _first_candidate(request)
		if card_id < 0:
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": [card_id]}
	if reason == "trick_target_response" or reason == "slash_target_response" \
			or reason == "duel_response" or reason == "jiedaosharen_command":
		var token: Dictionary = _take_token(response_plan, seat_id)
		if token.is_empty():
			return {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
		var card_id := int(token.get("card_id", -1))
		if card_id < 0:
			card_id = _first_candidate(request)
		if card_id < 0:
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": [card_id]}
	if reason == "rescue_dying":
		var token: Dictionary = _take_token(rescue_plan, seat_id)
		if token.is_empty():
			return {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
		var card_id := int(token.get("card_id", -1))
		if card_id < 0 and token.has("prefer"):
			card_id = _candidate_of_definition(
				session, request.card_candidates, StringName(str(token["prefer"]))
			)
		if card_id < 0:
			card_id = _first_candidate(request)
		if card_id < 0:
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": [card_id]}
	if reason == "pin_dian_submit":
		var token: Dictionary = _take_token(pin_dian_plan, seat_id)
		var card_id := int(token.get("card_id", -1)) if not token.is_empty() else -1
		if card_id < 0:
			card_id = _first_candidate(request)
		if card_id < 0:
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": [card_id]}
	if reason == "discard_phase":
		var take: Array = []
		for index in range(mini(maxi(request.min_count, 0), request.card_candidates.size())):
			take.append(int(request.card_candidates[index]))
		if take.is_empty():
			return {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
		return {"kind": "CHOOSE_CARDS", "card_ids": take}
	if reason == "huogong_show":
		var card_id := _first_candidate(request)
		if card_id < 0:
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": [card_id]}
	if reason == "huogong_discard":
		return {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
	if reason == "harvest_choose":
		# F4-A：五谷丰登由当前目标经标准 CHOOSE_CARDS 选牌；可用 harvest_plan 指定非最小 ID。
		var token: Dictionary = _take_token(p_harvest_plan, seat_id)
		var picked := int(token.get("card_id", -1)) if not token.is_empty() else -1
		if picked < 0:
			picked = _first_candidate(request)
		if picked < 0:
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": [picked]}
	if kind == "CONFIRM_SKILL":
		# F4-A：雌雄双股剑的使用者发动询问（B 15.4）。默认显式选择「发动」，
		# 可用 option_plan 指定 {"seat":N,"option":"decline"} 覆盖。
		var token: Dictionary = _take_token(option_plan, seat_id)
		var option := ""
		if not token.is_empty():
			option = str(token.get("option", ""))
		if option == "" and request.options.has("activate_cixiong_shuang_gu_jian"):
			option = "activate_cixiong_shuang_gu_jian"
		if option == "" and not request.options.is_empty():
			option = str(request.options[0])
		if option == "":
			return {}
		return {"kind": "CONFIRM_SKILL", "option": option}
	if kind == "JUDGMENT_CHOICE":
		return {"kind": "JUDGMENT_CHOICE", "option": judgment_suit, "rank": judgment_rank}
	if kind == "CHOOSE_OPTION":
		var token: Dictionary = _take_token(option_plan, seat_id)
		var option := ""
		if not token.is_empty():
			option = str(token.get("option", ""))
		if option == "" and not request.options.is_empty():
			option = str(request.options[0])
		if option == "":
			return {}
		return {"kind": "CHOOSE_OPTION", "option": option}
	if kind == "CHOOSE_ACTION":
		return {"kind": "CHOOSE_ACTION", "action_kind": "pass", "pass": true}
	if kind == "CHOOSE_CARDS":
		if request.can_pass:
			return {"kind": "CHOOSE_CARDS", "card_ids": [], "pass": true}
		var take: Array = []
		for index in range(mini(maxi(request.min_count, 0), request.card_candidates.size())):
			take.append(int(request.card_candidates[index]))
		if take.is_empty():
			return {}
		return {"kind": "CHOOSE_CARDS", "card_ids": take}
	return {}


## 从计划头部取令牌：仅当计划首项的席位与当前询问席位一致时消耗并返回它，
## 否则返回空字典（不跳过首项、不乱序）。计划用尽后一律返回空字典。
static func _take_token(plan: Array, seat_id: int) -> Dictionary:
	if plan.is_empty():
		return {}
	var head: Dictionary = plan[0]
	if int(head.get("seat", -1)) != seat_id:
		return {}
	plan.remove_at(0)
	return head


## 请求候选中的第一张牌；无候选返回 -1。
static func _first_candidate(request: RefCounted) -> int:
	if request.card_candidates.is_empty():
		return -1
	return int(request.card_candidates[0])


## 候选牌中第一个属于某牌名的实体牌；不存在返回 -1。
static func _candidate_of_definition(
	session: RefCounted, candidates: Array, definition_id: StringName
) -> int:
	for value in candidates:
		var definition: RefCounted = session.kernel.definition_of_card(int(value))
		if definition != null and definition.definition_id == definition_id:
			return int(value)
	return -1


## 推进到当前回合角色的出牌阶段（转发 F2 夹具）。
static func advance_to_play(session: RefCounted) -> bool:
	return F2Fixture.advance_to_play(session)


## 取当前出牌阶段的 CHOOSE_ACTION 请求；非出牌阶段返回 null。
static func play_request(session: RefCounted) -> RefCounted:
	var request: RefCounted = session.pending_request()
	if request == null:
		return null
	if str(request.context.get("phase", "")) != "PLAY":
		return null
	return request


## 在当前出牌阶段请求下使用一张牌；返回判定结果。
static func use_card(
	session: RefCounted, seat_id: int, card_id: int, targets: Array = []
) -> RefCounted:
	return session.submit_decision(
		seat_id, F2Fixture.use_card_answer(session, card_id, targets)
	)


## 在当前请求下放弃（响应窗口 / 结束出牌阶段）。
static func pass_request(session: RefCounted, seat_id: int) -> RefCounted:
	return session.submit_decision(seat_id, F2Fixture.pass_answer(session))


## F4-A：雌雄双股剑的第一级询问——由**使用者**显式选择发动／不发动（B v1.3.2 15.4）。
## 返回是否成功提交（当前请求不是该询问时返回 false，不产生副作用）。
static func answer_cixiong_confirm(
	session: RefCounted, seat_id: int, activate: bool = true
) -> bool:
	var request: RefCounted = session.pending_request()
	if request == null or str(request.context.get("reason", "")) != "cixiongshuangguijian_confirm":
		return false
	var option := "activate_cixiong_shuang_gu_jian" if activate else "decline"
	var decision: RefCounted = session.submit_decision(
		seat_id, F2Fixture.answer(session, {"kind": "CONFIRM_SKILL", "option": option})
	)
	return bool(decision.accepted)


## 在当前请求下提交一批牌；空数组表示放弃。
static func cards_request(
	session: RefCounted, seat_id: int, card_ids: Array
) -> RefCounted:
	return session.submit_decision(
		seat_id, F2Fixture.cards_answer(session, card_ids)
	)


## 经内核伤害帧把目标压到指定体力并造成伤害（测试置景；转发 F2 夹具）。
static func damage_into_dying(
	session: RefCounted, dying_seat: int, health: int,
	source_seat_id: int = 1, amount: int = 1
) -> RefCounted:
	return F2Fixture.damage_into_dying(session, dying_seat, health, source_seat_id, amount)


## 用固定伤害帧造成伤害（不改变体力上限；用于濒死插入与防具用例）。
static func deal_damage(
	session: RefCounted, source_seat: int, target_seat: int, amount: int,
	attribute: int, cause: StringName = &"test_damage", card_id: int = -1
) -> RefCounted:
	session.kernel.start_damage(source_seat, target_seat, amount, attribute, cause, card_id)
	return session.advance()


## 版本与内容声明（供 S-02 证据用例断言）。
static func content_version() -> String:
	return VersionDeclaration.CONTENT_VERSION


## 在牌堆顶放一张判定牌，压入判定帧，驱动到判定完成；返回判定帧（已结束）。
## 判定期间唯一需要答复的是宝物判定的 JUDGMENT_CHOICE（A 3.6.6）；默认选黑桃 7。
static func run_judgment(
	session: RefCounted, judged_seat: int, source_seat: int,
	judgment_card_id: int, need_rank: bool = false
) -> RefCounted:
	place_on_deck_top(session, judgment_card_id)
	var frame: RefCounted = session.kernel.new_judgment_frame(
		judged_seat, source_seat, "test_judgment", {"need_rank": need_rank}
	)
	var guard := 0
	while guard < 40:
		guard += 1
		if frame.done:
			break
		var request: RefCounted = session.pending_request()
		if request != null:
			var payload := {
				"kind": "JUDGMENT_CHOICE",
				"option": "spade",
				"rank": 7,
				"request_id": String(request.request_id),
				"revision": int(session.state.revision),
			}
			session.submit_decision(int(request.seat_id), payload)
			continue
		session.advance()
	return frame


## 取牌堆顶实体牌 ID；空牌堆返回 -1。
static func deck_top(session: RefCounted) -> int:
	var deck: RefCounted = session.store.zone(ZoneIds.MAIN_DECK)
	if deck == null:
		return -1
	return int(deck.top_card_id())


## 某实体牌当前所在区域 ID。
static func zone_of(session: RefCounted, card_id: int) -> StringName:
	var instance: RefCounted = session.store.card(card_id)
	if instance == null:
		return &""
	return instance.current_zone_id


## 某席位装备区中的定义 ID 列表（字符串升序）。
static func equipment_definitions(session: RefCounted, seat_id: int) -> Array:
	var result: Array = []
	for card_id in session.zones.cards_in(session.store.player(seat_id).equipment_zone_id):
		var instance: RefCounted = session.store.card(int(card_id))
		if instance != null:
			result.append(String(instance.definition_id))
	result.sort()
	return result


## 测试宝物所在的场外牌堆区域 ID（GAP-008 测试内容）。
static func test_treasure_zone() -> StringName:
	return ZoneIds.out_of_game(GameSessionScript.TEST_OUT_OF_GAME_SOURCE)


## 把测试宝物从场外牌堆移入某席位手牌（测试置景）。
static func take_treasure_to_hand(
	session: RefCounted, seat_id: int, card_id: int
) -> RefCounted:
	var player: RefCounted = session.store.player(seat_id)
	return move_to_zone(session, card_id, player.hand_zone_id, false)


## 两席位之间的距离（转发规则查询）。
static func distance_between(session: RefCounted, from_seat: int, to_seat: int) -> int:
	return session.kernel.rules_query().distance_between(from_seat, to_seat)


## 某席位当前攻击范围（转发规则查询）。
static func attack_range_of(session: RefCounted, seat_id: int) -> int:
	return session.kernel.rules_query().attack_range_of_seat(seat_id)


## 某实体牌占据的装备位（未装备或非装备牌返回 NOT_APPLICABLE）。
static func equip_slot_of(session: RefCounted, card_id: int) -> int:
	return session.zones.equip_slot_of(card_id)


## 建立并压入一个拼点帧（A 2.11 / B 14.6）。
static func start_pin_dian(
	session: RefCounted, initiator_seat: int, participants: Array,
	reason: String = "test_pin_dian"
) -> RefCounted:
	return session.kernel.new_pin_dian_frame(initiator_seat, participants, reason)


## 某席位四个角色区域的全部牌 ID（升序）。
static func character_card_ids(session: RefCounted, seat_id: int) -> Array:
	return session.kernel.all_character_card_ids(seat_id)
