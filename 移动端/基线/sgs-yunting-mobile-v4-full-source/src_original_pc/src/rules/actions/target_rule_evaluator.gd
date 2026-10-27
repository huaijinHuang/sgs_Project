extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const SUPPORTED_KINDS := [
	'none' , 'self' , 'one' , 'one_other' , 'one_or_two' , 'all' , 'all_others' , 'one_effect' ,
]
const SUPPORTED_RANGES := [ 'none' , 'distance_1' , 'attack_range' ]
const SUPPORTED_REQUIRES := [
	'alive' , 'wounded' , 'has_cards' , 'has_hand_cards' , 'has_equipped_weapon' ,
	'has_legal_slash_target' , 'trick_effect_in_response_window' ,
]
const KIND_ONE_EFFECT := &'one_effect'
var _host_ref : WeakRef = null
var _host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
var _query : RefCounted
func _init ( host : RefCounted , query : RefCounted ) -> void :
	_host = host
	_query = query
func parse ( rule : Dictionary ) -> Dictionary :
	var result := {
		'supported' : false ,
		'reason' : '' ,
		'kind' : &'' ,
		'count_min' : 0 ,
		'count_max' : 0 ,
		'range' : &'' ,
		'requires' : [ ] ,
	}
	if rule . is_empty ( ) :
		result [ 'reason' ] = 'target_rule 为空'
		return result
	for required_key in [ 'kind' , 'count_min' , 'count_max' , 'range' , 'requires' ] :
		if not rule . has ( required_key ) :
			result [ 'reason' ] = 'target_rule 缺少字段 %s' % required_key
			return result
	var kind := str ( rule . get ( 'kind' , '' ) )
	if not SUPPORTED_KINDS . has ( kind ) :
		result [ 'reason' ] = 'target_rule.kind=%s 未支持' % kind
		return result
	var range_token := str ( rule . get ( 'range' , '' ) )
	if not SUPPORTED_RANGES . has ( range_token ) :
		result [ 'reason' ] = 'target_rule.range=%s 未支持' % range_token
		return result
	var requires_value : Variant = rule . get ( 'requires' , null )
	if typeof ( requires_value ) != TYPE_ARRAY :
		result [ 'reason' ] = 'target_rule.requires 不是数组'
		return result
	var requires : Array = [ ]
	for token in requires_value :
		var require_token := str ( token )
		if not SUPPORTED_REQUIRES . has ( require_token ) :
			result [ 'reason' ] = 'target_rule.requires 含未支持的标签：%s' % require_token
			return result
		requires . append ( require_token )
	var count_min := int ( rule . get ( 'count_min' , -1 ) )
	var count_max := int ( rule . get ( 'count_max' , -1 ) )
	if kind == 'none' :
		if count_min != 0 or count_max != 0 :
			result [ 'reason' ] = 'target_rule.kind=none 时数量必须为 0/0：实际 %d/%d' % [ count_min , count_max ]
			return result
	elif kind == 'all' or kind == 'all_others' :
		var counts_ok : bool = ( count_min == -1 and count_max == -1 ) or ( count_min == 1 and count_max == 1 )
		if not counts_ok :
			result [ 'reason' ] = 'target_rule.kind=%s 时数量必须为 -1/-1 或 1/1：实际 %d/%d' % [
				kind , count_min , count_max ,
			]
			return result
	elif count_min < 1 or count_max < count_min :
		result [ 'reason' ] = 'target_rule 数量区间非法：%d..%d' % [ count_min , count_max ]
		return result
	result [ 'supported' ] = true
	result [ 'kind' ] = StringName ( kind )
	result [ 'count_min' ] = count_min
	result [ 'count_max' ] = count_max
	result [ 'range' ] = StringName ( range_token )
	result [ 'requires' ] = requires
	return result
func is_supported ( parsed : Dictionary ) -> bool :
	return bool ( parsed . get ( 'supported' , false ) )
static func is_effect_object ( parsed : Dictionary ) -> bool :
	return StringName ( str ( parsed . get ( 'kind' , '' ) ) ) == KIND_ONE_EFFECT
