extends RefCounted
const EffectHandlerScript = preload ( 'res://src/rules/effects/effect_handler.gd' )
const PickOneSupportScript = preload ( 'res://src/rules/effects/pick_one_support.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const EffectChoiceFrameScript = preload ( 'res://src/rules/settlement/effect_choice_frame.gd' )
class NullifyEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_wuxiekeji'
class DismantleEffect extends EffectHandlerScript :
	var _support : RefCounted = null
	func effect_id ( ) -> StringName :
		return &'effect_guohechaiqiao'
	func interactive ( ) -> bool :
		return true
	func step ( ) -> int :
		if not require_live_host ( ) :
			return StepStatus . ERROR
		if _support == null :
			_support = PickOneSupportScript . new ( )
			_support . initialize ( host )
			if not _support . ask ( source_seat_id ( ) , target_seat_id ( ) , card_id ( ) , 'effect_dismantle_pick' ) :
				result = { 'ok' : true , 'discarded_card_ids' : [ ] , 'reason' : 'target_has_no_card' }
				done = true
				return StepStatus . DONE
		if _support . still_waiting ( ) :
			waiting = true
			return StepStatus . WAIT
		var picked : Array = _support . consume ( target_seat_id ( ) )
		if picked . is_empty ( ) :
			result = { 'ok' : false , 'error' : '过河拆桥未取得可弃置的牌' }
			done = true
			return StepStatus . DONE
		var discard : RefCounted = host . send_to_discard ( picked , &'trick_dismantle' , {
			'seat_id' : source_seat_id ( ) ,
			'target_seat_id' : target_seat_id ( ) ,
			'card_id' : card_id ( ) ,
		} )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : source_seat_id ( ) ,
			'action' : 'trick_dismantle' ,
			'card_id' : card_id ( ) ,
			'target_seat_id' : target_seat_id ( ) ,
			'discarded_card_ids' : Array ( discard . moved_card_ids ) ,
			'count' : discard . moved_card_ids . size ( ) ,
		} )
		result = { 'ok' : discard . ok , 'discarded_card_ids' : Array ( discard . moved_card_ids ) }
		done = true
		return StepStatus . DONE
class SnatchEffect extends EffectHandlerScript :
	var _support : RefCounted = null
	func effect_id ( ) -> StringName :
		return &'effect_shunshouqianyang'
	func interactive ( ) -> bool :
		return true
	func step ( ) -> int :
		if not require_live_host ( ) :
			return StepStatus . ERROR
		if _support == null :
			_support = PickOneSupportScript . new ( )
			_support . initialize ( host )
			if not _support . ask ( source_seat_id ( ) , target_seat_id ( ) , card_id ( ) , 'effect_snatch_pick' ) :
				result = { 'ok' : true , 'gained_card_ids' : [ ] , 'reason' : 'target_has_no_card' }
				done = true
				return StepStatus . DONE
		if _support . still_waiting ( ) :
			waiting = true
			return StepStatus . WAIT
		var picked : Array = _support . consume ( target_seat_id ( ) )
		if picked . is_empty ( ) :
			result = { 'ok' : false , 'error' : '顺手牵羊未取得可获得的牌' }
			done = true
			return StepStatus . DONE
		var source_zone : StringName = host . store . card ( picked [ 0 ] ) . current_zone_id
		var gainer : RefCounted = host . store . player ( source_seat_id ( ) )
		var move : RefCounted = host . zones . move_cards ( host . make_move_request (
			source_zone , gainer . hand_zone_id , picked , &'trick_snatch' ,
			{ 'seat_id' : source_seat_id ( ) , 'target_seat_id' : target_seat_id ( ) }
		) )
		if not move . ok :
			result = { 'ok' : false , 'error' : move . message }
			done = true
			return StepStatus . DONE
		result = { 'ok' : true , 'gained_card_ids' : Array ( move . moved_card_ids ) }
		done = true
		return StepStatus . DONE
class DrawTwoEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_wuzhongshengyou'
	func resolve ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		var seat_id := int ( p_context . get ( 'source_seat_id' , -1 ) )
		var draw : RefCounted = host . zones . draw_cards ( seat_id , 2 , &'trick_draw_two' )
		host . log_event ( EventJournalScript . EVENT_CARDS_DRAWN , {
			'seat_id' : seat_id ,
			'requested' : 2 ,
			'count' : draw . drawn_card_ids . size ( ) ,
			'card_ids' : Array ( draw . drawn_card_ids ) ,
			'reshuffle_count' : draw . reshuffle_count ,
			'empty_draw_count' : draw . empty_draw_count ,
			'reason' : 'trick_wuzhongshengyou' ,
			'draw_summary' : true ,
			'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
		} )
		return { 'ok' : true , 'drawn_card_ids' : Array ( draw . drawn_card_ids ) }
class ChainEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_tiesuolianhuan'
	func resolve ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		var target_seat_id := int ( p_context . get ( 'target_seat_id' , -1 ) )
		var target : RefCounted = host . store . player ( target_seat_id )
		if target == null or not target . alive :
			return { 'ok' : true , 'error' : '' }
		var chained : bool = target . has_flag ( F2Enums . StateFlag . CHAINED )
		target . set_flag ( F2Enums . StateFlag . CHAINED , not chained )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : target_seat_id ,
			'action' : 'chain_toggle' ,
			'chained_before' : chained ,
			'chained_after' : not chained ,
			'source_seat_id' : int ( p_context . get ( 'source_seat_id' , -1 ) ) ,
			'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
		} )
		return { 'ok' : true , 'chained' : not chained }
class PeachGardenEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_taoyuanjieyi'
	func resolve ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		var target_seat_id := int ( p_context . get ( 'target_seat_id' , -1 ) )
		var target : RefCounted = host . store . player ( target_seat_id )
		if target == null or not target . alive :
			return { 'ok' : true , 'error' : '' }
		var before : int = target . health
		var restored : int = host . heal ( target_seat_id , 1 )
		host . log_event ( EventJournalScript . EVENT_HEALTH_RECOVERED , {
			'seat_id' : target_seat_id ,
			'before' : before ,
			'after' : target . health ,
			'amount' : restored ,
			'source_seat_id' : int ( p_context . get ( 'source_seat_id' , -1 ) ) ,
			'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
			'cause' : 'card_taoyuanjieyi' ,
		} )
		return { 'ok' : true , 'amount' : restored }
class SouthernInvasionEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_nanmanruqin'
	func response_requirement ( ) -> StringName :
		return &'sha'
	func on_response_declined ( ) -> void :
		host . start_damage (
			source_seat_id ( ) , target_seat_id ( ) , 1 ,
			CardEnums . DamageAttribute . NORMAL , &'nanmanruqin' , card_id ( )
		)
		result = { 'ok' : true , 'responded' : false }
		done = true
	func on_response_made ( _card_ids : Array ) -> void :
		result = { 'ok' : true , 'responded' : true }
		done = true
class ArrowRainEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_wanjianqifa'
	func response_requirement ( ) -> StringName :
		return &'shan'
	func on_response_declined ( ) -> void :
		host . start_damage (
			source_seat_id ( ) , target_seat_id ( ) , 1 ,
			CardEnums . DamageAttribute . NORMAL , &'wanjianqifa' , card_id ( )
		)
		result = { 'ok' : true , 'responded' : false }
		done = true
	func on_response_made ( _card_ids : Array ) -> void :
		result = { 'ok' : true , 'responded' : true }
		done = true
