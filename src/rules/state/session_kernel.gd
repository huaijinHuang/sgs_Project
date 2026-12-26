## 规则内核（SessionKernel）—— 结算栈宿主与唯一规则推进者。
##
## 依据：A v1.6 2.5（六阶段）、2.6（使用与打出）、2.8（伤害与体力）、2.9（濒死与死亡）、
##       2.12（后进先出与插入结算）、2.3（胜负判定时机：每当有角色完成阵亡结算后立即判定）；
##       B v1.0 第 2 章（规则层是唯一合法状态写入者）、第 3 章（SettlementStack / ChoiceService /
##       TurnMachine / VictoryService / RuleQueryService 的职责边界）、第 5 章（create_session、
##       advance_until_boundary、submit_decision、get_observation 的统一入口）、第 6 章结算模型。
##
## 边界：本项目只做 F2「黄金路径」所需的通用机制；不实施 F3 的全量牌效、无懈可击、
##       借刀杀人、拼点、宝物判定与属性伤害传导，也不实施 F4 的 AI、存档回放
##       （F2 交接单「本批不扩展」）。区域移动一律经 ZoneService 校验并原子提交。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")
const EventJournalScript = preload("res://src/rules/records/event_journal.gd")
const SettlementStackScript = preload("res://src/rules/settlement/settlement_stack.gd")
const StepResultScript = preload("res://src/rules/settlement/step_result.gd")
const AdvanceResultScript = preload("res://src/rules/settlement/advance_result.gd")
const ChoiceRequestScript = preload("res://src/rules/settlement/choice_request.gd")
const DecisionResultScript = preload("res://src/rules/settlement/decision_result.gd")
const VictoryResultScript = preload("res://src/rules/victory/victory_result.gd")
const DamageFrameScript = preload("res://src/rules/settlement/damage_frame.gd")
const ChainConductionFrameScript = preload("res://src/rules/settlement/chain_conduction_frame.gd")
const DyingFrameScript = preload("res://src/rules/settlement/dying_frame.gd")
const DeathFrameScript = preload("res://src/rules/settlement/death_frame.gd")
const TurnFrameScript = preload("res://src/rules/turns/turn_frame.gd")
const ActionValidatorScript = preload("res://src/rules/actions/action_validator.gd")
const EffectScopeScript = preload("res://src/rules/settlement/effect_scope.gd")
const EffectRegistryScript = preload("res://src/rules/effects/effect_registry.gd")
const NullifyFrameScript = preload("res://src/rules/settlement/nullify_frame.gd")
const JudgmentFrameScript = preload("res://src/rules/settlement/judgment_frame.gd")
const PinDianFrameScript = preload("res://src/rules/settlement/pin_dian_frame.gd")
const CardUseFrameScript = preload("res://src/rules/settlement/card_use_frame.gd")
const SlashFrameScript = preload("res://src/rules/settlement/slash_frame.gd")
const EffectChoiceFrameScript = preload("res://src/rules/settlement/effect_choice_frame.gd")
const SkillRegistryScript = preload("res://src/rules/skills/skill_registry.gd")
const FairyRulesScript = preload("res://src/rules/skills/fairy_rules.gd")
var fairy: RefCounted = FairyRulesScript.new()
const LonggongRulesScript = preload("res://src/rules/skills/longgong_rules.gd")
var longgong: RefCounted = LonggongRulesScript.new()
const LandlordRulesScript = preload("res://src/rules/skills/landlord_rules.gd")
var landlord: RefCounted = LandlordRulesScript.new()
const JiantianRulesScript = preload("res://src/rules/skills/jiantian_rules.gd")
var jiantian: RefCounted = JiantianRulesScript.new()
const QinbaishengRulesScript = preload("res://src/rules/skills/qinbaisheng_rules.gd")
var qinbaisheng: RefCounted = QinbaishengRulesScript.new()
const WuyongRulesScript = preload("res://src/rules/skills/wuyong_rules.gd")
var wuyong: RefCounted = WuyongRulesScript.new()
const BoqingRulesScript = preload("res://src/rules/skills/boqing_rules.gd")
var boqing: RefCounted = BoqingRulesScript.new()
const QihaiRulesScript = preload("res://src/rules/skills/qihai_rules.gd")
var qihai: RefCounted = QihaiRulesScript.new()
const HonglianRulesScript = preload("res://src/rules/skills/honglian_rules.gd")
var honglian: RefCounted = HonglianRulesScript.new()
const FengjiugeRulesScript = preload("res://src/rules/skills/fengjiuge_rules.gd")
var fengjiuge: RefCounted = FengjiugeRulesScript.new()
var wushuai: RefCounted = preload("res://src/rules/skills/wushuai_rules.gd").new()

## 终局技术收尾状态（B v1.2 14.4：RUNNING / CLEANUP / FINISHED）。
const TERMINATION_RUNNING := 0
const TERMINATION_CLEANUP := 1
const TERMINATION_FINISHED := 2

## 默认单次推进的步骤预算（B v1.0 第 5 章：可配置的计算步数预算；预算耗尽只让出执行）。
const DEFAULT_STEP_BUDGET := 2000

## 权威状态。
var state: RefCounted
## 状态仓（唯一写入者）。
var store: RefCounted
## 区域服务。
var zones: RefCounted
## 内容清单。
var catalog: RefCounted
## 随机服务。
var rng: RefCounted
## 事件日志。
var journal: RefCounted
## 模式配置（ModeConfig）。
var mode: RefCounted
## 胜负策略（可插拔；B v1.0 第 3 章 VictoryService）。
var victory_strategy: RefCounted
## 结算栈。
var stack: RefCounted
## 是否已结束。
var finished: bool = false
## 会话生命周期关闭与游戏规则终局分离（F4-L01 / B 16.9）。
var _closed: bool = false
## 无主公模式下的起始席位（默认为 1 号席位）。
var starting_seat_id: int = 1
## 待执行的回合交接来源席位（-1 表示无）。
## 回合帧在结束步骤里登记，由推进循环在移除该回合帧之后再启动下一回合，
## 保证新回合帧的父帧不会指向已经消失的旧帧（B 第 4 章：父帧 ID 必须可校验）。
var pending_next_turn_from_seat: int = -1
## 已成功消费的输入记录（权威输入游标；B v1.3.2 16.4：合法答复只消费一次）。
var _processed_inputs: Array = []

func accepted_inputs() -> Array:
	return _processed_inputs.duplicate(true)

func restore_accepted_inputs(inputs: Array) -> void:
	_processed_inputs = inputs.duplicate(true)

## 动作校验服务（延迟构造）。
var _action_validator: RefCounted = null
## 效果注册表（F3；延迟构造）。
var _effect_registry: RefCounted = null
## 技能注册表（F3；延迟构造）。
var _skill_registry: RefCounted = null
## 当前活动效果作用域 ID（F3：无懈提交校验与效果作用域引用）。
var _active_scope_id: int = -1


## 绑定会话依赖。
func _init(
	p_state: RefCounted,
	p_store: RefCounted,
	p_zones: RefCounted,
	p_catalog: RefCounted,
	p_rng: RefCounted,
	p_journal: RefCounted,
	p_mode: RefCounted,
	p_victory_strategy: RefCounted
) -> void:
	state = p_state
	store = p_store
	zones = p_zones
	catalog = p_catalog
	rng = p_rng
	journal = p_journal
	mode = p_mode
	victory_strategy = p_victory_strategy
	stack = SettlementStackScript.new(state)
	zones.bind_effect_host(self)


## 关闭只取消执行资源，不产生游戏效果、不清除终局结果或事件日志。
## 返回宿主的引用为弱引用，未调用 close 的丢弃及失败恢复同样可自动回收。
func close() -> void:
	if _closed:
		return
	_closed = true
	state.pending_request = null
	state.frames.clear()
	pending_next_turn_from_seat = -1
	_action_validator = null
	_skill_registry = null
	_effect_registry = null


func is_closed() -> bool:
	return _closed


# ============================================================
# 基础访问与派发
# ============================================================

## 当前状态修订号。
func state_revision() -> int:
	return int(state.revision)


## 压栈并初始化一个帧；返回帧对象。
func push_frame(frame: RefCounted) -> RefCounted:
	if _closed:
		return null
	frame.initialize(self)
	stack.push(frame)
	return frame


## 移除指定的已结束帧。
## 必须按帧 ID 移除，不能用「弹出栈顶」：一个帧可以在它自己的最后一步里压入子帧
## （例如濒死帧压入死亡帧、回合帧安排下一回合），此时栈顶已经不是这个父帧。
## 若按栈顶弹出，会误删刚压入的子帧并让父帧被重复执行（F2 实施中实际发生过的缺陷）。
## 实现委托给 SettlementStack.remove_frame，避免同一操作出现两份实现。
func pop_frame(frame_id: int) -> RefCounted:
	return stack.remove_frame(frame_id)


## 取得模式配置。
func mode_config() -> RefCounted:
	return mode


## 席位数量。
func seat_count() -> int:
	return state.players.size()


## 顺时针席位环（内部 ID 升序，从起始席位本人开始绕一圈）。
func seat_ring_clockwise(from_seat_id: int) -> Array:
	var result: Array = []
	var count := seat_count()
	if count <= 0:
		return result
	var seats: Array = state.seat_id_list()
	var values: Array = []
	for seat in seats:
		values.append(int(seat))
	if not values.has(from_seat_id):
		return _sorted_ints(values)
	var size := values.size()
	var start_index := values.find(from_seat_id)
	for offset in range(size):
		result.append(int(values[(start_index + offset) % size]))
	return result


## 逆时针席位环（从起始席位开始，按内部 ID 递减方向绕一圈；
## A v1.6 2.2 第 5 条：由主公开始行动，之后按逆时针方向依次轮流进行回合）。
func seat_ring_counter_clockwise(from_seat_id: int) -> Array:
	var result: Array = []
	var count := seat_count()
	if count <= 0:
		return result
	var seats: Array = state.seat_id_list()
	var values: Array = []
	for seat in seats:
		values.append(int(seat))
	if not values.has(from_seat_id):
		return _sorted_ints(values)
	var size := values.size()
	var start_index := values.find(from_seat_id)
	for offset in range(size):
		result.append(int(values[(start_index - offset + size * size) % size]))
	return result


## 对局座次：主公为一号位（无主公模式由起始席位起算），沿实际回合方向依次编号；保留阵亡者的座次。
## seat_id 是稳定引用，seat_number 是主公起算的对局座次，二者不可混用。
func numbered_seat_ids() -> Array:
	var lord_seat_id := -1
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		if player != null and player.is_lord:
			if lord_seat_id != -1: return []
			lord_seat_id = int(seat_id)
	if lord_seat_id != -1:
		return seat_ring_counter_clockwise(lord_seat_id)
	if mode != null and mode.lord_identity_id == &"":
		var seats: Array = state.seat_id_list()
		if seats.is_empty():
			return []
		var start_seat: int = starting_seat_id if state.players.has(starting_seat_id) else int(seats[0])
		return seat_ring_counter_clockwise(start_seat)
	return []


func seat_number(seat_id: int) -> int:
	return numbered_seat_ids().find(seat_id) + 1


## 经典身份局使用主公席位。斗地主可有多名地主，终局守卫使用当前地主阵营。
func is_lord_dead() -> bool:
	if wushuai.has_ambitious(self): return false
	if mode == null or mode.lord_identity_id == &"":
		return false
	if Modes.is_landlord_mode(state.mode_id):
		for seat_id in state.alive_seat_id_list():
			if _belongs_to_lord_role(store.player(seat_id)):
				return false
		return true
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(seat_id)
		if player != null and player.is_lord:
			return not player.alive
	return false


func _belongs_to_lord_role(player: RefCounted) -> bool:
	if Modes.is_landlord_mode(state.mode_id):
		return player.camp_id == Modes.CAMP_LANDLORD
	return player.is_lord


## 栈中是否存在正在处理主公阵亡的 DeathFrame。
func has_active_lord_death_frame() -> bool:
	for frame in state.frames:
		if frame.has_method("dead_seat_id"):
			var p: RefCounted = store.player(frame.dead_seat_id())
			if p != null and _belongs_to_lord_role(p):
				return true
			if p != null and p.identity_id == &"ambitious": return true
	return false


## 逆时针顺序的存活席位（含起始席位本人，若其存活）。
func alive_ring_counter_clockwise(from_seat_id: int) -> Array:
	var result: Array = []
	for seat_id in seat_ring_counter_clockwise(from_seat_id):
		var player: RefCounted = store.player(seat_id)
		if player != null and player.alive:
			result.append(seat_id)
	return result


## 从某席位开始的下一名存活角色（逆时针；用于回合交接）。
func next_alive_seat(from_seat_id: int) -> int:
	for seat_id in seat_ring_counter_clockwise(from_seat_id):
		if seat_id == from_seat_id:
			continue
		var player: RefCounted = store.player(seat_id)
		if player != null and player.alive:
			return seat_id
	return -1


func _sorted_ints(values: Array) -> Array:
	var result: Array = []
	result.assign(values)
	result.sort()
	return result


# ============================================================
# 区域与日志（全部经 ZoneService 校验并原子提交）
# ============================================================

## 统一的区域移动入口。
func move_cards(request: RefCounted) -> RefCounted:
	return zones.move_cards(request)


## 构造区域移动请求（可附加「公开投影遮蔽」标记；P-007 变更 6 / B 14.6）。
func make_masked_move_request(
	source_zone_id: StringName,
	target_zone_id: StringName,
	card_ids: Array,
	reason: StringName,
	context: Dictionary = {}
) -> RefCounted:
	var request: RefCounted = make_move_request(
		source_zone_id, target_zone_id, card_ids, reason, context
	)
	request.masked_public_projection = true
	return request


## 构造区域移动请求。
## p_allow_equipment_replacement 为 true 时允许同类型装备顶替（旧装备进入弃牌堆；A 2.4 / 2.5）。
func make_move_request(
	source_zone_id: StringName,
	target_zone_id: StringName,
	card_ids: Array,
	reason: StringName = &"kernel",
	context: Dictionary = {},
	allow_equipment_replacement: bool = false
) -> RefCounted:
	var request: RefCounted = zones.make_request(
		source_zone_id, target_zone_id, card_ids, reason, allow_equipment_replacement
	)
	request.context = context.duplicate(true)
	return request


## 构造一个属于某帧的请求对象（只创建，不发布；发布请用 publish_request）。
func make_choice_for_frame(frame: RefCounted) -> RefCounted:
	var request: RefCounted = ChoiceRequestScript.new()
	request.frame_id = frame.frame_id
	request.revision = state_revision()
	return request


## 当前回合已使用杀的次数（A v1.6 2.6 次数限制）。
func slash_used_this_turn() -> int:
	if state.turn == null:
		return 0
	return int(state.turn.slash_used_this_turn)


## 记录一次杀的使用。
func note_slash_used(source_seat_id: int) -> void:
	if state.turn != null and int(state.turn.turn_seat_id) == source_seat_id:
		state.turn.slash_used_this_turn = int(state.turn.slash_used_this_turn) + 1
		wuyong.used_slash(self, source_seat_id)


## 动作校验服务（ActionValidator；延迟构造，避免 preload 环）。
func action_validator() -> RefCounted:
	if _action_validator == null:
		_action_validator = ActionValidatorScript.new(self)
	return _action_validator


## 规则查询服务（RuleQueryService；延迟构造）。
func rules_query() -> RefCounted:
	return action_validator().query()


# ============================================================
# F3：效果注册表、效果作用域与无懈校验
# ============================================================

