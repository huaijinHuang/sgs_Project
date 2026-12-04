extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const TrickFrameScript = preload ( 'res://src/rules/settlement/trick_frame.gd' )
const EffectFrameScript = preload ( 'res://src/rules/settlement/effect_frame.gd' )
const MultiEffectFrameScript = preload ( 'res://src/rules/settlement/multi_effect_frame.gd' )
const STEP_DECLARE := 0
const STEP_CONVERT := 1
const STEP_TO_PROCESSING := 2
const STEP_PAY_COST := 3
const STEP_EFFECT := 4
const STEP_FINISH := 5
const STEP_DONE := 6
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . CARD_USE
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
var _host_ref : WeakRef = null
var host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
func initialize ( p_host : RefCounted ) -> void :
	host = p_host
	if target_seat_ids . is_empty ( ) :
		target_seat_ids . assign ( local . get ( 'targets' , [ ] ) )
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func step_name ( ) -> String :
	match step_cursor :
		STEP_DECLARE :
			return 'USE_DECLARE'
		STEP_TO_PROCESSING :
			return 'USE_TO_PROCESSING'
		STEP_PAY_COST :
			return 'USE_PAY_COST'
		STEP_EFFECT :
			return 'USE_EFFECT'
		STEP_FINISH :
			return 'USE_FINISH'
		_ :
			return 'USE_DONE'
func used_card_id ( ) -> int :
	return int ( local . get ( 'card_id' , -1 ) )
func used_definition_id ( ) -> StringName :
	var instance : RefCounted = host . store . card ( used_card_id ( ) )
	if instance == null :
		return &''
	return instance . definition_id
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_DECLARE :
			return _step_declare ( )
		STEP_CONVERT :
			return _step_convert ( )
		STEP_TO_PROCESSING :
			return _step_to_processing ( )
		STEP_PAY_COST :
			return _step_pay_cost ( )
		STEP_EFFECT :
			return _step_effect ( )
		STEP_FINISH :
			return _step_finish ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_declare ( ) -> RefCounted :
	var card_id := used_card_id ( )
	if card_id < 0 :
		return StepResultScript . make_error ( &'CARD_NOT_FOUND' , '使用牌帧缺少实体牌 ID' )
	var problem : String = host . action_validator ( ) . validate_use (
		source_seat_id , card_id , target_seat_ids
	)
	if problem != '' :
		return StepResultScript . make_error ( &'ILLEGAL_USE' , problem )
	var instance : RefCounted = host . store . card ( card_id )
	if _fangtian_condition_applies ( instance ) :
		local [ 'fangtian_last_hand_card' ] = true
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : source_seat_id ,
			'action' : 'fangtianhuaji_last_hand_card_declared' ,
			'card_id' : card_id ,
			'targets' : Array ( target_seat_ids ) ,
			'target_count' : target_seat_ids . size ( ) ,
			'captured_before_move' : true ,
			'note' : '最后手牌条件在移牌前捕获；目标集合由使用者显式声明，内核不补齐（B 15.2）' ,
		} )
	host . log_event ( EventJournalScript . EVENT_CARD_USED , {
		'seat_id' : source_seat_id ,
		'card_id' : card_id ,
		'definition_id' : String ( instance . definition_id ) ,
		'card_class' : CardEnums . card_class_label ( host . catalog . card_class_of ( instance . definition_id ) ) ,
		'targets' : Array ( target_seat_ids ) ,
		'frame_step' : 'declared' ,
		'forced_slash_target_seat_id' : int ( local . get ( 'forced_slash_target_seat_id' , -1 ) ) ,
	} )
	if _zhuque_conversion_available ( instance ) :
		local [ 'convert_asked' ] = true
		var choice_frame : RefCounted = host . kernel_new_choice_frame (
			source_seat_id , F2Enums . ChoiceKind . CHOOSE_OPTION ,
			[ 'convert_to_fire' , 'keep_normal' ] , true ,
			{
				'reason' : 'zhuqueyushan_convert' ,
				'source_seat_id' : source_seat_id ,
				'card_id' : card_id ,
				'targets' : Array ( target_seat_ids ) ,
			}
		)
		local [ 'convert_frame_id' ] = int ( choice_frame . frame_id )
		local [ 'convert_frame' ] = choice_frame
		step_cursor = STEP_CONVERT
		return StepResultScript . make_ok ( )
	step_cursor = STEP_TO_PROCESSING
	return StepResultScript . make_ok ( )
func _zhuque_conversion_available ( instance : RefCounted ) -> bool :
	if instance == null or not host . action_validator ( ) . is_slash_definition ( instance . definition_id ) :
		return false
	if instance . definition_id != &'sha' :
		return false
	return host . rules_query ( ) . weapon_definition_id ( source_seat_id ) == &'zhuqueyushan'
