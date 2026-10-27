extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const CardEnums = preload ( 'res://src/data/card_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const RESULT_WIN := &'WIN'
const RESULT_NOT_WIN := &'NOT_WIN'
const STEP_START := 0
const STEP_ASK := 1
const STEP_RESOLVE := 2
const STEP_REVEAL := 3
const STEP_DISCARD := 4
const STEP_DONE := 5
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . PIN_DIAN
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
func kind_token ( ) -> String :
	return 'PIN_DIAN'
func step_name ( ) -> String :
	match step_cursor :
		STEP_START :
			return 'PIN_DIAN_START'
		STEP_ASK :
			return 'PIN_DIAN_ASK_SUBMIT'
		STEP_RESOLVE :
			return 'PIN_DIAN_RESOLVE_SUBMIT'
		STEP_REVEAL :
			return 'PIN_DIAN_REVEAL'
		STEP_DISCARD :
			return 'PIN_DIAN_DISCARD'
		_ :
			return 'PIN_DIAN_DONE'
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_START :
			return _step_start ( )
		STEP_ASK :
			return _step_ask ( )
		STEP_RESOLVE :
			return _step_resolve ( )
		STEP_REVEAL :
			return _step_reveal ( )
		STEP_DISCARD :
			return _step_discard ( )
		_ :
			done = true
			result_code = &'pin_dian_done'
			return StepResultScript . make_ok ( )
func _step_start ( ) -> RefCounted :
	var participants : Array = [ ]
	var initiator := int ( local . get ( 'initiator_seat_id' , source_seat_id ) )
	participants . append ( initiator )
	var turn_seat := initiator
	if host . state . turn != null :
		var current_turn_seat := int ( host . state . turn . turn_seat_id )
		if current_turn_seat >= 0 :
			turn_seat = current_turn_seat
	var requested : Array = local . get ( 'participants' , [ ] )
	var others : Array = [ ]
	for seat_id in host . seat_ring_counter_clockwise ( turn_seat ) :
		var value := int ( seat_id )
		if value == initiator :
			continue
		if requested . has ( value ) or requested . is_empty ( ) :
			if not others . has ( value ) :
				others . append ( value )
	if not requested . is_empty ( ) :
		for value in requested :
			var seat_value := int ( value )
			if seat_value != initiator and not others . has ( seat_value ) :
				others . append ( seat_value )
	participants . append_array ( others )
	local [ 'participant_order' ] = participants
	local [ 'submit_cursor' ] = 0
	local [ 'submitted' ] = { }
	local [ 'private_cards' ] = { }
	local [ 'revealed' ] = false
	local [ 'results' ] = { }
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : initiator ,
		'action' : 'pin_dian_start' ,
		'participants' : participants ,
		'reason' : str ( local . get ( 'reason' , '' ) ) ,
		'initiator_seat_id' : initiator ,
		'turn_seat_id' : turn_seat ,
	} )
	step_cursor = STEP_ASK
	return StepResultScript . make_ok ( )
func _step_ask ( ) -> RefCounted :
	var order : Array = local . get ( 'participant_order' , [ ] )
	var cursor := int ( local . get ( 'submit_cursor' , 0 ) )
	while cursor < order . size ( ) :
		var seat_id := int ( order [ cursor ] )
		var player : RefCounted = host . store . player ( seat_id )
		if player == null or not player . alive :
			local [ 'submit_cursor' ] = cursor + 1
			cursor += 1
			continue
		if ( local . get ( 'submitted' , { } ) as Dictionary ) . has ( seat_id ) :
			local [ 'submit_cursor' ] = cursor + 1
			cursor += 1
			continue
		var candidates : Array = host . zones . cards_in ( player . hand_zone_id )
		if candidates . is_empty ( ) :
			local [ 'submit_cursor' ] = cursor + 1
			cursor += 1
			continue
		local [ 'current_submitter_seat_id' ] = seat_id
		var request : RefCounted = host . make_choice_for_frame ( self )
		request . kind = F2Enums . ChoiceKind . CHOOSE_CARDS
		request . seat_id = seat_id
		request . card_candidates = candidates
		request . min_count = 1
		request . max_count = 1
		request . can_pass = false
		request . context = {
			'reason' : 'pin_dian_submit' ,
			'participants' : Array ( order ) ,
			'submitted_count' : ( local . get ( 'submitted' , { } ) as Dictionary ) . size ( ) ,
			'note' : '面朝下提交：全部提交前不得揭示实体 ID、牌名、花色、点数或宝物类型（B v1.2 14.6）' ,
		}
		host . publish_request ( self , request )
		local [ 'ask_seq' ] = int ( request . seq )
		host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
			'seat_id' : seat_id ,
			'action' : 'pin_dian_ask_submit' ,
			'submitted_count' : ( local . get ( 'submitted' , { } ) as Dictionary ) . size ( ) ,
			'participant_count' : order . size ( ) ,
		} )
		step_cursor = STEP_RESOLVE
		return StepResultScript . make_input ( request )
	local [ 'submit_cursor' ] = cursor
	step_cursor = STEP_REVEAL
	return StepResultScript . make_ok ( )
