## 效果注册表（EffectRegistry）—— 按 CardDefinition.effect_id 绑定独立处理器。
##
## 依据：B v1.2 第 3 章 EffectRegistry（按效果或技能定义 ID 绑定独立处理器；不靠武将名、
##       身份名写特殊分支）、第 9 章（效果处理器只执行合法动作的效果）、
##       A v1.8 3.9 第 2 条（目标合法性必须数据化，禁止在效果脚本里做合法性校验）。
##
## 加载方式：
##   1. 扫描 `res://src/rules/effects/handlers/` 下的全部脚本，实例化其中的顶层类，
##      按 handler.effect_id() 建立绑定；同一 effect_id 重复绑定直接报错（不静默覆盖）。
##   2. 对「同一处理器服务多张牌」的情形（25 张装备牌、宝物牌），用 definition.effect_id
##      作为绑定键，并把绑定值交给处理器的 bind_effect_id()。
##   3. 加载期做完整性校验：基础牌堆 43 个牌名的 effect_id 必须全部有绑定，否则报错并列出缺失项
##      （B 第 9 章：未登记时机的技能在加载校验期拒绝，不允许开局后才静默忽略）。
##
## 纪律：ActionValidator 只按「effect_id 是否已登记」判断该牌能否产生使用动作，
##       注册表内部不做任何按牌名分支的目标判定。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")

const HANDLERS_DIR := "res://src/rules/effects/handlers"
const BASIC_CARDS_PATH := "res://src/rules/effects/handlers/basic_cards.gd"
const INSTANT_TRICKS_PATH := "res://src/rules/effects/handlers/instant_tricks.gd"
const DELAYED_TRICKS_PATH := "res://src/rules/effects/handlers/delayed_tricks.gd"
const EQUIPMENT_PATH := "res://src/rules/effects/handlers/equipment.gd"
const TREASURE_PATH := "res://src/rules/effects/handlers/treasure.gd"

## 显式登记的处理器类表（脚本路径 → 顶层类名升序）。
## 不使用动态方法调用或反射式探测（A 7.3 DT-02 禁止动态方法调用）；
## 新增处理器时必须同时登记在此表，否则绑定完整性校验会报缺失。
const HANDLER_CLASS_TABLE := {
	BASIC_CARDS_PATH: ["DodgeEffect", "FireSlashEffect", "PeachEffect", "SlashEffect",
		"ThunderSlashEffect", "WineEffect"],
	INSTANT_TRICKS_PATH: ["ArrowRainEffect", "BorrowedSwordEffect", "ChainEffect",
		"DismantleEffect", "DrawTwoEffect", "DuelEffect", "FireAttackEffect",
		"HarvestEffect", "NullifyEffect", "PeachGardenEffect", "SnatchEffect",
		"SouthernInvasionEffect"],
	DELAYED_TRICKS_PATH: ["IndulgenceEffect", "LightningEffect", "SupplyShortageEffect"],
}

## effect_id -> {"script": GDScript, "class_name_text": String, "file": String}
var _bindings: Dictionary = {}
## 由 definition.effect_id 直接绑定的「多牌共用一个处理器」情形（装备牌与宝物牌）。
var _shared_bindings: Dictionary = {}
## 加载期发现的错误。
var load_errors: PackedStringArray = PackedStringArray()
## 是否已加载。
var loaded: bool = false


## 扫描并建立全部绑定。重复调用幂等。
func load_all() -> void:
	_bindings.clear()
	_shared_bindings.clear()
	load_errors = PackedStringArray()
	loaded = false
	_register_file(BASIC_CARDS_PATH)
	_register_file(INSTANT_TRICKS_PATH)
	_register_file(DELAYED_TRICKS_PATH)
	loaded = true


## 按脚本路径实例化其中已登记的顶层类并登记绑定。
func _register_file(path: String) -> void:
	var script: Resource = load(path)
	if script == null:
		load_errors.append("效果处理器脚本加载失败：%s" % path)
		return
	var script_obj: GDScript = script
	if not HANDLER_CLASS_TABLE.has(path):
		load_errors.append("效果处理器脚本未在 HANDLER_CLASS_TABLE 登记：%s" % path)
		return
	var class_names: Array = HANDLER_CLASS_TABLE[path]
	for class_name_text in class_names:
		var instance: RefCounted = _instantiate(script_obj, str(class_name_text))
		if instance == null:
			load_errors.append("无法实例化效果处理器类：%s（%s）" % [str(class_name_text), path])
			continue
		var key: StringName = instance.effect_id()
		if key == &"":
			load_errors.append("效果处理器类 %s 未声明 effect_id（%s）" % [str(class_name_text), path])
			continue
		if _bindings.has(key):
			load_errors.append("effect_id 重复绑定：%s（%s 与 %s）" % [
				String(key), String(_bindings[key]["file"]), path,
			])
			continue
		_bindings[key] = {
			"script": script_obj,
			"class_name_text": str(class_name_text),
			"file": path,
		}


## 实例化脚本中的某个顶层类（按常量表名字查找，不做动态方法调用）。
func _instantiate(script: GDScript, class_name_text: String) -> RefCounted:
	var consts: Dictionary = script.get_script_constant_map()
	if not consts.has(class_name_text):
		return null
	var inner: Variant = consts[class_name_text]
	if not (inner is GDScript):
		return null
	var inner_script: GDScript = inner
	return inner_script.new()


