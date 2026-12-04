extends RefCounted
const MAIN_DECK := &'zone:main_deck'
const DISCARD_PILE := &'zone:discard_pile'
const PROCESSING := &'zone:processing'
static func out_of_game ( source_id : StringName ) -> StringName :
	return StringName ( 'zone:out_of_game:%s' % String ( source_id ) )
static func equipment ( seat_id : int ) -> StringName :
	return StringName ( 'zone:equipment:%d' % seat_id )
static func hand ( seat_id : int ) -> StringName :
	return StringName ( 'zone:hand:%d' % seat_id )
static func treasure ( seat_id : int ) -> StringName :
	return StringName ( 'zone:treasure:%d' % seat_id )
static func judgment ( seat_id : int ) -> StringName :
	return StringName ( 'zone:judgment:%d' % seat_id )
static func character_zone_ids ( seat_id : int ) -> Array :
	return [ hand ( seat_id ) , equipment ( seat_id ) , treasure ( seat_id ) , judgment ( seat_id ) ]
static func fixed_zone_ids ( ) -> Array :
	return [ MAIN_DECK , DISCARD_PILE , PROCESSING ]
