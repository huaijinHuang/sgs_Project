extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const EffectScopeScript = preload ( 'res://src/rules/settlement/effect_scope.gd' )
const STEP_SELECT := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_DONE := 3
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . NULLIFY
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
	if not local . has ( 'window_stack' ) :
		local [ 'window_stack' ] = [ int ( local . get ( 'scope_id' , -1 ) ) ]
func kind_token ( ) -> String :
	return 'NULLIFY'
func step_name ( ) -> String :
	match step_cursor :
		STEP_SELECT :
			return 'NULLIFY_SELECT_ASKER'
		STEP_ASK :
			return 'NULLIFY_ASK'
		STEP_RESOLVE :
			return 'NULLIFY_RESOLVE'
		_ :
			return 'NULLIFY_DONE'
func initial_scope ( ) -> RefCounted :
	return host . scope ( int ( local . get ( 'scope_id' , -1 ) ) )
func current_scope ( ) -> RefCounted :
	var stack : Array = local . get ( 'window_stack' , [ ] )
	if stack . is_empty ( ) :
		return null
	return host . scope ( int ( stack [ stack . size ( ) - 1 ] ) )
func affected_seat_id ( ) -> int :
	var scope := current_scope ( )
	if scope == null :
		return -1
	return int ( scope . affected_seat_id )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	if host . is_finished_session ( ) :
		return _step_finish ( &'cancelled_after_finish' )
	match step_cursor :
		STEP_SELECT :
			return _step_select ( )
		STEP_ASK :
			return _step_ask ( )
		STEP_RESOLVE :
			return _step_resolve ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_select ( ) -> RefCounted :
	while true :
		var scope := current_scope ( )
		if scope == null :
			return _step_finish ( &'window_closed' )
		if scope . state == EffectScopeScript . State . RESOLVED_NO_EFFECT :
			if not _close_top_window ( ) :
				return _step_finish ( &'window_closed' )
			continue
		if scope . nullified :
			return _step_finish ( &'already_nullified' )
		var cursor := int ( scope . cursor )
		while cursor < scope . ask_order . size ( ) :
			var seat_id := int ( scope . ask_order [ cursor ] )
			var player : RefCounted = host . store . player ( seat_id )
			if player == null or not player . alive :
				cursor += 1
				continue
			scope . cursor = cursor
			local [ 'asker_seat_id' ] = seat_id
			step_cursor = STEP_ASK
			return StepResultScript . make_ok ( )
		scope . cursor = cursor
		if not _close_top_window ( ) :
			return _step_finish ( &'window_closed' )
	return StepResultScript . make_ok ( )
func _close_top_window ( ) -> bool :
	var stack : Array = local . get ( 'window_stack' , [ ] )
	if stack . is_empty ( ) :
		return false
	var scope_id := int ( stack [ stack . size ( ) - 1 ] )
	var scope : RefCounted = host . scope ( scope_id )
	if scope != null :
		if scope . state == EffectScopeScript . State . RESOLVED_NO_EFFECT :
			stack . pop_back ( )
			local [ 'window_stack' ] = stack
			return not stack . is_empty ( )
		if int ( scope . parent_scope_id ) >= 0 :
			_resolve_child_outcome ( scope_id )
		if scope . state == EffectScopeScript . State . OPEN :
			scope . state = EffectScopeScript . State . RESOLVED
	stack . pop_back ( )
	local [ 'window_stack' ] = stack
	if stack . is_empty ( ) :
		return false
	var parent : RefCounted = host . scope ( int ( stack [ stack . size ( ) - 1 ] ) )
	if parent != null and parent . nullified :
		return _close_top_window ( )
	return true
