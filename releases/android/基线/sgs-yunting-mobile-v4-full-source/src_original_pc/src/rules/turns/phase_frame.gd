extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const DelayedTrickFrameScript = preload ( 'res://src/rules/settlement/delayed_trick_frame.gd' )
const DEFAULT_DRAW_COUNT := 2
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . PHASE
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
			return 'PHASE_START'
		1 :
			return 'PHASE_DEFAULT_ACTION'
		2 :
			return 'PHASE_END'
		_ :
			return 'PHASE_DONE'
func phase ( ) -> int :
	return int ( local . get ( 'phase' , -1 ) )
func phase_seat_id ( ) -> int :
	return int ( host . state . turn . turn_seat_id )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		0 :
			host . log_event ( EventJournalScript . EVENT_PHASE_STARTED , {
				'seat_id' : phase_seat_id ( ) ,
				'phase_index' : int ( local . get ( 'phase_index' , -1 ) ) ,
				'phase' : phase ( ) ,
			} )
			step_cursor = 1
			return StepResultScript . make_ok ( )
		1 :
			return _step_default_action ( )
		2 :
			host . log_event ( EventJournalScript . EVENT_PHASE_ENDED , {
				'seat_id' : phase_seat_id ( ) ,
				'phase_index' : int ( local . get ( 'phase_index' , -1 ) ) ,
				'phase' : phase ( ) ,
			} )
			step_cursor = 3
			return StepResultScript . make_ok ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_default_action ( ) -> RefCounted :
	var seat_id := phase_seat_id ( )
	match phase ( ) :
		F2Enums . Phase . PREPARE :
			step_cursor = 2
			host . wuyong . prepare ( host , seat_id )
			if host . fairy . has_skill ( host , seat_id , 'fanghua' ) : host . fairy . push ( host , 'fanghua' , seat_id , [ seat_id ] )
			if host . longgong . sanqi_available ( host , seat_id ) : host . longgong . push ( host , 'sanqi' , seat_id , [ seat_id ] )
			return StepResultScript . make_ok ( )
		F2Enums . Phase . JUDGMENT :
			return _step_judgment_phase ( )
		F2Enums . Phase . DRAW :
			_draw_default_cards ( seat_id )
			step_cursor = 2
			return StepResultScript . make_ok ( )
		F2Enums . Phase . PLAY :
			step_cursor = 2
			return StepResultScript . make_ok ( )
		F2Enums . Phase . DISCARD :
			step_cursor = 2
			return StepResultScript . make_ok ( )
		F2Enums . Phase . FINISH :
			step_cursor = 2
			var player : RefCounted = host . store . player ( seat_id )
			if not player . hero_runtime . get ( 'bonus' , [ ] ) . is_empty ( ) : host . fairy . push ( host , 'bonus' , seat_id , [ seat_id ] )
			return StepResultScript . make_ok ( )
	step_cursor = 2
	return StepResultScript . make_ok ( )
func _step_judgment_phase ( ) -> RefCounted :
	var seat_id := phase_seat_id ( )
	var pending : RefCounted = host . stack . find ( int ( local . get ( 'pending_delayed_frame_id' , -1 ) ) )
	if pending != null and not pending . done :
		return StepResultScript . make_ok ( )
	var player : RefCounted = host . store . player ( seat_id )
	if player == null or not player . alive :
		step_cursor = 2
		return StepResultScript . make_ok ( )
	var zone : Array = host . zones . cards_in ( player . judgment_zone_id )
	if zone . is_empty ( ) :
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : seat_id ,
			'action' : 'judgment_phase_completed' ,
			'resolved_count' : int ( local . get ( 'judgment_resolved_count' , 0 ) ) ,
		} )
		step_cursor = 2
		return StepResultScript . make_ok ( )
	var card_id := int ( zone [ zone . size ( ) - 1 ] )
	var instance : RefCounted = host . store . card ( card_id )
	if instance == null :
		return StepResultScript . make_error ( &'UNKNOWN_CARD' , '判定区引用了不存在的实体牌 %d' % card_id )
	var definition : RefCounted = host . catalog . definition ( instance . definition_id )
	if definition == null or not definition . is_delayed_trick ( ) :
		return StepResultScript . make_error (
			&'NOT_DELAYED_TRICK' ,
			'判定区含非延时锦囊实体 %d（%s）：区域类型校验本应拒绝' % [
				card_id , String ( instance . definition_id ) ,
			]
		)
	local [ 'judgment_resolved_count' ] = int ( local . get ( 'judgment_resolved_count' , 0 ) ) + 1
	var delayed_frame : RefCounted = DelayedTrickFrameScript . new ( )
	delayed_frame . source_seat_id = seat_id
	delayed_frame . target_seat_ids = [ seat_id ]
	delayed_frame . processing_card_ids = [ card_id ]
	delayed_frame . local [ 'card_id' ] = card_id
	delayed_frame . local [ 'judged_seat_id' ] = seat_id
	host . push_frame ( delayed_frame )
	local [ 'pending_delayed_frame_id' ] = int ( delayed_frame . frame_id )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'judgment_phase_resolve_delayed_trick' ,
		'card_id' : card_id ,
		'definition_id' : String ( instance . definition_id ) ,
		'order' : 'lifo' ,
		'judgment_zone_size_before' : zone . size ( ) ,
	} )
	return StepResultScript . make_ok ( )
func _draw_default_cards ( seat_id : int ) -> void :
	var draw : RefCounted = host . zones . draw_cards ( seat_id , DEFAULT_DRAW_COUNT , &'phase_draw' )
	host . log_event ( EventJournalScript . EVENT_ON_DRAW , {
		'seat_id' : seat_id ,
		'requested' : DEFAULT_DRAW_COUNT ,
		'drawn' : draw . drawn_card_ids . size ( ) ,
		'card_ids' : Array ( draw . drawn_card_ids ) ,
		'reshuffle_count' : draw . reshuffle_count ,
		'empty_draw_count' : draw . empty_draw_count ,
	} )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	return StepResultScript . make_error ( &'FRAME_REJECTS_DECISION' , '阶段帧不接受答复' )
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'phase' : phase ( ) ,
		'phase_index' : int ( local . get ( 'phase_index' , -1 ) ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
func on_request_overtaken ( ) -> void :
	pass
