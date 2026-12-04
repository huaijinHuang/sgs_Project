extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_BEFORE_CAUSE := 0
const STEP_AFTER_CAUSE := 1
const STEP_BEFORE_RECEIVE := 2
const STEP_WEAPON_CHOICE := 3
const STEP_APPLY := 4
const STEP_AFTER_RECEIVE := 5
const STEP_DYING := 6
const STEP_CHAIN := 7
const STEP_DONE := 8
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . DAMAGE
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
var _weapon_choice_frame : RefCounted = null
func initialize ( p_host : RefCounted ) -> void :
	host = p_host
	if target_seat_ids . is_empty ( ) :
		target_seat_ids . assign ( local . get ( 'targets' , [ ] ) )
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func step_name ( ) -> String :
	match step_cursor :
		STEP_BEFORE_CAUSE :
			return 'DAMAGE_BEFORE_CAUSE'
		STEP_AFTER_CAUSE :
			return 'DAMAGE_AFTER_CAUSE'
		STEP_BEFORE_RECEIVE :
			return 'DAMAGE_BEFORE_RECEIVE'
		STEP_WEAPON_CHOICE :
			return 'DAMAGE_WEAPON_ALTERNATIVE'
		STEP_APPLY :
			return 'DAMAGE_APPLY'
		STEP_AFTER_RECEIVE :
			return 'DAMAGE_AFTER_RECEIVE'
		STEP_DYING :
			return 'DAMAGE_CHECK_DYING'
		STEP_CHAIN :
			return 'DAMAGE_CHAIN_CONDUCTION'
		_ :
			return 'DAMAGE_DONE'
func target_seat_id ( ) -> int :
	if target_seat_ids . is_empty ( ) :
		return -1
	return int ( target_seat_ids [ 0 ] )
func amount ( ) -> int :
	return int ( local . get ( 'amount' , 0 ) )
