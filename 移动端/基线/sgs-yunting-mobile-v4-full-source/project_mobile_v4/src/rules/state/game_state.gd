extends RefCounted
const VersionDeclaration = preload ( 'res://src/version_declaration.gd' )
const TurnStateScript = preload ( 'res://src/rules/state/turn_state.gd' )
var session_id : StringName = &''
var is_test_session : bool = false
var content_version : StringName = VersionDeclaration . CONTENT_VERSION
var ruleset_version : String = VersionDeclaration . RULESET_VERSION
var architecture_version : String = VersionDeclaration . ARCHITECTURE_VERSION
var spec_gap_version : String = VersionDeclaration . SPEC_GAP_VERSION
var architecture_audit : String = VersionDeclaration . ARCHITECTURE_AUDIT
var batch : String = VersionDeclaration . BATCH
var revision : int = 0
var cards : Dictionary = { }
var zones : Dictionary = { }
var players : Dictionary = { }
var mode_id : StringName = &''
var turn : RefCounted = null
var frames : Array = [ ]
var next_frame_id : int = 0
var pending_request : RefCounted = null
var request_seq : int = 0
var input_seq : int = 0
var victory : RefCounted = null
var effect_scopes : Dictionary = { }
var next_scope_id : int = 0
var effect_origins : Dictionary = { }
var jiu_boost_used : Dictionary = { }
var turn_skip_marks : Dictionary = { }
var termination_state : int = 0
var game_finished_logged : bool = false
var protocol_version : String = VersionDeclaration . PROTOCOL_VERSION
var transient_pools : Dictionary = { }
var next_pool_id : int = 0
var story_runtime : Dictionary = { }
func transient_pool ( pool_id : int ) -> RefCounted :
	if transient_pools . has ( pool_id ) :
		return transient_pools [ pool_id ]
	return null
func ensure_turn_state ( ) -> RefCounted :
	if turn == null :
		turn = TurnStateScript . new ( )
	return turn
func zone ( zone_id : StringName ) -> RefCounted :
	if zones . has ( zone_id ) :
		return zones [ zone_id ]
	return null
func card ( instance_id : int ) -> RefCounted :
	if cards . has ( instance_id ) :
		return cards [ instance_id ]
	return null
func player ( seat_id : int ) -> RefCounted :
	if players . has ( seat_id ) :
		return players [ seat_id ]
	return null
func zone_id_list ( ) -> Array :
	var result : Array = [ ]
	for key in zones . keys ( ) :
		result . append ( String ( key ) )
	result . sort ( )
	return result
func card_id_list ( ) -> Array :
	var result : Array [ int ] = [ ]
	for key in cards . keys ( ) :
		result . append ( int ( key ) )
	result . sort ( )
	return result
func seat_id_list ( ) -> Array :
	var result : Array [ int ] = [ ]
	for key in players . keys ( ) :
		result . append ( int ( key ) )
	result . sort ( )
	return result
func alive_seat_id_list ( ) -> Array :
	var result : Array [ int ] = [ ]
	for key in players . keys ( ) :
		var player : RefCounted = players [ key ]
		if player . alive :
			result . append ( int ( key ) )
	result . sort ( )
	return result
func active_seat_id_list ( ) -> Array :
	var result : Array [ int ] = [ ]
	for key in players . keys ( ) :
		var player : RefCounted = players [ key ]
		if player . alive and not player . dying :
			result . append ( int ( key ) )
	result . sort ( )
	return result
func scope ( scope_id : int ) -> RefCounted :
	if effect_scopes . has ( scope_id ) :
		return effect_scopes [ scope_id ]
	return null
func is_finished ( ) -> bool :
	return victory != null
func to_session_dict ( ) -> Dictionary :
	return {
		'session_id' : String ( session_id ) ,
		'is_test_session' : is_test_session ,
		'content_version' : String ( content_version ) ,
		'ruleset_version' : ruleset_version ,
		'architecture_version' : architecture_version ,
		'spec_gap_version' : spec_gap_version ,
		'architecture_audit' : architecture_audit ,
		'batch' : batch ,
		'revision' : revision ,
		'card_count' : cards . size ( ) ,
		'zone_count' : zones . size ( ) ,
		'seat_count' : players . size ( ) ,
		'mode_id' : String ( mode_id ) ,
		'frame_depth' : frames . size ( ) ,
		'has_pending_request' : pending_request != null ,
		'finished' : victory != null ,
	}