func _step_resolve ( ) -> RefCounted :
	var seat_id := int ( local . get ( 'current_submitter_seat_id' , -1 ) )
	var decision : Dictionary = local . get ( 'decision' , { } )
	local . erase ( 'decision' )
	var card_ids : Array = decision . get ( 'card_ids' , [ ] )
	if card_ids . is_empty ( ) :
		local [ 'submit_cursor' ] = int ( local . get ( 'submit_cursor' , 0 ) ) + 1
		step_cursor = STEP_ASK
		return StepResultScript . make_ok ( )
	var card_id := int ( card_ids [ 0 ] )
	var player : RefCounted = host . store . player ( seat_id )
	if player == null or not host . zones . cards_in ( player . hand_zone_id ) . has ( card_id ) :
		host . log_event ( EventJournalScript . EVENT_ACTION_REJECTED , {
			'seat_id' : seat_id ,
			'reason' : '拼点提交的牌不在本人手牌区' ,
			'error_code' : 'PIN_DIAN_SUBMIT_REJECTED' ,
		} )
		step_cursor = STEP_ASK
		return StepResultScript . make_ok ( )
	var move : RefCounted = host . zones . move_cards ( host . make_masked_move_request (
		player . hand_zone_id , host . zone_processing ( ) , [ card_id ] , &'pin_dian_submit' ,
		{
			'seat_id' : seat_id ,
			'frame_id' : frame_id ,
			'face_down' : true ,
			'projection' : 'private_until_all_submitted' ,
		}
	) )
	if not move . ok :
		step_cursor = STEP_ASK
		return StepResultScript . make_ok ( )
	var submitted : Dictionary = local . get ( 'submitted' , { } )
	submitted [ seat_id ] = card_id
	local [ 'submitted' ] = submitted
	var private_cards : Dictionary = local . get ( 'private_cards' , { } )
	private_cards [ seat_id ] = card_id
	local [ 'private_cards' ] = private_cards
	processing_card_ids . append ( card_id )
	local [ 'submit_cursor' ] = int ( local . get ( 'submit_cursor' , 0 ) ) + 1
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : seat_id ,
		'action' : 'pin_dian_submitted' ,
		'submitted_count' : submitted . size ( ) ,
		'participant_count' : ( local . get ( 'participant_order' , [ ] ) as Array ) . size ( ) ,
		'projection' : 'only_submitted_state_and_count_visible' ,
	} )
	step_cursor = STEP_ASK
	return StepResultScript . make_ok ( )
func _step_reveal ( ) -> RefCounted :
	if bool ( local . get ( 'revealed' , false ) ) :
		step_cursor = STEP_DISCARD
		return StepResultScript . make_ok ( )
	var private_cards : Dictionary = local . get ( 'private_cards' , { } )
	var order : Array = local . get ( 'participant_order' , [ ] )
	var revealed : Array = [ ]
	var treasure_seats : Array = [ ]
	var ranks : Dictionary = { }
	for seat_id in order :
		var value := int ( seat_id )
		if not private_cards . has ( value ) :
			continue
		var card_id := int ( private_cards [ value ] )
		var instance : RefCounted = host . store . card ( card_id )
		if instance == null :
			continue
		var is_treasure : bool = not instance . has_rank ( )
		var entry := {
			'seat_id' : value ,
			'card_id' : card_id ,
			'definition_id' : String ( instance . definition_id ) ,
			'is_treasure' : is_treasure ,
			'suit' : int ( instance . suit ) ,
			'rank' : int ( instance . rank ) ,
		}
		revealed . append ( entry )
		if is_treasure :
			treasure_seats . append ( value )
		else :
			ranks [ value ] = int ( instance . rank )
	var results : Dictionary = { }
	var submitters : Array = [ ]
	for seat_id in order :
		if private_cards . has ( int ( seat_id ) ) :
			submitters . append ( int ( seat_id ) )
	if treasure_seats . size ( ) >= 2 :
		for seat_id in submitters :
			results [ int ( seat_id ) ] = String ( RESULT_NOT_WIN )
		local [ 'result_reason' ] = 'two_or_more_treasures'
	elif treasure_seats . size ( ) == 1 :
		for seat_id in submitters :
			results [ int ( seat_id ) ] = String ( RESULT_NOT_WIN )
		results [ int ( treasure_seats [ 0 ] ) ] = String ( RESULT_WIN )
		local [ 'result_reason' ] = 'single_treasure'
	else :
		var max_rank := -1
		for seat_id in ranks . keys ( ) :
			max_rank = maxi ( max_rank , int ( ranks [ seat_id ] ) )
		var winners : Array = [ ]
		if max_rank >= 0 :
			for seat_id in ranks . keys ( ) :
				if int ( ranks [ seat_id ] ) == max_rank :
					winners . append ( int ( seat_id ) )
		for seat_id in submitters :
			var value := int ( seat_id )
			results [ value ] = String ( RESULT_WIN ) if winners . size ( ) == 1 and winners . has ( value ) else String ( RESULT_NOT_WIN )
		local [ 'result_reason' ] = 'rank_compare'
	local [ 'revealed' ] = true
	local [ 'reveal_entries' ] = revealed
	local [ 'results' ] = results
	host . log_event ( EventJournalScript . EVENT_PHASE_ACTION , {
		'seat_id' : int ( local . get ( 'initiator_seat_id' , source_seat_id ) ) ,
		'action' : 'pin_dian_reveal' ,
		'revealed' : revealed ,
		'results' : results . duplicate ( true ) ,
		'result_reason' : str ( local . get ( 'result_reason' , '' ) ) ,
		'reveal_count' : 1 ,
	} )
	step_cursor = STEP_DISCARD
	return StepResultScript . make_ok ( )
