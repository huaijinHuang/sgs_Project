extends RefCounted
const POLICY_ID := 'baseline-visible'
const POLICY_VERSION := '1'
var decisions : int = 0
func choose ( observation : Dictionary , request : Dictionary ) -> Dictionary :
	if not observation . get ( 'ok' , false ) or not request . get ( 'candidates_visible' , false ) : return { 'ok' : false , 'error' : 'NOT_OWN_REQUEST' }
	var kind := str ( request . get ( 'kind_token' , '' ) )
	var payload := { 'kind' : kind }
	match kind :
		'CHOOSE_ACTION' :
			var actions : Array = request . get ( 'actions' , [ ] ) . duplicate ( true )
			actions . sort_custom ( func ( a : Dictionary , b : Dictionary ) -> bool : return _action_key ( a ) < _action_key ( b ) )
			if actions . is_empty ( ) : return { 'ok' : false , 'error' : 'EMPTY_ACTIONS' }
			var action : Dictionary = actions [ 0 ]
			payload [ 'action_kind' ] = action . get ( 'name' , '' )
			for key in [ 'card_id' , 'targets' , 'effect_scope_id' , 'forced_slash_target_seat_id' ] :
				if action . has ( key ) : payload [ key ] = action [ key ]
			if payload . action_kind == 'use_vision_slash' :
				var hand : Array = observation . get ( 'own_hand_card_ids' , [ ] ) . duplicate ( )
				hand . sort ( )
				if hand . size ( ) < 2 : return { 'ok' : false , 'error' : 'VISION_COST_MISSING' }
				payload [ 'card_ids' ] = hand . slice ( 0 , 2 )
		'CHOOSE_CARDS' :
			var cards : Array = request . get ( 'card_candidates' , [ ] ) . duplicate ( )
			cards . sort ( )
			var minimum := int ( request . get ( 'min_count' , 0 ) )
			var maximum := int ( request . get ( 'max_count' , 0 ) )
			if cards . size ( ) < minimum :
				if request . get ( 'can_pass' , false ) : payload [ 'pass' ] = true
				else : return { 'ok' : false , 'error' : 'NO_LEGAL_CARDS' }
			else :
				var count := mini ( maximum , maxi ( minimum , 1 ) ) if maximum > 0 else 0
				payload [ 'card_ids' ] = cards . slice ( 0 , count )
		'CHOOSE_TARGETS' :
			var targets : Array = request . get ( 'target_candidates' , [ ] ) . duplicate ( )
			targets . sort ( )
			var minimum := int ( request . get ( 'min_targets' , 0 ) )
			if targets . size ( ) < minimum : return { 'ok' : false , 'error' : 'NO_LEGAL_TARGETS' }
			payload [ 'targets' ] = targets . slice ( 0 , minimum )
		'CHOOSE_OPTION' , 'CONFIRM_SKILL' , 'JUDGMENT_CHOICE' :
			var options : Array = request . get ( 'options' , [ ] ) . duplicate ( )
			options . sort ( )
			if options . is_empty ( ) :
				if request . get ( 'can_pass' , false ) : payload [ 'pass' ] = true
				else : return { 'ok' : false , 'error' : 'NO_LEGAL_OPTIONS' }
			else : payload [ 'option' ] = options [ 0 ]
			if kind == 'JUDGMENT_CHOICE' : payload [ 'rank' ] = 1
		_ : return { 'ok' : false , 'error' : 'UNKNOWN_REQUEST:' + kind }
	decisions += 1
	return { 'ok' : true , 'payload' : payload }
static func _action_key ( action : Dictionary ) -> String :
	var priority := 9 if action . get ( 'name' ) == 'pass' else 1
	if action . get ( 'definition_id' ) in [ 'tao' , 'wuzhongshengyou' ] : priority = 0
	return '%d:%06d:%s:%s' % [ priority , int ( action . get ( 'card_id' , -1 ) ) , str ( action . get ( 'name' , '' ) ) , str ( action . get ( 'targets' , [ ] ) ) ]
func snapshot ( ) -> Dictionary :
	return { 'type' : 'ai' , 'policy_id' : POLICY_ID , 'policy_version' : POLICY_VERSION , 'decisions' : decisions }
func restore ( data : Dictionary ) -> bool :
	if data . get ( 'policy_id' ) != POLICY_ID or data . get ( 'policy_version' ) != POLICY_VERSION or not data . get ( 'decisions' ) is int or int ( data . decisions ) < 0 : return false
	decisions = data . decisions
	return true