func legal_targets ( parsed : Dictionary , source_seat_id : int ) -> Array :
	var result : Array = [ ]
	if not is_supported ( parsed ) :
		return result
	var kind := StringName ( str ( parsed . get ( 'kind' , '' ) ) )
	if kind == &'none' or kind == KIND_ONE_EFFECT :
		return result
	if kind == &'self' :
		if target_problem ( parsed , source_seat_id , source_seat_id ) == '' :
			result . append ( source_seat_id )
		return result
	for target_seat_id in _host . state . alive_seat_id_list ( ) :
		var seat_id := int ( target_seat_id )
		if seat_id == source_seat_id and kind == &'one_other' :
			continue
		if target_problem ( parsed , source_seat_id , seat_id ) != '' :
			continue
		result . append ( seat_id )
	result . sort ( )
	if result . size ( ) < int ( parsed . get ( 'count_min' , 0 ) ) :
		return [ ]
	return result
func resolve_targets ( parsed : Dictionary , source_seat_id : int , declared_targets : Array ) -> Array :
	if not is_supported ( parsed ) :
		return [ ]
	var kind := StringName ( str ( parsed . get ( 'kind' , '' ) ) )
	match kind :
		&'none' , KIND_ONE_EFFECT :
			return [ ]
		&'self' :
			return [ source_seat_id ]
		&'all' :
			return _host . state . alive_seat_id_list ( )
		&'all_others' :
			var others : Array = [ ]
			for seat_id in _host . alive_ring_counter_clockwise ( source_seat_id ) :
				if int ( seat_id ) != source_seat_id :
					others . append ( int ( seat_id ) )
			return others
		_ :
			var normalized : Array = [ ]
			for value in declared_targets :
				if not normalized . has ( int ( value ) ) :
					normalized . append ( int ( value ) )
			return normalized
func validate_targets ( parsed : Dictionary , source_seat_id : int , targets : Array ) -> String :
	if not is_supported ( parsed ) :
		return str ( parsed . get ( 'reason' , 'target_rule 未支持' ) )
	var kind := StringName ( str ( parsed . get ( 'kind' , '' ) ) )
	if kind == &'none' :
		return '该牌 target_rule.kind=none：没有可使用目标，本批不纳入主动使用通道（A 2.6）'
	if kind == KIND_ONE_EFFECT :
		return '该牌 target_rule.kind=one_effect：目标为当前活动锦囊效果作用域，角色目标列表必须为空（B 14.1）'
	var normalized : Array = [ ]
	for value in targets :
		var seat_id := int ( value )
		if normalized . has ( seat_id ) :
			return '目标席位重复：%d' % seat_id
		normalized . append ( seat_id )
	var count_min := int ( parsed . get ( 'count_min' , 0 ) )
	var count_max := int ( parsed . get ( 'count_max' , 0 ) )
	if count_min == -1 and count_max == -1 :
		var expected : Array = resolve_targets ( parsed , source_seat_id , targets )
		expected . sort ( )
		var normalized_sorted : Array = [ ]
		normalized_sorted . assign ( normalized )
		normalized_sorted . sort ( )
		if str ( normalized_sorted ) != str ( expected ) :
			return '全体类目标集合与规则推得的目标不一致：声明 %s，规则推得 %s' % [
				str ( normalized_sorted ) , str ( expected ) ,
			]
		return ''
	if normalized . size ( ) < count_min or normalized . size ( ) > count_max :
		return '目标数量不合法：%d（target_rule 允许 %d..%d）' % [
			normalized . size ( ) , count_min , count_max ,
		]
	for seat_id in normalized :
		var problem := target_problem ( parsed , source_seat_id , int ( seat_id ) )
		if problem != '' :
			return problem
	return ''
