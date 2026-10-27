extends RefCounted
const Frame = preload ( 'res://src/rules/skills/qinbaisheng_frame.gd' )
const Enums = preload ( 'res://src/data/f2_enums.gd' )
static func push ( host : RefCounted , operation : String , seat : int , extra : Dictionary = { } ) -> RefCounted :
	var frame := Frame . new ( )
	frame . source_seat_id = seat
	frame . local = extra . duplicate ( true )
	frame . local [ 'operation' ] = operation
	return host . push_frame ( frame )
static func play_start ( host : RefCounted , seat : int ) -> void :
	if not host . fairy . has_skill ( host , seat , 'hunya' ) : return
	host . store . player ( seat ) . hero_runtime [ 'hunya_remaining' ] = 0
	push ( host , 'hunya' , seat )
static func consume_use ( host : RefCounted , seat : int ) -> bool :
	if host . state . turn . turn_seat_id != seat or host . state . turn . phase != Enums . Phase . PLAY or not host . fairy . has_skill ( host , seat , 'hunya' ) : return false
	var runtime : Dictionary = host . store . player ( seat ) . hero_runtime
	if int ( runtime . get ( 'hunya_remaining' , 0 ) ) <= 0 : return false
	runtime . hunya_remaining -= 1
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : seat , 'action' : 'hunya_consumed' , 'remaining' : runtime . hunya_remaining } )
	return true
static func play_actions ( host : RefCounted , seat : int ) -> Array :
	if not host . fairy . has_skill ( host , seat , 'quanjian' ) or host . store . player ( seat ) . hero_runtime . get ( 'quanjian_used' , false ) : return [ ]
	if targets ( host , seat ) . is_empty ( ) : return [ ]
	return [ { 'name' : 'quanjian' , 'label' : '拳剑' , 'skill_id' : 'quanjian' , 'skill_label' : '拳剑 · 限定' , 'targets' : [ ] , 'card_id' : -1 } ]
static func targets ( host : RefCounted , seat : int ) -> Array :
	return host . state . alive_seat_id_list ( ) . filter ( func ( other : int ) : return other != seat )
static func action_problem ( host : RefCounted , seat : int , decision : Dictionary ) -> String :
	if play_actions ( host , seat ) . is_empty ( ) : return '拳剑已使用或不可发动'
	if int ( decision . get ( 'card_id' , -1 ) ) != -1 or not Array ( decision . get ( 'card_ids' , [ ] ) ) . is_empty ( ) or not Array ( decision . get ( 'targets' , [ ] ) ) . is_empty ( ) : return '拳剑在发动后单独选择目标，不提交实体牌'
	return ''
static func note_hit ( host : RefCounted , damage : RefCounted ) -> void :
	var parent : RefCounted = host . stack . find ( int ( damage . local . get ( 'quanjian_frame_id' , -1 ) ) )
	if parent == null or parent . kind_token ( ) != 'QINBAISHENG' or int ( damage . local . get ( 'applied_amount' , 0 ) ) <= 0 : return
	parent . local [ 'hits' ] = int ( parent . local . get ( 'hits' , 0 ) ) + 1
	host . log_event ( &'PHASE_ACTION' , { 'seat_id' : parent . source_seat_id , 'action' : 'quanjian_hit' , 'hits' : parent . local . hits , 'next_damage' : int ( parent . local . hits ) + 1 } )
static func on_death ( host : RefCounted , victim : int , killer : int ) -> void :
	var player : RefCounted = host . store . player ( victim )
	if player == null or not player . hero_runtime . get ( 'skills' , [ ] ) . has ( 'tongfeng' ) or killer == victim : return
	var other : RefCounted = host . store . player ( killer )
	if other == null or not other . alive : return
	push ( host , 'tongfeng' , victim , { 'killer' : killer } )
static func state_problem ( player : RefCounted ) -> String :
	var runtime : Dictionary = player . hero_runtime
	if not runtime . get ( 'quanjian_used' ) is bool or not runtime . get ( 'hunya_remaining' ) is int or int ( runtime . hunya_remaining ) < 0 : return '秦百胜技能状态无效'
	return ''
