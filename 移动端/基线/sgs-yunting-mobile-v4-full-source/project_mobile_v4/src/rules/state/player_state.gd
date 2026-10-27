extends RefCounted
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
var seat_id : int = -1
var label : StringName = &''
var hand_zone_id : StringName = &''
var equipment_zone_id : StringName = &''
var treasure_zone_id : StringName = &''
var judgment_zone_id : StringName = &''
var hero_id : StringName = &''
var identity_id : StringName = &''
var camp_id : StringName = &''
var faction_id : StringName = &''
var gender : int = 0
var is_lord : bool = false
var identity_reveal : int = F2Enums . IdentityReveal . HIDDEN
var health : int = 0
var max_health : int = 0
var alive : bool = true
var dying : bool = false
var flags : Dictionary = { }
var hero_runtime : Dictionary = { }
func setup ( p_seat_id : int , p_label : StringName ) -> void :
	seat_id = p_seat_id
	label = p_label
	hand_zone_id = ZoneIds . hand ( p_seat_id )
	equipment_zone_id = ZoneIds . equipment ( p_seat_id )
	treasure_zone_id = ZoneIds . treasure ( p_seat_id )
	judgment_zone_id = ZoneIds . judgment ( p_seat_id )
func setup_health ( p_max_health : int ) -> void :
	max_health = p_max_health
	health = p_max_health
func character_zone_ids ( ) -> Array :
	return [
		hand_zone_id , equipment_zone_id , treasure_zone_id , judgment_zone_id ,
	]
func is_wounded ( ) -> bool :
	return alive and health < max_health
func has_flag ( flag : int ) -> bool :
	return flags . has ( F2Enums . state_flag_token ( flag ) )
func set_flag ( flag : int , value : bool = true ) -> void :
	var key := F2Enums . state_flag_token ( flag )
	if value :
		flags [ key ] = true
	else :
		flags . erase ( key )
func to_dict ( ) -> Dictionary :
	var flag_keys : Array = flags . keys ( )
	flag_keys . sort ( )
	return {
		'seat_id' : seat_id ,
		'label' : String ( label ) ,
		'hero_id' : String ( hero_id ) ,
		'identity_id' : String ( identity_id ) ,
		'camp_id' : String ( camp_id ) ,
		'faction_id' : String ( faction_id ) ,
		'gender' : gender ,
		'is_lord' : is_lord ,
		'identity_reveal' : identity_reveal ,
		'health' : health ,
		'max_health' : max_health ,
		'alive' : alive ,
		'dying' : dying ,
		'flags' : flag_keys ,
		'hero_runtime' : hero_runtime . duplicate ( true ) ,
		'hand_zone_id' : String ( hand_zone_id ) ,
		'equipment_zone_id' : String ( equipment_zone_id ) ,
		'treasure_zone_id' : String ( treasure_zone_id ) ,
		'judgment_zone_id' : String ( judgment_zone_id ) ,
	}