func _step_finish ( reason : String ) -> RefCounted :
	var remaining : Array = [ ]
	for card_id in local . get ( 'nullify_card_ids' , [ ] ) :
		var card : RefCounted = host . store . card ( int ( card_id ) )
		if card != null and card . current_zone_id == host . zone_processing ( ) : remaining . append ( int ( card_id ) )
	if not remaining . is_empty ( ) :
		var move : RefCounted = host . send_to_discard ( remaining , &'nullify_finished' , { 'frame_id' : frame_id } )
		if not move . ok : return StepResultScript . make_error ( move . error_code , move . message )
	var stack : Array = local . get ( 'window_stack' , [ ] )
	for scope_id in stack :
		var scope : RefCounted = host . scope ( int ( scope_id ) )
		if scope != null and scope . state == EffectScopeScript . State . OPEN :
			scope . state = EffectScopeScript . State . RESOLVED
	local [ 'window_stack' ] = [ ]
	result_code = StringName ( reason )
	local [ 'finish_reason' ] = reason
	done = true
	return StepResultScript . make_ok ( )
func _step_ask ( ) -> RefCounted :
	var scope := current_scope ( )
	if scope == null :
		return _step_finish ( &'window_closed' )
	var seat_id := int ( local . get ( 'asker_seat_id' , -1 ) )
	host . set_active_scope ( int ( scope . scope_id ) )
	var candidates : Array = host . nullify_candidates ( seat_id , int ( scope . scope_id ) )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
	request . seat_id = seat_id
	request . card_candidates = candidates
	request . min_count = 1
	request . max_count = 1
	request . can_pass = true
	request . context = {
		'reason' : 'nullify_window' ,
		'effect_scope_id' : int ( scope . scope_id ) ,
		'card_id' : int ( scope . source_card_id ) ,
		'source_seat_id' : int ( scope . source_seat_id ) ,
		'affected_seat_id' : int ( scope . affected_seat_id ) ,
		'anchor_seat_id' : int ( scope . anchor_seat_id ) ,
		'targets_empty' : true ,
		'note' : '目标为当前活动锦囊效果作用域，角色目标列表为空（B v1.2 14.1）' ,
	}
	host . publish_request ( self , request )
	local [ 'ask_seq' ] = int ( request . seq )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'nullify_ask' ,
		'scope_id' : int ( scope . scope_id ) ,
		'affected_seat_id' : int ( scope . affected_seat_id ) ,
		'anchor_seat_id' : int ( scope . anchor_seat_id ) ,
		'cursor' : int ( scope . cursor ) ,
		'candidate_count' : candidates . size ( ) ,
	} )
	step_cursor = STEP_RESOLVE
	return StepResultScript . make_input ( request )
func _step_resolve ( ) -> RefCounted :
	var scope := current_scope ( )
	if scope == null :
		return _step_finish ( &'window_closed' )
	var seat_id := int ( local . get ( 'asker_seat_id' , -1 ) )
	var decision : Dictionary = local . get ( 'decision' , { } )
	local . erase ( 'decision' )
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	var pass_flag : bool = bool ( decision . get ( 'pass' , false ) )
	if card_ids . is_empty ( ) or pass_flag :
		scope . cursor = int ( scope . cursor ) + 1
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : seat_id ,
			'action' : 'nullify_pass' ,
			'scope_id' : int ( scope . scope_id ) ,
			'cursor_after' : int ( scope . cursor ) ,
		} )
		step_cursor = STEP_SELECT
		return StepResultScript . make_ok ( )
	var nullify_card_id := int ( card_ids [ 0 ] )
	var problem : String = host . nullify_problem ( seat_id , nullify_card_id , int ( scope . scope_id ) )
	if problem != '' :
		host . log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
			'seat_id' : seat_id ,
			'reason' : problem ,
			'error_code' : 'NULLIFY_DECISION_REJECTED' ,
			'scope_id' : int ( scope . scope_id ) ,
		} )
		host . consume_pending_request ( )
		step_cursor = STEP_ASK
		return StepResultScript . make_ok ( )
	return _play_nullify ( seat_id , nullify_card_id , scope )
