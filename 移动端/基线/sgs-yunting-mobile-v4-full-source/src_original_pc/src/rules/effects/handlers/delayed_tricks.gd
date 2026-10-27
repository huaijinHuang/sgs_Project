extends RefCounted
const EffectHandlerScript = preload ( 'res://src/rules/effects/effect_handler.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const JudgmentFrameScript = preload ( 'res://src/rules/settlement/judgment_frame.gd' )
class DelayedTrickEffect extends EffectHandlerScript :
	var _judgment_frame : RefCounted = null
	var _judgment_result : Dictionary = { }
	func interactive ( ) -> bool :
		return true
	func step ( ) -> int :
		if not require_live_host ( ) :
			return StepStatus . ERROR
		if _judgment_frame == null :
			return _ask_judgment ( )
		if host . top_frame_is ( _judgment_frame ) and not _judgment_frame . done :
			waiting = true
			return StepStatus . WAIT
		_judgment_result = _judgment_frame . judgment_result ( )
		_judgment_frame = null
		return _apply_judgment ( _judgment_result )
	func _ask_judgment ( ) -> int :
		var frame : RefCounted = JudgmentFrameScript . new ( )
		frame . source_seat_id = source_seat_id ( )
		frame . target_seat_ids = [ target_seat_id ( ) ]
		frame . local [ 'judged_seat_id' ] = target_seat_id ( )
		frame . local [ 'reason' ] = 'delayed_trick'
		frame . local [ 'card_id' ] = card_id ( )
		frame . local [ 'need_rank' ] = needs_rank ( )
		host . push_frame ( frame )
		_judgment_frame = frame
		waiting = true
		return StepStatus . WAIT
	func needs_rank ( ) -> bool :
		return false
	func _apply_judgment ( _result : Dictionary ) -> int :
		done = true
		return StepStatus . DONE
	func _finish_delayed_card ( reason : String ) -> void :
		var instance : RefCounted = host . store . card ( card_id ( ) )
		if instance == null :
			return
		if instance . current_zone_id == host . store . player ( target_seat_id ( ) ) . judgment_zone_id :
			host . send_to_discard ( [ card_id ( ) ] , StringName ( reason ) , {
				'seat_id' : target_seat_id ( ) ,
				'trick_card_id' : card_id ( ) ,
			} )
class IndulgenceEffect extends DelayedTrickEffect :
	func effect_id ( ) -> StringName :
		return &'effect_lebusishu'
	func _apply_judgment ( judgment : Dictionary ) -> int :
		if str ( judgment . get ( 'status' , 'RESULT' ) ) == 'NO_RESULT' :
			host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
				'seat_id' : target_seat_id ( ) ,
				'action' : 'indulgence_judgment_no_result' ,
				'status' : 'NO_RESULT' ,
				'reason' : str ( judgment . get ( 'reason' , '' ) ) ,
				'passed' : false ,
				'skipped_phase' : -1 ,
				'card_id' : card_id ( ) ,
				'note' : '判定无结果：不跳过出牌阶段，只弃置发起判定的延时锦囊（A v1.9 2.10）' ,
			} )
			result = { 'ok' : true , 'passed' : false , 'no_result' : true }
			_finish_delayed_card ( 'delayed_trick_no_result' )
			done = true
			return StepStatus . DONE
		var suit := int ( judgment . get ( 'suit' , CardEnums . SUIT_NONE ) )
		var passed : bool = suit == CardEnums . Suit . HEART
		if not passed :
			host . add_skipped_phase ( target_seat_id ( ) , F2Enums . Phase . PLAY )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : target_seat_id ( ) ,
			'action' : 'indulgence_judgment' ,
			'judged_suit' : suit ,
			'passed' : passed ,
			'skipped_phase' : F2Enums . Phase . PLAY ,
			'card_id' : card_id ( ) ,
		} )
		result = { 'ok' : true , 'passed' : passed }
		_finish_delayed_card ( 'delayed_trick_resolved' )
		done = true
		return StepStatus . DONE
