extends RefCounted
const Enums = preload ( 'res://src/data/f2_enums.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
const Result = preload ( 'res://src/rules/settlement/step_result.gd' )
const Trick = preload ( 'res://src/rules/settlement/trick_frame.gd' )
const STEP_DONE := 20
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
	return 'FAIRY'
func step_name ( ) -> String :
	return 'FAIRY_%s_%d' % [ local . get ( 'operation' , '' ) , step_cursor ]
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能结算宿主已关闭' )
	if host . is_finished_session ( ) :
		done = true
		return Result . make_ok ( )
	if bool ( local . get ( 'waiting' , false ) ) and not local . has ( 'decision' ) : return Result . make_ok ( )
	match local . get ( 'operation' , '' ) :
		'boundary' : return _boundary ( )
		'zunya' : return _zunya ( )
		'opening_gain' , 'round_gain' , 'liuli_gain' : return _liuli_gain ( )
		'qi_offer' : return _qi_offer ( )
		'qi' : return _qi ( )
		'lianbu' : return _lianbu ( )
		'fanghua' : return _fanghua ( )
		'xianling' : return _xianling ( )
		'bonus' : return _bonus ( )
	return Result . make_error ( &'UNKNOWN_FAIRY_OPERATION' , '未知仙女篇结算' )
func _finish ( code : StringName = &'fairy_finished' ) -> RefCounted :
	done = true
	result_code = code
	return Result . make_ok ( )
func _ask ( seat : int , reason : String , options : Array , cards : Array = [ ] , faces : Array = [ ] ) -> RefCounted :
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . seat_id = seat
	request . kind = Enums . ChoiceKind . CHOOSE_OPTION if cards . is_empty ( ) else Enums . ChoiceKind . CHOOSE_CARDS
	request . options = options . duplicate ( )
	request . card_candidates = cards . duplicate ( )
	request . min_count = 1 if not cards . is_empty ( ) else 0
	request . max_count = 1 if not cards . is_empty ( ) else 0
	request . can_pass = options . has ( 'pass' )
	request . context = { 'reason' : reason , 'source_seat_id' : source_seat_id , 'target_seat_id' : int ( target_seat_ids [ 0 ] ) if not target_seat_ids . is_empty ( ) else source_seat_id }
	if not faces . is_empty ( ) : request . context [ 'private_faces' ] = faces . duplicate ( true )
	local [ 'waiting' ] = true
	host . publish_request ( self , request )
	return Result . make_input ( request )
func _answer ( ) -> Dictionary :
	var answer : Dictionary = local . get ( 'decision' , { } ) . duplicate ( true )
	local . erase ( 'decision' )
	local [ 'waiting' ] = false
	return answer
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) : return Result . make_error ( &'HOST_RELEASED' , '技能结算宿主已关闭' )
	local [ 'decision' ] = decision . duplicate ( true )
	return Result . make_ok ( )
func on_request_overtaken ( ) -> void :
	local [ 'waiting' ] = false
	local . erase ( 'decision' )
func cursor_state ( ) -> Dictionary :
	return { 'frame_id' : frame_id , 'kind' : kind_token ( ) , 'step_cursor' : step_cursor , 'source_seat_id' : source_seat_id , 'done' : done , 'local' : local . duplicate ( true ) }
func _boundary ( ) -> RefCounted :
	var operations : Array = local . get ( 'operations' , [ ] )
	var cursor := int ( local . get ( 'op_cursor' , 0 ) )
	if cursor >= operations . size ( ) : return _finish ( )
	var operation : Dictionary = operations [ cursor ]
	local [ 'op_cursor' ] = cursor + 1
	host . fairy . push ( host , operation . operation , int ( operation . source ) , [ int ( operation . target ) ] )
	return Result . make_ok ( )
func _zunya ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if not host . fairy . has_skill ( host , source_seat_id , 'zunya' ) or player . hero_runtime . zunya_used : return _finish ( )
	if not local . has ( 'decision' ) : return _ask ( source_seat_id , 'fairy_zunya' , [ '发动尊雅' , 'pass' ] )
	if _answer ( ) . get ( 'option' , '' ) == '发动尊雅' :
		player . hero_runtime . zunya_used = true
		player . hero_runtime . zunya_round = int ( host . state . story_runtime . round )
		host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'action' : 'zunya_activated' , 'round' : player . hero_runtime . zunya_round } )
	return _finish ( )