func target_problem ( parsed : Dictionary , source_seat_id : int , target_seat_id : int ) -> String :
	if not is_supported ( parsed ) :
		return str ( parsed . get ( 'reason' , 'target_rule 未支持' ) )
	var kind := StringName ( str ( parsed . get ( 'kind' , '' ) ) )
	if kind == &'none' :
		return '该牌 target_rule.kind=none：没有可使用目标（响应/被动牌，A 2.6）'
	if kind == KIND_ONE_EFFECT :
		return '该牌 target_rule.kind=one_effect：目标为效果作用域而非角色席位（B 14.1）'
	if kind == &'self' and target_seat_id != source_seat_id :
		return '该牌 target_rule.kind=self：只能指定使用者本人（A 3.1）：收到席位 %d' % target_seat_id
	if kind == &'one_other' and target_seat_id == source_seat_id :
		return '该牌不能指定自己（target_rule.kind=one_other；A 2.13 第 22 问）'
	var target : RefCounted = _host . store . player ( target_seat_id )
	if target == null :
		return '目标席位不存在：%d' % target_seat_id
	if not target . alive :
		return '已阵亡角色不是合法目标（A 2.6 / 2.9）：席位 %d' % target_seat_id
	var requires : Array = parsed . get ( 'requires' , [ ] )
	for token in requires :
		var problem := _require_problem ( str ( token ) , source_seat_id , target_seat_id )
		if problem != '' :
			return problem
	var range_token := StringName ( str ( parsed . get ( 'range' , '' ) ) )
	if range_token == &'attack_range' :
		if _host . longgong . has_skill ( _host , source_seat_id , 'longya' ) : return ''
		var distance : int = _query . distance_between ( source_seat_id , target_seat_id )
		var attack_range : int = _query . attack_range_of_seat ( source_seat_id )
		if distance < 0 :
			return '距离不可用（任一座位不存在或已阵亡）：%d → %d（A 2.9）' % [
				source_seat_id , target_seat_id ,
			]
		if distance > attack_range :
			return '目标 %d 距离 %d 超出攻击范围 %d（A 2.7）' % [
				target_seat_id , distance , attack_range ,
			]
	elif range_token == &'distance_1' :
		var distance_1 : int = _query . distance_between ( source_seat_id , target_seat_id )
		if distance_1 < 0 :
			return '距离不可用（任一座位不存在或已阵亡）：%d → %d（A 2.9）' % [
				source_seat_id , target_seat_id ,
			]
		if distance_1 > 1 :
			return '目标 %d 距离 %d 超过 1（target_rule.range=distance_1；A 3.3 顺手牵羊 / 3.4 兵粮寸断）' % [
				target_seat_id , distance_1 ,
			]
	return ''
func _require_problem ( token : String , source_seat_id : int , target_seat_id : int ) -> String :
	var target : RefCounted = _host . store . player ( target_seat_id )
	match token :
		'alive' :
			return ''
		'wounded' :
			if not target . is_wounded ( ) :
				return '目标必须是已受伤角色（target_rule.requires=wounded；A 3.2）：席位 %d 体力 %d/%d' % [
					target_seat_id , target . health , target . max_health ,
				]
		'has_cards' :
			if _character_card_count ( target_seat_id ) <= 0 :
				return '目标必须有牌（target_rule.requires=has_cards；A 2.13 第 23 问）：席位 %d 四个角色区域皆空' % target_seat_id
		'has_hand_cards' :
			if _host . hand_count ( target_seat_id ) <= 0 :
				return '目标必须有手牌（target_rule.requires=has_hand_cards；A 3.3 火攻）：席位 %d' % target_seat_id
		'has_equipped_weapon' :
			if _query . weapon_card_id ( target_seat_id ) < 0 :
				return '目标必须装备武器（target_rule.requires=has_equipped_weapon；A 3.3 借刀杀人）：席位 %d' % target_seat_id
		'has_legal_slash_target' :
			if not has_legal_slash_target ( target_seat_id ) :
				return '目标攻击范围内没有合法杀目标（target_rule.requires=has_legal_slash_target；A 3.3 借刀杀人）：席位 %d' % target_seat_id
		'trick_effect_in_response_window' :
			return ''
		_ :
			return 'target_rule.requires 含未支持的标签：%s' % token
	return ''
func has_legal_slash_target ( seat_id : int ) -> bool :
	var slash_def : RefCounted = _host . catalog . definition ( &'sha' )
	if slash_def == null :
		return false
	var parsed : Dictionary = parse ( slash_def . target_rule )
	if not is_supported ( parsed ) :
		return false
	return not legal_targets ( parsed , seat_id ) . is_empty ( )
func forced_slash_target_candidates ( forced_seat_id : int ) -> Array :
	return legal_targets ( parse ( _host . catalog . definition ( &'sha' ) . target_rule ) , forced_seat_id )
func _character_card_count ( seat_id : int ) -> int :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null :
		return 0
	var total := 0
	for zone_id in player . character_zone_ids ( ) :
		total += _host . zones . cards_in ( zone_id ) . size ( )
	return total
