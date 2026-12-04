extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const ModeRepositoryScript = preload ( 'res://src/data/mode_repository.gd' )
const VictoryStrategyScript = preload ( 'res://src/rules/victory/classic_identity_victory.gd' )
const SessionKernelScript = preload ( 'res://src/rules/state/session_kernel.gd' )
const BootstrapResultScript = preload ( 'res://src/rules/state/session_bootstrap_result.gd' )
const DecisionResultScript = preload ( 'res://src/rules/settlement/decision_result.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const DEFAULT_HERO_MAX_HEALTH := 4
const HERO_PLACEHOLDER := &''
static func bootstrap (
	state : RefCounted ,
	store : RefCounted ,
	zones : RefCounted ,
	catalog : RefCounted ,
	rng : RefCounted ,
	journal : RefCounted ,
	options : Dictionary = { }
) -> RefCounted :
	var result : RefCounted = BootstrapResultScript . new ( )
	var mode_id : StringName = options . get ( 'mode_id' , &'classic_identity_5' )
	var mode : RefCounted = ModeRepositoryScript . by_id ( mode_id )
	if mode == null :
		result . fail ( '未知模式 ID：%s（F2 只实现 classic_identity_5 与 classic_identity_8）' % String ( mode_id ) )
		return result
	var player_count : int = state . players . size ( )
	if not mode . supports_player_count ( player_count ) :
		result . fail ( '模式 %s 不支持 %d 人局（允许 %d..%d）' % [
			String ( mode_id ) , player_count , mode . min_players , mode . max_players ,
		] )
		return result
	result . mode_id = mode_id
	state . mode_id = mode_id
	if not state . is_test_session :
		for forbidden in [ 'identity_of_seat' , 'hand_fill' , 'hand_fill_seat_id' , 'deal_starting_hands' ] :
			if options . has ( forbidden ) :
				result . fail (
					'正式入口拒绝测试置景参数「%s」（GAP-008 / B 第 9 章：测试边界只经专用测试入口）'
					% forbidden
				)
				return result
	var assignment := _assign_identities ( state , store , rng , mode , options )
	if not assignment . ok :
		result . fail ( assignment . message )
		return result
	result . lord_seat_id = assignment . lord_seat_id
	result . identity_of_seat = assignment . identity_of_seat
	var test_heroes_by_seat := { }
	if not state . is_test_session and options . has ( 'test_heroes' ) :
		result . fail ( '正式入口拒绝测试占位角色配置（GAP-008 / B 第 9 章）' )
		return result
	if state . is_test_session :
		var rows : Variant = options . get ( 'test_heroes' , [ ] )
		if rows is Array :
			for row in rows :
				if row is Dictionary :
					var row_dict : Dictionary = row
					test_heroes_by_seat [ int ( row_dict . get ( 'seat_id' , -1 ) ) ] = row_dict
	var original_catalog : RefCounted = load ( 'res://src/data/hero_catalog.gd' ) . new ( )
	if not original_catalog . load_default ( ) :
		result . fail ( '原创武将目录无效' )
		return result
	for row in options . get ( 'original_heroes' , [ ] ) :
		var hero : Dictionary = original_catalog . find ( str ( row . get ( 'hero_id' , '' ) ) )
		var seat := int ( row . get ( 'seat_id' , -1 ) )
		if hero . is_empty ( ) or not hero . playable or store . player ( seat ) == null or test_heroes_by_seat . has ( seat ) :
			result . fail ( '原创武将配置无效或尚未开放' )
			return result
		test_heroes_by_seat [ seat ] = hero
	for seat_id in state . seat_id_list ( ) :
		var player : RefCounted = store . player ( int ( seat_id ) )
		var row : Dictionary = test_heroes_by_seat . get ( int ( seat_id ) , { } )
		var base_health : int = int ( row . get ( 'max_health' , DEFAULT_HERO_MAX_HEALTH ) )
		if row . has ( 'hero_id' ) :
			player . hero_id = StringName ( str ( row [ 'hero_id' ] ) )
		elif player . hero_id == &'' :
			player . hero_id = HERO_PLACEHOLDER
		if row . has ( 'label' ) :
			player . label = StringName ( str ( row [ 'label' ] ) )
		if row . has ( 'faction_id' ) :
			player . faction_id = StringName ( str ( row [ 'faction_id' ] ) )
		if row . has ( 'gender' ) :
			player . gender = int ( row [ 'gender' ] )
		if player . is_lord :
			base_health += int ( mode . lord_max_health_bonus )
		player . setup_health ( base_health )
		result . max_health_of_seat [ int ( seat_id ) ] = base_health
	var hand_size : int = int ( options . get ( 'starting_hand_size' , mode . starting_hand_size ) )
	result . starting_hand_size = hand_size
	var deal : bool = bool ( options . get ( 'deal_starting_hands' , true ) )
	if deal :
		for seat_id in state . seat_id_list ( ) :
			zones . draw_cards ( int ( seat_id ) , hand_size , &'starting_hand' )
	var hand_fill : Variant = options . get ( 'hand_fill' , [ ] )
	if hand_fill is Array :
		var fill_ids : Array = [ ]
		for card_id in hand_fill :
			fill_ids . append ( int ( card_id ) )
		fill_ids . sort ( )
		if not fill_ids . is_empty ( ) :
			var seat_id := int ( options . get ( 'hand_fill_seat_id' , assignment . lord_seat_id ) )
			var player : RefCounted = store . player ( seat_id )
			if player == null :
				result . fail ( 'hand_fill 的目标席位不存在：%d' % seat_id )
				return result
			var movable : Array = [ ]
			for card_id in fill_ids :
				var instance : RefCounted = store . card ( card_id )
				if instance == null :
					continue
				if instance . current_zone_id == ZoneIds . MAIN_DECK :
					movable . append ( card_id )
			if not movable . is_empty ( ) :
				var move : RefCounted = zones . move_cards ( zones . make_request (
					ZoneIds . MAIN_DECK , player . hand_zone_id , movable , &'setup_hand_fill' , false
				) )
				if not move . ok :
					result . fail ( 'hand_fill 失败：%s' % move . message )
					return result
	var strategy : RefCounted = VictoryStrategyScript . new ( )
	strategy . setup ( mode )
	var kernel : RefCounted = SessionKernelScript . new (
		state , store , zones , catalog , rng , journal , mode , strategy
	)
	result . kernel = kernel
	if not kernel . fairy . setup ( kernel ) :
		result . fail ( '原创武将初始状态装配失败' )
		return result
	result . ok = true
	journal . append ( EventJournalScript . EVENT_SESSION_STARTED , {
		'mode_id' : String ( mode_id ) ,
		'player_count' : player_count ,
		'lord_seat_id' : result . lord_seat_id ,
		'is_test_session' : state . is_test_session ,
		'strategy_id' : String ( strategy . strategy_id ) ,
		'kernel_ready' : kernel != null ,
	} )
	return result
static func make_decision_result ( ) -> RefCounted :
	return DecisionResultScript . new ( )
static func _assign_identities (
	state : RefCounted ,
	store : RefCounted ,
	rng : RefCounted ,
	mode : RefCounted ,
	options : Dictionary
) -> RefCounted :
	var result : RefCounted = BootstrapResultScript . new ( )
	var seats : Array = state . seat_id_list ( )
	var explicit : Variant = options . get ( 'identity_of_seat' , null )
	var pool : Array = [ ]
	if explicit is Dictionary and not ( explicit as Dictionary ) . is_empty ( ) :
		var map : Dictionary = explicit
		for seat_id in seats :
			if not map . has ( int ( seat_id ) ) :
				result . fail ( '显式身份配置缺少席位 %d' % int ( seat_id ) )
				return result
			pool . append ( StringName ( str ( map [ int ( seat_id ) ] ) ) )
	else :
		var counts : Dictionary = mode . identity_count ( seats . size ( ) )
		var keys : Array = counts . keys ( )
		keys . sort ( )
		for identity_id in keys :
			for _index in range ( int ( counts [ identity_id ] ) ) :
				pool . append ( StringName ( str ( identity_id ) ) )
		pool = rng . shuffled ( pool )
	if pool . size ( ) != seats . size ( ) :
		result . fail ( '身份数量 %d 与席位数量 %d 不一致' % [ pool . size ( ) , seats . size ( ) ] )
		return result
	var lord_seat_id := -1
	for index in range ( seats . size ( ) ) :
		var seat_id := int ( seats [ index ] )
		var identity_id : StringName = StringName ( str ( pool [ index ] ) )
		var player : RefCounted = store . player ( seat_id )
		if player == null :
			result . fail ( '席位 %d 不存在' % seat_id )
			return result
		player . identity_id = identity_id
		player . camp_id = mode . camp_of_identity ( identity_id )
		if player . camp_id == &'' :
			result . fail ( '身份 %s 在模式 %s 中没有阵营映射' % [
				String ( identity_id ) , String ( mode . mode_id ) ,
			] )
			return result
		player . is_lord = mode . is_lord_identity ( identity_id )
		if player . is_lord :
			player . identity_reveal = F2Enums . IdentityReveal . PUBLIC
			lord_seat_id = seat_id
		else :
			player . identity_reveal = F2Enums . IdentityReveal . HIDDEN
		result . identity_of_seat [ seat_id ] = identity_id
	if options . has ( 'lord_seat_id' ) :
		lord_seat_id = int ( options [ 'lord_seat_id' ] )
	if lord_seat_id < 0 :
		result . fail ( '身份分配未产生主公位（模式 %s）' % String ( mode . mode_id ) )
		return result
	result . lord_seat_id = lord_seat_id
	result . ok = true
	return result