## 效果注册表（B 第 3 章 EffectRegistry）：按 definition.effect_id 绑定处理器。
## 首次访问时加载全部处理器并按内容清单绑定「一处理器多牌」的装备牌与宝物牌。
func effect_registry() -> RefCounted:
	if _effect_registry == null:
		_effect_registry = EffectRegistryScript.new()
		_effect_registry.load_all()
		_effect_registry.bind_catalog_definitions(catalog)
	return _effect_registry


## 技能注册表（F3 技能基础接口；B 第 4 章 SkillInstance / 第 7 章时机分发）。
## 只提供通用接口与测试技能桩入口，不注册任何正式武将技能效果。
func skill_registry() -> RefCounted:
	if _skill_registry == null:
		_skill_registry = SkillRegistryScript.new()
		_skill_registry.initialize(self)
	return _skill_registry


## 某个时机上按 B 第 7 章顺序排列的可触发技能实例（锁定技优先 → 席位逆时针 → 实例 ID）。
func skills_at_timing(timing: String, event_context: Dictionary = {}) -> Array:
	return skill_registry().triggered_instances(timing, event_context)


## 建立并登记一个效果作用域（B 14.1）。
func new_scope(
	owner_frame_id: int,
	parent_scope_id: int,
	scope_kind: int,
	source_card_id: int,
	source_seat_id_value: int,
	affected_seat_id: int,
	anchor_seat_id: int,
	ask_order: Array
) -> RefCounted:
	state.next_scope_id = int(state.next_scope_id) + 1
	var scope: RefCounted = EffectScopeScript.new()
	scope.setup(
		int(state.next_scope_id), owner_frame_id, parent_scope_id, scope_kind,
		source_card_id, source_seat_id_value, affected_seat_id, anchor_seat_id, ask_order
	)
	state.effect_scopes[int(scope.scope_id)] = scope
	log_event(EventJournalScript.EVENT_FRAME_PUSHED, {
		"action": "effect_scope_opened",
		"scope_id": int(scope.scope_id),
		"scope_kind": scope.kind_token(),
		"parent_scope_id": parent_scope_id,
		"source_card_id": source_card_id,
		"source_seat_id": source_seat_id_value,
		"affected_seat_id": affected_seat_id,
		"anchor_seat_id": anchor_seat_id,
		"owner_frame_id": owner_frame_id,
	})
	return scope


## 取效果作用域；不存在返回 null。
func scope(scope_id: int) -> RefCounted:
	return state.scope(scope_id)


## 设置当前活动效果作用域（无懈询问期间由窗口帧设置；-1 表示无）。
func set_active_scope(scope_id: int) -> void:
	_active_scope_id = scope_id


## 当前活动效果作用域 ID（无则 -1）。
func active_scope_id() -> int:
	return _active_scope_id


## 效果作用域的确定性文本投影（供指纹与证据）。
func scope_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	var keys: Array = state.effect_scopes.keys()
	keys.sort()
	for key in keys:
		lines.append(state.effect_scopes[key].to_line())
	return lines


## 无懈可击在该作用域下的合法候选牌（A 3.3 / B 14.1：候选与提交共用数据化校验）。
func nullify_candidates(seat_id: int, effect_scope_id: int) -> Array:
	var result: Array = []
	var player: RefCounted = store.player(seat_id)
	if player == null or not player.alive:
		return result
	for card_id in zones.cards_in(player.hand_zone_id):
		if nullify_problem(seat_id, int(card_id), effect_scope_id) == "":
			result.append(int(card_id))
	result.sort()
	return result


## 校验「席位 seat_id 用手牌 card_id 对当前活动效果作用域使用无懈可击」是否合法。
## 返回空串表示合法；否则返回可定位原因。候选生成与提交校验共用本函数（B 14.1）。
func nullify_problem(seat_id: int, card_id: int, effect_scope_id: int) -> String:
	var player: RefCounted = store.player(wuyong.provider(self, seat_id, card_id))
	if player == null:
		return "席位不存在：%d" % seat_id
	if not player.alive:
		return "已阵亡的角色不能使用无懈可击（A 2.9）：席位 %d" % seat_id
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return "实体牌不存在：%d" % card_id
	if not zones.cards_in(player.hand_zone_id).has(card_id):
		return "无懈可击必须从本人手牌使用：牌 %d 不在席位 %d 的手牌区" % [card_id, seat_id]
	var definition: RefCounted = catalog.definition(instance.definition_id)
	if definition == null:
		return "牌定义不存在：%s" % String(instance.definition_id)
	if definition.effect_id != &"effect_wuxiekeji":
		return "需要无懈可击，实际牌为「%s」" % String(instance.definition_id)
	# 作用域引用：必须存在、属于当前活动作用域、状态仍在开放窗口（B 14.1）。
	var scope: RefCounted = state.scope(effect_scope_id)
	if scope == null:
		return "效果作用域不存在：%d" % effect_scope_id
	if effect_scope_id != _active_scope_id:
		return "效果作用域不是当前活动作用域：收到 %d，当前 %d" % [
			effect_scope_id, _active_scope_id,
		]
	if not scope.window_open():
		return "效果作用域 %d 的无懈窗口已关闭（状态 %s）" % [
			effect_scope_id, scope.state_token(),
		]
	return ""

## 由某张实体牌取牌定义。
func definition_of_card(card_id: int) -> RefCounted:
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return null
	return catalog.definition(instance.definition_id)


## 延时锦囊的原使用者锚点（B 14.1：延时锦囊保存原始使用者席位作为无懈询问来源）。
func effect_seat_id(card_id: int) -> int:
	return int(state.effect_origins.get(card_id, -1)) if state.effect_origins.has(card_id) else -1


## 登记延时锦囊的原使用者锚点。
func note_effect_origin(card_id: int, seat_id: int) -> void:
	state.effect_origins[card_id] = seat_id


## 是否存在正在结算的会话终局（B 14.4：终局后停止后续牌效）。
func is_finished_session() -> bool:
	return finished or state.victory != null


## 从某锚点席位起、逆时针方向的**存活**席位环（无懈询问顺序；含锚点本人）。
## 与 alive_ring_counter_clockwise 语义相同，命名区分以便调用方按「存活环 + 跳过阵亡者」阅读。
func alive_ring_for_window(from_seat_id: int) -> Array:
	return alive_ring_counter_clockwise(from_seat_id)


## 由规则统一随机源从给定实体牌中选一张（对手手牌的随机拆取；B v1.2 第 5 章）。
## 随机只经 RngService（A 7.3 DT-01/DT-02），不调用全局随机函数。
func pick_random_card(card_ids: Array) -> int:
	if card_ids.is_empty():
		return -1
	var sorted: Array = []
	sorted.assign(card_ids)
	sorted.sort()
	var index: int = rng.next_int_in_range(0, sorted.size() - 1)
	return int(sorted[index])


## 该帧当前是否位于结算栈顶（用于「子帧是否已返回」的判断）。
func top_frame_is(frame: RefCounted) -> bool:
	if frame == null:
		return false
	var top: RefCounted = stack.top()
	if top == null:
		return false
	return int(top.frame_id) == int(frame.frame_id)


## 某帧在栈内且未结束。
func frame_active(frame: RefCounted) -> bool:
	if frame == null:
		return false
	var found: RefCounted = stack.find(int(frame.frame_id))
	if found == null:
		return false
	return not found.done


# ============================================================
# F3：酒（A v1.8 3.2 / B 14.2：增伤每回合 1 次；自救不限次数且不占增伤额度）
# ============================================================

## 本回合该席位是否已使用增伤酒（计数由当前回合标识与使用者标识索引）。
func jiu_boost_used(seat_id: int) -> bool:
	var used: Dictionary = state.jiu_boost_used
	return used.has(_jiu_counter_key(seat_id))


## 记录一次增伤酒使用。
func note_jiu_boost(seat_id: int) -> void:
	var player: RefCounted = store.player(seat_id)
	if player != null:
		if not fairy.has_skill(self, seat_id, "yaowei"):
			state.jiu_boost_used[_jiu_counter_key(seat_id)] = true
			player.set_flag(F2Enums.StateFlag.JIU_BOOST_USED, true)
		elif not wushuai.legacy_yaowei_wine and player.has_flag(F2Enums.StateFlag.JIU_BOOST_READY):
			player.hero_runtime[wushuai.WINE_EXTRA] = int(player.hero_runtime.get(wushuai.WINE_EXTRA, 0)) + 1
		player.set_flag(F2Enums.StateFlag.JIU_BOOST_READY, true)


## 是否仍有待消耗的酒增伤。
func jiu_boost_pending(seat_id: int) -> bool:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return false
	return player.has_flag(F2Enums.StateFlag.JIU_BOOST_READY)


## 使用杀时取出全部待用的酒增伤。
func consume_jiu_boost(seat_id: int) -> int:
	if not jiu_boost_pending(seat_id):
		return 0
	var player: RefCounted = store.player(seat_id)
	var amount := 1 + int(player.hero_runtime.get(wushuai.WINE_EXTRA, 0))
	player.hero_runtime.erase(wushuai.WINE_EXTRA)
	player.set_flag(F2Enums.StateFlag.JIU_BOOST_READY, false)
	return amount


## 额外回合独立重置：清除本回合的增伤计数与标记（A v1.8 / B 14.2）。
func reset_jiu_boost_for_turn() -> void:
	state.jiu_boost_used = {}
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		if player == null:
			continue
		player.set_flag(F2Enums.StateFlag.JIU_BOOST_USED, false)
		player.set_flag(F2Enums.StateFlag.JIU_BOOST_READY, false)
		player.hero_runtime.erase(wushuai.WINE_EXTRA)


func _jiu_counter_key(seat_id: int) -> String:
	var turn_number := 0
	if state.turn != null:
		turn_number = int(state.turn.turn_number)
	return "turn=%d:seat=%d" % [turn_number, seat_id]


# ============================================================
# F3：翻面与阶段跳过（A 2.5 / 2.11）
# ============================================================

## 设置某阶段在本次回合被跳过（乐不思蜀 / 兵粮寸断）。
func add_skipped_phase(seat_id: int, phase: int) -> void:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return
	var token := F2Enums.phase_skip_flag_token(phase)
	if token == &"":
		return
	player.flags[token] = true
	state.turn_skip_marks[token] = true


## 该阶段是否被标记跳过。
func phase_skipped(seat_id: int, phase: int) -> bool:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return false
	var token := F2Enums.phase_skip_flag_token(phase)
	if token == &"":
		return false
	return player.flags.has(token)


## 清除某阶段的跳过标记（该阶段被跳过时消费）。
func clear_skipped_phase(seat_id: int, phase: int) -> void:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return
	var token := F2Enums.phase_skip_flag_token(phase)
	player.flags.erase(token)
	state.turn_skip_marks.erase(token)


## 设置 / 清除翻面状态（A 2.11）。
func set_flipped(seat_id: int, value: bool) -> void:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return
	player.set_flag(F2Enums.StateFlag.FLIPPED, value)


## 设置 / 清除横置（铁索）状态（A 2.11）。
func set_chained(seat_id: int, value: bool) -> void:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return
	if not value and player.alive and player.hero_runtime.get("mingjia_locked", false): return
	player.set_flag(F2Enums.StateFlag.CHAINED, value)


# ============================================================
# F3：统一的「打出 / 使用后进入处理区」与牌张去处
# ============================================================

## 把一张牌从某人手牌移入处理区（打出 / 使用代价的统一入口；A 2.4 / 2.6）。
func play_card(
	card_id: int,
	seat_id: int,
	reason: StringName,
	context: Dictionary = {}
) -> RefCounted:
	var player: RefCounted = store.player(wuyong.provider(self, seat_id, card_id))
	if player == null:
		return zones.make_request(&"", &"", [], reason).duplicate()
	var merged: Dictionary = context.duplicate(true)
	merged["seat_id"] = seat_id
	merged["frame_id"] = int(stack.top().frame_id) if stack.top() != null else -1
	return zones.move_cards(make_move_request(
		player.hand_zone_id, ZoneIds.PROCESSING, [card_id], reason, merged
	))


## 牌的处置目的地（A 3.1 / 2.4：装备牌到装备区、宝物牌到宝物区、延时锦囊到判定区，
## 其余没有另行保留或转移效果的牌进入弃牌堆）。
func card_destination_zone(definition_id: StringName, seat_id: int) -> StringName:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return ZoneIds.DISCARD_PILE
	var definition: RefCounted = catalog.definition(definition_id)
	if definition == null:
		return ZoneIds.DISCARD_PILE
	match int(definition.default_destination):
		CardEnums.ZoneKind.EQUIPMENT:
			return player.equipment_zone_id
		CardEnums.ZoneKind.TREASURE:
			return player.treasure_zone_id
		CardEnums.ZoneKind.JUDGMENT:
			return player.judgment_zone_id
		_:
			return ZoneIds.DISCARD_PILE


## 按来源区域分组后逐组原子弃置（B 第 6 章：一组失败即停止，不做跨区域部分「假装成功」）。
## 返回最后一次移动结果；全部成功时 result.ok 为 true。空输入返回一个显式成功的移动结果
## （不是移动请求对象：请求对象没有 ok 字段）。
func send_to_discard(
	card_ids: Array,
	reason: StringName,
	context: Dictionary = {}
) -> RefCounted:
	var result: RefCounted = null
	if card_ids.is_empty():
		return zones.make_empty_success(ZoneIds.DISCARD_PILE, reason)
	var groups: Dictionary = zones.group_by_source_zone(card_ids)
	var keys: Array = groups.keys()
	# StringName ordering depends on intern allocation; compare declared zone IDs as text.
	keys.sort_custom(func(a, b): return String(a) < String(b))
	for index in range(keys.size()):
		var zone_id := StringName(str(keys[index]))
		var batch: Array = groups[keys[index]]
		var merged: Dictionary = context.duplicate(true)
		merged["reason_detail"] = String(reason)
		var move: RefCounted = zones.move_cards(make_move_request(
			zone_id, ZoneIds.DISCARD_PILE, batch, reason, merged
		))
		result = move
		if not move.ok:
			log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
				"reason": "弃置失败",
				"error_code": String(move.error_code),
				"message": move.message,
				"source_zone_id": String(zone_id),
				"card_ids": Array(batch),
				"completed_groups": index,
			})
			return result
	return result


# ============================================================
# F3：帧构造工厂（避免帧之间循环 preload；由内核统一 new + push）
# ============================================================

## 构造并压入一个效果选择帧（效果与装备时机需要目标/使用者做出「选牌 / 选选项」时使用）。
## p_context 支持 min_count / max_count / min_targets / max_targets / card_candidates /
## target_candidates 等字段；其余键进入请求上下文。返回已压入的帧对象。
func kernel_new_choice_frame(
	seat_id: int,
	choice_kind: int,
	options: Array,
	can_pass: bool,
	p_context: Dictionary
) -> RefCounted:
	var frame: RefCounted = EffectChoiceFrameScript.new()
	frame.source_seat_id = seat_id
	frame.local["choice_kind"] = choice_kind
	frame.local["seat_id"] = seat_id
	frame.local["options"] = Array(options)
	frame.local["can_pass"] = can_pass
	frame.local["card_candidates"] = Array(p_context.get("card_candidates", []))
	frame.local["target_candidates"] = Array(p_context.get("target_candidates", []))
	frame.local["min_count"] = int(p_context.get("min_count", 1))
	frame.local["max_count"] = int(p_context.get("max_count", 1))
	frame.local["min_targets"] = int(p_context.get("min_targets", 0))
	frame.local["max_targets"] = int(p_context.get("max_targets", 0))
	var request_context := p_context.duplicate(true)
	request_context.erase("card_candidates")
	request_context.erase("target_candidates")
	request_context.erase("min_count")
	request_context.erase("max_count")
	request_context.erase("min_targets")
	request_context.erase("max_targets")
	frame.local["context"] = request_context
	push_frame(frame)
	return frame