func final_amount ( ) -> int :
	return int ( local . get ( 'final_amount' , amount ( ) ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_BEFORE_CAUSE :
			return _step_before_cause ( )
		STEP_AFTER_CAUSE :
			step_cursor = STEP_BEFORE_RECEIVE
			return StepResultScript . make_ok ( )
		STEP_BEFORE_RECEIVE :
			return _step_before_receive ( )
		STEP_WEAPON_CHOICE :
			return _step_weapon_choice ( )
		STEP_APPLY :
			return _step_apply ( )
		STEP_AFTER_RECEIVE :
			return _step_after_receive ( )
		STEP_DYING :
			return _step_dying ( )
		STEP_CHAIN :
			return _step_chain ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _note_child_result_if_chain_child ( ) -> void :
	if not local . has ( 'chain_origin_frame_id' ) :
		return
	if bool ( local . get ( 'chain_child_result_noted' , false ) ) :
		return
	local [ 'chain_child_result_noted' ] = true
	host . note_chain_child_result (
		int ( local . get ( 'chain_origin_frame_id' , -1 ) ) ,
		target_seat_id ( ) ,
		int ( local . get ( 'applied_amount' , -1 ) ) ,
		bool ( local . get ( 'prevented' , false ) ) ,
		frame_id
	)
func _step_before_cause ( ) -> RefCounted :
	var target : RefCounted = host . store . player ( target_seat_id ( ) )
	local [ 'prevented' ] = false
	local [ 'final_amount' ] = amount ( )
	if target == null :
		return StepResultScript . make_error ( &'NO_TARGET' , '伤害目标席位不存在' )
	if not target . alive :
		local [ 'prevented' ] = true
		local [ 'prevent_reason' ] = 'target_dead'
		local [ 'applied_amount' ] = 0
		if local . has ( 'chain_origin_frame_id' ) :
			host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
				'source_seat_id' : source_seat_id ,
				'target_seat_id' : target_seat_id ( ) ,
				'prevented' : true ,
				'prevent_reason' : 'target_dead' ,
				'applied_amount' : 0 ,
				'chain_origin_frame_id' : int ( local . get ( 'chain_origin_frame_id' , -1 ) ) ,
				'timing' : 'DAMAGE_PREVENTED' ,
			} )
		_note_child_result_if_chain_child ( )
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	if local . has ( 'chain_origin_frame_id' ) and not target . has_flag ( F2Enums . StateFlag . CHAINED ) :
		local [ 'prevented' ] = true
		local [ 'prevent_reason' ] = 'chain_target_no_longer_chained'
		local [ 'applied_amount' ] = 0
		step_cursor = STEP_DONE
		host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
			'source_seat_id' : source_seat_id ,
			'target_seat_id' : target_seat_id ( ) ,
			'prevented' : true ,
			'prevent_reason' : 'chain_target_no_longer_chained' ,
			'applied_amount' : 0 ,
			'chain_origin_frame_id' : int ( local . get ( 'chain_origin_frame_id' , -1 ) ) ,
			'timing' : 'DAMAGE_PREVENTED' ,
		} )
		_note_child_result_if_chain_child ( )
		return StepResultScript . make_ok ( )
	local [ 'health_before' ] = target . health
	host . log_event ( EventJournalScript . EVENT_DAMAGE_STARTED , {
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : target_seat_id ( ) ,
		'amount' : amount ( ) ,
		'attribute' : int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NONE ) ) ,
		'cause' : str ( local . get ( 'cause' , '' ) ) ,
		'card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
		'timing' : 'BEFORE_CAUSE_DAMAGE' ,
	} )
	_apply_damage_boosts ( )
	if host . longgong . has_skill ( host , source_seat_id , 'qizong' ) :
		local [ 'final_amount' ] = final_amount ( ) + host . longgong . shang_count ( host , source_seat_id )
	var effect_kind : String = str ( local . get ( 'effect_kind' , 'card' ) )
	var mingbai_forced : bool = host . jiantian . forced ( host , int ( local . get ( 'card_id' , -1 ) ) )
	if mingbai_forced :
		var pierced : String = host . fairy . protection_skill ( host , target_seat_id ( ) , source_seat_id , effect_kind )
		if pierced != '' :
			host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
				'seat_id' : target_seat_id ( ) ,
				'source_seat_id' : source_seat_id ,
				'action' : 'mingbai_pierced_fairy' ,
				'protection_skill' : pierced ,
				'effect_kind' : effect_kind ,
				'card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
			} )
	elif host . fairy . prevent ( host , target_seat_id ( ) , source_seat_id , effect_kind , 'damage' ) :
		local [ 'prevented' ] = true
		local [ 'prevent_reason' ] = 'fairy_immunity'
	_apply_armor_modifiers ( target )
	if bool ( local . get ( 'prevented' , false ) ) :
		local [ 'applied_amount' ] = 0
		host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
			'source_seat_id' : source_seat_id ,
			'target_seat_id' : target_seat_id ( ) ,
			'amount' : amount ( ) ,
			'prevented' : true ,
			'prevent_reason' : str ( local . get ( 'prevent_reason' , '' ) ) ,
			'timing' : 'DAMAGE_PREVENTED' ,
		} )
		_note_child_result_if_chain_child ( )
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	step_cursor = STEP_AFTER_CAUSE
	return StepResultScript . make_ok ( )
func _apply_damage_boosts ( ) -> void :
	var wine_boost := int ( local . get ( 'wine_boost' , 0 ) )
	if wine_boost <= 0 :
		return
	local [ 'final_amount' ] = final_amount ( ) + wine_boost
	host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : target_seat_id ( ) ,
		'action' : 'wine_damage_boost' ,
		'wine_boost' : wine_boost ,
		'amount_after' : final_amount ( ) ,
		'timing' : 'BEFORE_CAUSE_DAMAGE' ,
	} )
