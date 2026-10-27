extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_COMPUTE := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_DONE := 3
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . DISCARD
var parent_frame_id : int = -1
var step_cursor : int = 0
var source_seat_id : int = -1
var target_seat_ids : Array = [ ]
var target_cursor : int = 0
var processing_card_ids : Array = [ ]
var local : Dictionary = { }
var processed_tokens : Dictionary = { }
var done : bool = false
var result_code : StringName = &''
var _host_ref : WeakRef = null
var host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
func initialize ( p_host : RefCounted ) -> void :
	host = p_host
	if int ( local . get ( 'seat_id' , -1 ) ) < 0 :
		local [ 'seat_id' ] = int ( host . state . turn . turn_seat_id )
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( F2Enums . FrameKind . DISCARD )
func step_name ( ) -> String :
	match step_cursor :
		STEP_COMPUTE :
			return 'DISCARD_COMPUTE'
		STEP_ASK :
			return 'DISCARD_ASK'
		STEP_RESOLVE :
			return 'DISCARD_RESOLVE'
		_ :
			return 'DISCARD_DONE'
func discard_seat_id ( ) -> int :
	return int ( local . get ( 'seat_id' , -1 ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_COMPUTE :
			return _step_compute ( )
		STEP_ASK :
			return _step_ask ( )
		STEP_RESOLVE :
			return _step_resolve ( )
		STEP_DONE :
			host . log_event ( EventJournalScript . EVENT_PHASE_ENDED , {
				'seat_id' : discard_seat_id ( ) ,
				'phase_index' : int ( local . get ( 'phase_index' , F2Enums . Phase . DISCARD ) ) ,
				'phase' : F2Enums . Phase . DISCARD ,
			} )
			done = true
			result_code = &'discarded'
			return StepResultScript . make_ok ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_compute ( ) -> RefCounted :
	var seat_id := discard_seat_id ( )
	if not bool ( local . get ( 'phase_started_logged' , false ) ) :
		local [ 'phase_started_logged' ] = true
		host . log_event ( EventJournalScript . EVENT_PHASE_STARTED , {
			'seat_id' : seat_id ,
			'phase_index' : int ( local . get ( 'phase_index' , F2Enums . Phase . DISCARD ) ) ,
			'phase' : F2Enums . Phase . DISCARD ,
		} )
	var player : RefCounted = host . store . player ( seat_id )
	if player == null or not player . alive :
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	var hand_size : int = host . hand_count ( seat_id )
	var limit : int = host . longgong . hand_limit ( host , seat_id )
	local [ 'hand_size' ] = hand_size
	local [ 'hand_limit' ] = limit
	local [ 'required' ] = mini ( maxi ( 0 , hand_size - limit ) , host . jiantian . discard_candidates ( host , host . zones . cards_in ( player . hand_zone_id ) ) . size ( ) )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'discard_phase_compute' ,
		'hand_size' : hand_size ,
		'hand_limit' : limit ,
		'required' : int ( local [ 'required' ] ) ,
	} )
	if int ( local [ 'required' ] ) == 0 :
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	step_cursor = STEP_ASK
	return StepResultScript . make_ok ( )
func _step_ask ( ) -> RefCounted :
	var seat_id := discard_seat_id ( )
	var player : RefCounted = host . store . player ( seat_id )
	var candidates : Array = host . zones . cards_in ( player . hand_zone_id )
	candidates = host . jiantian . discard_candidates ( host , candidates )
	candidates . sort ( )
	var required := int ( local [ 'required' ] )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
	request . seat_id = seat_id
	request . card_candidates = candidates
	request . min_count = required
	request . max_count = required
	request . can_pass = false
	request . context = {
		'reason' : 'discard_phase' ,
		'hand_size' : int ( local [ 'hand_size' ] ) ,
		'hand_limit' : int ( local [ 'hand_limit' ] ) ,
		'required' : required ,
	}
	host . publish_request ( self , request )
	step_cursor = STEP_RESOLVE
	return StepResultScript . make_input ( request )
func _step_resolve ( ) -> RefCounted :
	var seat_id := discard_seat_id ( )
	var decision : Dictionary = local . get ( 'decision' , { } )
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	if card_ids . is_empty ( ) :
		return StepResultScript . make_error ( &'DISCARD_NOT_SELECTED' , '弃牌阶段必须弃置指定数量的手牌' )
	var player : RefCounted = host . store . player ( seat_id )
	var move : RefCounted = host . zones . move_cards ( host . make_move_request (
		player . hand_zone_id , host . zone_discard_pile ( ) , card_ids , &'discard_phase' ,
		{ 'seat_id' : seat_id , 'frame_id' : frame_id }
	) )
	if not move . ok :
		return StepResultScript . make_error ( move . error_code , move . message )
	local [ 'discarded_card_ids' ] = Array ( move . moved_card_ids )
	host . log_event ( EventJournalScript . EVENT_HAND_DISCARDED , {
		'seat_id' : seat_id ,
		'count' : move . moved_card_ids . size ( ) ,
		'card_ids' : Array ( move . moved_card_ids ) ,
		'hand_size_after' : host . hand_count ( seat_id ) ,
		'hand_limit' : int ( local [ 'hand_limit' ] ) ,
	} )
	if host . hand_count ( seat_id ) > int ( local [ 'hand_limit' ] ) :
		step_cursor = STEP_COMPUTE
		return StepResultScript . make_ok ( )
	step_cursor = STEP_DONE
	result_code = &'discarded'
	return StepResultScript . make_ok ( )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	local [ 'decision' ] = decision . duplicate ( true )
	return StepResultScript . make_ok ( )
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'seat_id' : discard_seat_id ( ) ,
		'hand_size' : int ( local . get ( 'hand_size' , -1 ) ) ,
		'hand_limit' : int ( local . get ( 'hand_limit' , -1 ) ) ,
		'required' : int ( local . get ( 'required' , -1 ) ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
func on_request_overtaken ( ) -> void :
	pass
