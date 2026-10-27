extends RefCounted
var _effect_host_ref : WeakRef
func bind_effect_host ( host : RefCounted ) -> void :
	_effect_host_ref = weakref ( host )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const ZoneMovePlanScript = preload ( 'res://src/rules/zones/zone_move_plan.gd' )
const ZoneMoveRequestScript = preload ( 'res://src/rules/zones/zone_move_request.gd' )
const ZoneMoveResultScript = preload ( 'res://src/rules/zones/zone_move_result.gd' )
const DrawResultScript = preload ( 'res://src/rules/zones/draw_result.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
var _store : RefCounted
var _catalog : RefCounted
var _rng : RefCounted
var _journal : RefCounted
func _init (
	store : RefCounted ,
	catalog : RefCounted ,
	rng : RefCounted ,
	journal : RefCounted
) -> void :
	_store = store
	_catalog = catalog
	_rng = rng
	_journal = journal
func make_request (
	source_zone_id : StringName ,
	target_zone_id : StringName ,
	card_ids : Array ,
	reason : StringName = &'unspecified' ,
	allow_equipment_replacement : bool = false
) -> RefCounted :
	var request : RefCounted = ZoneMoveRequestScript . new ( )
	request . setup (
		source_zone_id , target_zone_id , card_ids , reason , allow_equipment_replacement
	)
	return request
func move_cards ( request : RefCounted ) -> RefCounted :
	var result : RefCounted = ZoneMoveResultScript . new ( )
	result . setup_zones ( request . source_zone_id , request . target_zone_id )
	var revision := int ( _store . state . revision )
	var problems : PackedStringArray = PackedStringArray ( )
	var codes : Array = [ ]
	var source : RefCounted = _store . zone ( request . source_zone_id )
	var target : RefCounted = _store . zone ( request . target_zone_id )
	if source == null :
		problems . append ( '来源区域不存在：%s' % String ( request . source_zone_id ) )
		codes . append ( ZoneMoveResultScript . ERROR_UNKNOWN_SOURCE_ZONE )
	if target == null :
		problems . append ( '目标区域不存在：%s' % String ( request . target_zone_id ) )
		codes . append ( ZoneMoveResultScript . ERROR_UNKNOWN_TARGET_ZONE )
	if request . card_ids . is_empty ( ) :
		problems . append ( '请求未指定任何实体牌' )
		codes . append ( ZoneMoveResultScript . ERROR_EMPTY_REQUEST )
	if source != null and target != null and source . zone_id == target . zone_id :
		problems . append ( '来源与目标区域相同：%s' % String ( source . zone_id ) )
		codes . append ( ZoneMoveResultScript . ERROR_SAME_ZONE )
	var requested := { }
	for card_id in request . card_ids :
		if requested . has ( card_id ) :
			problems . append ( '同一请求内重复指定实体牌：%d' % card_id )
			codes . append ( ZoneMoveResultScript . ERROR_DUPLICATE_CARD_ID )
		requested [ card_id ] = true
	var moved : Array = [ ]
	if source != null :
		for card_id in request . card_ids :
			var instance : RefCounted = _store . card ( card_id )
			if instance == null :
				problems . append ( '实体牌不存在：%d' % card_id )
				codes . append ( ZoneMoveResultScript . ERROR_UNKNOWN_CARD )
				continue
			if instance . current_zone_id != source . zone_id or not source . has_card ( card_id ) :
				problems . append ( '实体牌 %d 当前不在来源区域 %s（实际 %s）' % [
					card_id , String ( source . zone_id ) , String ( instance . current_zone_id ) ,
				] )
				codes . append ( ZoneMoveResultScript . ERROR_CARD_NOT_IN_SOURCE )
				continue
			moved . append ( instance )
	var displaced : Array [ int ] = [ ]
	if target != null :
		for instance in moved :
			var type_problem := _type_problem ( target , instance )
			if type_problem != '' :
				problems . append ( type_problem )
				codes . append ( ZoneMoveResultScript . ERROR_TYPE_NOT_ALLOWED )
		if target . kind == CardEnums . ZoneKind . EQUIPMENT :
			var capacity_problems := _equipment_capacity_problems ( target , moved , request , codes , displaced )
			for message in capacity_problems :
				problems . append ( message )
	var pool_problem := _pool_problem ( request , source , target , moved )
	if pool_problem != '' :
		problems . append ( pool_problem )
		codes . append ( ZoneMoveResultScript . ERROR_INVALID_ARGUMENT )
	if not problems . is_empty ( ) :
		var first_code : StringName = ZoneMoveResultScript . ERROR_INVALID_ARGUMENT
		if not codes . is_empty ( ) :
			first_code = StringName ( str ( codes [ 0 ] ) )
		result . fail ( first_code , '；' . join ( problems ) , revision )
		return result
	var effect_host : RefCounted = _effect_host_ref . get_ref ( ) if _effect_host_ref != null else null
	if effect_host != null and not effect_host . is_finished_session ( ) :
		var allowed : Array = effect_host . fairy . before_move ( effect_host , request )
		allowed = effect_host . jiantian . before_move ( effect_host , request , allowed )
		moved = moved . filter ( func ( instance : RefCounted ) : return allowed . has ( instance . instance_id ) )
		if moved . is_empty ( ) :
			result . succeed ( revision , int ( _store . state . revision ) )
			return result
	var order : Array [ int ] = [ ]
	for instance in moved :
		order . append ( instance . instance_id )
	var plan : RefCounted = ZoneMovePlanScript . new ( )
	plan . source_zone_id = source . zone_id
	plan . target_zone_id = target . zone_id
	plan . moved_card_ids = order
	plan . displaced_card_ids = displaced
	plan . displaced_target_zone_id = ZoneIds . DISCARD_PILE if not displaced . is_empty ( ) else &''
	plan . reason = request . reason
	plan . actor_seat_id = request . actor_seat_id
	plan . transient_pool_id = int ( request . transient_pool_id )
	plan . transient_pool_mode = request . transient_pool_mode
	plan . pool_initial_card_ids = request . pool_initial_card_ids . duplicate ( )
	plan . pool_owner_frame_id = int ( request . pool_owner_frame_id )
	plan . pool_source_card_id = int ( request . pool_source_card_id )
	plan . pool_source_seat_id = int ( request . pool_source_seat_id )
	plan . pool_scope_id = int ( request . pool_scope_id )
	if not _store . apply_move_plan ( plan ) :
		result . fail (
			ZoneMoveResultScript . ERROR_INVALID_ARGUMENT ,
			'内部一致性检查未通过，未提交任何修改' ,
			revision
		)
		return result
	result . moved_card_ids . assign ( order )
	result . displaced_card_ids . assign ( displaced )
	result . succeed ( revision , int ( _store . state . revision ) )
	var payload := {
		'source_zone_id' : String ( source . zone_id ) ,
		'target_zone_id' : String ( target . zone_id ) ,
		'count' : order . size ( ) ,
		'displaced_card_ids' : Array ( displaced ) ,
		'reason' : String ( request . reason ) ,
		'actor_seat_id' : request . actor_seat_id ,
		'context' : request . context . duplicate ( true ) ,
		'masked_public_projection' : request . masked_public_projection ,
		'revision' : int ( _store . state . revision ) ,
	}
	if request . masked_public_projection :
		payload [ 'cards_masked' ] = true
		payload [ 'authoritative_card_ids' ] = Array ( order )
		payload [ 'public_card_ids' ] = [ ]
		payload [ 'public_projection_note' ] = '面朝下移牌：公共记录不含实体 ID / 牌名 / 花色 / 点数'
	else :
		payload [ 'card_ids' ] = Array ( order )
		payload [ 'cards_masked' ] = false
		payload [ 'public_card_ids' ] = Array ( order )
		payload [ 'public_projection_note' ] = ''
	_journal . append ( EventJournalScript . EVENT_ZONE_MOVE , payload )
	_notify_equipment_left ( effect_host , source , order )
	_notify_equipment_left ( effect_host , target , displaced )
	if effect_host != null : effect_host . fairy . after_move ( effect_host , request , order )
	if effect_host != null : effect_host . wuyong . after_move ( effect_host )
	return result
func _notify_equipment_left ( effect_host : RefCounted , zone : RefCounted , card_ids : Array ) -> void :
	if effect_host == null or effect_host . is_finished_session ( ) : return
	if zone . kind != CardEnums . ZoneKind . EQUIPMENT or zone . owner_seat_id < 1 : return
	for card_id in card_ids :
		var instance : RefCounted = _store . card ( int ( card_id ) )
		var definition : RefCounted = _catalog . definition ( instance . definition_id ) if instance != null else null
		if definition != null and definition . card_class == CardEnums . CardClass . EQUIPMENT :
			effect_host . on_equipment_left ( int ( card_id ) , int ( zone . owner_seat_id ) )
func group_by_source_zone ( card_ids : Array ) -> Dictionary :
	var groups := { }
	for raw in card_ids :
		var card_id := int ( raw )
		var instance : RefCounted = _store . card ( card_id )
		var zone_id : StringName = &''
		if instance != null :
			zone_id = instance . current_zone_id
		if not groups . has ( zone_id ) :
			groups [ zone_id ] = [ ]
		groups [ zone_id ] . append ( card_id )
	for zone_id in groups . keys ( ) :
		var batch : Array = groups [ zone_id ]
		batch . sort ( )
	return groups
func make_empty_success ( zone_id : StringName , reason : StringName = &'noop' ) -> RefCounted :
	var result : RefCounted = ZoneMoveResultScript . new ( )
	var revision := int ( _store . state . revision )
	result . setup_zones ( zone_id , zone_id )
	result . succeed ( revision , revision )
	result . message = '无待移动的牌（%s）' % String ( reason )
	return result
func reshuffle_discard_into_main_deck ( reason : StringName = &'reshuffle' ) -> RefCounted :
	var result : RefCounted = ZoneMoveResultScript . new ( )
	result . setup_zones ( ZoneIds . DISCARD_PILE , ZoneIds . MAIN_DECK )
	var revision := int ( _store . state . revision )
	var deck : RefCounted = _store . zone ( ZoneIds . MAIN_DECK )
	var discard : RefCounted = _store . zone ( ZoneIds . DISCARD_PILE )
	if deck == null or discard == null :
		result . fail ( ZoneMoveResultScript . ERROR_INVALID_ARGUMENT , '主牌堆或弃牌堆区域不存在' , revision )
		return result
	if deck . size ( ) > 0 :
		result . fail (
			ZoneMoveResultScript . ERROR_INVALID_ARGUMENT ,
			'主牌堆非空（%d 张）：规范只在主牌堆为空且仍需摸牌时重洗弃牌堆' % deck . size ( ) ,
			revision
		)
		return result
	var discard_before : int = discard . size ( )
	if discard_before == 0 :
		_journal . append ( EventJournalScript . EVENT_SHUFFLE , {
			'discard_before' : 0 ,
			'deck_after' : deck . size ( ) ,
			'moved' : 0 ,
			'skipped' : true ,
			'reason' : String ( reason ) ,
		} )
		result . succeed ( revision , revision )
		return result
	var shuffled : Array [ int ] = _rng . shuffled_ints ( discard . card_ids_copy ( ) )
	var plan : RefCounted = ZoneMovePlanScript . new ( )
	plan . source_zone_id = ZoneIds . DISCARD_PILE
	plan . target_zone_id = ZoneIds . MAIN_DECK
	plan . moved_card_ids = shuffled
	plan . displaced_target_zone_id = &''
	plan . reason = &'reshuffle'
	plan . actor_seat_id = -1
	if not _store . apply_move_plan ( plan ) :
		result . fail ( ZoneMoveResultScript . ERROR_INVALID_ARGUMENT , '内部一致性检查未通过，未提交任何修改' , revision )
		return result
	result . moved_card_ids . assign ( shuffled )
	result . succeed ( revision , int ( _store . state . revision ) )
	_journal . append ( EventJournalScript . EVENT_SHUFFLE , {
		'discard_before' : discard_before ,
		'deck_after' : deck . size ( ) ,
		'moved' : shuffled . size ( ) ,
		'skipped' : false ,
		'reason' : String ( reason ) ,
	} )
	return result
func draw_cards ( seat_id : int , count : int , reason : StringName = &'draw' ) -> RefCounted :
	var result : RefCounted = DrawResultScript . new ( )
	result . revision_before = int ( _store . state . revision )
	if count < 0 :
		result . ok = false
		result . error_code = ZoneMoveResultScript . ERROR_INVALID_ARGUMENT
		result . message = '摸牌数量不能为负数：%d' % count
		result . revision_after = result . revision_before
		return result
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		result . ok = false
		result . error_code = ZoneMoveResultScript . ERROR_INVALID_ARGUMENT
		result . message = '席位不存在：%d' % seat_id
		result . revision_after = result . revision_before
		return result
	var remaining := count
	while remaining > 0 :
		var deck : RefCounted = _store . zone ( ZoneIds . MAIN_DECK )
		if deck . size ( ) == 0 :
			var reshuffle := reshuffle_discard_into_main_deck ( &'auto_reshuffle_before_draw' )
			if not reshuffle . ok :
				result . ok = false
				result . error_code = reshuffle . error_code
				result . message = reshuffle . message
				result . revision_after = int ( _store . state . revision )
				return result
			if reshuffle . moved_card_ids . size ( ) > 0 :
				result . reshuffle_count += 1
		if deck . size ( ) == 0 :
			result . empty_draw_count += remaining
			_journal . append ( EventJournalScript . EVENT_DRAW_EMPTY , {
				'seat_id' : seat_id ,
				'requested' : remaining ,
				'reason' : String ( reason ) ,
			} )
			break
		var take : int = mini ( remaining , deck . size ( ) )
		var batch : Array [ int ] = deck . peek_top ( take )
		var request := make_request ( ZoneIds . MAIN_DECK , player . hand_zone_id , batch , reason )
		request . actor_seat_id = seat_id
		var move := move_cards ( request )
		if not move . ok :
			result . ok = false
			result . error_code = move . error_code
			result . message = move . message
			result . revision_after = int ( _store . state . revision )
			return result
		for card_id in move . moved_card_ids :
			result . drawn_card_ids . append ( card_id )
		remaining -= take
	result . revision_after = int ( _store . state . revision )
	_journal . append ( EventJournalScript . EVENT_CARDS_DRAWN , {
		'seat_id' : seat_id ,
		'requested' : count ,
		'count' : result . drawn_card_ids . size ( ) ,
		'card_ids' : Array ( result . drawn_card_ids ) ,
		'reshuffle_count' : result . reshuffle_count ,
		'empty_draw_count' : result . empty_draw_count ,
		'reason' : String ( reason ) ,
	} )
	return result
func hand_count ( seat_id : int ) -> int :
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		return -1
	return _store . zone_size ( player . hand_zone_id )
func treasure_count ( seat_id : int ) -> int :
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		return -1
	return _store . zone_size ( player . treasure_zone_id )
func equipment_count ( seat_id : int ) -> int :
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		return -1
	return _store . zone_size ( player . equipment_zone_id )
func cards_in ( zone_id : StringName ) -> Array [ int ] :
	var zone : RefCounted = _store . zone ( zone_id )
	if zone == null :
		return [ ]
	return zone . card_ids_copy ( )
func equip_slot_of ( instance_id : int ) -> int :
	var instance : RefCounted = _store . card ( instance_id )
	if instance == null :
		return CardEnums . EquipSlot . NOT_APPLICABLE
	return _catalog . equip_slot_of ( instance . definition_id )
func equipment_real_slot_of ( card_id : int ) -> int :
	var instance : RefCounted = _store . card ( card_id )
	if instance == null :
		return CardEnums . EquipSlot . NOT_APPLICABLE
	var zone : RefCounted = _store . zone ( instance . current_zone_id )
	if zone == null or zone . kind != CardEnums . ZoneKind . EQUIPMENT :
		return CardEnums . EquipSlot . NOT_APPLICABLE
	if not zone . has_card ( card_id ) :
		return CardEnums . EquipSlot . NOT_APPLICABLE
	return _catalog . equip_slot_of ( instance . definition_id )
func judgment_has_same_definition ( seat_id : int , definition_id : StringName ) -> bool :
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		return false
	for card_id in cards_in ( player . judgment_zone_id ) :
		var instance : RefCounted = _store . card ( card_id )
		if instance != null and instance . definition_id == definition_id :
			return true
	return false
func all_character_cards ( seat_id : int ) -> Array [ Dictionary ] :
	var empty : Array [ Dictionary ] = [ ]
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		return empty
	var result : Array [ Dictionary ] = [ ]
	for zone_id in player . character_zone_ids ( ) :
		var zone : RefCounted = _store . zone ( zone_id )
		if zone == null :
			continue
		for card_id in cards_in ( zone_id ) :
			result . append ( {
				'card_id' : int ( card_id ) ,
				'zone_id' : zone_id ,
				'zone_kind' : int ( zone . kind ) ,
			} )
	result . sort_custom ( func ( a , b ) : return int ( a [ 'card_id' ] ) < int ( b [ 'card_id' ] ) )
	return result
func strip_equipment_slot ( seat_id : int , slot : int ) -> int :
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		return -1
	var equipment : RefCounted = _store . zone ( player . equipment_zone_id )
	if equipment == null :
		return -1
	return _slot_occupant ( equipment , slot )
func total_cards_in_zones ( ) -> int :
	var total := 0
	for zone_id in _store . state . zones . keys ( ) :
		var zone : RefCounted = _store . zone ( zone_id )
		total += zone . size ( )
	return total
func collect_invariant_violations ( ) -> PackedStringArray :
	var problems : PackedStringArray = PackedStringArray ( )
	var located := { }
	for zone_id in _store . state . zones . keys ( ) :
		var zone : RefCounted = _store . zone ( zone_id )
		var local := { }
		for card_id in zone . card_ids :
			if local . has ( card_id ) :
				problems . append ( '区域 %s 内重复出现实体牌 %d' % [ String ( zone_id ) , card_id ] )
			local [ card_id ] = true
			var instance : RefCounted = _store . card ( card_id )
			if instance == null :
				problems . append ( '区域 %s 引用了不存在的实体牌 %d' % [ String ( zone_id ) , card_id ] )
				continue
			if instance . current_zone_id != zone . zone_id :
				problems . append ( '实体牌 %d 记录的当前区域 %s 与所在区域 %s 不一致' % [
					card_id , String ( instance . current_zone_id ) , String ( zone . zone_id ) ,
				] )
			if located . has ( card_id ) :
				problems . append ( '实体牌 %d 同时存在于区域 %s 与 %s（违反一牌一区）' % [
					card_id , String ( located [ card_id ] ) , String ( zone . zone_id ) ,
				] )
			located [ card_id ] = zone . zone_id
	for card_id in _store . state . cards . keys ( ) :
		if not located . has ( card_id ) :
			problems . append ( '实体牌 %d 不属于任何区域' % card_id )
	for seat_id in _store . state . players . keys ( ) :
		problems . append_array ( _character_zone_violations ( seat_id ) )
	return problems
func _character_zone_violations ( seat_id : int ) -> PackedStringArray :
	var problems : PackedStringArray = PackedStringArray ( )
	var player : RefCounted = _store . player ( seat_id )
	if player == null :
		problems . append ( '席位 %d 不存在' % seat_id )
		return problems
	var equipment : RefCounted = _store . zone ( player . equipment_zone_id )
	if equipment == null :
		problems . append ( '席位 %d 缺少装备区' % seat_id )
	else :
		if equipment . size ( ) > CardEnums . EQUIPMENT_SLOT_COUNT :
			problems . append ( '装备区 %s 超过 %d 个槽位：%d 张' % [
				String ( equipment . zone_id ) , CardEnums . EQUIPMENT_SLOT_COUNT , equipment . size ( ) ,
			] )
		var slots := { }
		for card_id in equipment . card_ids :
			var instance : RefCounted = _store . card ( card_id )
			if instance == null :
				continue
			var slot : int = _catalog . equip_slot_of ( instance . definition_id )
			if slot == CardEnums . EquipSlot . NOT_APPLICABLE :
				problems . append ( '装备区 %s 含非装备牌 %d' % [ String ( equipment . zone_id ) , card_id ] )
				continue
			if slots . has ( slot ) :
				problems . append ( '装备区 %s 的装备位 %s 出现多张牌' % [
					String ( equipment . zone_id ) , CardEnums . EQUIP_SLOT_LABELS [ slot ] ,
				] )
			slots [ slot ] = card_id
	var treasure : RefCounted = _store . zone ( player . treasure_zone_id )
	if treasure == null :
		problems . append ( '席位 %d 缺少宝物区' % seat_id )
	else :
		for card_id in treasure . card_ids :
			var instance : RefCounted = _store . card ( card_id )
			if instance == null :
				continue
			if not _catalog . is_treasure ( instance . definition_id ) :
				problems . append ( '宝物区 %s 含非宝物牌 %d' % [ String ( treasure . zone_id ) , card_id ] )
	var judgment : RefCounted = _store . zone ( player . judgment_zone_id )
	if judgment == null :
		problems . append ( '席位 %d 缺少判定区' % seat_id )
	else :
		for card_id in judgment . card_ids :
			var instance : RefCounted = _store . card ( card_id )
			if instance == null :
				continue
			if not _catalog . is_delayed_trick ( instance . definition_id ) :
				problems . append ( '判定区 %s 含非延时锦囊 %d' % [ String ( judgment . zone_id ) , card_id ] )
	if _store . zone ( player . hand_zone_id ) == null :
		problems . append ( '席位 %d 缺少手牌区' % seat_id )
	return problems
func _pool_problem (
	request : RefCounted ,
	source : RefCounted ,
	target : RefCounted ,
	moved : Array
) -> String :
	var pool_id : int = int ( request . transient_pool_id )
	var mode := String ( request . transient_pool_mode )
	if pool_id <= 0 or mode == '' :
		return ''
	if source == null or target == null :
		return ''
	var processing_id : StringName = ZoneIds . PROCESSING
	if mode == 'create' :
		if source . zone_id != ZoneIds . MAIN_DECK or target . zone_id != processing_id :
			return '池创建必须由主牌堆亮出到处理区（B 15.5）'
		if Array ( request . pool_initial_card_ids ) . size ( ) != moved . size ( ) :
			return '池创建的初始成员与本次亮出的牌不一致（B 15.5）'
		return ''
	if mode not in [ 'take' , 'clear' , 'extend' ] :
		return '未知的池操作模式：%s' % mode
	var pool : RefCounted = _store . state . transient_pool ( pool_id )
	if pool == null :
		return '专属池不存在：%d（禁止扫描 processing 推断成员）' % pool_id
	if bool ( pool . closed ) :
		return '专属池已关闭：%d' % pool_id
	if mode == 'extend' :
		if source . zone_id != ZoneIds . MAIN_DECK or target . zone_id != processing_id :
			return '池续亮只允许主牌堆到处理区'
		if pool . initial_card_ids . size ( ) != pool . remaining_card_ids . size ( ) or pool . owner_frame_id != request . pool_owner_frame_id or pool . source_card_id != request . pool_source_card_id or pool . source_seat_id != request . pool_source_seat_id or pool . scope_id != request . pool_scope_id :
			return '池续亮只能用于同一未开始取牌的创建过程'
		if request . pool_initial_card_ids . size ( ) != moved . size ( ) : return '池续亮成员与移动不一致'
		for instance in moved :
			if pool . initial_card_ids . has ( instance . instance_id ) or instance . transient_pool_id != 0 or not request . pool_initial_card_ids . has ( instance . instance_id ) : return '池续亮成员重复或标签不一致'
		return ''
	if source . zone_id != processing_id :
		return '池成员只能从处理区移出：来源 %s' % String ( source . zone_id )
	if mode == 'take' and target . kind != CardEnums . ZoneKind . HAND :
		return '取牌的目标必须是手牌区：%s' % String ( target . zone_id )
	if mode == 'clear' and target . zone_id != ZoneIds . DISCARD_PILE :
		return '清池的目标必须是弃牌堆：%s' % String ( target . zone_id )
	for instance in moved :
		var card_id : int = int ( instance . instance_id )
		if not pool . has_member ( card_id ) :
			return '实体牌 %d 不是池 %d 的剩余成员（B 15.5）' % [ card_id , pool_id ]
		if int ( instance . transient_pool_id ) != pool_id :
			return '实体牌 %d 的池标签 %d 与池 %d 不一致（B 15.5）' % [
				card_id , int ( instance . transient_pool_id ) , pool_id ,
			]
		if instance . current_zone_id != processing_id :
			return '池成员 %d 当前不在处理区：%s' % [ card_id , String ( instance . current_zone_id ) ]
	return ''
func _type_problem ( zone : RefCounted , instance : RefCounted ) -> String :
	var card_class : int = _catalog . card_class_of ( instance . definition_id )
	var label : String = _catalog . display_name ( instance . definition_id )
	if zone . kind == CardEnums . ZoneKind . TREASURE :
		if card_class != CardEnums . CardClass . TREASURE :
			return '宝物区只能置入宝物牌（TR-01）：实体 %d「%s」是%s' % [
				instance . instance_id , label , CardEnums . card_class_label ( card_class ) ,
			]
	elif zone . kind == CardEnums . ZoneKind . EQUIPMENT :
		if card_class != CardEnums . CardClass . EQUIPMENT :
			return '装备区只能置入装备牌（TR-02）：实体 %d「%s」是%s' % [
				instance . instance_id , label , CardEnums . card_class_label ( card_class ) ,
			]
	elif zone . kind == CardEnums . ZoneKind . JUDGMENT :
		if not _catalog . is_delayed_trick ( instance . definition_id ) :
			return '判定区只能置入延时锦囊（A 2.4）：实体 %d「%s」不是延时锦囊' % [
				instance . instance_id , label ,
			]
	return ''
func _equipment_capacity_problems (
	equipment : RefCounted ,
	moved : Array ,
	request : RefCounted ,
	codes : Array ,
	displaced : Array [ int ]
) -> PackedStringArray :
	var problems : PackedStringArray = PackedStringArray ( )
	var claimed := { }
	for instance in moved :
		var slot : int = _catalog . equip_slot_of ( instance . definition_id )
		if slot == CardEnums . EquipSlot . NOT_APPLICABLE :
			continue
		if claimed . has ( slot ) :
			problems . append ( '同一请求内有多张牌要占用同一装备位：%s' % CardEnums . EQUIP_SLOT_LABELS [ slot ] )
			codes . append ( ZoneMoveResultScript . ERROR_EQUIPMENT_SLOT_CONFLICT )
			continue
		claimed [ slot ] = instance . instance_id
		var occupant := _slot_occupant ( equipment , slot )
		if occupant < 0 :
			continue
		if request . allow_equipment_replacement :
			displaced . append ( occupant )
		else :
			problems . append ( '装备位 %s 已被实体牌 %d 占用，且本次移动未允许顶替' % [
				CardEnums . EQUIP_SLOT_LABELS [ slot ] , occupant ,
			] )
			codes . append ( ZoneMoveResultScript . ERROR_CAPACITY_FULL )
	return problems
func _slot_occupant ( equipment : RefCounted , slot : int ) -> int :
	for card_id in equipment . card_ids :
		var instance : RefCounted = _store . card ( card_id )
		if instance == null :
			continue
		if _catalog . equip_slot_of ( instance . definition_id ) == slot :
			return card_id
	return -1
