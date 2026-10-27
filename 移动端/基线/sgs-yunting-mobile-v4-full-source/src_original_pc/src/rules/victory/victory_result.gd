extends RefCounted
var finished : bool = false
var winning_camp : StringName = &''
var surviving_members : Array = [ ]
var revealed_identities : Array = [ ]
var reason_code : int = 0
var reason_text : String = ''
var strategy_id : StringName = &''
var trigger_seat_id : int = -1
func to_dict ( ) -> Dictionary :
	return {
		'finished' : finished ,
		'winning_camp' : String ( winning_camp ) ,
		'surviving_members' : Array ( surviving_members ) ,
		'revealed_identities' : revealed_identities . duplicate ( true ) ,
		'reason_code' : reason_code ,
		'reason_text' : reason_text ,
		'strategy_id' : String ( strategy_id ) ,
		'trigger_seat_id' : trigger_seat_id ,
	}
func to_line ( ) -> String :
	if not finished :
		return 'finished=false'
	return 'finished=true camp=%s reason=%d members=%s text=%s' % [
		String ( winning_camp ) , reason_code , str ( surviving_members ) , reason_text ,
	]
