extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const DEFAULT_ATTACK_RANGE := 1
var _host_ref : WeakRef = null
var _host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
func _init ( host : RefCounted ) -> void :
	_host = host
func seat_distance ( from_seat_id : int , to_seat_id : int ) -> int :
	var seats : Array = _host . state . alive_seat_id_list ( )
	if not seats . has ( from_seat_id ) or not seats . has ( to_seat_id ) :
		return -1
	var size := seats . size ( )
	if size <= 1 :
		return 0
	var from_index := seats . find ( from_seat_id )
	var to_index := seats . find ( to_seat_id )
	var forward := ( to_index - from_index + size ) % size
	var backward := ( from_index - to_index + size ) % size
	return mini ( forward , backward )
func distance_between ( from_seat_id : int , to_seat_id : int ) -> int :
	var seat_distance := seat_distance ( from_seat_id , to_seat_id )
	if seat_distance < 0 :
		return -1
	var value := seat_distance
	value += count_equipment_in_slot ( to_seat_id , CardEnums . EquipSlot . MOUNT_PLUS )
	if from_seat_id != to_seat_id : value += _host . longgong . distance_bonus ( _host , to_seat_id )
	value -= count_equipment_in_slot ( from_seat_id , CardEnums . EquipSlot . MOUNT_MINUS )
	return maxi ( 1 , value )
func count_equipment_in_slot ( seat_id : int , slot : int ) -> int :
	var count := 0
	for card_id in equipment_card_ids ( seat_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		if _host . catalog . equip_slot_of ( instance . definition_id ) == slot :
			count += 1
	return count
func equipment_card_ids ( seat_id : int ) -> Array :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null :
		return [ ]
	var result : Array = _host . zones . cards_in ( player . equipment_zone_id )
	result . sort ( )
	return result
func weapon_card_id ( seat_id : int ) -> int :
	for card_id in equipment_card_ids ( seat_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		if _host . catalog . equip_slot_of ( instance . definition_id ) == CardEnums . EquipSlot . WEAPON :
			return card_id
	return -1
func weapon_definition_id ( seat_id : int ) -> StringName :
	var card_id := weapon_card_id ( seat_id )
	if card_id < 0 :
		return &''
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return &''
	return instance . definition_id
func armor_definition_id ( seat_id : int ) -> StringName :
	for card_id in equipment_card_ids ( seat_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		if _host . catalog . equip_slot_of ( instance . definition_id ) == CardEnums . EquipSlot . ARMOR :
			return instance . definition_id
	return &''
func has_equipment_slot_card ( seat_id : int , slot : int ) -> bool :
	return count_equipment_in_slot ( seat_id , slot ) > 0
func equipment_definition_ids ( seat_id : int ) -> Array :
	var result : Array = [ ]
	for card_id in equipment_card_ids ( seat_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		result . append ( instance . definition_id )
	result . sort_custom ( func ( a , b ) : return String ( a ) < String ( b ) )
	return result
func attack_range_of_seat ( seat_id : int ) -> int :
	var weapon_id := weapon_card_id ( seat_id )
	if weapon_id < 0 :
		return DEFAULT_ATTACK_RANGE
	var instance : RefCounted = _host . store . card ( weapon_id )
	if instance == null :
		return DEFAULT_ATTACK_RANGE
	var value : int = _host . catalog . attack_range_of ( instance . definition_id )
	if value <= 0 :
		return DEFAULT_ATTACK_RANGE
	return value
func camp_of_seat ( seat_id : int ) -> StringName :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null :
		return &''
	return player . camp_id
func same_camp ( seat_id_a : int , seat_id_b : int ) -> bool :
	var camp_a := camp_of_seat ( seat_id_a )
	if camp_a == &'' :
		return false
	return camp_a == camp_of_seat ( seat_id_b )
func alive_seats_by_camp ( ) -> Dictionary :
	var groups := { }
	for seat_id in _host . state . alive_seat_id_list ( ) :
		var camp := camp_of_seat ( int ( seat_id ) )
		if not groups . has ( camp ) :
			groups [ camp ] = [ ]
		groups [ camp ] . append ( int ( seat_id ) )
	var result := { }
	var keys : Array = groups . keys ( )
	keys . sort ( )
	for key in keys :
		var seats : Array = groups [ key ]
		seats . sort ( )
		result [ key ] = seats
	return result
func alive_camp_count ( ) -> int :
	return alive_seats_by_camp ( ) . size ( )
