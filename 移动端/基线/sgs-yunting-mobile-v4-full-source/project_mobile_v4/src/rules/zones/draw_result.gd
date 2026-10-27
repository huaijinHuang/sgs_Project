extends RefCounted
var ok : bool = true
var error_code : StringName = &''
var message : String = ''
var drawn_card_ids : Array [ int ] = [ ]
var reshuffle_count : int = 0
var empty_draw_count : int = 0
var revision_before : int = 0
var revision_after : int = 0
func to_dict ( ) -> Dictionary :
	return {
		'ok' : ok ,
		'error_code' : String ( error_code ) ,
		'message' : message ,
		'drawn_card_ids' : Array ( drawn_card_ids ) ,
		'reshuffle_count' : reshuffle_count ,
		'empty_draw_count' : empty_draw_count ,
		'revision_before' : revision_before ,
		'revision_after' : revision_after ,
	}