## 「离开装备区」时机（B 第 7 章 AFTER_LEAVING_EQUIPMENT）。
## A 3.5.2 白银狮子（锁定技）：当你失去装备区里的此牌后，回复 1 点体力。
## 类型与区域双重隔离（A 3.6.2 TR-03）：宝物牌离开宝物区不触发本时机，反之亦然。
## p_owner_seat_id 为该牌离开前所属的席位（由调用方在移动前记录）。
## 返回是否触发了回复。
func on_equipment_left(card_id: int, p_owner_seat_id: int) -> bool:
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return false
	if instance.definition_id != &"baiyinshizi":
		# 其他装备牌目前没有已定义的「离开装备区」效果；只记录时机。
		log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"action": "after_leaving_equipment",
			"card_id": card_id,
			"definition_id": String(instance.definition_id),
			"seat_id": p_owner_seat_id,
			"timing": "AFTER_LEAVING_EQUIPMENT",
			"effect": "none_defined",
		})
		return false
	var player: RefCounted = store.player(p_owner_seat_id)
	if player == null or not player.alive:
		return false
	var before: int = player.health
	var prevented: bool = fairy.prevent(self, p_owner_seat_id, p_owner_seat_id, "card", "baiyinshizi_heal")
	var restored: int = 0 if prevented else heal(p_owner_seat_id, 1)
	log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": p_owner_seat_id,
		"action": "baiyinshizi_heal_on_leave",
		"card_id": card_id,
		"before": before,
		"after": player.health,
		"amount": restored,
		"timing": "AFTER_LEAVING_EQUIPMENT",
	})
	return restored > 0
## 由 DamageFrame 调用，避免伤害帧直接 preload 自身造成循环依赖（F4-A / P-009）。
##
## `push_chain_damage_frame`：创建并压入**恰好一个**传导子伤害帧。
## 调度帧一次只调用它一次，子帧完整结算并出栈后调度帧才继续下一席，
## 因此不存在「一次压入全体子帧再依赖 LIFO 反序结算」的路径（B v1.3.3 15.3 单目标推进）。
##
## 子帧携带的上下文（全部为不可变值，不回写基数、不重复加来源酒增伤）：
##   - `chain_origin_frame_id` = 调度帧 ID（父子归属双向绑定；`frame.parent_frame_id`
##     由压栈时的栈顶自动推导，即调度帧本身）；
##   - `chain_origin_target_seat_id` = 最初横置目标席位；
##   - `chain_base_amount` = 固定基数（最初目标最终实际伤害）；
##   - `chain_origin_source_seat_id` = 原伤害来源（来源已阵亡也保留原 ID）。
func push_chain_damage_frame(
	origin_frame_id: int,
	source_seat_id_value: int,
	victim_seat_id: int,
	amount: int,
	attribute: int,
	card_id: int,
	origin_target_seat_id: int = -1
) -> RefCounted:
	var frame: RefCounted = DamageFrameScript.new()
	frame.source_seat_id = source_seat_id_value
	frame.target_seat_ids = [victim_seat_id]
	frame.local["amount"] = amount
	frame.local["attribute"] = attribute
	frame.local["cause"] = "chain_conduction"
	frame.local["card_id"] = card_id
	frame.local["prevented"] = false
	frame.local["chain_origin_frame_id"] = origin_frame_id
	frame.local["chain_origin_target_seat_id"] = origin_target_seat_id
	# 子帧只携带固定基数与来源上下文，不回写原帧基数，也不重新施加来源的酒增伤。
	frame.local["chain_base_amount"] = amount
	frame.local["chain_origin_source_seat_id"] = source_seat_id_value
	return push_frame(frame)


## 由 DamageFrame 在批次真正启动时调用（F4-A / P-009）：创建并压入**唯一**的传导批次调度帧。
## 调度帧保存不可变批次上下文、回合锚点与启动时读取的完整逆时针检查环，
## 之后每次只分派一个子伤害并逐席推进（见 ChainConductionFrame）。
func push_chain_conduction_frame(
	origin_frame_id: int,
	origin_target_seat_id: int,
	source_seat_id_value: int,
	attribute: int,
	chain_base_amount: int,
	card_id: int,
	anchor_seat_id: int,
	seat_ring: Array
) -> RefCounted:
	var frame: RefCounted = ChainConductionFrameScript.new()
	frame.source_seat_id = source_seat_id_value
	frame.local["origin_frame_id"] = origin_frame_id
	frame.local["origin_target_seat_id"] = origin_target_seat_id
	frame.local["source_seat_id"] = source_seat_id_value
	frame.local["attribute"] = attribute
	frame.local["chain_base_amount"] = chain_base_amount
	frame.local["card_id"] = card_id
	frame.local["anchor_seat_id"] = anchor_seat_id
	frame.local["seat_ring"] = Array(seat_ring)
	frame.local["planned_seat_ids"] = Array(seat_ring)
	frame.local["check_cursor"] = 0
	frame.local["completed_seat_ids"] = []
	frame.local["checked_seat_ids"] = []
	frame.local["skipped_seat_ids"] = []
	frame.local["current_child_frame_id"] = -1
	frame.local["active_child_seat_id"] = -1
	return push_frame(frame)


## 传导子伤害帧完成其全部检查（伤害、救援、死亡奖惩、胜负判定与既有重置）时，
## 把本次子伤害的真实结果交给所属调度帧固化（`DamageFrame._step_chain` 唯一调用点）。
##
## 为什么必须由子帧主动交接：子帧完成后会被推进循环立即出栈，调度帧随后才被推进；
## 若调度帧此时再去栈内查找子帧，只能得到 `null`，完成记录就会退化为默认值，
## 使「成功受伤」与「完全防止」在权威日志里没有区别（B v1.3.3 15.3 进度与事件要求
## 两者有明确结果区别）。本方法只写入调度帧的 local，不改变任何结算顺序。
func note_chain_child_result(
	scheduler_frame_id: int,
	seat_id: int,
	applied_amount: int,
	prevented: bool,
	child_frame_id: int
) -> void:
	var scheduler: RefCounted = stack.find(scheduler_frame_id)
	if scheduler == null:
		return
	if stack.find(scheduler_frame_id) != scheduler:
		return
	if str(scheduler.kind_token()) != "CHAIN_CONDUCTION":
		return
	scheduler.local["child_result_captured"] = true
	scheduler.local["child_applied_amount"] = applied_amount
	scheduler.local["child_prevented"] = prevented
	scheduler.local["child_result_seat_id"] = seat_id
	scheduler.local["child_result_frame_id"] = child_frame_id


## 受传导者（含初始目标）实际受伤后的统一重置与记录（A 2.11；B v1.3.3 15.3）。
## 只对**实际受到传导／初始伤害**的角色调用：完全防止者不重置，也不得伪造本记录。
## `origin_frame_id` 为该角色所属子伤害帧 ID（初始目标为其原伤害帧 ID），供日志归属定位。
func conduct_chain_reset(
	seat_id: int,
	source_seat_id_value: int,
	attribute: int,
	amount: int,
	card_id: int,
	origin_frame_id: int
) -> void:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return
	set_chained(seat_id, false)
	log_event(EventJournalScript.EVENT_PHASE_ACTION, {
		"seat_id": seat_id,
		"action": "chain_damaged_and_reset",
		"source_seat_id": source_seat_id_value,
		"attribute": attribute,
		"amount": amount,
		"card_id": card_id,
		"origin_frame_id": origin_frame_id,
	})


## 建立并压入一个无懈窗口帧。
func new_nullify_frame(
	anchor_seat_id: int,
	affected_seat_id: int,
	scope_id: int,
	card_id: int
) -> RefCounted:
	var frame: RefCounted = NullifyFrameScript.new()
	frame.source_seat_id = anchor_seat_id
	frame.target_seat_ids = [affected_seat_id]
	frame.local["scope_id"] = scope_id
	frame.local["card_id"] = card_id
	return push_frame(frame)


## 建立并压入一个实体牌使用帧。
func new_card_use_frame(seat_id: int, targets: Array, card_id: int, extra: Dictionary = {}) -> RefCounted:
	var frame: RefCounted = CardUseFrameScript.new()
	frame.source_seat_id = seat_id
	frame.target_seat_ids = targets.duplicate()
	frame.local = extra.duplicate()
	frame.local["card_id"] = card_id
	frame.local["targets"] = frame.target_seat_ids.duplicate()
	return push_frame(frame)


## 建立并压入一个杀结算帧。
func new_slash_frame(
	source_seat_id_value: int,
	targets: Array,
	card_id: int,
	extra: Dictionary = {}
) -> RefCounted:
	var frame: RefCounted = SlashFrameScript.new()
	frame.source_seat_id = source_seat_id_value
	frame.target_seat_ids = Array(targets)
	frame.processing_card_ids = [card_id]
	frame.local["card_id"] = card_id
	for key in extra.keys():
		frame.local[key] = extra[key]
	return push_frame(frame)


## 建立并压入一个判定帧；调用方通过返回的帧读取 judgment_result()。
func new_judgment_frame(
	judged_seat_id: int,
	source_seat_id_value: int,
	reason: String,
	extra: Dictionary = {}
) -> RefCounted:
	var frame: RefCounted = JudgmentFrameScript.new()
	frame.source_seat_id = source_seat_id_value
	frame.target_seat_ids = [judged_seat_id]
	frame.local["judged_seat_id"] = judged_seat_id
	frame.local["reason"] = reason
	for key in extra.keys():
		frame.local[key] = extra[key]
	return push_frame(frame)


## 建立并压入一个拼点帧。
func new_pin_dian_frame(
	initiator_seat_id: int,
	participants: Array,
	reason: String
) -> RefCounted:
	var frame: RefCounted = PinDianFrameScript.new()
	frame.source_seat_id = initiator_seat_id
	frame.target_seat_ids = Array(participants)
	frame.local["initiator_seat_id"] = initiator_seat_id
	frame.local["participants"] = Array(participants)
	frame.local["reason"] = reason
	return push_frame(frame)


## 无懈作用域是否已被有效抵消（供牌效帧在子帧返回后读取）。
func scope_nullified(scope_id: int) -> bool:
	var scope: RefCounted = state.scope(scope_id)
	if scope == null:
		return false
	return bool(scope.nullified)


## 五谷丰登的处理区共享牌池（F4-A：专属池 API，**不再扫描处理区推断成员**）。
##
## 依据：B v1.3.2 15.5 / 16.8 DEF-02 —— 会话内唯一 pool_id；成员／实体标签与亮出移动
## 在同一已提交步骤完成；候选、答复与清池一律走三重一致性校验；禁止据区域 ID 反推池成员。
##
## 亮出并建立专属池：主牌堆 → 处理区（需要时先重洗弃牌堆），移牌与登记池成员／标签
## 在同一次区域提交内完成。两堆皆空时不建立池（返回 pool_id=0）。
func reveal_into_pool(
	owner_frame_id: int,
	source_card_id: int,
	source_seat_id: int,
	count: int,
	scope_id: int = -1,
	reason: StringName = &"harvest_reveal"
) -> Dictionary:
	var revealed: Array = []
	var pool_id: int = 0
	while revealed.size() < maxi(0, count):
		var deck: RefCounted = store.zone(ZoneIds.MAIN_DECK)
		if deck.size() == 0:
			var reshuffle: RefCounted = zones.reshuffle_discard_into_main_deck(reason)
			if not reshuffle.ok:
				return {"ok": false, "error": reshuffle.message}
			deck = store.zone(ZoneIds.MAIN_DECK)
			if deck.size() == 0:
				break
		var take: int = mini(maxi(0, count) - revealed.size(), deck.size())
		var batch: Array = Array(deck.peek_top(take))
		var creating := pool_id == 0
		var batch_pool_id := int(state.next_pool_id) + 1 if creating else pool_id
		var request: RefCounted = make_move_request(
			ZoneIds.MAIN_DECK, ZoneIds.PROCESSING, batch, reason,
			{"seat_id": source_seat_id, "pool_id": batch_pool_id}
		)
		request.transient_pool_id = batch_pool_id
		request.transient_pool_mode = &"create" if creating else &"extend"
		request.pool_initial_card_ids = batch.duplicate()
		request.pool_owner_frame_id = owner_frame_id
		request.pool_source_card_id = source_card_id
		request.pool_source_seat_id = source_seat_id
		request.pool_scope_id = scope_id
		request.actor_seat_id = source_seat_id
		var move: RefCounted = zones.move_cards(request)
		if not move.ok: return {"ok": false, "error": move.message}
		if creating:
			pool_id = batch_pool_id
			state.next_pool_id = pool_id
		revealed.append_array(Array(move.moved_card_ids))
	if revealed.is_empty():
		return {"ok": true, "pool_id": 0, "revealed_card_ids": []}
	return {"ok": true, "pool_id": pool_id, "revealed_card_ids": revealed}


## 取专属池；不存在返回 null。
func transient_pool(pool_id: int) -> RefCounted:
	return state.transient_pool(pool_id)


## 三重一致性校验（成员属于本池、当前区域为 processing、标签等于 pool_id）。
## 返回空串表示合法；候选生成与最终答复共用本函数。
func pool_member_problem(pool_id: int, card_id: int) -> String:
	var pool: RefCounted = state.transient_pool(pool_id)
	if pool == null:
		return "专属池不存在：%d（B 15.5：禁止扫描处理区推断成员）" % pool_id
	if bool(pool.closed):
		return "专属池已关闭：%d" % pool_id
	if not pool.has_member(card_id):
		return "实体牌 %d 不是池 %d 的剩余成员" % [card_id, pool_id]
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return "实体牌 %d 不存在" % card_id
	if int(instance.transient_pool_id) != pool_id:
		return "实体牌 %d 的池标签 %d 与池 %d 不一致" % [
			card_id, int(instance.transient_pool_id), pool_id,
		]
	if instance.current_zone_id != ZoneIds.PROCESSING:
		return "池成员 %d 当前不在处理区：%s" % [card_id, String(instance.current_zone_id)]
	return ""


## 当前可选的池候选（升序；逐张通过三重一致性校验；不再补入任何池外牌）。
func pool_choice_candidates(pool_id: int) -> Array:
	var pool: RefCounted = state.transient_pool(pool_id)
	var result: Array = []
	if pool == null or bool(pool.closed):
		return result
	for value in pool.remaining_card_ids:
		var card_id := int(value)
		if pool_member_problem(pool_id, card_id) == "":
			result.append(card_id)
	result.sort()
	return result


## 目标从专属池取得一张：移牌（处理区 → 手牌区）、剩余成员删除与标签清除原子完成。
func take_pool_card(
	pool_id: int,
	card_id: int,
	target_seat_id: int,
	reason: StringName = &"harvest_gain"
) -> RefCounted:
	var player: RefCounted = store.player(target_seat_id)
	var target_zone: StringName = player.hand_zone_id if player != null else &"zone:missing_hand"
	var request: RefCounted = make_move_request(
		ZoneIds.PROCESSING, target_zone, [card_id], reason,
		{"seat_id": target_seat_id, "pool_id": pool_id}
	)
	request.transient_pool_id = pool_id
	request.transient_pool_mode = &"take"
	request.actor_seat_id = target_seat_id
	return zones.move_cards(request)


