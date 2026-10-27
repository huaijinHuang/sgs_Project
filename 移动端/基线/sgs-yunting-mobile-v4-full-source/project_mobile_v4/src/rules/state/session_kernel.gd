extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const ZoneIds = preload ( 'res://src/rules/zones/zone_ids.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const SettlementStackScript = preload ( 'res://src/rules/settlement/settlement_stack.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const AdvanceResultScript = preload ( 'res://src/rules/settlement/advance_result.gd' )
const ChoiceRequestScript = preload ( 'res://src/rules/settlement/choice_request.gd' )
const DecisionResultScript = preload ( 'res://src/rules/settlement/decision_result.gd' )
const VictoryResultScript = preload ( 'res://src/rules/victory/victory_result.gd' )
const DamageFrameScript = preload ( 'res://src/rules/settlement/damage_frame.gd' )
const ChainConductionFrameScript = preload ( 'res://src/rules/settlement/chain_conduction_frame.gd' )
const DyingFrameScript = preload ( 'res://src/rules/settlement/dying_frame.gd' )
const DeathFrameScript = preload ( 'res://src/rules/settlement/death_frame.gd' )
const TurnFrameScript = preload ( 'res://src/rules/turns/turn_frame.gd' )
const ActionValidatorScript = preload ( 'res://src/rules/actions/action_validator.gd' )
const EffectScopeScript = preload ( 'res://src/rules/settlement/effect_scope.gd' )
const EffectRegistryScript = preload ( 'res://src/rules/effects/effect_registry.gd' )
const NullifyFrameScript = preload ( 'res://src/rules/settlement/nullify_frame.gd' )
const JudgmentFrameScript = preload ( 'res://src/rules/settlement/judgment_frame.gd' )
const PinDianFrameScript = preload ( 'res://src/rules/settlement/pin_dian_frame.gd' )
const SlashFrameScript = preload ( 'res://src/rules/settlement/slash_frame.gd' )
const EffectChoiceFrameScript = preload ( 'res://src/rules/settlement/effect_choice_frame.gd' )
const SkillRegistryScript = preload ( 'res://src/rules/skills/skill_registry.gd' )
const FairyRulesScript = preload ( 'res://src/rules/skills/fairy_rules.gd' )
var fairy : RefCounted = FairyRulesScript . new ( )
const LonggongRulesScript = preload ( 'res://src/rules/skills/longgong_rules.gd' )
var longgong : RefCounted = LonggongRulesScript . new ( )
const JiantianRulesScript = preload ( 'res://src/rules/skills/jiantian_rules.gd' )
var jiantian : RefCounted = JiantianRulesScript . new ( )
const QinbaishengRulesScript = preload ( 'res://src/rules/skills/qinbaisheng_rules.gd' )
var qinbaisheng : RefCounted = QinbaishengRulesScript . new ( )
const WuyongRulesScript = preload ( 'res://src/rules/skills/wuyong_rules.gd' )
var wuyong : RefCounted = WuyongRulesScript . new ( )
const BoqingRulesScript = preload ( 'res://src/rules/skills/boqing_rules.gd' )
var boqing : RefCounted = BoqingRulesScript . new ( )
const TERMINATION_RUNNING := 0
const TERMINATION_CLEANUP := 1
const TERMINATION_FINISHED := 2
const DEFAULT_STEP_BUDGET := 2000
var state : RefCounted
var store : RefCounted
var zones : RefCounted
var catalog : RefCounted
var rng : RefCounted
var journal : RefCounted
var mode : RefCounted
var victory_strategy : RefCounted
var stack : RefCounted
var finished : bool = false
var _closed : bool = false
var pending_next_turn_from_seat : int = -1
var _processed_inputs : Array = [ ]
func accepted_inputs ( ) -> Array :
	return _processed_inputs . duplicate ( true )
func restore_accepted_inputs ( inputs : Array ) -> void :
	_processed_inputs = inputs . duplicate ( true )
var _action_validator : RefCounted = null
var _effect_registry : RefCounted = null
var _skill_registry : RefCounted = null
var _active_scope_id : int = -1
func _init (
	p_state : RefCounted ,
	p_store : RefCounted ,
	p_zones : RefCounted ,
	p_catalog : RefCounted ,
	p_rng : RefCounted ,
	p_journal : RefCounted ,
	p_mode : RefCounted ,
	p_victory_strategy : RefCounted
) -> void :
	state = p_state
	store = p_store
	zones = p_zones
	catalog = p_catalog
	rng = p_rng
	journal = p_journal
	mode = p_mode
	victory_strategy = p_victory_strategy
	stack = SettlementStackScript . new ( state )
	zones . bind_effect_host ( self )
func close ( ) -> void :
	if _closed :
		return
	_closed = true
	state . pending_request = null
	state . frames . clear ( )
	pending_next_turn_from_seat = -1
	_action_validator = null
	_skill_registry = null
	_effect_registry = null
func is_closed ( ) -> bool :
	return _closed
func state_revision ( ) -> int :
	return int ( state . revision )
func push_frame ( frame : RefCounted ) -> RefCounted :
	if _closed :
		return null
	frame . initialize ( self )
	stack . push ( frame )
	return frame
func pop_frame ( frame_id : int ) -> RefCounted :
	return stack . remove_frame ( frame_id )
func mode_config ( ) -> RefCounted :
	return mode
func seat_count ( ) -> int :
	return state . players . size ( )
func seat_ring_clockwise ( from_seat_id : int ) -> Array :
	var result : Array = [ ]
	var count := seat_count ( )
	if count <= 0 :
		return result
	var seats : Array = state . seat_id_list ( )
	var values : Array = [ ]
	for seat in seats :
		values . append ( int ( seat ) )
	if not values . has ( from_seat_id ) :
		return _sorted_ints ( values )
	var size := values . size ( )
	var start_index := values . find ( from_seat_id )
	for offset in range ( size ) :
		result . append ( int ( values [ ( start_index + offset ) % size ] ) )
	return result
func seat_ring_counter_clockwise ( from_seat_id : int ) -> Array :
	var result : Array = [ ]
	var count := seat_count ( )
	if count <= 0 :
		return result
	var seats : Array = state . seat_id_list ( )
	var values : Array = [ ]
	for seat in seats :
		values . append ( int ( seat ) )
	if not values . has ( from_seat_id ) :
		return _sorted_ints ( values )
	var size := values . size ( )
	var start_index := values . find ( from_seat_id )
	for offset in range ( size ) :
		result . append ( int ( values [ ( start_index - offset + size * size ) % size ] ) )
	return result
func numbered_seat_ids ( ) -> Array :
	var lord_seat_id := -1
	for seat_id in state . seat_id_list ( ) :
		var player : RefCounted = store . player ( int ( seat_id ) )
		if player != null and player . is_lord :
			if lord_seat_id != -1 : return [ ]
			lord_seat_id = int ( seat_id )
	return seat_ring_counter_clockwise ( lord_seat_id ) if lord_seat_id != -1 else [ ]
func seat_number ( seat_id : int ) -> int :
	return numbered_seat_ids ( ) . find ( seat_id ) + 1
func alive_ring_counter_clockwise ( from_seat_id : int ) -> Array :
	var result : Array = [ ]
	for seat_id in seat_ring_counter_clockwise ( from_seat_id ) :
		var player : RefCounted = store . player ( seat_id )
		if player != null and player . alive :
			result . append ( seat_id )
	return result
func next_alive_seat ( from_seat_id : int ) -> int :
	for seat_id in seat_ring_counter_clockwise ( from_seat_id ) :
		if seat_id == from_seat_id :
			continue
		var player : RefCounted = store . player ( seat_id )
		if player != null and player . alive :
			return seat_id
	return -1
func _sorted_ints ( values : Array ) -> Array :
	var result : Array = [ ]
	result . assign ( values )
	result . sort ( )
	return result
func move_cards ( request : RefCounted ) -> RefCounted :
	return zones . move_cards ( request )
func make_masked_move_request (
	source_zone_id : StringName ,
	target_zone_id : StringName ,
	card_ids : Array ,
	reason : StringName ,
	context : Dictionary = { }
) -> RefCounted :
	var request : RefCounted = make_move_request (
		source_zone_id , target_zone_id , card_ids , reason , context
	)
	request . masked_public_projection = true
	return request
func make_move_request (
	source_zone_id : StringName ,
	target_zone_id : StringName ,
	card_ids : Array ,
	reason : StringName = &'kernel' ,
	context : Dictionary = { } ,
	allow_equipment_replacement : bool = false
) -> RefCounted :
	var request : RefCounted = zones . make_request (
		source_zone_id , target_zone_id , card_ids , reason , allow_equipment_replacement
	)
	request . context = context . duplicate ( true )
	return request
func make_choice_for_frame ( frame : RefCounted ) -> RefCounted :
	var request : RefCounted = ChoiceRequestScript . new ( )
	request . frame_id = frame . frame_id
	request . revision = state_revision ( )
	return request
func slash_used_this_turn ( ) -> int :
	if state . turn == null :
		return 0
	return int ( state . turn . slash_used_this_turn )
func note_slash_used ( ) -> void :
	if state . turn != null :
		state . turn . slash_used_this_turn = int ( state . turn . slash_used_this_turn ) + 1
func action_validator ( ) -> RefCounted :
	if _action_validator == null :
		_action_validator = ActionValidatorScript . new ( self )
	return _action_validator
func rules_query ( ) -> RefCounted :
	return action_validator ( ) . query ( )
func effect_registry ( ) -> RefCounted :
	if _effect_registry == null :
		_effect_registry = EffectRegistryScript . new ( )
		_effect_registry . load_all ( )
		_effect_registry . bind_catalog_definitions ( catalog )
	return _effect_registry
func skill_registry ( ) -> RefCounted :
	if _skill_registry == null :
		_skill_registry = SkillRegistryScript . new ( )
		_skill_registry . initialize ( self )
	return _skill_registry
func skills_at_timing ( timing : String , event_context : Dictionary = { } ) -> Array :
	return skill_registry ( ) . triggered_instances ( timing , event_context )
func new_scope (
	owner_frame_id : int ,
	parent_scope_id : int ,
	scope_kind : int ,
	source_card_id : int ,
	source_seat_id_value : int ,
	affected_seat_id : int ,
	anchor_seat_id : int ,
	ask_order : Array
) -> RefCounted :
	state . next_scope_id = int ( state . next_scope_id ) + 1
	var scope : RefCounted = EffectScopeScript . new ( )
	scope . setup (
		int ( state . next_scope_id ) , owner_frame_id , parent_scope_id , scope_kind ,
		source_card_id , source_seat_id_value , affected_seat_id , anchor_seat_id , ask_order
	)
	state . effect_scopes [ int ( scope . scope_id ) ] = scope
	log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
		'action' : 'effect_scope_opened' ,
		'scope_id' : int ( scope . scope_id ) ,
		'scope_kind' : scope . kind_token ( ) ,
		'parent_scope_id' : parent_scope_id ,
		'source_card_id' : source_card_id ,
		'source_seat_id' : source_seat_id_value ,
		'affected_seat_id' : affected_seat_id ,
		'anchor_seat_id' : anchor_seat_id ,
		'owner_frame_id' : owner_frame_id ,
	} )
	return scope
func scope ( scope_id : int ) -> RefCounted :
	return state . scope ( scope_id )
func set_active_scope ( scope_id : int ) -> void :
	_active_scope_id = scope_id
func active_scope_id ( ) -> int :
	return _active_scope_id
func scope_lines ( ) -> PackedStringArray :
	var lines := PackedStringArray ( )
	var keys : Array = state . effect_scopes . keys ( )
	keys . sort ( )
	for key in keys :
		lines . append ( state . effect_scopes [ key ] . to_line ( ) )
	return lines
func nullify_candidates ( seat_id : int , effect_scope_id : int ) -> Array :
	var result : Array = [ ]
	var player : RefCounted = store . player ( seat_id )
	if player == null or not player . alive :
		return result
	for card_id in zones . cards_in ( player . hand_zone_id ) :
		if nullify_problem ( seat_id , int ( card_id ) , effect_scope_id ) == '' :
			result . append ( int ( card_id ) )
	result . sort ( )
	return result
