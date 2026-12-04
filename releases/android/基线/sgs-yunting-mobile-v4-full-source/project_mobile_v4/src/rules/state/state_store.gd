extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const ZoneStateScript = preload ( 'res://src/rules/zones/zone_state.gd' )
const PlayerStateScript = preload ( 'res://src/rules/state/player_state.gd' )
const TransientPoolScript = preload ( 'res://src/rules/state/transient_pool.gd' )
var state : RefCounted
func _init ( p_state : RefCounted ) -> void :
	state = p_state
func create_fixed_zones ( ) -> void :
	create_zone ( ZoneIds . MAIN_DECK , CardEnums . ZoneKind . MAIN_DECK )
	create_zone ( ZoneIds . DISCARD_PILE , CardEnums . ZoneKind . DISCARD_PILE )
	create_zone ( ZoneIds . PROCESSING , CardEnums . ZoneKind . PROCESSING )
func create_zone (
	zone_id : StringName ,
	kind : int ,
	owner_seat_id : int = -1 ,
	source_id : StringName = &''
) -> RefCounted :
	if state . zones . has ( zone_id ) :
		push_error ( '区域 ID 重复：%s' % String ( zone_id ) )
		return null
	var zone : RefCounted = ZoneStateScript . new ( )
	zone . setup ( zone_id , kind , owner_seat_id , source_id )
	state . zones [ zone_id ] = zone
	return zone
func create_out_of_game_zone ( source_id : StringName ) -> RefCounted :
	return create_zone ( ZoneIds . out_of_game ( source_id ) , CardEnums . ZoneKind . OUT_OF_GAME , -1 , source_id )
func create_player ( seat_id : int , label : StringName ) -> RefCounted :
	if state . players . has ( seat_id ) :
		push_error ( '席位 ID 重复：%d' % seat_id )
		return null
	var player : RefCounted = PlayerStateScript . new ( )
	player . setup ( seat_id , label )
	state . players [ seat_id ] = player
	create_zone ( player . hand_zone_id , CardEnums . ZoneKind . HAND , seat_id )
	create_zone ( player . equipment_zone_id , CardEnums . ZoneKind . EQUIPMENT , seat_id )
	create_zone ( player . treasure_zone_id , CardEnums . ZoneKind . TREASURE , seat_id )
	create_zone ( player . judgment_zone_id , CardEnums . ZoneKind . JUDGMENT , seat_id )
	return player
func register_card ( instance : RefCounted ) -> bool :
	if instance == null :
		return false
	if state . cards . has ( instance . instance_id ) :
		push_error ( '实体牌 ID 重复：%d' % instance . instance_id )
		return false
	state . cards [ instance . instance_id ] = instance
	instance . current_zone_id = &''
	return true
func zone ( zone_id : StringName ) -> RefCounted :
	return state . zone ( zone_id )
func card ( instance_id : int ) -> RefCounted :
	return state . card ( instance_id )
func player ( seat_id : int ) -> RefCounted :
	return state . player ( seat_id )
func place_initial_cards ( instances : Array , zone_id : StringName ) -> bool :
	var target := zone ( zone_id )
	if target == null :
		push_error ( '初始放置的目标区域不存在：%s' % String ( zone_id ) )
		return false
	for instance in instances :
		if instance . current_zone_id != &'' :
			push_error ( '实体牌 %d 已被放置到 %s' % [ instance . instance_id , String ( instance . current_zone_id ) ] )
			return false
	for instance in instances :
		target . append_card ( instance . instance_id )
		instance . current_zone_id = target . zone_id
	return true
func apply_move_plan ( plan : RefCounted ) -> bool :
	if not _plan_is_consistent ( plan ) :
		return false
	var source := zone ( plan . source_zone_id )
	var target := zone ( plan . target_zone_id )
	for card_id in plan . moved_card_ids :
		source . remove_card ( card_id )
	for card_id in plan . displaced_card_ids :
		target . remove_card ( card_id )
	for card_id in plan . moved_card_ids :
		target . append_card ( card_id )
		card ( card_id ) . current_zone_id = target . zone_id
	if not plan . displaced_card_ids . is_empty ( ) :
		var displaced_target := zone ( plan . displaced_target_zone_id )
		for card_id in plan . displaced_card_ids :
			displaced_target . append_card ( card_id )
			card ( card_id ) . current_zone_id = displaced_target . zone_id
	_apply_pool_plan ( plan )
	state . revision += 1
	return true
