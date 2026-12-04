extends RefCounted
var turn_seat_id : int = -1
var phase : int = -1
var phase_index : int = -1
var slash_used_this_turn : int = 0
var turn_number : int = 0
func begin_turn ( seat_id : int , number : int ) -> void :
	turn_seat_id = seat_id
	turn_number = number
	phase = -1
	phase_index = -1
	slash_used_this_turn = 0
func enter_phase ( p_phase : int , p_index : int ) -> void :
	phase = p_phase
	phase_index = p_index
func in_turn ( ) -> bool :
	return turn_seat_id >= 0 and phase >= 0
func to_dict ( ) -> Dictionary :
	return {
		'turn_seat_id' : turn_seat_id ,
		'turn_number' : turn_number ,
		'phase' : phase ,
		'phase_index' : phase_index ,
		'slash_used_this_turn' : slash_used_this_turn ,
	}
