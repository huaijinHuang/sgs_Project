extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_START := 0
const STEP_SELECT_RESCUER := 1
const STEP_ASK := 2
const STEP_RESOLVE := 3
const STEP_RECHECK := 4
const STEP_SAME_RESCUER := 5
const STEP_DEATH := 6
const STEP_DONE := 7
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . DYING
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
	if target_seat_ids . is_empty ( ) :
		target_seat_ids . assign ( local . get ( 'targets' , [ ] ) )
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func step_name ( ) -> String :
	match step_cursor :
		STEP_START :
			return 'DYING_START'
		STEP_SELECT_RESCUER :
			return 'DYING_SELECT_RESCUER'
		STEP_ASK :
			return 'DYING_ASK_RESCUER'
		STEP_RESOLVE :
			return 'DYING_RESOLVE_RESCUE'
		STEP_RECHECK :
			return 'DYING_RECHECK'
		STEP_SAME_RESCUER :
			return 'DYING_SAME_RESCUER'
		STEP_DEATH :
			return 'DYING_DEATH'
		_ :
			return 'DYING_DONE'
func dying_seat_id ( ) -> int :
	if target_seat_ids . is_empty ( ) :
		return -1
	return int ( target_seat_ids [ 0 ] )
func current_rescuer_seat_id ( ) -> int :
	return int ( local . get ( 'rescuer_seat_id' , -1 ) )