func _apply_armor_modifiers ( target : RefCounted ) -> void :
	var force_hit : bool = host . jiantian . forced ( host , int ( local . get ( 'card_id' , -1 ) ) )
	if bool ( local . get ( 'ignore_armor' , false ) ) :
		host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
			'target_seat_id' : target_seat_id ( ) ,
			'action' : 'armor_ignored' ,
			'weapon' : 'qinggangjian' ,
			'timing' : 'BEFORE_CAUSE_DAMAGE' ,
		} )
		return
	var armor : StringName = host . rules_query ( ) . armor_definition_id ( target_seat_id ( ) )
	if armor == &'' :
		return
	var attribute := int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NORMAL ) )
	var cause := str ( local . get ( 'cause' , '' ) )
	match String ( armor ) :
		'tengjia' :
			if not force_hit and ( cause == 'nanmanruqin' or cause == 'wanjianqifa' ) :
				local [ 'prevented' ] = true
				local [ 'prevent_reason' ] = 'tengjia_immune_trick'
				return
			if not force_hit and cause == 'slash' and attribute == CardEnums . DamageAttribute . NORMAL :
				local [ 'prevented' ] = true
				local [ 'prevent_reason' ] = 'tengjia_immune_normal_slash'
				return
			if attribute == CardEnums . DamageAttribute . FIRE :
				local [ 'final_amount' ] = final_amount ( ) + 1
				host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
					'target_seat_id' : target_seat_id ( ) ,
					'armor' : 'tengjia' ,
					'action' : 'fire_damage_bonus' ,
					'amount_after' : final_amount ( ) ,
					'timing' : 'BEFORE_CAUSE_DAMAGE' ,
				} )
		'renwangdun' :
			if not force_hit and cause == 'slash' and _slash_is_black ( ) :
				local [ 'prevented' ] = true
				local [ 'prevent_reason' ] = 'renwangdun_immune_black_slash'
		'baiyinshizi' :
			if not force_hit and final_amount ( ) > 1 :
				host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
					'target_seat_id' : target_seat_id ( ) ,
					'armor' : 'baiyinshizi' ,
					'action' : 'excess_damage_prevented' ,
					'amount_before' : final_amount ( ) ,
					'amount_after' : 1 ,
					'timing' : 'BEFORE_CAUSE_DAMAGE' ,
				} )
				local [ 'final_amount' ] = 1
		_ :
			pass
func _slash_is_black ( ) -> bool :
	var card_id_value := int ( local . get ( 'card_id' , -1 ) )
	if card_id_value < 0 :
		return false
	var instance : RefCounted = host . store . card ( card_id_value )
	if instance == null or not instance . has_suit ( ) :
		return false
	return instance . suit == CardEnums . Suit . SPADE or instance . suit == CardEnums . Suit . CLUB
func _step_before_receive ( ) -> RefCounted :
	if not host . jiantian . forced ( host , int ( local . get ( 'card_id' , -1 ) ) ) and not local . get ( 'longjia_checked' , false ) and host . longgong . has_skill ( host , target_seat_id ( ) , 'longjia' ) :
		local [ 'longjia_checked' ] = true
		host . longgong . push ( host , 'longjia' , target_seat_id ( ) , [ ] , { 'damage_frame_id' : frame_id } )
		return StepResultScript . make_ok ( )
	if not local . get ( 'prevented' , false ) and not host . jiantian . forced ( host , int ( local . get ( 'card_id' , -1 ) ) ) and not local . get ( 'jiandun_checked' , false ) and host . fairy . has_skill ( host , target_seat_id ( ) , 'jiandun' ) :
		local [ 'jiandun_checked' ] = true
		if host . boqing . escape_candidates ( host , target_seat_id ( ) ) . size ( ) >= 2 :
			host . boqing . push ( host , 'jiandun' , target_seat_id ( ) , { 'damage_frame_id' : frame_id } )
			return StepResultScript . make_ok ( )
	if local . get ( 'prevented' , false ) :
		local [ 'applied_amount' ] = 0
		host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , { 'source_seat_id' : source_seat_id , 'target_seat_id' : target_seat_id ( ) , 'timing' : 'DAMAGE_PREVENTED' , 'prevented' : true , 'prevent_reason' : local . get ( 'prevent_reason' , '' ) } )
		_note_child_result_if_chain_child ( )
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : target_seat_id ( ) ,
		'amount' : amount ( ) ,
		'timing' : 'BEFORE_RECEIVE_DAMAGE' ,
	} )
	step_cursor = STEP_APPLY
	return StepResultScript . make_ok ( )
