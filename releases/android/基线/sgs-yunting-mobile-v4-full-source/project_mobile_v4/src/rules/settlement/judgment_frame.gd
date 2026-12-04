extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_REVEAL := 0
const STEP_TREASURE_CHOICE := 1
const STEP_EFFECTIVE := 2
const STEP_DISCARD := 3
const STEP_DONE := 4
const STATUS_RESULT := &'RESULT'
const STATUS_NO_RESULT := &'NO_RESULT'
const REASON_DECK_EXHAUSTED := &'DECK_EXHAUSTED'
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . JUDGMENT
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
	return 'JUDGMENT'
func step_name ( ) -> String :
	match step_cursor :
		STEP_REVEAL :
			return 'JUDGMENT_REVEAL'
		STEP_TREASURE_CHOICE :
			return 'JUDGMENT_TREASURE_CHOICE'
		STEP_EFFECTIVE :
			return 'JUDGMENT_EFFECTIVE'
		STEP_DISCARD :
			return 'JUDGMENT_DISCARD'
		_ :
			return 'JUDGMENT_DONE'
func judged_seat_id ( ) -> int :
	if target_seat_ids . is_empty ( ) :
		return int ( local . get ( 'judged_seat_id' , -1 ) )
	return int ( target_seat_ids [ 0 ] )
func judgment_result ( ) -> Dictionary :
	return {
		'status' : STATUS_NO_RESULT if bool ( local . get ( 'no_result' , false ) ) else STATUS_RESULT ,
		'reason' : String ( local . get ( 'no_result_reason' , '' ) ) ,
		'suit' : int ( local . get ( 'final_suit' , CardEnums . SUIT_NONE ) ) ,
		'rank' : int ( local . get ( 'final_rank' , CardEnums . RANK_NONE ) ) ,
		'final_card_id' : int ( local . get ( 'final_card_id' , -1 ) ) ,
		'original_card_id' : int ( local . get ( 'judgment_card_id' , -1 ) ) ,
		'judged_seat_id' : judged_seat_id ( ) ,
		'chose_suit_rank' : bool ( local . get ( 'chose_suit_rank' , false ) ) ,
		'natural' : bool ( local . get ( 'natural' , true ) ) ,
		'trick_card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
	}
func is_no_result ( ) -> bool :
	return bool ( local . get ( 'no_result' , false ) )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_REVEAL :
			return _step_reveal ( )
		STEP_TREASURE_CHOICE :
			return _step_treasure_choice ( )
		STEP_EFFECTIVE :
			return _step_effective ( )
		STEP_DISCARD :
			return _step_discard ( )
		_ :
			done = true
			result_code = &'judgment_done'
			var parent : RefCounted = host . stack . find ( int ( local . get ( 'longgong_result_parent' , -1 ) ) )
			if parent != null : parent . local [ 'judgment_result' ] = judgment_result ( )
			return StepResultScript . make_ok ( )
func _step_reveal ( ) -> RefCounted :
	var deck : RefCounted = host . store . zone ( host . zone_main_deck ( ) )
	if deck . size ( ) == 0 :
		var reshuffle : RefCounted = host . zones . reshuffle_discard_into_main_deck ( &'judgment' )
		if not reshuffle . ok :
			return StepResultScript . make_error ( reshuffle . error_code , reshuffle . message )
	deck = host . store . zone ( host . zone_main_deck ( ) )
	if deck . size ( ) == 0 :
		local [ 'no_result' ] = true
		local [ 'no_result_reason' ] = REASON_DECK_EXHAUSTED
		local [ 'judgment_card_id' ] = -1
		local [ 'final_card_id' ] = -1
		local [ 'natural' ] = false
		processing_card_ids = [ ]
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : judged_seat_id ( ) ,
			'action' : 'judgment_no_result' ,
			'status' : String ( STATUS_NO_RESULT ) ,
			'reason' : String ( REASON_DECK_EXHAUSTED ) ,
			'judged_seat_id' : judged_seat_id ( ) ,
			'initiator_frame_id' : frame_id ,
			'initiator_parent_frame_id' : parent_frame_id ,
			'reason_text' : str ( local . get ( 'reason' , '' ) ) ,
			'trick_card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
			'timing' : 'JUDGMENT_NO_RESULT' ,
			'note' : '主牌堆与弃牌堆同时为空：判定作废，不产生判定牌时机与任何依赖结果的效果（A v1.9 2.10）' ,
		} )
		step_cursor = STEP_DONE
		result_code = &'judgment_no_result'
		return StepResultScript . make_ok ( )
	var revealed : int = int ( deck . peek_top ( 1 ) [ 0 ] )
	var move : RefCounted = host . zones . move_cards ( host . make_move_request (
		host . zone_main_deck ( ) , host . zone_processing ( ) , [ revealed ] , &'judgment_reveal' ,
		{ 'seat_id' : judged_seat_id ( ) , 'reason' : str ( local . get ( 'reason' , '' ) ) }
	) )
	if not move . ok :
		return StepResultScript . make_error ( move . error_code , move . message )
	local [ 'judgment_card_id' ] = revealed
	local [ 'final_card_id' ] = revealed
	local [ 'natural' ] = true
	processing_card_ids = [ revealed ]
	var instance : RefCounted = host . store . card ( revealed )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : judged_seat_id ( ) ,
		'action' : 'judgment_revealed' ,
		'card_id' : revealed ,
		'definition_id' : String ( instance . definition_id ) if instance != null else '' ,
		'suit' : int ( instance . suit ) if instance != null else CardEnums . SUIT_NONE ,
		'rank' : int ( instance . rank ) if instance != null else CardEnums . RANK_NONE ,
		'natural' : true ,
		'reason' : str ( local . get ( 'reason' , '' ) ) ,
		'trick_card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
		'timing' : 'JUDGMENT_REVEALED' ,
	} )
	if instance != null and not instance . has_suit ( ) and not instance . has_rank ( ) :
		step_cursor = STEP_TREASURE_CHOICE
		return StepResultScript . make_ok ( )
	step_cursor = STEP_EFFECTIVE
	return StepResultScript . make_ok ( )