func nullify_problem ( seat_id : int , card_id : int , effect_scope_id : int ) -> String :
	var player : RefCounted = store . player ( wuyong . provider ( self , seat_id , card_id ) )
	if player == null :
		return '席位不存在：%d' % seat_id
	if not player . alive :
		return '已阵亡的角色不能使用无懈可击（A 2.9）：席位 %d' % seat_id
	var instance : RefCounted = store . card ( card_id )
	if instance == null :
		return '实体牌不存在：%d' % card_id
	if not zones . cards_in ( player . hand_zone_id ) . has ( card_id ) :
		return '无懈可击必须从本人手牌使用：牌 %d 不在席位 %d 的手牌区' % [ card_id , seat_id ]
	var definition : RefCounted = catalog . definition ( instance . definition_id )
	if definition == null :
		return '牌定义不存在：%s' % String ( instance . definition_id )
	if definition . effect_id != &'effect_wuxiekeji' :
		return '需要无懈可击，实际牌为「%s」' % String ( instance . definition_id )
	var scope : RefCounted = state . scope ( effect_scope_id )
	if scope == null :
		return '效果作用域不存在：%d' % effect_scope_id
	if effect_scope_id != _active_scope_id :
		return '效果作用域不是当前活动作用域：收到 %d，当前 %d' % [
			effect_scope_id , _active_scope_id ,
		]
	if not scope . window_open ( ) :
		return '效果作用域 %d 的无懈窗口已关闭（状态 %s）' % [
			effect_scope_id , scope . state_token ( ) ,
		]
	return ''
func definition_of_card ( card_id : int ) -> RefCounted :
	var instance : RefCounted = store . card ( card_id )
	if instance == null :
		return null
	return catalog . definition ( instance . definition_id )
func effect_seat_id ( card_id : int ) -> int :
	return int ( state . effect_origins . get ( card_id , -1 ) ) if state . effect_origins . has ( card_id ) else -1
func note_effect_origin ( card_id : int , seat_id : int ) -> void :
	state . effect_origins [ card_id ] = seat_id
func is_finished_session ( ) -> bool :
	return finished or state . victory != null
func alive_ring_for_window ( from_seat_id : int ) -> Array :
	return alive_ring_counter_clockwise ( from_seat_id )
func pick_random_card ( card_ids : Array ) -> int :
	if card_ids . is_empty ( ) :
		return -1
	var sorted : Array = [ ]
	sorted . assign ( card_ids )
	sorted . sort ( )
	var index : int = rng . next_int_in_range ( 0 , sorted . size ( ) - 1 )
	return int ( sorted [ index ] )
func top_frame_is ( frame : RefCounted ) -> bool :
	if frame == null :
		return false
	var top : RefCounted = stack . top ( )
	if top == null :
		return false
	return int ( top . frame_id ) == int ( frame . frame_id )
func frame_active ( frame : RefCounted ) -> bool :
	if frame == null :
		return false
	var found : RefCounted = stack . find ( int ( frame . frame_id ) )
	if found == null :
		return false
	return not found . done
func jiu_boost_used ( seat_id : int ) -> bool :
	var used : Dictionary = state . jiu_boost_used
	return used . has ( _jiu_counter_key ( seat_id ) )
func note_jiu_boost ( seat_id : int ) -> void :
	var used : Dictionary = state . jiu_boost_used
	used [ _jiu_counter_key ( seat_id ) ] = true
	state . jiu_boost_used = used
	var player : RefCounted = store . player ( seat_id )
	if player != null :
		player . set_flag ( F2Enums . StateFlag . JIU_BOOST_USED , true )
		player . set_flag ( F2Enums . StateFlag . JIU_BOOST_READY , true )
func jiu_boost_pending ( seat_id : int ) -> bool :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return false
	return player . has_flag ( F2Enums . StateFlag . JIU_BOOST_READY )
func consume_jiu_boost ( seat_id : int ) -> bool :
	if not jiu_boost_pending ( seat_id ) :
		return false
	var player : RefCounted = store . player ( seat_id )
	player . set_flag ( F2Enums . StateFlag . JIU_BOOST_READY , false )
	return true
func reset_jiu_boost_for_turn ( ) -> void :
	state . jiu_boost_used = { }
	for seat_id in state . seat_id_list ( ) :
		var player : RefCounted = store . player ( int ( seat_id ) )
		if player == null :
			continue
		player . set_flag ( F2Enums . StateFlag . JIU_BOOST_USED , false )
		player . set_flag ( F2Enums . StateFlag . JIU_BOOST_READY , false )
func _jiu_counter_key ( seat_id : int ) -> String :
	var turn_number := 0
	if state . turn != null :
		turn_number = int ( state . turn . turn_number )
	return 'turn=%d:seat=%d' % [ turn_number , seat_id ]
func add_skipped_phase ( seat_id : int , phase : int ) -> void :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return
	var token := F2Enums . phase_skip_flag_token ( phase )
	if token == &'' :
		return
	player . flags [ token ] = true
	state . turn_skip_marks [ token ] = true
func phase_skipped ( seat_id : int , phase : int ) -> bool :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return false
	var token := F2Enums . phase_skip_flag_token ( phase )
	if token == &'' :
		return false
	return player . flags . has ( token )
func clear_skipped_phase ( seat_id : int , phase : int ) -> void :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return
	var token := F2Enums . phase_skip_flag_token ( phase )
	player . flags . erase ( token )
	state . turn_skip_marks . erase ( token )
func set_flipped ( seat_id : int , value : bool ) -> void :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return
	player . set_flag ( F2Enums . StateFlag . FLIPPED , value )
func set_chained ( seat_id : int , value : bool ) -> void :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return
	player . set_flag ( F2Enums . StateFlag . CHAINED , value )
func play_card (
	card_id : int ,
	seat_id : int ,
	reason : StringName ,
	context : Dictionary = { }
) -> RefCounted :
	var player : RefCounted = store . player ( wuyong . provider ( self , seat_id , card_id ) )
	if player == null :
		return zones . make_request ( &'' , &'' , [ ] , reason ) . duplicate ( )
	var merged : Dictionary = context . duplicate ( true )
	merged [ 'seat_id' ] = seat_id
	merged [ 'frame_id' ] = int ( stack . top ( ) . frame_id ) if stack . top ( ) != null else -1
	return zones . move_cards ( make_move_request (
		player . hand_zone_id , ZoneIds . PROCESSING , [ card_id ] , reason , merged
	) )
func card_destination_zone ( definition_id : StringName , seat_id : int ) -> StringName :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return ZoneIds . DISCARD_PILE
	var definition : RefCounted = catalog . definition ( definition_id )
	if definition == null :
		return ZoneIds . DISCARD_PILE
	match int ( definition . default_destination ) :
		CardEnums . ZoneKind . EQUIPMENT :
			return player . equipment_zone_id
		CardEnums . ZoneKind . TREASURE :
			return player . treasure_zone_id
		CardEnums . ZoneKind . JUDGMENT :
			return player . judgment_zone_id
		_ :
			return ZoneIds . DISCARD_PILE
func send_to_discard (
	card_ids : Array ,
	reason : StringName ,
	context : Dictionary = { }
) -> RefCounted :
	var result : RefCounted = null
	if card_ids . is_empty ( ) :
		return zones . make_empty_success ( ZoneIds . DISCARD_PILE , reason )
	var groups : Dictionary = zones . group_by_source_zone ( card_ids )
	var keys : Array = groups . keys ( )
	keys . sort_custom ( func ( a , b ) : return String ( a ) < String ( b ) )
	for index in range ( keys . size ( ) ) :
		var zone_id := StringName ( str ( keys [ index ] ) )
		var batch : Array = groups [ keys [ index ] ]
		var merged : Dictionary = context . duplicate ( true )
		merged [ 'reason_detail' ] = String ( reason )
		var move : RefCounted = zones . move_cards ( make_move_request (
			zone_id , ZoneIds . DISCARD_PILE , batch , reason , merged
		) )
		result = move
		if not move . ok :
			log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
				'reason' : '弃置失败' ,
				'error_code' : String ( move . error_code ) ,
				'message' : move . message ,
				'source_zone_id' : String ( zone_id ) ,
				'card_ids' : Array ( batch ) ,
				'completed_groups' : index ,
			} )
			return result
	return result
func kernel_new_choice_frame (
	seat_id : int ,
	choice_kind : int ,
	options : Array ,
	can_pass : bool ,
	p_context : Dictionary
) -> RefCounted :
	var frame : RefCounted = EffectChoiceFrameScript . new ( )
	frame . source_seat_id = seat_id
	frame . local [ 'choice_kind' ] = choice_kind
	frame . local [ 'seat_id' ] = seat_id
	frame . local [ 'options' ] = Array ( options )
	frame . local [ 'can_pass' ] = can_pass
	frame . local [ 'card_candidates' ] = Array ( p_context . get ( 'card_candidates' , [ ] ) )
	frame . local [ 'target_candidates' ] = Array ( p_context . get ( 'target_candidates' , [ ] ) )
	frame . local [ 'min_count' ] = int ( p_context . get ( 'min_count' , 1 ) )
	frame . local [ 'max_count' ] = int ( p_context . get ( 'max_count' , 1 ) )
	frame . local [ 'min_targets' ] = int ( p_context . get ( 'min_targets' , 0 ) )
	frame . local [ 'max_targets' ] = int ( p_context . get ( 'max_targets' , 0 ) )
	var request_context := p_context . duplicate ( true )
	request_context . erase ( 'card_candidates' )
	request_context . erase ( 'target_candidates' )
	request_context . erase ( 'min_count' )
	request_context . erase ( 'max_count' )
	request_context . erase ( 'min_targets' )
	request_context . erase ( 'max_targets' )
	frame . local [ 'context' ] = request_context
	push_frame ( frame )
	return frame
func on_equipment_left ( card_id : int , p_owner_seat_id : int ) -> bool :
	var instance : RefCounted = store . card ( card_id )
	if instance == null :
		return false
	if instance . definition_id != &'baiyinshizi' :
		log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'action' : 'after_leaving_equipment' ,
			'card_id' : card_id ,
			'definition_id' : String ( instance . definition_id ) ,
			'seat_id' : p_owner_seat_id ,
			'timing' : 'AFTER_LEAVING_EQUIPMENT' ,
			'effect' : 'none_defined' ,
		} )
		return false
	var player : RefCounted = store . player ( p_owner_seat_id )
	if player == null or not player . alive :
		return false
	var before : int = player . health
	var prevented : bool = fairy . prevent ( self , p_owner_seat_id , p_owner_seat_id , 'card' , 'baiyinshizi_heal' )
	var restored : int = 0 if prevented else heal ( p_owner_seat_id , 1 )
	log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : p_owner_seat_id ,
		'action' : 'baiyinshizi_heal_on_leave' ,
		'card_id' : card_id ,
		'before' : before ,
		'after' : player . health ,
		'amount' : restored ,
		'timing' : 'AFTER_LEAVING_EQUIPMENT' ,
	} )
	return restored > 0
func push_chain_damage_frame (
	origin_frame_id : int ,
	source_seat_id_value : int ,
	victim_seat_id : int ,
	amount : int ,
	attribute : int ,
	card_id : int ,
	origin_target_seat_id : int = -1
) -> RefCounted :
	var frame : RefCounted = DamageFrameScript . new ( )
	frame . source_seat_id = source_seat_id_value
	frame . target_seat_ids = [ victim_seat_id ]
	frame . local [ 'amount' ] = amount
	frame . local [ 'attribute' ] = attribute
	frame . local [ 'cause' ] = 'chain_conduction'
	frame . local [ 'card_id' ] = card_id
	frame . local [ 'prevented' ] = false
	frame . local [ 'chain_origin_frame_id' ] = origin_frame_id
	frame . local [ 'chain_origin_target_seat_id' ] = origin_target_seat_id
	frame . local [ 'chain_base_amount' ] = amount
	frame . local [ 'chain_origin_source_seat_id' ] = source_seat_id_value
	return push_frame ( frame )
