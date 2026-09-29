## 随机服务：规则会话内所有随机的唯一入口。
##
## 依据：A v1.6 7.3 DT-01（全部随机必须来自单一随机源，且种子可指定）、
##       DT-02（禁止使用全局随机函数）、DT-03（禁止依赖字典遍历顺序、对象 ID、帧时间等不确定因素）；
##       B v1.0 第 3 章 RngService（种子、状态与调用顺序可保存、复现）、第 8 章（随机源归规则会话所有）。
##
## 约束：本文件是全工程唯一允许持有随机数发生器的位置；
##       其它模块一律通过本服务的 shuffle_* / randi_range 取随机，不得自行 new RandomNumberGenerator，
##       不得调用全局的 randi()/randf()/Array.shuffle()（由测试 test_rng_shuffle 的源码扫描把关）。
extends RefCounted

## 随机数发生器的私有实例。
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## 会话种子。
var _seed: int = 0
## 随机调用计数，用于复现与证据输出。
var _calls: int = 0


## 以种子初始化（同种子必然产生同一条随机序列）。
func initialize(p_seed: int) -> void:
	_seed = p_seed
	_calls = 0
	_rng.seed = p_seed


## 会话种子。
func get_seed() -> int:
	return _seed


## 当前随机状态（可保存、可恢复）。
func get_state() -> int:
	return _rng.state


## 直接恢复随机状态（用于快照/读档，不重置种子）。
func set_state(p_state: int) -> void:
	_rng.state = p_state


## 随机调用次数。
func get_call_count() -> int:
	return _calls


## 快照。
func snapshot() -> Dictionary:
	return {"seed": _seed, "state": _rng.state, "calls": _calls}


## 由快照恢复；字段缺失**或类型不符**时返回 false，调用方必须明确拒绝
## （B 第 8 章：版本不符或快照不完整要明确报错，不能静默套用）。
func restore(data: Dictionary) -> bool:
	if not data.has("seed") or not data.has("state") or not data.has("calls"):
		return false
	if typeof(data["seed"]) != TYPE_INT or typeof(data["state"]) != TYPE_INT \
			or typeof(data["calls"]) != TYPE_INT:
		return false
	_seed = int(data["seed"])
	_calls = int(data["calls"])
	_rng.state = int(data["state"])
	return true


## 闭区间随机整数。
##
## 命名注意：本方法**不能**叫 `randi_range`。@GlobalScope 有同名全局函数，
## 而 GDScript 在类内对不带前缀的同名调用会解析到全局函数，导致洗牌悄悄使用全局随机源
## （现象：随机调用计数为 0、同种子不可复现）。这里用不会冲突的名字，并由测试的源码扫描把关。
func next_int_in_range(from_value: int, to_value: int) -> int:
	_calls += 1
	return _rng.randi_range(from_value, to_value)


## [0, 1) 随机浮点。
func next_float() -> float:
	_calls += 1
	return _rng.randf()


## 原地 Fisher–Yates 洗牌。
## 不使用 Array.shuffle()：后者走全局随机，违反 DT-02，也无法保存/复现随机状态。
func shuffle_in_place(values: Array) -> void:
	for index in range(values.size() - 1, 0, -1):
		var swap_index := next_int_in_range(0, index)
		if swap_index == index:
			continue
		var temporary: Variant = values[index]
		values[index] = values[swap_index]
		values[swap_index] = temporary


## 返回洗牌后的新数组（不修改入参）。
func shuffled(values: Array) -> Array:
	var result: Array = []
	result.assign(values)
	shuffle_in_place(result)
	return result


## 洗牌后的整数数组副本。
func shuffled_ints(values: Array[int]) -> Array[int]:
	var working: Array = []
	working.assign(values)
	shuffle_in_place(working)
	var result: Array[int] = []
	result.assign(working)
	return result
