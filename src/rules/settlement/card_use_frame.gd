## 牌使用帧（CardUseFrame）—— 使用牌的标准流程（F3 全量牌）。
##
## 依据：A v1.8 2.6「使用牌的标准流程」六步：
##       1 声明 → 2 指定目标 → 3 合法性校验 → 4 锦囊无懈窗口 → 5 逐目标结算 → 6 收尾；
##       2.4（使用或打出的牌从原区域移入处理区，结算完成后按其效果移入目标区域；
##       没有另行保留或转移效果的牌进入弃牌堆）、2.5（使用装备牌：装备到自己的装备区，
##       同类型顶替旧装备，旧装备进入弃牌堆；使用手牌区宝物牌：置入自己的宝物区，
##       无数量上限、不顶替已有宝物）、2.11（重铸不产生效果结算）、
##       3.6.5 TR-17（宝物牌不套用装备槽位、顶替或装备专属触发规则）、
##       B v1.2 第 6 章（宝物使用：手牌 → 处理区 → 自己的宝物区；已有宝物保留，
##       不触发装备专属效果）、14.1（逐目标无懈）。
##
## 步骤：
##   step 0  声明与逐项合法性校验（失败即拒绝，不留任何状态修改）
##   step 1  手牌 → 处理区（原子提交）
##   step 2  使用代价（杀的次数；酒的增伤额度与标记）
##   step 3  分派结算：
##             - 装备牌 / 宝物牌：按 default_destination 置入（无独立牌效、无无懈窗口）
##             - 延时锦囊：置入目标判定区并登记原使用者锚点（无懈窗口在判定阶段 T4 建立）
##             - 杀：压入 SlashFrame（基本牌杀没有锦囊无懈窗口）
##             - 其他基本牌 / 普通锦囊：压入 TrickFrame（逐目标无懈与牌效）
##   step 4  收尾（处理区中仍属于本牌的实体 → 弃牌堆；A 2.6 第 6 步）
##   step 5  完成
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const TrickFrameScript = preload("res://src/rules/settlement/trick_frame.gd")
const EffectFrameScript = preload("res://src/rules/settlement/effect_frame.gd")
const MultiEffectFrameScript = preload("res://src/rules/settlement/multi_effect_frame.gd")

const STEP_DECLARE := 0
const STEP_CONVERT := 1
const STEP_TO_PROCESSING := 2
const STEP_PAY_COST := 3
const STEP_EFFECT := 4
const STEP_FINISH := 5
const STEP_DONE := 6

var frame_id: int = -1
var kind: int = F2Enums.FrameKind.CARD_USE
var parent_frame_id: int = -1
var step_cursor: int = 0
var source_seat_id: int = -1
var target_seat_ids: Array = []
var target_cursor: int = 0
var processing_card_ids: Array = []
var local: Dictionary = {}
var processed_tokens: Dictionary = {}
var done: bool = false
var result_code: StringName = &""
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


func initialize(p_host: RefCounted) -> void:
	host = p_host
	if target_seat_ids.is_empty():
		target_seat_ids.assign(local.get("targets", []))


func kind_token() -> String:
	return F2Enums.frame_kind_token(kind)


func step_name() -> String:
	match step_cursor:
		STEP_DECLARE:
			return "USE_DECLARE"
		STEP_TO_PROCESSING:
			return "USE_TO_PROCESSING"
		STEP_PAY_COST:
			return "USE_PAY_COST"
		STEP_EFFECT:
			return "USE_EFFECT"
		STEP_FINISH:
			return "USE_FINISH"
		_:
			return "USE_DONE"


func used_card_id() -> int:
	return int(local.get("card_id", -1))


func used_definition_id() -> StringName:
	var instance: RefCounted = host.store.card(used_card_id())
	if instance == null:
		return &""
	return instance.definition_id


func step() -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	match step_cursor:
		STEP_DECLARE:
			return _step_declare()
		STEP_CONVERT:
			return _step_convert()
		STEP_TO_PROCESSING:
			return _step_to_processing()
		STEP_PAY_COST:
			return _step_pay_cost()
		STEP_EFFECT:
			return _step_effect()
		STEP_FINISH:
			return _step_finish()
		_:
			done = true
			return StepResultScript.make_ok()


