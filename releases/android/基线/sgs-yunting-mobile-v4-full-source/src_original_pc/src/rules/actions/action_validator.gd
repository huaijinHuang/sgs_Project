extends RefCounted
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const RulesQueryScript = preload ( 'res://src/rules/queries/rules_query.gd' )
const TargetRuleEvaluatorScript = preload ( 'res://src/rules/actions/target_rule_evaluator.gd' )
const SLASH_DEFINITIONS := [ &'sha' , &'huosha' , &'leisha' ]
const WINE_DEFINITION := &'jiu'
const RECAST_DEFINITIONS := [ &'tiesuolianhuan' ]
const RESCUE_TAGS := [ 'rescue' , 'self_rescue' ]
var _host_ref : WeakRef = null
var _host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
var _query : RefCounted
var _target_rule : RefCounted
func _init ( host : RefCounted ) -> void :
	_host = host
	_query = RulesQueryScript . new ( host )
	_target_rule = TargetRuleEvaluatorScript . new ( host , _query )
func query ( ) -> RefCounted :
	return _query
func target_rule_evaluator ( ) -> RefCounted :
	return _target_rule
static func is_slash_definition ( definition_id : StringName ) -> bool :
	return SLASH_DEFINITIONS . has ( definition_id )
static func is_dodge_definition ( definition_id : StringName ) -> bool :
	return definition_id == &'shan'
static func is_heal_definition ( definition_id : StringName ) -> bool :
	return definition_id == &'tao'
static func is_wine_definition ( definition_id : StringName ) -> bool :
	return definition_id == WINE_DEFINITION
static func is_recastable ( definition_id : StringName ) -> bool :
	return RECAST_DEFINITIONS . has ( definition_id )
func is_effect_implemented ( definition_id : StringName , definition : RefCounted ) -> bool :
	if definition == null :
		return false
	return _host . effect_registry ( ) . is_registered ( definition . effect_id )
