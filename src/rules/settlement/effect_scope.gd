## 效果作用域（EffectScope）—— F3 锦囊逐目标结算与无懈嵌套的作用域对象。
##
## 依据：B v1.2 14.1（每个作用域以单调递增的 scope_id 标识，保存 owner_frame_id、
##       parent_scope_id（无父为 -1）、source_card_id、source_seat_id、affected_seat_id、
##       anchor_seat_id、询问游标、状态与是否被抵消；原牌每个目标各有作用域，
##       嵌套无懈生成独立子作用域；子结果只返回对应父作用域）；
##       A v1.8 2.6（逐目标无懈窗口）、3.3（无懈可击）、P-007 v1.1 变更 4。
##
## 设计要点：
## - 作用域是**纯数据**；写入由 SessionKernel 的作用域接口完成（B 第 2 章规则层唯一写入者）。
## - `affected_seat_id` 保留原锦囊当前目标；`source_seat_id` 随该层被响应的锦囊／无懈来源确定。
## - 不使用全局布尔值同时影响多个目标：一层无懈只改写其父作用域的 `nullified`。
## - 锚点已阵亡时仍保留原座位作为方向锚点（B 14.1 / P-007 变更 4 第 5 条）。
extends RefCounted

## 作用域种类。
enum Kind {
	TRICK_TARGET,  ## 原锦囊的某个目标
	NULLIFY,       ## 一层无懈可击
}

## 作用域状态。
enum State {
	OPEN,              ## 窗口开放中（可被无懈响应）
	NULLIFIED,         ## 已被有效抵消
	RESOLVED,          ## 已结算完成
	RESOLVED_NO_EFFECT,## 本层无懈已被使用（询问游标走完），本窗口关闭且未抵消任何效果
	CANCELLED,         ## 因终局等技术原因作废
}

## 单调递增作用域 ID。
var scope_id: int = -1
## 所属结算帧 ID。
var owner_frame_id: int = -1
## 父作用域 ID；无父为 -1。
var parent_scope_id: int = -1
## 作用域种类（Kind）。
var kind: int = Kind.TRICK_TARGET
## 本层来源牌实体 ID（原锦囊实体，或本层无懈实体）。
var source_card_id: int = -1
## 本层来源席位 ID（无懈使用者，或原锦囊使用者）。
var source_seat_id: int = -1
## 原锦囊当前受影响目标席位（无懈层沿用其父的当前目标）。
var affected_seat_id: int = -1
## 本层无懈询问锚点席位（起点；使用者已阵亡仍保留其原座位）。
var anchor_seat_id: int = -1
## 本层无懈询问顺序（从锚点起的逆时针座位环快照，含锚点本人；阵亡者由窗口跳过）。
var ask_order: Array = []
## 本层无懈询问游标（ask_order 中的下标：下一个待询问者的位置）。
var cursor: int = 0
## 本层是否被有效抵消。
var nullified: bool = false
## 本层状态（State）。
var state: int = State.OPEN
## 附加信息（供日志与排查；不参与判定）。
var info: Dictionary = {}


## 初始化。
func setup(
	p_scope_id: int,
	p_owner_frame_id: int,
	p_parent_scope_id: int,
	p_kind: int,
	p_source_card_id: int,
	p_source_seat_id: int,
	p_affected_seat_id: int,
	p_anchor_seat_id: int,
	p_ask_order: Array
) -> void:
	scope_id = p_scope_id
	owner_frame_id = p_owner_frame_id
	parent_scope_id = p_parent_scope_id
	kind = p_kind
	source_card_id = p_source_card_id
	source_seat_id = p_source_seat_id
	affected_seat_id = p_affected_seat_id
	anchor_seat_id = p_anchor_seat_id
	ask_order = Array(p_ask_order)
	cursor = 0
	nullified = false
	state = State.OPEN


## 种类 Token。
func kind_token() -> String:
	return "NULLIFY" if kind == Kind.NULLIFY else "TRICK_TARGET"


## 状态 Token。
func state_token() -> String:
	match state:
		State.OPEN:
			return "OPEN"
		State.NULLIFIED:
			return "NULLIFIED"
		State.RESOLVED:
			return "RESOLVED"
		State.RESOLVED_NO_EFFECT:
			return "RESOLVED_NO_EFFECT"
		State.CANCELLED:
			return "CANCELLED"
		_:
			return "UNKNOWN"


## 询问窗口是否仍需继续（未结束且未抵消）。
func window_open() -> bool:
	return state == State.OPEN and not nullified


## 当前待询问者在 ask_order 中的席位；游标越界返回 -1。
func pending_ask_seat_id() -> int:
	if cursor < 0 or cursor >= ask_order.size():
		return -1
	return int(ask_order[cursor])


## 序列化（确定性输出；供快照、指纹与证据）。
func to_dict() -> Dictionary:
	return {
		"scope_id": scope_id,
		"owner_frame_id": owner_frame_id,
		"parent_scope_id": parent_scope_id,
		"kind": kind_token(),
		"source_card_id": source_card_id,
		"source_seat_id": source_seat_id,
		"affected_seat_id": affected_seat_id,
		"anchor_seat_id": anchor_seat_id,
		"ask_order": Array(ask_order),
		"cursor": cursor,
		"nullified": nullified,
		"state": state_token(),
		"info": info.duplicate(true),
	}


## 简短文本。
func to_line() -> String:
	return "scope#%d kind=%s frame=%d parent=%d src_card=%d src_seat=%d affected=%d anchor=%d cursor=%d/%d nullified=%s state=%s" % [
		scope_id, kind_token(), owner_frame_id, parent_scope_id, source_card_id,
		source_seat_id, affected_seat_id, anchor_seat_id, cursor, ask_order.size(),
		str(nullified), state_token(),
	]
