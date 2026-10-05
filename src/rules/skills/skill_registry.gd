## 技能实例与注册表（SkillInstance / SkillRegistry）—— F3 技能基础接口。
##
## 依据：B v1.2 第 4 章 SkillInstance 契约（稳定技能实例 ID、拥有者、定义 ID、时机、
##       强制标记、使用次数及可变标记；技能替换、觉醒与限次由状态接口执行，不直接写字段）、
##       第 7 章（时机分发：锁定技优先；同优先级按当前回合角色起的存活席位逆时针顺序逐个处理；
##       每个候选处理前重新检查仍适用的条件与拥有者状态；同一事件实例中记录已处理过的技能实例；
##       未登记时机的技能在加载校验期拒绝）、
##       A v1.8 4.5（技能实现接口要求：时机注册、强制触发、玩家询问、结算插入、状态查询、
##       状态修改、势力检索、阵营检索、宝物区操作、区域查询、距离与范围查询、技能替换、
##       体力上限变更）、4.6（编码红线）、
##       第 3 章 EffectRegistry（按定义 ID 绑定独立处理器；不靠武将名、身份名写特殊分支）。
##
## 边界：F3 只提供通用接口、时机分发与测试技能桩入口，不注册任何正式技能效果。
extends RefCounted

const SkillDefinitionScript = preload("res://src/rules/skills/skill_definition.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")

## 技能实例 ID 计数器（会话内稳定）。
var next_instance_id: int = 0
## 技能实例表：instance_id -> SkillInstance。
var instances: Dictionary = {}
## 技能定义表：definition_id -> SkillDefinition。
var definitions: Dictionary = {}
## 加载期错误（未登记时机、重复 ID、字段缺失等）。
var load_errors: PackedStringArray = PackedStringArray()
## 宿主（SessionKernel）。
# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
var _host_ref: WeakRef = null
var _host: RefCounted:
	get:
		return _host_ref.get_ref() if _host_ref != null else null
	set(value):
		_host_ref = weakref(value) if value != null else null


## 绑定内核（技能只能通过内核接口影响游戏；A 4.5 / 4.6 R1、R2）。
func initialize(host: RefCounted) -> void:
	_host = host


## 登记一条技能定义（返回是否成功）。
func register_definition(data: Dictionary) -> bool:
	var definition: RefCounted = SkillDefinitionScript.new()
	definition.load_from_dict(data)
	if not definition.parse_errors.is_empty():
		for message in definition.parse_errors:
			load_errors.append("技能 %s：%s" % [String(definition.definition_id), message])
		return false
	if definitions.has(definition.definition_id):
		load_errors.append("技能定义 ID 重复：%s" % String(definition.definition_id))
		return false
	definitions[definition.definition_id] = definition
	return true


## 取技能定义。
func definition(definition_id: StringName) -> RefCounted:
	if definitions.has(definition_id):
		return definitions[definition_id]
	return null


## 为某角色装备一个技能实例（觉醒技的技能替换、技能获得都经此接口，不直接写字段）。
func grant(seat_id: int, definition_id: StringName) -> RefCounted:
	var def: RefCounted = definition(definition_id)
	if def == null:
		load_errors.append("未登记的技能定义：%s" % String(definition_id))
		return null
	next_instance_id += 1
	var instance: RefCounted = SkillInstance.new()
	instance.setup(next_instance_id, seat_id, def)
	instance.kernel = _host
	instances[next_instance_id] = instance
	if _host != null:
		_host.log_event(&"PHASE_ACTION", {
			"seat_id": seat_id,
			"action": "skill_granted",
			"skill_instance_id": next_instance_id,
			"skill_id": String(definition_id),
			"skill_type": def.type_token(),
			"is_test_only": def.is_test_only,
		})
	return instance


