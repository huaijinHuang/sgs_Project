extends RefCounted
var _rng : RandomNumberGenerator = RandomNumberGenerator . new ( )
var _seed : int = 0
var _calls : int = 0
func initialize ( p_seed : int ) -> void :
	_seed = p_seed
	_calls = 0
	_rng . seed = p_seed
func get_seed ( ) -> int :
	return _seed
func get_state ( ) -> int :
	return _rng . state
func set_state ( p_state : int ) -> void :
	_rng . state = p_state
func get_call_count ( ) -> int :
	return _calls
func snapshot ( ) -> Dictionary :
	return { 'seed' : _seed , 'state' : _rng . state , 'calls' : _calls }
func restore ( data : Dictionary ) -> bool :
	if not data . has ( 'seed' ) or not data . has ( 'state' ) or not data . has ( 'calls' ) :
		return false
	if typeof ( data [ 'seed' ] ) != TYPE_INT or typeof ( data [ 'state' ] ) != TYPE_INT or typeof ( data [ 'calls' ] ) != TYPE_INT :
		return false
	_seed = int ( data [ 'seed' ] )
	_calls = int ( data [ 'calls' ] )
	_rng . state = int ( data [ 'state' ] )
	return true
func next_int_in_range ( from_value : int , to_value : int ) -> int :
	_calls += 1
	return _rng . randi_range ( from_value , to_value )
func next_float ( ) -> float :
	_calls += 1
	return _rng . randf ( )
func shuffle_in_place ( values : Array ) -> void :
	for index in range ( values . size ( ) - 1 , 0 , -1 ) :
		var swap_index := next_int_in_range ( 0 , index )
		if swap_index == index :
			continue
		var temporary : Variant = values [ index ]
		values [ index ] = values [ swap_index ]
		values [ swap_index ] = temporary
func shuffled ( values : Array ) -> Array :
	var result : Array = [ ]
	result . assign ( values )
	shuffle_in_place ( result )
	return result
func shuffled_ints ( values : Array [ int ] ) -> Array [ int ] :
	var working : Array = [ ]
	working . assign ( values )
	shuffle_in_place ( working )
	var result : Array [ int ] = [ ]
	result . assign ( working )
	return result