func _play_nullify ( seat_id : int , nullify_card_id : int , current : RefCounted ) -> RefCounted :
	var player : RefCounted = host . store . player ( host . wuyong . provider ( host , seat_id , nullify_card_id ) )
	var move : RefCounted = host . zones . move_cards ( host . make_masked_move_request (
		player . hand_zone_id , host . zone_processing ( ) , [ nullify_card_id ] , &'nullify_card' ,
		{ 'seat_id' : seat_id , 'frame_id' : frame_id , 'scope_id' : int ( current . scope_id ) }
	) )
	if not move . ok :
		host . log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
			'seat_id' : seat_id ,
			'reason' : move . message ,
			'error_code' : String ( move . error_code ) ,
			'scope_id' : int ( current . scope_id ) ,
		} )
		host . consume_pending_request ( )
		step_cursor = STEP_ASK
		return StepResultScript . make_ok ( )
	current . cursor = int ( current . cursor ) + 1
	var child_ask_order : Array = host . seat_ring_counter_clockwise ( seat_id )
	var child : RefCounted = host . new_scope (
		frame_id , int ( current . scope_id ) , EffectScopeScript . Kind . NULLIFY , nullify_card_id ,
		seat_id , int ( current . affected_seat_id ) , seat_id , child_ask_order
	)
	if host . qinbaisheng . consume_use ( host , seat_id ) : child . cursor = child . ask_order . size ( )
	host . log_event ( EventJournalScript . EVENT_CARD_USED , {
		'seat_id' : seat_id ,
		'card_id' : nullify_card_id ,
		'definition_id' : 'wuxiekeji' ,
		'targets' : [ ] ,
		'effect_scope_id' : int ( current . scope_id ) ,
		'child_scope_id' : int ( child . scope_id ) ,
		'frame_step' : 'nullify_used' ,
	} )
	local [ 'nullify_card_ids' ] = Array ( local . get ( 'nullify_card_ids' , [ ] ) ) + [ nullify_card_id ]
	local [ 'nullify_seats' ] = Array ( local . get ( 'nullify_seats' , [ ] ) ) + [ seat_id ]
	var stack : Array = local . get ( 'window_stack' , [ ] )
	stack . append ( int ( child . scope_id ) )
	local [ 'window_stack' ] = stack
	step_cursor = STEP_SELECT
	return StepResultScript . make_ok ( )
func _resolve_child_outcome ( child_scope_id : int ) -> void :
	var child : RefCounted = host . scope ( child_scope_id )
	if child == null :
		return
	var parent : RefCounted = host . scope ( int ( child . parent_scope_id ) )
	if parent == null :
		return
	if child . nullified :
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : int ( child . source_seat_id ) ,
			'action' : 'nullify_countered' ,
			'scope_id' : int ( parent . scope_id ) ,
			'child_scope_id' : int ( child . scope_id ) ,
			'cursor_resume' : int ( parent . cursor ) ,
		} )
		return
	parent . nullified = true
	parent . state = EffectScopeScript . State . NULLIFIED
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : int ( child . source_seat_id ) ,
		'action' : 'nullify_effective' ,
		'scope_id' : int ( parent . scope_id ) ,
		'affected_seat_id' : int ( parent . affected_seat_id ) ,
		'source_card_id' : int ( parent . source_card_id ) ,
	} )
func handle_decision ( decision_input : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var incoming_seq : int = int ( decision_input . get ( 'request_seq' , -1 ) )
	var current_seq : int = int ( local . get ( 'ask_seq' , -2 ) )
	if incoming_seq != current_seq :
		return StepResultScript . make_ok ( )
	local [ 'decision' ] = decision_input . duplicate ( true )
	return StepResultScript . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
	if step_cursor == STEP_RESOLVE :
		step_cursor = STEP_ASK
func cursor_state ( ) -> Dictionary :
	var stack : Array = local . get ( 'window_stack' , [ ] )
	var current := current_scope ( )
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'scope_id' : int ( local . get ( 'scope_id' , -1 ) ) ,
		'window_stack' : Array ( stack ) ,
		'depth' : stack . size ( ) ,
		'current_scope_id' : int ( current . scope_id ) if current != null else -1 ,
		'parent_scope_id' : int ( current . parent_scope_id ) if current != null else -1 ,
		'affected_seat_id' : affected_seat_id ( ) ,
		'anchor_seat_id' : int ( current . anchor_seat_id ) if current != null else -1 ,
		'cursor' : int ( current . cursor ) if current != null else -1 ,
		'ask_order' : Array ( current . ask_order ) if current != null else [ ] ,
		'nullified' : bool ( current . nullified ) if current != null else false ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
