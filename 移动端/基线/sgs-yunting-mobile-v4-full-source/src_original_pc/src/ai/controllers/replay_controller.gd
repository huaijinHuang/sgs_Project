extends RefCounted
const Full = preload ( 'res://src/rules/records/full_session_snapshot.gd' )
const Canonical = preload ( 'res://src/rules/records/canonical_codec.gd' )
const Rules = preload ( 'res://src/rules/state/session_snapshot.gd' )
const Files = preload ( 'res://src/rules/records/snapshot_codec.gd' )
static func replay_file ( path : String ) -> Dictionary :
	var read := Files . read_file ( path )
	if not read . ok : return read
	if not read . value is Dictionary : return _fail ( 'RECORD_SHAPE' , -1 )
	return replay ( read . value )
static func replay ( record : Dictionary ) -> Dictionary :
	var checked := record . duplicate ( true )
	var digest := str ( checked . get ( 'digest' , '' ) )
	checked . erase ( 'digest' )
	if checked . get ( 'schema' ) != 'f4b-record-1' or digest != Canonical . digest ( checked ) : return _fail ( 'RECORD_VERSION_OR_DIGEST' , -1 )
	if not checked . get ( 'inputs' ) is Array or not checked . get ( 'operations' ) is Array or not checked . get ( 'initial' ) is Dictionary or not checked . get ( 'final' ) is Dictionary : return _fail ( 'RECORD_SHAPE' , -1 )
	for index in range ( checked . inputs . size ( ) ) :
		var entry : Variant = checked . inputs [ index ]
		if not entry is Dictionary : return _fail ( 'INPUT_SHAPE' , index )
		for key in [ 'raw' , 'normalized' , 'before' , 'after' ] :
			if not entry . get ( key ) is Dictionary : return _fail ( 'INPUT_SHAPE' , index )
		if not entry . get ( 'input_seq' ) is int or not entry . get ( 'request_digest' ) is String : return _fail ( 'INPUT_SHAPE' , index )
	for operation in checked . operations :
		if not operation is Dictionary : return _fail ( 'OPERATION_SHAPE' , -1 )
		if operation . get ( 'op' ) == 'advance' :
			if not operation . get ( 'budget' ) is int or not operation . get ( 'status' ) is String or not operation . get ( 'after' ) is Dictionary : return _fail ( 'OPERATION_SHAPE' , -1 )
		elif operation . get ( 'op' ) == 'input' :
			if not operation . get ( 'index' ) is int : return _fail ( 'OPERATION_SHAPE' , -1 )
		else : return _fail ( 'UNKNOWN_OPERATION' , -1 )
	var restored := Full . restore ( checked . get ( 'initial' , { } ) )
	if not restored . ok : return _fail ( 'INITIAL_SNAPSHOT:' + restored . error , -1 )
	var session : RefCounted = restored . session
	var cursor := 0
	for operation in checked . operations :
		if not operation is Dictionary :
			session . close ( )
			return _fail ( 'OPERATION_SHAPE' , cursor )
		if operation . get ( 'op' ) == 'advance' :
			var boundary : RefCounted = session . advance ( int ( operation . get ( 'budget' , -1 ) ) )
			if String ( boundary . status ) != operation . get ( 'status' ) or Full . summaries ( session ) != operation . get ( 'after' ) :
				session . close ( )
				return _fail ( 'ADVANCE_DIVERGED' , cursor )
		elif operation . get ( 'op' ) == 'input' :
			if operation . get ( 'index' ) != cursor or cursor >= checked . inputs . size ( ) :
				session . close ( )
				return _fail ( 'INPUT_ORDER' , cursor )
			var entry : Dictionary = checked . inputs [ cursor ]
			var request : RefCounted = session . pending_request ( )
			if request == null or entry . get ( 'input_seq' ) != session . state . input_seq + 1 or Full . summaries ( session ) != entry . get ( 'before' ) or Canonical . digest ( Rules . _request_to_dict ( request ) ) != entry . get ( 'request_digest' ) :
				session . close ( )
				return _fail ( 'REQUEST_OR_STATE_DIVERGED' , cursor )
			var result : RefCounted = session . submit_decision ( request . seat_id , entry . get ( 'raw' , { } ) )
			if not result . accepted or Canonical . digest ( result . decision ) != Canonical . digest ( entry . get ( 'normalized' ) ) or Full . summaries ( session ) != entry . get ( 'after' ) :
				session . close ( )
				return _fail ( 'INPUT_DIVERGED' , cursor )
			cursor += 1
		else :
			session . close ( )
			return _fail ( 'UNKNOWN_OPERATION' , cursor )
	if cursor != checked . inputs . size ( ) or Full . summaries ( session ) != checked . get ( 'final' ) :
		session . close ( )
		return _fail ( 'FINAL_DIVERGED' , cursor )
	return { 'ok' : true , 'session' : session , 'input_count' : cursor , 'ai_calls' : 0 }
static func _fail ( error : String , index : int ) -> Dictionary :
	return { 'ok' : false , 'error' : error , 'input_index' : index , 'session' : null }