## 清池：把仍在处理区且标签属于本池的剩余成员一次性移入弃牌堆并关闭池，
## 清除标签；已取得的牌与已失标签的成员不重复移动（B 15.5 / 14.4）。
func finalize_transient_pool(pool_id: int, reason: StringName = &"harvest_cleanup") -> RefCounted:
	var pool: RefCounted = state.transient_pool(pool_id)
	if pool == null or bool(pool.closed):
		return zones.make_empty_success(ZoneIds.PROCESSING, reason)
	var movable: Array = []
	var stale: Array = []
	for value in pool.remaining_card_ids:
		var card_id := int(value)
		var instance: RefCounted = store.card(card_id)
		if instance != null and instance.current_zone_id == ZoneIds.PROCESSING \
				and int(instance.transient_pool_id) == pool_id:
			movable.append(card_id)
		else:
			stale.append(card_id)
	if movable.is_empty():
		# 没有可移动的剩余成员：只清除陈旧成员并关闭池，不产生任何移牌。
		for card_id in stale:
			pool.remove_member(card_id)
			var instance: RefCounted = store.card(card_id)
			if instance != null and int(instance.transient_pool_id) == pool_id:
				instance.transient_pool_id = 0
		pool.closed = true
		log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": pool.source_seat_id,
			"action": "transient_pool_closed",
			"pool_id": pool_id,
			"card_id": pool.source_card_id,
			"remaining_moved": 0,
			"stale_members": stale,
			"reason": String(reason),
		})
		return zones.make_empty_success(ZoneIds.PROCESSING, reason)
	var request: RefCounted = make_move_request(
		ZoneIds.PROCESSING, ZoneIds.DISCARD_PILE, movable, reason,
		{"pool_id": pool_id, "stale_members": stale}
	)
	request.transient_pool_id = pool_id
	request.transient_pool_mode = &"clear"
	request.actor_seat_id = pool.source_seat_id
	var move: RefCounted = zones.move_cards(request)
	if move.ok:
		for card_id in stale:
			pool.remove_member(card_id)
		log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": pool.source_seat_id,
			"action": "transient_pool_closed",
			"pool_id": pool_id,
			"card_id": pool.source_card_id,
			"remaining_moved": move.moved_card_ids.size(),
			"moved_card_ids": Array(move.moved_card_ids),
			"stale_members": stale,
			"reason": String(reason),
		})
	return move


## 清理由某帧建立的全部专属池（帧收尾与终局收尾共用；幂等，不重复移动）。
func finalize_pools_of_frame(frame_id: int, reason: StringName = &"frame_cleanup") -> Array:
	var finalized: Array = []
	var ids: Array = state.transient_pools.keys()
	ids.sort()
	for value in ids:
		var pool: RefCounted = state.transient_pool(int(value))
		if pool == null or bool(pool.closed):
			continue
		if int(pool.owner_frame_id) != frame_id:
			continue
		var move: RefCounted = finalize_transient_pool(int(value), reason)
		finalized.append({
			"pool_id": int(value),
			"ok": move.ok,
			"moved_card_ids": Array(move.moved_card_ids),
		})
	return finalized


## 池一致性检查（供快照导出／导入的双向校验；B v1.3.2 16.8）。
## 返回空数组表示一致。检查项：成员不重复且来自初始序列、均位于 processing 且标签一致、
## 同一实体不属于多个池、每个带标签实体必须对应存活池的剩余成员、已取走的历史初始牌不残留标签。
func collect_pool_consistency_problems() -> PackedStringArray:
	var problems := PackedStringArray()
	var tagged := {}
	var ids: Array = state.transient_pools.keys()
	ids.sort()
	for value in ids:
		var pool_id := int(value)
		var pool: RefCounted = state.transient_pool(pool_id)
		if pool == null:
			problems.append("池表引用了不存在的池对象：%d" % pool_id)
			continue
		var seen := {}
		for raw in pool.remaining_card_ids:
			var card_id := int(raw)
			if seen.has(card_id):
				problems.append("池 %d 的剩余成员重复：%d" % [pool_id, card_id])
			seen[card_id] = true
			if not pool.initial_card_ids.has(card_id):
				problems.append("池 %d 的剩余成员 %d 不在初始亮出序列内" % [pool_id, card_id])
			var instance: RefCounted = store.card(card_id)
			if instance == null:
				problems.append("池 %d 的成员 %d 不是已登记的实体牌" % [pool_id, card_id])
				continue
			if instance.current_zone_id != ZoneIds.PROCESSING:
				problems.append("池 %d 的成员 %d 当前不在处理区：%s" % [
					pool_id, card_id, String(instance.current_zone_id),
				])
			if int(instance.transient_pool_id) != pool_id:
				problems.append("池 %d 的成员 %d 标签不一致：%d" % [
					pool_id, card_id, int(instance.transient_pool_id),
				])
			if tagged.has(card_id):
				problems.append("实体牌 %d 同时属于多个池：%d 与 %d" % [
					card_id, int(tagged[card_id]), pool_id,
				])
			tagged[card_id] = pool_id
	for card_id in state.cards.keys():
		var instance: RefCounted = store.card(int(card_id))
		if instance == null:
			continue
		var tag := int(instance.transient_pool_id)
		if tag <= 0:
			continue
		var pool: RefCounted = state.transient_pool(tag)
		if pool == null:
			problems.append("实体牌 %d 带池标签 %d 但没有对应的池（禁止扫描处理区补齐）" % [card_id, tag])
			continue
		if bool(pool.closed):
			problems.append("实体牌 %d 带池标签 %d 但该池已关闭" % [card_id, tag])
			continue
		if not tagged.has(int(card_id)):
			problems.append("实体牌 %d 带池标签 %d 但不是该池的剩余成员" % [card_id, tag])
	return problems



## 区域 ID 工具（供帧使用）。
func zone_main_deck() -> StringName:
	return ZoneIds.MAIN_DECK


func zone_discard_pile() -> StringName:
	return ZoneIds.DISCARD_PILE


func zone_processing() -> StringName:
	return ZoneIds.PROCESSING


## 手牌中的某个牌名定义 ID 列表（升序；不泄露给其他角色的观察者）。
func hand_card_ids_of_definition(seat_id: int, definition_id: StringName) -> Array:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return []
	var result: Array = []
	for card_id in zones.cards_in(player.hand_zone_id):
		var instance: RefCounted = store.card(card_id)
		if instance != null and instance.definition_id == definition_id:
			result.append(card_id)
	result.sort()
	return result


## 手牌数量。
func hand_count(seat_id: int) -> int:
	return zones.hand_count(seat_id)


## 某角色的全部区域牌 ID（手牌、装备区、宝物区、判定区）。
func all_character_card_ids(seat_id: int) -> Array:
	var player: RefCounted = store.player(seat_id)
	if player == null:
		return []
	var result: Array = []
	for zone_id in player.character_zone_ids():
		for card_id in zones.cards_in(zone_id):
			result.append(card_id)
	result.sort()
	return result


## 追加一条事件（含回合、阶段、帧与父帧、结算深度；B 第 4 章 RuleEvent）。
func log_event(event_type: StringName, payload: Dictionary) -> Dictionary:
	var frame: RefCounted = stack.top()
	var record := payload.duplicate(true)
	record["turn_number"] = int(state.turn.turn_number) if state.turn != null else 0
	record["turn_seat_id"] = int(state.turn.turn_seat_id) if state.turn != null else -1
	record["phase"] = int(state.turn.phase) if state.turn != null else -1
	record["phase_label"] = F2Enums.phase_label(int(state.turn.phase)) if state.turn != null else ""
	record["frame_id"] = frame.frame_id if frame != null else -1
	record["parent_frame_id"] = frame.parent_frame_id if frame != null else -1
	record["frame_kind"] = frame.kind_token() if frame != null else ""
	record["frame_step"] = frame.step_name() if frame != null else ""
	record["resolution_depth"] = stack.resolution_depth()
	record["revision"] = state_revision()
	return journal.append(event_type, record)


# ============================================================
# 请求的发布、过期判定与令牌
# ============================================================

## 由帧发布一个请求：生成请求 ID、序号、过期令牌并写入权威状态。
## 接收角色（seat_id）由帧负责设置；帧若未设置（< 0），回退为帧的来源席位。
func publish_request(frame: RefCounted, request: RefCounted) -> RefCounted:
	if int(request.seat_id) < 0:
		request.seat_id = frame.source_seat_id
	state.request_seq = int(state.request_seq) + 1
	request.seq = int(state.request_seq)
	request.frame_id = frame.frame_id
	request.owner_frame_id = frame.frame_id
	request.request_id = StringName("%d:%d:%s" % [
		frame.frame_id, request.seq, request.kind_token(),
	])
	request.revision = state_revision()
	request.token = request_token(frame, request)
	# F4-A（B v1.3.2 16.3）：请求携带会话 ID、协议版本与 payload 白名单；
	# 投影只含本人必要的选择参数，不暴露内部令牌派生材料。
	request.session_id = state.session_id
	request.protocol_version = state.protocol_version
	request.payload_whitelist = payload_whitelist_for(request.kind)
	request.dependency_note = "frame=%d;rev=%d;cards=%d;seats=%d" % [
		request.frame_id, request.revision,
		Array(request.card_candidates).size(), Array(request.target_candidates).size(),
	]
	state.pending_request = request
	log_event(EventJournalScript.EVENT_CHOICE_REQUESTED, {
		"request_id": String(request.request_id),
		"request_seq": request.seq,
		"seat_id": request.seat_id,
		"kind": request.kind_token(),
		"frame_id": frame.frame_id,
		"action_count": request.actions.size(),
		"card_candidate_count": request.card_candidates.size(),
		"target_candidate_count": request.target_candidates.size(),
		"options": Array(request.options),
		"can_pass": request.can_pass,
		"min_count": request.min_count,
		"max_count": request.max_count,
		"min_targets": request.min_targets,
		"max_targets": request.max_targets,
		"context": request.context.duplicate(true),
	})
	return request


## 请求的过期令牌：由「请求所依赖的卡牌当前区域」与「所依赖席位的存活/体力/手牌数」派生。
## 任何一项发生变化都使旧请求过期（B v1.0 第 10 章：状态修订号用于去重和过期拒绝）。
func request_token(frame: RefCounted, request: RefCounted) -> String:
	var parts := PackedStringArray()
	parts.append("frame=%d" % frame.frame_id)
	parts.append("kind=%s" % request.kind_token())
	var card_ids: Array = []
	card_ids.append_array(request.card_candidates)
	card_ids.append_array(frame.processing_card_ids)
	card_ids.sort()
	parts.append("cards=%s" % _card_facts(card_ids))
	var seat_ids: Array = []
	seat_ids.append(request.seat_id)
	seat_ids.append_array(frame.target_seat_ids)
	seat_ids.append_array(request.target_candidates)
	if request.context.has("dropping_seat_id"):
		seat_ids.append(int(request.context["dropping_seat_id"]))
	if request.context.has("killer_seat_id"):
		seat_ids.append(int(request.context["killer_seat_id"]))
	var unique_seats := {}
	for seat_id in seat_ids:
		if int(seat_id) >= 0:
			unique_seats[int(seat_id)] = true
	seat_ids = unique_seats.keys()
	seat_ids.sort()
	parts.append("seats=%s" % _seat_facts(seat_ids))
	return "|".join(parts)


func _card_facts(card_ids: Array) -> String:
	var parts := PackedStringArray()
	for card_id in card_ids:
		var instance: RefCounted = store.card(int(card_id))
		if instance == null:
			parts.append("%d:missing" % int(card_id))
		else:
			parts.append("%d:%s" % [int(card_id), String(instance.current_zone_id)])
	return ",".join(parts)


func _seat_facts(seat_ids: Array) -> String:
	var parts := PackedStringArray()
	for seat_id in seat_ids:
		var player: RefCounted = store.player(int(seat_id))
		if player == null:
			parts.append("%d:missing" % int(seat_id))
		else:
			parts.append("%d:%s:%d:%d:%d" % [
				int(seat_id), str(player.alive), player.health, player.max_health,
				hand_count(int(seat_id)),
			])
	return ",".join(parts)


# ============================================================
# 推进
# ============================================================

## 推进直到遇到边界：需要输入、已结束、预算耗尽或明确错误
## （B v1.0 第 5 章 advance_until_boundary）。
## p_budget < 0 表示使用默认预算。
func advance_until_boundary(p_budget: int = -1) -> RefCounted:
	var result: RefCounted = AdvanceResultScript.new()
	result.revision = state_revision()
	result.journal_seq = journal.size()
	if _closed:
		result.status = AdvanceResultScript.STATUS_ERROR
		result.error_code = &"SESSION_CLOSED"
		result.message = "会话已关闭，不能继续推进"
		return result
	if finished and state.termination_state == TERMINATION_FINISHED:
		result.status = AdvanceResultScript.STATUS_FINISHED
		result.victory = state.victory
		return result
	var budget := DEFAULT_STEP_BUDGET if p_budget < 0 else p_budget
	while true:
		if budget <= 0:
			result.status = AdvanceResultScript.STATUS_BUDGET_YIELD
			result.message = "步数预算耗尽，仅让出执行，不产生胜负"
			_finish_advance_result(result)
			return result
		budget -= 1
		# 终局守卫：主公阵亡必须自动结束对局进入结算逻辑（原规划 E1 终局保障）。
		# 若栈中存在正在处理主公阵亡的 DeathFrame，让其推进完成身份揭示、卡牌弃置与胜利判定；
		# 若没有活跃的 DeathFrame（例如技能中途直接导致主公死亡且未压入死亡帧），终局守卫兜底介入。
		if is_lord_dead() and state.victory == null and not has_active_lord_death_frame():
			evaluate_victory(-1)
		# B v1.2 14.4 / A v1.8 2.3：终局后只做技术收尾——不再产生任何游戏效果，
		# 也不再返回 NEED_INPUT；清理完成前按计算预算让出执行。
		if finished or state.victory != null:
			if run_termination_cleanup():
				result.status = AdvanceResultScript.STATUS_FINISHED
				result.victory = state.victory
			else:
				result.status = AdvanceResultScript.STATUS_BUDGET_YIELD
				result.message = "终局技术收尾未完成（CLEANUP），按计算预算让出执行；不返回 NEED_INPUT"
			_finish_advance_result(result)
			return result
		wuyong.enforce(self)
		if state.pending_request != null:
			result.status = AdvanceResultScript.STATUS_NEED_INPUT
			result.request = state.pending_request
			_finish_advance_result(result)
			return result
		var frame: RefCounted = stack.top()
		if frame == null and pending_next_turn_from_seat >= 0:
			var next_anchor: int = pending_next_turn_from_seat
			pending_next_turn_from_seat = -1
			begin_next_turn(next_anchor)
			frame = stack.top()
		if frame == null:
			result.status = AdvanceResultScript.STATUS_ERROR
			result.error_code = &"NO_ACTIVE_FRAME"
			result.message = "结算栈为空：回合结算已全部完成，但没有产生待答请求或终局结果"
			_finish_advance_result(result)
			return result
		var stepping_frame_id: int = frame.frame_id
		var step_result: RefCounted = frame.step()
		result.steps += 1
		if step_result == null:
			result.status = AdvanceResultScript.STATUS_ERROR
			result.error_code = &"FRAME_STEP_FAILED"
			result.message = "结算帧 %d(%s) 的 step() 未返回结果（运行期异常）" % [
				stepping_frame_id, frame.kind_token(),
			]
			_finish_advance_result(result)
			return result
		if step_result.status == StepResultScript.STATUS_NEED_INPUT:
			if wuyong.intercept_response(self, state.pending_request) or longgong.intercept_response(self, state.pending_request): continue
			result.status = AdvanceResultScript.STATUS_NEED_INPUT
			result.request = step_result.request
			_finish_advance_result(result)
			return result
		if step_result.status == StepResultScript.STATUS_SPEC_GAP:
			result.status = AdvanceResultScript.STATUS_SPEC_GAP
			result.error_code = step_result.error_code
			result.message = step_result.message
			_finish_advance_result(result)
			return result
		if step_result.status == StepResultScript.STATUS_ERROR:
			result.status = AdvanceResultScript.STATUS_ERROR
			result.error_code = step_result.error_code
			result.message = step_result.message
			_finish_advance_result(result)
			return result
		if frame.done:
			var popped: RefCounted = pop_frame(stepping_frame_id)
			if popped == null:
				result.status = AdvanceResultScript.STATUS_ERROR
				result.error_code = &"FRAME_NOT_FOUND"
				result.message = "已结束的结算帧 %d 不在栈内" % stepping_frame_id
				_finish_advance_result(result)
				return result
			log_event(EventJournalScript.EVENT_FRAME_POPPED, {
				"frame_id": popped.frame_id,
				"frame_kind": popped.kind_token(),
				"parent_frame_id": popped.parent_frame_id,
				"result_code": String(popped.result_code),
				"depth_after": stack.resolution_depth(),
			})
			# 回合交接在旧回合帧确实被移除之后执行：这样新回合帧的父帧会是仍然存在的帧。
			if pending_next_turn_from_seat >= 0:
				var from_seat: int = pending_next_turn_from_seat
				pending_next_turn_from_seat = -1
				begin_next_turn(from_seat)
	# 防御性收尾：循环只会在上述分支内返回；此处的返回保证函数在所有路径上都有返回值。
	result.status = AdvanceResultScript.STATUS_BUDGET_YIELD
	result.message = "步数预算耗尽，仅让出执行，不产生胜负"
	_finish_advance_result(result)
	return result