## step 0：声明与合法性校验（A 2.6 第 1、3 步）。
## 之后先处理「视为／属性转换」的选择（朱雀羽扇 A 3.5.1），再进入处理区移动。
func _step_declare() -> RefCounted:
	var card_id := used_card_id()
	if card_id < 0:
		return StepResultScript.make_error(&"CARD_NOT_FOUND", "使用牌帧缺少实体牌 ID")
	if local.get("borrowed_slash", false):
		# 借刀已声明单一目标。实体杀通过响应选择，铁腕供牌时从供牌者手中移出。
		if not host.action_validator().response_card_candidates(_card_provider_seat_id(), &"sha").has(card_id):
			return StepResultScript.make_error(&"ILLEGAL_USE", "借刀杀人：所选的杀已不可使用")
	else:
		var problem: String = host.action_validator().validate_use(source_seat_id, card_id, target_seat_ids)
		if problem != "":
			return StepResultScript.make_error(&"ILLEGAL_USE", problem)
	var instance: RefCounted = host.store.card(card_id)
	# F4-A（A v1.9 3.5.1 / B v1.3.2 15.2 GAP-F3-008）：取消内核自动补齐目标。
	# 方天画戟的 1～3 个目标由使用者在声明阶段一次性提交（生成、预览与提交共用校验），
	# 本帧只**在移牌前**捕获「最后手牌」事实并按所选目标集合结算，不再追加任何目标。
	if _fangtian_condition_applies(instance):
		local["fangtian_last_hand_card"] = true
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": source_seat_id,
			"action": "fangtianhuaji_last_hand_card_declared",
			"card_id": card_id,
			"targets": Array(target_seat_ids),
			"target_count": target_seat_ids.size(),
			"captured_before_move": true,
			"note": "最后手牌条件在移牌前捕获；目标集合由使用者显式声明，内核不补齐（B 15.2）",
		})
	host.log_event(EventJournalScript.EVENT_CARD_USED, {
		"seat_id": source_seat_id,
		"card_id": card_id,
		"definition_id": String(instance.definition_id),
		"card_class": CardEnums.card_class_label(host.catalog.card_class_of(instance.definition_id)),
		"targets": Array(target_seat_ids),
		"frame_step": "declared",
		"forced_slash_target_seat_id": int(local.get("forced_slash_target_seat_id", -1)),
	})
	if _zhuque_conversion_available(instance):
		# 朱雀羽扇：你可将一张普通杀当火焰杀使用（A 3.5.1）。
		# 视为技的选择必须先于结算；这里走统一询问通道（A 4.5 玩家询问 / 4.4 视为技）。
		local["convert_asked"] = true
		var choice_frame: RefCounted = host.kernel_new_choice_frame(
			source_seat_id, F2Enums.ChoiceKind.CHOOSE_OPTION,
			["convert_to_fire", "keep_normal"], true,
			{
				"reason": "zhuqueyushan_convert",
				"source_seat_id": source_seat_id,
				"card_id": card_id,
				"targets": Array(target_seat_ids),
			}
		)
		local["convert_frame_id"] = int(choice_frame.frame_id)
		# 子选择帧完成后先弹栈；保留引用才能读取朱雀羽扇的真实选择。
		local["convert_frame"] = choice_frame
		step_cursor = STEP_CONVERT
		return StepResultScript.make_ok()
	step_cursor = STEP_TO_PROCESSING
	return StepResultScript.make_ok()


## 朱雀羽扇是否可用于本次使用：装备了朱雀羽扇 + 使用的是普通杀（火杀／雷杀不适用）。
func _zhuque_conversion_available(instance: RefCounted) -> bool:
	if instance == null or not host.action_validator().is_slash_definition(instance.definition_id):
		return false
	if instance.definition_id != &"sha":
		return false
	return host.rules_query().weapon_definition_id(source_seat_id) == &"zhuqueyushan"


## 方天画戟条件（A v1.9 3.5.1 / B v1.3.2 15.2）：装备方天画戟 + 使用的是杀 +
## 该牌是使用者的最后一张手牌。杀类别按「火杀与雷杀复用杀的逻辑」判定，普通／火／雷杀一体适用。
## 判断时机：本步骤（STEP_DECLARE）在「手牌 → 处理区」之前执行，该杀仍在手牌区，
## 因此「最后一张手牌」表现为手牌区恰为该杀这一张；不能用移牌后的 hand_count==0 判断。
## 本函数只**捕获事实**，不追加目标（目标由使用者在声明阶段一次性提交）。
func _fangtian_condition_applies(instance: RefCounted) -> bool:
	if instance == null or not host.action_validator().is_slash_definition(instance.definition_id):
		return false
	if host.rules_query().weapon_definition_id(source_seat_id) != &"fangtianhuaji":
		return false
	return _used_card_is_last_hand_card()


