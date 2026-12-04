extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const EffectScopeScript = preload ( 'res://src/rules/settlement/effect_scope.gd' )
const NullifyFrameScript = preload ( 'res://src/rules/settlement/nullify_frame.gd' )
const EffectFrameScript = preload ( 'res://src/rules/settlement/effect_frame.gd' )
const STEP_TARGET_BEGIN := 0
const STEP_NULLIFY_ASK := 1
const STEP_NULLIFY_RETURN := 2
const STEP_TARGET_RESPONSE := 3
const STEP_RESPONSE_RESOLVE := 4
const STEP_TARGET_EFFECT := 5
const STEP_EFFECT_RETURN := 6
const STEP_TARGET_ADVANCE := 7
const STEP_DONE := 8
const STEP_POOL_CHOICE := 9
const STEP_POOL_RESOLVE := 10
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . TRICK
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
	if processing_card_ids . is_empty ( ) and int ( local . get ( 'card_id' , -1 ) ) >= 0 :
		processing_card_ids = [ int ( local . get ( 'card_id' , -1 ) ) ]
func kind_token ( ) -> String :
	return 'TRICK'
func step_name ( ) -> String :
	match step_cursor :
		STEP_TARGET_BEGIN :
			return 'TARGET_BEGIN'
		STEP_NULLIFY_ASK :
			return 'NULLIFY_ASK'
		STEP_NULLIFY_RETURN :
			return 'NULLIFY_RETURN'
		STEP_TARGET_RESPONSE :
			return 'TARGET_RESPONSE'
		STEP_RESPONSE_RESOLVE :
			return 'TARGET_RESPONSE_RESOLVE'
		STEP_TARGET_EFFECT :
			return 'TARGET_EFFECT'
		STEP_EFFECT_RETURN :
			return 'TARGET_EFFECT_RETURN'
		STEP_TARGET_ADVANCE :
			return 'TARGET_ADVANCE'
		STEP_POOL_CHOICE :
			return 'TARGET_POOL_CHOICE'
		STEP_POOL_RESOLVE :
			return 'TARGET_POOL_RESOLVE'
		_ :
			return 'TRICK_DONE'
func trick_card_id ( ) -> int :
	return int ( local . get ( 'card_id' , -1 ) )
func current_target_seat_id ( ) -> int :
	if target_cursor < 0 or target_cursor >= target_seat_ids . size ( ) :
		return -1
	return int ( target_seat_ids [ target_cursor ] )
func current_scope ( ) -> RefCounted :
	return host . scope ( int ( local . get ( 'current_scope_id' , -1 ) ) )
func current_handler ( ) -> RefCounted :
	return local . get ( 'handler' , null )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	if host . is_finished_session ( ) :
		return _step_terminated ( )
	match step_cursor :
		STEP_TARGET_BEGIN :
			return _step_target_begin ( )
		STEP_NULLIFY_ASK :
			return _step_nullify_ask ( )
		STEP_NULLIFY_RETURN :
			return _step_nullify_return ( )
		STEP_TARGET_RESPONSE :
			return _step_target_response ( )
		STEP_RESPONSE_RESOLVE :
			return _step_response_resolve ( )
		STEP_TARGET_EFFECT :
			return _step_target_effect ( )
		STEP_EFFECT_RETURN :
			return _step_effect_return ( )
		STEP_TARGET_ADVANCE :
			return _step_target_advance ( )
		STEP_POOL_CHOICE :
			return _step_pool_choice ( )
		STEP_POOL_RESOLVE :
			return _step_pool_resolve ( )
		_ :
			done = true
			result_code = &'trick_resolved'
			return StepResultScript . make_ok ( )
func _step_terminated ( ) -> RefCounted :
	var scope : RefCounted = current_scope ( )
	if scope != null and scope . state == EffectScopeScript . State . OPEN :
		scope . state = EffectScopeScript . State . CANCELLED
	host . set_active_scope ( -1 )
	var cancelled : Array = [ ]
	for index in range ( target_cursor , target_seat_ids . size ( ) ) :
		cancelled . append ( int ( target_seat_ids [ index ] ) )
	if not cancelled . is_empty ( ) :
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : source_seat_id ,
			'action' : 'trick_targets_cancelled_after_finish' ,
			'card_id' : trick_card_id ( ) ,
			'cancelled_targets' : cancelled ,
			'reason' : 'game_finished_stop_remaining_effects' ,
		} )
	local [ 'cancelled_targets' ] = cancelled
	_finalize_pool ( 'game_finished_stop_remaining_effects' )
	done = true
	result_code = &'trick_cancelled_after_finish'
	return StepResultScript . make_ok ( )
