extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
var request_id : StringName = &''
var seq : int = 0
var seat_id : int = -1
var frame_id : int = -1
var owner_frame_id : int = -1
var kind : int = F2Enums . ChoiceKind . CHOOSE_ACTION
var actions : Array = [ ]
var card_candidates : Array = [ ]
var min_count : int = 0
var max_count : int = 0
var target_candidates : Array = [ ]
var min_targets : int = 0
var max_targets : int = 0
var options : Array = [ ]
var can_pass : bool = false
var context : Dictionary = { }
var revision : int = 0
var protocol : Dictionary = { }
var forced_slash_target_seat_id : int = -1
var token : String = ''
var session_id : StringName = &''
var protocol_version : String = ''
var payload_whitelist : Array = [ ]
var dependency_note : String = ''
func kind_token ( ) -> String :
	return F2Enums . choice_kind_token ( kind )
func public_dependency_token ( ) -> String :
	return ( '%s|%s|%d|%d|%s' % [ session_id , request_id , seq , revision , protocol_version ] ) . sha256_text ( )
func to_dict ( p_for_observer_seat_id : int = -1 ) -> Dictionary :
	var owner_visible : bool = p_for_observer_seat_id == -1 or p_for_observer_seat_id == seat_id
	var result := {
		'request_id' : String ( request_id ) ,
		'seq' : seq ,
		'seat_id' : seat_id ,
		'frame_id' : frame_id ,
		'kind' : kind ,
		'kind_token' : kind_token ( ) ,
		'can_pass' : can_pass ,
		'revision' : revision ,
		'session_id' : String ( session_id ) ,
		'protocol_version' : protocol_version ,
		'payload_whitelist' : Array ( payload_whitelist ) ,
		'candidates_visible' : owner_visible ,
		'action_count' : actions . size ( ) ,
		'card_candidate_count' : card_candidates . size ( ) ,
		'target_candidate_count' : target_candidates . size ( ) ,
		'min_count' : min_count ,
		'max_count' : max_count ,
		'min_targets' : min_targets ,
		'max_targets' : max_targets ,
	}
	if owner_visible :
		result [ 'actions' ] = actions . duplicate ( true )
		result [ 'card_candidates' ] = Array ( card_candidates )
		result [ 'target_candidates' ] = Array ( target_candidates )
		result [ 'options' ] = Array ( options )
		result [ 'context' ] = context . duplicate ( true )
	else :
		result [ 'actions' ] = [ ]
		result [ 'card_candidates' ] = [ ]
		result [ 'target_candidates' ] = [ ]
		result [ 'options' ] = [ ]
		result [ 'context' ] = { }
	return result
func to_line ( ) -> String :
	return 'request#%s seq=%d seat=%d frame=%d kind=%s actions=%d cards=%d targets=%d options=%d pass=%s rev=%d' % [
		String ( request_id ) , seq , seat_id , frame_id , kind_token ( ) ,
		actions . size ( ) , card_candidates . size ( ) , target_candidates . size ( ) ,
		options . size ( ) , str ( can_pass ) , revision ,
	]
