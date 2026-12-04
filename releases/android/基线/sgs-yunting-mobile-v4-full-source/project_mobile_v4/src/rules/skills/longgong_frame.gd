extends RefCounted
const Enums = preload ( 'res://src/data/f2_enums.gd' )
const Cards = preload ( 'res://src/data/card_enums.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
const Result = preload ( 'res://src/rules/settlement/step_result.gd' )
const Judgment = preload ( 'res://src/rules/settlement/judgment_frame.gd' )
const Request = preload ( 'res://src/rules/settlement/choice_request.gd' )
const SUITS := [ '黑桃' , '红桃' , '梅花' , '方块' ]
const STEP_DONE := 4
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
	return 'LONGGONG'
func step_name ( ) -> String :
	return 'LONGGONG_%s_%d' % [ local . get ( 'operation' , '' ) , step_cursor ]
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	if host . is_finished_session ( ) : return _finish ( )
	match str ( local . get ( 'operation' , '' ) ) :
		'turn_end' : return _turn_end ( )
		'lose_hp' : return _lose_hp ( )
		'longjia' : return _longjia ( )
		'longzu' : return _longzu ( )
		'sanqi' : return _sanqi ( )
		'sanqi_rescue' : return _sanqi_rescue ( )
		'sangong' : return _sangong ( )
	return Result . make_error ( &'UNKNOWN_LONGGONG_OPERATION' , '未知龙公技能结算' )
func _finish ( ) -> RefCounted :
	done = true
	result_code = &'longgong_finished'
	return Result . make_ok ( )
func _ask ( reason : String , options : Array , seat : int = -1 , candidates : Array = [ ] , targets : bool = false , count : int = 1 ) -> RefCounted :
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . seat_id = source_seat_id if seat < 0 else seat
	request . kind = Enums . ChoiceKind . CHOOSE_OPTION
	request . options = options . duplicate ( )
	request . can_pass = options . has ( 'pass' )
	request . context = { 'reason' : reason , 'source_seat_id' : source_seat_id , 'target_seat_id' : int ( local . get ( 'pick_target' , source_seat_id ) ) }
	if targets :
		request . kind = Enums . ChoiceKind . CHOOSE_TARGETS
		request . target_candidates = candidates . duplicate ( )
		request . min_targets = count
		request . max_targets = count
	elif not candidates . is_empty ( ) :
		request . kind = Enums . ChoiceKind . CHOOSE_CARDS
		request . card_candidates = candidates . duplicate ( )
		request . min_count = 1
		request . max_count = 1
	host . publish_request ( self , request )
	return Result . make_input ( request )
func _answer ( ) -> Dictionary :
	var value : Dictionary = local . get ( 'decision' , { } ) . duplicate ( true )
	local . erase ( 'decision' )
	return value
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能宿主已关闭' )
	local [ 'decision' ] = decision . duplicate ( true )
	return Result . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
func cursor_state ( ) -> Dictionary :
	return { 'frame_id' : frame_id , 'kind' : kind_token ( ) , 'step_cursor' : step_cursor , 'source_seat_id' : source_seat_id , 'done' : done , 'local' : local . duplicate ( true ) }
func _turn_end ( ) -> RefCounted :
	var seats : Array = local . get ( 'seats' , [ ] )
	if target_cursor >= seats . size ( ) : return _finish ( )
	var seat := int ( seats [ target_cursor ] )
	target_cursor += 1
	if seat == source_seat_id and host . longgong . has_skill ( host , seat , 'benghuai' ) :
		host . longgong . push ( host , 'lose_hp' , seat , [ seat ] , { 'amount' : 1 , 'cause' : 'benghuai' } )
	return Result . make_ok ( )
func _lose_hp ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null or not player . alive : return _finish ( )
	if step_cursor == 0 :
		step_cursor = 1
		if host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , str ( local . get ( 'cause' , 'lose_hp' ) ) ) : return _finish ( )
		var before : int = player . health
		var amount := maxi ( 0 , int ( local . get ( 'amount' , 1 ) ) )
		host . apply_health_loss ( source_seat_id , amount )
		host . log_event ( &'HEALTH_LOST' , { 'seat_id' : source_seat_id , 'source_seat_id' : -1 , 'amount' : amount , 'health_before' : before , 'health_after' : player . health , 'cause' : local . get ( 'cause' , 'lose_hp' ) } )
		host . longgong . add_shang ( host , source_seat_id , amount )
		return Result . make_ok ( )
	host . start_dying_if_needed ( source_seat_id , -1 )
	return _finish ( )