class HarvestEffect extends EffectHandlerScript :
	func effect_id ( ) -> StringName :
		return &'effect_wugufengdeng'
	func prepare_global ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		var source_seat_id := int ( p_context . get ( 'source_seat_id' , -1 ) )
		var alive_count : int = host . state . alive_seat_id_list ( ) . size ( )
		var outcome : Dictionary = host . reveal_into_pool (
			int ( p_context . get ( 'frame_id' , -1 ) ) ,
			int ( p_context . get ( 'card_id' , -1 ) ) ,
			source_seat_id ,
			alive_count ,
			int ( p_context . get ( 'scope_id' , -1 ) ) ,
			&'harvest_reveal'
		)
		if not bool ( outcome . get ( 'ok' , false ) ) :
			return { 'ok' : false , 'error' : str ( outcome . get ( 'error' , '五谷丰登亮出失败' ) ) }
		var revealed : Array = Array ( outcome . get ( 'revealed_card_ids' , [ ] ) )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : source_seat_id ,
			'action' : 'harvest_reveal' ,
			'pool_id' : int ( outcome . get ( 'pool_id' , 0 ) ) ,
			'revealed_card_ids' : revealed ,
			'requested' : alive_count ,
			'card_id' : int ( p_context . get ( 'card_id' , -1 ) ) ,
			'empty' : revealed . is_empty ( ) ,
			'note' : '亮出与池成员／标签在同一次区域提交内完成（B 15.5）' ,
		} )
		return {
			'ok' : true ,
			'pool_id' : int ( outcome . get ( 'pool_id' , 0 ) ) ,
			'revealed_card_ids' : revealed ,
			'target_seat_ids' : host . alive_ring_counter_clockwise ( source_seat_id ) ,
		}
	func resolve ( p_context : Dictionary ) -> Dictionary :
		if not require_live_host ( ) :
			return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
		return {
			'ok' : true ,
			'gained_card_id' : -1 ,
			'reason' : 'pool_selection_required' ,
			'note' : '五谷丰登取牌必须由当前目标经标准 CHOOSE_CARDS 选择（B 15.5）' ,
			'pool_id' : int ( p_context . get ( 'pool_id' , 0 ) ) ,
		}
class DuelEffect extends EffectHandlerScript :
	var _frame : RefCounted = null
	var _responder_seat_id : int = -1
	func effect_id ( ) -> StringName :
		return &'effect_juedou'
	func interactive ( ) -> bool :
		return true
	func step ( ) -> int :
		if not require_live_host ( ) :
			return StepStatus . ERROR
		if context . get ( 'mingbai' , false ) or context . get ( 'unrespondable' , false ) :
			host . start_damage ( source_seat_id ( ) , target_seat_id ( ) , 1 , CardEnums . DamageAttribute . NORMAL , &'juedou' , card_id ( ) )
			done = true
			result = { 'ok' : true , 'loser_seat_id' : target_seat_id ( ) }
			return StepStatus . DONE
		if _frame == null :
			_responder_seat_id = target_seat_id ( )
			return _ask_slash ( )
		if host . top_frame_is ( _frame ) and not _frame . done :
			waiting = true
			return StepStatus . WAIT
		var decision : Dictionary = _frame . decision ( )
		_frame = null
		var played : Array = decision . get ( 'card_ids' , [ ] )
		if played . is_empty ( ) :
			var opponent : int = source_seat_id ( ) if _responder_seat_id == target_seat_id ( ) else target_seat_id ( )
			host . start_damage (
				opponent , _responder_seat_id , 1 , CardEnums . DamageAttribute . NORMAL ,
				&'juedou' , card_id ( )
			)
			result = { 'ok' : true , 'loser_seat_id' : _responder_seat_id }
			done = true
			return StepStatus . DONE
		var move : RefCounted = host . play_card ( int ( played [ 0 ] ) , _responder_seat_id , &'card_play' , { 'need' : 'sha' , 'against_card_id' : card_id ( ) } )
		if not move . ok :
			result = { 'ok' : false , 'error' : move . message }
			done = true
			return StepStatus . DONE
		host . send_to_discard ( [ int ( played [ 0 ] ) ] , &'card_played_finished' , {
			'seat_id' : _responder_seat_id ,
		} )
		host . log_event ( EventJournalScript . EVENT_CARD_RESPONDED , {
			'seat_id' : _responder_seat_id ,
			'card_id' : int ( played [ 0 ] ) ,
			'need' : 'sha' ,
			'against_card_id' : card_id ( ) ,
			'source_seat_id' : source_seat_id ( ) ,
			'context' : 'juedou' ,
		} )
		if _responder_seat_id == source_seat_id ( ) and host . fairy . has_skill ( host , target_seat_id ( ) , 'wushuang' ) :
			context [ 'wushuang_paid' ] = int ( context . get ( 'wushuang_paid' , 0 ) ) + 1
			if int ( context . wushuang_paid ) < 2 : return _ask_slash ( )
		context . erase ( 'wushuang_paid' )
		_responder_seat_id = source_seat_id ( ) if _responder_seat_id == target_seat_id ( ) else target_seat_id ( )
		return _ask_slash ( )
	func _ask_slash ( ) -> int :
		var responder : RefCounted = host . store . player ( _responder_seat_id )
		if responder == null or not responder . alive :
			result = { 'ok' : true , 'skipped' : true , 'reason' : 'responder_not_alive' }
			done = true
			return StepStatus . DONE
		var candidates : Array = host . action_validator ( ) . response_card_candidates (
			_responder_seat_id , &'sha'
		)
		var frame : RefCounted = EffectChoiceFrameScript . new ( )
		frame . source_seat_id = _responder_seat_id
		frame . local [ 'choice_kind' ] = F2Enums . ChoiceKind . CHOOSE_CARDS
		frame . local [ 'seat_id' ] = _responder_seat_id
		frame . local [ 'card_candidates' ] = candidates
		frame . local [ 'min_count' ] = 1
		frame . local [ 'max_count' ] = 1
		frame . local [ 'can_pass' ] = true
		frame . local [ 'context' ] = {
			'reason' : 'duel_response' ,
			'required_responses' : 2 if _responder_seat_id == source_seat_id ( ) and host . fairy . has_skill ( host , target_seat_id ( ) , 'wushuang' ) else 1 ,
			'completed_responses' : int ( context . get ( 'wushuang_paid' , 0 ) ) ,
			'need' : 'sha' ,
			'source_seat_id' : source_seat_id ( ) ,
			'target_seat_id' : target_seat_id ( ) ,
			'card_id' : card_id ( ) ,
			'responder_seat_id' : _responder_seat_id ,
		}
		host . push_frame ( frame )
		_frame = frame
		waiting = true
		return StepStatus . WAIT
