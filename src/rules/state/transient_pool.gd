## 会话内专属亮出池（TransientPool）—— F4-A 五谷丰登的共享亮出池。
##
## 依据：B v1.3.2 15.5 / 16.8（DEF-02）：
##   - 亮出池是本次牌帧专属的 `pool_id` 与实体 ID 集合，**不等于全部处理区**；
##   - `pool_id` 在会话内唯一；实体运行期元数据保存可选 `transient_pool_id`；
##   - 亮出进入 processing 与登记池成员／标签在同一已提交步骤完成；
##   - 候选生成、最终答复、清池均检查「成员属于本池、当前区域为 processing、标签等于 pool_id」；
##   - 处理区不能据区域 ID 自动推断池成员（禁止扫描 processing 补齐缺失池）。
##
## 本类是纯数据；写入由 SessionKernel 的池接口完成（规则层是唯一合法状态写入者）。
extends RefCounted

## 会话内唯一的池 ID（单调递增，从 1 开始；0 表示「无池」）。
var pool_id: int = 0
## 建立本池的结算帧 ID（所属帧）。
var owner_frame_id: int = -1
## 建立本池时的效果作用域 ID；-1 表示无作用域。
var scope_id: int = -1
## 发起本次亮出的实体牌 ID（五谷丰登本身）。
var source_card_id: int = -1
## 发起者席位。
var source_seat_id: int = -1
## 初始亮出序列（升序；用于恢复时的双向校验与「已取走的历史初始牌不得残留标签」检查）。
var initial_card_ids: Array = []
## 当前剩余成员（升序；候选与清池的唯一依据）。
var remaining_card_ids: Array = []
## 池是否已关闭（清池完成后为 true；关闭后不再接受取牌）。
var closed: bool = false


## 初始化。
func setup(
	p_pool_id: int,
	p_owner_frame_id: int,
	p_source_card_id: int,
	p_source_seat_id: int,
	p_initial_card_ids: Array
) -> void:
	pool_id = p_pool_id
	owner_frame_id = p_owner_frame_id
	scope_id = -1
	source_card_id = p_source_card_id
	source_seat_id = p_source_seat_id
	initial_card_ids = _sorted_unique(p_initial_card_ids)
	remaining_card_ids = initial_card_ids.duplicate()
	closed = false


func _sorted_unique(values: Array) -> Array:
	var seen := {}
	var result: Array = []
	for value in values:
		var card_id := int(value)
		if seen.has(card_id):
			continue
		seen[card_id] = true
		result.append(card_id)
	result.sort()
	return result


## 池是否仍可被取牌。
func is_open() -> bool:
	return not closed and not remaining_card_ids.is_empty()


## 该实体是否为本池当前成员。
func has_member(card_id: int) -> bool:
	return remaining_card_ids.has(card_id)


## 该实体是否属于本池的初始亮出序列（含已被取走的历史成员）。
func was_initial_member(card_id: int) -> bool:
	return initial_card_ids.has(card_id)


## 从剩余成员中移除；返回是否原本是成员。
func remove_member(card_id: int) -> bool:
	var index: int = remaining_card_ids.find(card_id)
	if index < 0:
		return false
	remaining_card_ids.remove_at(index)
	return true


## 序列化（确定性输出；供快照与证据）。
func to_dict() -> Dictionary:
	return {
		"pool_id": pool_id,
		"owner_frame_id": owner_frame_id,
		"scope_id": scope_id,
		"source_card_id": source_card_id,
		"source_seat_id": source_seat_id,
		"initial_card_ids": initial_card_ids.duplicate(),
		"remaining_card_ids": remaining_card_ids.duplicate(),
		"closed": closed,
	}


## 从快照字典恢复（调用方必须已在池表与实体标签校验通过后调用）。
## 注意：这里**原样保留**成员列表，不去重、不排序——重复或越界成员必须在恢复校验中
## 被显式拒绝，不能在加载时被静默「修正」（B v1.3.2 16.8）。
func from_dict(data: Dictionary) -> void:
	pool_id = int(data.get("pool_id", 0))
	owner_frame_id = int(data.get("owner_frame_id", -1))
	scope_id = int(data.get("scope_id", -1))
	source_card_id = int(data.get("source_card_id", -1))
	source_seat_id = int(data.get("source_seat_id", -1))
	initial_card_ids = Array(data.get("initial_card_ids", [])).duplicate()
	remaining_card_ids = Array(data.get("remaining_card_ids", [])).duplicate()
	closed = bool(data.get("closed", false))


## 简短文本（日志与证据）。
func to_line() -> String:
	return "pool#%d frame=%d scope=%d src_card=%d initial=%s remaining=%s closed=%s" % [
		pool_id, owner_frame_id, scope_id, source_card_id,
		str(initial_card_ids), str(remaining_card_ids), str(closed),
	]
