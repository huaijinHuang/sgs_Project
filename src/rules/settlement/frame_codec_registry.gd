## 帧持久化注册表（FrameCodecRegistry）—— F4-A 的最小帧导出／独立重建能力。
##
## 依据：B v1.3.2 16.8：
##   - 正式新增独立帧类型 `FrameKind.EFFECT_CHOICE`、常量 token 与稳定 schema，
##     替换 EffectChoiceFrame 对 PHASE 的借用；新增枚举追加，既有序号不重排；
##   - 持久化保存 `frame_type` 稳定字符串与 `frame_schema_version`；
##     Registry 逐类型重建所有帧并校验步骤与局部字段；
##   - 未知类型／schema、PHASE 与选择帧字段冲突均拒绝，不按请求 token 猜测帧类型；
##   - host 引用恢复时重新注入，闭包／RefCounted 地址不作为持久数据。
##
## 范围边界（如实登记，不冒称已完成）：完整跨场景快照、控制器状态、持久记录与回放属 F4-B；
## 本注册表覆盖 F4-A 需要的规则帧往返与类型冲突拒绝。持有**活对象处理器**
## （`local["handler"]`）的帧无法在本批重建，遇到即明确拒绝加载而不是伪造状态。
extends RefCounted

const F2Enums = preload("res://src/data/f2_enums.gd")

## 帧类型 → 帧脚本。未登记的帧类型不得写入快照，也不得从快照恢复。
const FRAME_SCRIPTS := {
	"FENGJIUGE": preload("res://src/rules/skills/fengjiuge_frame.gd"),
	"WUSHUAI": preload("res://src/rules/skills/wushuai_frame.gd"),
	"HONGLIAN": preload("res://src/rules/skills/honglian_frame.gd"),
	"LANDLORD": preload("res://src/rules/skills/landlord_frame.gd"),
	"QIHAI": preload("res://src/rules/skills/qihai_frame.gd"),
	"BOQING": preload("res://src/rules/skills/boqing_frame.gd"),
	"WUYONG": preload("res://src/rules/skills/wuyong_frame.gd"),
	"FAIRY": preload("res://src/rules/skills/fairy_frame.gd"),
	"LONGGONG": preload("res://src/rules/skills/longgong_frame.gd"),
	"JIANTIAN": preload("res://src/rules/skills/jiantian_frame.gd"),
	"QINBAISHENG": preload("res://src/rules/skills/qinbaisheng_frame.gd"),
	"TURN": preload("res://src/rules/turns/turn_frame.gd"),
	"PHASE": preload("res://src/rules/turns/phase_frame.gd"),
	"PLAY": preload("res://src/rules/turns/play_frame.gd"),
	"CARD_USE": preload("res://src/rules/settlement/card_use_frame.gd"),
	"SLASH": preload("res://src/rules/settlement/slash_frame.gd"),
	"DAMAGE": preload("res://src/rules/settlement/damage_frame.gd"),
	"DYING": preload("res://src/rules/settlement/dying_frame.gd"),
	"DEATH": preload("res://src/rules/settlement/death_frame.gd"),
	"DISCARD": preload("res://src/rules/turns/discard_frame.gd"),
	"TRICK": preload("res://src/rules/settlement/trick_frame.gd"),
	"NULLIFY": preload("res://src/rules/settlement/nullify_frame.gd"),
	"JUDGMENT": preload("res://src/rules/settlement/judgment_frame.gd"),
	"PIN_DIAN": preload("res://src/rules/settlement/pin_dian_frame.gd"),
	"EFFECT_CHOICE": preload("res://src/rules/settlement/effect_choice_frame.gd"),
	"CHAIN_CONDUCTION": preload("res://src/rules/settlement/chain_conduction_frame.gd"),
	"EFFECT": preload("res://src/rules/settlement/effect_frame.gd"),
	"MULTI_EFFECT": preload("res://src/rules/settlement/multi_effect_frame.gd"),
	"DELAYED_TRICK": preload("res://src/rules/settlement/delayed_trick_frame.gd"),
	"VISION": preload("res://src/rules/settlement/vision_frame.gd"),
	"RECAST": preload("res://src/rules/settlement/recast_frame.gd"),
}

## 帧通用字段（所有帧共享的 ABI；逐类型只额外保存 `local`）。
const COMMON_FIELDS := [
	"frame_id", "parent_frame_id", "step_cursor", "source_seat_id",
	"target_seat_ids", "target_cursor", "processing_card_ids",
	"processed_tokens", "done", "result_code",
]

