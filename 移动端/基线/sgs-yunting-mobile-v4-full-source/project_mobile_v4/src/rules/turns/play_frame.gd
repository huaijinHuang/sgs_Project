extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const CardUseFrameScript = preload ( 'res://src/rules/settlement/card_use_frame.gd' )
const RecastFrameScript = preload ( 'res://src/rules/settlement/recast_frame.gd' )
const VisionFrameScript = preload ( 'res://src/rules/settlement/vision_frame.gd' )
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
	return F2Enums . frame_kind_token ( F2Enums . FrameKind . PHASE )
func frame_type ( ) -> String :
	return 'PLAY'
func step_name ( ) -> String :
	match step_cursor :
		0 :
			return 'PLAY_START'
		1 :
			return 'PLAY_ASK_ACTION'
		2 :
			return 'PLAY_RESOLVE_ACTION'
		3 :
			return 'PLAY_END'
		_ :
			return 'PLAY_DONE'
func play_seat_id ( ) -> int :
	return int ( local . get ( 'seat_id' , host . state . turn . turn_seat_id ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		0 :
			host . log_event ( EventJournalScript . EVENT_PHASE_STARTED , {
				'seat_id' : play_seat_id ( ) ,
				'phase_index' : int ( local . get ( 'phase_index' , F2Enums . Phase . PLAY ) ) ,
				'phase' : F2Enums . Phase . PLAY ,
			} )
			step_cursor = 1
			host . qinbaisheng . play_start ( host , play_seat_id ( ) )
			return StepResultScript . make_ok ( )
		1 :
			return _step_ask_action ( )
		2 :
			return _apply_decision ( )
		3 :
			var player : RefCounted = host . store . player ( play_seat_id ( ) )
			if player != null and player . hero_runtime . has ( 'hunya_remaining' ) : player . hero_runtime . hunya_remaining = 0
			host . log_event ( EventJournalScript . EVENT_PHASE_ENDED , {
				'seat_id' : play_seat_id ( ) ,
				'phase_index' : int ( local . get ( 'phase_index' , F2Enums . Phase . PLAY ) ) ,
				'phase' : F2Enums . Phase . PLAY ,
			} )
			done = true
			result_code = &'play_finished'
			return StepResultScript . make_ok ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_ask_action ( ) -> RefCounted :
	var seat_id := play_seat_id ( )
	var player : RefCounted = host . store . player ( seat_id )
	if player == null or not player . alive :
		step_cursor = 3
		return StepResultScript . make_ok ( )
	var actions : Array = host . action_validator ( ) . play_phase_actions ( seat_id )
	actions . append_array ( host . fairy . play_actions ( host , seat_id ) )
	actions . append_array ( host . longgong . play_actions ( host , seat_id ) )
	actions . append_array ( host . qinbaisheng . play_actions ( host , seat_id ) )
	actions . append_array ( host . wuyong . play_actions ( host , seat_id ) )
	var request : RefCounted = host . stack . top ( )
	var choice : RefCounted = host . make_choice_for_frame ( request )
	choice . kind = F2Enums . ChoiceKind . CHOOSE_ACTION
	choice . seat_id = seat_id
	choice . actions = actions
	choice . card_candidates = _card_candidates_of ( actions )
	choice . target_candidates = _target_candidates_of ( actions )
	choice . min_targets = 0
	choice . max_targets = maxi ( 1 , _max_targets_of ( actions ) )
	choice . can_pass = true
	choice . context = {
		'phase' : 'PLAY' ,
		'slash_used_this_turn' : host . slash_used_this_turn ( ) ,
		'slash_limit' : host . action_validator ( ) . slash_limit_per_turn ( seat_id ) ,
	}
	host . publish_request ( self , choice )
	local [ 'reask_required' ] = false
	local [ 'actions_snapshot' ] = actions
	step_cursor = 2
	return StepResultScript . make_input ( choice )
func _apply_decision ( ) -> RefCounted :
	if needs_reask ( ) :
		return _step_ask_action ( )
	var decision : Dictionary = local . get ( 'decision' , { } )
	var action_name := str ( decision . get ( 'action_kind' , '' ) )
	if action_name == '' and bool ( decision . get ( 'pass' , false ) ) :
		action_name = 'pass'
	if action_name == 'pass' :
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : play_seat_id ( ) ,
			'action' : 'end_play_phase' ,
		} )
		step_cursor = 3
		return StepResultScript . make_ok ( )
	if action_name . begins_with ( 'xianling_' ) :
		host . fairy . push ( host , 'xianling' , play_seat_id ( ) , [ play_seat_id ( ) ] , { 'cost' : int ( action_name . trim_prefix ( 'xianling_' ) ) } )
		step_cursor = 1
		return StepResultScript . make_ok ( )
	if action_name == 'quanjian' :
		host . qinbaisheng . push ( host , 'quanjian' , play_seat_id ( ) )
		step_cursor = 1
		return StepResultScript . make_ok ( )
	if action_name in [ 'tiewan' , 'songyoufeng' , 'wuxianfeng' ] :
		host . wuyong . push ( host , action_name , play_seat_id ( ) )
		step_cursor = 1
		return StepResultScript . make_ok ( )
	if action_name == 'longzu' :
		host . longgong . push ( host , 'longzu' , play_seat_id ( ) )
		step_cursor = 1
		return StepResultScript . make_ok ( )
	if action_name == 'use_vision_slash' :
		var vision_targets : Array = decision . get ( 'targets' , [ ] )
		var vision_frame : RefCounted = VisionFrameScript . new ( )
		vision_frame . source_seat_id = play_seat_id ( )
		vision_frame . target_seat_ids = Array ( vision_targets )
		vision_frame . local [ 'targets' ] = Array ( vision_targets )
		host . push_frame ( vision_frame )
		host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
			'frame_id' : vision_frame . frame_id ,
			'frame_kind' : vision_frame . kind_token ( ) ,
			'targets' : Array ( vision_targets ) ,
			'depth_after' : host . stack . resolution_depth ( ) ,
		} )
		step_cursor = 1
		return StepResultScript . make_ok ( )
	if action_name == 'recast' :
		var recast_card_id := int ( decision . get ( 'card_id' , -1 ) )
		var recast_frame : RefCounted = RecastFrameScript . new ( )
		recast_frame . source_seat_id = play_seat_id ( )
		recast_frame . local [ 'card_id' ] = recast_card_id
		host . push_frame ( recast_frame )
		host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
			'frame_id' : recast_frame . frame_id ,
			'frame_kind' : recast_frame . kind_token ( ) ,
			'card_id' : recast_card_id ,
			'depth_after' : host . stack . resolution_depth ( ) ,
		} )
		step_cursor = 1
		return StepResultScript . make_ok ( )
	var card_id := int ( decision . get ( 'card_id' , -1 ) )
	var targets : Array = decision . get ( 'targets' , [ ] )
	var forced_slash_target := -1
	for action in local . get ( 'actions_snapshot' , [ ] ) :
		if str ( action . get ( 'name' , '' ) ) != 'use_card' :
			continue
		if int ( action . get ( 'card_id' , -1 ) ) != card_id :
			continue
		if str ( Array ( action . get ( 'targets' , [ ] ) ) ) != str ( targets ) :
			continue
		if decision . has ( 'forced_slash_target_seat_id' ) and int ( action . get ( 'forced_slash_target_seat_id' , -1 ) ) != int ( decision [ 'forced_slash_target_seat_id' ] ) :
			continue
		forced_slash_target = int ( action . get ( 'forced_slash_target_seat_id' , -1 ) )
		break
	var card_frame : RefCounted = CardUseFrameScript . new ( )
	card_frame . source_seat_id = play_seat_id ( )
	card_frame . local [ 'card_id' ] = card_id
	card_frame . local [ 'targets' ] = Array ( targets )
	if forced_slash_target >= 0 :
		card_frame . local [ 'forced_slash_target_seat_id' ] = forced_slash_target
	host . push_frame ( card_frame )
	host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
		'frame_id' : card_frame . frame_id ,
		'frame_kind' : card_frame . kind_token ( ) ,
		'card_id' : card_id ,
		'targets' : Array ( targets ) ,
		'depth_after' : host . stack . resolution_depth ( ) ,
	} )
	step_cursor = 1
	return StepResultScript . make_ok ( )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	local [ 'decision' ] = decision . duplicate ( true )
	return StepResultScript . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
	local [ 'reask_required' ] = true
