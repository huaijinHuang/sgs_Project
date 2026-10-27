extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_SCAN := 0
const STEP_DISPATCH := 1
const STEP_WAIT := 2
const STEP_RESUME := 3
const STEP_DONE := 4
const RESULT_DAMAGED := 'damaged'
const RESULT_SKIP_ORIGIN := 'skip_origin_target'
const RESULT_SKIP_DEAD := 'skip_dead'
const RESULT_SKIP_NOT_CHAINED := 'skip_not_chained'
const RESULT_SKIP_MISSING := 'skip_missing'
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . CHAIN_CONDUCTION
var parent_frame_id : int = -1
var step_cursor : int = STEP_SCAN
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
var _active_child_frame : RefCounted = null
func initialize ( p_host : RefCounted ) -> void :
	host = p_host
	if step_cursor == STEP_WAIT :
		var child_id := current_child_frame_id ( )
		var child : RefCounted = host . stack . find ( child_id ) if child_id >= 0 else null
		if child != null and not child . done :
			return
		step_cursor = STEP_RESUME
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func frame_type ( ) -> String :
	return 'CHAIN_CONDUCTION'
func frame_schema ( ) -> String :
	return 'CHAIN_CONDUCTION.v1'
func step_name ( ) -> String :
	match step_cursor :
		STEP_SCAN :
			return 'CHAIN_SCAN'
		STEP_DISPATCH :
			return 'CHAIN_DISPATCH'
		STEP_WAIT :
			return 'CHAIN_WAIT_CHILD'
		STEP_RESUME :
			return 'CHAIN_RESUME_CHILD'
		_ :
			return 'CHAIN_DONE'
func origin_frame_id ( ) -> int :
	return int ( local . get ( 'origin_frame_id' , -1 ) )
func origin_target_seat_id ( ) -> int :
	return int ( local . get ( 'origin_target_seat_id' , -1 ) )
func chain_source_seat_id ( ) -> int :
	return int ( local . get ( 'source_seat_id' , source_seat_id ) )
func attribute ( ) -> int :
	return int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NONE ) )
func chain_base_amount ( ) -> int :
	return int ( local . get ( 'chain_base_amount' , 0 ) )
func card_id ( ) -> int :
	return int ( local . get ( 'card_id' , -1 ) )
func anchor_seat_id ( ) -> int :
	return int ( local . get ( 'anchor_seat_id' , -1 ) )
func seat_ring ( ) -> Array :
	return Array ( local . get ( 'seat_ring' , [ ] ) )
func check_cursor ( ) -> int :
	return int ( local . get ( 'check_cursor' , 0 ) )
func checked_seat_ids ( ) -> Array :
	return Array ( local . get ( 'checked_seat_ids' , [ ] ) )
func completed_seat_ids ( ) -> Array :
	return Array ( local . get ( 'completed_seat_ids' , [ ] ) )
func skipped_seat_ids ( ) -> Array :
	return Array ( local . get ( 'skipped_seat_ids' , [ ] ) )
func current_child_frame_id ( ) -> int :
	return int ( local . get ( 'current_child_frame_id' , -1 ) )
func active_child_seat_id ( ) -> int :
	return int ( local . get ( 'active_child_seat_id' , -1 ) )
func active_child_frame ( ) -> RefCounted :
	if _active_child_frame != null :
		var found : RefCounted = host . stack . find ( int ( _active_child_frame . frame_id ) )
		if found != null and not found . done :
			return found
		_active_child_frame = null
		return null
	var child_id := current_child_frame_id ( )
	if child_id < 0 :
		return null
	var frame : RefCounted = host . stack . find ( child_id )
	if frame == null or frame . done :
		return null
	_active_child_frame = frame
	return frame
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	if host . is_finished_session ( ) :
		step_cursor = STEP_DONE
		local [ 'child_taken_over_by_victory' ] = true
		return StepResultScript . make_ok ( )
	match step_cursor :
		STEP_SCAN :
			return _step_scan ( )
		STEP_DISPATCH :
			return _step_dispatch ( )
		STEP_WAIT :
			return _step_wait ( )
		STEP_RESUME :
			return _step_resume ( )
		_ :
			return _step_done ( )