func rescuer_cursor ( ) -> int :
	return int ( local . get ( 'rescuer_cursor' , 0 ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_START :
			return _step_start ( )
		STEP_SELECT_RESCUER :
			return _step_select_rescuer ( )
		STEP_ASK :
			return _step_ask ( )
		STEP_RESOLVE :
			return _step_resolve ( )
		STEP_RECHECK :
			return _step_recheck ( )
		STEP_SAME_RESCUER :
			step_cursor = STEP_ASK
			return StepResultScript . make_ok ( )
		STEP_DEATH :
			return _step_death ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_start ( ) -> RefCounted :
	var target : RefCounted = host . store . player ( dying_seat_id ( ) )
	if target == null :
		return StepResultScript . make_error ( &'NO_TARGET' , '濒死角色席位不存在' )
	if target . health > 0 :
		target . dying = false
		target . set_flag ( F2Enums . StateFlag . DYING , false )
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	target . dying = true
	target . set_flag ( F2Enums . StateFlag . DYING , true )
	var start_seat_id : int = int ( host . state . turn . turn_seat_id )
	if start_seat_id < 0 :
		start_seat_id = dying_seat_id ( )
	local [ 'rescuer_order' ] = host . seat_ring_counter_clockwise ( start_seat_id )
	local [ 'rescuer_cursor' ] = 0
	local [ 'rescuer_seat_id' ] = -1
	local [ 'rescue_events' ] = [ ]
	local [ 'asked_seats' ] = [ ]
	host . log_event ( EventJournalScript . EVENT_DYING_STARTED , {
		'seat_id' : dying_seat_id ( ) ,
		'health' : target . health ,
		'source_seat_id' : source_seat_id ,
		'rescuer_order' : Array ( local [ 'rescuer_order' ] ) ,
		'turn_seat_id' : start_seat_id ,
	} )
	step_cursor = STEP_SELECT_RESCUER
	return StepResultScript . make_ok ( )
func _step_select_rescuer ( ) -> RefCounted :
	if _dying_health ( ) > 0 : return _step_recheck ( )
	var order : Array = local . get ( 'rescuer_order' , [ ] )
	var cursor : int = rescuer_cursor ( )
	if cursor >= order . size ( ) :
		step_cursor = STEP_DEATH
		return StepResultScript . make_ok ( )
	var seat_id := int ( order [ cursor ] )
	var player : RefCounted = host . store . player ( seat_id )
	if player == null or not player . alive :
		local [ 'rescuer_cursor' ] = cursor + 1
		return StepResultScript . make_ok ( )
	local [ 'rescuer_seat_id' ] = seat_id
	step_cursor = STEP_ASK
	return StepResultScript . make_ok ( )
func _step_ask ( ) -> RefCounted :
	var rescuer_seat_id := current_rescuer_seat_id ( )
	var players_label : String = ''
	var rescuer : RefCounted = host . store . player ( rescuer_seat_id )
	if rescuer != null :
		players_label = String ( rescuer . label )
	var candidates : Array = host . action_validator ( ) . rescue_card_candidates (
		rescuer_seat_id , dying_seat_id ( )
	)
	host . log_event ( EventJournalScript . EVENT_DYING_ASK , {
		'seat_id' : rescuer_seat_id ,
		'label' : players_label ,
		'dying_seat_id' : dying_seat_id ( ) ,
		'dying_health' : host . store . player ( dying_seat_id ( ) ) . health if host . store . player ( dying_seat_id ( ) ) != null else 0 ,
		'candidate_count' : candidates . size ( ) ,
	} )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
	request . seat_id = rescuer_seat_id
	request . card_candidates = candidates
	request . min_count = 1
	request . max_count = 1
	request . can_pass = true
	request . context = {
		'need' : 'tao' ,
		'reason' : 'rescue_dying' ,
		'dying_seat_id' : dying_seat_id ( ) ,
		'rescuer_seat_id' : rescuer_seat_id ,
	}
	host . publish_request ( self , request )
	local [ 'current_ask_seq' ] = int ( request . seq )
	local [ 'asked_request_seq' ] = int ( request . seq )
	local [ 'reask_required' ] = false
	_note_asked ( rescuer_seat_id )
	step_cursor = STEP_RESOLVE
	return StepResultScript . make_input ( request )
func _step_resolve ( ) -> RefCounted :
	if needs_reask ( ) :
		return _step_ask ( )
	var decision : Dictionary = local . get ( 'decision' , { } )
	var decision_seq : int = int ( local . get ( 'decision_request_seq' , -1 ) )
	var asked_seq : int = int ( local . get ( 'asked_request_seq' , -2 ) )
	if decision_seq >= 0 and decision_seq != asked_seq :
		return _step_ask ( )
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	if card_ids . is_empty ( ) :
		var declined_by_self := current_rescuer_seat_id ( ) == dying_seat_id ( )
		host . log_event ( EventJournalScript . EVENT_RESCUE_DECLINED , {
			'seat_id' : current_rescuer_seat_id ( ) ,
			'dying_seat_id' : dying_seat_id ( ) ,
			'dying_health' : _dying_health ( ) ,
		} )
		local [ 'rescuer_cursor' ] = rescuer_cursor ( ) + 1
		local [ 'rescuer_seat_id' ] = -1
		step_cursor = STEP_SELECT_RESCUER
		if declined_by_self and not local . get ( 'sanqi_rescue_asked' , false ) :
			local [ 'sanqi_rescue_asked' ] = true
			if host . longgong . sanqi_available ( host , dying_seat_id ( ) ) : host . longgong . push ( host , 'sanqi_rescue' , dying_seat_id ( ) )
		return StepResultScript . make_ok ( )
	var card_id := int ( card_ids [ 0 ] )
	var rescuer : RefCounted = host . store . player ( host . wuyong . provider ( host , current_rescuer_seat_id ( ) , card_id ) )
	var move : RefCounted = host . zones . move_cards ( host . make_move_request (
		rescuer . hand_zone_id , host . zone_processing ( ) , [ card_id ] , &'rescue_card' ,
		{
			'seat_id' : current_rescuer_seat_id ( ) ,
			'frame_id' : frame_id ,
			'dying_seat_id' : dying_seat_id ( ) ,
		}
	) )
	if not move . ok :
		host . log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
			'seat_id' : current_rescuer_seat_id ( ) ,
			'reason' : move . message ,
			'error_code' : String ( move . error_code ) ,
		} )
		step_cursor = STEP_ASK
		return StepResultScript . make_input ( host . make_choice_for_frame ( self ) )
	var instance : RefCounted = host . store . card ( card_id )
	host . log_event ( EventJournalScript . EVENT_CARD_RESPONDED , {
		'seat_id' : current_rescuer_seat_id ( ) ,
		'card_id' : card_id ,
		'definition_id' : String ( instance . definition_id ) if instance != null else '' ,
		'need' : 'tao' ,
		'dying_seat_id' : dying_seat_id ( ) ,
	} )
	var before := _dying_health ( )
	var prevented : bool = host . fairy . prevent ( host , dying_seat_id ( ) , current_rescuer_seat_id ( ) , 'card' , 'rescue_tao' )
	prevented = prevented or host . store . player ( dying_seat_id ( ) ) . hero_runtime . get ( 'longren_jimie' , false )
	var restored : int = 0 if prevented else host . heal ( dying_seat_id ( ) , 1 )
	var events : Array = local . get ( 'rescue_events' , [ ] )
	events . append ( {
		'rescuer_seat_id' : current_rescuer_seat_id ( ) ,
		'card_id' : card_id ,
		'health_before' : before ,
		'health_after' : _dying_health ( ) ,
	} )
	local [ 'rescue_events' ] = events
	host . log_event ( EventJournalScript . EVENT_HEALTH_RECOVERED , {
		'seat_id' : dying_seat_id ( ) ,
		'source_seat_id' : current_rescuer_seat_id ( ) ,
		'card_id' : card_id ,
		'before' : before ,
		'after' : _dying_health ( ) ,
		'amount' : restored ,
		'cause' : 'rescue_tao' ,
	} )
	var discard : RefCounted = host . zones . move_cards ( host . make_move_request (
		host . zone_processing ( ) , host . zone_discard_pile ( ) , [ card_id ] , &'rescue_card_finished' ,
		{ 'seat_id' : current_rescuer_seat_id ( ) , 'frame_id' : frame_id }
	) )
	if not discard . ok :
		return StepResultScript . make_error ( discard . error_code , discard . message )
	step_cursor = STEP_RECHECK
	return StepResultScript . make_ok ( )