func _fangtian_condition_applies ( instance : RefCounted ) -> bool :
	if instance == null or not host . action_validator ( ) . is_slash_definition ( instance . definition_id ) :
		return false
	if host . rules_query ( ) . weapon_definition_id ( source_seat_id ) != &'fangtianhuaji' :
		return false
	return _used_card_is_last_hand_card ( )
func _used_card_is_last_hand_card ( ) -> bool :
	var player : RefCounted = host . store . player ( source_seat_id )
	if player == null :
		return false
	var hand : Array = host . zones . cards_in ( player . hand_zone_id )
	return hand . size ( ) == 1 and int ( hand [ 0 ] ) == used_card_id ( )
func _step_convert ( ) -> RefCounted :
	var choice_frame : RefCounted = local . get ( 'convert_frame' , null )
	if choice_frame == null :
		choice_frame = host . stack . find ( int ( local . get ( 'convert_frame_id' , -1 ) ) )
	if choice_frame != null and not choice_frame . done :
		return StepResultScript . make_ok ( )
	var decision : Dictionary = { }
	if choice_frame != null :
		decision = choice_frame . decision ( )
	local . erase ( 'convert_frame' )
	if str ( decision . get ( 'option' , '' ) ) == 'convert_to_fire' :
		local [ 'damage_attribute_override' ] = CardEnums . DamageAttribute . FIRE
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : source_seat_id ,
			'action' : 'zhuqueyushan_convert_to_fire' ,
			'card_id' : used_card_id ( ) ,
		} )
	step_cursor = STEP_TO_PROCESSING
	return StepResultScript . make_ok ( )
func _step_to_processing ( ) -> RefCounted :
	var card_id := used_card_id ( )
	var player : RefCounted = host . store . player ( source_seat_id )
	var move : RefCounted = host . zones . move_cards ( host . make_move_request (
		player . hand_zone_id , host . zone_processing ( ) , [ card_id ] , &'card_use' ,
		{ 'seat_id' : source_seat_id , 'frame_id' : frame_id }
	) )
	if not move . ok :
		return StepResultScript . make_error ( move . error_code , move . message )
	processing_card_ids = [ card_id ]
	step_cursor = STEP_PAY_COST
	return StepResultScript . make_ok ( )
func _step_pay_cost ( ) -> RefCounted :
	var definition : RefCounted = host . catalog . definition ( used_definition_id ( ) )
	if definition == null :
		return StepResultScript . make_error ( &'NO_DEFINITION' , '牌定义不存在' )
	if host . action_validator ( ) . is_slash_definition ( definition . definition_id ) :
		host . note_slash_used ( )
		host . wuyong . used_slash ( host , source_seat_id , definition . definition_id )
		if host . consume_jiu_boost ( source_seat_id ) :
			local [ 'wine_boost_consumed' ] = true
			host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
				'seat_id' : source_seat_id ,
				'action' : 'wine_boost_consumed' ,
				'card_id' : used_card_id ( ) ,
			} )
	var hunya_applies : bool = host . qinbaisheng . consume_use ( host , source_seat_id )
	local [ 'unrespondable' ] = hunya_applies and not definition . is_delayed_trick ( )
	step_cursor = STEP_EFFECT
	host . jiantian . offer_mingbai ( host , self )
	if host . action_validator ( ) . is_slash_definition ( definition . definition_id ) : host . boqing . used_slash ( host , source_seat_id )
	return StepResultScript . make_ok ( )