func _step_apply ( ) -> RefCounted :
	var target : RefCounted = host . store . player ( target_seat_id ( ) )
	if target == null :
		return StepResultScript . make_error ( &'NO_TARGET' , '伤害目标席位不存在' )
	if not host . jiantian . forced ( host , int ( local . get ( 'card_id' , -1 ) ) ) and not bool ( local . get ( 'weapon_choice_asked' , false ) ) and _weapon_alternative_available ( ) :
		local [ 'weapon_choice_asked' ] = true
		local [ 'weapon_choice_frame_id' ] = -1
		var frame : RefCounted = host . kernel_new_choice_frame (
			source_seat_id , F2Enums . ChoiceKind . CHOOSE_OPTION , _weapon_choice_options ( ) , true ,
			{
				'reason' : 'weapon_damage_alternative' ,
				'source_seat_id' : source_seat_id ,
				'target_seat_id' : target_seat_id ( ) ,
				'card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
			}
		)
		local [ 'weapon_choice_frame_id' ] = int ( frame . frame_id )
		_weapon_choice_frame = frame
		step_cursor = STEP_WEAPON_CHOICE
		return StepResultScript . make_ok ( )
	var before : int = target . health
	var applied := final_amount ( )
	if applied < 0 :
		applied = 0
	host . apply_health_loss ( target_seat_id ( ) , applied )
	local [ 'applied_amount' ] = applied
	host . log_event ( EventJournalScript . EVENT_DAMAGE_APPLIED , {
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : target_seat_id ( ) ,
		'amount' : applied ,
		'declared_amount' : amount ( ) ,
		'attribute' : int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NONE ) ) ,
		'health_before' : before ,
		'health_after' : target . health ,
		'cause' : str ( local . get ( 'cause' , '' ) ) ,
		'card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
		'timing' : 'AFTER_DAMAGE' ,
	} )
	_capture_chain_qualification ( applied )
	if applied > 0 and local . has ( 'chain_origin_frame_id' ) :
		_conduct_reset_once ( applied )
	step_cursor = STEP_AFTER_RECEIVE
	return StepResultScript . make_ok ( )
func _conduct_reset_once ( applied : int ) -> void :
	var token := 'CHAIN_RESET:%d' % frame_id
	if processed_tokens . has ( token ) :
		return
	processed_tokens [ token ] = true
	host . conduct_chain_reset (
		target_seat_id ( ) , source_seat_id ,
		int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NONE ) ) ,
		applied , int ( local . get ( 'card_id' , -1 ) ) , frame_id
	)