## 本次使用的杀是否为使用者的最后一张手牌（A 3.5.1）：手牌区恰为该实体牌一张。
## 用实体牌 ID 精确匹配，不依赖同名牌计数或移牌顺序。
func _used_card_is_last_hand_card() -> bool:
	var player: RefCounted = host.store.player(source_seat_id)
	if player == null:
		return false
	var hand: Array = host.zones.cards_in(player.hand_zone_id)
	return hand.size() == 1 and int(hand[0]) == used_card_id()


## 消费朱雀羽扇的属性转换选择（不选则保持普通杀）。
func _step_convert() -> RefCounted:
	var choice_frame: RefCounted = local.get("convert_frame", null)
	if choice_frame == null:
		choice_frame = host.stack.find(int(local.get("convert_frame_id", -1)))
	if choice_frame != null and not choice_frame.done:
		return StepResultScript.make_ok()
	var decision: Dictionary = {}
	if choice_frame != null:
		decision = choice_frame.decision()
	local.erase("convert_frame")
	if str(decision.get("option", "")) == "convert_to_fire":
		local["damage_attribute_override"] = CardEnums.DamageAttribute.FIRE
		host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": source_seat_id,
			"action": "zhuqueyushan_convert_to_fire",
			"card_id": used_card_id(),
		})
	step_cursor = STEP_TO_PROCESSING
	return StepResultScript.make_ok()


## step 1：手牌 → 处理区（原子提交；A 2.4）。
func _step_to_processing() -> RefCounted:
	var card_id := used_card_id()
	var player: RefCounted = host.store.player(_card_provider_seat_id())
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		player.hand_zone_id, host.zone_processing(), [card_id], &"card_use",
		{"seat_id": source_seat_id, "frame_id": frame_id}
	))
	if not move.ok:
		return StepResultScript.make_error(move.error_code, move.message)
	processing_card_ids = [card_id]
	step_cursor = STEP_PAY_COST
	return StepResultScript.make_ok()


func _card_provider_seat_id() -> int:
	return int(local.get("card_provider_seat_id", source_seat_id))


## step 2：使用代价（A 2.6 次数限制；A v1.8 3.2 / B 14.2 酒的额度与标记）。
func _step_pay_cost() -> RefCounted:
	var definition: RefCounted = host.catalog.definition(used_definition_id())
	if definition == null:
		return StepResultScript.make_error(&"NO_DEFINITION", "牌定义不存在")
	if host.action_validator().is_slash_definition(definition.definition_id):
		host.wushuai.note_slash(host, source_seat_id, used_card_id())
		# 酒增伤：本回合已设置的增伤标记在该席位使用杀时消耗（A v1.8 3.2）。
		var wine_boost: int = host.consume_jiu_boost(source_seat_id)
		if wine_boost > 0:
			# 保留旧存档和回放中单张酒的布尔记录。
			local["wine_boost_consumed"] = true if wine_boost == 1 else wine_boost
			host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
				"seat_id": source_seat_id,
				"action": "wine_boost_consumed",
				"card_id": used_card_id(),
			})
	var hunya_applies: bool = host.qinbaisheng.consume_use(host, source_seat_id)
	var duzun_applies: bool = host.fairy.has_skill(host, source_seat_id, "duzun")
	if duzun_applies:
		local["duzun"] = true
	# Delayed tricks spend the quota at use time but retain no response ban.
	# Duzun makes all immediate cards unrespondable without penetration effects.
	local["unrespondable"] = (hunya_applies or duzun_applies) and not definition.is_delayed_trick()
	step_cursor = STEP_EFFECT
	if host.wushuai.marked(host, source_seat_id, used_card_id()):
		step_cursor = STEP_FINISH
		return StepResultScript.make_ok()
	host.jiantian.offer_mingbai(host, self)
	if host.action_validator().is_slash_definition(definition.definition_id): host.boqing.used_slash(host, source_seat_id)
	return StepResultScript.make_ok()