func _start_judgment ( reason : String ) -> void :
	var frame := Judgment . new ( )
	frame . source_seat_id = source_seat_id
	frame . target_seat_ids = [ source_seat_id ]
	frame . local = { 'reason' : reason , 'longgong_result_parent' : frame_id }
	host . push_frame ( frame )
func _longjia ( ) -> RefCounted :
	if not host . longgong . has_skill ( host , source_seat_id , 'longjia' ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'longjia' ) : return _finish ( )
	if step_cursor == 0 :
		if not local . has ( 'decision' ) : return _ask ( 'longgong_longjia' , [ '发动龙甲' , 'pass' ] )
		if _answer ( ) . get ( 'option' , '' ) != '发动龙甲' : return _finish ( )
		step_cursor = 1
		_start_judgment ( 'longgong_longjia' )
		return Result . make_ok ( )
	var result : Dictionary = local . get ( 'judgment_result' , { } )
	var black : bool = result . get ( 'status' , '' ) == 'RESULT' and int ( result . get ( 'suit' , -1 ) ) in [ Cards . Suit . SPADE , Cards . Suit . CLUB ]
	var damage : RefCounted = host . stack . find ( int ( local . get ( 'damage_frame_id' , -1 ) ) )
	if damage != null and black :
		damage . local [ 'prevented' ] = true
		damage . local [ 'prevent_reason' ] = 'longjia_black'
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'action' : 'longjia_resolved' , 'prevented' : black } )
	return _finish ( )
func _longzu ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null or not host . longgong . has_skill ( host , source_seat_id , 'longzu' ) or step_cursor == 0 and player . hero_runtime . longzu_used : return _finish ( )
	if step_cursor == 0 :
		if not local . has ( 'decision' ) : return _ask ( 'longgong_longzu' , [ '发动龙人寂灭' , 'pass' ] )
		if _answer ( ) . get ( 'option' , '' ) != '发动龙人寂灭' : return _finish ( )
		player . hero_runtime . longzu_used = true
		local [ 'victims' ] = host . alive_ring_counter_clockwise ( source_seat_id ) . filter ( func ( seat : int ) : return host . store . player ( seat ) . faction_id == &'longren' )
		target_seat_ids = local . victims . duplicate ( )
		for seat in local . victims :
			if host . fairy . prevent ( host , int ( seat ) , source_seat_id , 'skill' , 'longren_jimie' ) : continue
			var victim : RefCounted = host . store . player ( int ( seat ) )
			victim . hero_runtime [ 'longren_jimie' ] = true
			if not victim . hero_runtime . has ( 'bonus' ) : victim . hero_runtime [ 'bonus' ] = [ ]
			victim . health = mini ( 0 , victim . health )
			host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'target_seat_id' : int ( seat ) , 'action' : 'longzu_activated' , 'health_after' : victim . health } )
		step_cursor = 1
	if target_cursor >= local . victims . size ( ) : return _finish ( )
	var seat := int ( local . victims [ target_cursor ] )
	target_cursor += 1
	if host . store . player ( seat ) . hero_runtime . get ( 'longren_jimie' , false ) : host . start_dying_if_needed ( seat , -1 )
	return Result . make_ok ( )