func _finish_advance_result(result: RefCounted) -> void:
	result.revision = state_revision()
	result.journal_seq = journal.size()


# ============================================================
# F3：终局技术收尾（B v1.2 14.4 / A v1.8 2.3）
# ============================================================

## 终局技术收尾：只清理处理区中已登记的牌、作废待答请求、移除剩余帧，
## 不产生任何新的游戏效果（不再触发技能、伤害、回复、救援、奖惩或回合推进）。
## 返回 true 表示收尾已完成（termination_state = FINISHED）。
func run_termination_cleanup() -> bool:
	if state.termination_state == TERMINATION_FINISHED:
		return true
	if state.termination_state == TERMINATION_RUNNING:
		state.termination_state = TERMINATION_CLEANUP
		log_event(EventJournalScript.EVENT_VICTORY_CHECK, {
			"trigger_seat_id": -1,
			"finished": true,
			"action": "termination_cleanup_started",
			"winning_camp": String(state.victory.winning_camp) if state.victory != null else "",
			"reason": "game_finished_stop_remaining_effects",
		})
	# 1) 作废待答请求（不调用会重新询问的恢复回调）。
	if state.pending_request != null:
		var request: RefCounted = state.pending_request
		log_event(EventJournalScript.EVENT_REQUEST_OVERTAKEN, {
			"request_id": String(request.request_id),
			"request_seq": int(request.seq),
			"seat_id": int(request.seat_id),
			"owner_frame_id": int(request.owner_frame_id),
			"reason": "game_finished_cleanup",
		})
		state.pending_request = null
	# 2) 处理区中已登记的牌按稳定实体 ID 次序移入弃牌堆（去重；不移动已被取得或已进入目标区域的牌）。
	var processing: Array = zones.cards_in(ZoneIds.PROCESSING)
	var unique: Array = []
	for card_id in processing:
		if not unique.has(int(card_id)):
			unique.append(int(card_id))
	unique.sort()
	if not unique.is_empty():
		log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": -1,
			"action": "termination_cleanup_processing_zone",
			"card_ids": unique,
			"count": unique.size(),
		})
		send_to_discard(unique, &"termination_cleanup", {"reason": "game_finished"})
	# 2.5) 兜底清理所有阵亡角色的卡牌与身份（防止提前终局导致死者残留手牌/装备/判定牌违反不变量）。
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		if player != null and not player.alive:
			if player.identity_reveal != F2Enums.IdentityReveal.PUBLIC \
					and player.identity_reveal != F2Enums.IdentityReveal.REVEALED:
				player.identity_reveal = F2Enums.IdentityReveal.REVEALED
				log_event(EventJournalScript.EVENT_IDENTITY_REVEALED, {
					"seat_id": int(seat_id),
					"identity_id": String(player.identity_id),
					"camp_id": String(player.camp_id),
					"reason": "termination_cleanup",
				})
			discard_all_cards_of(int(seat_id), &"death")
	# 3) 移除剩余结算帧（不再恢复普通游戏帧）。
	if not state.frames.is_empty():
		log_event(EventJournalScript.EVENT_PHASE_ACTION, {
			"seat_id": -1,
			"action": "termination_cleanup_frames_removed",
			"frame_count": state.frames.size(),
		})
		state.frames.clear()
	# 4) 标记完成，只记录一次 GAME_FINISHED。
	state.termination_state = TERMINATION_FINISHED
	finished = true
	if not state.game_finished_logged:
		state.game_finished_logged = true
		log_event(EventJournalScript.EVENT_GAME_FINISHED, {
			"winning_camp": String(state.victory.winning_camp) if state.victory != null else "",
			"surviving_members": Array(state.victory.surviving_members) if state.victory != null else [],
			"reason_code": int(state.victory.reason_code) if state.victory != null else 0,
			"reason_text": str(state.victory.reason_text) if state.victory != null else "",
			"trigger_seat_id": int(state.victory.trigger_seat_id) if state.victory != null else -1,
			"revealed_identities": state.victory.revealed_identities.duplicate(true) if state.victory != null else [],
			"termination_state": "FINISHED",
		})
	return true


## 帧栈内容的紧凑描述（诊断输出用；不影响规则状态）。
func _stack_ids() -> String:
	var parts := PackedStringArray()
	for frame in state.frames:
		parts.append("%d:%s" % [int(frame.frame_id), frame.kind_token()])
	return ",".join(parts)


## 单步推进（调试与规则沙盒用；B v1.0 第 11 章「调试单步」接口）。
func step_once() -> RefCounted:
	if _closed:
		return StepResultScript.make_error(&"SESSION_CLOSED", "会话已关闭，不能继续推进")
	wuyong.enforce(self)
	var frame: RefCounted = stack.top()
	if finished or state.victory != null:
		return advance_until_boundary(1)
	if frame == null:
		return advance_until_boundary(0)
	var stepping_frame_id: int = frame.frame_id
	var step_result: RefCounted = frame.step()
	if step_result != null and step_result.status == StepResultScript.STATUS_NEED_INPUT and (wuyong.intercept_response(self, state.pending_request) or longgong.intercept_response(self, state.pending_request)): return StepResultScript.make_ok()
	if frame.done:
		var popped: RefCounted = pop_frame(stepping_frame_id)
		if popped == null:
			return StepResultScript.make_error(
				&"FRAME_NOT_FOUND", "已结束的结算帧 %d 不在栈内" % stepping_frame_id
			)
		log_event(EventJournalScript.EVENT_FRAME_POPPED, {
			"frame_id": popped.frame_id,
			"frame_kind": popped.kind_token(),
			"parent_frame_id": popped.parent_frame_id,
			"result_code": String(popped.result_code),
			"depth_after": stack.resolution_depth(),
		})
	return step_result


# ============================================================
# 统一输入协议（B v1.3.2 16.3～16.4）
# ============================================================

## 答复信封字段白名单：任何请求种类都接受（协议、会话、请求归属与依据修订）。
const DECISION_ENVELOPE_KEYS := [
	"session_id", "protocol_version", "request_id", "request_seq", "seat_id",
	"kind", "revision", "based_on_revision", "dependency_token", "submission_id",
]

## 各请求种类的语义 payload 白名单（仅接受当前请求允许的字段）。
const DECISION_PAYLOAD_KEYS := {
	"CHOOSE_ACTION": [
		"action_kind", "card_id", "card_ids", "targets", "option", "pass",
		"effect_scope_id", "forced_slash_target_seat_id",
	],
	"CHOOSE_CARDS": ["card_id", "card_ids", "pass"],
	"CHOOSE_TARGETS": ["targets"],
	"CHOOSE_OPTION": ["option", "pass"],
	"CONFIRM_SKILL": ["option", "pass"],
	"JUDGMENT_CHOICE": ["option", "rank"],
}

## 只能由权威端分配的字段：客户端提交即拒绝（B 16.3：不接受客户端指定权威序号）。
const DECISION_AUTHORITY_ONLY_KEYS := ["input_seq"]


## 某请求种类允许的 payload 字段（信封字段另行放行；未知种类返回空数组）。
static func payload_whitelist_for(kind: int) -> Array:
	var token := F2Enums.choice_kind_token(kind)
	var keys: Array = DECISION_PAYLOAD_KEYS.get(token, [])
	return Array(keys)


## 协议与会话校验：拒绝跨会话、协议不匹配、非法的请求归属与未来修订。
## 返回空串表示信封合法。**无副作用**（预览与提交共用）。
func _decision_envelope_problem(request: RefCounted, raw: Dictionary, revision: int) -> String:
	if raw.has("dependency_token") and (not raw.dependency_token is String or raw.dependency_token != request.public_dependency_token()):
		return "请求依赖标识不匹配"
	# 1) 会话：显式给出时必须与本会话一致（跨会话一律拒绝）。
	var raw_session := str(raw.get("session_id", ""))
	if raw_session != "" and raw_session != String(state.session_id):
		return "答复来自其他会话：本会话 %s，收到 %s（B v1.3.2 16.4）" % [
			String(state.session_id), raw_session,
		]
	# 2) 协议版本：显式给出时必须一致；不匹配的旧协议不做静默迁移。
	var raw_protocol := str(raw.get("protocol_version", ""))
	if raw_protocol != "" and raw_protocol != String(state.protocol_version):
		return "协议版本不匹配：本会话 %s，收到 %s（B v1.3.2 16.4）" % [
			String(state.protocol_version), raw_protocol,
		]
	# 3) 请求归属：ID、序号与接收席位。
	var request_id_value := str(raw.get("request_id", ""))
	if request_id_value != String(request.request_id):
		return "请求 ID 不匹配：当前 %s，收到 %s" % [String(request.request_id), request_id_value]
	if raw.has("request_seq") and int(raw.get("request_seq", -1)) != int(request.seq):
		return "请求序号不匹配：当前 %d，收到 %d" % [int(request.seq), int(raw.get("request_seq", -1))]
	var raw_seat := int(raw.get("seat_id", request.seat_id))
	if raw_seat != int(request.seat_id):
		return "请求 %s 属于席位 %d，收到席位 %d 的答复" % [
			String(request.request_id), int(request.seat_id), raw_seat,
		]
	# 4) 依据修订：`based_on_revision` 与兼容字段 `revision` 的映射必须显式且一致；
	#    未来修订拒绝；较旧修订只有当同一请求仍有效且依赖未变时才可接受（由令牌校验决定）。
	if raw.has("based_on_revision") and raw.has("revision") \
			and int(raw.get("based_on_revision", -1)) != int(raw.get("revision", -1)):
		return "based_on_revision 与 revision 冲突：%d 与 %d（B v1.3.2 16.4：不允许静默取其一）" % [
			int(raw.get("based_on_revision", -1)), int(raw.get("revision", -1)),
		]
	var submitted_revision := revision
	if raw.has("based_on_revision"):
		submitted_revision = int(raw.get("based_on_revision", revision))
	elif raw.has("revision"):
		submitted_revision = int(raw.get("revision", revision))
	if submitted_revision > revision:
		return "答复依据的修订号来自未来：当前 %d，收到 %d" % [revision, submitted_revision]
	# 5) payload 白名单：不接受客户端指定权威序号；未知语义字段一律拒绝。
	for key in raw.keys():
		var key_text := String(key)
		if DECISION_AUTHORITY_ONLY_KEYS.has(key_text):
			return "客户端不得指定权威端分配的字段「%s」（B v1.3.2 16.3）" % key_text
		if key_text == "payload":
			continue
		if DECISION_ENVELOPE_KEYS.has(key_text):
			continue
		if not request.payload_whitelist.has(key_text):
			return "请求种类 %s 不接受字段「%s」（payload 白名单：%s）" % [
				request.kind_token(), key_text, str(request.payload_whitelist),
			]
	return ""


## 依据修订号的显式兼容映射（供日志与证据；不再各处重复解释）。
func decision_based_on_revision(raw: Dictionary, revision: int) -> int:
	if raw.has("based_on_revision"):
		return int(raw.get("based_on_revision", revision))
	if raw.has("revision"):
		return int(raw.get("revision", revision))
	return revision


# ============================================================
# 统一答复校验与消费
# ============================================================

## 校验并消费一次答复（B v1.3.2 16.4 submit_decision）。
## 固定校验次序：类型／枚举 → 协议与会话 → 请求 ID／序号／角色 → 活动栈帧与窗口 →
## 依赖令牌 → payload 白名单／候选／数量／重复项／组合规则 → 最新存活、归属与时机构 → 一次性提交。
## 非法、重复或过期的答复一律拒绝，且不改变状态、随机状态与事件日志。
func submit_decision(seat_id: int, raw: Dictionary) -> RefCounted:
	var result: RefCounted = DecisionResultScript.new()
	var revision := state_revision()
	if _closed:
		result.reject(&"SESSION_CLOSED", "会话已关闭，不能提交答复", revision)
		return result
	result.revision_before = revision
	result.revision_after = revision
	# 1) 类型：答复必须是字典（长度/枚举的进一步校验在规范化与种类校验中完成）。
	if raw == null:
		result.reject(DecisionResultScript.ERROR_MALFORMED_INPUT, "答复不是有效字典", revision)
		return result
	var pending: RefCounted = state.pending_request
	# 2) 协议与会话、请求归属、依据修订（无副作用核心，与预览共用）。
	var envelope_problem := ""
	if pending != null:
		envelope_problem = _decision_envelope_problem(pending, raw, revision)
	if envelope_problem != "":
		var envelope_code := DecisionResultScript.ERROR_MALFORMED_INPUT
		if envelope_problem.begins_with("请求 ID"):
			envelope_code = DecisionResultScript.ERROR_STALE_REQUEST_ID
		elif envelope_problem.begins_with("答复来自其他会话") or envelope_problem.begins_with("协议版本"):
			envelope_code = DecisionResultScript.ERROR_PROTOCOL_MISMATCH
		elif envelope_problem.begins_with("答复依据的修订号"):
			envelope_code = DecisionResultScript.ERROR_STALE_REVISION
		elif envelope_problem.begins_with("请求 ") and envelope_problem.contains("席位"):
			envelope_code = DecisionResultScript.ERROR_WRONG_SEAT
		result.reject(envelope_code, envelope_problem, revision)
		return result
	if pending == null:
		result.reject(DecisionResultScript.ERROR_NO_PENDING_REQUEST, "当前没有待答请求", revision)
		return result
	var request: RefCounted = pending
	if seat_id != int(request.seat_id):
		result.reject(
			DecisionResultScript.ERROR_WRONG_SEAT,
			"请求 %s 属于席位 %d，收到席位 %d 的答复" % [
				String(request.request_id), int(request.seat_id), seat_id,
			],
			revision
		)
		return result

	# 3) 活动栈帧与窗口：请求所属帧必须仍在结算栈内。
	var frame: RefCounted = stack.find(request.frame_id)
	if frame == null:
		result.reject(
			DecisionResultScript.ERROR_NO_ACTIVE_FRAME,
			"请求所属帧 %d 已不在结算栈内" % request.frame_id,
			revision
		)
		return result

	# 4) 候选、数量、重复与组合规则（与预览共用同一无副作用核心）。
	var normalized := _normalize_decision(raw)
	normalized["request_seq"] = int(request.seq)
	# F4-A 定向修复（AUD-F4A-Q01）：把本次适用的杀多目标序列按既定座次规范化，
	# 与预览共用同一函数，保证提交／结算／记录使用同一顺序（A 2.6 第 5 步 / B 15.2）。
	_apply_canonical_slash_target_order(request, normalized)
	var problem := _validate_decision(request, normalized)
	if problem != "":
		# 被拒绝的答复不得改变状态、随机状态或事件日志（B 第 6 章第 5 条）：
		# 因此这里只把原因写回结果对象，不写事件日志。
		result.reject(DecisionResultScript.ERROR_RULE_REJECTED, problem, revision)
		return result

	# 5) 依赖令牌：答复前重算一次，与请求发布时不一致即为过期答复。
	var token := request_token(frame, request)
	if token != request.token:
		result.reject(
			DecisionResultScript.ERROR_STALE_TOKEN,
			"答复过期：请求所依赖的状态已变化（%s → %s）" % [request.token, token],
			revision
		)
		return result

	# 6) 一次性提交：交由所属帧消费。
	var step_result: RefCounted = frame.handle_decision(normalized)
	if step_result.status == StepResultScript.STATUS_ERROR:
		result.reject(step_result.error_code, step_result.message, revision)
		return result
	if step_result.status == StepResultScript.STATUS_SPEC_GAP:
		result.reject(step_result.error_code, step_result.message, revision)
		return result

	# 消费成功：清空待答请求并推进输入序号与修订号（输入序号只由权威端分配）。
	state.pending_request = null
	state.input_seq = int(state.input_seq) + 1
	state.revision = revision + 1
	result.accept(request.request_id, int(request.seq), seat_id)
	result.decision = normalized
	result.input_seq = int(state.input_seq)
	result.revision_after = state_revision()
	result.based_on_revision = decision_based_on_revision(raw, revision)
	_processed_inputs.append({
		"request_id": String(request.request_id),
		"request_seq": int(request.seq),
		"seat_id": seat_id,
		"input_seq": result.input_seq,
		"submission_id": str(raw.get("submission_id", "")),
		"kind": request.kind_token(),
		"decision": normalized.duplicate(true),
		"based_on_revision": result.based_on_revision,
	})
	log_event(EventJournalScript.EVENT_DECISION_ACCEPTED, {
		"request_id": String(result.request_id),
		"request_seq": int(result.request_seq),
		"seat_id": seat_id,
		"kind": request.kind_token(),
		"decision": normalized.duplicate(true),
		"input_seq": result.input_seq,
		"based_on_revision": result.based_on_revision,
		"submission_id": str(raw.get("submission_id", "")),
	})
	return result