## step 3：按牌的大类与锦囊时序分派结算（A 2.5 / 2.6 / B 第 6 章 / 14.1）。
func _step_effect() -> RefCounted:
	var definition: RefCounted = host.catalog.definition(used_definition_id())
	if not local.get("wu_checked", false) and definition != null and not host.action_validator().is_slash_definition(definition.definition_id):
		if int(host.store.player(source_seat_id).hero_runtime.get("nu", 0)) > 0:
			local["wu_checked"] = true
			var evaluator: RefCounted = host.action_validator().target_rule_evaluator()
			var targets: Array = evaluator.resolve_targets(evaluator.parse(definition.target_rule), source_seat_id, target_seat_ids)
			host.wushuai.on_targets(host, self, targets, false)
			if not host.top_frame_is(self): return StepResultScript.make_ok()
	if local.get("wu_invalid", false):
		step_cursor = STEP_FINISH
		return StepResultScript.make_ok()
	if definition == null:
		return StepResultScript.make_error(&"NO_DEFINITION", "牌定义不存在：%s" % String(used_definition_id()))
	var card_class: int = definition.card_class

	# 装备牌与宝物牌：没有独立牌效，按 default_destination 置入（A 2.5 / TR-17）。
	# 置入区域是使用流程，不属于清贵光环／尊雅防止的牌效。
	if card_class == CardEnums.CardClass.EQUIPMENT or card_class == CardEnums.CardClass.TREASURE:
		return _place_to_destination(definition)

	# 延时锦囊：置入目标判定区并登记原使用者锚点；无懈窗口在判定阶段 T4 建立（A 2.12 T4 / B 14.1）。
	if definition.is_delayed_trick():
		if not local.get("mingbai", false) and not target_seat_ids.is_empty() and host.boqing.immune_indulgence(host, int(target_seat_ids[0]), definition.definition_id):
			step_cursor = STEP_FINISH
			return StepResultScript.make_ok()
		if not target_seat_ids.is_empty() and host.fairy.prevent(host, int(target_seat_ids[0]), source_seat_id, "card", "delayed_trick_place"):
			step_cursor = STEP_FINISH
			return StepResultScript.make_ok()
		return _place_delayed_trick(definition)

	# 杀：走 SlashFrame（多目标、装备时机、属性伤害；基本牌杀没有锦囊无懈窗口）。
	if host.action_validator().is_slash_definition(definition.definition_id):
		var slash_extra := {
			"definition_id": String(definition.definition_id),
			"mingbai": bool(local.get("mingbai", false)),
			"unrespondable": bool(local.get("unrespondable", false)),
		}
		if local.has("damage_attribute_override"):
			# 朱雀羽扇：本张杀按火焰属性结算（A 3.5.1）。
			slash_extra["damage_attribute_override"] = int(local["damage_attribute_override"])
		var wine_boost := int(local.get("wine_boost_consumed", 0))
		if wine_boost > 0:
			slash_extra["wine_boost"] = wine_boost
		var slash_frame: RefCounted = host.new_slash_frame(
			source_seat_id, Array(target_seat_ids), used_card_id(), slash_extra
		)
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": slash_frame.frame_id,
			"frame_kind": slash_frame.kind_token(),
			"card_id": used_card_id(),
			"targets": Array(target_seat_ids),
			"depth_after": host.stack.resolution_depth(),
		})
		step_cursor = STEP_FINISH
		return StepResultScript.make_ok()

	# 其余按大类分派：
	#   - 基本牌：不产生锦囊无懈窗口（A 2.6：无懈只抵消锦囊牌的效果），逐目标走 MultiEffectFrame；
	#   - 普通锦囊：A 2.6 第 4 步的锦囊无懈窗口 + 先无懈后目标响应，逐目标走 TrickFrame。
	var parsed: Dictionary = host.action_validator().target_rule_evaluator().parse(definition.target_rule)
	var effect_targets: Array = host.action_validator().target_rule_evaluator().resolve_targets(
		parsed, source_seat_id, target_seat_ids
	)
	# 全局准备（A 2.6 第 5 步：全局资源准备仍由该牌效果执行，且在所有目标之前只做一次；
	# 例：五谷丰登先亮出等于存活角色数的牌）。
	if definition.effect_id != &"":
		var prepared: Dictionary = _prepare_global_effect(definition)
		if not bool(prepared.get("ok", true)):
			return StepResultScript.make_error(
				&"EFFECT_PREPARE_FAILED", str(prepared.get("error", "牌效全局准备失败"))
			)
		local["global_pool_id"] = int(prepared.get("pool_id", 0))
		# 全局牌效可明确自己的结算序列（五谷：使用者先选，再逆时针）。
		# 仍由 TrickFrame 等待当前目标完成后才推进；不改变声明目标校验。
		effect_targets = Array(prepared.get("target_seat_ids", effect_targets))
	var forced_target := int(local.get("forced_slash_target_seat_id", -1))
	if card_class == CardEnums.CardClass.BASIC:
		var effect_frame: RefCounted = MultiEffectFrameScript.new()
		effect_frame.source_seat_id = source_seat_id
		effect_frame.target_seat_ids = effect_targets
		effect_frame.processing_card_ids = [used_card_id()]
		effect_frame.local["card_id"] = used_card_id()
		effect_frame.local["targets"] = effect_targets
		if forced_target >= 0:
			effect_frame.local["forced_slash_target_seat_id"] = forced_target
		host.push_frame(effect_frame)
		host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
			"frame_id": effect_frame.frame_id,
			"frame_kind": effect_frame.kind_token(),
			"card_id": used_card_id(),
			"targets": effect_targets,
			"nullify_window": false,
			"depth_after": host.stack.resolution_depth(),
		})
		step_cursor = STEP_FINISH
		return StepResultScript.make_ok()
	var trick_frame: RefCounted = TrickFrameScript.new()
	trick_frame.source_seat_id = source_seat_id
	trick_frame.target_seat_ids = effect_targets
	trick_frame.processing_card_ids = [used_card_id()]
	trick_frame.local["card_id"] = used_card_id()
	trick_frame.local["targets"] = effect_targets
	trick_frame.local["mingbai"] = bool(local.get("mingbai", false))
	trick_frame.local["unrespondable"] = bool(local.get("unrespondable", false))
	# F4-A：全局准备建立的专属池交给 TrickFrame 的逐目标池选牌步骤驱动（B 15.5）。
	var global_pool_id: int = int(local.get("global_pool_id", 0))
	if global_pool_id > 0:
		trick_frame.local["harvest_pool_id"] = global_pool_id
		trick_frame.local["harvest_source_seat_id"] = source_seat_id
	if forced_target >= 0:
		# 借刀杀人的辅助杀目标参数（B 14.5：一次命令、一个作用域）。
		trick_frame.local["forced_slash_target_seat_id"] = forced_target
	host.push_frame(trick_frame)
	host.log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
		"frame_id": trick_frame.frame_id,
		"frame_kind": trick_frame.kind_token(),
		"card_id": used_card_id(),
		"targets": effect_targets,
		"nullify_window": true,
		"depth_after": host.stack.resolution_depth(),
	})
	step_cursor = STEP_FINISH
	return StepResultScript.make_ok()


