extends RefCounted
static func encode ( request : Dictionary , payload : Dictionary ) -> Dictionary :
	var result := payload . duplicate ( true )
	result [ 'kind' ] = request . get ( 'kind_token' , '' )
	result [ 'session_id' ] = request . get ( 'session_id' , '' )
	result [ 'protocol_version' ] = request . get ( 'protocol_version' , '' )
	result [ 'request_id' ] = request . get ( 'request_id' , '' )
	result [ 'request_seq' ] = request . get ( 'seq' , -1 )
	result [ 'seat_id' ] = request . get ( 'seat_id' , -1 )
	result [ 'dependency_token' ] = request . get ( 'dependency_token' , '' )
	result [ 'based_on_revision' ] = request . get ( 'revision' , -1 )
	return result