func _liuli_gain ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null or not player . alive : return _finish ( )
	if host . fairy . cards_of ( host , player . treasure_zone_id , &'liuli_baiyuji' ) . is_empty ( ) : return _finish ( )
	var opening : bool = local . operation in [ 'opening_gain' , 'round_gain' ]
	var zone : StringName = Zones . out_of_game ( host . fairy . SUPPLY ) if opening else Zones . DISCARD_PILE
	var ids : Array = host . fairy . cards_of ( host , zone , &'jinghun_xianqi' )
	if ids . is_empty ( ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'card' , 'liuli_gain' ) : return _finish ( )
	if not local . has ( 'decision' ) : return _ask ( source_seat_id , 'fairy_liuli_gain' , [ '获得净魂仙气' , 'pass' ] )
	if _answer ( ) . get ( 'option' , '' ) == '获得净魂仙气' :
		host . fairy . move_to_hand ( host , source_seat_id , [ int ( ids [ 0 ] ) ] , &'liuli_gain' )
	local [ 'count' ] = int ( local . get ( 'count' , 1 ) ) - 1
	if int ( local . count ) > 0 : return Result . make_ok ( )
	return _finish ( )
func _qi_offer ( ) -> RefCounted :
	if local . get ( 'used' , false ) : return _finish ( )
	var ids : Array = host . hand_card_ids_of_definition ( source_seat_id , &'jinghun_xianqi' )
	if ids . is_empty ( ) : return _finish ( )
	if not local . has ( 'decision' ) : return _ask ( source_seat_id , 'fairy_qi_offer' , [ '使用净魂仙气' , 'pass' ] )
	if _answer ( ) . get ( 'option' , '' ) == '使用净魂仙气' :
		local [ 'used' ] = true
		host . fairy . push ( host , 'qi' , source_seat_id , target_seat_ids , { 'card_id' : int ( ids [ 0 ] ) } )
		return Result . make_ok ( )
	return _finish ( )
func _qi ( ) -> RefCounted :
	if step_cursor == 7 : return _finish ( )
	var target := int ( target_seat_ids [ 0 ] )
	var player : RefCounted = host . store . player ( target )
	var card := int ( local . card_id )
	if step_cursor == 0 :
		var source : RefCounted = host . store . player ( source_seat_id )
		if source == null or not source . alive or not host . hand_card_ids_of_definition ( source_seat_id , &'jinghun_xianqi' ) . has ( card ) : return _finish ( )
		var moved : RefCounted = host . zones . move_cards ( host . make_move_request ( source . hand_zone_id , Zones . PROCESSING , [ card ] , &'jinghun_use' , { 'seat_id' : source_seat_id } ) )
		if not moved . ok : return Result . make_error ( moved . error_code , moved . message )
		processing_card_ids = [ card ]
		host . log_event ( &'CARD_USED' , { 'seat_id' : source_seat_id , 'card_id' : card , 'definition_id' : 'jinghun_xianqi' , 'targets' : [ target ] , 'uncounterable' : true } )
		step_cursor = 1
		if player == null or not player . alive or host . fairy . prevent ( host , target , source_seat_id , 'card' , 'jinghun_xianqi' ) : step_cursor = 6
		return Result . make_ok ( )
	if step_cursor >= 1 and step_cursor <= 4 :
		if player == null or not player . alive : step_cursor = 6 ; return Result . make_ok ( )
		var zone : StringName = player . character_zone_ids ( ) [ step_cursor - 1 ]
		var names : Array = [ '手牌区' , '装备区' , '宝物区' , '判定区' ]
		var clear_option : String = '清空' + names [ step_cursor - 1 ]
		if not local . has ( 'decision' ) : return _ask ( target , 'fairy_qi_region' , [ clear_option , '保留' + names [ step_cursor - 1 ] ] )
		if _answer ( ) . get ( 'option' , '' ) == clear_option :
			var ids : Array = host . zones . cards_in ( zone )
			if not ids . is_empty ( ) : host . send_to_discard ( ids , &'jinghun_clear_region' , { 'seat_id' : target , 'source_seat_id' : source_seat_id } )
		step_cursor += 1
		return Result . make_ok ( )
	if step_cursor == 5 :
		if player == null or not player . alive : step_cursor = 6 ; return Result . make_ok ( )
		if not local . has ( 'decision' ) : return _ask ( target , 'fairy_qi_states' , [ '消除横置与翻面' , '保留状态' ] )
		if _answer ( ) . get ( 'option' , '' ) == '消除横置与翻面' :
			host . set_chained ( target , false )
			host . set_flipped ( target , false )
			host . log_event ( &'PHASE_ACTION' , { 'seat_id' : target , 'source_seat_id' : source_seat_id , 'action' : 'jinghun_states_cleared' } )
		step_cursor = 6
		return Result . make_ok ( )
	host . send_to_discard ( [ card ] , &'jinghun_finished' , { 'seat_id' : source_seat_id } )
	processing_card_ids . clear ( )
	host . log_event ( &'CARD_USE_FINISHED' , { 'seat_id' : source_seat_id , 'card_id' : card , 'definition_id' : 'jinghun_xianqi' } )
	if host . fairy . has_skill ( host , source_seat_id , 'lianbu' ) :
		step_cursor = 7
		host . fairy . push ( host , 'lianbu' , source_seat_id , [ source_seat_id ] )
		return Result . make_ok ( )
	return _finish ( )