func _finalize_pool ( reason : String ) -> void :
	var pool_id := current_pool_id ( )
	if pool_id <= 0 :
		return
	var move : RefCounted = host . finalize_transient_pool ( pool_id , StringName ( reason ) )
	if not move . ok :
		host . log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
			'seat_id' : source_seat_id ,
			'reason' : '专属池清池失败：%s' % move . message ,
			'error_code' : String ( move . error_code ) ,
			'pool_id' : pool_id ,
			'card_id' : trick_card_id ( ) ,
		} )
func _step_target_begin ( ) -> RefCounted :
	while target_cursor < target_seat_ids . size ( ) :
		var seat_id := int ( target_seat_ids [ target_cursor ] )
		var player : RefCounted = host . store . player ( seat_id )
		if player != null and player . alive :
			break
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : seat_id ,
			'action' : 'trick_target_skipped' ,
			'reason' : 'target_not_alive' ,
			'card_id' : trick_card_id ( ) ,
		} )
		target_cursor += 1
	if target_cursor >= target_seat_ids . size ( ) :
		_finalize_pool ( 'trick_targets_exhausted' )
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	var target_seat_id := int ( target_seat_ids [ target_cursor ] )
	if host . boqing . immune_indulgence ( host , target_seat_id , host . instance_definition_id ( trick_card_id ( ) ) ) :
		target_cursor += 1
		return StepResultScript . make_ok ( )
	if not local . get ( 'mingbai' , false ) and host . fairy . prevent ( host , target_seat_id , source_seat_id , 'card' , 'trick_target' ) :
		target_cursor += 1
		return StepResultScript . make_ok ( )
	var anchor_seat_id : int = _nullify_anchor_seat_id ( )
	var ask_order : Array = host . seat_ring_counter_clockwise ( anchor_seat_id )
	var scope : RefCounted = host . new_scope (
		frame_id , -1 , EffectScopeScript . Kind . TRICK_TARGET , trick_card_id ( ) ,
		source_seat_id , target_seat_id , anchor_seat_id , ask_order
	)
	if local . has ( 'virtual_definition_id' ) : scope . info [ 'virtual_definition_id' ] = str ( local . virtual_definition_id )
	if local . has ( 'forced_slash_target_seat_id' ) :
		scope . info [ 'forced_slash_target_seat_id' ] = int ( local [ 'forced_slash_target_seat_id' ] )
	local [ 'current_scope_id' ] = int ( scope . scope_id )
	local [ 'current_target_seat_id' ] = target_seat_id
	local [ 'effect_nullified' ] = false
	local [ 'response_made' ] = false
	local [ 'response_card_ids' ] = [ ]
	local [ 'response_required' ] = false
	local [ 'response_published' ] = false
	local [ 'effect_finished' ] = false
	local . erase ( 'handler' )
	local . erase ( 'effect_frame_id' )
	local . erase ( 'nullify_frame_id' )
	local . erase ( 'nullify_frame' )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : source_seat_id ,
		'action' : 'trick_target_begin' ,
		'card_id' : trick_card_id ( ) ,
		'target_seat_id' : target_seat_id ,
		'scope_id' : int ( scope . scope_id ) ,
		'anchor_seat_id' : anchor_seat_id ,
		'target_index' : target_cursor ,
		'target_count' : target_seat_ids . size ( ) ,
	} )
	step_cursor = STEP_NULLIFY_ASK
	return StepResultScript . make_ok ( )
func _nullify_anchor_seat_id ( ) -> int :
	var seat := int ( local . get ( 'anchor_seat_id' , source_seat_id ) )
	if seat < 0 :
		seat = source_seat_id
	return seat
