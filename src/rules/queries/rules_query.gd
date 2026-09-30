## 规则查询服务（RuleQueryService）—— 只读派生查询。
##
## 依据：A v1.6 2.7（距离公式：距离(A 到 B) = 座位距离(A, B) + B 的加一马数量 − A 的减一马数量；
##       座位距离 = 两个方向座位数的最小值；距离下限恒为 1；攻击范围 = 当前武器攻击范围，
##       未装备武器时为 1）、2.9（阵亡角色不再参与任何结算，不能成为目标；座位仍在，
##       但距离按存活角色重新计算间隔）、2.2a（阵营由身份映射而来，技能不得硬编码身份比较）、
##       2.4（宝物区与装备区类型隔离）、B v1.0 第 3 章 RuleQueryService（提供只读结果）。
##
## 本服务不写入任何状态、不消耗随机、不产生日志。
extends RefCounted

const CardEnums = preload("res://src/data/card_enums.gd")
const ZoneIds = preload("res://src/rules/zones/zone_ids.gd")

## 未装备武器时的攻击范围（A v1.6 2.7：攻击范围(A) = A 装备武器的攻击范围，未装备时为 1）。
const DEFAULT_ATTACK_RANGE := 1

var _host: RefCounted


func _init(host: RefCounted) -> void:
	_host = host


## 座位距离：两个方向座位数的最小值（A v1.6 2.7）。
## 座位以座位号升序构成环；两个相邻方向均为 1。
##
## 座位环只由存活角色构成（A v1.6 2.9：阵亡角色不再参与任何结算，座位仍在，
## 但距离按存活角色重新计算间隔）——中间角色阵亡后，其两侧的存活角色直接相邻。
## 任一座位不存在或已阵亡时返回 -1：该席位不参与距离计算，调用方不得把它当作合法目标。
func seat_distance(from_seat_id: int, to_seat_id: int) -> int:
	var seats: Array = _host.state.alive_seat_id_list()
	if not seats.has(from_seat_id) or not seats.has(to_seat_id):
		return -1
	var size := seats.size()
	if size <= 1:
		return 0
	var from_index := seats.find(from_seat_id)
	var to_index := seats.find(to_seat_id)
	var forward := (to_index - from_index + size) % size
	var backward := (from_index - to_index + size) % size
	return mini(forward, backward)


## A 到 B 的距离（A v1.6 2.7）：座位距离 + B 的加一马数量 − A 的减一马数量；下限为 1。
## 任一座位不存在或已阵亡时返回 -1（A 2.9：阵亡角色不参与任何结算），调用方必须先判负值。
func distance_between(from_seat_id: int, to_seat_id: int) -> int:
	var seat_distance := seat_distance(from_seat_id, to_seat_id)
	if seat_distance < 0:
		return -1
	var value := seat_distance
	value += count_equipment_in_slot(to_seat_id, CardEnums.EquipSlot.MOUNT_PLUS)
	value -= count_equipment_in_slot(from_seat_id, CardEnums.EquipSlot.MOUNT_MINUS)
	return maxi(1, value)


## 某席位装备区中某个装备位的牌数量（同类型每角色限 1，正常为 0 或 1）。
func count_equipment_in_slot(seat_id: int, slot: int) -> int:
	var count := 0
	for card_id in equipment_card_ids(seat_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance == null:
			continue
		if _host.catalog.equip_slot_of(instance.definition_id) == slot:
			count += 1
	return count


## 某席位装备区的牌 ID（升序）。
func equipment_card_ids(seat_id: int) -> Array:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return []
	var result: Array = _host.zones.cards_in(player.equipment_zone_id)
	result.sort()
	return result


## 某席位当前武器的实体牌 ID；未装备武器返回 -1。
func weapon_card_id(seat_id: int) -> int:
	for card_id in equipment_card_ids(seat_id):
		var instance: RefCounted = _host.store.card(card_id)
		if instance == null:
			continue
		if _host.catalog.equip_slot_of(instance.definition_id) == CardEnums.EquipSlot.WEAPON:
			return card_id
	return -1


## 攻击范围（A v1.6 2.7）。未装备武器时为 1。
func attack_range_of_seat(seat_id: int) -> int:
	var weapon_id := weapon_card_id(seat_id)
	if weapon_id < 0:
		return DEFAULT_ATTACK_RANGE
	var instance: RefCounted = _host.store.card(weapon_id)
	if instance == null:
		return DEFAULT_ATTACK_RANGE
	var value: int = _host.catalog.attack_range_of(instance.definition_id)
	if value <= 0:
		return DEFAULT_ATTACK_RANGE
	return value


## 阵营查询（A v1.6 2.2a：所有涉及阵营的判断必须走统一接口，禁止硬编码身份比较）。
func camp_of_seat(seat_id: int) -> StringName:
	var player: RefCounted = _host.store.player(seat_id)
	if player == null:
		return &""
	return player.camp_id


## 两个席位是否同阵营。
func same_camp(seat_id_a: int, seat_id_b: int) -> bool:
	var camp_a := camp_of_seat(seat_id_a)
	if camp_a == &"":
		return false
	return camp_a == camp_of_seat(seat_id_b)


## 存活席位按阵营分组（返回 {阵营 ID: [席位…升序]}，键升序）。
func alive_seats_by_camp() -> Dictionary:
	var groups := {}
	for seat_id in _host.state.alive_seat_id_list():
		var camp := camp_of_seat(int(seat_id))
		if not groups.has(camp):
			groups[camp] = []
		groups[camp].append(int(seat_id))
	var result := {}
	var keys: Array = groups.keys()
	keys.sort()
	for key in keys:
		var seats: Array = groups[key]
		seats.sort()
		result[key] = seats
	return result


## 存活阵营集合大小（A v1.6 2.3 的 E2：场上存活角色所属阵营的集合大小）。
func alive_camp_count() -> int:
	return alive_seats_by_camp().size()