func push_chain_conduction_frame (
	origin_frame_id : int ,
	origin_target_seat_id : int ,
	source_seat_id_value : int ,
	attribute : int ,
	chain_base_amount : int ,
	card_id : int ,
	anchor_seat_id : int ,
	seat_ring : Array
) -> RefCounted :
	var frame : RefCounted = ChainConductionFrameScript . new ( )
	frame . source_seat_id = source_seat_id_value
	frame . local [ 'origin_frame_id' ] = origin_frame_id
	frame . local [ 'origin_target_seat_id' ] = origin_target_seat_id
	frame . local [ 'source_seat_id' ] = source_seat_id_value
	frame . local [ 'attribute' ] = attribute
	frame . local [ 'chain_base_amount' ] = chain_base_amount
	frame . local [ 'card_id' ] = card_id
	frame . local [ 'anchor_seat_id' ] = anchor_seat_id
	frame . local [ 'seat_ring' ] = Array ( seat_ring )
	frame . local [ 'planned_seat_ids' ] = Array ( seat_ring )
	frame . local [ 'check_cursor' ] = 0
	frame . local [ 'completed_seat_ids' ] = [ ]
	frame . local [ 'checked_seat_ids' ] = [ ]
	frame . local [ 'skipped_seat_ids' ] = [ ]
	frame . local [ 'current_child_frame_id' ] = -1
	frame . local [ 'active_child_seat_id' ] = -1
	return push_frame ( frame )
func note_chain_child_result (
	scheduler_frame_id : int ,
	seat_id : int ,
	applied_amount : int ,
	prevented : bool ,
	child_frame_id : int
) -> void :
	var scheduler : RefCounted = stack . find ( scheduler_frame_id )
	if scheduler == null :
		return
	if stack . find ( scheduler_frame_id ) != scheduler :
		return
	if str ( scheduler . kind_token ( ) ) != 'CHAIN_CONDUCTION' :
		return
	scheduler . local [ 'child_result_captured' ] = true
	scheduler . local [ 'child_applied_amount' ] = applied_amount
	scheduler . local [ 'child_prevented' ] = prevented
	scheduler . local [ 'child_result_seat_id' ] = seat_id
	scheduler . local [ 'child_result_frame_id' ] = child_frame_id
func conduct_chain_reset (
	seat_id : int ,
	source_seat_id_value : int ,
	attribute : int ,
	amount : int ,
	card_id : int ,
	origin_frame_id : int
) -> void :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return
	set_chained ( seat_id , false )
	log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'chain_damaged_and_reset' ,
		'source_seat_id' : source_seat_id_value ,
		'attribute' : attribute ,
		'amount' : amount ,
		'card_id' : card_id ,
		'origin_frame_id' : origin_frame_id ,
	} )
func new_nullify_frame (
	anchor_seat_id : int ,
	affected_seat_id : int ,
	scope_id : int ,
	card_id : int
) -> RefCounted :
	var frame : RefCounted = NullifyFrameScript . new ( )
	frame . source_seat_id = anchor_seat_id
	frame . target_seat_ids = [ affected_seat_id ]
	frame . local [ 'scope_id' ] = scope_id
	frame . local [ 'card_id' ] = card_id
	return push_frame ( frame )
func new_slash_frame (
	source_seat_id_value : int ,
	targets : Array ,
	card_id : int ,
	extra : Dictionary = { }
) -> RefCounted :
	var frame : RefCounted = SlashFrameScript . new ( )
	frame . source_seat_id = source_seat_id_value
	frame . target_seat_ids = Array ( targets )
	frame . processing_card_ids = [ card_id ]
	frame . local [ 'card_id' ] = card_id
	for key in extra . keys ( ) :
		frame . local [ key ] = extra [ key ]
	return push_frame ( frame )
func new_judgment_frame (
	judged_seat_id : int ,
	source_seat_id_value : int ,
	reason : String ,
	extra : Dictionary = { }
) -> RefCounted :
	var frame : RefCounted = JudgmentFrameScript . new ( )
	frame . source_seat_id = source_seat_id_value
	frame . target_seat_ids = [ judged_seat_id ]
	frame . local [ 'judged_seat_id' ] = judged_seat_id
	frame . local [ 'reason' ] = reason
	for key in extra . keys ( ) :
		frame . local [ key ] = extra [ key ]
	return push_frame ( frame )
func new_pin_dian_frame (
	initiator_seat_id : int ,
	participants : Array ,
	reason : String
) -> RefCounted :
	var frame : RefCounted = PinDianFrameScript . new ( )
	frame . source_seat_id = initiator_seat_id
	frame . target_seat_ids = Array ( participants )
	frame . local [ 'initiator_seat_id' ] = initiator_seat_id
	frame . local [ 'participants' ] = Array ( participants )
	frame . local [ 'reason' ] = reason
	return push_frame ( frame )
func scope_nullified ( scope_id : int ) -> bool :
	var scope : RefCounted = state . scope ( scope_id )
	if scope == null :
		return false
	return bool ( scope . nullified )
func reveal_into_pool (
	owner_frame_id : int ,
	source_card_id : int ,
	source_seat_id : int ,
	count : int ,
	scope_id : int = -1 ,
	reason : StringName = &'harvest_reveal'
) -> Dictionary :
	var revealed : Array = [ ]
	var pool_id : int = 0
	while revealed . size ( ) < maxi ( 0 , count ) :
		var deck : RefCounted = store . zone ( ZoneIds . MAIN_DECK )
		if deck . size ( ) == 0 :
			var reshuffle : RefCounted = zones . reshuffle_discard_into_main_deck ( reason )
			if not reshuffle . ok :
				return { 'ok' : false , 'error' : reshuffle . message }
			deck = store . zone ( ZoneIds . MAIN_DECK )
			if deck . size ( ) == 0 :
				break
		var take : int = mini ( maxi ( 0 , count ) - revealed . size ( ) , deck . size ( ) )
		var batch : Array = Array ( deck . peek_top ( take ) )
		var creating := pool_id == 0
		var batch_pool_id := int ( state . next_pool_id ) + 1 if creating else pool_id
		var request : RefCounted = make_move_request (
			ZoneIds . MAIN_DECK , ZoneIds . PROCESSING , batch , reason ,
			{ 'seat_id' : source_seat_id , 'pool_id' : batch_pool_id }
		)
		request . transient_pool_id = batch_pool_id
		request . transient_pool_mode = &'create' if creating else &'extend'
		request . pool_initial_card_ids = batch . duplicate ( )
		request . pool_owner_frame_id = owner_frame_id
		request . pool_source_card_id = source_card_id
		request . pool_source_seat_id = source_seat_id
		request . pool_scope_id = scope_id
		request . actor_seat_id = source_seat_id
		var move : RefCounted = zones . move_cards ( request )
		if not move . ok : return { 'ok' : false , 'error' : move . message }
		if creating :
			pool_id = batch_pool_id
			state . next_pool_id = pool_id
		revealed . append_array ( Array ( move . moved_card_ids ) )
	if revealed . is_empty ( ) :
		return { 'ok' : true , 'pool_id' : 0 , 'revealed_card_ids' : [ ] }
	return { 'ok' : true , 'pool_id' : pool_id , 'revealed_card_ids' : revealed }
func transient_pool ( pool_id : int ) -> RefCounted :
	return state . transient_pool ( pool_id )
func pool_member_problem ( pool_id : int , card_id : int ) -> String :
	var pool : RefCounted = state . transient_pool ( pool_id )
	if pool == null :
		return '专属池不存在：%d（B 15.5：禁止扫描处理区推断成员）' % pool_id
	if bool ( pool . closed ) :
		return '专属池已关闭：%d' % pool_id
	if not pool . has_member ( card_id ) :
		return '实体牌 %d 不是池 %d 的剩余成员' % [ card_id , pool_id ]
	var instance : RefCounted = store . card ( card_id )
	if instance == null :
		return '实体牌 %d 不存在' % card_id
	if int ( instance . transient_pool_id ) != pool_id :
		return '实体牌 %d 的池标签 %d 与池 %d 不一致' % [
			card_id , int ( instance . transient_pool_id ) , pool_id ,
		]
	if instance . current_zone_id != ZoneIds . PROCESSING :
		return '池成员 %d 当前不在处理区：%s' % [ card_id , String ( instance . current_zone_id ) ]
	return ''
func pool_choice_candidates ( pool_id : int ) -> Array :
	var pool : RefCounted = state . transient_pool ( pool_id )
	var result : Array = [ ]
	if pool == null or bool ( pool . closed ) :
		return result
	for value in pool . remaining_card_ids :
		var card_id := int ( value )
		if pool_member_problem ( pool_id , card_id ) == '' :
			result . append ( card_id )
	result . sort ( )
	return result
func take_pool_card (
	pool_id : int ,
	card_id : int ,
	target_seat_id : int ,
	reason : StringName = &'harvest_gain'
) -> RefCounted :
	var player : RefCounted = store . player ( target_seat_id )
	var target_zone : StringName = player . hand_zone_id if player != null else &'zone:missing_hand'
	var request : RefCounted = make_move_request (
		ZoneIds . PROCESSING , target_zone , [ card_id ] , reason ,
		{ 'seat_id' : target_seat_id , 'pool_id' : pool_id }
	)
	request . transient_pool_id = pool_id
	request . transient_pool_mode = &'take'
	request . actor_seat_id = target_seat_id
	return zones . move_cards ( request )
func finalize_transient_pool ( pool_id : int , reason : StringName = &'harvest_cleanup' ) -> RefCounted :
	var pool : RefCounted = state . transient_pool ( pool_id )
	if pool == null or bool ( pool . closed ) :
		return zones . make_empty_success ( ZoneIds . PROCESSING , reason )
	var movable : Array = [ ]
	var stale : Array = [ ]
	for value in pool . remaining_card_ids :
		var card_id := int ( value )
		var instance : RefCounted = store . card ( card_id )
		if instance != null and instance . current_zone_id == ZoneIds . PROCESSING and int ( instance . transient_pool_id ) == pool_id :
			movable . append ( card_id )
		else :
			stale . append ( card_id )
	if movable . is_empty ( ) :
		for card_id in stale :
			pool . remove_member ( card_id )
			var instance : RefCounted = store . card ( card_id )
			if instance != null and int ( instance . transient_pool_id ) == pool_id :
				instance . transient_pool_id = 0
		pool . closed = true
		log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : pool . source_seat_id ,
			'action' : 'transient_pool_closed' ,
			'pool_id' : pool_id ,
			'card_id' : pool . source_card_id ,
			'remaining_moved' : 0 ,
			'stale_members' : stale ,
			'reason' : String ( reason ) ,
		} )
		return zones . make_empty_success ( ZoneIds . PROCESSING , reason )
	var request : RefCounted = make_move_request (
		ZoneIds . PROCESSING , ZoneIds . DISCARD_PILE , movable , reason ,
		{ 'pool_id' : pool_id , 'stale_members' : stale }
	)
	request . transient_pool_id = pool_id
	request . transient_pool_mode = &'clear'
	request . actor_seat_id = pool . source_seat_id
	var move : RefCounted = zones . move_cards ( request )
	if move . ok :
		for card_id in stale :
			pool . remove_member ( card_id )
		log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : pool . source_seat_id ,
			'action' : 'transient_pool_closed' ,
			'pool_id' : pool_id ,
			'card_id' : pool . source_card_id ,
			'remaining_moved' : move . moved_card_ids . size ( ) ,
			'moved_card_ids' : Array ( move . moved_card_ids ) ,
			'stale_members' : stale ,
			'reason' : String ( reason ) ,
		} )
	return move
func finalize_pools_of_frame ( frame_id : int , reason : StringName = &'frame_cleanup' ) -> Array :
	var finalized : Array = [ ]
	var ids : Array = state . transient_pools . keys ( )
	ids . sort ( )
	for value in ids :
		var pool : RefCounted = state . transient_pool ( int ( value ) )
		if pool == null or bool ( pool . closed ) :
			continue
		if int ( pool . owner_frame_id ) != frame_id :
			continue
		var move : RefCounted = finalize_transient_pool ( int ( value ) , reason )
		finalized . append ( {
			'pool_id' : int ( value ) ,
			'ok' : move . ok ,
			'moved_card_ids' : Array ( move . moved_card_ids ) ,
		} )
	return finalized
