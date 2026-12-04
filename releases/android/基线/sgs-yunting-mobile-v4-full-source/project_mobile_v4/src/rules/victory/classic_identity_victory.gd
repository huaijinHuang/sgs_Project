extends RefCounted
const CAMP_REBEL := &'camp_rebel'
const CAMP_SPY := &'camp_spy'
const REASON_TEXT_CONTINUE := '游戏继续'
const REASON_TEXT_LORD_WIN := '主公阵营胜'
const REASON_TEXT_SPY_WIN := '内奸阵营胜'
const REASON_TEXT_REBEL_WIN := '反贼阵营胜'
var strategy_id : StringName = &'classic_identity'
var mode : RefCounted = null
func setup ( p_mode : RefCounted ) -> void :
	mode = p_mode
func evaluate ( p_alive_seats : Array , p_identity_of_seat : Dictionary ) -> Dictionary :
	var revealed : Array = _revealed_identities ( p_identity_of_seat )
	if mode == null :
		return _not_finished ( revealed )
	var alive_seats : Array = [ ]
	for seat in p_alive_seats :
		alive_seats . append ( int ( seat ) )
	alive_seats . sort ( )
	var lord_camp : StringName = mode . camp_of_identity ( mode . lord_identity_id )
	var alive_camps : Dictionary = { }
	var lord_alive := false
	for seat in alive_seats :
		var identity_id := _identity_of ( p_identity_of_seat , seat )
		if identity_id == &'' :
			continue
		if mode . is_lord_identity ( identity_id ) :
			lord_alive = true
		var camp_id : StringName = mode . camp_of_identity ( identity_id )
		if camp_id != &'' :
			alive_camps [ camp_id ] = true
	if lord_alive :
		if lord_camp != &'' :
			alive_camps [ lord_camp ] = true
		if alive_camps . size ( ) <= 1 :
			return _finished_result (
				1 , lord_camp , alive_seats , p_identity_of_seat , revealed ,
				REASON_TEXT_LORD_WIN
			)
		return _not_finished ( revealed )
	if alive_camps . size ( ) == 1 and alive_camps . has ( CAMP_SPY ) :
		return _finished_result (
			3 , CAMP_SPY , alive_seats , p_identity_of_seat , revealed ,
			REASON_TEXT_SPY_WIN
		)
	return _finished_result (
		4 , CAMP_REBEL , alive_seats , p_identity_of_seat , revealed ,
		REASON_TEXT_REBEL_WIN
	)
func victory_condition_text ( ) -> String :
	var lord_camp : StringName = &''
	if mode != null :
		lord_camp = mode . camp_of_identity ( mode . lord_identity_id )
	var lord_label := _camp_label ( lord_camp , '主公阵营' )
	var rebel_label := _camp_label ( CAMP_REBEL , '反贼阵营' )
	var spy_label := _camp_label ( CAMP_SPY , '内奸阵营' )
	return '%s胜：主公存活且场上存活角色同属%s。%s胜：主公阵亡（%s为唯一存活阵营时除外）。%s胜：主公阵亡且%s为唯一存活阵营。' % [
		lord_label , lord_label , rebel_label , spy_label , spy_label , spy_label ,
	]
func _not_finished ( p_revealed : Array ) -> Dictionary :
	var no_members : Array [ int ] = [ ]
	return {
		'finished' : false ,
		'winning_camp' : &'' ,
		'surviving_members' : no_members ,
		'revealed_identities' : p_revealed ,
		'reason_code' : 0 ,
		'reason_text' : REASON_TEXT_CONTINUE ,
	}
func _finished_result (
	p_reason_code : int ,
	p_winning_camp : StringName ,
	p_alive_seats : Array ,
	p_identity_of_seat : Dictionary ,
	p_revealed : Array ,
	p_reason_text : String
) -> Dictionary :
	return {
		'finished' : true ,
		'winning_camp' : p_winning_camp ,
		'surviving_members' : _surviving_members_of_camp (
			p_alive_seats , p_identity_of_seat , p_winning_camp
		) ,
		'revealed_identities' : p_revealed ,
		'reason_code' : p_reason_code ,
		'reason_text' : p_reason_text ,
	}
func _surviving_members_of_camp (
	p_alive_seats : Array , p_identity_of_seat : Dictionary , p_camp_id : StringName
) -> Array [ int ] :
	var members : Array [ int ] = [ ]
	if p_camp_id == &'' :
		return members
	for seat in p_alive_seats :
		var identity_id := _identity_of ( p_identity_of_seat , int ( seat ) )
		if identity_id == &'' :
			continue
		if mode . camp_of_identity ( identity_id ) == p_camp_id :
			members . append ( int ( seat ) )
	members . sort ( )
	return members
func _revealed_identities ( p_identity_of_seat : Dictionary ) -> Array :
	var seat_ids : Array = [ ]
	for key in p_identity_of_seat . keys ( ) :
		seat_ids . append ( int ( key ) )
	seat_ids . sort ( )
	var revealed : Array = [ ]
	for seat_id in seat_ids :
		var identity_id := _identity_of ( p_identity_of_seat , int ( seat_id ) )
		var camp_id : StringName = &''
		if mode != null :
			camp_id = mode . camp_of_identity ( identity_id )
		revealed . append ( {
			'seat_id' : int ( seat_id ) ,
			'identity_id' : identity_id ,
			'camp_id' : camp_id ,
		} )
	return revealed
func _identity_of ( p_identity_of_seat : Dictionary , p_seat_id : int ) -> StringName :
	if not p_identity_of_seat . has ( p_seat_id ) :
		return &''
	return StringName ( p_identity_of_seat [ p_seat_id ] )
func _camp_label ( p_camp_id : StringName , p_fallback : String ) -> String :
	if mode == null or p_camp_id == &'' :
		return p_fallback
	if not mode . camp_ids ( ) . has ( p_camp_id ) :
		return p_fallback
	return mode . camp_label ( p_camp_id )