## `local` 中可安全丢弃并在恢复后按帧 ID 重新链接的键（子帧对象引用）。
## 这些引用在 LIFO 结算下由栈顶子帧先完成，父帧恢复后按 ID 重新链接即可。
const RELINKABLE_LOCAL_KEYS := ["nullify_frame", "trick_frame", "convert_frame"]

## `local` 中承载活对象状态、无法在本批重建的键。出现即拒绝加载（不伪造状态）。
const LIVE_STATE_LOCAL_KEYS := ["handler"]


## 帧的持久化类型字符串（优先使用显式 frame_type()，否则退回 kind_token()）。
static func frame_type_of(frame: RefCounted) -> String:
	if frame == null:
		return ""
	if frame.has_method("frame_type"):
		return String(frame.frame_type())
	if frame.has_method("kind_token"):
		return String(frame.kind_token())
	return ""


## 帧的持久化 schema 标识；未登记类型返回空串。
static func frame_schema_of(frame_type: String) -> String:
	return F2Enums.frame_schema_of(frame_type)


## 类型／schema 组合校验。返回空串表示可加载。
static func validate_type(frame_type: String, frame_schema: String) -> String:
	if not F2Enums.is_known_frame_type(frame_type):
		return "未知帧类型：%s（B v1.3.2 16.8：未知类型拒绝加载）" % frame_type
	if not FRAME_SCRIPTS.has(frame_type):
		return "帧类型 %s 未登记重建脚本（拒绝加载，不按请求 token 猜测帧类型）" % frame_type
	var expected := frame_schema_of(frame_type)
	if expected == "":
		return "帧类型 %s 缺少 schema 登记" % frame_type
	if frame_schema != expected:
		return "帧 schema 冲突：类型 %s 期望 %s，收到 %s" % [frame_type, expected, frame_schema]
	return ""


## 按类型建立空帧；未登记返回 null。
static func new_frame(frame_type: String) -> RefCounted:
	if not FRAME_SCRIPTS.has(frame_type):
		return null
	var script: GDScript = FRAME_SCRIPTS[frame_type]
	return script.new()


## 导出单个帧为可持久化字典（不含 host 引用、不含对象地址）。
## 通用字段与 `local` 一律**深拷贝**：快照不得与活会话共享可变数组／字典，
## 否则「独立恢复」后的推进会把原会话一起改写（见下方 `_plain` 说明）。
static func serialize(frame: RefCounted) -> Dictionary:
	var frame_type := frame_type_of(frame)
	var record := {
		"frame_type": frame_type,
		"frame_schema": frame_schema_of(frame_type),
		"frame_schema_version": F2Enums.FRAME_SCHEMA_VERSION,
		"local": {},
		"relinked_local_keys": [],
		"dropped_live_local_keys": [],
	}
	for field in COMMON_FIELDS:
		var value: Variant = frame.get(field)
		record[field] = _plain(value)
	var filtered := {}
	for key in frame.local.keys():
		var key_name := String(key)
		var value: Variant = frame.local[key]
		if _contains_object(value):
			if LIVE_STATE_LOCAL_KEYS.has(key_name):
				record["dropped_live_local_keys"].append(key_name)
			elif RELINKABLE_LOCAL_KEYS.has(key_name):
				record["relinked_local_keys"].append(key_name)
			else:
				# 未登记的活对象引用：按不可重建处理，避免静默丢失状态。
				record["dropped_live_local_keys"].append(key_name)
			continue
		# 深拷贝（`_plain`）而不是直接写入引用：Array／Dictionary 是引用类型，且 `Array(arr)`
		# 在本引擎中**不**产生副本（同一底层数组）。若直接写入，快照会与活会话共享可变
		# 数组／字典，导致「在新规则对象独立恢复」后的推进反过来改写原会话（AUD-F4A-Q04
		# 原子拒绝要求的「原会话不变」随之失效）。COMMON_FIELDS 已按同一方式拷贝。
		filtered[key_name] = _plain(value)
	record["local"] = filtered
	return record