func _step_scan ( ) -> RefCounted :
	var ring := seat_ring ( )
	var cursor := check_cursor ( )
	if cursor >= ring . size ( ) :
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	var seat_id := int ( ring [ cursor ] )
	local [ 'current_result' ] = ''
	local [ 'current_result_seat_id' ] = seat_id
	local [ 'current_result_ring_index' ] = cursor
	if seat_id == origin_target_seat_id ( ) :
		_record_check ( seat_id , cursor , RESULT_SKIP_ORIGIN )
		local [ 'check_cursor' ] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript . make_ok ( )
	var player : RefCounted = host . store . player ( seat_id )
	if player == null :
		_record_check ( seat_id , cursor , RESULT_SKIP_MISSING )
		local [ 'check_cursor' ] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript . make_ok ( )
	if not player . alive :
		_record_check ( seat_id , cursor , RESULT_SKIP_DEAD )
		local [ 'check_cursor' ] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript . make_ok ( )
	if not player . has_flag ( F2Enums . StateFlag . CHAINED ) :
		_record_check ( seat_id , cursor , RESULT_SKIP_NOT_CHAINED )
		local [ 'check_cursor' ] = cursor + 1
		step_cursor = STEP_SCAN
		return StepResultScript . make_ok ( )
	step_cursor = STEP_DISPATCH
	return StepResultScript . make_ok ( )
func _step_dispatch ( ) -> RefCounted :
	var seat_id := int ( local . get ( 'current_result_seat_id' , -1 ) )
	if seat_id < 0 :
		return StepResultScript . make_error ( &'CHAIN_DISPATCH_NO_SEAT' , '传导调度缺少待分派席位' )
	var child : RefCounted = host . push_chain_damage_frame (
		frame_id , chain_source_seat_id ( ) , seat_id , chain_base_amount ( ) , attribute ( ) ,
		card_id ( ) , origin_target_seat_id ( )
	)
	_active_child_frame = child
	local [ 'current_child_frame_id' ] = int ( child . frame_id )
	local [ 'active_child_seat_id' ] = seat_id
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'chain_child_dispatched' ,
		'scheduler_frame_id' : frame_id ,
		'child_frame_id' : int ( child . frame_id ) ,
		'ring_index' : int ( local . get ( 'current_result_ring_index' , -1 ) ) ,
		'source_seat_id' : chain_source_seat_id ( ) ,
		'attribute' : attribute ( ) ,
		'chain_base_amount' : chain_base_amount ( ) ,
	} )
	step_cursor = STEP_WAIT
	return StepResultScript . make_ok ( )
func _step_wait ( ) -> RefCounted :
	var child_id := current_child_frame_id ( )
	if child_id >= 0 :
		var child : RefCounted = host . stack . find ( child_id )
		if child != null and not child . done :
			return StepResultScript . make_ok ( )
	step_cursor = STEP_RESUME
	return StepResultScript . make_ok ( )
func _step_resume ( ) -> RefCounted :
	var seat_id := int ( local . get ( 'active_child_seat_id' , -1 ) )
	var child_id := current_child_frame_id ( )
	if seat_id >= 0 :
		local [ 'completed_seat_ids' ] = _append_unique ( completed_seat_ids ( ) , seat_id )
		local [ 'checked_seat_ids' ] = _append_unique ( checked_seat_ids ( ) , seat_id )
		_record_completion ( seat_id , child_id )
	local [ 'current_child_frame_id' ] = -1
	local [ 'active_child_seat_id' ] = -1
	local [ 'current_result' ] = ''
	_active_child_frame = null
	local [ 'check_cursor' ] = check_cursor ( ) + 1
	step_cursor = STEP_SCAN
	return StepResultScript . make_ok ( )