func _capture_chain_qualification ( applied : int ) -> void :
	if local . has ( 'chain_qualified' ) :
		return
	var attribute := int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NONE ) )
	var target : RefCounted = host . store . player ( target_seat_id ( ) )
	var chained : bool = target != null and target . has_flag ( F2Enums . StateFlag . CHAINED )
	var qualifies : bool = applied > 0 and ( attribute == CardEnums . DamageAttribute . FIRE or attribute == CardEnums . DamageAttribute . THUNDER ) and chained and not local . has ( 'chain_origin_frame_id' )
	local [ 'chain_qualified' ] = qualifies
	if not qualifies :
		local [ 'chain_qualification_reason' ] = _chain_disqualification_reason ( applied , attribute , chained )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : target_seat_id ( ) ,
			'action' : 'chain_qualification_evaluated' ,
			'qualified' : false ,
			'reason' : str ( local [ 'chain_qualification_reason' ] ) ,
			'applied_amount' : applied ,
			'attribute' : attribute ,
			'source_seat_id' : source_seat_id ,
			'card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
			'chain_origin_frame_id' : int ( local . get ( 'chain_origin_frame_id' , -1 ) ) ,
		} )
		return
	local [ 'chain_origin_target_seat_id' ] = target_seat_id ( )
	local [ 'chain_source_seat_id' ] = source_seat_id
	local [ 'chain_attribute' ] = attribute
	local [ 'chain_card_id' ] = int ( local . get ( 'card_id' , -1 ) )
	local [ 'chain_base_amount' ] = applied
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : target_seat_id ( ) ,
		'action' : 'chain_qualification_evaluated' ,
		'qualified' : true ,
		'reason' : 'qualified' ,
		'applied_amount' : applied ,
		'attribute' : attribute ,
		'source_seat_id' : source_seat_id ,
		'card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
		'chain_base_amount' : applied ,
		'note' : '资格与不可变上下文在死亡清理之前捕获（B v1.3.3 15.3 启动与上下文）' ,
	} )
func _chain_disqualification_reason ( applied : int , attribute : int , chained : bool ) -> String :
	if local . has ( 'chain_origin_frame_id' ) :
		return 'chain_child_frame_never_restarts_conduction'
	if applied <= 0 :
		return 'no_applied_damage'
	if attribute != CardEnums . DamageAttribute . FIRE and attribute != CardEnums . DamageAttribute . THUNDER :
		return 'not_attribute_damage'
	if not chained :
		return 'target_not_chained_when_damaged'
	return 'unspecified'
func _weapon_alternative_available ( ) -> bool :
	if int ( local . get ( 'card_id' , -1 ) ) < 0 :
		return false
	if str ( local . get ( 'cause' , '' ) ) != 'slash' :
		return false
	var source : RefCounted = host . store . player ( source_seat_id )
	if source == null or not source . alive :
		return false
	var weapon : StringName = host . rules_query ( ) . weapon_definition_id ( source_seat_id )
	if weapon == &'hanbingjian' :
		return host . zones . all_character_cards ( target_seat_id ( ) ) . size ( ) > 0
	if weapon == &'qilingong' :
		return _target_mount_cards ( ) . size ( ) > 0
	return false
func _weapon_choice_options ( ) -> Array :
	var source : RefCounted = host . store . player ( source_seat_id )
	var weapon : StringName = host . rules_query ( ) . weapon_definition_id ( source_seat_id )
	var options : Array = [ 'accept_damage' ]
	if weapon == &'hanbingjian' :
		options . append ( 'hanbingjian_discard_two' )
	elif weapon == &'qilingong' :
		options . append ( 'qilingong_discard_mount' )
	options . sort ( )
	return options
func _target_mount_cards ( ) -> Array :
	var result : Array = [ ]
	for card_id in host . rules_query ( ) . equipment_card_ids ( target_seat_id ( ) ) :
		var slot : int = host . zones . equipment_real_slot_of ( int ( card_id ) )
		if slot == CardEnums . EquipSlot . MOUNT_PLUS or slot == CardEnums . EquipSlot . MOUNT_MINUS :
			result . append ( int ( card_id ) )
	result . sort ( )
	return result
