extends RefCounted
const Canonical = preload ( 'res://src/rules/records/canonical_codec.gd' )
const POLICY_ID := 'uniform-visible'
const POLICY_VERSION := '1'
var decisions : int = 0
class TicketReader extends RefCounted :
	var tickets : Array = [ ]
	var cursor : int = 0
	var needed : Dictionary = { }
	var error : String = ''
	func draw ( low : int , high : int ) -> int :
		if high < low :
			error = 'EMPTY_RANDOM_RANGE'
			return low
		if not needed . is_empty ( ) or error != '' : return low
		if cursor == tickets . size ( ) :
			needed = { 'low' : low , 'high' : high }
			return low
		var row : Variant = tickets [ cursor ]
		cursor += 1
		if not row is Dictionary or not row . get ( 'low' ) is int or not row . get ( 'high' ) is int or not row . get ( 'value' ) is int :
			error = 'INVALID_RANDOM_TICKET'
			return low
		if row . low != low or row . high != high or row . value < low or row . value > high :
			error = 'INVALID_RANDOM_TICKET'
			return low
		return row . value
func choose ( observation : Dictionary , request : Dictionary , tickets : Array = [ ] ) -> Dictionary :
	if not observation . get ( 'ok' , false ) or not request . get ( 'candidates_visible' , false ) : return _fail ( 'NOT_OWN_REQUEST' )
	var sampler := TicketReader . new ( )
	sampler . tickets = tickets
	var kind := str ( request . get ( 'kind_token' , '' ) )
	var payload := { 'kind' : kind }
	match kind :
		'CHOOSE_ACTION' :
			var actions := stable ( request . get ( 'actions' , [ ] ) )
			if actions . is_empty ( ) : return _fail ( 'EMPTY_ACTIONS' )
			var action : Dictionary = actions [ sampler . draw ( 0 , actions . size ( ) - 1 ) ]
			payload [ 'action_kind' ] = action . get ( 'name' , '' )
			for key in [ 'card_id' , 'targets' , 'effect_scope_id' , 'forced_slash_target_seat_id' ] :
				if action . has ( key ) : payload [ key ] = action [ key ]
			if payload . action_kind == 'use_vision_slash' :
				var hand := stable ( observation . get ( 'own_hand_card_ids' , [ ] ) )
				if hand . size ( ) < 2 : return _fail ( 'VISION_COST_MISSING' )
				payload [ 'card_ids' ] = subset ( hand , 2 , sampler )
		'CHOOSE_CARDS' , 'CHOOSE_TARGETS' :
			var cards : bool = kind == 'CHOOSE_CARDS'
			var candidates := stable ( request . get ( 'card_candidates' if cards else 'target_candidates' , [ ] ) )
			var minimum := int ( request . get ( 'min_count' if cards else 'min_targets' , 0 ) )
			var maximum := int ( request . get ( 'max_count' if cards else 'max_targets' , 0 ) )
			maximum = candidates . size ( ) if maximum < 0 else mini ( maximum , candidates . size ( ) )
			var branches : Array = [ ]
			if minimum >= 0 :
				for count in range ( minimum , maximum + 1 ) : branches . append ( count )
			if cards and request . get ( 'can_pass' , false ) : branches . append ( -1 )
			if branches . is_empty ( ) : return _fail ( 'NO_LEGAL_SELECTION' )
			var count : int = branches [ sampler . draw ( 0 , branches . size ( ) - 1 ) ]
			if count == -1 : payload [ 'pass' ] = true
			else : payload [ 'card_ids' if cards else 'targets' ] = subset ( candidates , count , sampler )
		'CHOOSE_OPTION' , 'CONFIRM_SKILL' , 'JUDGMENT_CHOICE' :
			var options := stable ( request . get ( 'options' , [ ] ) )
			var branches : Array = options . duplicate ( )
			if branches . is_empty ( ) : return _fail ( 'NO_LEGAL_OPTIONS' )
			var option : Variant = branches [ sampler . draw ( 0 , branches . size ( ) - 1 ) ]
			if option == null : payload [ 'pass' ] = true
			else :
				payload [ 'option' ] = option
				if kind == 'JUDGMENT_CHOICE' and request . get ( 'context' , { } ) . get ( 'need_rank' , false ) :
					payload [ 'rank' ] = sampler . draw ( int ( request . context . get ( 'rank_min' , 1 ) ) , int ( request . context . get ( 'rank_max' , 13 ) ) )
		_ : return _fail ( 'UNKNOWN_REQUEST:' + kind )
	if sampler . error != '' : return _fail ( sampler . error )
	if not sampler . needed . is_empty ( ) : return { 'ok' : true , 'needs_random' : sampler . needed }
	if sampler . cursor != tickets . size ( ) : return _fail ( 'UNUSED_RANDOM_TICKETS' )
	decisions += 1
	return { 'ok' : true , 'payload' : payload }
static func stable ( values : Array ) -> Array :
	var unique := { }
	for value in values : unique [ JSON . stringify ( Canonical . encode ( value ) ) ] = value
	var keys : Array = unique . keys ( )
	keys . sort ( )
	var result : Array = [ ]
	for key in keys : result . append ( unique [ key ] )
	return result
static func subset ( values : Array , count : int , sampler : TicketReader ) -> Array :
	var working := values . duplicate ( )
	for index in range ( count ) :
		var picked := sampler . draw ( index , working . size ( ) - 1 )
		var old : Variant = working [ index ]
		working [ index ] = working [ picked ]
		working [ picked ] = old
	var result := working . slice ( 0 , count )
	result . sort ( )
	return result
func snapshot ( ) -> Dictionary :
	return { 'type' : 'ai' , 'policy_id' : POLICY_ID , 'policy_version' : POLICY_VERSION , 'decisions' : decisions }
func restore ( data : Dictionary ) -> bool :
	if data . get ( 'policy_id' ) != POLICY_ID or data . get ( 'policy_version' ) != POLICY_VERSION or not data . get ( 'decisions' ) is int or data . decisions < 0 : return false
	decisions = data . decisions
	return true
static func _fail ( error : String ) -> Dictionary :
	return { 'ok' : false , 'error' : error }