func _sanqi ( ) -> RefCounted :
	if not host . longgong . sanqi_available ( host , source_seat_id ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'sanqi' ) : return _finish ( )
	if step_cursor == 0 :
		if not local . has ( 'decision' ) : return _ask ( 'longgong_sanqi' , [ '发动三气归来' , 'pass' ] )
		if _answer ( ) . get ( 'option' , '' ) != '发动三气归来' : return _finish ( )
		local [ 'judgments' ] = [ ]
		step_cursor = 1
	if step_cursor == 1 :
		if local . has ( 'judgment_result' ) :
			local . judgments . append ( local . judgment_result )
			local . erase ( 'judgment_result' )
		if local . judgments . size ( ) < 3 :
			_start_judgment ( 'longgong_sanqi' )
			return Result . make_ok ( )
		step_cursor = 2
	if step_cursor == 2 :
		local [ 'suit_count' ] = host . longgong . sanqi_suit_count ( local . judgments )
		if int ( local . suit_count ) == 0 : return _finish ( )
		if not local . has ( 'decision' ) :
			var answer := _ask ( 'longgong_sanqi_result' , [ '确定' ] )
			answer . request . context [ 'suit_count' ] = int ( local . suit_count )
			return answer
		_answer ( )
		host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'action' : 'sanqi_resolved' , 'suit_count' : int ( local . suit_count ) , 'judgments' : local . judgments . duplicate ( true ) } )
		if int ( local . suit_count ) == 1 :
			host . store . player ( source_seat_id ) . hero_runtime . sanqi_disabled_round = int ( host . state . story_runtime . get ( 'round' , 0 ) )
			return _finish ( )
		if int ( local . suit_count ) == 2 :
			var restored : int = host . heal ( source_seat_id , 1 )
			host . log_event ( &'HEALTH_RECOVERED' , { 'seat_id' : source_seat_id , 'amount' : restored , 'health_before' : host . store . player ( source_seat_id ) . health - restored , 'health_after' : host . store . player ( source_seat_id ) . health , 'cause' : 'sanqi' } )
			host . zones . draw_cards ( source_seat_id , 2 , &'sanqi' )
			return _finish ( )
		if int ( local . suit_count ) != 3 : return _finish ( )
		step_cursor = 3
	if step_cursor == 3 :
		var others : Array = host . state . alive_seat_id_list ( ) . filter ( func ( seat : int ) : return seat != source_seat_id )
		if others . is_empty ( ) : return _finish ( )
		if not local . has ( 'decision' ) :
			return _ask ( 'longgong_sanqi_targets' , [ 'pass' ] , -1 , others , true , mini ( 3 , others . size ( ) ) )
		else : local [ 'chosen_targets' ] = _answer ( ) . get ( 'targets' , [ ] )
		if local . chosen_targets . is_empty ( ) : return _finish ( )
		step_cursor = 4
		target_seat_ids = local . chosen_targets . duplicate ( )
	if target_cursor >= local . chosen_targets . size ( ) : return _finish ( )
	var target := int ( local . chosen_targets [ target_cursor ] )
	local [ 'pick_target' ] = target
	if not local . has ( 'decision' ) : return _ask ( 'longgong_sanqi_suit' , SUITS )
	var suit := SUITS . find ( str ( _answer ( ) . get ( 'option' , '' ) ) )
	target_cursor += 1
	var other : RefCounted = host . store . player ( target )
	if other != null and other . alive and not host . fairy . prevent ( host , target , source_seat_id , 'skill' , 'sanqi_take' ) :
		var ids : Array = host . zones . cards_in ( other . hand_zone_id ) . filter ( func ( id : int ) : return int ( host . store . card ( id ) . suit ) == suit )
		if not host . fairy . move_to_hand ( host , source_seat_id , ids , &'sanqi_take' ) : return Result . make_error ( &'SANQI_MOVE_FAILED' , '三气归来获取手牌失败' )
	return Result . make_ok ( )