func _step_nullify_ask ( ) -> RefCounted :
	if local . get ( 'mingbai' , false ) or local . get ( 'unrespondable' , false ) :
		var forced_scope : RefCounted = current_scope ( )
		if forced_scope != null : forced_scope . state = EffectScopeScript . State . RESOLVED
		step_cursor = STEP_TARGET_RESPONSE
		return StepResultScript . make_ok ( )
	var scope : RefCounted = current_scope ( )
	if scope == null :
		return StepResultScript . make_error ( &'NO_SCOPE' , '当前目标缺少效果作用域' )
	host . set_active_scope ( int ( scope . scope_id ) )
	var frame : RefCounted = NullifyFrameScript . new ( )
	frame . source_seat_id = source_seat_id
	frame . target_seat_ids = [ int ( local . get ( 'current_target_seat_id' , -1 ) ) ]
	frame . local [ 'scope_id' ] = int ( scope . scope_id )
	frame . local [ 'card_id' ] = trick_card_id ( )
	host . push_frame ( frame )
	local [ 'nullify_frame_id' ] = int ( frame . frame_id )
	local [ 'nullify_frame' ] = frame
	step_cursor = STEP_NULLIFY_RETURN
	return StepResultScript . make_ok ( )
func _step_nullify_return ( ) -> RefCounted :
	var frame : RefCounted = local . get ( 'nullify_frame' , null )
	if frame != null and not bool ( frame . done ) :
		return StepResultScript . make_ok ( )
	local . erase ( 'nullify_frame' )
	host . set_active_scope ( -1 )
	var scope : RefCounted = current_scope ( )
	if scope == null :
		return StepResultScript . make_error ( &'NO_SCOPE' , '无懈窗口返回后找不到作用域' )
	var nullified : bool = scope . nullified
	local [ 'effect_nullified' ] = nullified
	local [ 'nullify_result' ] = {
		'scope_id' : int ( scope . scope_id ) ,
		'nullified' : nullified ,
	}
	scope . state = EffectScopeScript . State . RESOLVED
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : source_seat_id ,
		'action' : 'trick_nullify_window_closed' ,
		'card_id' : trick_card_id ( ) ,
		'target_seat_id' : int ( local . get ( 'current_target_seat_id' , -1 ) ) ,
		'target_index' : target_cursor + 1 ,
		'target_count' : target_seat_ids . size ( ) ,
		'scope_id' : int ( scope . scope_id ) ,
		'nullified' : nullified ,
	} )
	if nullified :
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	if int ( local . get ( 'harvest_pool_id' , 0 ) ) > 0 :
		step_cursor = STEP_POOL_CHOICE
		return StepResultScript . make_ok ( )
	step_cursor = STEP_TARGET_RESPONSE
	return StepResultScript . make_ok ( )
func _step_target_response ( ) -> RefCounted :
	if bool ( local . get ( 'response_published' , false ) ) :
		var pending : RefCounted = host . pending_request ( )
		if pending != null and int ( pending . owner_frame_id ) == frame_id :
			return StepResultScript . make_input ( pending )
		local [ 'response_published' ] = false
	var seat_id := int ( local . get ( 'current_target_seat_id' , -1 ) )
	var target : RefCounted = host . store . player ( seat_id )
	if target == null or not target . alive :
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	var handler := _ensure_handler ( )
	if handler == null or handler . response_requirement ( ) == &'' :
		local [ 'response_required' ] = false
		step_cursor = STEP_TARGET_EFFECT
		return StepResultScript . make_ok ( )
	var need : StringName = handler . response_requirement ( )
	if local . get ( 'mingbai' , false ) or local . get ( 'unrespondable' , false ) :
		local [ 'handler_response_declined' ] = true
		step_cursor = STEP_TARGET_EFFECT
		return StepResultScript . make_ok ( )
	var candidates : Array = host . action_validator ( ) . response_card_candidates ( seat_id , need )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
	request . seat_id = seat_id
	request . card_candidates = candidates
	request . min_count = 1
	request . max_count = 1
	request . can_pass = true
	request . context = {
		'reason' : 'trick_target_response' ,
		'need' : String ( need ) ,
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : seat_id ,
		'card_id' : trick_card_id ( ) ,
		'scope_id' : int ( local . get ( 'current_scope_id' , -1 ) ) ,
	}
	host . publish_request ( self , request )
	local [ 'response_required' ] = true
	local [ 'response_published' ] = true
	local [ 'response_request_seq' ] = int ( request . seq )
	return StepResultScript . make_input ( request )