func collect_pool_consistency_problems ( ) -> PackedStringArray :
	var problems := PackedStringArray ( )
	var tagged := { }
	var ids : Array = state . transient_pools . keys ( )
	ids . sort ( )
	for value in ids :
		var pool_id := int ( value )
		var pool : RefCounted = state . transient_pool ( pool_id )
		if pool == null :
			problems . append ( '池表引用了不存在的池对象：%d' % pool_id )
			continue
		var seen := { }
		for raw in pool . remaining_card_ids :
			var card_id := int ( raw )
			if seen . has ( card_id ) :
				problems . append ( '池 %d 的剩余成员重复：%d' % [ pool_id , card_id ] )
			seen [ card_id ] = true
			if not pool . initial_card_ids . has ( card_id ) :
				problems . append ( '池 %d 的剩余成员 %d 不在初始亮出序列内' % [ pool_id , card_id ] )
			var instance : RefCounted = store . card ( card_id )
			if instance == null :
				problems . append ( '池 %d 的成员 %d 不是已登记的实体牌' % [ pool_id , card_id ] )
				continue
			if instance . current_zone_id != ZoneIds . PROCESSING :
				problems . append ( '池 %d 的成员 %d 当前不在处理区：%s' % [
					pool_id , card_id , String ( instance . current_zone_id ) ,
				] )
			if int ( instance . transient_pool_id ) != pool_id :
				problems . append ( '池 %d 的成员 %d 标签不一致：%d' % [
					pool_id , card_id , int ( instance . transient_pool_id ) ,
				] )
			if tagged . has ( card_id ) :
				problems . append ( '实体牌 %d 同时属于多个池：%d 与 %d' % [
					card_id , int ( tagged [ card_id ] ) , pool_id ,
				] )
			tagged [ card_id ] = pool_id
	for card_id in state . cards . keys ( ) :
		var instance : RefCounted = store . card ( int ( card_id ) )
		if instance == null :
			continue
		var tag := int ( instance . transient_pool_id )
		if tag <= 0 :
			continue
		var pool : RefCounted = state . transient_pool ( tag )
		if pool == null :
			problems . append ( '实体牌 %d 带池标签 %d 但没有对应的池（禁止扫描处理区补齐）' % [ card_id , tag ] )
			continue
		if bool ( pool . closed ) :
			problems . append ( '实体牌 %d 带池标签 %d 但该池已关闭' % [ card_id , tag ] )
			continue
		if not tagged . has ( int ( card_id ) ) :
			problems . append ( '实体牌 %d 带池标签 %d 但不是该池的剩余成员' % [ card_id , tag ] )
	return problems
func zone_main_deck ( ) -> StringName :
	return ZoneIds . MAIN_DECK
func zone_discard_pile ( ) -> StringName :
	return ZoneIds . DISCARD_PILE
func zone_processing ( ) -> StringName :
	return ZoneIds . PROCESSING
func hand_card_ids_of_definition ( seat_id : int , definition_id : StringName ) -> Array :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return [ ]
	var result : Array = [ ]
	for card_id in zones . cards_in ( player . hand_zone_id ) :
		var instance : RefCounted = store . card ( card_id )
		if instance != null and instance . definition_id == definition_id :
			result . append ( card_id )
	result . sort ( )
	return result
func hand_count ( seat_id : int ) -> int :
	return zones . hand_count ( seat_id )
func all_character_card_ids ( seat_id : int ) -> Array :
	var player : RefCounted = store . player ( seat_id )
	if player == null :
		return [ ]
	var result : Array = [ ]
	for zone_id in player . character_zone_ids ( ) :
		for card_id in zones . cards_in ( zone_id ) :
			result . append ( card_id )
	result . sort ( )
	return result
func log_event ( event_type : StringName , payload : Dictionary ) -> Dictionary :
	var frame : RefCounted = stack . top ( )
	var record := payload . duplicate ( true )
	record [ 'turn_number' ] = int ( state . turn . turn_number ) if state . turn != null else 0
	record [ 'turn_seat_id' ] = int ( state . turn . turn_seat_id ) if state . turn != null else -1
	record [ 'phase' ] = int ( state . turn . phase ) if state . turn != null else -1
	record [ 'phase_label' ] = F2Enums . phase_label ( int ( state . turn . phase ) ) if state . turn != null else ''
	record [ 'frame_id' ] = frame . frame_id if frame != null else -1
	record [ 'parent_frame_id' ] = frame . parent_frame_id if frame != null else -1
	record [ 'frame_kind' ] = frame . kind_token ( ) if frame != null else ''
	record [ 'frame_step' ] = frame . step_name ( ) if frame != null else ''
	record [ 'resolution_depth' ] = stack . resolution_depth ( )
	record [ 'revision' ] = state_revision ( )
	return journal . append ( event_type , record )
func publish_request ( frame : RefCounted , request : RefCounted ) -> RefCounted :
	if int ( request . seat_id ) < 0 :
		request . seat_id = frame . source_seat_id
	state . request_seq = int ( state . request_seq ) + 1
	request . seq = int ( state . request_seq )
	request . frame_id = frame . frame_id
	request . owner_frame_id = frame . frame_id
	request . request_id = StringName ( '%d:%d:%s' % [
		frame . frame_id , request . seq , request . kind_token ( ) ,
	] )
	request . revision = state_revision ( )
	request . token = request_token ( frame , request )
	request . session_id = state . session_id
	request . protocol_version = state . protocol_version
	request . payload_whitelist = payload_whitelist_for ( request . kind )
	request . dependency_note = 'frame=%d;rev=%d;cards=%d;seats=%d' % [
		request . frame_id , request . revision ,
		Array ( request . card_candidates ) . size ( ) , Array ( request . target_candidates ) . size ( ) ,
	]
	state . pending_request = request
	log_event ( EventJournalScript . EVENT_CHOICE_REQUESTED , {
		'request_id' : String ( request . request_id ) ,
		'request_seq' : request . seq ,
		'seat_id' : request . seat_id ,
		'kind' : request . kind_token ( ) ,
		'frame_id' : frame . frame_id ,
		'action_count' : request . actions . size ( ) ,
		'card_candidate_count' : request . card_candidates . size ( ) ,
		'target_candidate_count' : request . target_candidates . size ( ) ,
		'options' : Array ( request . options ) ,
		'can_pass' : request . can_pass ,
		'min_count' : request . min_count ,
		'max_count' : request . max_count ,
		'min_targets' : request . min_targets ,
		'max_targets' : request . max_targets ,
		'context' : request . context . duplicate ( true ) ,
	} )
	return request
func request_token ( frame : RefCounted , request : RefCounted ) -> String :
	var parts := PackedStringArray ( )
	parts . append ( 'frame=%d' % frame . frame_id )
	parts . append ( 'kind=%s' % request . kind_token ( ) )
	var card_ids : Array = [ ]
	card_ids . append_array ( request . card_candidates )
	card_ids . append_array ( frame . processing_card_ids )
	card_ids . sort ( )
	parts . append ( 'cards=%s' % _card_facts ( card_ids ) )
	var seat_ids : Array = [ ]
	seat_ids . append ( request . seat_id )
	seat_ids . append_array ( frame . target_seat_ids )
	seat_ids . append_array ( request . target_candidates )
	if request . context . has ( 'dropping_seat_id' ) :
		seat_ids . append ( int ( request . context [ 'dropping_seat_id' ] ) )
	if request . context . has ( 'killer_seat_id' ) :
		seat_ids . append ( int ( request . context [ 'killer_seat_id' ] ) )
	var unique_seats := { }
	for seat_id in seat_ids :
		if int ( seat_id ) >= 0 :
			unique_seats [ int ( seat_id ) ] = true
	seat_ids = unique_seats . keys ( )
	seat_ids . sort ( )
	parts . append ( 'seats=%s' % _seat_facts ( seat_ids ) )
	return '|' . join ( parts )
func _card_facts ( card_ids : Array ) -> String :
	var parts := PackedStringArray ( )
	for card_id in card_ids :
		var instance : RefCounted = store . card ( int ( card_id ) )
		if instance == null :
			parts . append ( '%d:missing' % int ( card_id ) )
		else :
			parts . append ( '%d:%s' % [ int ( card_id ) , String ( instance . current_zone_id ) ] )
	return ',' . join ( parts )
func _seat_facts ( seat_ids : Array ) -> String :
	var parts := PackedStringArray ( )
	for seat_id in seat_ids :
		var player : RefCounted = store . player ( int ( seat_id ) )
		if player == null :
			parts . append ( '%d:missing' % int ( seat_id ) )
		else :
			parts . append ( '%d:%s:%d:%d:%d' % [
				int ( seat_id ) , str ( player . alive ) , player . health , player . max_health ,
				hand_count ( int ( seat_id ) ) ,
			] )
	return ',' . join ( parts )
func advance_until_boundary ( p_budget : int = -1 ) -> RefCounted :
	var result : RefCounted = AdvanceResultScript . new ( )
	result . revision = state_revision ( )
	result . journal_seq = journal . size ( )
	if _closed :
		result . status = AdvanceResultScript . STATUS_ERROR
		result . error_code = &'SESSION_CLOSED'
		result . message = '会话已关闭，不能继续推进'
		return result
	if finished and state . termination_state == TERMINATION_FINISHED :
		result . status = AdvanceResultScript . STATUS_FINISHED
		result . victory = state . victory
		return result
	var budget := DEFAULT_STEP_BUDGET if p_budget < 0 else p_budget
	while true :
		if budget <= 0 :
			result . status = AdvanceResultScript . STATUS_BUDGET_YIELD
			result . message = '步数预算耗尽，仅让出执行，不产生胜负'
			_finish_advance_result ( result )
			return result
		budget -= 1
		if finished or state . victory != null :
			if run_termination_cleanup ( ) :
				result . status = AdvanceResultScript . STATUS_FINISHED
				result . victory = state . victory
			else :
				result . status = AdvanceResultScript . STATUS_BUDGET_YIELD
				result . message = '终局技术收尾未完成（CLEANUP），按计算预算让出执行；不返回 NEED_INPUT'
			_finish_advance_result ( result )
			return result
		wuyong . enforce ( self )
		if state . pending_request != null :
			result . status = AdvanceResultScript . STATUS_NEED_INPUT
			result . request = state . pending_request
			_finish_advance_result ( result )
			return result
		var frame : RefCounted = stack . top ( )
		if frame == null and pending_next_turn_from_seat >= 0 :
			var next_anchor : int = pending_next_turn_from_seat
			pending_next_turn_from_seat = -1
			begin_next_turn ( next_anchor )
			frame = stack . top ( )
		if frame == null :
			result . status = AdvanceResultScript . STATUS_ERROR
			result . error_code = &'NO_ACTIVE_FRAME'
			result . message = '结算栈为空：回合结算已全部完成，但没有产生待答请求或终局结果'
			_finish_advance_result ( result )
			return result
		var stepping_frame_id : int = frame . frame_id
		var step_result : RefCounted = frame . step ( )
		result . steps += 1
		if step_result == null :
			result . status = AdvanceResultScript . STATUS_ERROR
			result . error_code = &'FRAME_STEP_FAILED'
			result . message = '结算帧 %d(%s) 的 step() 未返回结果（运行期异常）' % [
				stepping_frame_id , frame . kind_token ( ) ,
			]
			_finish_advance_result ( result )
			return result
		if step_result . status == StepResultScript . STATUS_NEED_INPUT :
			if wuyong . intercept_response ( self , state . pending_request ) or longgong . intercept_response ( self , state . pending_request ) : continue
			result . status = AdvanceResultScript . STATUS_NEED_INPUT
			result . request = step_result . request
			_finish_advance_result ( result )
			return result
		if step_result . status == StepResultScript . STATUS_SPEC_GAP :
			result . status = AdvanceResultScript . STATUS_SPEC_GAP
			result . error_code = step_result . error_code
			result . message = step_result . message
			_finish_advance_result ( result )
			return result
		if step_result . status == StepResultScript . STATUS_ERROR :
			result . status = AdvanceResultScript . STATUS_ERROR
			result . error_code = step_result . error_code
			result . message = step_result . message
			_finish_advance_result ( result )
			return result
		if frame . done :
			var popped : RefCounted = pop_frame ( stepping_frame_id )
			if popped == null :
				result . status = AdvanceResultScript . STATUS_ERROR
				result . error_code = &'FRAME_NOT_FOUND'
				result . message = '已结束的结算帧 %d 不在栈内' % stepping_frame_id
				_finish_advance_result ( result )
				return result
			log_event ( EventJournalScript . EVENT_FRAME_POPPED , {
				'frame_id' : popped . frame_id ,
				'frame_kind' : popped . kind_token ( ) ,
				'parent_frame_id' : popped . parent_frame_id ,
				'result_code' : String ( popped . result_code ) ,
				'depth_after' : stack . resolution_depth ( ) ,
			} )
			if pending_next_turn_from_seat >= 0 :
				var from_seat : int = pending_next_turn_from_seat
				pending_next_turn_from_seat = -1
				begin_next_turn ( from_seat )
	result . status = AdvanceResultScript . STATUS_BUDGET_YIELD
	result . message = '步数预算耗尽，仅让出执行，不产生胜负'
	_finish_advance_result ( result )
	return result
