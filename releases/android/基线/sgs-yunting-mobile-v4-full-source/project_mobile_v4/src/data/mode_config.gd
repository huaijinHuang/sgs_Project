extends RefCounted
var mode_id : StringName = &''
var display_name : String = ''
var min_players : int = 0
var max_players : int = 0
var starting_hand_size : int = 4
var lord_max_health_bonus : int = 1
var lord_identity_id : StringName = &''
var identities : Array = [ ]
var camps : Array = [ ]
var identity_counts_by_players : Dictionary = { }
var identity_to_camp : Dictionary = { }
var victory_strategy_id : StringName = &'classic_identity'
func identity_count ( player_count : int ) -> Dictionary :
	var result : Dictionary = { }
	if not identity_counts_by_players . has ( player_count ) :
		return result
	var source : Dictionary = identity_counts_by_players [ player_count ]
	for identity_id in source . keys ( ) :
		result [ StringName ( identity_id ) ] = int ( source [ identity_id ] )
	return result
func supports_player_count ( player_count : int ) -> bool :
	if player_count < min_players or player_count > max_players :
		return false
	return not identity_count ( player_count ) . is_empty ( )
func camp_of_identity ( identity_id : StringName ) -> StringName :
	if identity_to_camp . has ( identity_id ) :
		return StringName ( identity_to_camp [ identity_id ] )
	return &''
func is_lord_identity ( identity_id : StringName ) -> bool :
	if identity_id == &'' or lord_identity_id == &'' :
		return false
	return identity_id == lord_identity_id
func identity_label ( identity_id : StringName ) -> String :
	for definition in identities :
		if StringName ( definition [ 'identity_id' ] ) == identity_id :
			return String ( definition [ 'label' ] )
	return '未知身份(%s)' % String ( identity_id )
func camp_label ( camp_id : StringName ) -> String :
	for definition in camps :
		if StringName ( definition [ 'camp_id' ] ) == camp_id :
			return String ( definition [ 'label' ] )
	return '未知阵营(%s)' % String ( camp_id )
func camp_ids ( ) -> Array :
	var seen : Dictionary = { }
	var texts : Array = [ ]
	for definition in camps :
		var camp_id := StringName ( definition [ 'camp_id' ] )
		var text := String ( camp_id )
		if seen . has ( text ) :
			continue
		seen [ text ] = true
		texts . append ( text )
	texts . sort ( )
	return _string_names_of ( texts )
func identity_ids ( ) -> Array :
	var seen : Dictionary = { }
	var texts : Array = [ ]
	for definition in identities :
		var identity_id := StringName ( definition [ 'identity_id' ] )
		var text := String ( identity_id )
		if seen . has ( text ) :
			continue
		seen [ text ] = true
		texts . append ( text )
	texts . sort ( )
	return _string_names_of ( texts )
func to_dict ( ) -> Dictionary :
	var camp_map : Dictionary = { }
	var camp_keys : Array = _sorted_strings ( identity_to_camp . keys ( ) )
	for key in camp_keys :
		camp_map [ key ] = String ( identity_to_camp [ StringName ( key ) ] )
	var counts : Dictionary = { }
	var count_keys : Array = _sorted_ints ( identity_counts_by_players . keys ( ) )
	for count_key in count_keys :
		var mapping : Dictionary = identity_counts_by_players [ count_key ]
		var by_identity : Dictionary = { }
		for identity_key in _sorted_strings ( mapping . keys ( ) ) :
			by_identity [ identity_key ] = int ( mapping [ StringName ( identity_key ) ] )
		counts [ str ( count_key ) ] = by_identity
	return {
		'mode_id' : String ( mode_id ) ,
		'display_name' : display_name ,
		'min_players' : min_players ,
		'max_players' : max_players ,
		'starting_hand_size' : starting_hand_size ,
		'lord_max_health_bonus' : lord_max_health_bonus ,
		'lord_identity_id' : String ( lord_identity_id ) ,
		'identities' : identities . duplicate ( true ) ,
		'camps' : camps . duplicate ( true ) ,
		'identity_counts_by_players' : counts ,
		'identity_to_camp' : camp_map ,
		'victory_strategy_id' : String ( victory_strategy_id ) ,
	}
static func _string_names_of ( texts : Array ) -> Array :
	var result : Array = [ ]
	for text in texts :
		result . append ( StringName ( text ) )
	return result
static func _sorted_strings ( values : Array ) -> Array :
	var texts : Array = [ ]
	for value in values :
		texts . append ( String ( value ) )
	texts . sort ( )
	return texts
static func _sorted_ints ( values : Array ) -> Array :
	var numbers : Array = [ ]
	for value in values :
		numbers . append ( int ( value ) )
	numbers . sort ( )
	return numbers