func replace_final_card ( replacement_card_id : int ) -> String :
	var instance : RefCounted = host . store . card ( replacement_card_id )
	if instance == null :
		return '改判用牌不存在：%d' % replacement_card_id
	if step_cursor != STEP_TREASURE_CHOICE and step_cursor != STEP_EFFECTIVE :
		return '当前判定步骤不接受改判：step=%d' % step_cursor
	var previous := int ( local . get ( 'final_card_id' , -1 ) )
	local [ 'final_card_id' ] = replacement_card_id
	local [ 'natural' ] = false
	processing_card_ids = [ replacement_card_id ]
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : judged_seat_id ( ) ,
		'action' : 'judgment_replaced' ,
		'previous_card_id' : previous ,
		'card_id' : replacement_card_id ,
		'reason' : str ( local . get ( 'reason' , '' ) ) ,
		'timing' : 'BEFORE_JUDGMENT_EFFECTIVE' ,
	} )
	if not instance . has_suit ( ) and not instance . has_rank ( ) :
		step_cursor = STEP_TREASURE_CHOICE
	else :
		step_cursor = STEP_EFFECTIVE
	return ''
func _step_treasure_choice ( ) -> RefCounted :
	var judged := judged_seat_id ( )
	var need_rank : bool = bool ( local . get ( 'need_rank' , false ) )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = F2Enums . ChoiceKind . JUDGMENT_CHOICE
	request . seat_id = judged
	request . options = _suit_options ( )
	request . min_count = 1
	request . max_count = 1
	request . can_pass = false
	request . context = {
		'reason' : 'treasure_judgment_choice' ,
		'judged_seat_id' : judged ,
		'final_card_id' : int ( local . get ( 'final_card_id' , -1 ) ) ,
		'need_rank' : need_rank ,
		'rank_min' : CardEnums . RANK_MIN ,
		'rank_max' : CardEnums . RANK_MAX ,
		'note' : '宝物牌无花色无点数；花色与点数由判定对象一次性选定，只用于本次判定（A 3.6.6）' ,
		'trick_card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
	}
	host . publish_request ( self , request )
	step_cursor = STEP_EFFECTIVE
	return StepResultScript . make_input ( request )
func _suit_options ( ) -> Array :
	return [ 'spade' , 'heart' , 'club' , 'diamond' ]
func _apply_treasure_choice ( decision : Dictionary ) -> String :
	var option := str ( decision . get ( 'option' , '' ) )
	var suit := _suit_from_token ( option )
	if suit == CardEnums . SUIT_NONE :
		return '宝物判定的花色非法：%s' % option
	local [ 'final_suit' ] = suit
	local [ 'chose_suit_rank' ] = true
	var need_rank : bool = bool ( local . get ( 'need_rank' , false ) )
	if need_rank :
		var rank := int ( decision . get ( 'rank' , CardEnums . RANK_NONE ) )
		if not CardEnums . is_valid_rank ( rank ) :
			return '宝物判定需要点数（1..13），收到非法点数：%d' % rank
		local [ 'final_rank' ] = rank
	else :
		local [ 'final_rank' ] = CardEnums . RANK_NONE
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : judged_seat_id ( ) ,
		'action' : 'treasure_judgment_chosen' ,
		'final_card_id' : int ( local . get ( 'final_card_id' , -1 ) ) ,
		'suit' : suit ,
		'rank' : int ( local . get ( 'final_rank' , CardEnums . RANK_NONE ) ) ,
		'need_rank' : need_rank ,
		'timing' : 'JUDGMENT_CHOICE' ,
	} )
	return ''