## 只读预览（B v1.3.2 16.3 SelectionModel.preview_decision）：
## 复用与最终提交相同的无副作用校验核心，返回合法性、可确认状态与允许补选集合。
## 不推进 RNG、区域、修订号、日志或输入游标；最终仍以提交时检查为准。
func preview_decision(request_id: String, draft: Dictionary) -> Dictionary:
	if _closed:
		return {"ok": false, "code": "SESSION_CLOSED", "problem": "会话已关闭"}
	var request: RefCounted = state.pending_request
	if request == null:
		return {"ok": false, "code": "NO_PENDING_REQUEST", "problem": "当前没有待答请求"}
	if request_id != "" and request_id != String(request.request_id):
		return {
			"ok": false, "code": "STALE_REQUEST_ID",
			"problem": "请求 ID 不匹配：当前 %s，收到 %s" % [String(request.request_id), request_id],
		}
	var revision := state_revision()
	var envelope := _decision_envelope_problem(request, _with_request_id(draft, request), revision)
	if envelope != "":
		return {"ok": false, "code": "ENVELOPE_REJECTED", "problem": envelope}
	var normalized := _normalize_decision(draft)
	normalized["request_seq"] = int(request.seq)
	# F4-A 定向修复（AUD-F4A-Q01）：预览回显与最终提交必须给出同一目标顺序（B 16.3）。
	_apply_canonical_slash_target_order(request, normalized)
	var problem := _validate_decision(request, normalized)
	if problem != "":
		return {"ok": false, "code": "RULE_REJECTED", "problem": problem, "can_confirm": false}
	var preview_frame: RefCounted = stack.find(request.frame_id)
	if preview_frame == null:
		return {
			"ok": false, "code": "NO_ACTIVE_FRAME",
			"problem": "请求所属帧 %d 已不在结算栈内" % request.frame_id, "can_confirm": false,
		}
	if request_token(preview_frame, request) != request.token:
		return {"ok": false, "code": "STALE_TOKEN", "problem": "请求所依赖的状态已变化", "can_confirm": false}
	return {
		"ok": true,
		"code": "",
		"problem": "",
		"can_confirm": true,
		"request_id": String(request.request_id),
		"kind": request.kind_token(),
		"selected_card_ids": Array(normalized.get("card_ids", [])),
		"selected_targets": Array(normalized.get("targets", [])),
		"allowed_additional_cards": _remaining_candidates(request.card_candidates, normalized.get("card_ids", [])),
		"allowed_additional_targets": _remaining_candidates(request.target_candidates, normalized.get("targets", [])),
		"revision": revision,
	}


## 预览辅助：在草稿缺少 request_id 时补上当前请求 ID（不修改调用方字典）。
func _with_request_id(draft: Dictionary, request: RefCounted) -> Dictionary:
	var copy := draft.duplicate(true)
	if not copy.has("request_id"):
		copy["request_id"] = String(request.request_id)
	return copy


## 候选池与已选集合的差集（升序；只读）。
func _remaining_candidates(candidates: Array, chosen: Array) -> Array:
	var picked := {}
	for value in chosen:
		picked[int(value)] = true
	var result: Array = []
	for value in candidates:
		if not picked.has(int(value)):
			result.append(int(value))
	result.sort()
	return result


## 把外部答复规范化为语义选择字典。
func _normalize_decision(raw: Dictionary) -> Dictionary:
	var decision := {
		"kind": str(raw.get("kind", "")),
		"action_kind": str(raw.get("action_kind", "")),
		"card_id": int(raw.get("card_id", -1)),
		"card_ids": [],
		"targets": [],
		"option": str(raw.get("option", "")),
		"pass": bool(raw.get("pass", false)),
		# JUDGMENT_CHOICE（宝物判定需要点数时，花色与点数在同一个答复中提交，A 3.6.6 / B 第 5 章）。
		"rank": int(raw.get("rank", CardEnums.RANK_NONE)),
		# 效果作用域引用（无懈可击；B 14.1：作用域引用为 effect_scope_id，角色目标列表必须为空）。
		"effect_scope_id": int(raw.get("effect_scope_id", -1)),
	}
	# 借刀的第二目标属于本次显式选择，不能在规范化时丢失。
	if raw.has("forced_slash_target_seat_id"):
		decision["forced_slash_target_seat_id"] = int(raw["forced_slash_target_seat_id"])
	var raw_cards: Variant = raw.get("card_ids", null)
	if raw_cards is Array:
		for card_id in raw_cards:
			decision["card_ids"].append(int(card_id))
		decision["card_ids"].sort()
	var raw_targets: Variant = raw.get("targets", null)
	if raw_targets is Array:
		for seat_id in raw_targets:
			decision["targets"].append(int(seat_id))
		decision["targets"].sort()
	if int(decision["card_id"]) >= 0 and decision["card_ids"].is_empty():
		decision["card_ids"].append(int(decision["card_id"]))
	return decision


## F4-A 定向修复（AUD-F4A-Q01；A v1.9 2.6 第 5 步 / B v1.3.2 15.2）：
## 本次**适用的杀多目标序列**按既定回合座次规范化——从使用者席位开始沿逆时针方向
## （`alive_ring_counter_clockwise`；A 2.2 第 5 条「由主公开始行动，之后按逆时针依次进行回合」）
## 依次排列使用者所选的目标，原始点击顺序不改变规则。
##
## 适用范围严格限定为「CHOOSE_ACTION + use_card + 该实体牌属于杀（普通／火／雷）+ 声明目标数 ≥ 2」：
## 只重排这一序列，不对所有 `targets` 做全局排序，避免破坏借刀杀人辅助目标、
## 铁索连环等位置具有语义的目标组合（T45 只把杀的声明上限由 1 扩为 3）。
##
## 只重排既有元素（保留集合、数量与重复项，重复项仍由后续合法性校验拒绝），
## 不新增、不补齐、不放宽任何目标；预览与提交共用本函数，因此预览回显、
## 提交结果、实际结算顺序与事件记录四者一致。
func _apply_canonical_slash_target_order(request: RefCounted, decision: Dictionary) -> void:
	if request == null or request.kind != F2Enums.ChoiceKind.CHOOSE_ACTION:
		return
	var action_kind := str(decision.get("action_kind", ""))
	if action_kind == "" and bool(decision.get("pass", false)):
		action_kind = "pass"
	if action_kind != "use_card":
		return
	var targets: Array = decision.get("targets", [])
	if targets.size() < 2:
		return
	var instance: RefCounted = store.card(int(decision.get("card_id", -1)))
	if instance == null:
		return
	if not action_validator().is_slash_definition(instance.definition_id):
		return
	decision["targets"] = _order_targets_counter_clockwise(int(request.seat_id), targets)


## 按逆时针座次重排目标数组：保留全部元素（含重复项，重复仍交合法性校验拒绝），
## 不在座位环内的元素按原顺序追加到末尾（防御性；合法目标必然在存活环内）。
func _order_targets_counter_clockwise(from_seat_id: int, targets: Array) -> Array:
	var ordered: Array = []
	var ring_seats := {}
	for seat_id in alive_ring_counter_clockwise(from_seat_id):
		var seat_value := int(seat_id)
		ring_seats[seat_value] = true
		for value in targets:
			if int(value) == seat_value:
				ordered.append(int(value))
	for value in targets:
		if not ring_seats.has(int(value)):
			ordered.append(int(value))
	return ordered


## 校验语义选择是否落在请求的合法范围内（不合法一律拒绝，不产生任何副作用）。
## 返回空串表示合法；否则返回可定位的原因（所有分支都必须显式返回）。
func _validate_decision(request: RefCounted, decision: Dictionary) -> String:
	var problem := ""
	# 答复种类必须与请求种类一致（B v1.2 第 5 章统一输入协议：请求种类与答复语义一一对应）。
	# 允许客户端省略 kind（由请求种类推断），但显式给出时必须匹配。
	var declared_kind := str(decision.get("kind", ""))
	if declared_kind != "" and declared_kind != request.kind_token():
		return "答复种类与请求不符：请求 %s，收到 %s（B v1.2 第 5 章）" % [
			request.kind_token(), declared_kind,
		]
	match request.kind:
		F2Enums.ChoiceKind.CHOOSE_ACTION:
			problem = _validate_choose_action(request, decision)
		F2Enums.ChoiceKind.CHOOSE_CARDS:
			problem = _validate_choose_cards(request, decision)
		F2Enums.ChoiceKind.CHOOSE_TARGETS:
			problem = _validate_choose_targets(request, decision)
		F2Enums.ChoiceKind.CHOOSE_OPTION:
			problem = _validate_choose_option(request, decision)
		F2Enums.ChoiceKind.JUDGMENT_CHOICE:
			problem = _validate_judgment_choice(request, decision)
		F2Enums.ChoiceKind.CONFIRM_SKILL:
			problem = _validate_confirm_skill(request, decision)
		_:
			problem = "未实现的请求种类：%s" % request.kind_token()
	return problem


## 判定选择（JUDGMENT_CHOICE）：宝物判定的花色（与点数）由判定对象一次性提交
## （A 3.6.6 / B 第 5 章「宝物判定若需要点数，花色与点数必须在同一个 JUDGMENT_CHOICE 答复中完整提交」）。
func _validate_judgment_choice(request: RefCounted, decision: Dictionary) -> String:
	if str(request.context.get("reason", "")) != "treasure_judgment_choice":
		return "判定选择请求的上下文不是宝物判定：%s" % str(request.context.get("reason", ""))
	var option := str(decision["option"])
	if option == "":
		return "判定选择必须提交一种花色（A 3.6.6）"
	if not request.options.has(option):
		return "花色不在合法候选内：%s" % option
	var need_rank: bool = bool(request.context.get("need_rank", false))
	if need_rank:
		var rank := int(decision.get("rank", CardEnums.RANK_NONE))
		var rank_min := int(request.context.get("rank_min", CardEnums.RANK_MIN))
		var rank_max := int(request.context.get("rank_max", CardEnums.RANK_MAX))
		if rank < rank_min or rank > rank_max:
			return "点数不在合法范围内：%d（允许 %d..%d）" % [rank, rank_min, rank_max]
	return ""


## 技能确认（CONFIRM_SKILL）：F3 只提供统一接口，不注册任何正式武将技能。
func _validate_confirm_skill(request: RefCounted, decision: Dictionary) -> String:
	var option := str(decision["option"])
	if option == "" and bool(decision["pass"]):
		option = "pass"
	if not request.options.has(option):
		return "技能确认选项不在合法候选内：%s" % option
	if option == "pass" and not request.can_pass:
		return "本次技能询问不允许放弃"
	decision["option"] = option
	return ""


func _validate_choose_action(request: RefCounted, decision: Dictionary) -> String:
	var names: Array = []
	for action in request.actions:
		names.append(str(action.get("name", "")))
	var chosen := str(decision["action_kind"])
	if chosen == "" and bool(decision["pass"]):
		chosen = "pass"
	if not names.has(chosen):
		return "动作不在合法候选内：%s" % chosen
	if chosen.begins_with("xianling_"):
		return fairy.action_problem(self, request.seat_id, decision)
	if chosen == "longzu": return longgong.action_problem(self, request.seat_id, decision)
	if chosen == "qiangyi": return landlord.action_problem(self, request.seat_id, decision)
	if chosen == "quanjian": return qinbaisheng.action_problem(self, request.seat_id, decision)
	if chosen == "mingge":
		return "" if not fengjiuge.play_actions(self, request.seat_id).is_empty() else "命歌当前不可用"
	if chosen in ["huiwu", "zhouli", "guangyin"]: return honglian.action_problem(self, request.seat_id, decision)
	if chosen in ["qihai", "huang", "jueji"]: return qihai.action_problem(self, request.seat_id, decision)
	if chosen in ["tiewan", "songyoufeng", "wuxianfeng"]: return wuyong.action_problem(self, request.seat_id, decision)
	if chosen == "pass" and not request.can_pass:
		return "本次询问不允许放弃"
	if chosen == "recast":
		# 重铸动作（A 2.11 / 3.3）：牌必须在候选内。
		var recast_card_id := int(decision["card_id"])
		if not request.card_candidates.has(recast_card_id):
			return "重铸的牌 %d 不在合法候选内" % recast_card_id
		return action_validator().validate_recast(request.seat_id, recast_card_id)
	if chosen == "use_vision_slash":
		# 视为技（丈八蛇矛；A 3.5.1）：没有实体来源牌，目标必须恰为 1 个且在候选池内。
		var vision_targets: Array = decision["targets"]
		if vision_targets.size() != 1:
			return "视为杀必须恰指定 1 个目标（A 3.5.1）：收到 %d 个" % vision_targets.size()
		if not request.target_candidates.has(int(vision_targets[0])):
			return "视为杀的目标 %d 不在合法候选内" % int(vision_targets[0])
		# 旧记录的动作也可能带有 card_ids，只有显式确认了材料的答复才直接使用它们。
		var materials: Variant = decision["card_ids"] if decision["option"] == F2Enums.VISION_SLASH_CONFIRM_CARDS else null
		return action_validator().validate_vision_slash(request.seat_id, vision_targets, materials)
	if chosen != "use_card":
		return ""
	var card_id := int(decision["card_id"])
	if not request.card_candidates.has(card_id):
		return "牌 %d 不在合法候选内" % card_id
	var targets: Array = decision["targets"]
	if targets.size() < request.min_targets or targets.size() > request.max_targets:
		return "目标数量不合法：%d（允许 %d..%d）" % [
			targets.size(), request.min_targets, request.max_targets,
		]
	# 逐牌校验：请求的 target_candidates 是本次询问内**全部候选动作**的目标并集，
	# 不能作为单张牌的目标合法性依据。此处按选中牌的合法动作候选逐项比对，
	# 保证「越界目标（距离不足 / 指定自己 / 目标数超出该牌规则）」在提交阶段即被拒绝，
	# 而不是先接受再在牌使用帧的声明步骤失败（B v1.2 第 3 章 ActionValidator）。
	for action in request.actions:
		if str(action.get("name", "")) != "use_card":
			continue
		if int(action.get("card_id", -1)) != card_id:
			continue
		return _targets_against_action(action, targets, request, decision)
	return "目标 %s 不在合法候选内" % str(targets)


