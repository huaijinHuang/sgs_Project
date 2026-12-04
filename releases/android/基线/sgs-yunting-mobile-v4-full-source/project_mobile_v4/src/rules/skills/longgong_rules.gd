extends RefCounted
const Frame = preload ( 'res://src/rules/skills/longgong_frame.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
const Cards = preload ( 'res://src/data/card_enums.gd' )
const Enums = preload ( 'res://src/data/f2_enums.gd' )
static func sanqi_suit_count ( judgments : Array ) -> int :
	if judgments . size ( ) != 3 : return 0
	var suits : Array = [ ]
	for judgment in judgments :
		var suit := int ( judgment . get ( 'suit' , -1 ) )
		if judgment . get ( 'status' , '' ) != 'RESULT' or suit not in range ( 4 ) : return 0
		if not suits . has ( suit ) : suits . append ( suit )
	return suits . size ( )
static func has_skill ( host : RefCounted , seat : int , id : String ) -> bool :
	return host . fairy . has_skill ( host , seat , id )
static func same_faction_others ( host : RefCounted , seat : int ) -> Array :
	var player : RefCounted = host . store . player ( seat )
	if player == null or player . faction_id == &'' : return [ ]
	return host . state . alive_seat_id_list ( ) . filter ( func ( other : int ) : return other != seat and host . wuyong . factions ( host , other ) . any ( func ( id ) : return host . wuyong . factions ( host , seat ) . has ( id ) ) )
static func hand_limit ( host : RefCounted , seat : int ) -> int :
	if host . wuyong . active ( host , seat ) : return 5
	if has_skill ( host , seat , 'xiongxin' ) : return maxi ( 0 , host . store . player ( seat ) . health ) + host . wuyong . faction_count ( host )
	if has_skill ( host , seat , 'sangong' ) and host . store . player ( seat ) . is_lord :
		return 3 * same_faction_others ( host , seat ) . size ( ) + 2
	return maxi ( 0 , host . store . player ( seat ) . health )
static func distance_bonus ( host : RefCounted , target : int ) -> int :
	if host . store . player ( target ) . faction_id != &'tianting' : return 0
	for seat in host . state . alive_seat_id_list ( ) :
		if has_skill ( host , seat , 'qiqiang' ) and not host . fairy . protected ( host , target , int ( seat ) , 'skill' ) : return 1
	return 0
static func shang_zone ( seat : int ) -> StringName :
	return Zones . out_of_game ( StringName ( 'longgong_shang_%d' % seat ) )
static func shang_count ( host : RefCounted , seat : int ) -> int :
	var player : RefCounted = host . store . player ( seat )
	return int ( player . hero_runtime . get ( 'shang_count' , 0 ) ) if player != null else 0
static func sanqi_available ( host : RefCounted , seat : int ) -> bool :
	return has_skill ( host , seat , 'qizong' ) and int ( host . store . player ( seat ) . hero_runtime . get ( 'sanqi_disabled_round' , -1 ) ) != int ( host . state . story_runtime . get ( 'round' , 0 ) )
static func push ( host : RefCounted , operation : String , seat : int , targets : Array = [ ] , extra : Dictionary = { } ) -> RefCounted :
	var frame := Frame . new ( )
	frame . source_seat_id = seat
	frame . target_seat_ids = targets . duplicate ( )
	frame . local = extra . duplicate ( true )
	frame . local [ 'operation' ] = operation
	return host . push_frame ( frame )
static func add_shang ( host : RefCounted , seat : int , count : int ) -> void :
	if not has_skill ( host , seat , 'qizong' ) or host . fairy . prevent ( host , seat , seat , 'skill' , 'longyu_shangbin' ) : return
	for _i in range ( maxi ( 0 , count ) ) :
		if shang_count ( host , seat ) >= 13 : return
		host . store . player ( seat ) . hero_runtime [ 'shang_count' ] = shang_count ( host , seat ) + 1
		host . log_event ( &'PHASE_ACTION' , { 'seat_id' : seat , 'action' : 'longgong_shang_added' , 'count' : shang_count ( host , seat ) } )
		if shang_count ( host , seat ) == 13 :
			host . start_death ( seat , -1 , &'longyu_shangbin_13' )
			return
static func play_actions ( host : RefCounted , seat : int ) -> Array :
	if not has_skill ( host , seat , 'longzu' ) or host . store . player ( seat ) . hero_runtime . get ( 'longzu_used' , false ) : return [ ]
	return [ { 'name' : 'longzu' , 'label' : '龙祖 · 龙人寂灭' , 'skill_id' : 'longzu' , 'skill_label' : '龙人寂灭 · 限定' , 'targets' : [ ] , 'card_id' : -1 } ]
static func action_problem ( host : RefCounted , seat : int , decision : Dictionary ) -> String :
	if play_actions ( host , seat ) . is_empty ( ) : return '龙祖已使用或不可发动'
	if not Array ( decision . get ( 'targets' , [ ] ) ) . is_empty ( ) or int ( decision . get ( 'card_id' , -1 ) ) != -1 or not Array ( decision . get ( 'card_ids' , [ ] ) ) . is_empty ( ) : return '龙祖不指定实体牌或自选目标'
	return ''
static func response_helpers ( host : RefCounted , request : RefCounted ) -> Array :
	if request == null : return [ ]
	if request . kind != Enums . ChoiceKind . CHOOSE_CARDS or request . context . get ( 'sangong_done' , false ) : return [ ]
	if not has_skill ( host , request . seat_id , 'sangong' ) or not host . store . player ( request . seat_id ) . is_lord : return [ ]
	var reason : String = str ( request . context . get ( 'reason' , '' ) )
	if reason != 'nullify_window' and str ( request . context . get ( 'need' , '' ) ) not in [ 'sha' , 'shan' , 'tao' ] : return [ ]
	return same_faction_others ( host , request . seat_id )
static func intercept_response ( host : RefCounted , request : RefCounted ) -> bool :
	var helpers := response_helpers ( host , request )
	if helpers . is_empty ( ) : return false
	host . state . pending_request = null
	push ( host , 'sangong' , request . seat_id , [ ] , { 'original_request' : request . to_dict ( ) , 'helpers' : helpers } )
	return true
static func helper_candidates ( host : RefCounted , seat : int , original : Dictionary ) -> Array :
	var context : Dictionary = original . context
	if context . get ( 'reason' , '' ) == 'nullify_window' : return host . nullify_candidates ( seat , int ( context . get ( 'effect_scope_id' , -1 ) ) )
	var need := StringName ( str ( context . get ( 'need' , '' ) ) )
	if need == &'tao' :
		var result : Array = host . hand_card_ids_of_definition ( seat , &'tao' )
		if int ( original . seat_id ) == int ( context . get ( 'dying_seat_id' , -1 ) ) : result . append_array ( host . hand_card_ids_of_definition ( seat , &'jiu' ) )
		return result
	return host . action_validator ( ) . response_card_candidates ( seat , need )
static func state_problem ( host : RefCounted , player : RefCounted ) -> String :
	var runtime : Dictionary = player . hero_runtime
	if not runtime . get ( 'longzu_used' ) is bool or not runtime . get ( 'sanqi_disabled_round' ) is int or not runtime . get ( 'shang_count' ) is int : return '龙公技能状态格式无效'
	if int ( runtime . sanqi_disabled_round ) < -1 or int ( runtime . sanqi_disabled_round ) > int ( host . state . story_runtime . get ( 'round' , 0 ) ) : return '三气归来失效轮次无效'
	if int ( runtime . shang_count ) < 0 or int ( runtime . shang_count ) > 13 : return '殇标记数值无效'
	if not host . zones . cards_in ( shang_zone ( player . seat_id ) ) . is_empty ( ) : return '殇已为标记，不应扣置实体牌'
	if runtime . get ( 'longren_jimie' ) != null and not runtime . longren_jimie is bool : return '龙人寂灭状态无效'
	return ''