## 全局准备（在逐目标结算之前只执行一次；A 2.6 / B 14.1）。
## 处理器只做「该牌定义要求的全局资源准备」，例如五谷丰登先亮出等于存活角色数的牌。
func _prepare_global_effect(definition: RefCounted) -> Dictionary:
	var handler: RefCounted = host.effect_registry().create_handler(
		definition.effect_id, host, {
			"source_seat_id": source_seat_id,
			"target_seat_id": source_seat_id,
			"card_id": used_card_id(),
			"frame_id": frame_id,
			"scope_id": -1,
			"definition_id": String(definition.definition_id),
		}
	)
	if handler == null:
		return {"ok": true, "note": "无全局准备"}
	return handler.prepare_global({
		"source_seat_id": source_seat_id,
		"card_id": used_card_id(),
		"definition_id": String(definition.definition_id),
		"frame_id": frame_id,
		"scope_id": -1,
	})


## 装备牌与宝物牌：置入目的地（装备区允许同类型顶替；宝物区无上限、不顶替）。
func _place_to_destination(definition: RefCounted) -> RefCounted:
	var card_id := used_card_id()
	var destination: StringName = host.card_destination_zone(definition.definition_id, source_seat_id)
	var allow_replacement: bool = definition.card_class == CardEnums.CardClass.EQUIPMENT
	var move: RefCounted = host.zones.move_cards(host.make_move_request(
		host.zone_processing(), destination, [card_id], &"card_equip",
		{"seat_id": source_seat_id, "frame_id": frame_id}, allow_replacement
	))
	if not move.ok:
		return StepResultScript.make_error(move.error_code, move.message)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "card_placed",
		"card_id": card_id,
		"definition_id": String(definition.definition_id),
		"destination_zone_id": String(destination),
		"displaced_card_ids": Array(move.displaced_card_ids),
		"card_class": CardEnums.card_class_label(definition.card_class),
	})
	# 装备离场时机由 ZoneService 在移动提交后统一触发，顶替不重复结算。
	step_cursor = STEP_FINISH
	return StepResultScript.make_ok()