func _step_done ( ) -> RefCounted :
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : origin_target_seat_id ( ) ,
		'action' : 'chain_conduction_closed' ,
		'scheduler_frame_id' : frame_id ,
		'origin_frame_id' : origin_frame_id ( ) ,
		'anchor_seat_id' : anchor_seat_id ( ) ,
		'planned_seat_ids' : Array ( local . get ( 'planned_seat_ids' , [ ] ) ) ,
		'checked_seat_ids' : checked_seat_ids ( ) ,
		'completed_seat_ids' : completed_seat_ids ( ) ,
		'skipped_seat_ids' : skipped_seat_ids ( ) ,
		'note' : '只记录真实提交进度；跳过者不计为受到伤害（B v1.3.3 15.3 进度与事件）' ,
	} )
	result_code = &'chain_conduction_closed'
	done = true
	return StepResultScript . make_ok ( )
func _record_check ( seat_id : int , ring_index : int , result : String ) -> void :
	var skipped : Array = skipped_seat_ids ( )
	skipped . append ( seat_id )
	local [ 'skipped_seat_ids' ] = skipped
	local [ 'current_result' ] = result
	local [ 'checked_seat_ids' ] = _append_unique ( checked_seat_ids ( ) , seat_id )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'chain_seat_checked' ,
		'result' : result ,
		'ring_index' : ring_index ,
		'scheduler_frame_id' : frame_id ,
		'anchor_seat_id' : anchor_seat_id ( ) ,
		'origin_target_seat_id' : origin_target_seat_id ( ) ,
		'checked_count_after' : Array ( local [ 'checked_seat_ids' ] ) . size ( ) ,
	} )
func _record_completion ( seat_id : int , child_id : int ) -> void :
	var applied := -1
	var prevented := false
	var captured := bool ( local . get ( 'child_result_captured' , false ) )
	if captured :
		applied = int ( local . get ( 'child_applied_amount' , -1 ) )
		prevented = bool ( local . get ( 'child_prevented' , false ) )
	else :
		var child : RefCounted = host . stack . find ( child_id ) if child_id >= 0 else null
		if child != null :
			applied = int ( child . local . get ( 'applied_amount' , -1 ) )
			prevented = bool ( child . local . get ( 'prevented' , false ) )
			captured = true
	var ring_index := int ( local . get ( 'current_result_ring_index' , -1 ) )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'chain_child_completed' ,
		'scheduler_frame_id' : frame_id ,
		'child_frame_id' : child_id ,
		'applied_amount' : applied ,
		'prevented' : prevented ,
		'result_captured' : captured ,
		'ring_index' : ring_index ,
	} )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'chain_seat_checked' ,
		'result' : RESULT_DAMAGED ,
		'ring_index' : ring_index ,
		'scheduler_frame_id' : frame_id ,
		'anchor_seat_id' : anchor_seat_id ( ) ,
		'origin_target_seat_id' : origin_target_seat_id ( ) ,
		'applied_amount' : applied ,
		'prevented' : prevented ,
		'checked_count_after' : checked_seat_ids ( ) . size ( ) ,
	} )
