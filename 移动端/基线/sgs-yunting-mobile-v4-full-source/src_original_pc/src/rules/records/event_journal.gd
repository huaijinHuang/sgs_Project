extends RefCounted
const EVENT_SESSION_CREATED := &'SESSION_CREATED'
const EVENT_ZONE_MOVE := &'ZONE_MOVE'
const EVENT_CARDS_DRAWN := &'CARDS_DRAWN'
const EVENT_DRAW_EMPTY := &'DRAW_EMPTY'
const EVENT_SHUFFLE := &'SHUFFLE'
const EVENT_SESSION_STARTED := &'SESSION_STARTED'
const EVENT_TURN_STARTED := &'TURN_STARTED'
const EVENT_TURN_ENDED := &'TURN_ENDED'
const EVENT_PHASE_STARTED := &'PHASE_STARTED'
const EVENT_PHASE_ENDED := &'PHASE_ENDED'
const EVENT_PHASE_ACTION := &'PHASE_ACTION'
const EVENT_ON_DRAW := &'ON_DRAW'
const EVENT_FRAME_PUSHED := &'FRAME_PUSHED'
const EVENT_FRAME_POPPED := &'FRAME_POPPED'
const EVENT_CARD_USED := &'CARD_USED'
const EVENT_CARD_USE_FINISHED := &'CARD_USE_FINISHED'
const EVENT_CARD_RESPONDED := &'CARD_RESPONDED'
const EVENT_SLASH_STARTED := &'SLASH_STARTED'
const EVENT_SLASH_DECLINED := &'SLASH_DECLINED'
const EVENT_SLASH_DODGED := &'SLASH_DODGED'
const EVENT_CHOICE_REQUESTED := &'CHOICE_REQUESTED'
const EVENT_DECISION_ACCEPTED := &'DECISION_ACCEPTED'
const EVENT_REQUEST_OVERTAKEN := &'REQUEST_OVERTAKEN'
const EVENT_DAMAGE_STARTED := &'DAMAGE_STARTED'
const EVENT_DAMAGE_APPLIED := &'DAMAGE_APPLIED'
const EVENT_DAMAGE_TIMING := &'DAMAGE_TIMING'
const EVENT_HEALTH_RECOVERED := &'HEALTH_RECOVERED'
const EVENT_DYING_STARTED := &'DYING_STARTED'
const EVENT_DYING_ASK := &'DYING_ASK'
const EVENT_DYING_RESCUED := &'DYING_RESCUED'
const EVENT_DYING_FAILED := &'DYING_FAILED'
const EVENT_RESCUE_DECLINED := &'RESCUE_DECLINED'
const EVENT_CHARACTER_DIED := &'CHARACTER_DIED'
const EVENT_ON_DEATH := &'ON_DEATH'
const EVENT_IDENTITY_REVEALED := &'IDENTITY_REVEALED'
const EVENT_DEATH_REWARD := &'DEATH_REWARD'
const EVENT_DEATH_DISCARD := &'DEATH_DISCARD'
const EVENT_HAND_DISCARDED := &'HAND_DISCARDED'
const EVENT_GAME_FINISHED := &'GAME_FINISHED'
const EVENT_VICTORY_CHECK := &'VICTORY_CHECK'
const EVENT_ACTION_REJECTED := &'ACTION_REJECTED'
var events : Array = [ ]
func append ( event_type : StringName , payload : Dictionary ) -> Dictionary :
	var record := { 'seq' : events . size ( ) + 1 , 'type' : String ( event_type ) }
	for key in payload . keys ( ) :
		record [ key ] = payload [ key ]
	events . append ( record )
	return record
func size ( ) -> int :
	return events . size ( )
func last ( ) -> Dictionary :
	if events . is_empty ( ) :
		return { }
	return events [ events . size ( ) - 1 ]
func by_type ( event_type : StringName ) -> Array :
	var result : Array = [ ]
	for record in events :
		if str ( record . get ( 'type' , '' ) ) == String ( event_type ) :
			result . append ( record )
	return result
func clear ( ) -> void :
	events = [ ]
func to_lines ( ) -> PackedStringArray :
	var lines := PackedStringArray ( )
	for record in events :
		var keys : Array = [ ]
		for key in record . keys ( ) :
			if String ( key ) != 'seq' and String ( key ) != 'type' :
				keys . append ( String ( key ) )
		keys . sort ( )
		var parts := PackedStringArray ( )
		for key in keys :
			parts . append ( '%s=%s' % [ key , _stable_text ( record [ key ] ) ] )
		lines . append ( '%d %s %s' % [ int ( record [ 'seq' ] ) , str ( record [ 'type' ] ) , ' ' . join ( parts ) ] )
	return lines
static func _stable_text ( value : Variant ) -> String :
	if value is Dictionary or value is Array :
		return JSON . stringify ( value , '' , true , true )
	return str ( value )