func _step_effect ( ) -> RefCounted :
	var definition : RefCounted = host . catalog . definition ( used_definition_id ( ) )
	if definition == null :
		return StepResultScript . make_error ( &'NO_DEFINITION' , '牌定义不存在：%s' % String ( used_definition_id ( ) ) )
	var card_class : int = definition . card_class
	if card_class == CardEnums . CardClass . EQUIPMENT or card_class == CardEnums . CardClass . TREASURE :
		return _place_to_destination ( definition )
	if definition . is_delayed_trick ( ) :
		if not target_seat_ids . is_empty ( ) and host . boqing . immune_indulgence ( host , int ( target_seat_ids [ 0 ] ) , definition . definition_id ) :
			step_cursor = STEP_FINISH
			return StepResultScript . make_ok ( )
		if not target_seat_ids . is_empty ( ) and host . fairy . prevent ( host , int ( target_seat_ids [ 0 ] ) , source_seat_id , 'card' , 'delayed_trick_place' ) :
			step_cursor = STEP_FINISH
			return StepResultScript . make_ok ( )
		return _place_delayed_trick ( definition )
	if host . action_validator ( ) . is_slash_definition ( definition . definition_id ) :
		var slash_extra := {
			'definition_id' : String ( definition . definition_id ) ,
			'mingbai' : bool ( local . get ( 'mingbai' , false ) ) ,
			'unrespondable' : bool ( local . get ( 'unrespondable' , false ) ) ,
		}
		if local . has ( 'damage_attribute_override' ) :
			slash_extra [ 'damage_attribute_override' ] = int ( local [ 'damage_attribute_override' ] )
		if bool ( local . get ( 'wine_boost_consumed' , false ) ) :
			slash_extra [ 'wine_boost' ] = 1
		var slash_frame : RefCounted = host . new_slash_frame (
			source_seat_id , Array ( target_seat_ids ) , used_card_id ( ) , slash_extra
		)
		host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
			'frame_id' : slash_frame . frame_id ,
			'frame_kind' : slash_frame . kind_token ( ) ,
			'card_id' : used_card_id ( ) ,
			'targets' : Array ( target_seat_ids ) ,
			'depth_after' : host . stack . resolution_depth ( ) ,
		} )
		step_cursor = STEP_FINISH
		return StepResultScript . make_ok ( )
	var parsed : Dictionary = host . action_validator ( ) . target_rule_evaluator ( ) . parse ( definition . target_rule )
	var effect_targets : Array = host . action_validator ( ) . target_rule_evaluator ( ) . resolve_targets (
		parsed , source_seat_id , target_seat_ids
	)
	if definition . effect_id != &'' :
		var prepared : Dictionary = _prepare_global_effect ( definition )
		if not bool ( prepared . get ( 'ok' , true ) ) :
			return StepResultScript . make_error (
				&'EFFECT_PREPARE_FAILED' , str ( prepared . get ( 'error' , '牌效全局准备失败' ) )
			)
		local [ 'global_pool_id' ] = int ( prepared . get ( 'pool_id' , 0 ) )
		effect_targets = Array ( prepared . get ( 'target_seat_ids' , effect_targets ) )
	var forced_target := int ( local . get ( 'forced_slash_target_seat_id' , -1 ) )
	if card_class == CardEnums . CardClass . BASIC :
		var effect_frame : RefCounted = MultiEffectFrameScript . new ( )
		effect_frame . source_seat_id = source_seat_id
		effect_frame . target_seat_ids = effect_targets
		effect_frame . processing_card_ids = [ used_card_id ( ) ]
		effect_frame . local [ 'card_id' ] = used_card_id ( )
		effect_frame . local [ 'targets' ] = effect_targets
		if forced_target >= 0 :
			effect_frame . local [ 'forced_slash_target_seat_id' ] = forced_target
		host . push_frame ( effect_frame )
		host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
			'frame_id' : effect_frame . frame_id ,
			'frame_kind' : effect_frame . kind_token ( ) ,
			'card_id' : used_card_id ( ) ,
			'targets' : effect_targets ,
			'nullify_window' : false ,
			'depth_after' : host . stack . resolution_depth ( ) ,
		} )
		step_cursor = STEP_FINISH
		return StepResultScript . make_ok ( )
	var trick_frame : RefCounted = TrickFrameScript . new ( )
	trick_frame . source_seat_id = source_seat_id
	trick_frame . target_seat_ids = effect_targets
	trick_frame . processing_card_ids = [ used_card_id ( ) ]
	trick_frame . local [ 'card_id' ] = used_card_id ( )
	trick_frame . local [ 'targets' ] = effect_targets
	trick_frame . local [ 'mingbai' ] = bool ( local . get ( 'mingbai' , false ) )
	trick_frame . local [ 'unrespondable' ] = bool ( local . get ( 'unrespondable' , false ) )
	var global_pool_id : int = int ( local . get ( 'global_pool_id' , 0 ) )
	if global_pool_id > 0 :
		trick_frame . local [ 'harvest_pool_id' ] = global_pool_id
		trick_frame . local [ 'harvest_source_seat_id' ] = source_seat_id
	if forced_target >= 0 :
		trick_frame . local [ 'forced_slash_target_seat_id' ] = forced_target
	host . push_frame ( trick_frame )
	host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
		'frame_id' : trick_frame . frame_id ,
		'frame_kind' : trick_frame . kind_token ( ) ,
		'card_id' : used_card_id ( ) ,
		'targets' : effect_targets ,
		'nullify_window' : true ,
		'depth_after' : host . stack . resolution_depth ( ) ,
	} )
	step_cursor = STEP_FINISH
	return StepResultScript . make_ok ( )
func _prepare_global_effect ( definition : RefCounted ) -> Dictionary :
	var handler : RefCounted = host . effect_registry ( ) . create_handler (
		definition . effect_id , host , {
			'source_seat_id' : source_seat_id ,
			'target_seat_id' : source_seat_id ,
			'card_id' : used_card_id ( ) ,
			'frame_id' : frame_id ,
			'scope_id' : -1 ,
			'definition_id' : String ( definition . definition_id ) ,
		}
	)
	if handler == null :
		return { 'ok' : true , 'note' : '无全局准备' }
	return handler . prepare_global ( {
		'source_seat_id' : source_seat_id ,
		'card_id' : used_card_id ( ) ,
		'definition_id' : String ( definition . definition_id ) ,
		'frame_id' : frame_id ,
		'scope_id' : -1 ,
	} )
