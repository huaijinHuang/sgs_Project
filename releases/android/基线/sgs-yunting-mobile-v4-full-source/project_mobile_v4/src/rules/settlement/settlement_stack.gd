extends RefCounted
var _state : RefCounted
func _init ( state : RefCounted ) -> void :
	_state = state
func depth ( ) -> int :
	return _state . frames . size ( )
func is_empty ( ) -> bool :
	return _state . frames . is_empty ( )
func top ( ) -> RefCounted :
	if _state . frames . is_empty ( ) :
		return null
	return _state . frames [ _state . frames . size ( ) - 1 ]
func root ( ) -> RefCounted :
	if _state . frames . is_empty ( ) :
		return null
	return _state . frames [ 0 ]
func find ( frame_id : int ) -> RefCounted :
	for frame in _state . frames :
		if int ( frame . frame_id ) == frame_id :
			return frame
	return null
func push ( frame : RefCounted ) -> int :
	_state . next_frame_id = int ( _state . next_frame_id ) + 1
	frame . frame_id = int ( _state . next_frame_id )
	var parent : RefCounted = top ( )
	frame . parent_frame_id = parent . frame_id if parent != null else -1
	_state . frames . append ( frame )
	return frame . frame_id
func remove_frame ( frame_id : int ) -> RefCounted :
	for index in range ( _state . frames . size ( ) - 1 , -1 , -1 ) :
		var frame : RefCounted = _state . frames [ index ]
		if int ( frame . frame_id ) != frame_id :
			continue
		_state . frames . remove_at ( index )
		return frame
	return null
func resolution_depth ( ) -> int :
	return _state . frames . size ( )
func cursor_list ( ) -> Array :
	var result : Array = [ ]
	for frame in _state . frames :
		result . append ( frame . cursor_state ( ) )
	return result
func to_lines ( ) -> PackedStringArray :
	var lines := PackedStringArray ( )
	for index in range ( _state . frames . size ( ) ) :
		var frame : RefCounted = _state . frames [ index ]
		lines . append ( 'frame[%d] id=%d kind=%s parent=%d step=%d(%s) done=%s result=%s' % [
			index , frame . frame_id , frame . kind_token ( ) , frame . parent_frame_id ,
			frame . step_cursor , frame . step_name ( ) , str ( frame . done ) , String ( frame . result_code ) ,
		] )
	return lines