class FireAttackEffect extends EffectHandlerScript :
	const PHASE_SHOW := 0
	const PHASE_DISCARD := 1
	var _frame : RefCounted = null
	var _shown_card_id : int = -1
	var _phase : int = PHASE_SHOW
	func effect_id ( ) -> StringName :
		return &'effect_huogong'
	func interactive ( ) -> bool :
		return true
	func step ( ) -> int :
		if not require_live_host ( ) :
			return StepStatus . ERROR
		if _frame == null :
			return _ask_show ( )
		if host . top_frame_is ( _frame ) and not _frame . done :
			waiting = true
			return StepStatus . WAIT
		var decision : Dictionary = _frame . decision ( )
		_frame = null
		if _phase == PHASE_SHOW :
			return _apply_show ( decision )
		return _apply_discard ( decision )
	func _ask_show ( ) -> int :
		var target : RefCounted = host . store . player ( target_seat_id ( ) )
		if target == null :
			result = { 'ok' : false , 'error' : '火攻目标不存在' }
			done = true
			return StepStatus . DONE
		var candidates : Array = host . zones . cards_in ( target . hand_zone_id )
		if candidates . is_empty ( ) :
			result = { 'ok' : true , 'reason' : 'target_has_no_hand' }
			done = true
			return StepStatus . DONE
		var frame : RefCounted = EffectChoiceFrameScript . new ( )
		frame . source_seat_id = target_seat_id ( )
		frame . local [ 'choice_kind' ] = F2Enums . ChoiceKind . CHOOSE_CARDS
		frame . local [ 'seat_id' ] = target_seat_id ( )
		frame . local [ 'card_candidates' ] = candidates
		frame . local [ 'min_count' ] = 1
		frame . local [ 'max_count' ] = 1
		frame . local [ 'can_pass' ] = false
		frame . local [ 'context' ] = {
			'reason' : 'huogong_show' ,
			'source_seat_id' : source_seat_id ( ) ,
			'target_seat_id' : target_seat_id ( ) ,
			'card_id' : card_id ( ) ,
		}
		host . push_frame ( frame )
		_frame = frame
		waiting = true
		return StepStatus . WAIT
	func _apply_show ( decision : Dictionary ) -> int :
		var shown_ids : Array = decision . get ( 'card_ids' , [ ] )
		if shown_ids . is_empty ( ) :
			result = { 'ok' : false , 'error' : '火攻：目标未展示手牌' }
			done = true
			return StepStatus . DONE
		_shown_card_id = int ( shown_ids [ 0 ] )
		var shown : RefCounted = host . store . card ( _shown_card_id )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : target_seat_id ( ) ,
			'action' : 'huogong_reveal' ,
			'card_id' : _shown_card_id ,
			'definition_id' : String ( shown . definition_id ) if shown != null else '' ,
			'suit' : int ( shown . suit ) if shown != null else CardEnums . SUIT_NONE ,
			'rank' : int ( shown . rank ) if shown != null else CardEnums . RANK_NONE ,
			'source_seat_id' : source_seat_id ( ) ,
			'trick_card_id' : card_id ( ) ,
		} )
		_phase = PHASE_DISCARD
		return _ask_discard ( )
	func _ask_discard ( ) -> int :
		var shown : RefCounted = host . store . card ( _shown_card_id )
		var candidates : Array = [ ]
		if shown != null and shown . has_suit ( ) :
			var actor : RefCounted = host . store . player ( source_seat_id ( ) )
			if actor != null :
				for card_id_value in host . zones . cards_in ( actor . hand_zone_id ) :
					var instance : RefCounted = host . store . card ( card_id_value )
					if instance != null and instance . has_suit ( ) and instance . suit == shown . suit :
						candidates . append ( int ( card_id_value ) )
		var frame : RefCounted = EffectChoiceFrameScript . new ( )
		frame . source_seat_id = source_seat_id ( )
		frame . local [ 'choice_kind' ] = F2Enums . ChoiceKind . CHOOSE_CARDS
		frame . local [ 'seat_id' ] = source_seat_id ( )
		frame . local [ 'card_candidates' ] = candidates
		frame . local [ 'min_count' ] = 0
		frame . local [ 'max_count' ] = 1
		frame . local [ 'can_pass' ] = true
		frame . local [ 'context' ] = {
			'reason' : 'huogong_discard' ,
			'shown_card_id' : _shown_card_id ,
			'same_suit_candidates' : candidates ,
			'target_seat_id' : target_seat_id ( ) ,
			'card_id' : card_id ( ) ,
		}
		host . push_frame ( frame )
		_frame = frame
		waiting = true
		return StepStatus . WAIT
	func _apply_discard ( decision : Dictionary ) -> int :
		var discard_ids : Array = decision . get ( 'card_ids' , [ ] )
		if discard_ids . is_empty ( ) :
			result = { 'ok' : true , 'damaged' : false , 'reason' : 'declined_same_suit_discard' }
			done = true
			return StepStatus . DONE
		var discard_id := int ( discard_ids [ 0 ] )
		var actor : RefCounted = host . store . player ( source_seat_id ( ) )
		var move : RefCounted = host . zones . move_cards ( host . make_move_request (
			actor . hand_zone_id , host . zone_processing ( ) , [ discard_id ] , &'huogong_discard' ,
			{ 'seat_id' : source_seat_id ( ) }
		) )
		if not move . ok :
			result = { 'ok' : false , 'error' : move . message }
			done = true
			return StepStatus . DONE
		host . send_to_discard ( [ discard_id ] , &'huogong_discard_finished' , {
			'seat_id' : source_seat_id ( ) ,
		} )
		host . start_damage (
			source_seat_id ( ) , target_seat_id ( ) , 1 , CardEnums . DamageAttribute . FIRE ,
			&'huogong' , card_id ( )
		)
		result = { 'ok' : true , 'damaged' : true , 'discarded_card_id' : discard_id }
		done = true
		return StepStatus . DONE
