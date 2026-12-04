extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EffectChoiceFrameScript = preload ( 'res://src/rules/settlement/effect_choice_frame.gd' )
var _host_ref : WeakRef = null
var host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
var frame : RefCounted = null
var waiting : bool = false
var picked_card_ids : Array = [ ]
var discarding : bool = false
func initialize ( p_host : RefCounted ) -> void :
	host = p_host
	frame = null
	waiting = false
	picked_card_ids = [ ]
func visible_candidates ( target_seat_id : int ) -> Array :
	if host == null or host . is_closed ( ) :
		return [ ]
	var player : RefCounted = host . store . player ( target_seat_id )
	if player == null :
		return [ ]
	var result : Array = [ ]
	for zone_id in [ player . equipment_zone_id , player . treasure_zone_id , player . judgment_zone_id ] :
		for card_id in host . zones . cards_in ( zone_id ) :
			result . append ( int ( card_id ) )
	result . sort ( )
	return result
func ask (
	actor_seat_id : int ,
	target_seat_id : int ,
	card_id : int ,
	reason : String
) -> bool :
	if host == null or host . is_closed ( ) :
		return false
	var visible := visible_candidates ( target_seat_id )
	discarding = reason == 'effect_dismantle_pick'
	if discarding : visible = host . jiantian . discard_candidates ( host , visible )
	var hand : Array = host . zones . cards_in ( host . store . player ( target_seat_id ) . hand_zone_id )
	if discarding : hand = host . jiantian . discard_candidates ( host , hand )
	var has_hand : bool = not hand . is_empty ( )
	if visible . is_empty ( ) and not has_hand :
		return false
	var options : Array = [ ]
	for visible_id in visible :
		options . append ( 'card:%d' % int ( visible_id ) )
	if has_hand :
		options . append ( 'random_hand' )
	options . sort ( )
	var new_frame : RefCounted = EffectChoiceFrameScript . new ( )
	new_frame . source_seat_id = actor_seat_id
	new_frame . local [ 'choice_kind' ] = F2Enums . ChoiceKind . CHOOSE_OPTION
	new_frame . local [ 'seat_id' ] = actor_seat_id
	new_frame . local [ 'options' ] = options
	new_frame . local [ 'can_pass' ] = false
	new_frame . local [ 'context' ] = {
		'reason' : reason ,
		'target_seat_id' : target_seat_id ,
		'actor_seat_id' : actor_seat_id ,
		'card_id' : card_id ,
		'visible_candidates' : visible ,
		'hand_count' : host . hand_count ( target_seat_id ) ,
		'projection_note' : '手牌候选以 random_hand 合法动作表达，不暴露实体牌面（B v1.2 第 5 章）' ,
	}
	host . push_frame ( new_frame )
	frame = new_frame
	waiting = true
	return true
func still_waiting ( ) -> bool :
	if host == null or host . is_closed ( ) :
		return false
	if frame == null :
		return false
	if host . top_frame_is ( frame ) and not frame . done :
		waiting = true
		return true
	return false
func consume ( target_seat_id : int ) -> Array :
	if host == null or host . is_closed ( ) :
		return [ ]
	if frame == null :
		picked_card_ids = [ ]
		return picked_card_ids
	var decision : Dictionary = frame . decision ( )
	frame = null
	waiting = false
	var option := str ( decision . get ( 'option' , '' ) )
	if option == 'random_hand' :
		var hand : Array = host . zones . cards_in (
			host . store . player ( target_seat_id ) . hand_zone_id
		)
		if discarding : hand = host . jiantian . discard_candidates ( host , hand )
		if hand . is_empty ( ) :
			picked_card_ids = [ ]
			return picked_card_ids
		picked_card_ids = [ host . pick_random_card ( hand ) ]
		return picked_card_ids
	if option . begins_with ( 'card:' ) :
		var chosen_value := int ( option . substr ( 5 ) )
		var instance : RefCounted = host . store . card ( chosen_value )
		if instance == null :
			picked_card_ids = [ ]
			return picked_card_ids
		if instance . current_zone_id != host . store . player ( target_seat_id ) . hand_zone_id and instance . current_zone_id != host . store . player ( target_seat_id ) . equipment_zone_id and instance . current_zone_id != host . store . player ( target_seat_id ) . treasure_zone_id and instance . current_zone_id != host . store . player ( target_seat_id ) . judgment_zone_id :
			picked_card_ids = [ ]
			return picked_card_ids
		picked_card_ids = [ chosen_value ]
		return picked_card_ids
	picked_card_ids = [ ]
	return picked_card_ids