func _step_discard ( ) -> RefCounted :
	var to_discard : Array = [ ]
	for card_id in processing_card_ids :
		var instance : RefCounted = host . store . card ( int ( card_id ) )
		if instance != null and instance . current_zone_id == host . zone_processing ( ) :
			to_discard . append ( int ( card_id ) )
	if not to_discard . is_empty ( ) :
		var discard : RefCounted = host . send_to_discard ( to_discard , &'pin_dian_finished' , {
			'initiator_seat_id' : int ( local . get ( 'initiator_seat_id' , source_seat_id ) ) ,
		} )
		if not discard . ok :
			return StepResultScript . make_error ( discard . error_code , discard . message )
	step_cursor = STEP_DONE
	return StepResultScript . make_ok ( )
func results ( ) -> Dictionary :
	return ( local . get ( 'results' , { } ) as Dictionary ) . duplicate ( true )
func is_winner ( seat_id : int ) -> bool :
	return str ( ( local . get ( 'results' , { } ) as Dictionary ) . get ( seat_id , '' ) ) == String ( RESULT_WIN )
func result_reason ( ) -> String :
	return str ( local . get ( 'result_reason' , '' ) )
func public_state ( p_observer_seat_id : int = -1 ) -> Dictionary :
	var submitted : Dictionary = local . get ( 'submitted' , { } )
	var revealed : bool = bool ( local . get ( 'revealed' , false ) )
	var submitters : Array = [ ]
	for seat_id in submitted . keys ( ) :
		submitters . append ( int ( seat_id ) )
	submitters . sort ( )
	var result := {
		'frame_id' : frame_id ,
		'participants' : Array ( local . get ( 'participant_order' , [ ] ) ) ,
		'submitted_seat_ids' : submitters ,
		'submitted_count' : submitters . size ( ) ,
		'revealed' : revealed ,
	}
	if revealed :
		result [ 'reveal_entries' ] = ( local . get ( 'reveal_entries' , [ ] ) as Array ) . duplicate ( true )
		result [ 'results' ] = results ( )
	else :
		result [ 'reveal_entries' ] = [ ]
		result [ 'results' ] = [ ]
		if p_observer_seat_id >= 0 and submitted . has ( p_observer_seat_id ) :
			result [ 'own_submitted_card_id' ] = int ( submitted [ p_observer_seat_id ] )
	return result
func handle_decision ( decision_input : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var incoming_seq : int = int ( decision_input . get ( 'request_seq' , -1 ) )
	var current_seq : int = int ( local . get ( 'ask_seq' , -2 ) )
	if incoming_seq != current_seq :
		return StepResultScript . make_ok ( )
	local [ 'decision' ] = decision_input . duplicate ( true )
	return StepResultScript . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
	if step_cursor == STEP_RESOLVE :
		step_cursor = STEP_ASK
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'initiator_seat_id' : int ( local . get ( 'initiator_seat_id' , source_seat_id ) ) ,
		'participant_order' : Array ( local . get ( 'participant_order' , [ ] ) ) ,
		'submit_cursor' : int ( local . get ( 'submit_cursor' , 0 ) ) ,
		'submitted_seat_ids' : ( local . get ( 'submitted' , { } ) as Dictionary ) . keys ( ) ,
		'revealed' : bool ( local . get ( 'revealed' , false ) ) ,
		'results' : results ( ) ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