func _step_weapon_choice ( ) -> RefCounted :
	if _weapon_choice_frame != null and not _weapon_choice_frame . done :
		return StepResultScript . make_ok ( )
	var decision : Dictionary = { }
	if _weapon_choice_frame != null :
		decision = _weapon_choice_frame . decision ( )
	var option := str ( decision . get ( 'option' , 'accept_damage' ) )
	if option == 'hanbingjian_discard_two' :
		var pool : Array = [ ]
		for entry in host . zones . all_character_cards ( target_seat_id ( ) ) :
			pool . append ( int ( entry [ 'card_id' ] ) )
		pool = host . jiantian . discard_candidates ( host , pool )
		if pool . size ( ) >= 2 :
			var picked : Array = [ int ( pool [ 0 ] ) , int ( pool [ 1 ] ) ]
			host . send_to_discard ( picked , &'hanbingjian_discard' , {
				'seat_id' : source_seat_id , 'target_seat_id' : target_seat_id ( ) ,
			} )
			local [ 'prevented' ] = true
			local [ 'prevent_reason' ] = 'hanbingjian_damage_prevented'
			host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
				'source_seat_id' : source_seat_id ,
				'target_seat_id' : target_seat_id ( ) ,
				'weapon' : 'hanbingjian' ,
				'action' : 'damage_prevented_discard_two' ,
				'discarded_card_ids' : picked ,
				'timing' : 'BEFORE_CAUSE_DAMAGE' ,
			} )
			step_cursor = STEP_DONE
			return StepResultScript . make_ok ( )
	elif option == 'qilingong_discard_mount' :
		var mounts := _target_mount_cards ( )
		if not mounts . is_empty ( ) :
			host . send_to_discard ( [ int ( mounts [ 0 ] ) ] , &'qilingong_discard' , {
				'seat_id' : source_seat_id , 'target_seat_id' : target_seat_id ( ) ,
			} )
			host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
				'source_seat_id' : source_seat_id ,
				'target_seat_id' : target_seat_id ( ) ,
				'weapon' : 'qilingong' ,
				'action' : 'mount_discarded' ,
				'discarded_card_ids' : [ int ( mounts [ 0 ] ) ] ,
				'timing' : 'BEFORE_CAUSE_DAMAGE' ,
			} )
	step_cursor = STEP_APPLY
	return StepResultScript . make_ok ( )
func _step_after_receive ( ) -> RefCounted :
	var target : RefCounted = host . store . player ( target_seat_id ( ) )
	if target == null :
		return StepResultScript . make_error ( &'NO_TARGET' , '伤害目标席位不存在' )
	var token := 'AFTER_RECEIVE_DAMAGE:%d:%d' % [ frame_id , target_seat_id ( ) ]
	if not processed_tokens . has ( token ) :
		processed_tokens [ token ] = true
		host . log_event ( EventJournalScript . EVENT_DAMAGE_TIMING , {
			'source_seat_id' : source_seat_id ,
			'target_seat_id' : target_seat_id ( ) ,
			'amount' : final_amount ( ) ,
			'health_after' : target . health ,
			'timing' : 'AFTER_RECEIVE_DAMAGE' ,
		} )
	step_cursor = STEP_DYING
	host . qinbaisheng . note_hit ( host , self )
	if int ( local . get ( 'applied_amount' , 0 ) ) > 0 : host . longgong . add_shang ( host , target_seat_id ( ) , 1 )
	return StepResultScript . make_ok ( )
func _step_dying ( ) -> RefCounted :
	var target : RefCounted = host . store . player ( target_seat_id ( ) )
	if target == null :
		return StepResultScript . make_error ( &'NO_TARGET' , '伤害目标席位不存在' )
	if target . health <= 0 and target . alive and not target . dying :
		host . start_dying_if_needed ( target_seat_id ( ) , source_seat_id )
		if host . stack . top ( ) != null and host . stack . top ( ) . kind_token ( ) == 'DYING' :
			host . log_event ( EventJournalScript . EVENT_FRAME_PUSHED , {
				'frame_id' : host . stack . top ( ) . frame_id ,
				'frame_kind' : host . stack . top ( ) . kind_token ( ) ,
				'targets' : [ target_seat_id ( ) ] ,
				'depth_after' : host . stack . resolution_depth ( ) ,
			} )
	step_cursor = STEP_CHAIN
	local [ 'dying_started' ] = target . health <= 0
	return StepResultScript . make_ok ( )