func _step_recheck ( ) -> RefCounted :
	if _dying_health ( ) > 0 :
		var target : RefCounted = host . store . player ( dying_seat_id ( ) )
		if target == null :
			return StepResultScript . make_error ( &'NO_TARGET' , '濒死角色席位不存在' )
		target . dying = false
		target . set_flag ( F2Enums . StateFlag . DYING , false )
		host . log_event ( EventJournalScript . EVENT_DYING_RESCUED , {
			'seat_id' : dying_seat_id ( ) ,
			'health' : target . health ,
			'rescue_events' : Array ( local . get ( 'rescue_events' , [ ] ) ) ,
		} )
		result_code = &'rescued'
		step_cursor = STEP_DONE
		done = true
		return StepResultScript . make_ok ( )
	step_cursor = STEP_SAME_RESCUER
	return StepResultScript . make_ok ( )
func _step_death ( ) -> RefCounted :
	if _dying_health ( ) > 0 :
		var recovered : RefCounted = host . store . player ( dying_seat_id ( ) )
		if recovered != null :
			recovered . dying = false
			recovered . set_flag ( F2Enums . StateFlag . DYING , false )
		result_code = &'rescued'
		step_cursor = STEP_DONE
		done = true
		return StepResultScript . make_ok ( )
	var order : Array = local . get ( 'rescuer_order' , [ ] )
	for seat_id in order :
		var player : RefCounted = host . store . player ( int ( seat_id ) )
		if player == null or not player . alive :
			continue
		if not _has_asked ( int ( seat_id ) ) :
			local [ 'rescuer_cursor' ] = 0
			step_cursor = STEP_SELECT_RESCUER
			return StepResultScript . make_ok ( )
	host . log_event ( EventJournalScript . EVENT_DYING_FAILED , {
		'seat_id' : dying_seat_id ( ) ,
		'health' : _dying_health ( ) ,
		'rescue_events' : Array ( local . get ( 'rescue_events' , [ ] ) ) ,
	} )
	result_code = &'died'
	host . start_death ( dying_seat_id ( ) , source_seat_id , &'dying' )
	if host . stack . top ( ) != null and host . stack . top ( ) . kind_token ( ) == 'DEATH' :
		host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
			'frame_id' : host . stack . top ( ) . frame_id ,
			'frame_kind' : host . stack . top ( ) . kind_token ( ) ,
			'targets' : [ dying_seat_id ( ) ] ,
			'depth_after' : host . stack . resolution_depth ( ) ,
		} )
	step_cursor = STEP_DONE
	done = true
	return StepResultScript . make_ok ( )
func _dying_health ( ) -> int :
	var target : RefCounted = host . store . player ( dying_seat_id ( ) )
	if target == null :
		return 0
	return target . health
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
	local [ 'reask_required' ] = true
func needs_reask ( ) -> bool :
	return bool ( local . get ( 'reask_required' , false ) )
func _note_asked ( seat_id : int ) -> void :
	var asked : Array = local . get ( 'asked_seats' , [ ] )
	if not asked . has ( seat_id ) :
		asked . append ( seat_id )
		local [ 'asked_seats' ] = asked
func _has_asked ( seat_id : int ) -> bool :
	return ( local . get ( 'asked_seats' , [ ] ) as Array ) . has ( seat_id )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var incoming_seq : int = int ( decision . get ( 'request_seq' , -1 ) )
	var current_seq : int = int ( local . get ( 'current_ask_seq' , -2 ) )
	if incoming_seq != current_seq :
		return StepResultScript . make_ok ( )
	local [ 'decision' ] = decision . duplicate ( true )
	local [ 'decision_request_seq' ] = incoming_seq
	return StepResultScript . make_ok ( )
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'dying_seat_id' : dying_seat_id ( ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'rescuer_seat_id' : current_rescuer_seat_id ( ) ,
		'rescuer_cursor' : rescuer_cursor ( ) ,
		'rescuer_order' : Array ( local . get ( 'rescuer_order' , [ ] ) ) ,
		'rescue_events' : Array ( local . get ( 'rescue_events' , [ ] ) ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
