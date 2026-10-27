extends RefCounted
var source_zone_id : StringName = &''
var target_zone_id : StringName = &''
var moved_card_ids : Array [ int ] = [ ]
var displaced_card_ids : Array [ int ] = [ ]
var displaced_target_zone_id : StringName = &''
var reason : StringName = &'unspecified'
var actor_seat_id : int = -1
var transient_pool_id : int = 0
var transient_pool_mode : StringName = &''
var pool_initial_card_ids : Array = [ ]
var pool_owner_frame_id : int = -1
var pool_source_card_id : int = -1
var pool_source_seat_id : int = -1
var pool_scope_id : int = -1
func to_dict ( ) -> Dictionary :
	return {
		'source_zone_id' : String ( source_zone_id ) ,
		'target_zone_id' : String ( target_zone_id ) ,
		'moved_card_ids' : Array ( moved_card_ids ) ,
		'displaced_card_ids' : Array ( displaced_card_ids ) ,
		'displaced_target_zone_id' : String ( displaced_target_zone_id ) ,
		'reason' : String ( reason ) ,
		'actor_seat_id' : actor_seat_id ,
		'transient_pool_id' : transient_pool_id ,
		'transient_pool_mode' : String ( transient_pool_mode ) ,
	}