func _step_response_resolve ( ) -> RefCounted :
	var decision : Dictionary = local . get ( 'decision' , { } )
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	var seat_id := int ( local . get ( 'current_target_seat_id' , -1 ) )
	if not card_ids . is_empty ( ) :
		var response_id := int ( card_ids [ 0 ] )
		var handler := _ensure_handler ( )
		var need : StringName = handler . response_requirement ( )
		var context := {
			'need' : String ( need ) ,
			'against_card_id' : trick_card_id ( ) ,
			'source_seat_id' : source_seat_id ,
			'scope_id' : int ( local . get ( 'current_scope_id' , -1 ) ) ,
		}
		var move : RefCounted = host . play_card ( response_id , seat_id , &'card_play' , context )
		if not move . ok :
			return StepResultScript . make_error ( move . error_code , move . message )
		var discarded : RefCounted = host . send_to_discard (
			[ response_id ] , &'card_played_finished' , { 'seat_id' : seat_id }
		)
		if not discarded . ok :
			return StepResultScript . make_error ( discarded . error_code , discarded . message )
		context [ 'seat_id' ] = seat_id
		context [ 'card_id' ] = response_id
		context [ 'definition_id' ] = String ( host . store . card ( response_id ) . definition_id )
		host . log_event ( EventJournalScript . EVENT_CARD_RESPONDED , context )
	local [ 'response_made' ] = not card_ids . is_empty ( )
	local [ 'response_card_ids' ] = Array ( card_ids )
	local . erase ( 'decision' )
	if card_ids . is_empty ( ) :
		local [ 'handler_response_declined' ] = true
	else :
		local [ 'handler_response_made' ] = true
	step_cursor = STEP_TARGET_EFFECT
	return StepResultScript . make_ok ( )
