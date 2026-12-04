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
	return 'BOQING'
func step_name ( ) -> String :
	return 'BOQING_' + str ( local . get ( 'operation' , '' ) )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	local [ 'decision' ] = decision . duplicate ( true )
	return Result . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
func cursor_state ( ) -> Dictionary :
	return { 'frame_id' : frame_id , 'kind' : kind_token ( ) , 'step_cursor' : step_cursor , 'local' : local . duplicate ( true ) , 'done' : done }
func _finish ( ) -> RefCounted :
	done = true
	result_code = &'boqing_finished'
	return Result . make_ok ( )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	if host . is_finished_session ( ) : return _finish ( )
	var operation : String = str ( local . get ( 'operation' , '' ) )
	var escape : bool = operation == 'jiandun'
	if not escape and operation != 'draw_offer' : return Result . make_error ( &'UNKNOWN_BOQING_OPERATION' , '未知薄青技能结算' )
	if not host . fairy . has_skill ( host , source_seat_id , 'jiandun' if escape else 'boqing_quanjian' ) : return _finish ( )
	var ids : Array = host . boqing . escape_candidates ( host , source_seat_id ) if escape else [ ]
	var damage : RefCounted = host . stack . find ( int ( local . get ( 'damage_frame_id' , -1 ) ) ) if escape else null
	if escape and ( ids . size ( ) < 2 or damage == null or damage . local . get ( 'prevented' , false ) ) : return _finish ( )
	if not local . has ( 'decision' ) :
		var request : RefCounted = host . make_choice_for_frame ( self )
		request . seat_id = source_seat_id
		request . kind = Enums . ChoiceKind . CHOOSE_CARDS if escape else Enums . ChoiceKind . CHOOSE_OPTION
		request . card_candidates = ids
		request . min_count = 2 if escape else 0
		request . max_count = 2 if escape else 0
		request . options = [ ] if escape else [ '摸一张牌' , 'pass' ]
		request . can_pass = true
		request . context = { 'reason' : 'boqing_' + operation , 'skill_id' : 'jiandun' if escape else 'boqing_quanjian' }
		if escape : request . context [ 'damage_amount' ] = damage . final_amount ( )
		host . publish_request ( self , request )
		return Result . make_input ( request )
	var answer : Dictionary = local . decision
	local . erase ( 'decision' )
	if answer . get ( 'pass' , false ) : return _finish ( )
	if escape :
		var selected : Array = answer . get ( 'card_ids' , [ ] )
		if selected . size ( ) != 2 or selected [ 0 ] == selected [ 1 ] or not selected . all ( func ( id ) : return ids . has ( id ) ) : return _finish ( )
		if host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'jiandun' ) : return _finish ( )
		var move : RefCounted = host . zones . move_cards ( host . make_move_request ( Zones . hand ( source_seat_id ) , Zones . DISCARD_PILE , selected , &'jiandun' , { 'seat_id' : source_seat_id } ) )
		if not move . ok : return Result . make_error ( move . error_code , move . message )
		damage . local [ 'prevented' ] = true
		damage . local [ 'prevent_reason' ] = 'jiandun'
		host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'action' : 'jiandun_prevented' , 'skill_id' : 'jiandun' , 'damage_amount' : damage . final_amount ( ) } )
	elif answer . get ( 'option' , 'pass' ) == '摸一张牌' and not host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'boqing_quanjian' ) :
		host . boqing . draw ( host , source_seat_id , 1 , &'boqing_quanjian_draw' )
	return _finish ( )