func play_phase_actions ( seat_id : int ) -> Array :
	var actions : Array = [ ]
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null or not player . alive :
		return actions
	if int ( _host . state . turn . turn_seat_id ) != seat_id :
		return actions
	if int ( _host . state . turn . phase ) != F2Enums . Phase . PLAY :
		return actions
	for card_id in _host . zones . cards_in ( player . hand_zone_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		var definition : RefCounted = _host . catalog . definition ( instance . definition_id )
		if definition == null :
			continue
		if not is_effect_implemented ( instance . definition_id , definition ) :
			continue
		var target_sets : Array = declarable_target_sets_for_card ( seat_id , int ( card_id ) )
		if not target_sets . is_empty ( ) :
			if definition . effect_id == &'effect_jiedaosharen' :
				for targets in target_sets :
					var borrowed_seat_id := int ( targets [ 0 ] )
					for forced_target in forced_slash_targets ( borrowed_seat_id ) :
						actions . append ( _host . make_use_card_action (
							int ( card_id ) , [ borrowed_seat_id ] , int ( forced_target )
						) )
			else :
				for targets in target_sets :
					actions . append ( _host . make_use_card_action ( int ( card_id ) , targets ) )
		elif definition . is_treasure ( ) :
			actions . append ( _host . make_use_card_action ( int ( card_id ) , [ seat_id ] ) )
		if is_recastable ( instance . definition_id ) and validate_recast ( seat_id , int ( card_id ) ) == '' :
			actions . append ( _host . make_recast_action ( int ( card_id ) ) )
	actions . append_array ( _vision_slash_actions ( seat_id ) )
	actions . append ( _host . make_pass_action ( '结束出牌阶段' ) )
	return actions
func declarable_target_sets_for_card ( seat_id : int , card_id : int ) -> Array :
	var declared : Array = declared_targets_for_card ( seat_id , card_id )
	if declared . is_empty ( ) : return [ ]
	var definition : RefCounted = _host . catalog . definition ( _host . store . card ( card_id ) . definition_id )
	var parsed : Dictionary = _target_rule . parse ( definition . target_rule )
	if str ( parsed . get ( 'kind' , '' ) ) in [ 'self' , 'all' , 'all_others' ] :
		return [ declared ]
	var candidates : Array = legal_targets ( seat_id , card_id , F2Enums . ActionKind . USE_CARD )
	var result : Array = [ ]
	var minimum := maxi ( 1 , int ( parsed . get ( 'count_min' , 1 ) ) )
	var maximum := mini ( candidates . size ( ) , max_targets_for_card ( seat_id , card_id ) )
	for count in range ( minimum , maximum + 1 ) :
		_append_target_combinations ( candidates , count , 0 , [ ] , result )
	var valid : Array = [ ]
	for targets in result :
		if validate_use ( seat_id , card_id , targets ) == '' : valid . append ( targets )
	return valid
func _append_target_combinations ( candidates : Array , count : int , start : int , chosen : Array , result : Array ) -> void :
	if chosen . size ( ) == count :
		result . append ( chosen . duplicate ( ) )
		return
	for index in range ( start , candidates . size ( ) - ( count - chosen . size ( ) ) + 1 ) :
		chosen . append ( int ( candidates [ index ] ) )
		_append_target_combinations ( candidates , count , index + 1 , chosen , result )
		chosen . pop_back ( )
func _vision_slash_actions ( seat_id : int ) -> Array :
	var actions : Array = [ ]
	if _query . weapon_definition_id ( seat_id ) != &'zhangbashemao' :
		return actions
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null or not player . alive :
		return actions
	if _host . zones . cards_in ( player . hand_zone_id ) . size ( ) < 2 :
		return actions
	var slash_definition : RefCounted = _host . catalog . definition ( &'sha' )
	if slash_definition == null :
		return actions
	var legal : Array = _target_rule . legal_targets (
		_target_rule . parse ( slash_definition . target_rule ) , seat_id
	)
	if legal . is_empty ( ) :
		return actions
	if slash_limit_per_turn ( seat_id ) <= _host . slash_used_this_turn ( ) :
		return actions
	for value in legal :
		actions . append ( _host . make_vision_slash_action ( int ( value ) ) )
	return actions
func declared_targets_for_card ( seat_id : int , card_id : int ) -> Array :
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return [ ]
	var definition : RefCounted = _host . catalog . definition ( instance . definition_id )
	if definition == null :
		return [ ]
	if not is_effect_implemented ( instance . definition_id , definition ) :
		return [ ]
	if _use_limit_problem ( seat_id , card_id , definition ) != '' :
		return [ ]
	if definition . effect_id == &'effect_jiu' :
		return [ seat_id ]
	if definition . effect_id == &'effect_wuzhongshengyou' :
		return [ seat_id ]
	var parsed : Dictionary = _target_rule . parse ( definition . target_rule )
	if not _target_rule . is_supported ( parsed ) :
		return [ ]
	var candidates : Array = legal_targets ( seat_id , card_id , F2Enums . ActionKind . USE_CARD )
	if candidates . is_empty ( ) :
		return [ ]
	var declared : Array = declared_targets ( parsed , seat_id , candidates )
	for value in declared :
		if not candidates . has ( int ( value ) ) :
			return [ ]
	return declared
func max_targets_for_card ( seat_id : int , card_id : int ) -> int :
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return 1
	var definition : RefCounted = _host . catalog . definition ( instance . definition_id )
	if definition == null :
		return 1
	var player : RefCounted = _host . store . player ( seat_id )
	if player != null and fangtian_bonus_available (
			seat_id , instance . definition_id , _host . zones . cards_in ( player . hand_zone_id ) . size ( ) ) :
		return 3
	var parsed : Dictionary = _target_rule . parse ( definition . target_rule )
	var maximum : int = max_declarable_targets ( parsed )
	if maximum < 1 :
		maximum = 1
	return maximum
func legal_targets ( seat_id : int , card_id : int , action_kind : int ) -> Array :
	if action_kind != F2Enums . ActionKind . USE_CARD :
		return [ ]
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return [ ]
	var definition : RefCounted = _host . catalog . definition ( instance . definition_id )
	if not is_effect_implemented ( instance . definition_id , definition ) :
		return [ ]
	if _use_limit_problem ( seat_id , card_id , definition ) != '' :
		return [ ]
	var parsed : Dictionary = _target_rule . parse ( definition . target_rule )
	if not _target_rule . is_supported ( parsed ) :
		return [ ]
	if definition . is_delayed_trick ( ) :
		return _legal_delayed_targets ( parsed , seat_id , instance . definition_id )
	return _target_rule . legal_targets ( parsed , seat_id )
func declared_targets ( parsed : Dictionary , seat_id : int , candidates : Array ) -> Array :
	if not _target_rule . is_supported ( parsed ) :
		return [ ]
	var kind := StringName ( str ( parsed . get ( 'kind' , '' ) ) )
	match kind :
		&'none' :
			return [ ]
		&'self' :
			return [ seat_id ]
		&'all' :
			return _host . state . alive_seat_id_list ( )
		&'all_others' :
			var others : Array = [ ]
			for value in _host . state . alive_seat_id_list ( ) :
				if int ( value ) != seat_id :
					others . append ( int ( value ) )
			return others
		&'one_effect' :
			return [ ]
		_ :
			if candidates . is_empty ( ) :
				return [ ]
			return [ int ( candidates [ 0 ] ) ]
func max_declarable_targets ( parsed : Dictionary ) -> int :
	if not _target_rule . is_supported ( parsed ) :
		return 0
	var kind := StringName ( str ( parsed . get ( 'kind' , '' ) ) )
	if kind == &'all' or kind == &'all_others' :
		return _host . state . alive_seat_id_list ( ) . size ( )
	if kind == &'none' or kind == &'one_effect' :
		return 0
	return int ( parsed . get ( 'count_max' , 1 ) )
func _legal_delayed_targets ( parsed : Dictionary , seat_id : int , definition_id : StringName ) -> Array :
	var candidates : Array = _target_rule . legal_targets ( parsed , seat_id )
	var result : Array = [ ]
	for value in candidates :
		var target_seat_id := int ( value )
		if _host . zones . judgment_has_same_definition ( target_seat_id , definition_id ) :
			continue
		result . append ( target_seat_id )
	result . sort ( )
	return result
func _use_limit_problem ( seat_id : int , card_id : int , definition : RefCounted ) -> String :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null or not player . alive :
		return '席位不存在或已阵亡（A 2.9）：%d' % seat_id
	if not _host . zones . cards_in ( player . hand_zone_id ) . has ( card_id ) :
		return '牌 %d 不在席位 %d 的手牌区' % [ card_id , seat_id ]
	if definition == null :
		return ''
	if is_slash_definition ( definition . definition_id ) :
		var limit := slash_limit_per_turn ( seat_id )
		if _host . slash_used_this_turn ( ) >= limit :
			return '本回合已使用 %d 次杀，超出上限 %d（A 2.6 次数限制）' % [
				_host . slash_used_this_turn ( ) , limit ,
			]
	if definition . definition_id == WINE_DEFINITION :
		if _host . jiu_boost_used ( seat_id ) :
			return '本回合已使用过增伤酒（A v1.8 3.2 / B 14.2：增伤每回合限 1 次）：席位 %d' % seat_id
	return ''
func slash_limit_per_turn ( seat_id : int ) -> int :
	if _host . fairy . has_skill ( _host , seat_id , 'boqing_quanjian' ) : return 5
	var weapon_id : int = _query . weapon_card_id ( seat_id )
	if weapon_id >= 0 :
		var instance : RefCounted = _host . store . card ( weapon_id )
		if instance != null and instance . definition_id == &'zhugeliannu' :
			return 1 << 30
	return 1
func fangtian_bonus_available ( seat_id : int , definition_id : StringName , hand_count : int ) -> bool :
	if not is_slash_definition ( definition_id ) :
		return false
	if _query . weapon_definition_id ( seat_id ) != &'fangtianhuaji' :
		return false
	return hand_count == 1
func fangtian_target_limit_applies ( seat_id : int , card_id : int ) -> bool :
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return false
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null :
		return false
	var hand : Array = _host . zones . cards_in ( player . hand_zone_id )
	if hand . size ( ) != 1 or int ( hand [ 0 ] ) != card_id :
		return false
	return fangtian_bonus_available ( seat_id , instance . definition_id , 1 )
func fangtian_declarable_max ( parsed : Dictionary ) -> int :
	var base_max := int ( parsed . get ( 'count_max' , 1 ) )
	if base_max < 0 :
		return -1
	return base_max + 2
func forced_slash_targets ( forced_seat_id : int ) -> Array :
	return _target_rule . forced_slash_target_candidates ( forced_seat_id )
func forced_slash_target_problem ( forced_seat_id : int , target_seat_id : int ) -> String :
	var legal : Array = forced_slash_targets ( forced_seat_id )
	if not legal . has ( target_seat_id ) :
		return '借刀杀人的辅助杀目标 %d 不在被借刀者 %d 的合法杀目标集合内：%s（A 3.3 / B 14.5）' % [
			target_seat_id , forced_seat_id , str ( legal ) ,
		]
	return ''
func validate_use ( seat_id : int , card_id : int , targets : Array ) -> String :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null :
		return '席位不存在：%d' % seat_id
	if not player . alive :
		return '已阵亡的角色不能使用牌（A 2.9）：席位 %d' % seat_id
	if int ( _host . state . turn . turn_seat_id ) != seat_id :
		return '不是当前回合角色，不能使用牌：席位 %d' % seat_id
	if int ( _host . state . turn . phase ) != F2Enums . Phase . PLAY :
		return '只有出牌阶段可以使用牌（A 2.5）：当前阶段 %s' % F2Enums . phase_label (
			int ( _host . state . turn . phase )
		)
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return '实体牌不存在：%d' % card_id
	if not _host . zones . cards_in ( player . hand_zone_id ) . has ( card_id ) :
		return '牌 %d 不在席位 %d 的手牌区' % [ card_id , seat_id ]
	var definition : RefCounted = _host . catalog . definition ( instance . definition_id )
	if definition == null :
		return '牌定义不存在：%s' % String ( instance . definition_id )
	if not is_effect_implemented ( instance . definition_id , definition ) :
		return '牌「%s」的效果没有登记的处理（B 第 3 章 EffectRegistry）：不得按默认行为结算' % String (
			instance . definition_id
		)
	var limit_problem := _use_limit_problem ( seat_id , card_id , definition )
	if limit_problem != '' :
		return limit_problem
	var parsed : Dictionary = _target_rule . parse ( definition . target_rule )
	if not _target_rule . is_supported ( parsed ) :
		return '牌「%s」的目标规则未支持：%s' % [
			String ( instance . definition_id ) , str ( parsed . get ( 'reason' , '' ) ) ,
		]
	if definition . is_delayed_trick ( ) :
		var legal : Array = _legal_delayed_targets ( parsed , seat_id , instance . definition_id )
		for value in targets :
			if not legal . has ( int ( value ) ) :
				return '牌「%s」的目标 %d 不是合法目标（判定区同名限制或目标规则）：%s' % [
					String ( instance . definition_id ) , int ( value ) , str ( parsed . get ( 'reason' , '' ) ) ,
				]
		return _target_rule . validate_targets ( parsed , seat_id , targets )
	var target_problem : String = _target_rule . validate_targets ( parsed , seat_id , targets )
	if target_problem != '' :
		if fangtian_bonus_available ( seat_id , instance . definition_id ,
				_host . zones . cards_in ( player . hand_zone_id ) . size ( ) ) and _fangtian_extra_targets_legal ( parsed , seat_id , targets ) :
			return ''
		return '牌「%s」目标不合法：%s' % [ String ( instance . definition_id ) , target_problem ]
	return ''
func _fangtian_extra_targets_legal ( parsed : Dictionary , seat_id : int , targets : Array ) -> bool :
	var base_max := int ( parsed . get ( 'count_max' , 1 ) )
	if base_max < 0 :
		return false
	if targets . size ( ) > base_max + 2 :
		return false
	var seen := { }
	for value in targets :
		var target_seat_id := int ( value )
		if seen . has ( target_seat_id ) :
			return false
		seen [ target_seat_id ] = true
		if _target_rule . target_problem ( parsed , seat_id , target_seat_id ) != '' :
			return false
	return targets . size ( ) >= int ( parsed . get ( 'count_min' , 1 ) )
func validate_vision_slash ( seat_id : int , targets : Array ) -> String :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null or not player . alive :
		return '席位不存在或已阵亡（A 2.9）：%d' % seat_id
	if int ( _host . state . turn . turn_seat_id ) != seat_id or int ( _host . state . turn . phase ) != F2Enums . Phase . PLAY :
		return '只有自己的出牌阶段可以使用视为技（A 2.5 / 4.4）'
	if _query . weapon_definition_id ( seat_id ) != &'zhangbashemao' :
		return '未装备丈八蛇矛（A 3.5.1）：席位 %d' % seat_id
	if _host . zones . cards_in ( player . hand_zone_id ) . size ( ) < 2 :
		return '丈八蛇矛需要两张手牌（A 3.5.1）：当前手牌 %d 张' % _host . zones . cards_in (
			player . hand_zone_id
		) . size ( )
	if slash_limit_per_turn ( seat_id ) <= _host . slash_used_this_turn ( ) :
		return '本回合已使用 %d 次杀，超出上限（A 2.6 次数限制）' % _host . slash_used_this_turn ( )
	var legal : Array = _target_rule . legal_targets ( _target_rule . parse (
		_host . catalog . definition ( &'sha' ) . target_rule
	) , seat_id )
	if targets . size ( ) != 1 or not legal . has ( int ( targets [ 0 ] ) ) :
		return '视为杀的目标必须恰为 1 个且在该席位攻击范围内：提交 %s，合法 %s（A 2.7 / 3.5.1）' % [
			str ( targets ) , str ( legal ) ,
		]
	return ''
func validate_recast ( seat_id : int , card_id : int ) -> String :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null :
		return '席位不存在：%d' % seat_id
	if not player . alive :
		return '已阵亡的角色不能重铸（A 2.9）：席位 %d' % seat_id
	if int ( _host . state . turn . turn_seat_id ) != seat_id or int ( _host . state . turn . phase ) != F2Enums . Phase . PLAY :
		return '只有自己的出牌阶段可以重铸（A 2.5 / 2.11）'
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return '实体牌不存在：%d' % card_id
	if not is_recastable ( instance . definition_id ) :
		return '牌「%s」不可重铸（A 2.11：重铸为牌面预留词条）' % String ( instance . definition_id )
	if not _host . zones . cards_in ( player . hand_zone_id ) . has ( card_id ) :
		return '牌 %d 不在席位 %d 的手牌区' % [ card_id , seat_id ]
	return ''
func response_card_candidates ( seat_id : int , definition_id : StringName ) -> Array :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null or not player . alive :
		return [ ]
	var result : Array = [ ]
	for card_id in _host . zones . cards_in ( player . hand_zone_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		if definition_id == &'shan' and is_dodge_definition ( instance . definition_id ) :
			result . append ( int ( card_id ) )
		elif definition_id == &'sha' and is_slash_definition ( instance . definition_id ) :
			result . append ( int ( card_id ) )
	result . sort ( )
	return result
func rescue_card_candidates ( seat_id : int , dying_seat_id : int ) -> Array :
	var player : RefCounted = _host . store . player ( seat_id )
	if player == null or not player . alive :
		return [ ]
	var dying_player : RefCounted = _host . store . player ( dying_seat_id )
	if dying_player == null or not dying_player . alive or int ( dying_player . health ) > 0 :
		return [ ]
	if dying_player . hero_runtime . get ( 'longren_jimie' , false ) : return [ ]
	var result : Array = [ ]
	var is_self : bool = seat_id == dying_seat_id
	for card_id in _host . zones . cards_in ( player . hand_zone_id ) :
		var instance : RefCounted = _host . store . card ( card_id )
		if instance == null :
			continue
		var definition : RefCounted = _host . catalog . definition ( instance . definition_id )
		if not is_effect_implemented ( instance . definition_id , definition ) :
			continue
		if not _has_rescue_tag ( definition , is_self ) :
			continue
		var parsed : Dictionary = _target_rule . parse ( definition . target_rule )
		if not _target_rule . is_supported ( parsed ) :
			continue
		if is_wine_definition ( instance . definition_id ) :
			result . append ( int ( card_id ) )
			continue
		if definition . tags . has ( 'rescue' ) and parsed . get ( 'kind' ) == &'self' :
			parsed [ 'kind' ] = &'one'
		if _target_rule . target_problem ( parsed , seat_id , dying_seat_id ) != '' :
			continue
		result . append ( int ( card_id ) )
	result . sort ( )
	return result
func _has_rescue_tag ( definition : RefCounted , p_is_self : bool ) -> bool :
	if definition == null :
		return false
	for tag in definition . tags :
		var token := str ( tag )
		if not RESCUE_TAGS . has ( token ) :
			continue
		if token == 'rescue' or p_is_self :
			return true
	return false
func validate_play ( seat_id : int , card_id : int , definition_id : StringName ) -> String :
	var player : RefCounted = _host . store . player ( _host . wuyong . provider ( _host , seat_id , card_id ) )
	if player == null :
		return '席位不存在：%d' % seat_id
	if not player . alive :
		return '已阵亡的角色不能打出牌（A 2.9）：席位 %d' % seat_id
	var instance : RefCounted = _host . store . card ( card_id )
	if instance == null :
		return '实体牌不存在：%d' % card_id
	if not _host . zones . cards_in ( player . hand_zone_id ) . has ( card_id ) :
		return '牌 %d 不在席位 %d 的手牌区' % [ card_id , seat_id ]
	if definition_id == &'shan' and not is_dodge_definition ( instance . definition_id ) :
		return '需要打出闪，实际牌为「%s」' % String ( instance . definition_id )
	if definition_id == &'sha' and not is_slash_definition ( instance . definition_id ) :
		return '需要打出杀，实际牌为「%s」' % String ( instance . definition_id )
	return ''