func _apply_pool_plan ( plan : RefCounted ) -> void :
	var pool_id : int = int ( plan . transient_pool_id )
	if pool_id <= 0 or String ( plan . transient_pool_mode ) == '' :
		return
	var mode := String ( plan . transient_pool_mode )
	if mode == 'create' :
		var pool : RefCounted = TransientPoolScript . new ( )
		pool . setup (
			pool_id , int ( plan . pool_owner_frame_id ) , int ( plan . pool_source_card_id ) ,
			int ( plan . pool_source_seat_id ) , Array ( plan . pool_initial_card_ids )
		)
		pool . scope_id = int ( plan . pool_scope_id )
		state . transient_pools [ pool_id ] = pool
		for card_id in plan . moved_card_ids :
			card ( int ( card_id ) ) . transient_pool_id = pool_id
		return
	var pool_existing : RefCounted = state . transient_pool ( int ( pool_id ) )
	if pool_existing == null :
		return
	if mode == 'extend' :
		for card_id in plan . moved_card_ids :
			pool_existing . initial_card_ids . append ( int ( card_id ) )
			pool_existing . remaining_card_ids . append ( int ( card_id ) )
			card ( int ( card_id ) ) . transient_pool_id = pool_id
		pool_existing . initial_card_ids . sort ( )
		pool_existing . remaining_card_ids . sort ( )
		return
	for card_id in plan . moved_card_ids :
		pool_existing . remove_member ( int ( card_id ) )
		card ( int ( card_id ) ) . transient_pool_id = 0
	if mode == 'clear' :
		pool_existing . closed = true
func _plan_is_consistent ( plan : RefCounted ) -> bool :
	var source := zone ( plan . source_zone_id )
	var target := zone ( plan . target_zone_id )
	if source == null or target == null :
		push_error ( '移动计划的区域不存在' )
		return false
	if plan . moved_card_ids . is_empty ( ) :
		push_error ( '移动计划没有待移动的牌' )
		return false
	var seen := { }
	for card_id in plan . moved_card_ids :
		if seen . has ( card_id ) :
			push_error ( '移动计划内重复指定实体牌：%d' % card_id )
			return false
		seen [ card_id ] = true
		if not source . has_card ( card_id ) :
			push_error ( '移动计划的来源区域不含实体牌 %d' % card_id )
			return false
		var instance := card ( card_id )
		if instance == null or instance . current_zone_id != source . zone_id :
			push_error ( '移动计划与实体牌 %d 的当前区域不一致' % card_id )
			return false
	for card_id in plan . displaced_card_ids :
		if seen . has ( card_id ) :
			push_error ( '被顶替牌与待移入牌重复：%d' % card_id )
			return false
		if card ( card_id ) == null :
			push_error ( '被顶替牌 %d 不是已登记的实体牌' % card_id )
			return false
		if not target . has_card ( card_id ) :
			push_error ( '被顶替牌 %d 不在目标区域' % card_id )
			return false
	if not plan . displaced_card_ids . is_empty ( ) and zone ( plan . displaced_target_zone_id ) == null :
		push_error ( '被顶替牌的处置区域不存在' )
		return false
	return _pool_plan_is_consistent ( plan )
func _pool_plan_is_consistent ( plan : RefCounted ) -> bool :
	var pool_id : int = int ( plan . transient_pool_id )
	var mode := String ( plan . transient_pool_mode )
	if pool_id <= 0 or mode == '' :
		return true
	if plan . target_zone_id != ZoneIds . PROCESSING and mode == 'create' :
		push_error ( '池创建只允许在亮出进入处理区时进行' )
		return false
	if mode == 'create' :
		if Array ( plan . pool_initial_card_ids ) . size ( ) != plan . moved_card_ids . size ( ) :
			push_error ( '池创建时初始成员与本次移入的牌不一致' )
			return false
		return true
	var pool : RefCounted = state . transient_pool ( pool_id )
	if pool == null :
		push_error ( '池不存在：%d' % pool_id )
		return false
	if bool ( pool . closed ) :
		push_error ( '池已关闭：%d' % pool_id )
		return false
	if mode == 'extend' :
		if plan . source_zone_id != ZoneIds . MAIN_DECK or plan . target_zone_id != ZoneIds . PROCESSING or pool . initial_card_ids . size ( ) != pool . remaining_card_ids . size ( ) : return false
		if pool . owner_frame_id != plan . pool_owner_frame_id or pool . source_card_id != plan . pool_source_card_id or pool . source_seat_id != plan . pool_source_seat_id or pool . scope_id != plan . pool_scope_id : return false
		if plan . pool_initial_card_ids . size ( ) != plan . moved_card_ids . size ( ) : return false
		for card_id in plan . moved_card_ids :
			if pool . initial_card_ids . has ( card_id ) or card ( card_id ) . transient_pool_id != 0 or not plan . pool_initial_card_ids . has ( card_id ) : return false
		return true
	for card_id in plan . moved_card_ids :
		if not pool . has_member ( card_id ) :
			push_error ( '实体牌 %d 不是池 %d 的剩余成员' % [ card_id , pool_id ] )
			return false
		var instance := card ( card_id )
		if instance == null or int ( instance . transient_pool_id ) != pool_id :
			push_error ( '实体牌 %d 的池标签与池 %d 不一致' % [ card_id , pool_id ] )
			return false
	if mode == 'take' :
		var target_player := zone ( plan . target_zone_id )
		if target_player == null or target_player . kind != CardEnums . ZoneKind . HAND :
			push_error ( '取牌只能从池移入手牌区' )
			return false
	return true
func zone_size ( zone_id : StringName ) -> int :
	var target := zone ( zone_id )
	if target == null :
		return -1
	return target . size ( )