func _lianbu ( ) -> RefCounted :
	if not host . fairy . has_skill ( host , source_seat_id , 'lianbu' ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'lianbu' ) : return _finish ( )
	var nullify : Array = host . fairy . cards_of ( host , Zones . MAIN_DECK , &'wuxiekeji' )
	var dodge : Array = host . fairy . cards_of ( host , Zones . MAIN_DECK , &'shan' )
	var options : Array = [ ]
	if not nullify . is_empty ( ) : options . append ( '获得无懈可击' )
	if not dodge . is_empty ( ) : options . append ( '获得闪' )
	if options . is_empty ( ) : return _finish ( )
	options . append ( 'pass' )
	if not local . has ( 'decision' ) : return _ask ( source_seat_id , 'fairy_lianbu' , options )
	var option : String = _answer ( ) . get ( 'option' , '' )
	if option == '获得无懈可击' : host . fairy . move_to_hand ( host , source_seat_id , [ int ( nullify [ 0 ] ) ] , &'lianbu' )
	elif option == '获得闪' : host . fairy . move_to_hand ( host , source_seat_id , [ int ( dodge [ 0 ] ) ] , &'lianbu' )
	return _finish ( )
func _fanghua ( ) -> RefCounted :
	if not host . fairy . has_skill ( host , source_seat_id , 'fanghua' ) or host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'fanghua' ) : return _finish ( )
	if step_cursor == 0 :
		if not local . has ( 'decision' ) : return _ask ( source_seat_id , 'fairy_fanghua' , [ '发动芳华' , 'pass' ] )
		if _answer ( ) . get ( 'option' , '' ) != '发动芳华' : return _finish ( )
		var ids : Array = host . zones . cards_in ( Zones . MAIN_DECK ) . slice ( 0 , 5 )
		if ids . is_empty ( ) : return _finish ( )
		local [ 'peek' ] = ids
		var suits : Array = [ ]
		for id in ids :
			var suit : int = host . store . card ( int ( id ) ) . suit
			if suit >= 0 and not suits . has ( suit ) : suits . append ( suit )
		suits . sort ( )
		local [ 'suits' ] = suits
		local [ 'selected' ] = [ ]
		step_cursor = 1
		return Result . make_ok ( )
	var suits : Array = local . suits
	var faces : Array = [ ]
	for id in local . peek :
		var card : RefCounted = host . store . card ( int ( id ) )
		faces . append ( { 'card_id' : int ( id ) , 'definition_id' : String ( card . definition_id ) , 'suit' : card . suit , 'rank' : card . rank } )
	if step_cursor == 1 :
		if not local . has ( 'decision' ) :
			var result := _ask ( source_seat_id , 'fairy_fanghua_reveal' , [ '确定' ] , [ ] , faces )
			host . state . pending_request . context [ 'suit_count' ] = suits . size ( )
			return result
		_answer ( )
		step_cursor = 2
		return Result . make_ok ( )
	if suits . size ( ) == 2 :
		var index := int ( local . get ( 'suit_cursor' , 0 ) )
		if index < 2 :
			var ids : Array = Array ( local . peek ) . filter ( func ( id : int ) : return host . store . card ( id ) . suit == int ( suits [ index ] ) )
			if not local . has ( 'decision' ) : return _ask ( source_seat_id , 'fairy_fanghua_pick' , [ ] , ids , faces )
			local . selected . append ( int ( _answer ( ) . card_ids [ 0 ] ) )
			local [ 'suit_cursor' ] = index + 1
			return Result . make_ok ( )
		host . fairy . move_to_hand ( host , source_seat_id , local . selected , &'fanghua_chosen' )
		for suit in range ( 4 ) :
			if suits . has ( suit ) : continue
			var candidates : Array = ( host . zones . cards_in ( Zones . MAIN_DECK ) + host . zones . cards_in ( Zones . DISCARD_PILE ) ) . filter ( func ( id : int ) : return host . store . card ( id ) . suit == suit )
			if not candidates . is_empty ( ) : host . fairy . move_to_hand ( host , source_seat_id , [ host . pick_random_card ( candidates ) ] , &'fanghua_random_suit' )
	else :
		host . fairy . move_to_hand ( host , source_seat_id , local . peek , &'fanghua_gain' )
		if suits . size ( ) == 1 or suits . size ( ) == 4 : host . zones . draw_cards ( source_seat_id , 5 , &'fanghua_extra_draw' )
		if suits . size ( ) >= 3 :
			var player : RefCounted = host . store . player ( source_seat_id )
			var recovered : int = host . heal ( source_seat_id , 1 )
			var energy_before : int = player . hero_runtime . energy
			player . hero_runtime . energy = mini ( int ( player . hero_runtime . energy_max ) , int ( player . hero_runtime . energy ) + 1 )
			local [ 'energy_restored' ] = int ( player . hero_runtime . energy ) - energy_before
			host . log_event ( &'HEALTH_RECOVERED' , { 'seat_id' : source_seat_id , 'source_seat_id' : source_seat_id , 'amount' : recovered , 'health_before' : player . health - recovered , 'health_after' : player . health , 'cause' : 'fanghua' } )
			if suits . size ( ) == 4 : player . hero_runtime . xianling_level = 2
	var runtime : Dictionary = host . store . player ( source_seat_id ) . hero_runtime
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : source_seat_id , 'action' : 'fanghua_resolved' , 'suit_count' : suits . size ( ) , 'energy_restored' : int ( local . get ( 'energy_restored' , 0 ) ) , 'energy' : int ( runtime . energy ) , 'level' : int ( runtime . xianling_level ) } )
	return _finish ( )