# ============================================================
# 绑定与完整性校验
# ============================================================

## 用内容清单里的装备牌 / 宝物牌定义建立「一处理器多牌」的绑定。
## 返回是否全部绑定成功。
func bind_catalog_definitions(catalog: RefCounted) -> bool:
	if catalog == null:
		return false
	var equipment_class: GDScript = _class_of_file(EQUIPMENT_PATH, "EquipmentEffect")
	var treasure_class: GDScript = _class_of_file(TREASURE_PATH, "TreasureEffect")
	if equipment_class == null or treasure_class == null:
		load_errors.append("装备牌或宝物牌处理器类未找到")
		return false
	var ok := true
	for definition_id_value in catalog.definition_ids():
		var definition_id := StringName(str(definition_id_value))
		var definition: RefCounted = catalog.definition(definition_id)
		if definition == null:
			continue
		var effect_id: StringName = definition.effect_id
		if effect_id == &"":
			continue
		if _bindings.has(effect_id):
			continue
		if definition.card_class == CardEnums.CardClass.EQUIPMENT:
			_shared_bindings[effect_id] = {
				"script": equipment_class,
				"bound_effect_id": effect_id,
				"file": EQUIPMENT_PATH,
			}
		elif definition.card_class == CardEnums.CardClass.TREASURE:
			_shared_bindings[effect_id] = {
				"script": treasure_class,
				"bound_effect_id": effect_id,
				"file": TREASURE_PATH,
			}
		else:
			ok = false
			load_errors.append("牌定义 %s 的 effect_id=%s 没有绑定的效果处理器" % [
				String(definition_id), String(effect_id),
			])
	return ok


## 从某脚本取顶层类。
func _class_of_file(path: String, class_name_text: String) -> GDScript:
	var script: Resource = load(path)
	if script == null:
		return null
	var consts: Dictionary = (script as GDScript).get_script_constant_map()
	if not consts.has(class_name_text):
		return null
	var value: Variant = consts[class_name_text]
	if value is GDScript:
		return value
	return null


## 校验内容清单里每个牌名的 effect_id 都有绑定（加载期硬校验）。
## 返回缺失的 effect_id 列表（升序字符串）；空表示全部已绑定。
func missing_effect_ids(catalog: RefCounted) -> Array:
	var missing: Array = []
	if catalog == null:
		return missing
	for definition_id_value in catalog.definition_ids():
		var definition: RefCounted = catalog.definition(StringName(str(definition_id_value)))
		if definition == null:
			continue
		var effect_id: StringName = definition.effect_id
		if effect_id == &"":
			continue
		if not is_registered(effect_id):
			missing.append(String(effect_id))
	missing.sort()
	return missing


## 该 effect_id 是否已绑定。
func is_registered(effect_id: StringName) -> bool:
	return _bindings.has(effect_id) or _shared_bindings.has(effect_id)


## 已绑定的 effect_id 数量。
func binding_count() -> int:
	return _bindings.size() + _shared_bindings.size()


## 已登记的 effect_id 列表（升序字符串；供证据与报告）。
func registered_effect_ids() -> Array:
	var ids: Array = []
	for key in _bindings.keys():
		ids.append(String(key))
	for key in _shared_bindings.keys():
		ids.append(String(key))
	ids.sort()
	return ids


# ============================================================
# 处理器实例化
# ============================================================

## 为某个 effect_id 建立处理器实例；未登记返回 null（调用方必须显式拒绝，不得默认放行）。
## p_context 会交给 handler.initialize。
func create_handler(effect_id: StringName, host: RefCounted, p_context: Dictionary) -> RefCounted:
	var entry: Dictionary = {}
	if _bindings.has(effect_id):
		entry = _bindings[effect_id]
	elif _shared_bindings.has(effect_id):
		entry = _shared_bindings[effect_id]
	else:
		return null
	var script: GDScript = entry["script"]
	var class_name_text := str(entry.get("class_name_text", ""))
	var handler: RefCounted = _instantiate(script, class_name_text)
	if handler == null:
		load_errors.append("效果处理器实例化失败：effect_id=%s class=%s file=%s" % [
			String(effect_id), class_name_text, str(entry.get("file", "")),
		])
		return null
	if not handler.has_method("initialize"):
		load_errors.append("效果处理器缺少 initialize：effect_id=%s class=%s file=%s" % [
			String(effect_id), class_name_text, str(entry.get("file", "")),
		])
		return null
	# 装备牌 / 宝物牌：同一处理器服务多张牌，绑定键在实例字段上登记（数据驱动，不按牌名分支）。
	if entry.has("bound_effect_id"):
		handler.bound_effect_id = entry["bound_effect_id"]
	handler.initialize(host, p_context)
	return handler


## 为某张实体牌建立处理器实例（按 definition.effect_id 查表）。
func create_handler_for_card(card_id_value: int, host: RefCounted, p_context: Dictionary) -> RefCounted:
	var instance: RefCounted = host.store.card(card_id_value)
	if instance == null:
		return null
	var definition: RefCounted = host.catalog.definition(instance.definition_id)
	if definition == null:
		return null
	var merged: Dictionary = p_context.duplicate(true)
	merged["card_id"] = card_id_value
	merged["definition_id"] = String(instance.definition_id)
	return create_handler(definition.effect_id, host, merged)