class SupplyShortageEffect extends DelayedTrickEffect :
	func effect_id ( ) -> StringName :
		return &'effect_bingliangcunduan'
	func _apply_judgment ( judgment : Dictionary ) -> int :
		if str ( judgment . get ( 'status' , 'RESULT' ) ) == 'NO_RESULT' :
			host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
				'seat_id' : target_seat_id ( ) ,
				'action' : 'supply_shortage_judgment_no_result' ,
				'status' : 'NO_RESULT' ,
				'reason' : str ( judgment . get ( 'reason' , '' ) ) ,
				'passed' : false ,
				'skipped_phase' : -1 ,
				'card_id' : card_id ( ) ,
				'note' : '判定无结果：不跳过摸牌阶段，只弃置发起判定的延时锦囊（A v1.9 2.10）' ,
			} )
			result = { 'ok' : true , 'passed' : false , 'no_result' : true }
			_finish_delayed_card ( 'delayed_trick_no_result' )
			done = true
			return StepStatus . DONE
		var suit := int ( judgment . get ( 'suit' , CardEnums . SUIT_NONE ) )
		var passed : bool = suit == CardEnums . Suit . CLUB
		if not passed :
			host . add_skipped_phase ( target_seat_id ( ) , F2Enums . Phase . DRAW )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : target_seat_id ( ) ,
			'action' : 'supply_shortage_judgment' ,
			'judged_suit' : suit ,
			'passed' : passed ,
			'skipped_phase' : F2Enums . Phase . DRAW ,
			'card_id' : card_id ( ) ,
		} )
		result = { 'ok' : true , 'passed' : passed }
		_finish_delayed_card ( 'delayed_trick_resolved' )
		done = true
		return StepStatus . DONE
class LightningEffect extends DelayedTrickEffect :
	func effect_id ( ) -> StringName :
		return &'effect_shandian'
	func needs_rank ( ) -> bool :
		return true
	func _apply_judgment ( judgment : Dictionary ) -> int :
		if str ( judgment . get ( 'status' , 'RESULT' ) ) == 'NO_RESULT' :
			host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
				'seat_id' : target_seat_id ( ) ,
				'action' : 'shandian_judgment_no_result' ,
				'status' : 'NO_RESULT' ,
				'reason' : str ( judgment . get ( 'reason' , '' ) ) ,
				'triggered' : false ,
				'transferred' : false ,
				'card_id' : card_id ( ) ,
				'note' : '判定无结果：闪电不造成伤害、不传下家，只弃置本张（A v1.9 2.10 / 3.4）' ,
			} )
			result = { 'ok' : true , 'triggered' : false , 'no_result' : true , 'transferred' : false }
			_finish_delayed_card ( 'delayed_trick_no_result' )
			done = true
			return StepStatus . DONE
		var suit := int ( judgment . get ( 'suit' , CardEnums . SUIT_NONE ) )
		var rank := int ( judgment . get ( 'rank' , CardEnums . RANK_NONE ) )
		var triggered : bool = suit == CardEnums . Suit . SPADE and rank >= 2 and rank <= 9
		if triggered :
			host . start_damage (
				-1 , target_seat_id ( ) , 3 , CardEnums . DamageAttribute . THUNDER ,
				&'shandian' , card_id ( )
			)
			result = { 'ok' : true , 'triggered' : true }
			_finish_delayed_card ( 'delayed_trick_resolved' )
		else :
			var next_seat : int = host . next_alive_seat ( target_seat_id ( ) )
			if next_seat < 0 :
				result = { 'ok' : false , 'error' : '闪电未触发但找不到下家存活角色' }
				done = true
				return StepStatus . ERROR
			var next_player : RefCounted = host . store . player ( next_seat )
			var move : RefCounted = host . zones . move_cards ( host . make_move_request (
				host . store . player ( target_seat_id ( ) ) . judgment_zone_id ,
				next_player . judgment_zone_id , [ card_id ( ) ] , &'shandian_transfer' ,
				{ 'seat_id' : target_seat_id ( ) , 'next_seat_id' : next_seat }
			) )
			if not move . ok :
				result = { 'ok' : false , 'error' : move . message }
				done = true
				return StepStatus . ERROR
			host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
				'seat_id' : target_seat_id ( ) ,
				'action' : 'shandian_transferred' ,
				'judged_suit' : suit ,
				'judged_rank' : rank ,
				'next_seat_id' : next_seat ,
				'card_id' : card_id ( ) ,
			} )
			result = { 'ok' : true , 'triggered' : false , 'next_seat_id' : next_seat }
		done = true
		return StepStatus . DONE
