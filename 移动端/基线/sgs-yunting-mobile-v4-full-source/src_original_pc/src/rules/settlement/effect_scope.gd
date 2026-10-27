extends RefCounted
enum Kind {
	TRICK_TARGET ,
	NULLIFY ,
}
enum State {
	OPEN ,
	NULLIFIED ,
	RESOLVED ,
	RESOLVED_NO_EFFECT ,
	CANCELLED ,
}
var scope_id : int = -1
var owner_frame_id : int = -1
var parent_scope_id : int = -1
var kind : int = Kind . TRICK_TARGET
var source_card_id : int = -1
var source_seat_id : int = -1
var affected_seat_id : int = -1
var anchor_seat_id : int = -1
var ask_order : Array = [ ]
var cursor : int = 0
var nullified : bool = false
var state : int = State . OPEN
var info : Dictionary = { }
func setup (
	p_scope_id : int ,
	p_owner_frame_id : int ,
	p_parent_scope_id : int ,
	p_kind : int ,
	p_source_card_id : int ,
	p_source_seat_id : int ,
	p_affected_seat_id : int ,
	p_anchor_seat_id : int ,
	p_ask_order : Array
) -> void :
	scope_id = p_scope_id
	owner_frame_id = p_owner_frame_id
	parent_scope_id = p_parent_scope_id
	kind = p_kind
	source_card_id = p_source_card_id
	source_seat_id = p_source_seat_id
	affected_seat_id = p_affected_seat_id
	anchor_seat_id = p_anchor_seat_id
	ask_order = Array ( p_ask_order )
	cursor = 0
	nullified = false
	state = State . OPEN
func kind_token ( ) -> String :
	return 'NULLIFY' if kind == Kind . NULLIFY else 'TRICK_TARGET'
func state_token ( ) -> String :
	match state :
		State . OPEN :
			return 'OPEN'
		State . NULLIFIED :
			return 'NULLIFIED'
		State . RESOLVED :
			return 'RESOLVED'
		State . RESOLVED_NO_EFFECT :
			return 'RESOLVED_NO_EFFECT'
		State . CANCELLED :
			return 'CANCELLED'
		_ :
			return 'UNKNOWN'
func window_open ( ) -> bool :
	return state == State . OPEN and not nullified
func pending_ask_seat_id ( ) -> int :
	if cursor < 0 or cursor >= ask_order . size ( ) :
		return -1
	return int ( ask_order [ cursor ] )
func to_dict ( ) -> Dictionary :
	return {
		'scope_id' : scope_id ,
		'owner_frame_id' : owner_frame_id ,
		'parent_scope_id' : parent_scope_id ,
		'kind' : kind_token ( ) ,
		'source_card_id' : source_card_id ,
		'source_seat_id' : source_seat_id ,
		'affected_seat_id' : affected_seat_id ,
		'anchor_seat_id' : anchor_seat_id ,
		'ask_order' : Array ( ask_order ) ,
		'cursor' : cursor ,
		'nullified' : nullified ,
		'state' : state_token ( ) ,
		'info' : info . duplicate ( true ) ,
	}
func to_line ( ) -> String :
	return 'scope#%d kind=%s frame=%d parent=%d src_card=%d src_seat=%d affected=%d anchor=%d cursor=%d/%d nullified=%s state=%s' % [
		scope_id , kind_token ( ) , owner_frame_id , parent_scope_id , source_card_id ,
		source_seat_id , affected_seat_id , anchor_seat_id , cursor , ask_order . size ( ) ,
		str ( nullified ) , state_token ( ) ,
	]