func _sanqi_rescue ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null or player . health > 0 or not host . longgong . sanqi_available ( host , source_seat_id ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'sanqi_rescue' ) : return _finish ( )
	var options : Array = [ ]
	for suit in range ( 4 ) :
		if not _suit_hand ( suit ) . is_empty ( ) : options . append ( SUITS [ suit ] )
	if options . is_empty ( ) : return _finish ( )
	options . append ( 'pass' )
	if not local . has ( 'decision' ) : return _ask ( 'longgong_sanqi_rescue' , options )
	var suit := SUITS . find ( str ( _answer ( ) . get ( 'option' , '' ) ) )
	if suit < 0 : return _finish ( )
	var ids := _suit_hand ( suit )
	if ids . is_empty ( ) : return _finish ( )
	var move : RefCounted = host . zones . move_cards ( host . make_move_request ( player . hand_zone_id , Zones . DISCARD_PILE , ids , &'sanqi_rescue' , { 'seat_id' : source_seat_id } ) )
	if not move . ok : return Result . make_error ( move . error_code , move . message )
	var restored : int = host . heal ( source_seat_id , 1 - player . health )
	host . log_event ( &'HEALTH_RECOVERED' , { 'seat_id' : source_seat_id , 'amount' : restored , 'health_before' : player . health - restored , 'health_after' : player . health , 'cause' : 'sanqi_rescue' } )
	return _finish ( )
func _suit_hand ( suit : int ) -> Array :
	return host . zones . cards_in ( host . store . player ( source_seat_id ) . hand_zone_id ) . filter ( func ( id : int ) : return int ( host . store . card ( id ) . suit ) == suit )
func _restore_response ( ) -> RefCounted :
	var original : Dictionary = local . original_request
	var parent : RefCounted = host . stack . find ( int ( original . frame_id ) )
	if parent == null : return _finish ( )
	var request := Request . new ( )
	for key in [ 'kind' , 'seat_id' , 'card_candidates' , 'min_count' , 'max_count' , 'can_pass' , 'context' ] : request . set ( key , original [ key ] )
	request . context [ 'sangong_done' ] = true
	host . publish_request ( parent , request )
	for key in [ 'current_ask_seq' , 'asked_request_seq' , 'dodge_request_seq' , 'response_request_seq' ] :
		if parent . local . has ( key ) : parent . local [ key ] = int ( request . seq )
	parent . local [ 'reask_required' ] = false
	done = true
	return Result . make_ok ( )
func _sangong ( ) -> RefCounted :
	if step_cursor == 0 :
		var options : Array = [ '自行响应' ]
		for seat in local . helpers : options . append ( '请%d号角色响应' % host . seat_number ( int ( seat ) ) )
		if not local . has ( 'decision' ) : return _ask ( 'longgong_sangong' , options )
		var chosen := options . find ( str ( _answer ( ) . get ( 'option' , '' ) ) )
		if chosen <= 0 : return _restore_response ( )
		local [ 'helper' ] = int ( local . helpers [ chosen - 1 ] )
		step_cursor = 1
	var helper := int ( local . helper )
	var ids : Array = host . longgong . helper_candidates ( host , helper , local . original_request )
	if ids . is_empty ( ) : return _restore_response ( )
	if not local . has ( 'decision' ) : return _ask ( 'longgong_sangong_response' , [ 'pass' ] , helper , ids )
	var selected : Array = _answer ( ) . get ( 'card_ids' , [ ] )
	if selected . is_empty ( ) : return _restore_response ( )
	if not host . fairy . move_to_hand ( host , source_seat_id , selected , &'sangong_supplied' ) : return _restore_response ( )
	var parent : RefCounted = host . stack . find ( int ( local . original_request . frame_id ) )
	if parent == null : return _finish ( )
	parent . handle_decision ( { 'card_ids' : selected , 'request_seq' : int ( local . original_request . seq ) , 'pass' : false } )
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : helper , 'target_seat_id' : source_seat_id , 'action' : 'sangong_response_supplied' } )
	return _finish ( )
