## 2v2 对抗胜负策略（可插拔实现）。
##
## 规则：
##   - 2v2 模式不分身份，两队对抗（队伍一 vs 队伍二）。
##   - 队伍一占 1 号位与 4 号位，队伍二占 2 号位与 3 号位。
##   - 当一个队伍的成员全部阵亡时，游戏结束，另一队伍获胜。
##   - 若两队均有存活成员，游戏继续。
##   - 若全员阵亡（两队同时阵亡），判平局。
##
## 纯只读：evaluate 不写任何状态、不写日志、不消耗随机源、不依赖帧时间或系统时钟。
extends RefCounted

## 队伍一阵营 ID。
const CAMP_TEAM_A := &"camp_team_a"
## 队伍二阵营 ID。
const CAMP_TEAM_B := &"camp_team_b"

## 未结束时的原因文案。
const REASON_TEXT_CONTINUE := "游戏继续"
## 龙队（队伍一）获胜文案。
const REASON_TEXT_TEAM_A_WIN := "龙队获胜"
## 虎队（队伍二）获胜文案。
const REASON_TEXT_TEAM_B_WIN := "虎队获胜"
## 平局文案。
const REASON_TEXT_DRAW := "全员阵亡，平局"

## 胜负策略 ID。
var strategy_id: StringName = &"team_2v2"
## 模式配置（ModeConfig；由 setup 注入）。
var mode: RefCounted = null


## 注入模式配置；未注入时 evaluate 不做判定（返回未结束）。
func setup(p_mode: RefCounted) -> void:
	mode = p_mode


## 胜负结算入口（只读检查）。
## p_alive_seats：存活席位（Array[int]；内部会重新升序，不要求调用方已排序）。
## p_identity_of_seat：int(席位) -> StringName(身份 ID)，含已阵亡者。
## 返回：{"finished": bool, "winning_camp": StringName, "surviving_members": Array[int],
##        "revealed_identities": Array, "reason_code": int, "reason_text": String}
func evaluate(p_alive_seats: Array, p_identity_of_seat: Dictionary, camps: Dictionary = {}, _lord_seat_id: int = -1) -> Dictionary:
	var revealed: Array = _revealed_identities(p_identity_of_seat, camps)
	if mode == null:
		return _not_finished(revealed)

	var alive_seats: Array = []
	for seat in p_alive_seats:
		alive_seats.append(int(seat))
	alive_seats.sort()

	var alive_camps: Dictionary = {}
	for seat in alive_seats:
		var identity_id := _identity_of(p_identity_of_seat, seat)
		if identity_id == &"":
			continue
		var camp_id := _camp_of(seat, identity_id, camps)
		if camp_id != &"":
			alive_camps[camp_id] = true

	# 全员阵亡（两队均无存活角色）
	if alive_seats.is_empty() or alive_camps.is_empty():
		return _finished_result(
			3, &"", alive_seats, p_identity_of_seat, revealed,
			REASON_TEXT_DRAW, camps
		)

	# 两队均有存活成员，游戏继续
	if alive_camps.size() > 1:
		return _not_finished(revealed)

	# 恰有一个阵营存活 -> 该阵营获胜
	var winning_camp: StringName = StringName(alive_camps.keys()[0])
	var reason_code: int = 1 if winning_camp == CAMP_TEAM_A else 2
	var winner_label := _camp_label(winning_camp, "队伍一阵营" if winning_camp == CAMP_TEAM_A else "队伍二阵营")
	var reason_text := "%s胜" % winner_label
	return _finished_result(
		reason_code, winning_camp, alive_seats, p_identity_of_seat, revealed,
		reason_text, camps
	)


## 面向玩家的胜利条件文案；恒返回非空 String。
func victory_condition_text() -> String:
	var label_a := _camp_label(CAMP_TEAM_A, "队伍一")
	var label_b := _camp_label(CAMP_TEAM_B, "队伍二")
	return "%s胜：敌方队伍（%s）全员阵亡。%s胜：敌方队伍（%s）全员阵亡。" % [
		label_a, label_b, label_b, label_a,
	]


## 未结束的结果（reason_code 约定为 0）。
func _not_finished(p_revealed: Array) -> Dictionary:
	var no_members: Array[int] = []
	return {
		"finished": false,
		"winning_camp": &"",
		"surviving_members": no_members,
		"revealed_identities": p_revealed,
		"reason_code": 0,
		"reason_text": REASON_TEXT_CONTINUE,
	}


## 已结束的结果；surviving_members 为获胜阵营的存活成员席位（升序）。
func _finished_result(
	p_reason_code: int,
	p_winning_camp: StringName,
	p_alive_seats: Array,
	p_identity_of_seat: Dictionary,
	p_revealed: Array,
	p_reason_text: String,
	camps: Dictionary = {}
) -> Dictionary:
	return {
		"finished": true,
		"winning_camp": p_winning_camp,
		"surviving_members": _surviving_members_of_camp(
			p_alive_seats, p_identity_of_seat, p_winning_camp, camps
		),
		"revealed_identities": p_revealed,
		"reason_code": p_reason_code,
		"reason_text": p_reason_text,
	}


## 获胜阵营的存活成员席位（升序 int 数组）。
func _surviving_members_of_camp(
	p_alive_seats: Array, p_identity_of_seat: Dictionary, p_camp_id: StringName, camps: Dictionary = {}
) -> Array[int]:
	var members: Array[int] = []
	if p_camp_id == &"":
		return members
	for seat in p_alive_seats:
		var identity_id := _identity_of(p_identity_of_seat, int(seat))
		if identity_id == &"":
			continue
		if _camp_of(int(seat), identity_id, camps) == p_camp_id:
			members.append(int(seat))
	members.sort()
	return members


## 全员身份揭示（含已阵亡者），按 seat_id 升序。
func _revealed_identities(p_identity_of_seat: Dictionary, camps: Dictionary = {}) -> Array:
	var seat_ids: Array = []
	for key in p_identity_of_seat.keys():
		seat_ids.append(int(key))
	seat_ids.sort()
	var revealed: Array = []
	for seat_id in seat_ids:
		var identity_id := _identity_of(p_identity_of_seat, int(seat_id))
		var camp_id: StringName = &""
		if mode != null:
			camp_id = _camp_of(int(seat_id), identity_id, camps)
		revealed.append({
			"seat_id": int(seat_id),
			"identity_id": identity_id,
			"camp_id": camp_id,
		})
	return revealed


## 取席位身份；缺失返回空 StringName。
func _camp_of(seat: int, identity: StringName, camps: Dictionary) -> StringName:
	return StringName(camps.get(seat, mode.camp_of_identity(identity)))


func _identity_of(p_identity_of_seat: Dictionary, p_seat_id: int) -> StringName:
	if not p_identity_of_seat.has(p_seat_id):
		return &""
	return StringName(p_identity_of_seat[p_seat_id])


## 阵营显示名；模式未定义该阵营时用兜底文案。
func _camp_label(p_camp_id: StringName, p_fallback: String) -> String:
	if mode == null or p_camp_id == &"":
		return p_fallback
	if not mode.camp_ids().has(p_camp_id):
		return p_fallback
	return mode.camp_label(p_camp_id)
