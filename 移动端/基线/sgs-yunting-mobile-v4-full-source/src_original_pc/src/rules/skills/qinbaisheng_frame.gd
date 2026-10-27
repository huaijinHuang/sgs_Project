extends RefCounted
const Enums = preload ( 'res://src/data/f2_enums.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
const Result = preload ( 'res://src/rules/settlement/step_result.gd' )
var frame_id : int = -1
var kind : int = Enums . FrameKind . EFFECT_CHOICE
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
var _host_ref : WeakRef
var host : RefCounted :
	get : return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) : _host_ref = weakref ( value ) if value != null else null
func initialize ( value : RefCounted ) -> void :
	host = value
func kind_token ( ) -> String :
	return 'QINBAISHENG'
func step_name ( ) -> String :
	return 'QINBAISHENG_%s_%d' % [ local . get ( 'operation' , '' ) , step_cursor ]
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	local [ 'decision' ] = decision . duplicate ( true )
	return Result . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
func cursor_state ( ) -> Dictionary :
	return { 'frame_id' : frame_id , 'kind' : kind_token ( ) , 'step_cursor' : step_cursor , 'target_cursor' : target_cursor , 'local' : local . duplicate ( true ) , 'done' : done }
func _finish ( ) -> RefCounted :
	done = true
	result_code = &'qinbaisheng_finished'
	return Result . make_ok ( )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	if host . is_finished_session ( ) : return _finish ( )
	match str ( local . get ( 'operation' , '' ) ) :
		'hunya' : return _hunya ( )
		'quanjian' : return _quanjian ( )
		'tongfeng' : return _tongfeng ( )
	return Result . make_error ( &'UNKNOWN_QINBAISHENG_OPERATION' , '未知秦百胜技能结算' )
func _hunya ( ) -> RefCounted :
	if not host . fairy . has_skill ( host , source_seat_id , 'hunya' ) : return _finish ( )
	var player : RefCounted = host . store . player ( source_seat_id )
	var ids : Array = host . jiantian . discard_candidates ( host , host . zones . cards_in ( player . hand_zone_id ) )
	if ids . is_empty ( ) : return _finish ( )
	if not local . has ( 'decision' ) :
		var request : RefCounted = host . make_choice_for_frame ( self )
		request . seat_id = source_seat_id
		request . kind = Enums . ChoiceKind . CHOOSE_CARDS
		request . card_candidates = ids
		request . min_count = 1
		request . max_count = ids . size ( )
		request . can_pass = true
		request . context = { 'reason' : 'qinbaisheng_hunya' }
		host . publish_request ( self , request )
		return Result . make_input ( request )
	var answer : Dictionary = local . decision
	local . erase ( 'decision' )
	var chosen : Array = answer . get ( 'card_ids' , [ ] )
	if chosen . is_empty ( ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'hunya' ) : return _finish ( )
	var move : RefCounted = host . zones . move_cards ( host . make_move_request ( player . hand_zone_id , Zones . DISCARD_PILE , chosen , &'hunya' , { 'seat_id' : source_seat_id } ) )
	if not move . ok : return Result . make_error ( move . error_code , move . message )
	player . hero_runtime . hunya_remaining = move . moved_card_ids . size ( )
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'action' : 'hunya_activated' , 'count' : move . moved_card_ids . size ( ) , 'remaining' : player . hero_runtime . hunya_remaining } )
	return _finish ( )
func _quanjian ( ) -> RefCounted :
	if not host . fairy . has_skill ( host , source_seat_id , 'quanjian' ) : return _finish ( )
	var player : RefCounted = host . store . player ( source_seat_id )
	if step_cursor == 0 :
		if player . hero_runtime . quanjian_used : return _finish ( )
		var candidates : Array = host . qinbaisheng . targets ( host , source_seat_id )
		if candidates . is_empty ( ) : return _finish ( )
		if not local . has ( 'decision' ) :
			var request : RefCounted = host . make_choice_for_frame ( self )
			request . seat_id = source_seat_id
			request . kind = Enums . ChoiceKind . CHOOSE_TARGETS
			request . target_candidates = candidates
			request . min_targets = 1
			request . max_targets = 1
			request . can_pass = true
			request . context = { 'reason' : 'qinbaisheng_quanjian' , 'health_cost' : maxi ( 0 , player . health - 1 ) }
			host . publish_request ( self , request )
			return Result . make_input ( request )
		var answer : Dictionary = local . decision
		local . erase ( 'decision' )
		var chosen : Array = answer . get ( 'targets' , [ ] )
		if chosen . is_empty ( ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'quanjian' ) : return _finish ( )
		target_seat_ids = chosen . duplicate ( )
		player . hero_runtime . quanjian_used = true
		local [ 'hits' ] = 0
		step_cursor = 1
		var amount := maxi ( 0 , player . health - 1 )
		host . longgong . push ( host , 'lose_hp' , source_seat_id , [ source_seat_id ] , { 'amount' : amount , 'cause' : 'quanjian' } )
		host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'target_seat_id' : int ( chosen [ 0 ] ) , 'action' : 'quanjian_activated' , 'count' : 5 } )
		return Result . make_ok ( )
	var target : RefCounted = host . store . player ( int ( target_seat_ids [ 0 ] ) )
	if target == null or not target . alive or target_cursor >= 5 : return _finish ( )
	target_cursor += 1
	host . log_event ( &'CARD_RESPONDED' , { 'seat_id' : source_seat_id , 'source_seat_id' : source_seat_id , 'card_id' : -1 , 'definition_id' : 'sha' , 'virtual' : true , 'skill_id' : 'quanjian' , 'targets' : target_seat_ids . duplicate ( ) , 'slash_index' : target_cursor , 'context' : 'quanjian' } )
	host . new_slash_frame ( source_seat_id , target_seat_ids , -1 , { 'definition_id' : 'sha' , 'cause' : 'quanjian' , 'quanjian_frame_id' : frame_id , 'quanjian_bonus' : int ( local . hits ) , 'played_slash' : true } )
	return Result . make_ok ( )
func _tongfeng ( ) -> RefCounted :
	var killer := int ( local . get ( 'killer' , -1 ) )
	var player : RefCounted = host . store . player ( killer )
	if player == null or not player . alive : return _finish ( )
	if step_cursor == 0 :
		step_cursor = 1
		if host . fairy . prevent ( host , killer , source_seat_id , 'skill' , 'tongfeng' ) : return _finish ( )
		var amount := maxi ( 0 , player . health - 1 )
		var before : int = player . health
		host . apply_health_loss ( killer , amount )
		host . log_event ( &'HEALTH_LOST' , { 'seat_id' : killer , 'source_seat_id' : -1 , 'amount' : amount , 'health_before' : before , 'health_after' : player . health , 'cause' : 'tongfeng' } )
		host . longgong . add_shang ( host , killer , amount )
		return Result . make_ok ( )
	host . set_flipped ( killer , not player . has_flag ( Enums . StateFlag . FLIPPED ) )
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : killer , 'source_seat_id' : source_seat_id , 'action' : 'tongfeng_resolved' , 'health_after' : player . health , 'flipped' : player . has_flag ( Enums . StateFlag . FLIPPED ) } )
	return _finish ( )
