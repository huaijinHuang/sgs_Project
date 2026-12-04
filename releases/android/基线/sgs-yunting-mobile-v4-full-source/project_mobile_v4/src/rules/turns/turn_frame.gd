extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const PhaseFrameScript = preload ( 'res://src/rules/turns/phase_frame.gd' )
const PlayFrameScript = preload ( 'res://src/rules/turns/play_frame.gd' )
const DiscardFrameScript = preload ( 'res://src/rules/turns/discard_frame.gd' )
const PHASE_SEQUENCE := [
	F2Enums . Phase . PREPARE ,
	F2Enums . Phase . JUDGMENT ,
	F2Enums . Phase . DRAW ,
	F2Enums . Phase . PLAY ,
	F2Enums . Phase . DISCARD ,
	F2Enums . Phase . FINISH ,
]
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . TURN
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
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func step_name ( ) -> String :
	match step_cursor :
		0 :
			return 'TURN_BEGIN'
		1 :
			return 'TURN_PHASE'
		2 :
			return 'TURN_END'
		_ :
			return 'TURN_DONE'
func current_phase ( ) -> int :
	if target_cursor < 0 or target_cursor >= PHASE_SEQUENCE . size ( ) :
		return -1
	return PHASE_SEQUENCE [ target_cursor ]
func turn_seat_id ( ) -> int :
	return int ( local . get ( 'seat_id' , -1 ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var player : RefCounted = host . store . player ( turn_seat_id ( ) )
	if player == null or not player . alive :
		if player != null and not host . finished and host . state . victory == null :
			host . pending_next_turn_from_seat = turn_seat_id ( )
		done = true
		result_code = &'turn_skipped_dead'
		return StepResultScript . make_ok ( )
	match step_cursor :
		0 :
			return _step_begin ( player )
		1 :
			return _step_phase ( player )
		2 :
			return _step_end ( player )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_begin ( player : RefCounted ) -> RefCounted :
	if not bool ( local . get ( 'fairy_boundary_done' , false ) ) :
		local [ 'fairy_boundary_done' ] = true
		host . fairy . before_turn ( host , turn_seat_id ( ) )
		if not host . top_frame_is ( self ) : return StepResultScript . make_ok ( )
	if not local . get ( 'jiantian_before_done' , false ) :
		local [ 'jiantian_before_done' ] = true
		host . jiantian . boundary ( host , turn_seat_id ( ) , 'before_turn' )
		if not host . top_frame_is ( self ) : return StepResultScript . make_ok ( )
	host . state . turn . begin_turn ( turn_seat_id ( ) , int ( host . state . turn . turn_number ) + 1 )
	host . log_event ( EventJournalScript . EVENT_TURN_STARTED , {
		'seat_id' : turn_seat_id ( ) ,
		'turn_number' : int ( host . state . turn . turn_number ) ,
		'label' : String ( player . label ) ,
	} )
	if _consume_flipped_marker ( player ) :
		target_cursor = PHASE_SEQUENCE . size ( )
		step_cursor = 2
		return StepResultScript . make_ok ( )
	step_cursor = 1
	return StepResultScript . make_ok ( )
func _consume_flipped_marker ( player : RefCounted ) -> bool :
	if player == null or not player . has_flag ( F2Enums . StateFlag . FLIPPED ) :
		return false
	host . set_flipped ( turn_seat_id ( ) , false )
	local [ 'turn_skip_reason' ] = 'flipped'
	result_code = &'turn_skipped_flipped'
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : turn_seat_id ( ) ,
		'turn_number' : int ( host . state . turn . turn_number ) ,
		'action' : 'turn_skipped' ,
		'reason' : 'flipped' ,
		'skipped_phase' : -1 ,
		'skipped_phase_label' : '' ,
		'note' : '翻面：翻回正面并跳过本回合全部阶段，不产生任何阶段时机（A 2.11 / A 2.12 T5）' ,
	} )
	return true
