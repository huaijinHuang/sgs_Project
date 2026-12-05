## 经典身份局胜负策略（可插拔实现；B v1.0 第 3 章 VictoryService）。
##
## 依据：A v1.6 2.3（胜负判定表 4 行；触发时机为「每名角色完成阵亡结算后」；不判定开局）、
##       2.2a（阵营是身份的归并集合，引擎只认阵营）、
##       5.3.4（胜负策略必须可插拔；必须在阵亡结算完成后这一固定时点判定；必须输出
##       面向玩家的胜利条件文案）、5.5-M3（胜负逻辑只在可插拔策略中，不写在通用代码里）、
##       附录 T7（主公与最后一名反贼同时阵亡 → 按 2.3 判定表第 4 行判反贼阵营胜）；
##       B v1.0 第 3 章 VictoryService（唯一职责：在 A 指定的死亡结算完成点调用可插拔策略）、
##       第 9 章（一个新模式允许新增可插拔胜负策略，不允许在通用逻辑中硬编码模式名或身份名）。
##
## 判定表（A v1.6 2.3）与 reason_code 的对应：
##   1 = 主公存活，存活阵营集合仅主公阵营            -> 主公阵营胜
##   2 = 主公存活，存活阵营集合两个及以上            -> 游戏继续（reason_code = 0）
##   3 = 主公阵亡，存活阵营集合恰为内奸阵营          -> 内奸阵营胜
##   4 = 主公阵亡的其余一切情况（含仅主公阵营、仅反贼阵营、全员阵亡、两个及以上阵营）
##                                                   -> 反贼阵营胜
##
## 纯只读：evaluate 不写任何状态、不写日志、不消耗随机源、不依赖帧时间或系统时钟。
## 身份名与人数不硬编码：阵营归属一律经 mode.camp_of_identity，主公位一律经
## mode.is_lord_identity（A v1.6 5.5-M1 / M2）。
extends RefCounted

## 反贼阵营 ID（仅本「经典身份局」策略拥有的模式专属知识；A v1.6 2.2a）。
const CAMP_REBEL := &"camp_rebel"
## 内奸阵营 ID（同上）。
const CAMP_SPY := &"camp_spy"

## 未结束时的原因文案（约定固定值）。
const REASON_TEXT_CONTINUE := "游戏继续"
## 判定表第 1 行结果文案。
const REASON_TEXT_LORD_WIN := "主公阵营胜"
## 判定表第 3 行结果文案。
const REASON_TEXT_SPY_WIN := "内奸阵营胜"
## 判定表第 4 行结果文案。
const REASON_TEXT_REBEL_WIN := "反贼阵营胜"

## 胜负策略 ID（A v1.6 5.4「胜负策略」字段的取值）。
var strategy_id: StringName = &"classic_identity"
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
func evaluate(p_alive_seats: Array, p_identity_of_seat: Dictionary, camps: Dictionary = {}, lord_seat_id: int = -1) -> Dictionary:
	var revealed: Array = _revealed_identities(p_identity_of_seat, camps)
	# 模式未注入时无从判断主公位与阵营，保守返回「未结束」，不做任何猜测。
	if mode == null:
		return _not_finished(revealed)

	var alive_seats: Array = []
	for seat in p_alive_seats:
		alive_seats.append(int(seat))
	alive_seats.sort()

	var lord_camp: StringName = mode.camp_of_identity(mode.lord_identity_id)
	var alive_camps: Dictionary = {}
	var lord_alive := lord_seat_id > 0 and alive_seats.has(lord_seat_id)
	for seat in alive_seats:
		var identity_id := _identity_of(p_identity_of_seat, seat)
		if identity_id == &"":
			continue
		if lord_seat_id < 0 and mode.is_lord_identity(identity_id):
			lord_alive = true
		var camp_id := _camp_of(seat, identity_id, camps)
		if camp_id != &"":
			alive_camps[camp_id] = true

	if lord_alive:
		if alive_camps.size() == 1 and alive_camps.has(CAMP_REBEL):
			return _finished_result(4, CAMP_REBEL, alive_seats, p_identity_of_seat, revealed,
				"反贼阵营成为唯一存活阵营", camps)
		if alive_camps.size() <= 1:
			# 判定表第 1 行：主公阵营胜。
			return _finished_result(
				1, lord_camp, alive_seats, p_identity_of_seat, revealed,
				REASON_TEXT_LORD_WIN, camps
			)
		# 判定表第 2 行：两个及以上阵营 -> 游戏继续。
		return _not_finished(revealed)

	# 主公阵亡。判定表第 3 行：唯一例外是存活阵营集合恰为内奸阵营。
	if alive_camps.size() == 1 and alive_camps.has(CAMP_SPY):
		return _finished_result(
			3, CAMP_SPY, alive_seats, p_identity_of_seat, revealed,
			REASON_TEXT_SPY_WIN, camps
		)
	# 判定表第 4 行：其余一切情况（含仅主公阵营、仅反贼阵营、全员阵亡、两个及以上阵营），
	# 也覆盖 T7「主公与最后一名反贼同时阵亡」——主公阵亡即反贼胜，除非内奸是唯一存活者。
	return _finished_result(
		4, CAMP_REBEL, alive_seats, p_identity_of_seat, revealed,
		REASON_TEXT_REBEL_WIN, camps
	)


## 面向玩家的胜利条件文案（A v1.6 5.3.4）；恒返回非空 String。
func victory_condition_text() -> String:
	var lord_camp: StringName = &""
	if mode != null:
		lord_camp = mode.camp_of_identity(mode.lord_identity_id)
	var lord_label := _camp_label(lord_camp, "主公阵营")
	var rebel_label := _camp_label(CAMP_REBEL, "反贼阵营")
	var spy_label := _camp_label(CAMP_SPY, "内奸阵营")
	return "%s胜：主公存活且场上存活角色同属%s。%s胜：主公阵亡（%s为唯一存活阵营时除外）。%s胜：主公阵亡且%s为唯一存活阵营。" % [
		lord_label, lord_label, rebel_label, spy_label, spy_label, spy_label,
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


## 全员身份揭示（含已阵亡者），按 seat_id 升序（A v1.6 2.3 胜利结算输出）。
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


## 阵营显示名；模式未定义该阵营时用兜底文案（保证 victory_condition_text 可读）。
func _camp_label(p_camp_id: StringName, p_fallback: String) -> String:
	if mode == null or p_camp_id == &"":
		return p_fallback
	if not mode.camp_ids().has(p_camp_id):
		return p_fallback
	return mode.camp_label(p_camp_id)