class BorrowedSwordEffect extends EffectHandlerScript :
	var _frame : RefCounted = null
	func effect_id ( ) -> StringName :
		return &'effect_jiedaosharen'
	func interactive ( ) -> bool :
		return true
	func step ( ) -> int :
		if not require_live_host ( ) :
			return StepStatus . ERROR
		if int ( context . get ( 'jiedaosharen_phase' , 0 ) ) == 1 :
			if _frame != null and not _frame . done :
				waiting = true
				return StepStatus . WAIT
			var used := int ( result . get ( 'slash_card_id' , -1 ) )
			if used >= 0 and host . store . card ( used ) . current_zone_id == host . zone_processing ( ) :
				var cleanup : RefCounted = host . send_to_discard ( [ used ] , &'jiedaosharen_slash_finished' , { 'seat_id' : target_seat_id ( ) } )
				if not cleanup . ok :
					error_code = cleanup . error_code
					error_message = cleanup . message
					return StepStatus . ERROR
			done = true
			return StepStatus . DONE
		if _frame == null :
			return _ask_use_slash ( )
		if host . top_frame_is ( _frame ) and not _frame . done :
			waiting = true
			return StepStatus . WAIT
		var decision : Dictionary = _frame . decision ( )
		_frame = null
		var played : Array = decision . get ( 'card_ids' , [ ] )
		if played . is_empty ( ) :
			return _transfer_weapon ( )
		return _use_slash ( int ( played [ 0 ] ) )
	func _ask_use_slash ( ) -> int :
		var candidates : Array = host . action_validator ( ) . response_card_candidates (
			target_seat_id ( ) , &'sha'
		)
		var frame : RefCounted = EffectChoiceFrameScript . new ( )
		frame . source_seat_id = target_seat_id ( )
		frame . local [ 'choice_kind' ] = F2Enums . ChoiceKind . CHOOSE_CARDS
		frame . local [ 'seat_id' ] = target_seat_id ( )
		frame . local [ 'card_candidates' ] = candidates
		frame . local [ 'min_count' ] = 1
		frame . local [ 'max_count' ] = 1
		frame . local [ 'can_pass' ] = true
		frame . local [ 'context' ] = {
			'reason' : 'jiedaosharen_command' ,
			'need' : 'sha' ,
			'forced_slash_target_seat_id' : int (
				context . get ( 'forced_slash_target_seat_id' , -1 )
			) ,
			'borrower_seat_id' : source_seat_id ( ) ,
			'card_id' : card_id ( ) ,
		}
		host . push_frame ( frame )
		_frame = frame
		waiting = true
		return StepStatus . WAIT
	func _use_slash ( slash_card_id : int ) -> int :
		var forced_target := int ( context . get ( 'forced_slash_target_seat_id' , -1 ) )
		if forced_target < 0 :
			result = { 'ok' : false , 'error' : '借刀杀人：缺少辅助杀目标参数' }
			done = true
			return StepStatus . DONE
		var play : RefCounted = host . play_card (
			slash_card_id , target_seat_id ( ) , &'jiedaosharen_slash' ,
			{ 'forced_slash_target_seat_id' : forced_target }
		)
		if not play . ok :
			result = { 'ok' : false , 'error' : play . message }
			done = true
			return StepStatus . DONE
		host . note_slash_used ( )
		host . wuyong . used_slash ( host , target_seat_id ( ) , host . instance_definition_id ( slash_card_id ) )
		_frame = host . new_slash_frame (
			target_seat_id ( ) , [ forced_target ] , slash_card_id
		)
		result = { 'ok' : true , 'used_slash' : true , 'slash_card_id' : slash_card_id }
		context [ 'jiedaosharen_phase' ] = 1
		host . boqing . used_slash ( host , target_seat_id ( ) )
		waiting = true
		return StepStatus . WAIT
	func _transfer_weapon ( ) -> int :
		var weapon_id : int = host . rules_query ( ) . weapon_card_id ( target_seat_id ( ) )
		if weapon_id < 0 :
			result = { 'ok' : true , 'used_slash' : false , 'weapon_transferred' : false }
			done = true
			return StepStatus . DONE
		var borrower : RefCounted = host . store . player ( source_seat_id ( ) )
		var move : RefCounted = host . zones . move_cards ( host . make_move_request (
			host . store . player ( target_seat_id ( ) ) . equipment_zone_id , borrower . hand_zone_id ,
			[ weapon_id ] , &'jiedaosharen_weapon' ,
			{ 'seat_id' : source_seat_id ( ) }
		) )
		if not move . ok :
			result = { 'ok' : false , 'error' : move . message }
			done = true
			return StepStatus . DONE
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : target_seat_id ( ) ,
			'action' : 'jiedaosharen_weapon_transferred' ,
			'weapon_card_id' : weapon_id ,
			'borrower_seat_id' : source_seat_id ( ) ,
			'card_id' : card_id ( ) ,
		} )
		result = { 'ok' : true , 'used_slash' : false , 'weapon_transferred' : true }
		done = true
		return StepStatus . DONE