func _place_to_destination ( definition : RefCounted ) -> RefCounted :
	var card_id := used_card_id ( )
	var destination : StringName = host . card_destination_zone ( definition . definition_id , source_seat_id )
	var allow_replacement : bool = definition . card_class == CardEnums . CardClass . EQUIPMENT
	var move : RefCounted = host . zones . move_cards ( host . make_move_request (
		host . zone_processing ( ) , destination , [ card_id ] , &'card_equip' ,
		{ 'seat_id' : source_seat_id , 'frame_id' : frame_id } , allow_replacement
	) )
	if not move . ok :
		return StepResultScript . make_error ( move . error_code , move . message )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : source_seat_id ,
		'action' : 'card_placed' ,
		'card_id' : card_id ,
		'definition_id' : String ( definition . definition_id ) ,
		'destination_zone_id' : String ( destination ) ,
		'displaced_card_ids' : Array ( move . displaced_card_ids ) ,
		'card_class' : CardEnums . card_class_label ( definition . card_class ) ,
	} )
	step_cursor = STEP_FINISH
	return StepResultScript . make_ok ( )
func _place_delayed_trick ( definition : RefCounted ) -> RefCounted :
	var card_id := used_card_id ( )
	host . note_effect_origin ( card_id , source_seat_id )
	var moved : Array = [ ]
	for value in target_seat_ids :
		var target_seat_id := int ( value )
		var target : RefCounted = host . store . player ( target_seat_id )
		if target == null or not target . alive :
			continue
		var move : RefCounted = host . zones . move_cards ( host . make_move_request (
			host . zone_processing ( ) , target . judgment_zone_id , [ card_id ] , &'delayed_trick_placed' ,
			{
				'seat_id' : source_seat_id ,
				'target_seat_id' : target_seat_id ,
				'frame_id' : frame_id ,
				'effect_origin_seat_id' : source_seat_id ,
			}
		) )
		if not move . ok :
			return StepResultScript . make_error ( move . error_code , move . message )
		moved . append ( target_seat_id )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : source_seat_id ,
		'action' : 'delayed_trick_placed' ,
		'card_id' : card_id ,
		'definition_id' : String ( definition . definition_id ) ,
		'target_seats' : moved ,
		'effect_origin_seat_id' : source_seat_id ,
		'nullify_window' : 'judgment_phase_T4' ,
	} )
	step_cursor = STEP_FINISH
	return StepResultScript . make_ok ( )
func _step_finish ( ) -> RefCounted :
	if not host . top_frame_is ( self ) :
		return StepResultScript . make_ok ( )
	host . finalize_pools_of_frame ( frame_id , &'card_use_finished' )
	var card_id := used_card_id ( )
	var instance : RefCounted = host . store . card ( card_id )
	if instance != null and instance . current_zone_id == host . zone_processing ( ) :
		var move : RefCounted = host . zones . move_cards ( host . make_move_request (
			host . zone_processing ( ) , host . zone_discard_pile ( ) , [ card_id ] , &'card_use_finished' ,
			{ 'seat_id' : source_seat_id , 'frame_id' : frame_id }
		) )
		if not move . ok :
			return StepResultScript . make_error ( move . error_code , move . message )
	if instance != null and instance . current_zone_id == host . zone_processing ( ) and not host . jiantian . discardable ( host , card_id ) :
		var returned : RefCounted = host . zones . move_cards ( host . make_move_request ( host . zone_processing ( ) , host . store . player ( source_seat_id ) . hand_zone_id , [ card_id ] , &'indestructible_use_return' , { 'seat_id' : source_seat_id } ) )
		if not returned . ok : return StepResultScript . make_error ( returned . error_code , returned . message )
	if instance != null and not host . is_finished_session ( ) :
		host . log_event ( EventJournalScript . EVENT_CARD_USE_FINISHED , {
			'seat_id' : source_seat_id ,
			'card_id' : card_id ,
			'definition_id' : String ( instance . definition_id ) ,
			'targets' : Array ( target_seat_ids ) ,
		} )
	step_cursor = STEP_DONE
	done = true
	result_code = &'card_use_finished'
	return StepResultScript . make_ok ( )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	return StepResultScript . make_error ( &'FRAME_REJECTS_DECISION' , '牌使用帧不接受答复' )
func on_request_overtaken ( ) -> void :
	pass
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'card_id' : used_card_id ( ) ,
		'definition_id' : String ( used_definition_id ( ) ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