## 逐牌校验：请求的 target_candidates 是本次询问内**全部候选动作**的目标并集，
## 不能作为单张牌的目标合法性依据。这里按「该牌 + 其数据化 target_rule」重新判定：
##   1. 每个提交的目标必须属于该牌的合法目标集合（距离 / 自己 / 目标状态）；
##   2. 目标数量必须在**该牌自己的** target_rule 区间内（而不是本次询问的全局 max_targets）。
## 因此「距离不足 / 指定自己 / 超出该牌目标数」都会被拒绝，而选择同一张牌的另一个合法目标
## （例如攻击范围内有两个目标时选择第二个）仍然合法——目标条件一律来自数据（B 第 3 章）。
## 借刀杀人（B 14.5）的辅助参数按被借刀者挑选：角色目标只有 1 个，因此可唯一确定动作。
func _targets_against_action(
	action: Dictionary, targets: Array, request: RefCounted, decision: Dictionary
) -> String:
	var seat_id := int(request.seat_id)
	var card_id := int(action.get("card_id", -1))
	var definition: RefCounted = definition_of_card(card_id)
	if definition == null:
		return "实体牌 %d 的定义不存在" % card_id
	# 借刀杀人：在动作候选里找回「角色目标与提交一致」的那个动作（辅助参数随动作声明）。
	if definition.effect_id == &"effect_jiedaosharen":
		for candidate in request.actions:
			if str(candidate.get("name", "")) != "use_card":
				continue
			if int(candidate.get("card_id", -1)) != card_id:
				continue
			if str(Array(candidate.get("targets", []))) != str(targets):
				continue
			if decision.has("forced_slash_target_seat_id") and int(candidate.get("forced_slash_target_seat_id", -1)) != int(decision["forced_slash_target_seat_id"]):
				continue
			return _targets_against_action_core(candidate, targets, seat_id, card_id, decision)
		return "借刀杀人的提交目标不在本次动作候选内（A 3.3 / B 14.5）"
	return _targets_against_action_core(action, targets, seat_id, card_id, decision)


## 逐牌目标校验主体（目标集合、数量、self／借刀／无懈的附加约束）。
func _targets_against_action_core(
	action: Dictionary, targets: Array, seat_id: int, card_id: int, decision: Dictionary
) -> String:
	var definition: RefCounted = definition_of_card(card_id)
	var evaluator: RefCounted = action_validator().target_rule_evaluator()
	var parsed: Dictionary = evaluator.parse(definition.target_rule)
	if not evaluator.is_supported(parsed):
		return "牌「%s」的目标规则未支持：%s" % [
			String(instance_definition_id(card_id)), str(parsed.get("reason", "")),
		]
	var legal: Array = action_validator().legal_targets(
		seat_id, card_id, F2Enums.ActionKind.USE_CARD
	)
	# F4-A（B v1.3.2 15.2）：目标必须互不重复；重复项一律拒绝（生成、预览与提交共用）。
	var seen_targets := {}
	for value in targets:
		var seat_value := int(value)
		if seen_targets.has(seat_value):
			return "目标重复：席位 %d 在本次声明中出现多次（A 2.6 / B 15.2）" % seat_value
		seen_targets[seat_value] = true
	for value in targets:
		if not legal.has(int(value)):
			return "目标 %d 不是该牌的合法目标（合法目标：%s；A 2.6 / 2.7）" % [
				int(value), str(legal),
			]
	var count_max := int(parsed.get("count_max", 0))
	if count_max < 0:
		count_max = action_validator().max_declarable_targets(parsed)
	# F4-A（A v1.9 3.5.1 / B v1.3.2 15.2 GAP-F3-008）：方天画戟在「该杀为使用者最后一张手牌」
	# 时把本次上限由 1 扩为 3。此处与动作候选生成、CardUseFrame 声明校验共用同一数据化事实
	# （实体杀仍在使用者手牌区），不再由内核自动补齐目标；目标本身仍须逐项合法。
	if count_max >= 0 and action_validator().fangtian_target_limit_applies(seat_id, card_id):
		var widened: int = action_validator().fangtian_declarable_max(parsed)
		if widened > count_max:
			count_max = widened
	if targets.size() > count_max:
		return "目标数量超过该牌允许的最大值：%d > %d（A 2.6 / 3.3 / 3.5.1）" % [
			targets.size(), count_max,
		]
	# 效果对象目标（无懈可击）不允许携带角色目标，且必须带有效的作用域引用。
	if evaluator.is_effect_object(parsed):
		if not targets.is_empty():
			return "无懈可击的角色目标列表必须为空（B 14.1）"
		var scope_value := int((decision.get("effect_scope_id", -1)))
		if scope_value < 0:
			return "无懈可击必须携带 effect_scope_id（B 14.1：作用域引用为 effect_scope_id）"
		return ""
	# kind=self：只能指定使用者本人（A 3.1 / A 3.3 无中生有 / 3.4 闪电 / 3.2 酒）。
	if StringName(str(parsed.get("kind", ""))) == &"self":
		for value in targets:
			if int(value) != seat_id:
				return "该牌 target_rule.kind=self：只能指定使用者本人（A 3.1）：收到席位 %d" % int(value)
	# 借刀杀人（A 3.3 / B 14.5）：辅助杀目标必须属于被借刀者的合法杀目标集合。
	if String(instance_definition_id(card_id)) == "jiedaosharen":
		var forced := int(action.get("forced_slash_target_seat_id", -1))
		if forced < 0:
			return "借刀杀人的动作缺少辅助杀目标参数（A 3.3 / B 14.5）"
		if targets.size() != 1:
			return "借刀杀人的角色目标必须恰为被借刀者一人（A 3.3 / B 14.5）"
		var forced_problem: String = action_validator().forced_slash_target_problem(
			int(targets[0]), forced
		)
		if forced_problem != "":
			return forced_problem
		return ""
	# 全体类目标（count -1/-1）：目标集合必须与规则推得的一致（南蛮 / 万箭 / 桃园 / 五谷）。
	if int(parsed.get("count_min", 0)) == -1 and int(parsed.get("count_max", 0)) == -1:
		var expected: Array = evaluator.resolve_targets(parsed, seat_id, targets)
		expected.sort() # 校验集合，不把逆时针结算队列误当成升序候选。
		var normalized: Array = []
		for value in targets:
			normalized.append(int(value))
		normalized.sort()
		if str(normalized) != str(expected):
			return "全体类目标集合与规则推得的集合不一致：提交 %s，规则推得 %s" % [
				str(normalized), str(expected),
			]
		return ""
	if targets.size() < int(parsed.get("count_min", 0)):
		return "目标数量不足：%d < %d（A 2.6）" % [targets.size(), int(parsed.get("count_min", 0))]
	return ""


## 实体牌的牌名定义 ID（诊断用）。
func instance_definition_id(card_id: int) -> StringName:
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return &""
	return instance.definition_id


func _validate_choose_cards(request: RefCounted, decision: Dictionary) -> String:
	var cards: Array = decision["card_ids"]
	var declared_pass: bool = bool(decision["pass"])
	# 允许放弃的询问（响应窗口、濒死救援）：空选择即「放弃 / 无法继续合法救援」
	# （A 2.9 第 3 条；A 2.6 响应窗口的优先权）。
	if declared_pass and request.can_pass:
		return ""
	if cards.size() < request.min_count:
		return "选择的牌不足：%d（至少 %d）" % [cards.size(), request.min_count]
	if request.max_count >= 0 and cards.size() > request.max_count:
		return "选择的牌过多：%d（最多 %d）" % [cards.size(), request.max_count]
	var seen := {}
	for card_id in cards:
		if seen.has(int(card_id)): return "不可重复选择同一张牌"
		seen[int(card_id)] = true
		if not request.card_candidates.has(int(card_id)):
			return "牌 %d 不在合法候选内" % int(card_id)
	return ""


func _validate_choose_targets(request: RefCounted, decision: Dictionary) -> String:
	var targets: Array = decision["targets"]
	if targets.is_empty() and request.can_pass: return ""
	var seen := {}
	for target in targets:
		if seen.has(int(target)): return "不可重复选择同一角色"
		seen[int(target)] = true
	if targets.size() < request.min_targets or targets.size() > request.max_targets:
		return "目标数量不合法：%d（允许 %d..%d）" % [
			targets.size(), request.min_targets, request.max_targets,
		]
	for target in targets:
		if not request.target_candidates.has(int(target)):
			return "目标 %d 不在合法候选内" % int(target)
	return ""


func _validate_choose_option(request: RefCounted, decision: Dictionary) -> String:
	var option := str(decision["option"])
	if option == "" and bool(decision["pass"]):
		option = "pass"
	if not request.options.has(option):
		return "选项不在合法候选内：%s" % option
	if option == "pass" and not request.can_pass:
		return "本次询问不允许放弃"
	# 数据化附加条件（B v1.2 14.1：候选生成与提交校验必须共同校验，不能只在生成阶段过滤）。
	var requirement_problem := option_requirement_problem(request.context, option)
	if requirement_problem != "":
		return requirement_problem
	decision["option"] = option
	return ""


## 选项类请求的数据化附加条件（B v1.2 14.1 / F-SPEC-001 S-02 的同一原则）：
## 请求上下文可声明 `context["option_requirements"] = {"<选项>": {"seat_id": int, "hand_min": int}}`。
## 生成阶段用 feasible_options() 过滤候选，提交阶段在本文件 `_validate_choose_option()` 用
## 同一函数复核；否则只在生成阶段过滤时会留下「伪造答复绕过代价」的口子（AUD-F3-Q02）。
## 返回空串表示该选项当前满足条件。
func option_requirement_problem(p_context: Dictionary, option: String) -> String:
	var requirements: Dictionary = p_context.get("option_requirements", {})
	if not requirements.has(option):
		return ""
	var rule: Dictionary = requirements[option]
	var seat_id := int(rule.get("seat_id", -1))
	var hand_min := int(rule.get("hand_min", 0))
	if hand_min > 0 and hand_count(seat_id) < hand_min:
		return "选项「%s」要求席位 %d 至少有 %d 张手牌，当前 %d 张" % [
			option, seat_id, hand_min, hand_count(seat_id),
		]
	return ""


## 按 option_requirement_problem() 过滤出当前可行的选项（候选生成与提交校验共用同一条件）。
func feasible_options(p_context: Dictionary, options: Array) -> Array:
	var result: Array = []
	for value in options:
		var option := str(value)
		if option_requirement_problem(p_context, option) == "":
			result.append(option)
	return result


## 取当前待答请求。
func pending_request() -> RefCounted:
	return state.pending_request


# ============================================================
# 请求候选的构造辅助
# ============================================================

## 构造「使用牌」动作候选。
## p_forced_slash_target_seat_id 供借刀杀人使用（A 3.3 / B 14.5：辅助杀目标参数）。
func make_use_card_action(
	card_id: int, targets: Array = [], p_forced_slash_target_seat_id: int = -1
) -> Dictionary:
	var action := {
		"name": "use_card",
		"kind": F2Enums.ActionKind.USE_CARD,
		"card_id": card_id,
		"definition_id": String(_definition_of(card_id)),
		"display_name": _display_name_of(card_id),
		"targets": Array(targets),
	}
	if p_forced_slash_target_seat_id >= 0:
		action["forced_slash_target_seat_id"] = p_forced_slash_target_seat_id
	return action


## 构造「放弃 / 结束出牌阶段」动作候选。
func make_pass_action(label: String = "结束出牌阶段") -> Dictionary:
	return {"name": "pass", "kind": F2Enums.ActionKind.PASS, "label": label}


## 构造「重铸」动作候选（A 2.11 / 3.3：弃置此牌并摸一张牌，不产生任何效果结算）。
func make_recast_action(card_id: int) -> Dictionary:
	return {
		"name": "recast",
		"kind": F2Enums.ActionKind.RECAST,
		"card_id": card_id,
		"definition_id": String(_definition_of(card_id)),
		"display_name": _display_name_of(card_id),
		"targets": [],
		"label": "重铸",
	}


## 构造「视为杀」动作候选（丈八蛇矛：两张手牌当一张杀使用；A 3.5.1 视为技）。
## 该动作没有实体来源牌（card_id = -1），目标为杀的一个合法目标。
func make_vision_slash_action(target_seat_id: int) -> Dictionary:
	return {
		"name": "use_vision_slash",
		"kind": F2Enums.ActionKind.VISION_SLASH,
		"card_id": -1,
		"definition_id": "sha",
		"display_name": "杀（丈八蛇矛·视为）",
		"targets": [target_seat_id],
		"label": "丈八蛇矛：两张手牌当杀",
	}


## 牌的定义 ID；牌不存在返回空。
func _definition_of(card_id: int) -> StringName:
	var instance: RefCounted = store.card(card_id)
	if instance == null:
		return &""
	return instance.definition_id


## 牌的显示名（文案外置；A v1.6 TC-12 / 7.6）。
func _display_name_of(card_id: int) -> String:
	var definition_id := _definition_of(card_id)
	if definition_id == &"":
		return ""
	return catalog.display_name(definition_id)


# ============================================================
# 伤害、治疗、濒死与死亡（规则步骤；写入只能经这里）
# ============================================================

## 造成伤害（A v1.6 2.8）：压入伤害结算帧，由其完成五步流程。
## p_attribute 取 CardEnums.DamageAttribute；p_amount 为伤害数值。
##
## 注意：伤害是「结算中触发的即时效果」，不是对当前询问的答复。
## 若此刻仍存在待答请求（例如刚询问完目标是否打出闪），说明该请求已被规则绕开
## （目标放弃响应），必须显式清除它，否则 advance 会先返回这个陈旧请求而不结算伤害。
## 清除待答请求不改变已提交的游戏状态、随机状态与事件日志；
## 非法答复仍由 submit_decision 的令牌校验拒绝（该请求已不在 state.pending_request 上）。
func start_damage(
	source_seat_id: int,
	target_seat_id: int,
	amount: int,
	attribute: int,
	cause: StringName,
	card_id: int = -1
) -> RefCounted:
	consume_pending_request()
	var frame: RefCounted = DamageFrameScript.new()
	frame.source_seat_id = source_seat_id
	frame.target_seat_ids = [target_seat_id]
	frame.local["amount"] = amount
	frame.local["attribute"] = attribute
	frame.local["cause"] = String(cause)
	frame.local["card_id"] = card_id
	frame.local["prevented"] = false
	return push_frame(frame)