## 延时锦囊：置入目标判定区，并登记原使用者锚点（B 14.1：延时锦囊保存原始使用者席位
## 作为无懈询问来源；闪电传入下一角色判定区不重新声明使用，也不改写锚点）。
func _place_delayed_trick(definition: RefCounted) -> RefCounted:
	var card_id := used_card_id()
	host.note_effect_origin(card_id, source_seat_id)
	var moved: Array = []
	for value in target_seat_ids:
		var target_seat_id := int(value)
		var target: RefCounted = host.store.player(target_seat_id)
		if target == null or not target.alive:
			continue
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			host.zone_processing(), target.judgment_zone_id, [card_id], &"delayed_trick_placed",
			{
				"seat_id": source_seat_id,
				"target_seat_id": target_seat_id,
				"frame_id": frame_id,
				"effect_origin_seat_id": source_seat_id,
			}
		))
		if not move.ok:
			return StepResultScript.make_error(move.error_code, move.message)
		moved.append(target_seat_id)
	host.log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": source_seat_id,
		"action": "delayed_trick_placed",
		"card_id": card_id,
		"definition_id": String(definition.definition_id),
		"target_seats": moved,
		"effect_origin_seat_id": source_seat_id,
		"nullify_window": "judgment_phase_T4",
	})
	step_cursor = STEP_FINISH
	return StepResultScript.make_ok()


## step 4：收尾（处理区中仍属于本牌的实体 → 弃牌堆；A 2.6 第 6 步 / B 14.4）。
## 若本帧压入的插入结算子帧尚未完成，则本步骤原地等待，不提前收尾
## （A 2.12 第 1 条：后产生的结算先完成；B 第 6 章第 3 条：始终先完成新帧）。
func _step_finish() -> RefCounted:
	if not host.top_frame_is(self):
		return StepResultScript.make_ok()
	# F4-A：本帧建立的专属池在收尾时清理（幂等；被 TrickFrame 提前清理过则不重复移动）。
	host.finalize_pools_of_frame(frame_id, &"card_use_finished")
	var card_id := used_card_id()
	var instance: RefCounted = host.store.card(card_id)
	if instance != null and instance.current_zone_id == host.zone_processing():
		# 终局后只做技术收尾，不再触发「使用结算结束后」类技能（A 2.3 / B 14.4）。
		var move: RefCounted = host.zones.move_cards(host.make_move_request(
			host.zone_processing(), host.zone_discard_pile(), [card_id], &"card_use_finished",
			{"seat_id": source_seat_id, "frame_id": frame_id}
		))
		if not move.ok:
			return StepResultScript.make_error(move.error_code, move.message)
	if instance != null and instance.current_zone_id == host.zone_processing() and not host.jiantian.discardable(host, card_id):
		var returned: RefCounted = host.zones.move_cards(host.make_move_request(host.zone_processing(), host.store.player(source_seat_id).hand_zone_id, [card_id], &"indestructible_use_return", {"seat_id": source_seat_id}))
		if not returned.ok: return StepResultScript.make_error(returned.error_code, returned.message)
	if instance != null and not host.is_finished_session():
		host.log_event(EventJournalScript.EVENT_CARD_USE_FINISHED, {
			"seat_id": source_seat_id,
			"card_id": card_id,
			"definition_id": String(instance.definition_id),
			"targets": Array(target_seat_ids),
		})
	step_cursor = STEP_DONE
	done = true
	result_code = &"card_use_finished"
	return StepResultScript.make_ok()


func handle_decision(decision: Dictionary) -> RefCounted:
	if host == null or host.is_closed():
		return StepResultScript.make_error(&"HOST_RELEASED", "结算宿主已关闭或释放")
	return StepResultScript.make_error(&"FRAME_REJECTS_DECISION", "牌使用帧不接受答复")


func on_request_overtaken() -> void:
	pass


func cursor_state() -> Dictionary:
	return {
		"frame_id": frame_id,
		"kind": kind_token(),
		"parent_frame_id": parent_frame_id,
		"step_cursor": step_cursor,
		"step_name": step_name(),
		"source_seat_id": source_seat_id,
		"card_id": used_card_id(),
		"definition_id": String(used_definition_id()),
		"target_seat_ids": Array(target_seat_ids),
		"processing_card_ids": Array(processing_card_ids),
		"done": done,
		"result_code": String(result_code),
		"local": local.duplicate(true),
	}