func _finish_advance_result ( result : RefCounted ) -> void :
	result . revision = state_revision ( )
	result . journal_seq = journal . size ( )
func run_termination_cleanup ( ) -> bool :
	if state . termination_state == TERMINATION_FINISHED :
		return true
	if state . termination_state == TERMINATION_RUNNING :
		state . termination_state = TERMINATION_CLEANUP
		log_event ( EventJournalScript . EVENT_VICTORY_CHECK , {
			'trigger_seat_id' : -1 ,
			'finished' : true ,
			'action' : 'termination_cleanup_started' ,
			'winning_camp' : String ( state . victory . winning_camp ) if state . victory != null else '' ,
			'reason' : 'game_finished_stop_remaining_effects' ,
		} )
	if state . pending_request != null :
		var request : RefCounted = state . pending_request
		log_event ( EventJournalScript . EVENT_REQUEST_OVERTAKEN , {
			'request_id' : String ( request . request_id ) ,
			'request_seq' : int ( request . seq ) ,
			'seat_id' : int ( request . seat_id ) ,
			'owner_frame_id' : int ( request . owner_frame_id ) ,
			'reason' : 'game_finished_cleanup' ,
		} )
		state . pending_request = null
	var processing : Array = zones . cards_in ( ZoneIds . PROCESSING )
	var unique : Array = [ ]
	for card_id in processing :
		if not unique . has ( int ( card_id ) ) :
			unique . append ( int ( card_id ) )
	unique . sort ( )
	if not unique . is_empty ( ) :
		log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : -1 ,
			'action' : 'termination_cleanup_processing_zone' ,
			'card_ids' : unique ,
			'count' : unique . size ( ) ,
		} )
		send_to_discard ( unique , &'termination_cleanup' , { 'reason' : 'game_finished' } )
	if not state . frames . is_empty ( ) :
		log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : -1 ,
			'action' : 'termination_cleanup_frames_removed' ,
			'frame_count' : state . frames . size ( ) ,
		} )
		state . frames . clear ( )
	state . termination_state = TERMINATION_FINISHED
	finished = true
	if not state . game_finished_logged :
		state . game_finished_logged = true
		log_event ( EventJournalScript . EVENT_GAME_FINISHED , {
			'winning_camp' : String ( state . victory . winning_camp ) if state . victory != null else '' ,
			'surviving_members' : Array ( state . victory . surviving_members ) if state . victory != null else [ ] ,
			'reason_code' : int ( state . victory . reason_code ) if state . victory != null else 0 ,
			'reason_text' : str ( state . victory . reason_text ) if state . victory != null else '' ,
			'trigger_seat_id' : int ( state . victory . trigger_seat_id ) if state . victory != null else -1 ,
			'revealed_identities' : state . victory . revealed_identities . duplicate ( true ) if state . victory != null else [ ] ,
			'termination_state' : 'FINISHED' ,
		} )
	return true
func _stack_ids ( ) -> String :
	var parts := PackedStringArray ( )
	for frame in state . frames :
		parts . append ( '%d:%s' % [ int ( frame . frame_id ) , frame . kind_token ( ) ] )
	return ',' . join ( parts )
func step_once ( ) -> RefCounted :
	if _closed :
		return StepResultScript . make_error ( &'SESSION_CLOSED' , '会话已关闭，不能继续推进' )
	wuyong . enforce ( self )
	var frame : RefCounted = stack . top ( )
	if finished or state . victory != null :
		return advance_until_boundary ( 1 )
	if frame == null :
		return advance_until_boundary ( 0 )
	var stepping_frame_id : int = frame . frame_id
	var step_result : RefCounted = frame . step ( )
	if step_result != null and step_result . status == StepResultScript . STATUS_NEED_INPUT and ( wuyong . intercept_response ( self , state . pending_request ) or longgong . intercept_response ( self , state . pending_request ) ) : return StepResultScript . make_ok ( )
	if frame . done :
		var popped : RefCounted = pop_frame ( stepping_frame_id )
		if popped == null :
			return StepResultScript . make_error (
				&'FRAME_NOT_FOUND' , '已结束的结算帧 %d 不在栈内' % stepping_frame_id
			)
		log_event ( EventJournalScript . EVENT_FRAME_POPPED , {
			'frame_id' : popped . frame_id ,
			'frame_kind' : popped . kind_token ( ) ,
			'parent_frame_id' : popped . parent_frame_id ,
			'result_code' : String ( popped . result_code ) ,
			'depth_after' : stack . resolution_depth ( ) ,
		} )
	return step_result
const DECISION_ENVELOPE_KEYS := [
	'session_id' , 'protocol_version' , 'request_id' , 'request_seq' , 'seat_id' ,
	'kind' , 'revision' , 'based_on_revision' , 'dependency_token' , 'submission_id' ,
]
const DECISION_PAYLOAD_KEYS := {
	'CHOOSE_ACTION' : [
		'action_kind' , 'card_id' , 'card_ids' , 'targets' , 'option' , 'pass' ,
		'effect_scope_id' , 'forced_slash_target_seat_id' ,
	] ,
	'CHOOSE_CARDS' : [ 'card_id' , 'card_ids' , 'pass' ] ,
	'CHOOSE_TARGETS' : [ 'targets' ] ,
	'CHOOSE_OPTION' : [ 'option' , 'pass' ] ,
	'CONFIRM_SKILL' : [ 'option' , 'pass' ] ,
	'JUDGMENT_CHOICE' : [ 'option' , 'rank' ] ,
}
const DECISION_AUTHORITY_ONLY_KEYS := [ 'input_seq' ]
static func payload_whitelist_for ( kind : int ) -> Array :
	var token := F2Enums . choice_kind_token ( kind )
	var keys : Array = DECISION_PAYLOAD_KEYS . get ( token , [ ] )
	return Array ( keys )
func _decision_envelope_problem ( request : RefCounted , raw : Dictionary , revision : int ) -> String :
	if raw . has ( 'dependency_token' ) and ( not raw . dependency_token is String or raw . dependency_token != request . public_dependency_token ( ) ) :
		return '请求依赖标识不匹配'
	var raw_session := str ( raw . get ( 'session_id' , '' ) )
	if raw_session != '' and raw_session != String ( state . session_id ) :
		return '答复来自其他会话：本会话 %s，收到 %s（B v1.3.2 16.4）' % [
			String ( state . session_id ) , raw_session ,
		]
	var raw_protocol := str ( raw . get ( 'protocol_version' , '' ) )
	if raw_protocol != '' and raw_protocol != String ( state . protocol_version ) :
		return '协议版本不匹配：本会话 %s，收到 %s（B v1.3.2 16.4）' % [
			String ( state . protocol_version ) , raw_protocol ,
		]
	var request_id_value := str ( raw . get ( 'request_id' , '' ) )
	if request_id_value != String ( request . request_id ) :
		return '请求 ID 不匹配：当前 %s，收到 %s' % [ String ( request . request_id ) , request_id_value ]
	if raw . has ( 'request_seq' ) and int ( raw . get ( 'request_seq' , -1 ) ) != int ( request . seq ) :
		return '请求序号不匹配：当前 %d，收到 %d' % [ int ( request . seq ) , int ( raw . get ( 'request_seq' , -1 ) ) ]
	var raw_seat := int ( raw . get ( 'seat_id' , request . seat_id ) )
	if raw_seat != int ( request . seat_id ) :
		return '请求 %s 属于席位 %d，收到席位 %d 的答复' % [
			String ( request . request_id ) , int ( request . seat_id ) , raw_seat ,
		]
	if raw . has ( 'based_on_revision' ) and raw . has ( 'revision' ) and int ( raw . get ( 'based_on_revision' , -1 ) ) != int ( raw . get ( 'revision' , -1 ) ) :
		return 'based_on_revision 与 revision 冲突：%d 与 %d（B v1.3.2 16.4：不允许静默取其一）' % [
			int ( raw . get ( 'based_on_revision' , -1 ) ) , int ( raw . get ( 'revision' , -1 ) ) ,
		]
	var submitted_revision := revision
	if raw . has ( 'based_on_revision' ) :
		submitted_revision = int ( raw . get ( 'based_on_revision' , revision ) )
	elif raw . has ( 'revision' ) :
		submitted_revision = int ( raw . get ( 'revision' , revision ) )
	if submitted_revision > revision :
		return '答复依据的修订号来自未来：当前 %d，收到 %d' % [ revision , submitted_revision ]
	for key in raw . keys ( ) :
		var key_text := String ( key )
		if DECISION_AUTHORITY_ONLY_KEYS . has ( key_text ) :
			return '客户端不得指定权威端分配的字段「%s」（B v1.3.2 16.3）' % key_text
		if key_text == 'payload' :
			continue
		if DECISION_ENVELOPE_KEYS . has ( key_text ) :
			continue
		if not request . payload_whitelist . has ( key_text ) :
			return '请求种类 %s 不接受字段「%s」（payload 白名单：%s）' % [
				request . kind_token ( ) , key_text , str ( request . payload_whitelist ) ,
			]
	return ''
func decision_based_on_revision ( raw : Dictionary , revision : int ) -> int :
	if raw . has ( 'based_on_revision' ) :
		return int ( raw . get ( 'based_on_revision' , revision ) )
	if raw . has ( 'revision' ) :
		return int ( raw . get ( 'revision' , revision ) )
	return revision