func _suit_from_token ( token : String ) -> int :
	match token :
		'spade' :
			return CardEnums . Suit . SPADE
		'heart' :
			return CardEnums . Suit . HEART
		'club' :
			return CardEnums . Suit . CLUB
		'diamond' :
			return CardEnums . Suit . DIAMOND
		_ :
			return CardEnums . SUIT_NONE
func _step_effective ( ) -> RefCounted :
	var final_card_id := int ( local . get ( 'final_card_id' , -1 ) )
	var instance : RefCounted = host . store . card ( final_card_id )
	if instance == null :
		return StepResultScript . make_error ( &'NO_JUDGMENT_CARD' , '最终判定牌不存在：%d' % final_card_id )
	if bool ( local . get ( 'chose_suit_rank' , false ) ) :
		pass
	else :
		local [ 'final_suit' ] = int ( instance . suit )
		local [ 'final_rank' ] = int ( instance . rank )
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : judged_seat_id ( ) ,
		'action' : 'judgment_effective' ,
		'card_id' : final_card_id ,
		'definition_id' : String ( instance . definition_id ) ,
		'suit' : int ( local . get ( 'final_suit' , CardEnums . SUIT_NONE ) ) ,
		'rank' : int ( local . get ( 'final_rank' , CardEnums . RANK_NONE ) ) ,
		'chose_suit_rank' : bool ( local . get ( 'chose_suit_rank' , false ) ) ,
		'natural' : bool ( local . get ( 'natural' , true ) ) ,
		'reason' : str ( local . get ( 'reason' , '' ) ) ,
		'trick_card_id' : int ( local . get ( 'card_id' , -1 ) ) ,
		'timing' : 'AFTER_JUDGMENT_EFFECTIVE' ,
	} )
	step_cursor = STEP_DISCARD
	return StepResultScript . make_ok ( )
func _step_discard ( ) -> RefCounted :
	var final_card_id := int ( local . get ( 'final_card_id' , -1 ) )
	var instance : RefCounted = host . store . card ( final_card_id )
	if instance != null and instance . current_zone_id == host . zone_processing ( ) :
		var move : RefCounted = host . zones . move_cards ( host . make_move_request (
			host . zone_processing ( ) , host . zone_discard_pile ( ) , [ final_card_id ] ,
			&'judgment_finished' ,
			{ 'seat_id' : judged_seat_id ( ) , 'reason' : str ( local . get ( 'reason' , '' ) ) }
		) )
		if not move . ok :
			return StepResultScript . make_error ( move . error_code , move . message )
	var original_card_id := int ( local . get ( 'judgment_card_id' , -1 ) )
	if original_card_id >= 0 and original_card_id != final_card_id :
		var original : RefCounted = host . store . card ( original_card_id )
		if original != null and original . current_zone_id == host . zone_processing ( ) :
			host . send_to_discard ( [ original_card_id ] , &'judgment_replaced_finished' , {
				'seat_id' : judged_seat_id ( ) ,
			} )
	step_cursor = STEP_DONE
	return StepResultScript . make_ok ( )
func handle_decision ( decision_input : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	if step_cursor != STEP_EFFECTIVE :
		return StepResultScript . make_error (
			&'FRAME_REJECTS_DECISION' , '判定帧当前步骤不接受答复：step=%d' % step_cursor
		)
	var problem : String = _apply_treasure_choice ( decision_input )
	if problem != '' :
		return StepResultScript . make_error ( &'JUDGMENT_CHOICE_REJECTED' , problem )
	return StepResultScript . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'treasure_choice_decision' )
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'judged_seat_id' : judged_seat_id ( ) ,
		'judgment_card_id' : int ( local . get ( 'judgment_card_id' , -1 ) ) ,
		'final_card_id' : int ( local . get ( 'final_card_id' , -1 ) ) ,
		'final_suit' : int ( local . get ( 'final_suit' , CardEnums . SUIT_NONE ) ) ,
		'final_rank' : int ( local . get ( 'final_rank' , CardEnums . RANK_NONE ) ) ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