func _xianling ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if step_cursor > 0 :
		host . log_event ( &'CARD_USE_FINISHED' , { 'seat_id' : source_seat_id , 'definition_id' : local . definition_id , 'virtual' : true , 'skill_id' : 'xianling' } )
		return _finish ( )
	var cost := int ( local . get ( 'cost' , 0 ) )
	if not host . fairy . has_skill ( host , source_seat_id , 'xianling' ) or cost < 1 or cost > 3 or int ( player . hero_runtime . energy ) < cost : return Result . make_error ( &'INVALID_XIANLING' , '仙气不足或仙灵不可用' )
	if host . fairy . prevent ( host , source_seat_id , source_seat_id , 'skill' , 'xianling' ) : return _finish ( )
	player . hero_runtime . energy = int ( player . hero_runtime . energy ) - cost
	var definition_id : String = [ '' , 'wuzhongshengyou' , 'taoyuanjieyi' , 'wugufengdeng' ] [ cost ]
	local [ 'definition_id' ] = definition_id
	var targets : Array = [ source_seat_id ] if cost == 1 else host . alive_ring_counter_clockwise ( source_seat_id )
	var trick := Trick . new ( )
	trick . source_seat_id = source_seat_id
	trick . target_seat_ids = targets
	trick . local = { 'card_id' : -1 , 'virtual_definition_id' : definition_id , 'xianling_level' : int ( player . hero_runtime . xianling_level ) , 'targets' : targets }
	trick . local [ 'unrespondable' ] = host . qinbaisheng . consume_use ( host , source_seat_id )
	host . push_frame ( trick )
	if cost == 3 :
		var handler : RefCounted = host . effect_registry ( ) . create_handler ( &'effect_wugufengdeng' , host , { } )
		var prepared : Dictionary = handler . prepare_global ( { 'source_seat_id' : source_seat_id , 'frame_id' : trick . frame_id , 'card_id' : -1 , 'scope_id' : -1 } )
		if not prepared . get ( 'ok' , false ) : return Result . make_error ( &'HARVEST_PREPARE_FAILED' , str ( prepared . get ( 'error' , '五谷准备失败' ) ) )
		trick . local [ 'harvest_pool_id' ] = int ( prepared . pool_id )
		trick . local [ 'harvest_source_seat_id' ] = source_seat_id
	host . log_event ( &'CARD_USED' , { 'seat_id' : source_seat_id , 'definition_id' : definition_id , 'virtual' : true , 'skill_id' : 'xianling' , 'xianling_level' : int ( trick . local . xianling_level ) , 'targets' : targets , 'energy_cost' : cost } )
	step_cursor = 1
	return Result . make_ok ( )
func _bonus ( ) -> RefCounted :
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null or not player . alive : return _finish ( )
	var bonus : Array = player . hero_runtime . get ( 'bonus' , [ ] ) . duplicate ( true )
	player . hero_runtime [ 'bonus' ] = [ ]
	for entry in bonus :
		if not host . fairy . prevent ( host , source_seat_id , int ( entry . source ) , 'skill' , 'xianling_finish_draw' ) :
			host . zones . draw_cards ( source_seat_id , int ( entry . count ) , &'xianling_finish_draw' )
	return _finish ( )
