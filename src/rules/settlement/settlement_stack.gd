## 结算栈（SettlementStack）。
##
## 依据：A v1.6 2.12（后进先出：后产生的结算先完成，未完成的结算挂起；时机不可跳级）、
##       B v1.0 第 3 章 SettlementStack（保存和执行结算帧、游标与嵌套上下文；挂起、恢复与
##       单步推进）、第 6 章（新帧压入栈顶，原帧的步骤与游标保持不变；子帧完成后弹栈回到父帧）。
##
## 唯一权威：帧栈保存在 GameState.frames 上（单一权威状态）。
## 本服务只提供压栈/弹栈/查询与文本投影，不持有第二份栈副本。
extends RefCounted

## 帧栈所在的权威状态。
var _state: RefCounted


## 绑定权威状态。
func _init(state: RefCounted) -> void:
	_state = state


## 栈深度。
func depth() -> int:
	return _state.frames.size()


## 是否为空。
func is_empty() -> bool:
	return _state.frames.is_empty()


## 栈顶帧；空栈返回 null。
func top() -> RefCounted:
	if _state.frames.is_empty():
		return null
	return _state.frames[_state.frames.size() - 1]


## 栈底帧（根帧）；空栈返回 null。
func root() -> RefCounted:
	if _state.frames.is_empty():
		return null
	return _state.frames[0]


## 按帧 ID 查找帧；不存在返回 null。
func find(frame_id: int) -> RefCounted:
	for frame in _state.frames:
		if int(frame.frame_id) == frame_id:
			return frame
	return null


## 压栈一个已经 initialize() 的帧；返回分配的帧 ID。
func push(frame: RefCounted) -> int:
	_state.next_frame_id = int(_state.next_frame_id) + 1
	frame.frame_id = int(_state.next_frame_id)
	var parent: RefCounted = top()
	frame.parent_frame_id = parent.frame_id if parent != null else -1
	_state.frames.append(frame)
	return frame.frame_id


## 弹出栈顶帧；空栈返回 null。
## 注意：调用方若要移除「刚刚执行完的帧」，必须用 SettlementStack.remove_frame(frame_id)，
## 不能用本方法：帧可能在自己的最后一步里压入了子帧，此时栈顶并不是它。
func pop() -> RefCounted:
	if _state.frames.is_empty():
		return null
	return _state.frames.pop_back()


## 按帧 ID 移除指定帧（用于「执行完自己后被移除」，栈顶可能已被本帧压入的子帧占据）。
func remove_frame(frame_id: int) -> RefCounted:
	for index in range(_state.frames.size() - 1, -1, -1):
		var frame: RefCounted = _state.frames[index]
		if int(frame.frame_id) != frame_id:
			continue
		_state.frames.remove_at(index)
		return frame
	return null


## 下一帧 ID（不分配，仅供快照与报告）。
func peek_next_frame_id() -> int:
	return int(_state.next_frame_id) + 1


## 结算深度：当前栈内帧数（B v1.0 第 4 章 RuleEvent 的结算深度字段）。
func resolution_depth() -> int:
	return _state.frames.size()


## 栈内帧的游标清单（自栈底到栈顶；可序列化，用于快照与证据输出）。
func cursor_list() -> Array:
	var result: Array = []
	for frame in _state.frames:
		result.append(frame.cursor_state())
	return result


## 栈的确定性文本投影。
func to_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for index in range(_state.frames.size()):
		var frame: RefCounted = _state.frames[index]
		lines.append("frame[%d] id=%d kind=%s parent=%d step=%d(%s) done=%s result=%s" % [
			index, frame.frame_id, frame.kind_token(), frame.parent_frame_id,
			frame.step_cursor, frame.step_name(), str(frame.done), String(frame.result_code),
		])
	return lines