func _append_unique ( values : Array , value : int ) -> Array :
	var result : Array = Array ( values )
	if not result . has ( value ) :
		result . append ( value )
	return result
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	return StepResultScript . make_error ( &'FRAME_REJECTS_DECISION' , '传导调度帧不接受答复' )
func collect_context_problems ( p_seat_count : int ) -> PackedStringArray :
	var problems := PackedStringArray ( )
	var ring := seat_ring ( )
	var anchor := anchor_seat_id ( )
	var seat_ids : Array = [ ]
	for value in host . state . seat_id_list ( ) :
		seat_ids . append ( int ( value ) )
	if anchor < 0 or not seat_ids . has ( anchor ) :
		problems . append ( '传导调度帧 %d 的回合锚点非法：%d（合法席位 %s）' % [
			frame_id , anchor , str ( seat_ids ) ,
		] )
	if ring . is_empty ( ) :
		problems . append ( '传导调度帧 %d 的检查环为空' % frame_id )
	if p_seat_count > 0 and ring . size ( ) != p_seat_count :
		problems . append ( '传导调度帧 %d 的检查环长度 %d 与席位数 %d 不一致' % [
			frame_id , ring . size ( ) , p_seat_count ,
		] )
	var seen := { }
	for value in ring :
		var seat_id := int ( value )
		if not seat_ids . has ( seat_id ) :
			problems . append ( '传导调度帧 %d 的检查环含非法席位：%d（合法席位 %s）' % [
				frame_id , seat_id , str ( seat_ids ) ,
			] )
		if seen . has ( seat_id ) :
			problems . append ( '传导调度帧 %d 的检查环含重复席位：%d' % [ frame_id , seat_id ] )
		seen [ seat_id ] = true
	if not ring . is_empty ( ) and anchor >= 0 and seat_ids . has ( anchor ) and not seen . has ( anchor ) :
		problems . append ( '传导调度帧 %d 的检查环不含回合锚点 %d（必须含起点本人）' % [ frame_id , anchor ] )
	var cursor := check_cursor ( )
	if cursor < 0 or cursor > ring . size ( ) :
		problems . append ( '传导调度帧 %d 的检查游标越界：%d（环长 %d）' % [
			frame_id , cursor , ring . size ( ) ,
		] )
	var completed_seen := { }
	for value in completed_seat_ids ( ) :
		var seat_id := int ( value )
		if completed_seen . has ( seat_id ) :
			problems . append ( '传导调度帧 %d 的完成序列含重复席位：%d' % [ frame_id , seat_id ] )
		completed_seen [ seat_id ] = true
		if not seen . has ( seat_id ) :
			problems . append ( '传导调度帧 %d 的完成席位 %d 不在检查环内' % [ frame_id , seat_id ] )
	var checked_seen := { }
	for value in checked_seat_ids ( ) :
		var seat_id := int ( value )
		if checked_seen . has ( seat_id ) :
			problems . append ( '传导调度帧 %d 的已检查序列含重复席位：%d' % [ frame_id , seat_id ] )
		checked_seen [ seat_id ] = true
		if not seen . has ( seat_id ) :
			problems . append ( '传导调度帧 %d 的已检查席位 %d 不在检查环内' % [ frame_id , seat_id ] )
	if checked_seat_ids ( ) . size ( ) > cursor :
		problems . append ( '传导调度帧 %d 的已检查席位数 %d 超过检查游标 %d' % [
			frame_id , checked_seat_ids ( ) . size ( ) , cursor ,
		] )
	var base := chain_base_amount ( )
	if base < 0 :
		problems . append ( '传导调度帧 %d 的固定基数为负：%d' % [ frame_id , base ] )
	var attr := attribute ( )
	if attr != CardEnums . DamageAttribute . FIRE and attr != CardEnums . DamageAttribute . THUNDER :
		problems . append ( '传导调度帧 %d 的传导属性非法：%d（只允许火／雷）' % [ frame_id , attr ] )
	var child_id := current_child_frame_id ( )
	if child_id < 0 and active_child_seat_id ( ) >= 0 :
		problems . append ( '传导调度帧 %d 记录了活动子帧席位 %d 但没有活动子帧 ID' % [
			frame_id , active_child_seat_id ( ) ,
		] )
	if child_id >= 0 and active_child_seat_id ( ) < 0 :
		problems . append ( '传导调度帧 %d 记录了活动子帧 %d 但没有活动子帧席位' % [
			frame_id , child_id ,
		] )
	if child_id >= 0 and not seen . has ( active_child_seat_id ( ) ) :
		problems . append ( '传导调度帧 %d 的活动子帧席位 %d 不在检查环内' % [
			frame_id , active_child_seat_id ( ) ,
		] )
	var checked : Array = checked_seat_ids ( )
	if checked . size ( ) != cursor :
		problems . append (
			'传导调度帧 %d 的真实已检查进度 %d 与检查游标 %d 不一致（游标必须等于真实已提交前缀长度）'
			% [ frame_id , checked . size ( ) , cursor ]
		)
	elif cursor > ring . size ( ) :
		pass
	else :
		for index in range ( checked . size ( ) ) :
			if int ( checked [ index ] ) != int ( ring [ index ] ) :
				problems . append (
					'传导调度帧 %d 的已检查序列与检查环前缀不一致：下标 %d 应为席位 %d，实为 %d'
					% [ frame_id , index , int ( ring [ index ] ) , int ( checked [ index ] ) ]
				)
				break
	var checked_prefix := { }
	for index in range ( mini ( checked . size ( ) , ring . size ( ) ) ) :
		checked_prefix [ int ( checked [ index ] ) ] = true
	for value in completed_seat_ids ( ) :
		if not checked_prefix . has ( int ( value ) ) :
			problems . append ( '传导调度帧 %d 的完成席位 %d 不在真实已检查前缀内（进度不一致）' % [
				frame_id , int ( value ) ,
			] )
	for value in skipped_seat_ids ( ) :
		if not checked_prefix . has ( int ( value ) ) :
			problems . append ( '传导调度帧 %d 的跳过席位 %d 不在真实已检查前缀内（进度不一致）' % [
				frame_id , int ( value ) ,
			] )
	if child_id >= 0 :
		if step_cursor != STEP_WAIT :
			problems . append ( '传导调度帧 %d 记录了活动子帧 %d 但调度步骤为 %d，应处于等待子帧（%d）' % [
				frame_id , child_id , step_cursor , STEP_WAIT ,
			] )
		if cursor < 0 or cursor >= ring . size ( ) :
			problems . append ( '传导调度帧 %d 记录了活动子帧 %d 但检查游标 %d 不在检查环内（环长 %d）' % [
				frame_id , child_id , cursor , ring . size ( ) ,
			] )
		elif int ( ring [ cursor ] ) != active_child_seat_id ( ) :
			problems . append ( '传导调度帧 %d 的检查游标 %d 指向席位 %d，与活动子帧席位 %d 不一致' % [
				frame_id , cursor , int ( ring [ cursor ] ) , active_child_seat_id ( ) ,
			] )
		var dispatch_index := int ( local . get ( 'current_result_ring_index' , -1 ) )
		if dispatch_index != cursor :
			problems . append ( '传导调度帧 %d 的分派环索引 %d 与检查游标 %d 不一致' % [
				frame_id , dispatch_index , cursor ,
			] )
	elif step_cursor == STEP_WAIT :
		problems . append ( '传导调度帧 %d 处于等待子帧步骤但没有活动子帧 ID' % frame_id )
	return problems
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'frame_type' : frame_type ( ) ,
		'frame_schema' : frame_schema ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'origin_frame_id' : origin_frame_id ( ) ,
		'origin_target_seat_id' : origin_target_seat_id ( ) ,
		'chain_source_seat_id' : chain_source_seat_id ( ) ,
		'attribute' : attribute ( ) ,
		'chain_base_amount' : chain_base_amount ( ) ,
		'card_id' : card_id ( ) ,
		'anchor_seat_id' : anchor_seat_id ( ) ,
		'seat_ring' : seat_ring ( ) ,
		'check_cursor' : check_cursor ( ) ,
		'planned_seat_ids' : Array ( local . get ( 'planned_seat_ids' , [ ] ) ) ,
		'checked_seat_ids' : checked_seat_ids ( ) ,
		'completed_seat_ids' : completed_seat_ids ( ) ,
		'skipped_seat_ids' : skipped_seat_ids ( ) ,
		'current_child_frame_id' : current_child_frame_id ( ) ,
		'active_child_seat_id' : active_child_seat_id ( ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
func on_request_overtaken ( ) -> void :
	pass
