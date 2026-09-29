## F2 会话装配结果（开局结果）。
##
## 依据：A v1.6 2.2 / 5.2.3（开局流程：身份分配与主公明置、起始手牌 4 张、主公开始行动）、
##       B v1.0 第 5 章 create_session / create_test_session、第 9 章测试入口边界。
extends RefCounted

## 是否装配成功。
var ok: bool = false
## 失败原因。
var message: String = ""
## 模式 ID。
var mode_id: StringName = &""
## 主公席位；未指定为 -1。
var lord_seat_id: int = -1
## 席位 -> 身份 ID。
var identity_of_seat: Dictionary = {}
## 席位 -> 体力上限。
var max_health_of_seat: Dictionary = {}
## 席位 -> 起始手牌张数。
var starting_hand_size: int = 0
## 本次装配建立并绑定的规则内核（SessionKernel；会话唯一）。
var kernel: RefCounted = null


## 标记失败。
func fail(p_message: String) -> void:
	ok = false
	message = p_message


## 序列化。
func to_dict() -> Dictionary:
	return {
		"ok": ok,
		"message": message,
		"mode_id": String(mode_id),
		"lord_seat_id": lord_seat_id,
		"identity_of_seat": _sorted_string_keys(),
		"max_health_of_seat": _sorted_int_keys(max_health_of_seat),
		"starting_hand_size": starting_hand_size,
	}


func _sorted_string_keys() -> Dictionary:
	var result := {}
	var keys: Array = identity_of_seat.keys()
	keys.sort()
	for key in keys:
		result[str(key)] = String(identity_of_seat[key])
	return result


func _sorted_int_keys(source: Dictionary) -> Dictionary:
	var result := {}
	var keys: Array = source.keys()
	keys.sort()
	for key in keys:
		result[int(key)] = int(source[key])
	return result