## 移除某角色的某技能实例（技能替换用；不直接改字段）。
func revoke(instance_id: int, reason: String = "skill_replaced") -> bool:
	if not instances.has(instance_id):
		return false
	var instance: RefCounted = instances[instance_id]
	instance.active = false
	if _host != null:
		_host.log_event(&"PHASE_ACTION", {
			"seat_id": int(instance.owner_seat_id),
			"action": "skill_revoked",
			"skill_instance_id": instance_id,
			"skill_id": String(instance.definition_id),
			"reason": reason,
		})
	return true


## 某角色当前生效的技能实例（按实例 ID 升序，保证确定性）。
func instances_of(seat_id: int) -> Array:
	var result: Array = []
	var keys: Array = instances.keys()
	keys.sort()
	for key in keys:
		var instance: RefCounted = instances[int(key)]
		if int(instance.owner_seat_id) == seat_id and instance.active:
			result.append(instance)
	return result


## 某个时机上可触发的技能实例列表（供 TimingDispatcher 消费）。
## 顺序：锁定技优先；同优先级按「当前回合角色起的存活席位逆时针」顺序；
## 同一角色同一优先级下按实例 ID 升序（不在引擎里替未设计的技能拍板次序，
## 若正式技能需要同角色同时机的次序，必须由需求方在技能规格中定义，见 B 第 7 章）。
func triggered_instances(timing: String, event_context: Dictionary = {}) -> Array:
	var candidates: Array = []
	for key in instances.keys():
		var instance: RefCounted = instances[int(key)]
		if not instance.active or not instance.can_trigger(timing, event_context):
			continue
		candidates.append(instance)
	# 排序键：强制（锁定技）优先 → 席位顺序（当前回合角色起逆时针）→ 实例 ID。
	var turn_seat := -1
	if _host != null and _host.state.turn != null:
		turn_seat = int(_host.state.turn.turn_seat_id)
	var order: Array = _host.seat_ring_counter_clockwise(turn_seat) if _host != null and turn_seat >= 0 \
		else []
	var ranked: Array = []
	for instance in candidates:
		var rank := 0
		for index in range(order.size()):
			if int(order[index]) == int(instance.owner_seat_id):
				rank = index
				break
		ranked.append({
			"instance": instance,
			"mandatory": instance.mandatory(),
			"seat_rank": rank,
			"instance_id": int(instance.instance_id),
		})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["mandatory"]) != bool(b["mandatory"]):
			return bool(a["mandatory"])
		if int(a["seat_rank"]) != int(b["seat_rank"]):
			return int(a["seat_rank"]) < int(b["seat_rank"])
		return int(a["instance_id"]) < int(b["instance_id"])
	)
	var result: Array = []
	for entry in ranked:
		result.append(entry["instance"])
	return result


## 加载期完整性校验：全部未登记时机与非测试技能桩的正式内容缺失都记入 load_errors。
func validate() -> bool:
	if not load_errors.is_empty():
		return false
	return true


