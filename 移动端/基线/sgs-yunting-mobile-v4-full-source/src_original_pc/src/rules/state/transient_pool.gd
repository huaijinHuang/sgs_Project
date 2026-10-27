extends RefCounted
var pool_id : int = 0
var owner_frame_id : int = -1
var scope_id : int = -1
var source_card_id : int = -1
var source_seat_id : int = -1
var initial_card_ids : Array = [ ]
var remaining_card_ids : Array = [ ]
var closed : bool = false
func setup (
	p_pool_id : int ,
	p_owner_frame_id : int ,
	p_source_card_id : int ,
	p_source_seat_id : int ,
	p_initial_card_ids : Array
) -> void :
	pool_id = p_pool_id
	owner_frame_id = p_owner_frame_id
	scope_id = -1
	source_card_id = p_source_card_id
	source_seat_id = p_source_seat_id
	initial_card_ids = _sorted_unique ( p_initial_card_ids )
	remaining_card_ids = initial_card_ids . duplicate ( )
	closed = false
func _sorted_unique ( values : Array ) -> Array :
	var seen := { }
	var result : Array = [ ]
	for value in values :
		var card_id := int ( value )
		if seen . has ( card_id ) :
			continue
		seen [ card_id ] = true
		result . append ( card_id )
	result . sort ( )
	return result
func is_open ( ) -> bool :
	return not closed and not remaining_card_ids . is_empty ( )
func has_member ( card_id : int ) -> bool :
	return remaining_card_ids . has ( card_id )
func was_initial_member ( card_id : int ) -> bool :
	return initial_card_ids . has ( card_id )
func remove_member ( card_id : int ) -> bool :
	var index : int = remaining_card_ids . find ( card_id )
	if index < 0 :
		return false
	remaining_card_ids . remove_at ( index )
	return true
func to_dict ( ) -> Dictionary :
	return {
		'pool_id' : pool_id ,
		'owner_frame_id' : owner_frame_id ,
		'scope_id' : scope_id ,
		'source_card_id' : source_card_id ,
		'source_seat_id' : source_seat_id ,
		'initial_card_ids' : initial_card_ids . duplicate ( ) ,
		'remaining_card_ids' : remaining_card_ids . duplicate ( ) ,
		'closed' : closed ,
	}
func from_dict ( data : Dictionary ) -> void :
	pool_id = int ( data . get ( 'pool_id' , 0 ) )
	owner_frame_id = int ( data . get ( 'owner_frame_id' , -1 ) )
	scope_id = int ( data . get ( 'scope_id' , -1 ) )
	source_card_id = int ( data . get ( 'source_card_id' , -1 ) )
	source_seat_id = int ( data . get ( 'source_seat_id' , -1 ) )
	initial_card_ids = Array ( data . get ( 'initial_card_ids' , [ ] ) ) . duplicate ( )
	remaining_card_ids = Array ( data . get ( 'remaining_card_ids' , [ ] ) ) . duplicate ( )
	closed = bool ( data . get ( 'closed' , false ) )
func to_line ( ) -> String :
	return 'pool#%d frame=%d scope=%d src_card=%d initial=%s remaining=%s closed=%s' % [
		pool_id , owner_frame_id , scope_id , source_card_id ,
		str ( initial_card_ids ) , str ( remaining_card_ids ) , str ( closed ) ,
	]