func needs_reask ( ) -> bool :
	return bool ( local . get ( 'reask_required' , false ) )
func _card_candidates_of ( actions : Array ) -> Array :
	var result : Array = [ ]
	for action in actions :
		if str ( action . get ( 'name' , '' ) ) in [ 'use_card' , 'recast' ] :
			var card_id := int ( action . get ( 'card_id' , -1 ) )
			if card_id >= 0 and not result . has ( card_id ) :
				result . append ( card_id )
	result . sort ( )
	return result
func _target_candidates_of ( actions : Array ) -> Array :
	var result : Array = [ ]
	for action in actions :
		if str ( action . get ( 'name' , '' ) ) not in [ 'use_card' , 'use_vision_slash' ] :
			continue
		var targets : Variant = action . get ( 'targets' , [ ] )
		if targets is Array :
			for target in targets :
				if not result . has ( int ( target ) ) :
					result . append ( int ( target ) )
	result . sort ( )
	return result
func _max_targets_of ( actions : Array ) -> int :
	var maximum := 1
	var validator : RefCounted = host . action_validator ( )
	for action in actions :
		if str ( action . get ( 'name' , '' ) ) != 'use_card' :
			continue
		var card_id := int ( action . get ( 'card_id' , -1 ) )
		maximum = maxi ( maximum , validator . max_targets_for_card ( play_seat_id ( ) , card_id ) )
	return maximum
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'seat_id' : play_seat_id ( ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'slash_used_this_turn' : host . slash_used_this_turn ( ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
