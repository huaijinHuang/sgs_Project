extends RefCounted
var ok : bool = false
var message : String = ''
var mode_id : StringName = &''
var lord_seat_id : int = -1
var identity_of_seat : Dictionary = { }
var max_health_of_seat : Dictionary = { }
var starting_hand_size : int = 0
var kernel : RefCounted = null
func fail ( p_message : String ) -> void :
	ok = false
	message = p_message
func to_dict ( ) -> Dictionary :
	return {
		'ok' : ok ,
		'message' : message ,
		'mode_id' : String ( mode_id ) ,
		'lord_seat_id' : lord_seat_id ,
		'identity_of_seat' : _sorted_string_keys ( ) ,
		'max_health_of_seat' : _sorted_int_keys ( max_health_of_seat ) ,
		'starting_hand_size' : starting_hand_size ,
	}
func _sorted_string_keys ( ) -> Dictionary :
	var result := { }
	var keys : Array = identity_of_seat . keys ( )
	keys . sort ( )
	for key in keys :
		result [ str ( key ) ] = String ( identity_of_seat [ key ] )
	return result
func _sorted_int_keys ( source : Dictionary ) -> Dictionary :
	var result := { }
	var keys : Array = source . keys ( )
	keys . sort ( )
	for key in keys :
		result [ int ( key ) ] = int ( source [ key ] )
	return result