## 显式清空待答请求（规则已经越过该请求时调用；不改变已提交状态）。
## 只通知「发布该请求的那一个帧」回到重新询问的步骤：
## 其它帧即使游标也停在等待答复的位置，它们的请求并没有被越过，
## 若一并重置会让已经消费过答复的父帧被重复执行（F2 实施中实际发生过的缺陷）。
func consume_pending_request() -> void:
	if state.pending_request == null:
		return
	var request: RefCounted = state.pending_request
	var owner_frame_id: int = int(request.owner_frame_id) if int(request.owner_frame_id) >= 0 \
		else int(request.frame_id)
	var frame: RefCounted = stack.find(owner_frame_id)
	if frame != null:
		frame.on_request_overtaken()
	else:
		log_event(EventJournalScript.EVENT_REQUEST_OVERTAKEN, {
			"request_id": String(request.request_id),
			"request_seq": int(request.seq),
			"seat_id": int(request.seat_id),
			"owner_frame_id": owner_frame_id,
			"reason": "resolution_continued_without_answer",
			"note": "发布请求的帧已不在栈内，只清空请求",
		})
		state.pending_request = null
		return
	log_event(EventJournalScript.EVENT_REQUEST_OVERTAKEN, {
		"request_id": String(request.request_id),
		"request_seq": int(request.seq),
		"seat_id": int(request.seat_id),
		"owner_frame_id": owner_frame_id,
		"reason": "resolution_continued_without_answer",
	})
	state.pending_request = null


## 直接提交体力扣减（只允许由伤害帧或失去体力步骤调用；回复体力请用 heal）。
func reduce_max_health(seat_id: int, amount: int, reason: StringName) -> void:
	var player: RefCounted = store.player(seat_id)
	if player == null or not player.alive or amount <= 0: return
	var before: int = player.max_health
	if player.health > 0 and player.hero_runtime.has("fortune"): player.hero_runtime.before_dying_hp = player.health
	player.max_health = maxi(fengjiuge.health_floor(self, seat_id), player.max_health - amount)
	player.health = mini(player.health, player.max_health)
	state.revision += 1
	log_event(&"PHASE_ACTION", {"seat_id": seat_id, "action": "max_health_reduced", "max_health_before": before, "max_health": player.max_health, "reason": String(reason)})
	if player.max_health == 0: start_death(seat_id, -1, reason)
	else: start_dying_if_needed(seat_id, -1)

func apply_health_loss(seat_id: int, amount: int, from_damage: bool = false, remaining_health: int = 0) -> bool:
	var player: RefCounted = store.player(seat_id)
	if player == null or not player.alive:
		return false
	var floor: int = fengjiuge.health_floor(self, seat_id)
	if amount > 0 and not from_damage and fengjiuge.penalized_at_level_three(self, seat_id):
		_commit_health_loss(player, 1, floor)
	# Effects that specify remaining HP use the HP after Mingge's pre-loss effect.
	if remaining_health > 0:
		amount = maxi(0, player.health - remaining_health)
	_commit_health_loss(player, amount, floor)
	return true


func _commit_health_loss(player: RefCounted, amount: int, floor: int) -> void:
	if amount == 0: return
	if player.health > 0 and player.hero_runtime.has("fortune"): player.hero_runtime.before_dying_hp = player.health
	player.health = maxi(floor, player.health - amount) if floor > 0 else player.health - amount


## 回复体力（A v1.6 2.8：回复体力不触发伤害类技能，且不可超过体力上限）。
## 濒死期间回复后可能使体力回到 1 以上，由濒死帧负责检查是否脱离。
func heal(seat_id: int, amount: int) -> int:
	var player: RefCounted = store.player(seat_id)
	if player == null or not player.alive:
		return 0
	if amount <= 0:
		return 0
	var before: int = player.health
	player.health = mini(player.max_health, player.health + amount)
	if player.health > before and fengjiuge.ally_turn_bonus(self, seat_id):
		player.health = mini(player.max_health, player.health + 1)
	return player.health - before


## 检查是否进入濒死并压入濒死帧（A v1.6 2.9 第 1 条：体力值不大于 0 立即暂停当前结算）。
## 返回是否压入了濒死帧。已处于濒死结算中的角色不重复压入。
func start_dying_if_needed(target_seat_id: int, source_seat_id: int) -> bool:
	var player: RefCounted = store.player(target_seat_id)
	if player == null or not player.alive:
		return false
	var floor: int = fengjiuge.health_floor(self, target_seat_id)
	if floor > 0:
		player.health = maxi(floor, player.health)
		return false
	if player.health > 0:
		return false
	if player.dying:
		return false
	player.dying = true
	player.set_flag(F2Enums.StateFlag.DYING, true)
	var frame: RefCounted = DyingFrameScript.new()
	frame.target_seat_ids = [target_seat_id]
	frame.source_seat_id = source_seat_id
	push_frame(frame)
	return true


## 压入死亡结算帧（A v1.6 2.9 死亡结算顺序六步）。
func start_death(seat_id: int, killer_seat_id: int, cause: StringName) -> RefCounted:
	if fengjiuge.health_floor(self, seat_id) > 0:
		return null
	var frame: RefCounted = DeathFrameScript.new()
	frame.target_seat_ids = [seat_id]
	frame.source_seat_id = killer_seat_id
	frame.local["killer_seat_id"] = killer_seat_id
	frame.local["cause"] = String(cause)
	return push_frame(frame)


## 击杀奖惩（A v1.6 2.9 第 3 条 / 2.13 第 16、17 问）。
## 返回奖惩行为的描述数组（供日志与测试断言）。
func apply_death_rewards(victim_seat_id: int, killer_seat_id: int) -> Array:
	var deeds: Array = []
	var victim: RefCounted = store.player(victim_seat_id)
	if victim == null or victim.is_lord or is_lord_dead():
		return deeds
	var killer: RefCounted = store.player(killer_seat_id)
	if killer == null or not killer.alive:
		# 无来源或来源已阵亡：不产生奖惩（A 2.8「伤害来源可以是无来源」；阵亡者不参与结算）。
		return deeds
	if killer_seat_id == victim_seat_id:
		return deeds
	var victim_camp: StringName = victim.camp_id
	if victim_camp == &"camp_rebel":
		# 任何角色杀死反贼，击杀者摸 3 张牌。
		var draw: RefCounted = zones.draw_cards(killer_seat_id, 3, &"rebel_reward")
		deeds.append({
			"kind": "rebel_reward",
			"killer_seat_id": killer_seat_id,
			"drawn_card_ids": Array(draw.drawn_card_ids),
			"requested": 3,
		})
		log_event(EventJournalScript.EVENT_DEATH_REWARD, {
			"victim_seat_id": victim_seat_id,
			"killer_seat_id": killer_seat_id,
			"rule": "kill_rebel_draw_3",
			"requested": 3,
			"drawn": draw.drawn_card_ids.size(),
			"drawn_card_ids": Array(draw.drawn_card_ids),
			"empty_draw_count": draw.empty_draw_count,
		})
	elif victim_camp == &"camp_lord" and killer.is_lord:
		# 主公杀死忠臣：主公弃置所有手牌、装备区与宝物区的牌（A 2.13 第 16 问）。
		# B v1.2 14.3 / P-007 变更 2：真实区域移动保留各条 ZONE_MOVE，并携带所属死亡帧、
		# 主公和阵亡者的上下文；成功完成后以**一次** DEATH_REWARD 聚合记录牌集合与总数；
		# 三区域全空也记录总数 0 的摘要，不生成空移动。
		var moved: Array = []
		var failed := false
		for zone_id in [killer.hand_zone_id, killer.equipment_zone_id, killer.treasure_zone_id]:
			var batch: Array = []
			for card_id in zones.cards_in(zone_id):
				batch.append(card_id)
			if batch.is_empty():
				continue
			var move: RefCounted = zones.move_cards(
				make_move_request(zone_id, ZoneIds.DISCARD_PILE, batch, &"lord_punish", {
					"death_frame_id": -1,
					"lord_seat_id": killer_seat_id,
					"victim_seat_id": victim_seat_id,
					"rule": "lord_kill_loyalist_discard_all",
				})
			)
			if not move.ok:
				failed = true
				break
			for card_id in move.moved_card_ids:
				moved.append(card_id)
		if failed:
			# 区域操作失败时不得记录「全部弃置成功」的摘要（B 14.3 第 3 条）。
			log_event(EventJournalScript.EVENT_ACTION_REJECTED, {
				"seat_id": killer_seat_id,
				"victim_seat_id": victim_seat_id,
				"reason": "主公惩罚弃牌的区域移动失败，未记录全部弃置成功的摘要",
				"error_code": "LORD_PUNISH_MOVE_FAILED",
			})
			return deeds
		moved.sort()
		deeds.append({
			"kind": "lord_kill_loyalist",
			"killer_seat_id": killer_seat_id,
			"discarded_card_ids": moved,
		})
		# 单条业务摘要：展示与统计以本摘要表示一次惩罚；状态重建仍依据实际 ZONE_MOVE。
		log_event(EventJournalScript.EVENT_DEATH_REWARD, {
			"victim_seat_id": victim_seat_id,
			"killer_seat_id": killer_seat_id,
			"rule": "lord_kill_loyalist_discard_all",
			"discarded": moved.size(),
			"discarded_card_ids": moved,
			"empty": moved.is_empty(),
			"note": "三区域全空时也记录总数 0 的摘要，不生成空移动（B v1.2 14.3）",
		})
	return deeds


## 弃置阵亡角色的所有牌（手牌、装备区、宝物区、判定区，以及仍在处理区的其牌）。
func discard_all_cards_of(seat_id: int, reason: StringName) -> Array:
	var player: RefCounted = store.player(seat_id)
	var moved: Array = []
	if player == null:
		return moved
	var owned_zones: Array = player.character_zone_ids()
	if reason == &"death": owned_zones.append_array([wuyong.ren_zone(seat_id), wuyong.wind_zone(seat_id), qihai.hu_zone(seat_id), honglian.island_zone(seat_id)])
	for zone_id in owned_zones:
		var batch: Array = []
		for card_id in zones.cards_in(zone_id):
			batch.append(card_id)
		if batch.is_empty():
			continue
		var move: RefCounted = zones.move_cards(
			make_move_request(zone_id, ZoneIds.DISCARD_PILE, batch, reason, {"seat_id": seat_id})
		)
		if move.ok:
			for card_id in move.moved_card_ids:
				moved.append(card_id)
	moved.sort()
	if not moved.is_empty():
		log_event(EventJournalScript.EVENT_DEATH_DISCARD, {
			"seat_id": seat_id,
			"count": moved.size(),
			"card_ids": moved,
			"reason": String(reason),
		})
	return moved


# ============================================================
# 胜负判定（只在阵亡结算完成后调用：A v1.6 2.3 判定触发时机）
# ============================================================

## 判定胜负；未结束返回 null。已结束后不再重复判定。
func evaluate_victory(trigger_seat_id: int) -> RefCounted:
	if state.victory != null:
		return state.victory
	if victory_strategy == null:
		return null
	var identity_of_seat := {}
	var camps := {}
	var lord_seat_id := -1
	for seat_id in state.seat_id_list():
		var player: RefCounted = store.player(int(seat_id))
		identity_of_seat[int(seat_id)] = player.identity_id if player != null else &""
		if player != null:
			camps[int(seat_id)] = player.camp_id
			if player.is_lord:
				lord_seat_id = int(seat_id)
	var raw: Dictionary = victory_strategy.evaluate(state.alive_seat_id_list(), identity_of_seat, camps, lord_seat_id)
	raw = wushuai.victory(self, raw)
	if not bool(raw.get("finished", false)):
		return null
	var lord_dead := is_lord_dead()
	if not lord_dead and (qihai.defer_victory(self) or honglian.defer_victory(self)):
		return null
	var result: RefCounted = VictoryResultScript.new()
	result.finished = true
	result.winning_camp = StringName(str(raw.get("winning_camp", "")))
	var members: Variant = raw.get("surviving_members", [])
	if members is Array:
		result.surviving_members.assign(members)
	var revealed: Variant = raw.get("revealed_identities", [])
	if revealed is Array:
		result.revealed_identities = (revealed as Array).duplicate(true)
	result.reason_code = int(raw.get("reason_code", 0))
	result.reason_text = str(raw.get("reason_text", ""))
	result.strategy_id = StringName(str(raw.get("strategy_id", ""))) if raw.has("strategy_id") \
		else victory_strategy.strategy_id
	result.trigger_seat_id = trigger_seat_id
	# 终局结果由统一出口产生（A 2.3）：权威胜负结果在首次判定时固定，不因收尾重新计算。
	state.victory = result
	# B v1.2 14.4：进入 CLEANUP 后禁止新的游戏输入与牌效；清理完成时只记录一次 GAME_FINISHED。
	# 待答请求、处理区与结算栈由 run_termination_cleanup() 统一收尾，此处不重复处理。
	state.termination_state = TERMINATION_CLEANUP
	finished = true
	log_event(EventJournalScript.EVENT_VICTORY_CHECK, {
		"trigger_seat_id": trigger_seat_id,
		"finished": true,
		"winning_camp": String(result.winning_camp),
		"reason_code": result.reason_code,
		"reason_text": result.reason_text,
		"termination_state": "CLEANUP",
		"note": "终局后停止后续牌效，仅作技术收尾（A v1.8 2.3 / B v1.2 14.4）",
	})
	return result


# ============================================================
# 回合推进
# ============================================================

## 开始首个回合（主公开始行动；A v1.6 5.2.3 第 5 条）。
## 返回是否成功压入回合帧。
func begin_first_turn() -> bool:
	if _closed:
		return false
	if stack.top() != null:
		return false
	var order := numbered_seat_ids()
	if order.is_empty():
		return false
	start_turn(int(order[0]))
	return true


## 压入一个回合帧。
func start_turn(seat_id: int) -> RefCounted:
	if _closed:
		return null
	var frame: RefCounted = TurnFrameScript.new()
	frame.source_seat_id = seat_id
	frame.local["seat_id"] = seat_id
	state.ensure_turn_state()
	return push_frame(frame)


## 安排下一名存活角色的回合（A v1.6 2.5：回合结束后轮到下一名存活角色；
## 2.2 第 5 条：按逆时针方向依次轮流进行回合）。
## 若已无存活角色，不再安排回合，由死亡结算的胜负判定收尾。
func schedule_next_turn(from_seat_id: int) -> int:
	if finished:
		return -1
	var next_seat_id := next_alive_seat(from_seat_id)
	if next_seat_id < 0:
		return -1
	start_turn(next_seat_id)
	return next_seat_id


## 回合交接：开始下一名存活角色的回合。
## 由回合帧在自己的结束步骤里调用；已结束的回合帧由推进循环按帧 ID 精确移除
## （不能用「清空整个栈」：新压入的回合帧会被旧帧的移除操作连带清掉）。
func begin_next_turn(from_seat_id: int) -> int:
	return schedule_next_turn(from_seat_id)


func _first_alive_seat() -> int:
	var seats: Array = state.alive_seat_id_list()
	if seats.is_empty():
		return -1
	return int(seats[0])


# ============================================================
# 观察（只读）
# ============================================================

## 输出某个观察者允许查看的信息（B v1.0 第 5 章 get_observation；F2 简化实现）。
## 只返回公开信息与该观察者自己的手牌；不返回其他角色的手牌、身份或牌堆顺序。
func get_observation(observer_seat_id: int) -> Dictionary:
	return load("res://src/rules/observation/observation_builder.gd").build(self, observer_seat_id)
