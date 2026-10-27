extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_VERIFY := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_FINISH := 3
const STEP_DONE := 4
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . CARD_USE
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
	return 'VISION'
func step_name ( ) -> String :
	match step_cursor :
		STEP_VERIFY :
			return 'VISION_VERIFY'
		STEP_ASK :
			return 'VISION_ASK_CARDS'
		STEP_RESOLVE :
			return 'VISION_RESOLVE'
		STEP_FINISH :
			return 'VISION_FINISH'
		_ :
			return 'VISION_DONE'
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	if host . is_finished_session ( ) :
		done = true
		result_code = &'vision_cancelled_after_finish'
		return StepResultScript . make_ok ( )
	match step_cursor :
		STEP_VERIFY :
			return _step_verify ( )
		STEP_ASK :
			return _step_ask ( )
		STEP_RESOLVE :
			return _step_resolve ( )
		STEP_FINISH :
			return _step_finish ( )
		_ :
			done = true
			result_code = &'vision_finished'
			return StepResultScript . make_ok ( )
func _step_verify ( ) -> RefCounted :
	if host . rules_query ( ) . weapon_definition_id ( source_seat_id ) != &'zhangbashemao' :
		return StepResultScript . make_error (
			&'VISION_NOT_AVAILABLE' , '未装备丈八蛇矛，不能把两张手牌当杀使用（A 3.5.1）'
		)
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null or not player . alive :
		return StepResultScript . make_error ( &'NO_ACTOR' , '视为技的使用者不存在或已阵亡' )
	var problem : String = host . action_validator ( ) . validate_vision_slash (
		source_seat_id , target_seat_ids
	)
	if problem != '' :
		return StepResultScript . make_error ( &'ILLEGAL_VISION_SLASH' , problem )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : source_seat_id ,
		'action' : 'vision_slash_declared' ,
		'targets' : Array ( target_seat_ids ) ,
		'weapon' : 'zhangbashemao' ,
	} )
	step_cursor = STEP_ASK
	return StepResultScript . make_ok ( )
func _step_ask ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	var candidates : Array = host . zones . cards_in ( player . hand_zone_id )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
	request . seat_id = source_seat_id
	request . card_candidates = candidates
	request . min_count = 2
	request . max_count = 2
	request . can_pass = false
	request . context = {
		'reason' : 'vision_slash_cards' ,
		'weapon' : 'zhangbashemao' ,
		'targets' : Array ( target_seat_ids ) ,
		'note' : '把两张手牌当一张杀使用（A 3.5.1 视为技）' ,
	}
	host . publish_request ( self , request )
	local [ 'ask_seq' ] = int ( request . seq )
	step_cursor = STEP_RESOLVE
	return StepResultScript . make_input ( request )
func _step_resolve ( ) -> RefCounted :
	var decision : Dictionary = local . get ( 'decision' , { } )
	local . erase ( 'decision' )
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	if card_ids . size ( ) != 2 :
		return StepResultScript . make_error (
			&'VISION_CARDS_INVALID' , '视为技必须恰好提交两张手牌，收到 %d 张' % card_ids . size ( )
		)
	var player : RefCounted = host . store . player ( source_seat_id )
	var hand : Array = host . zones . cards_in ( player . hand_zone_id )
	for value in card_ids :
		if not hand . has ( int ( value ) ) :
			return StepResultScript . make_error (
				&'VISION_CARD_NOT_IN_HAND' , '牌 %d 不在使用者手牌区' % int ( value )
			)
	var move : RefCounted = host . zones . move_cards ( host . make_move_request (
		player . hand_zone_id , host . zone_processing ( ) , card_ids , &'vision_slash' ,
		{ 'seat_id' : source_seat_id , 'frame_id' : frame_id , 'vision' : 'zhangbashemao' }
	) )
	if not move . ok :
		return StepResultScript . make_error ( move . error_code , move . message )
	processing_card_ids = [ ]
	for value in move . moved_card_ids :
		processing_card_ids . append ( int ( value ) )
	host . note_slash_used ( )
	host . log_event ( EventJournalScript . EVENT_CARD_USED , {
		'seat_id' : source_seat_id ,
		'card_id' : -1 ,
		'definition_id' : 'sha' ,
		'targets' : Array ( target_seat_ids ) ,
		'vision_weapon' : 'zhangbashemao' ,
		'source_card_ids' : card_ids ,
		'frame_step' : 'vision_declared' ,
	} )
	host . consume_pending_request ( )
	host . new_slash_frame ( source_seat_id , Array ( target_seat_ids ) , -1 , {
		'definition_id' : 'sha' ,
		'cause' : 'vision_slash' ,
		'unrespondable' : host . qinbaisheng . consume_use ( host , source_seat_id ) ,
	} )
	step_cursor = STEP_FINISH
	host . boqing . used_slash ( host , source_seat_id )
	return StepResultScript . make_ok ( )
func _step_finish ( ) -> RefCounted :
	if not host . top_frame_is ( self ) :
		return StepResultScript . make_ok ( )
	if not processing_card_ids . is_empty ( ) :
		host . send_to_discard ( processing_card_ids , &'vision_slash_finished' , {
			'seat_id' : source_seat_id ,
		} )
		processing_card_ids = [ ]
	step_cursor = STEP_DONE
	return StepResultScript . make_ok ( )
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
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