## 技能实例：一个角色身上一个技能的可变状态（B 第 4 章 SkillInstance）。
class SkillInstance extends RefCounted:
	## 稳定技能实例 ID。
	var instance_id: int = -1
	## 拥有者席位。
	var owner_seat_id: int = -1
	## 定义 ID。
	var definition_id: StringName = &""
	## 技能分类（快照，便于不查定义即可判定）。
	var skill_type: int = 0
	## 是否强制（锁定技）。
	var is_mandatory: bool = false
	## 是否仍生效（技能替换后置 false）。
	var active: bool = true
	## 使用次数与可变标记（按需记录；序列化时排序输出）。
	var usage: Dictionary = {}
	## 触发时机列表（快照）。
	var timings: PackedStringArray = PackedStringArray()
	## 定义引用。
	var definition: RefCounted = null
	## 内核引用（由注册表在创建后注入；技能只能经内核接口影响游戏）。
	# F4-L01：宿主由会话拥有；返回引用不得形成引用计数闭环。
	var _kernel_ref: WeakRef = null
	var kernel: RefCounted:
		get:
			return _kernel_ref.get_ref() if _kernel_ref != null else null
		set(value):
			_kernel_ref = weakref(value) if value != null else null

	func setup(p_instance_id: int, p_owner_seat_id: int, p_definition: RefCounted) -> void:
		instance_id = p_instance_id
		owner_seat_id = p_owner_seat_id
		definition = p_definition
		definition_id = p_definition.definition_id
		skill_type = int(p_definition.skill_type)
		is_mandatory = bool(p_definition.mandatory)
		timings = p_definition.timings
		active = true
		usage = {}

	func mandatory() -> bool:
		return is_mandatory

	## 该技能是否挂载到某个时机。
	func has_timing(timing: String) -> bool:
		return timings.has(timing)

	## 该技能在当前事件上下文下是否可触发（每个候选处理前重新检查仍适用的条件，
	## 见 B 第 7 章）。F3 只做通用检查：技能生效、时机匹配、君主技的主公位校验、
	## 限定技的整局次数校验。
	func can_trigger(timing: String, _event_context: Dictionary) -> bool:
		if not active:
			return false
		if not timings.has(timing):
			return false
		if definition != null and bool(definition.requires_lord):
			# 君主技：仅当该武将处于主公位时可用（A 4.4 / 2.13 第 14 问类）。
			if _owner_is_lord() == false:
				return false
		# 整局限 1 次：已用过即不可再触发。
		if definition != null and int(definition.usage_limit) == 3:
			if usage_used("game") >= 1:
				return false
		return true

	func _owner_is_lord() -> bool:
		if kernel == null:
			return false
		var player: RefCounted = kernel.store.player(owner_seat_id)
		return player != null and bool(player.is_lord)

	## 使用次数记账键。
	func _limit_key() -> String:
		if definition == null:
			return "unlimited"
		match int(definition.usage_limit):
			1:
				var turn_number := 0
				if kernel != null and kernel.state.turn != null:
					turn_number = int(kernel.state.turn.turn_number)
				return "turn=%d:seat=%d" % [turn_number, owner_seat_id]
			2:
				var phase := -1
				var turn := 0
				if kernel != null and kernel.state.turn != null:
					phase = int(kernel.state.turn.phase)
					turn = int(kernel.state.turn.turn_number)
				return "turn=%d:phase=%d:seat=%d" % [turn, phase, owner_seat_id]
			3:
				return "game:seat=%d" % owner_seat_id
			_:
				return "unlimited"

	## 某额度已用次数（供 can_trigger 与报告使用）。
	func usage_used(scope: String) -> int:
		if scope == "game":
			return int(usage.get("game", 0))
		return int(usage.get(_limit_key(), 0))

	## 记录一次发动（由使用入口在答复被接受后调用）。
	func note_used() -> void:
		if definition == null:
			return
		if int(definition.usage_limit) == 0:
			return
		var key := _limit_key()
		if key == "unlimited":
			return
		usage[key] = int(usage.get(key, 0)) + 1
		if int(definition.usage_limit) == 3:
			usage["game"] = int(usage.get("game", 0)) + 1

	## 附加计数（技能的任意可变标记；不直接写对局状态字段）。
	func set_marker(key: String, value: int) -> void:
		usage["marker:%s" % key] = value

	func marker(key: String) -> int:
		return int(usage.get("marker:%s" % key, 0))

	## 序列化（键排序，保证确定性）。
	func to_dict() -> Dictionary:
		var keys: Array = usage.keys()
		keys.sort()
		var usage_out := {}
		for key in keys:
			usage_out[str(key)] = int(usage[key])
		return {
			"instance_id": instance_id,
			"owner_seat_id": owner_seat_id,
			"definition_id": String(definition_id),
			"skill_type": skill_type,
			"mandatory": is_mandatory,
			"active": active,
			"timings": Array(timings),
			"usage": usage_out,
		}