func handle_decision ( decision_input : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var incoming_seq : int = int ( decision_input . get ( 'request_seq' , -1 ) )
	if step_cursor == STEP_POOL_CHOICE :
		var pool_seq : int = int ( local . get ( 'pool_choice_request_seq' , -2 ) )
		if incoming_seq != pool_seq :
			return StepResultScript . make_ok ( )
		local [ 'decision' ] = decision_input . duplicate ( true )
		step_cursor = STEP_POOL_RESOLVE
		return StepResultScript . make_ok ( )
	var current_seq : int = int ( local . get ( 'response_request_seq' , -2 ) )
	if incoming_seq != current_seq :
		return StepResultScript . make_ok ( )
	local [ 'decision' ] = decision_input . duplicate ( true )
	step_cursor = STEP_RESPONSE_RESOLVE
	return StepResultScript . make_ok ( )
func _step_target_effect ( ) -> RefCounted :
	var handler := _ensure_handler ( )
	if handler == null :
		return StepResultScript . make_error (
			&'EFFECT_NOT_REGISTERED' ,
			'牌「%s」（effect_id=%s）没有绑定的效果处理器（B 第 3 章 EffectRegistry）' % [
				String ( local . get ( 'definition_id' , '' ) ) ,
				String ( local . get ( 'effect_id' , '' ) ) ,
			]
		)
	var handler_ctx := current_handler ( )
	if handler . interactive ( ) and handler_ctx != null :
		if host . top_frame_is ( self ) :
			if bool ( handler_ctx . waiting ) :
				handler_ctx . waiting = false
		elif bool ( handler_ctx . waiting ) :
			return StepResultScript . make_ok ( )
	if handler . interactive ( ) and not host . top_frame_is ( self ) :
		return StepResultScript . make_ok ( )
	if handler . done :
		local [ 'effect_result' ] = handler . result . duplicate ( true )
		local [ 'effect_finished' ] = true
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	if bool ( local . get ( 'handler_response_declined' , false ) ) :
		local . erase ( 'handler_response_declined' )
		host . consume_pending_request ( )
		handler . on_response_declined ( )
	elif bool ( local . get ( 'handler_response_made' , false ) ) :
		local . erase ( 'handler_response_made' )
		host . consume_pending_request ( )
		handler . on_response_made ( Array ( local . get ( 'response_card_ids' , [ ] ) ) )
	if handler . done :
		local [ 'effect_result' ] = handler . result . duplicate ( true )
		local [ 'effect_finished' ] = true
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	if bool ( local . get ( 'effect_finished' , false ) ) :
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	if not handler . interactive ( ) :
		var depth_before : int = host . stack . depth ( )
		var outcome : Dictionary = handler . resolve ( _effect_context ( ) )
		if int ( local . get ( 'xianling_level' , 1 ) ) >= 2 and local . get ( 'virtual_definition_id' , '' ) == 'taoyuanjieyi' :
			host . fairy . note_bonus ( host , int ( local . get ( 'current_target_seat_id' , -1 ) ) , source_seat_id , int ( outcome . get ( 'amount' , 0 ) ) )
		local [ 'effect_result' ] = outcome . duplicate ( true )
		if not bool ( outcome . get ( 'ok' , true ) ) :
			return StepResultScript . make_error (
				&'EFFECT_FAILED' , str ( outcome . get ( 'error' , '牌效结算失败' ) )
			)
		local [ 'effect_finished' ] = true
		step_cursor = STEP_TARGET_ADVANCE
		if host . stack . depth ( ) > depth_before :
			return StepResultScript . make_ok ( )
		return StepResultScript . make_ok ( )
	var status : int = handler . step ( )
	if handler . error_code != &'' :
		return StepResultScript . make_error ( handler . error_code , handler . error_message )
	if status == 2 :
		return StepResultScript . make_error ( &'EFFECT_STEP_ERROR' , '牌效处理器返回错误' )
	if handler . done :
		local [ 'effect_result' ] = handler . result . duplicate ( true )
		local [ 'effect_finished' ] = true
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	return StepResultScript . make_ok ( )
func _step_effect_return ( ) -> RefCounted :
	var frame : RefCounted = host . stack . find ( int ( local . get ( 'effect_frame_id' , -1 ) ) )
	if frame != null and not frame . done :
		return StepResultScript . make_ok ( )
	var handler := current_handler ( )
	if handler != null :
		local [ 'effect_result' ] = handler . result . duplicate ( true )
	local [ 'effect_finished' ] = true
	step_cursor = STEP_TARGET_ADVANCE
	return StepResultScript . make_ok ( )
func _effect_context ( ) -> Dictionary :
	var context := {
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : int ( local . get ( 'current_target_seat_id' , -1 ) ) ,
		'card_id' : trick_card_id ( ) ,
		'scope_id' : int ( local . get ( 'current_scope_id' , -1 ) ) ,
		'frame_id' : frame_id ,
		'definition_id' : String ( local . get ( 'definition_id' , '' ) ) ,
		'mingbai' : bool ( local . get ( 'mingbai' , false ) ) ,
		'unrespondable' : bool ( local . get ( 'unrespondable' , false ) ) ,
	}
	if local . has ( 'forced_slash_target_seat_id' ) :
		context [ 'forced_slash_target_seat_id' ] = int ( local [ 'forced_slash_target_seat_id' ] )
	if local . has ( 'damage_attribute' ) :
		context [ 'attribute' ] = int ( local [ 'damage_attribute' ] )
	return context
func _ensure_handler ( ) -> RefCounted :
	if local . get ( 'handler' ) != null and int ( local . get ( 'handler_target_cursor' , -1 ) ) == target_cursor :
		return local [ 'handler' ]
	var instance : RefCounted = host . store . card ( trick_card_id ( ) )
	if instance == null and not local . has ( 'virtual_definition_id' ) :
		return null
	var definition_id : StringName = StringName ( local . get ( 'virtual_definition_id' , '' ) ) if instance == null else instance . definition_id
	var definition : RefCounted = host . catalog . definition ( definition_id )
	if definition == null :
		return null
	local [ 'definition_id' ] = String ( definition_id )
	local [ 'effect_id' ] = String ( definition . effect_id )
	local [ 'damage_attribute' ] = int ( definition . damage_attribute )
	if definition . effect_id == &'' :
		return null
	var handler : RefCounted = host . effect_registry ( ) . create_handler (
		definition . effect_id , host , _effect_context ( )
	)
	if handler == null :
		return null
	local [ 'handler' ] = handler
	local [ 'handler_target_cursor' ] = target_cursor
	return handler
func current_pool_id ( ) -> int :
	return int ( local . get ( 'harvest_pool_id' , 0 ) )
func _step_pool_choice ( ) -> RefCounted :
	var pool_id := current_pool_id ( )
	if pool_id <= 0 :
		step_cursor = STEP_TARGET_RESPONSE
		return StepResultScript . make_ok ( )
	var seat_id := int ( local . get ( 'current_target_seat_id' , -1 ) )
	var target : RefCounted = host . store . player ( seat_id )
	if target == null or not target . alive :
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	if bool ( local . get ( 'pool_choice_published' , false ) ) :
		var pending : RefCounted = host . pending_request ( )
		if pending != null and int ( pending . owner_frame_id ) == frame_id :
			return StepResultScript . make_input ( pending )
		local [ 'pool_choice_published' ] = false
	var candidates : Array = host . pool_choice_candidates ( pool_id )
	if candidates . is_empty ( ) :
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : seat_id ,
			'action' : 'harvest_pool_empty_skip' ,
			'pool_id' : pool_id ,
			'card_id' : trick_card_id ( ) ,
			'target_seat_id' : seat_id ,
		} )
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
	request . seat_id = seat_id
	request . card_candidates = candidates
	request . min_count = 1
	request . max_count = 1
	request . can_pass = false
	request . context = {
		'reason' : 'harvest_choose' ,
		'pool_id' : pool_id ,
		'source_seat_id' : int ( local . get ( 'harvest_source_seat_id' , source_seat_id ) ) ,
		'target_seat_id' : seat_id ,
		'card_id' : trick_card_id ( ) ,
		'scope_id' : int ( local . get ( 'current_scope_id' , -1 ) ) ,
		'note' : '候选仅为本次剩余亮出池；允许选择非最小 ID（B 15.5 / F4-I01）' ,
	}
	host . publish_request ( self , request )
	local [ 'pool_choice_published' ] = true
	local [ 'pool_choice_request_seq' ] = int ( request . seq )
	return StepResultScript . make_input ( request )
