extends RefCounted
var source_zone_id : StringName = &''
var target_zone_id : StringName = &''
var card_ids : Array [ int ] = [ ]
var reason : StringName = &'unspecified'
var allow_equipment_replacement : bool = false
var actor_seat_id : int = -1
var context : Dictionary = { }
var masked_public_projection : bool = false
var transient_pool_id : int = 0
var transient_pool_mode : StringName = &''
var pool_initial_card_ids : Array = [ ]
var pool_owner_frame_id : int = -1
var pool_source_card_id : int = -1
var pool_source_seat_id : int = -1
var pool_scope_id : int = -1
func setup (
	p_source_zone_id : StringName ,
	p_target_zone_id : StringName ,
	p_card_ids : Array ,
	p_reason : StringName = &'unspecified' ,
	p_allow_equipment_replacement : bool = false
) -> void :
	source_zone_id = p_source_zone_id
	target_zone_id = p_target_zone_id
	card_ids = [ ]
	for value in p_card_ids :
		card_ids . append ( int ( value ) )
	reason = p_reason
	allow_equipment_replacement = p_allow_equipment_replacement
func to_dict ( ) -> Dictionary :
	return {
		'source_zone_id' : String ( source_zone_id ) ,
		'target_zone_id' : String ( target_zone_id ) ,
		'card_ids' : Array ( card_ids ) ,
		'reason' : String ( reason ) ,
		'allow_equipment_replacement' : allow_equipment_replacement ,
		'actor_seat_id' : actor_seat_id ,
		'masked_public_projection' : masked_public_projection ,
		'transient_pool_id' : transient_pool_id ,
		'transient_pool_mode' : String ( transient_pool_mode ) ,
	}