func submit_decision ( seat_id : int , raw : Dictionary ) -> RefCounted :
	var result : RefCounted = DecisionResultScript . new ( )
	var revision := state_revision ( )
	if _closed :
		result . reject ( &'SESSION_CLOSED' , '会话已关闭，不能提交答复' , revision )
		return result
	result . revision_before = revision
	result . revision_after = revision
	if raw == null :
		result . reject ( DecisionResultScript . ERROR_MALFORMED_INPUT , '答复不是有效字典' , revision )
		return result
	var pending : RefCounted = state . pending_request
	var envelope_problem := ''
	if pending != null :
		envelope_problem = _decision_envelope_problem ( pending , raw , revision )
	if envelope_problem != '' :
		var envelope_code := DecisionResultScript . ERROR_MALFORMED_INPUT
		if envelope_problem . begins_with ( '请求 ID' ) :
			envelope_code = DecisionResultScript . ERROR_STALE_REQUEST_ID
		elif envelope_problem . begins_with ( '答复来自其他会话' ) or envelope_problem . begins_with ( '协议版本' ) :
			envelope_code = DecisionResultScript . ERROR_PROTOCOL_MISMATCH
		elif envelope_problem . begins_with ( '答复依据的修订号' ) :
			envelope_code = DecisionResultScript . ERROR_STALE_REVISION
		elif envelope_problem . begins_with ( '请求 ' ) and envelope_problem . contains ( '席位' ) :
			envelope_code = DecisionResultScript . ERROR_WRONG_SEAT
		result . reject ( envelope_code , envelope_problem , revision )
		return result
	if pending == null :
		result . reject ( DecisionResultScript . ERROR_NO_PENDING_REQUEST , '当前没有待答请求' , revision )
		return result
	var request : RefCounted = pending
	if seat_id != int ( request . seat_id ) :
		result . reject (
			DecisionResultScript . ERROR_WRONG_SEAT ,
			'请求 %s 属于席位 %d，收到席位 %d 的答复' % [
				String ( request . request_id ) , int ( request . seat_id ) , seat_id ,
			] ,
			revision
		)
		return result
	var frame : RefCounted = stack . find ( request . frame_id )
	if frame == null :
		result . reject (
			DecisionResultScript . ERROR_NO_ACTIVE_FRAME ,
			'请求所属帧 %d 已不在结算栈内' % request . frame_id ,
			revision
		)
		return result
	var normalized := _normalize_decision ( raw )
	normalized [ 'request_seq' ] = int ( request . seq )
	_apply_canonical_slash_target_order ( request , normalized )
	var problem := _validate_decision ( request , normalized )
	if problem != '' :
		result . reject ( DecisionResultScript . ERROR_RULE_REJECTED , problem , revision )
		return result
	var token := request_token ( frame , request )
	if token != request . token :
		result . reject (
			DecisionResultScript . ERROR_STALE_TOKEN ,
			'答复过期：请求所依赖的状态已变化（%s → %s）' % [ request . token , token ] ,
			revision
		)
		return result
	var step_result : RefCounted = frame . handle_decision ( normalized )
	if step_result . status == StepResultScript . STATUS_ERROR :
		result . reject ( step_result . error_code , step_result . message , revision )
		return result
	if step_result . status == StepResultScript . STATUS_SPEC_GAP :
		result . reject ( step_result . error_code , step_result . message , revision )
		return result
	state . pending_request = null
	state . input_seq = int ( state . input_seq ) + 1
	state . revision = revision + 1
	result . accept ( request . request_id , int ( request . seq ) , seat_id )
	result . decision = normalized
	result . input_seq = int ( state . input_seq )
	result . revision_after = state_revision ( )
	result . based_on_revision = decision_based_on_revision ( raw , revision )
	_processed_inputs . append ( {
		'request_id' : String ( request . request_id ) ,
		'request_seq' : int ( request . seq ) ,
		'seat_id' : seat_id ,
		'input_seq' : result . input_seq ,
		'submission_id' : str ( raw . get ( 'submission_id' , '' ) ) ,
		'kind' : request . kind_token ( ) ,
		'decision' : normalized . duplicate ( true ) ,
		'based_on_revision' : result . based_on_revision ,
	} )
	log_event ( EventJournalScript . EVENT_DECISION_ACCEPTED , {
		'request_id' : String ( result . request_id ) ,
		'request_seq' : int ( result . request_seq ) ,
		'seat_id' : seat_id ,
		'kind' : request . kind_token ( ) ,
		'decision' : normalized . duplicate ( true ) ,
		'input_seq' : result . input_seq ,
		'based_on_revision' : result . based_on_revision ,
		'submission_id' : str ( raw . get ( 'submission_id' , '' ) ) ,
	} )
	return result
func preview_decision ( request_id : String , draft : Dictionary ) -> Dictionary :
	if _closed :
		return { 'ok' : false , 'code' : 'SESSION_CLOSED' , 'problem' : '会话已关闭' }
	var request : RefCounted = state . pending_request
	if request == null :
		return { 'ok' : false , 'code' : 'NO_PENDING_REQUEST' , 'problem' : '当前没有待答请求' }
	if request_id != '' and request_id != String ( request . request_id ) :
		return {
			'ok' : false , 'code' : 'STALE_REQUEST_ID' ,
			'problem' : '请求 ID 不匹配：当前 %s，收到 %s' % [ String ( request . request_id ) , request_id ] ,
		}
	var revision := state_revision ( )
	var envelope := _decision_envelope_problem ( request , _with_request_id ( draft , request ) , revision )
	if envelope != '' :
		return { 'ok' : false , 'code' : 'ENVELOPE_REJECTED' , 'problem' : envelope }
	var normalized := _normalize_decision ( draft )
	normalized [ 'request_seq' ] = int ( request . seq )
	_apply_canonical_slash_target_order ( request , normalized )
	var problem := _validate_decision ( request , normalized )
	if problem != '' :
		return { 'ok' : false , 'code' : 'RULE_REJECTED' , 'problem' : problem , 'can_confirm' : false }
	var preview_frame : RefCounted = stack . find ( request . frame_id )
	if preview_frame == null :
		return {
			'ok' : false , 'code' : 'NO_ACTIVE_FRAME' ,
			'problem' : '请求所属帧 %d 已不在结算栈内' % request . frame_id , 'can_confirm' : false ,
		}
	if request_token ( preview_frame , request ) != request . token :
		return { 'ok' : false , 'code' : 'STALE_TOKEN' , 'problem' : '请求所依赖的状态已变化' , 'can_confirm' : false }
	return {
		'ok' : true ,
		'code' : '' ,
		'problem' : '' ,
		'can_confirm' : true ,
		'request_id' : String ( request . request_id ) ,
		'kind' : request . kind_token ( ) ,
		'selected_card_ids' : Array ( normalized . get ( 'card_ids' , [ ] ) ) ,
		'selected_targets' : Array ( normalized . get ( 'targets' , [ ] ) ) ,
		'allowed_additional_cards' : _remaining_candidates ( request . card_candidates , normalized . get ( 'card_ids' , [ ] ) ) ,
		'allowed_additional_targets' : _remaining_candidates ( request . target_candidates , normalized . get ( 'targets' , [ ] ) ) ,
		'revision' : revision ,
	}
func _with_request_id ( draft : Dictionary , request : RefCounted ) -> Dictionary :
	var copy := draft . duplicate ( true )
	if not copy . has ( 'request_id' ) :
		copy [ 'request_id' ] = String ( request . request_id )
	return copy
func _remaining_candidates ( candidates : Array , chosen : Array ) -> Array :
	var picked := { }
	for value in chosen :
		picked [ int ( value ) ] = true
	var result : Array = [ ]
	for value in candidates :
		if not picked . has ( int ( value ) ) :
			result . append ( int ( value ) )
	result . sort ( )
	return result
func _normalize_decision ( raw : Dictionary ) -> Dictionary :
	var decision := {
		'kind' : str ( raw . get ( 'kind' , '' ) ) ,
		'action_kind' : str ( raw . get ( 'action_kind' , '' ) ) ,
		'card_id' : int ( raw . get ( 'card_id' , -1 ) ) ,
		'card_ids' : [ ] ,
		'targets' : [ ] ,
		'option' : str ( raw . get ( 'option' , '' ) ) ,
		'pass' : bool ( raw . get ( 'pass' , false ) ) ,
		'rank' : int ( raw . get ( 'rank' , CardEnums . RANK_NONE ) ) ,
		'effect_scope_id' : int ( raw . get ( 'effect_scope_id' , -1 ) ) ,
	}
	if raw . has ( 'forced_slash_target_seat_id' ) :
		decision [ 'forced_slash_target_seat_id' ] = int ( raw [ 'forced_slash_target_seat_id' ] )
	var raw_cards : Variant = raw . get ( 'card_ids' , null )
	if raw_cards is Array :
		for card_id in raw_cards :
			decision [ 'card_ids' ] . append ( int ( card_id ) )
		decision [ 'card_ids' ] . sort ( )
	var raw_targets : Variant = raw . get ( 'targets' , null )
	if raw_targets is Array :
		for seat_id in raw_targets :
			decision [ 'targets' ] . append ( int ( seat_id ) )
		decision [ 'targets' ] . sort ( )
	if int ( decision [ 'card_id' ] ) >= 0 and decision [ 'card_ids' ] . is_empty ( ) :
		decision [ 'card_ids' ] . append ( int ( decision [ 'card_id' ] ) )
	return decision
func _apply_canonical_slash_target_order ( request : RefCounted , decision : Dictionary ) -> void :
	if request == null or request . kind != F2Enums . ChoiceKind . CHOOSE_ACTION :
		return
	var action_kind := str ( decision . get ( 'action_kind' , '' ) )
	if action_kind == '' and bool ( decision . get ( 'pass' , false ) ) :
		action_kind = 'pass'
	if action_kind != 'use_card' :
		return
	var targets : Array = decision . get ( 'targets' , [ ] )
	if targets . size ( ) < 2 :
		return
	var instance : RefCounted = store . card ( int ( decision . get ( 'card_id' , -1 ) ) )
	if instance == null :
		return
	if not action_validator ( ) . is_slash_definition ( instance . definition_id ) :
		return
	decision [ 'targets' ] = _order_targets_counter_clockwise ( int ( request . seat_id ) , targets )
func _order_targets_counter_clockwise ( from_seat_id : int , targets : Array ) -> Array :
	var ordered : Array = [ ]
	var ring_seats := { }
	for seat_id in alive_ring_counter_clockwise ( from_seat_id ) :
		var seat_value := int ( seat_id )
		ring_seats [ seat_value ] = true
		for value in targets :
			if int ( value ) == seat_value :
				ordered . append ( int ( value ) )
	for value in targets :
		if not ring_seats . has ( int ( value ) ) :
			ordered . append ( int ( value ) )
	return ordered
func _validate_decision ( request : RefCounted , decision : Dictionary ) -> String :
	var problem := ''
	var declared_kind := str ( decision . get ( 'kind' , '' ) )
	if declared_kind != '' and declared_kind != request . kind_token ( ) :
		return '答复种类与请求不符：请求 %s，收到 %s（B v1.2 第 5 章）' % [
			request . kind_token ( ) , declared_kind ,
		]
	match request . kind :
		F2Enums . ChoiceKind . CHOOSE_ACTION :
			problem = _validate_choose_action ( request , decision )
		F2Enums . ChoiceKind . CHOOSE_CARDS :
			problem = _validate_choose_cards ( request , decision )
		F2Enums . ChoiceKind . CHOOSE_TARGETS :
			problem = _validate_choose_targets ( request , decision )
		F2Enums . ChoiceKind . CHOOSE_OPTION :
			problem = _validate_choose_option ( request , decision )
		F2Enums . ChoiceKind . JUDGMENT_CHOICE :
			problem = _validate_judgment_choice ( request , decision )
		F2Enums . ChoiceKind . CONFIRM_SKILL :
			problem = _validate_confirm_skill ( request , decision )
		_ :
			problem = '未实现的请求种类：%s' % request . kind_token ( )
	return problem
func _validate_judgment_choice ( request : RefCounted , decision : Dictionary ) -> String :
	if str ( request . context . get ( 'reason' , '' ) ) != 'treasure_judgment_choice' :
		return '判定选择请求的上下文不是宝物判定：%s' % str ( request . context . get ( 'reason' , '' ) )
	var option := str ( decision [ 'option' ] )
	if option == '' :
		return '判定选择必须提交一种花色（A 3.6.6）'
	if not request . options . has ( option ) :
		return '花色不在合法候选内：%s' % option
	var need_rank : bool = bool ( request . context . get ( 'need_rank' , false ) )
	if need_rank :
		var rank := int ( decision . get ( 'rank' , CardEnums . RANK_NONE ) )
		var rank_min := int ( request . context . get ( 'rank_min' , CardEnums . RANK_MIN ) )
		var rank_max := int ( request . context . get ( 'rank_max' , CardEnums . RANK_MAX ) )
		if rank < rank_min or rank > rank_max :
			return '点数不在合法范围内：%d（允许 %d..%d）' % [ rank , rank_min , rank_max ]
	return ''
func _validate_confirm_skill ( request : RefCounted , decision : Dictionary ) -> String :
	var option := str ( decision [ 'option' ] )
	if option == '' and bool ( decision [ 'pass' ] ) :
		option = 'pass'
	if not request . options . has ( option ) :
		return '技能确认选项不在合法候选内：%s' % option
	if option == 'pass' and not request . can_pass :
		return '本次技能询问不允许放弃'
	decision [ 'option' ] = option
	return ''