## 恢复单个帧。返回 {"ok": bool, "frame": RefCounted, "error": String}。
static func deserialize(data: Dictionary, host: RefCounted) -> Dictionary:
	var frame_type := String(data.get("frame_type", ""))
	var frame_schema := String(data.get("frame_schema", ""))
	var problem := validate_type(frame_type, frame_schema)
	if problem != "":
		return {"ok": false, "frame": null, "error": problem}
	if int(data.get("frame_schema_version", -1)) != F2Enums.FRAME_SCHEMA_VERSION:
		return {
			"ok": false, "frame": null,
			"error": "帧 %s 的 schema 版本不受支持：%s" % [
				frame_type, str(data.get("frame_schema_version", -1)),
			],
		}
	var dropped: Array = Array(data.get("dropped_live_local_keys", []))
	if not dropped.is_empty():
		return {
			"ok": false, "frame": null,
			"error": "帧 %s 含无法重建的活对象状态 %s（F4-B 的完整 FrameCodecRegistry 范围，本批拒绝加载）" % [
				frame_type, str(dropped),
			],
		}
	var frame: RefCounted = new_frame(frame_type)
	if frame == null:
		return {"ok": false, "frame": null, "error": "帧类型 %s 无法建立" % frame_type}
	frame.initialize(host)
	for field in COMMON_FIELDS:
		if data.has(field):
			frame.set(field, _plain(data[field]))
	frame.local = {}
	var local: Dictionary = data.get("local", {})
	for key in local.keys():
		frame.local[String(key)] = local[key]
	return {"ok": true, "frame": frame, "error": ""}


## 恢复后重新链接帧内保存的子帧对象引用（按帧 ID，不采用闭包或对象地址）。
## p_frame_index 为 frame_id → 帧对象 的索引（由调用方在重建全部帧后提供）。
static func relink(frame: RefCounted, p_frame_index: Dictionary) -> void:
	if frame == null:
		return
	var frame_type := frame_type_of(frame)
	match frame_type:
		"CARD_USE":
			_relink_local(frame, "convert_frame", "convert_frame_id", p_frame_index)
		"TRICK":
			_relink_local(frame, "nullify_frame", "nullify_frame_id", p_frame_index)
		"DELAYED_TRICK":
			_relink_local(frame, "trick_frame", "trick_frame_id", p_frame_index)
		"SLASH":
			for pairing in [
				["_await_choice_frame", "dual_sword_frame_id"],
				["_await_choice_frame", "baguazhen_confirm_frame_id"],
				["_await_choice_frame", "qinglong_frame_id"],
				["_await_choice_frame", "guanshi_frame_id"],
				["_baguazhen_judgment_frame", "baguazhen_judgment_frame_id"],
			]:
				var linked: RefCounted = _lookup(p_frame_index, int(frame.local.get(String(pairing[1]), -1)))
				if linked != null:
					frame.set(String(pairing[0]), linked)
		"DAMAGE":
			var chosen: RefCounted = _lookup(p_frame_index, int(frame.local.get("weapon_choice_frame_id", -1)))
			if chosen != null:
				frame.set("_weapon_choice_frame", chosen)
		"CHAIN_CONDUCTION":
			# 活动子帧引用只以帧 ID 持久化（local["current_child_frame_id"]），
			# 恢复后按帧 ID 重连到成员 `_active_child_frame`；对象地址不写入快照。
			var active_child: RefCounted = _lookup(
				p_frame_index, int(frame.local.get("current_child_frame_id", -1))
			)
			if active_child != null:
				frame.set("_active_child_frame", active_child)


static func _lookup(p_frame_index: Dictionary, frame_id: int) -> RefCounted:
	if frame_id < 0 or not p_frame_index.has(frame_id):
		return null
	return p_frame_index[frame_id]


static func _relink_local(
	frame: RefCounted, local_key: String, id_key: String, p_frame_index: Dictionary
) -> void:
	if not frame.local.has(id_key):
		return
	var linked: RefCounted = _lookup(p_frame_index, int(frame.local.get(id_key, -1)))
	if linked != null:
		frame.local[local_key] = linked


## 是否含对象引用（用于把不可持久化的值排除出快照）。
static func _contains_object(value: Variant) -> bool:
	if value == null:
		return false
	if value is Object:
		return true
	if value is Dictionary:
		for key in (value as Dictionary).keys():
			if _contains_object((value as Dictionary)[key]):
				return true
		return false
	if value is Array:
		for item in (value as Array):
			if _contains_object(item):
				return true
		return false
	return false


## 去除容器中的对象引用（标量原样返回）。
static func _plain(value: Variant) -> Variant:
	if value is Dictionary:
		var result := {}
		for key in (value as Dictionary).keys():
			var item: Variant = (value as Dictionary)[key]
			if _contains_object(item):
				continue
			result[key] = _plain(item)
		return result
	if value is Array:
		var result_array: Array = []
		for item in (value as Array):
			if _contains_object(item):
				continue
			result_array.append(_plain(item))
		return result_array
	if value is Object:
		return null
	return value
