extends RefCounted
const Frame = preload ( 'res://src/rules/skills/boqing_frame.gd' )
const Enums = preload ( 'res://src/data/f2_enums.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
static func push ( host : RefCounted , operation : String , seat : int , extra : Dictionary = { } ) -> RefCounted :
	var frame := Frame . new ( )
	frame . source_seat_id = seat
	frame . local = extra . duplicate ( true )
	frame . local [ 'operation' ] = operation
	return host . push_frame ( frame )
static func immune_indulgence ( host : RefCounted , seat : int , definition : StringName ) -> bool :
	if definition != &'lebusishu' or not host . fairy . has_skill ( host , seat , 'huijian' ) : return false
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : seat , 'action' : 'huijian_immune' , 'skill_id' : 'huijian' } )
	return true
static func used_slash ( host : RefCounted , seat : int ) -> void :
	if not host . fairy . has_skill ( host , seat , 'boqing_quanjian' ) or host . state . turn . turn_seat_id != seat : return
	var runtime : Dictionary = host . store . player ( seat ) . hero_runtime
	if int ( runtime . boqing_slash_turn ) != host . state . turn . turn_number :
		runtime . boqing_slash_turn = host . state . turn . turn_number
		runtime . boqing_slash_count = 0
	runtime . boqing_slash_count += 1
	if host . state . turn . phase == Enums . Phase . PLAY : push ( host , 'draw_offer' , seat )
static func turn_end ( host : RefCounted , seat : int ) -> void :
	if not host . fairy . has_skill ( host , seat , 'boqing_quanjian' ) : return
	var runtime : Dictionary = host . store . player ( seat ) . hero_runtime
	var count : int = int ( runtime . boqing_slash_count ) if int ( runtime . boqing_slash_turn ) == host . state . turn . turn_number else 0
	if host . fairy . prevent ( host , seat , seat , 'skill' , 'boqing_quanjian' ) : return
	draw ( host , seat , maxi ( 0 , 5 - count ) , &'boqing_quanjian_end' )
static func draw ( host : RefCounted , seat : int , count : int , reason : StringName ) -> void :
	if count <= 0 : return
	var result : RefCounted = host . zones . draw_cards ( seat , count , reason )
	host . log_event ( &'CARDS_DRAWN' , { 'seat_id' : seat , 'requested' : count , 'count' : result . drawn_card_ids . size ( ) , 'card_ids' : Array ( result . drawn_card_ids ) , 'reason' : String ( reason ) , 'draw_summary' : true } )
static func escape_candidates ( host : RefCounted , seat : int ) -> Array :
	return host . jiantian . discard_candidates ( host , host . zones . cards_in ( Zones . hand ( seat ) ) ) . filter ( func ( id : int ) : return host . action_validator ( ) . is_slash_definition ( host . instance_definition_id ( id ) ) )
static func state_problem ( player : RefCounted ) -> String :
	var runtime : Dictionary = player . hero_runtime
	if not runtime . get ( 'boqing_slash_turn' ) is int or int ( runtime . boqing_slash_turn ) < -1 or not runtime . get ( 'boqing_slash_count' ) is int or int ( runtime . boqing_slash_count ) < 0 : return '薄青拳剑计数无效'
	return ''