func _step_chain ( ) -> RefCounted :
	var target : RefCounted = host . store . player ( target_seat_id ( ) )
	if not bool ( local . get ( 'chain_qualified' , false ) ) and not local . has ( 'chain_origin_frame_id' ) :
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	var attribute := int ( local . get ( 'chain_attribute' , int ( local . get ( 'attribute' , CardEnums . DamageAttribute . NONE ) ) ) )
	if attribute != CardEnums . DamageAttribute . FIRE and attribute != CardEnums . DamageAttribute . THUNDER :
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	if local . has ( 'chain_origin_frame_id' ) :
		_conduct_reset_once ( int ( local . get ( 'applied_amount' , 0 ) ) )
		_note_child_result_if_chain_child ( )
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	var chain_base := int ( local . get ( 'chain_base_amount' , int ( local . get ( 'applied_amount' , final_amount ( ) ) ) ) )
	var chain_source := int ( local . get ( 'chain_source_seat_id' , source_seat_id ) )
	host . conduct_chain_reset (
		target_seat_id ( ) , chain_source , attribute , chain_base ,
		int ( local . get ( 'chain_card_id' , int ( local . get ( 'card_id' , -1 ) ) ) ) , frame_id
	)
	if host . is_finished_session ( ) :
		step_cursor = STEP_DONE
		return StepResultScript . make_ok ( )
	var anchor_seat_id := -1
	if host . state . turn != null :
		anchor_seat_id = int ( host . state . turn . turn_seat_id )
	if anchor_seat_id < 0 or host . store . player ( anchor_seat_id ) == null :
		return StepResultScript . make_error (
			&'CHAIN_NO_TURN_ANCHOR' ,
			'铁索传导批次缺少有效回合锚点（当前回合席位移位 %d）：按 B v1.3.3 15.3 明确报错，不用来源或初始目标兜底' % anchor_seat_id
		)
	var ring : Array = host . seat_ring_counter_clockwise ( anchor_seat_id )
	if ring . is_empty ( ) :
		return StepResultScript . make_error (
			&'CHAIN_NO_TURN_ANCHOR' ,
			'铁索传导批次无法从回合锚点 %d 建立完整逆时针检查环' % anchor_seat_id
		)
	var scheduler : RefCounted = host . push_chain_conduction_frame (
		frame_id , target_seat_id ( ) , chain_source , attribute , chain_base ,
		int ( local . get ( 'chain_card_id' , int ( local . get ( 'card_id' , -1 ) ) ) ) ,
		anchor_seat_id , ring
	)
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : target_seat_id ( ) ,
		'action' : 'chain_conduction' ,
		'source_seat_id' : chain_source ,
		'attribute' : attribute ,
		'amount' : chain_base ,
		'chain_base_amount' : chain_base ,
		'origin_frame_id' : frame_id ,
		'origin_target_seat_id' : target_seat_id ( ) ,
		'scheduler_frame_id' : int ( scheduler . frame_id ) ,
		'scheduler_parent_frame_id' : int ( scheduler . parent_frame_id ) ,
		'anchor_seat_id' : anchor_seat_id ,
		'planned_seat_ids' : Array ( ring ) ,
		'card_id' : int ( local . get ( 'chain_card_id' , int ( local . get ( 'card_id' , -1 ) ) ) ) ,
		'note' : '逐席实时检查、一次只分派一个子伤害；本事件只记录批次与计划检查环，不预报任何座位已完成（B v1.3.3 15.3 进度与事件）' ,
	} )
	step_cursor = STEP_DONE
	return StepResultScript . make_ok ( )
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	return StepResultScript . make_error ( &'FRAME_REJECTS_DECISION' , '伤害帧不接受答复' )
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'target_seat_id' : target_seat_id ( ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'amount' : amount ( ) ,
		'final_amount' : final_amount ( ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
func on_request_overtaken ( ) -> void :
	pass