func _validate_choose_action ( request : RefCounted , decision : Dictionary ) -> String :
	var names : Array = [ ]
	for action in request . actions :
		names . append ( str ( action . get ( 'name' , '' ) ) )
	var chosen := str ( decision [ 'action_kind' ] )
	if chosen == '' and bool ( decision [ 'pass' ] ) :
		chosen = 'pass'
	if not names . has ( chosen ) :
		return '动作不在合法候选内：%s' % chosen
	if chosen . begins_with ( 'xianling_' ) :
		return fairy . action_problem ( self , request . seat_id , decision )
	if chosen == 'longzu' : return longgong . action_problem ( self , request . seat_id , decision )
	if chosen == 'quanjian' : return qinbaisheng . action_problem ( self , request . seat_id , decision )
	if chosen in [ 'tiewan' , 'songyoufeng' , 'wuxianfeng' ] : return wuyong . action_problem ( self , request . seat_id , decision )
	if chosen == 'pass' and not request . can_pass :
		return '本次询问不允许放弃'
	if chosen == 'recast' :
		var recast_card_id := int ( decision [ 'card_id' ] )
		if not request . card_candidates . has ( recast_card_id ) :
			return '重铸的牌 %d 不在合法候选内' % recast_card_id
		return action_validator ( ) . validate_recast ( request . seat_id , recast_card_id )
	if chosen == 'use_vision_slash' :
		var vision_targets : Array = decision [ 'targets' ]
		if vision_targets . size ( ) != 1 :
			return '视为杀必须恰指定 1 个目标（A 3.5.1）：收到 %d 个' % vision_targets . size ( )
		if not request . target_candidates . has ( int ( vision_targets [ 0 ] ) ) :
			return '视为杀的目标 %d 不在合法候选内' % int ( vision_targets [ 0 ] )
		return action_validator ( ) . validate_vision_slash ( request . seat_id , vision_targets )
	if chosen != 'use_card' :
		return ''
	var card_id := int ( decision [ 'card_id' ] )
	if not request . card_candidates . has ( card_id ) :
		return '牌 %d 不在合法候选内' % card_id
	var targets : Array = decision [ 'targets' ]
	if targets . size ( ) < request . min_targets or targets . size ( ) > request . max_targets :
		return '目标数量不合法：%d（允许 %d..%d）' % [
			targets . size ( ) , request . min_targets , request . max_targets ,
		]
	for action in request . actions :
		if str ( action . get ( 'name' , '' ) ) != 'use_card' :
			continue
		if int ( action . get ( 'card_id' , -1 ) ) != card_id :
			continue
		return _targets_against_action ( action , targets , request , decision )
	return '目标 %s 不在合法候选内' % str ( targets )
func _targets_against_action (
	action : Dictionary , targets : Array , request : RefCounted , decision : Dictionary
) -> String :
	var seat_id := int ( request . seat_id )
	var card_id := int ( action . get ( 'card_id' , -1 ) )
	var definition : RefCounted = definition_of_card ( card_id )
	if definition == null :
		return '实体牌 %d 的定义不存在' % card_id
	if definition . effect_id == &'effect_jiedaosharen' :
		for candidate in request . actions :
			if str ( candidate . get ( 'name' , '' ) ) != 'use_card' :
				continue
			if int ( candidate . get ( 'card_id' , -1 ) ) != card_id :
				continue
			if str ( Array ( candidate . get ( 'targets' , [ ] ) ) ) != str ( targets ) :
				continue
			if decision . has ( 'forced_slash_target_seat_id' ) and int ( candidate . get ( 'forced_slash_target_seat_id' , -1 ) ) != int ( decision [ 'forced_slash_target_seat_id' ] ) :
				continue
			return _targets_against_action_core ( candidate , targets , seat_id , card_id , decision )
		return '借刀杀人的提交目标不在本次动作候选内（A 3.3 / B 14.5）'
	return _targets_against_action_core ( action , targets , seat_id , card_id , decision )
func _targets_against_action_core (
	action : Dictionary , targets : Array , seat_id : int , card_id : int , decision : Dictionary
) -> String :
	var definition : RefCounted = definition_of_card ( card_id )
	var evaluator : RefCounted = action_validator ( ) . target_rule_evaluator ( )
	var parsed : Dictionary = evaluator . parse ( definition . target_rule )
	if not evaluator . is_supported ( parsed ) :
		return '牌「%s」的目标规则未支持：%s' % [
			String ( instance_definition_id ( card_id ) ) , str ( parsed . get ( 'reason' , '' ) ) ,
		]
	var legal : Array = action_validator ( ) . legal_targets (
		seat_id , card_id , F2Enums . ActionKind . USE_CARD
	)
	var seen_targets := { }
	for value in targets :
		var seat_value := int ( value )
		if seen_targets . has ( seat_value ) :
			return '目标重复：席位 %d 在本次声明中出现多次（A 2.6 / B 15.2）' % seat_value
		seen_targets [ seat_value ] = true
	for value in targets :
		if not legal . has ( int ( value ) ) :
			return '目标 %d 不是该牌的合法目标（合法目标：%s；A 2.6 / 2.7）' % [
				int ( value ) , str ( legal ) ,
			]
	var count_max := int ( parsed . get ( 'count_max' , 0 ) )
	if count_max < 0 :
		count_max = action_validator ( ) . max_declarable_targets ( parsed )
	if count_max >= 0 and action_validator ( ) . fangtian_target_limit_applies ( seat_id , card_id ) :
		var widened : int = action_validator ( ) . fangtian_declarable_max ( parsed )
		if widened > count_max :
			count_max = widened
	if targets . size ( ) > count_max :
		return '目标数量超过该牌允许的最大值：%d > %d（A 2.6 / 3.3 / 3.5.1）' % [
			targets . size ( ) , count_max ,
		]
	if evaluator . is_effect_object ( parsed ) :
		if not targets . is_empty ( ) :
			return '无懈可击的角色目标列表必须为空（B 14.1）'
		var scope_value := int ( ( decision . get ( 'effect_scope_id' , -1 ) ) )
		if scope_value < 0 :
			return '无懈可击必须携带 effect_scope_id（B 14.1：作用域引用为 effect_scope_id）'
		return ''
	if StringName ( str ( parsed . get ( 'kind' , '' ) ) ) == &'self' :
		for value in targets :
			if int ( value ) != seat_id :
				return '该牌 target_rule.kind=self：只能指定使用者本人（A 3.1）：收到席位 %d' % int ( value )
	if String ( instance_definition_id ( card_id ) ) == 'jiedaosharen' :
		var forced := int ( action . get ( 'forced_slash_target_seat_id' , -1 ) )
		if forced < 0 :
			return '借刀杀人的动作缺少辅助杀目标参数（A 3.3 / B 14.5）'
		if targets . size ( ) != 1 :
			return '借刀杀人的角色目标必须恰为被借刀者一人（A 3.3 / B 14.5）'
		var forced_problem : String = action_validator ( ) . forced_slash_target_problem (
			int ( targets [ 0 ] ) , forced
		)
		if forced_problem != '' :
			return forced_problem
		return ''
	if int ( parsed . get ( 'count_min' , 0 ) ) == -1 and int ( parsed . get ( 'count_max' , 0 ) ) == -1 :
		var expected : Array = evaluator . resolve_targets ( parsed , seat_id , targets )
		expected . sort ( )
		var normalized : Array = [ ]
		for value in targets :
			normalized . append ( int ( value ) )
		normalized . sort ( )
		if str ( normalized ) != str ( expected ) :
			return '全体类目标集合与规则推得的集合不一致：提交 %s，规则推得 %s' % [
				str ( normalized ) , str ( expected ) ,
			]
		return ''
	if targets . size ( ) < int ( parsed . get ( 'count_min' , 0 ) ) :
		return '目标数量不足：%d < %d（A 2.6）' % [ targets . size ( ) , int ( parsed . get ( 'count_min' , 0 ) ) ]
	return ''
func instance_definition_id ( card_id : int ) -> StringName :
	var instance : RefCounted = store . card ( card_id )
	if instance == null :
		return &''
	return instance . definition_id
func _validate_choose_cards ( request : RefCounted , decision : Dictionary ) -> String :
	var cards : Array = decision [ 'card_ids' ]
	var declared_pass : bool = bool ( decision [ 'pass' ] )
	if declared_pass and request . can_pass :
		return ''
	if cards . size ( ) < request . min_count :
		return '选择的牌不足：%d（至少 %d）' % [ cards . size ( ) , request . min_count ]
	if request . max_count >= 0 and cards . size ( ) > request . max_count :
		return '选择的牌过多：%d（最多 %d）' % [ cards . size ( ) , request . max_count ]
	for card_id in cards :
		if not request . card_candidates . has ( int ( card_id ) ) :
			return '牌 %d 不在合法候选内' % int ( card_id )
	return ''
func _validate_choose_targets ( request : RefCounted , decision : Dictionary ) -> String :
	var targets : Array = decision [ 'targets' ]
	if targets . is_empty ( ) and request . can_pass : return ''
	var seen := { }
	for target in targets :
		if seen . has ( int ( target ) ) : return '不可重复选择同一角色'
		seen [ int ( target ) ] = true
	if targets . size ( ) < request . min_targets or targets . size ( ) > request . max_targets :
		return '目标数量不合法：%d（允许 %d..%d）' % [
			targets . size ( ) , request . min_targets , request . max_targets ,
		]
	for target in targets :
		if not request . target_candidates . has ( int ( target ) ) :
			return '目标 %d 不在合法候选内' % int ( target )
	return ''
func _validate_choose_option ( request : RefCounted , decision : Dictionary ) -> String :
	var option := str ( decision [ 'option' ] )
	if option == '' and bool ( decision [ 'pass' ] ) :
		option = 'pass'
	if not request . options . has ( option ) :
		return '选项不在合法候选内：%s' % option
	if option == 'pass' and not request . can_pass :
		return '本次询问不允许放弃'
	var requirement_problem := option_requirement_problem ( request . context , option )
	if requirement_problem != '' :
		return requirement_problem
	decision [ 'option' ] = option
	return ''
func option_requirement_problem ( p_context : Dictionary , option : String ) -> String :
	var requirements : Dictionary = p_context . get ( 'option_requirements' , { } )
	if not requirements . has ( option ) :
		return ''
	var rule : Dictionary = requirements [ option ]
	var seat_id := int ( rule . get ( 'seat_id' , -1 ) )
	var hand_min := int ( rule . get ( 'hand_min' , 0 ) )
	if hand_min > 0 and hand_count ( seat_id ) < hand_min :
		return '选项「%s」要求席位 %d 至少有 %d 张手牌，当前 %d 张' % [
			option , seat_id , hand_min , hand_count ( seat_id ) ,
		]
	return ''
func feasible_options ( p_context : Dictionary , options : Array ) -> Array :
	var result : Array = [ ]
	for value in options :
		var option := str ( value )
		if option_requirement_problem ( p_context , option ) == '' :
			result . append ( option )
	return result
func pending_request ( ) -> RefCounted :
	return state . pending_request
func make_use_card_action (
	card_id : int , targets : Array = [ ] , p_forced_slash_target_seat_id : int = -1
) -> Dictionary :
	var action := {
		'name' : 'use_card' ,
		'kind' : F2Enums . ActionKind . USE_CARD ,
		'card_id' : card_id ,
		'definition_id' : String ( _definition_of ( card_id ) ) ,
		'display_name' : _display_name_of ( card_id ) ,
		'targets' : Array ( targets ) ,
	}
	if p_forced_slash_target_seat_id >= 0 :
		action [ 'forced_slash_target_seat_id' ] = p_forced_slash_target_seat_id
	return action
func make_pass_action ( label : String = '结束出牌阶段' ) -> Dictionary :
	return { 'name' : 'pass' , 'kind' : F2Enums . ActionKind . PASS , 'label' : label }
func make_recast_action ( card_id : int ) -> Dictionary :
	return {
		'name' : 'recast' ,
		'kind' : F2Enums . ActionKind . RECAST ,
		'card_id' : card_id ,
		'definition_id' : String ( _definition_of ( card_id ) ) ,
		'display_name' : _display_name_of ( card_id ) ,
		'targets' : [ ] ,
		'label' : '重铸' ,
	}
func make_vision_slash_action ( target_seat_id : int ) -> Dictionary :
	return {
		'name' : 'use_vision_slash' ,
		'kind' : F2Enums . ActionKind . VISION_SLASH ,
		'card_id' : -1 ,
		'definition_id' : 'sha' ,
		'display_name' : '杀（丈八蛇矛·视为）' ,
		'targets' : [ target_seat_id ] ,
		'label' : '丈八蛇矛：两张手牌当杀' ,
	}