func _step_pool_resolve ( ) -> RefCounted :
	var pool_id := current_pool_id ( )
	var seat_id := int ( local . get ( 'current_target_seat_id' , -1 ) )
	var decision : Dictionary = local . get ( 'decision' , { } )
	local . erase ( 'decision' )
	local [ 'pool_choice_published' ] = false
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	if card_ids . is_empty ( ) :
		step_cursor = STEP_TARGET_ADVANCE
		return StepResultScript . make_ok ( )
	var card_id := int ( card_ids [ 0 ] )
	var move : RefCounted = host . take_pool_card ( pool_id , card_id , seat_id , &'harvest_gain' )
	if not move . ok :
		var pool : RefCounted = host . transient_pool ( pool_id )
		return StepResultScript . make_error (
			&'HARVEST_TAKE_FAILED' ,
			'池取牌失败（候选与提交共用同一校验）：%s；池状态 %s' % [
				move . message ,
				pool . to_line ( ) if pool != null else '池不存在' ,
			]
		)
	if int ( local . get ( 'xianling_level' , 1 ) ) >= 2 and local . get ( 'virtual_definition_id' , '' ) == 'wugufengdeng' :
		host . fairy . note_bonus ( host , seat_id , source_seat_id , 1 )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'harvest_gained' ,
		'pool_id' : pool_id ,
		'gained_card_id' : card_id ,
		'card_id' : trick_card_id ( ) ,
		'target_seat_id' : seat_id ,
		'remaining' : Array ( host . transient_pool ( pool_id ) . remaining_card_ids ) if host . transient_pool ( pool_id ) != null else [ ] ,
	} )
	step_cursor = STEP_TARGET_ADVANCE
	return StepResultScript . make_ok ( )
func _step_target_advance ( ) -> RefCounted :
	host . set_active_scope ( -1 )
	var states : Array = local . get ( 'target_states' , [ ] )
	states . append ( {
		'target_seat_id' : int ( local . get ( 'current_target_seat_id' , -1 ) ) ,
		'scope_id' : int ( local . get ( 'current_scope_id' , -1 ) ) ,
		'nullified' : bool ( local . get ( 'effect_nullified' , false ) ) ,
		'response_made' : bool ( local . get ( 'response_made' , false ) ) ,
		'effect_result' : ( local . get ( 'effect_result' , { } ) as Dictionary ) . duplicate ( true ) ,
	} )
	local [ 'target_states' ] = states
	target_cursor += 1
	local . erase ( 'handler' )
	local . erase ( 'handler_target_cursor' )
	local . erase ( 'effect_frame_id' )
	local . erase ( 'nullify_frame_id' )
	local . erase ( 'nullify_frame' )
	step_cursor = STEP_TARGET_BEGIN
	return StepResultScript . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
	local [ 'response_published' ] = false
	local [ 'pool_choice_published' ] = false
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'card_id' : trick_card_id ( ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'target_cursor' : target_cursor ,
		'current_target_seat_id' : current_target_seat_id ( ) ,
		'current_scope_id' : int ( local . get ( 'current_scope_id' , -1 ) ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
