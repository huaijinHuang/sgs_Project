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
	return 'JIANTIAN'
func step_name ( ) -> String :
	return 'JIANTIAN_%s_%d' % [ local . get ( 'operation' , '' ) , step_cursor ]
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	local [ 'decision' ] = decision . duplicate ( true )
	return Result . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
func cursor_state ( ) -> Dictionary :
	return { 'frame_id' : frame_id , 'kind' : kind_token ( ) , 'step_cursor' : step_cursor , 'target_cursor' : target_cursor , 'local' : local . duplicate ( true ) , 'done' : done }
func _ask ( seat : int , reason : String , options : Array , faces : Array = [ ] ) -> RefCounted :
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . seat_id = seat
	request . kind = Enums . ChoiceKind . CHOOSE_OPTION
	request . options = options . duplicate ( )
	request . can_pass = options . has ( 'pass' )
	request . context = { 'reason' : reason , 'target_seat_id' : int ( local . get ( 'turn_seat' , source_seat_id ) ) , 'card_id' : int ( local . get ( 'card_id' , -1 ) ) }
	if reason == 'jiantian_mingbai' :
		var use : RefCounted = host . stack . find ( int ( local . use_frame_id ) )
		if use != null : request . context [ 'damage_targets' ] = use . target_seat_ids . duplicate ( )
		var card : RefCounted = host . store . card ( int ( local . card_id ) )
		if card != null : request . context [ 'damage_card_name' ] = host . catalog . display_name ( card . definition_id )
	if reason == 'jiantian_view' :
		request . context [ 'private_faces' ] = faces . duplicate ( true )
		request . context [ 'private_view' ] = str ( local . operation )
	host . publish_request ( self , request )
	return Result . make_input ( request )
func _finish ( ) -> RefCounted :
	done = true
	result_code = &'jiantian_finished'
	return Result . make_ok ( )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	if host . is_finished_session ( ) : return _finish ( )
	var owners : Array = local . get ( 'owners' , [ ] )
	if target_cursor >= owners . size ( ) : return _finish ( )
	var seat := int ( owners [ target_cursor ] )
	var operation := str ( local . operation )
	if operation not in [ 'before_turn' , 'after_turn' , 'mingbai' ] : return Result . make_error ( &'UNKNOWN_JIANTIAN_OPERATION' , '未知监天塔主技能结算' )
	var required_skill := 'mingbai' if operation == 'mingbai' else 'jiantian'
	if not host . fairy . has_skill ( host , seat , required_skill ) :
		target_cursor += 1
		step_cursor = 0
		return Result . make_ok ( )
	if step_cursor == 2 :
		if not local . has ( 'decision' ) : return _ask ( seat , 'jiantian_view' , [ '确定' ] , local . get ( 'faces' , [ ] ) )
		local . erase ( 'decision' )
		local . erase ( 'faces' )
		target_cursor += 1
		step_cursor = 0
		return Result . make_ok ( )
	var tower : RefCounted = host . jiantian . tower ( host , seat )
	if operation in [ 'before_turn' , 'mingbai' ] and ( tower == null or tower . durability <= 0 ) :
		target_cursor += 1
		return Result . make_ok ( )
	if not local . has ( 'decision' ) :
		return _ask ( seat , 'jiantian_' + operation , [ '发动命败' if operation == 'mingbai' else '观看' , 'pass' ] )
	var answer : Dictionary = local . decision
	local . erase ( 'decision' )
	if answer . get ( 'option' , '' ) == 'pass' :
		target_cursor += 1
		return Result . make_ok ( )
	if host . fairy . prevent ( host , seat , seat , 'skill' , operation ) :
		target_cursor += 1
		return Result . make_ok ( )
	if operation == 'mingbai' :
		var use : RefCounted = host . stack . find ( int ( local . use_frame_id ) )
		if use != null and not use . local . get ( 'mingbai' , false ) :
			use . local [ 'mingbai' ] = true
			if not host . jiantian . consume ( host , seat ) : use . local . erase ( 'mingbai' )
		target_cursor = owners . size ( )
		return Result . make_ok ( )
	var ids : Array = host . zones . cards_in ( Zones . MAIN_DECK ) . slice ( 0 , tower . durability ) if operation == 'before_turn' else host . zones . cards_in ( Zones . hand ( int ( local . turn_seat ) ) )
	var faces : Array = [ ]
	for id in ids :
		var card : RefCounted = host . store . card ( id )
		faces . append ( { 'card_id' : id , 'definition_id' : String ( card . definition_id ) , 'suit' : card . suit , 'rank' : card . rank } )
		if card . durability >= 0 : faces [ -1 ] [ 'durability' ] = card . durability
	local [ 'faces' ] = faces
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : seat , 'target_seat_id' : int ( local . turn_seat ) , 'action' : 'jiantian_viewed' , 'view_kind' : operation , 'count' : ids . size ( ) } )
	step_cursor = 2
	return _ask ( seat , 'jiantian_view' , [ '确定' ] , faces )