func _definition_of ( card_id : int ) -> StringName :
	var instance : RefCounted = store . card ( card_id )
	if instance == null :
		return &''
	return instance . definition_id
func _display_name_of ( card_id : int ) -> String :
	var definition_id := _definition_of ( card_id )
	if definition_id == &'' :
		return ''
	return catalog . display_name ( definition_id )
func start_damage (
	source_seat_id : int ,
	target_seat_id : int ,
	amount : int ,
	attribute : int ,
	cause : StringName ,
	card_id : int = -1
) -> RefCounted :
	consume_pending_request ( )
	var frame : RefCounted = DamageFrameScript . new ( )
	frame . source_seat_id = source_seat_id
	frame . target_seat_ids = [ target_seat_id ]
	frame . local [ 'amount' ] = amount
	frame . local [ 'attribute' ] = attribute
	frame . local [ 'cause' ] = String ( cause )
	frame . local [ 'card_id' ] = card_id
	frame . local [ 'prevented' ] = false
	return push_frame ( frame )
func consume_pending_request ( ) -> void :
	if state . pending_request == null :
		return
	var request : RefCounted = state . pending_request
	var owner_frame_id : int = int ( request . owner_frame_id ) if int ( request . owner_frame_id ) >= 0 else int ( request . frame_id )
	var frame : RefCounted = stack . find ( owner_frame_id )
	if frame != null :
		frame . on_request_overtaken ( )
	else :
		log_event ( EventJournalScript . EVENT_REQUEST_OVERTAKEN , {
			'request_id' : String ( request . request_id ) ,
			'request_seq' : int ( request . seq ) ,
			'seat_id' : int ( request . seat_id ) ,
			'owner_frame_id' : owner_frame_id ,
			'reason' : 'resolution_continued_without_answer' ,
			'note' : '发布请求的帧已不在栈内，只清空请求' ,
		} )
		state . pending_request = null
		return
	log_event ( EventJournalScript . EVENT_REQUEST_OVERTAKEN , {
		'request_id' : String ( request . request_id ) ,
		'request_seq' : int ( request . seq ) ,
		'seat_id' : int ( request . seat_id ) ,
		'owner_frame_id' : owner_frame_id ,
		'reason' : 'resolution_continued_without_answer' ,
	} )
	state . pending_request = null
func reduce_max_health ( seat_id : int , amount : int , reason : StringName ) -> void :
	var player : RefCounted = store . player ( seat_id )
	if player == null or not player . alive or amount <= 0 : return
	var before : int = player . max_health
	player . max_health = maxi ( 0 , player . max_health - amount )
	player . health = mini ( player . health , player . max_health )
	state . revision += 1
	log_event ( &'PHASE_ACTION' , { 'seat_id' : seat_id , 'action' : 'max_health_reduced' , 'max_health_before' : before , 'max_health' : player . max_health , 'reason' : String ( reason ) } )
	if player . max_health == 0 : start_death ( seat_id , -1 , reason )
	else : start_dying_if_needed ( seat_id , -1 )
func apply_health_loss ( seat_id : int , amount : int ) -> bool :
	var player : RefCounted = store . player ( seat_id )
	if player == null or not player . alive :
		return false
	player . health -= amount
	return true
func heal ( seat_id : int , amount : int ) -> int :
	var player : RefCounted = store . player ( seat_id )
	if player == null or not player . alive :
		return 0
	if amount <= 0 :
		return 0
	var before : int = player . health
	player . health = mini ( player . max_health , player . health + amount )
	return player . health - before
func start_dying_if_needed ( target_seat_id : int , source_seat_id : int ) -> bool :
	var player : RefCounted = store . player ( target_seat_id )
	if player == null or not player . alive :
		return false
	if player . health > 0 :
		return false
	if player . dying :
		return false
	player . dying = true
	player . set_flag ( F2Enums . StateFlag . DYING , true )
	var frame : RefCounted = DyingFrameScript . new ( )
	frame . target_seat_ids = [ target_seat_id ]
	frame . source_seat_id = source_seat_id
	push_frame ( frame )
	return true
func start_death ( seat_id : int , killer_seat_id : int , cause : StringName ) -> RefCounted :
	var frame : RefCounted = DeathFrameScript . new ( )
	frame . target_seat_ids = [ seat_id ]
	frame . source_seat_id = killer_seat_id
	frame . local [ 'killer_seat_id' ] = killer_seat_id
	frame . local [ 'cause' ] = String ( cause )
	return push_frame ( frame )
func apply_death_rewards ( victim_seat_id : int , killer_seat_id : int ) -> Array :
	var deeds : Array = [ ]
	var victim : RefCounted = store . player ( victim_seat_id )
	if victim == null :
		return deeds
	var killer : RefCounted = store . player ( killer_seat_id )
	if killer == null or not killer . alive :
		return deeds
	if killer_seat_id == victim_seat_id :
		return deeds
	var victim_camp : StringName = victim . camp_id
	if victim_camp == &'camp_rebel' :
		var draw : RefCounted = zones . draw_cards ( killer_seat_id , 3 , &'rebel_reward' )
		deeds . append ( {
			'kind' : 'rebel_reward' ,
			'killer_seat_id' : killer_seat_id ,
			'drawn_card_ids' : Array ( draw . drawn_card_ids ) ,
			'requested' : 3 ,
		} )
		log_event ( EventJournalScript . EVENT_DEATH_REWARD , {
			'victim_seat_id' : victim_seat_id ,
			'killer_seat_id' : killer_seat_id ,
			'rule' : 'kill_rebel_draw_3' ,
			'requested' : 3 ,
			'drawn' : draw . drawn_card_ids . size ( ) ,
			'drawn_card_ids' : Array ( draw . drawn_card_ids ) ,
			'empty_draw_count' : draw . empty_draw_count ,
		} )
	elif victim_camp == &'camp_lord' and killer . is_lord :
		var moved : Array = [ ]
		var failed := false
		for zone_id in [ killer . hand_zone_id , killer . equipment_zone_id , killer . treasure_zone_id ] :
			var batch : Array = [ ]
			for card_id in zones . cards_in ( zone_id ) :
				batch . append ( card_id )
			if batch . is_empty ( ) :
				continue
			var move : RefCounted = zones . move_cards (
				make_move_request ( zone_id , ZoneIds . DISCARD_PILE , batch , &'lord_punish' , {
					'death_frame_id' : -1 ,
					'lord_seat_id' : killer_seat_id ,
					'victim_seat_id' : victim_seat_id ,
					'rule' : 'lord_kill_loyalist_discard_all' ,
				} )
			)
			if not move . ok :
				failed = true
				break
			for card_id in move . moved_card_ids :
				moved . append ( card_id )
		if failed :
			log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
				'seat_id' : killer_seat_id ,
				'victim_seat_id' : victim_seat_id ,
				'reason' : '主公惩罚弃牌的区域移动失败，未记录全部弃置成功的摘要' ,
				'error_code' : 'LORD_PUNISH_MOVE_FAILED' ,
			} )
			return deeds
		moved . sort ( )
		deeds . append ( {
			'kind' : 'lord_kill_loyalist' ,
			'killer_seat_id' : killer_seat_id ,
			'discarded_card_ids' : moved ,
		} )
		log_event ( EventJournalScript . EVENT_DEATH_REWARD , {
			'victim_seat_id' : victim_seat_id ,
			'killer_seat_id' : killer_seat_id ,
			'rule' : 'lord_kill_loyalist_discard_all' ,
			'discarded' : moved . size ( ) ,
			'discarded_card_ids' : moved ,
			'empty' : moved . is_empty ( ) ,
			'note' : '三区域全空时也记录总数 0 的摘要，不生成空移动（B v1.2 14.3）' ,
		} )
	return deeds
func discard_all_cards_of ( seat_id : int , reason : StringName ) -> Array :
	var player : RefCounted = store . player ( seat_id )
	var moved : Array = [ ]
	if player == null :
		return moved
	var owned_zones : Array = player . character_zone_ids ( )
	if reason == &'death' : owned_zones . append_array ( [ wuyong . ren_zone ( seat_id ) , wuyong . wind_zone ( seat_id ) ] )
	for zone_id in owned_zones :
		var batch : Array = [ ]
		for card_id in zones . cards_in ( zone_id ) :
			batch . append ( card_id )
		if batch . is_empty ( ) :
			continue
		var move : RefCounted = zones . move_cards (
			make_move_request ( zone_id , ZoneIds . DISCARD_PILE , batch , reason , { 'seat_id' : seat_id } )
		)
		if move . ok :
			for card_id in move . moved_card_ids :
				moved . append ( card_id )
	moved . sort ( )
	if not moved . is_empty ( ) :
		log_event ( EventJournalScript . EVENT_DEATH_DISCARD , {
			'seat_id' : seat_id ,
			'count' : moved . size ( ) ,
			'card_ids' : moved ,
			'reason' : String ( reason ) ,
		} )
	return moved
func evaluate_victory ( trigger_seat_id : int ) -> RefCounted :
	if state . victory != null :
		return state . victory
	if victory_strategy == null :
		return null
	var identity_of_seat := { }
	for seat_id in state . seat_id_list ( ) :
		var player : RefCounted = store . player ( int ( seat_id ) )
		identity_of_seat [ int ( seat_id ) ] = player . identity_id if player != null else &''
	var raw : Dictionary = victory_strategy . evaluate ( state . alive_seat_id_list ( ) , identity_of_seat )
	if not bool ( raw . get ( 'finished' , false ) ) :
		return null
	var result : RefCounted = VictoryResultScript . new ( )
	result . finished = true
	result . winning_camp = StringName ( str ( raw . get ( 'winning_camp' , '' ) ) )
	var members : Variant = raw . get ( 'surviving_members' , [ ] )
	if members is Array :
		result . surviving_members . assign ( members )
	var revealed : Variant = raw . get ( 'revealed_identities' , [ ] )
	if revealed is Array :
		result . revealed_identities = ( revealed as Array ) . duplicate ( true )
	result . reason_code = int ( raw . get ( 'reason_code' , 0 ) )
	result . reason_text = str ( raw . get ( 'reason_text' , '' ) )
	result . strategy_id = StringName ( str ( raw . get ( 'strategy_id' , '' ) ) ) if raw . has ( 'strategy_id' ) else victory_strategy . strategy_id
	result . trigger_seat_id = trigger_seat_id
	state . victory = result
	state . termination_state = TERMINATION_CLEANUP
	finished = true
	log_event ( EventJournalScript . EVENT_VICTORY_CHECK , {
		'trigger_seat_id' : trigger_seat_id ,
		'finished' : true ,
		'winning_camp' : String ( result . winning_camp ) ,
		'reason_code' : result . reason_code ,
		'reason_text' : result . reason_text ,
		'termination_state' : 'CLEANUP' ,
		'note' : '终局后停止后续牌效，仅作技术收尾（A v1.8 2.3 / B v1.2 14.4）' ,
	} )
	return result
func begin_first_turn ( ) -> bool :
	if _closed :
		return false
	if stack . top ( ) != null :
		return false
	var order := numbered_seat_ids ( )
	if order . is_empty ( ) :
		return false
	start_turn ( int ( order [ 0 ] ) )
	return true
func start_turn ( seat_id : int ) -> RefCounted :
	if _closed :
		return null
	var frame : RefCounted = TurnFrameScript . new ( )
	frame . source_seat_id = seat_id
	frame . local [ 'seat_id' ] = seat_id
	state . ensure_turn_state ( )
	return push_frame ( frame )
func schedule_next_turn ( from_seat_id : int ) -> int :
	if finished :
		return -1
	var next_seat_id := next_alive_seat ( from_seat_id )
	if next_seat_id < 0 :
		return -1
	start_turn ( next_seat_id )
	return next_seat_id
func begin_next_turn ( from_seat_id : int ) -> int :
	return schedule_next_turn ( from_seat_id )
func _first_alive_seat ( ) -> int :
	var seats : Array = state . alive_seat_id_list ( )
	if seats . is_empty ( ) :
		return -1
	return int ( seats [ 0 ] )
func get_observation ( observer_seat_id : int ) -> Dictionary :
	return load ( 'res://src/rules/observation/observation_builder.gd' ) . build ( self , observer_seat_id )
