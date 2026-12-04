extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const TrickFrameScript = preload ( 'res://src/rules/settlement/trick_frame.gd' )
const EffectScopeScript = preload ( 'res://src/rules/settlement/effect_scope.gd' )
const STEP_BEGIN := 0
const STEP_WAIT := 1
const STEP_FINISH := 2
const STEP_DONE := 3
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
func kind_token ( ) -> String :
	return 'DELAYED_TRICK'
func step_name ( ) -> String :
	match step_cursor :
		STEP_BEGIN :
			return 'DELAYED_TRICK_BEGIN'
		STEP_WAIT :
			return 'DELAYED_TRICK_WAIT'
		STEP_FINISH :
			return 'DELAYED_TRICK_FINISH'
		_ :
			return 'DELAYED_TRICK_DONE'
func trick_card_id ( ) -> int :
	return int ( local . get ( 'card_id' , -1 ) )
func judged_seat_id ( ) -> int :
	return int ( local . get ( 'judged_seat_id' , -1 ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	if host . is_finished_session ( ) :
		done = true
		result_code = &'delayed_trick_cancelled_after_finish'
		return StepResultScript . make_ok ( )
	match step_cursor :
		STEP_BEGIN :
			return _step_begin ( )
		STEP_WAIT :
			return _step_wait ( )
		STEP_FINISH :
			return _step_finish ( )
		_ :
			done = true
			result_code = &'delayed_trick_resolved'
			return StepResultScript . make_ok ( )
func _step_begin ( ) -> RefCounted :
	var card_id := trick_card_id ( )
	var judged := judged_seat_id ( )
	var origin : int = host . effect_seat_id ( card_id )
	if origin < 0 :
		return StepResultScript . make_error (
			&'NO_EFFECT_ORIGIN' ,
			'延时锦囊实体 %d 缺少原始使用者锚点（B 14.1 要求初始化测试状态也提供该来源）' % card_id
		)
	var trick_frame : RefCounted = TrickFrameScript . new ( )
	trick_frame . source_seat_id = origin
	trick_frame . target_seat_ids = [ judged ]
	trick_frame . processing_card_ids = [ card_id ]
	trick_frame . local [ 'card_id' ] = card_id
	trick_frame . local [ 'targets' ] = [ judged ]
	trick_frame . local [ 'anchor_seat_id' ] = origin
	trick_frame . local [ 'judgment_context' ] = true
	host . push_frame ( trick_frame )
	local [ 'trick_frame_id' ] = int ( trick_frame . frame_id )
	local [ 'trick_frame' ] = trick_frame
	host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
		'frame_id' : trick_frame . frame_id ,
		'frame_kind' : trick_frame . kind_token ( ) ,
		'card_id' : card_id ,
		'targets' : [ judged ] ,
		'effect_origin_seat_id' : origin ,
		'depth_after' : host . stack . resolution_depth ( ) ,
	} )
	step_cursor = STEP_WAIT
	return StepResultScript . make_ok ( )
func _step_wait ( ) -> RefCounted :
	var trick_frame : RefCounted = local . get ( 'trick_frame' , null )
	if trick_frame != null and not bool ( trick_frame . done ) :
		return StepResultScript . make_ok ( )
	if trick_frame != null :
		local [ 'trick_target_states' ] = Array ( trick_frame . local . get ( 'target_states' , [ ] ) )
	local . erase ( 'trick_frame' )
	step_cursor = STEP_FINISH
	return StepResultScript . make_ok ( )
func _step_finish ( ) -> RefCounted :
	var card_id := trick_card_id ( )
	var instance : RefCounted = host . store . card ( card_id )
	var judged : RefCounted = host . store . player ( judged_seat_id ( ) )
	if instance != null and judged != null and instance . current_zone_id == judged . judgment_zone_id :
		host . send_to_discard ( [ card_id ] , &'delayed_trick_resolved' , {
			'seat_id' : judged_seat_id ( ) ,
			'trick_card_id' : card_id ,
		} )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : judged_seat_id ( ) ,
			'action' : 'delayed_trick_discarded' ,
			'card_id' : card_id ,
			'definition_id' : String ( instance . definition_id ) ,
		} )
	step_cursor = STEP_DONE
	return StepResultScript . make_ok ( )
func handle_decision ( _decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	return StepResultScript . make_error ( &'FRAME_REJECTS_DECISION' , '延时锦囊结算帧不接受答复' )
func on_request_overtaken ( ) -> void :
	pass
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'card_id' : trick_card_id ( ) ,
		'judged_seat_id' : judged_seat_id ( ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