func _step_phase ( player : RefCounted ) -> RefCounted :
	if target_cursor >= PHASE_SEQUENCE . size ( ) :
		step_cursor = 2
		return StepResultScript . make_ok ( )
	var phase : int = PHASE_SEQUENCE [ target_cursor ]
	if _phase_is_skip_marked ( player , phase ) :
		_clear_phase_skip_marker ( player , phase )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : turn_seat_id ( ) ,
			'turn_number' : int ( host . state . turn . turn_number ) ,
			'action' : 'phase_skipped' ,
			'reason' : 'phase_skipped' ,
			'skipped_phase' : phase ,
			'skipped_phase_label' : F2Enums . phase_label ( phase ) ,
			'skipped_phase_index' : target_cursor ,
		} )
		target_cursor += 1
		return StepResultScript . make_ok ( )
	var frame : RefCounted = null
	match phase :
		F2Enums . Phase . PLAY :
			frame = PlayFrameScript . new ( )
		F2Enums . Phase . DISCARD :
			frame = DiscardFrameScript . new ( )
		_ :
			frame = PhaseFrameScript . new ( )
			frame . kind = F2Enums . FrameKind . PHASE
			frame . local [ 'phase' ] = phase
			frame . local [ 'phase_index' ] = target_cursor
	var pushed : RefCounted = host . push_frame ( frame )
	pushed . local [ 'phase' ] = phase
	pushed . local [ 'phase_index' ] = target_cursor
	pushed . target_seat_ids = [ turn_seat_id ( ) ]
	host . state . turn . enter_phase ( phase , target_cursor )
	host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
		'frame_id' : pushed . frame_id ,
		'frame_kind' : pushed . kind_token ( ) ,
		'phase' : phase ,
		'depth_after' : host . stack . resolution_depth ( ) ,
	} )
	target_cursor += 1
	return StepResultScript . make_ok ( )
func _phase_is_skip_marked ( player : RefCounted , phase : int ) -> bool :
	if player == null :
		return false
	return bool ( host . phase_skipped ( turn_seat_id ( ) , phase ) )
func _clear_phase_skip_marker ( player : RefCounted , phase : int ) -> void :
	if player == null :
		return
	host . clear_skipped_phase ( turn_seat_id ( ) , phase )
func _step_end ( player : RefCounted ) -> RefCounted :
	if not local . get ( 'boqing_turn_end_done' , false ) :
		local [ 'boqing_turn_end_done' ] = true
		host . boqing . turn_end ( host , turn_seat_id ( ) )
		if not host . top_frame_is ( self ) : return StepResultScript . make_ok ( )
	if not local . get ( 'wuyong_turn_end_done' , false ) :
		local [ 'wuyong_turn_end_done' ] = true
		if host . fairy . has_skill ( host , turn_seat_id ( ) , 'yinren' ) or not host . zones . cards_in ( host . wuyong . wind_zone ( turn_seat_id ( ) ) ) . is_empty ( ) :
			host . wuyong . turn_end ( host , turn_seat_id ( ) )
			return StepResultScript . make_ok ( )
	if not local . get ( 'longgong_turn_end_done' , false ) :
		local [ 'longgong_turn_end_done' ] = true
		host . state . turn . enter_phase ( -1 , -1 )
		host . log_event ( EventJournalScript . EVENT_TURN_ENDED , { 'seat_id' : turn_seat_id ( ) , 'turn_number' : int ( host . state . turn . turn_number ) } )
		var seats : Array = [ turn_seat_id ( ) ] if host . longgong . has_skill ( host , turn_seat_id ( ) , 'benghuai' ) else [ ]
		if not seats . is_empty ( ) :
			host . longgong . push ( host , 'turn_end' , turn_seat_id ( ) , seats , { 'seats' : seats } )
			return StepResultScript . make_ok ( )
	if not local . get ( 'jiantian_after_done' , false ) :
		local [ 'jiantian_after_done' ] = true
		host . jiantian . boundary ( host , turn_seat_id ( ) , 'after_turn' )
		if not host . top_frame_is ( self ) : return StepResultScript . make_ok ( )
	host . state . turn . enter_phase ( -1 , -1 )
	host . pending_next_turn_from_seat = turn_seat_id ( )
	done = true
	if String ( local . get ( 'turn_skip_reason' , '' ) ) == 'flipped' :
		result_code = &'turn_skipped_flipped'
	else :
		result_code = &'turn_finished'
	return StepResultScript . make_ok ( )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	return StepResultScript . make_error ( &'FRAME_REJECTS_DECISION' , '回合帧不接受答复' )
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'seat_id' : turn_seat_id ( ) ,
		'phase_cursor' : target_cursor ,
		'current_phase' : current_phase ( ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
func on_request_overtaken ( ) -> void :
	pass
