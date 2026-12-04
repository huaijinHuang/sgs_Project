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
	if checked . get ( 'schema' ) != 'f5-record-1' or digest != Canonical . digest ( checked ) : return _fail ( 'RECORD_VERSION_OR_DIGEST' , -1 )
	if not checked . get ( 'inputs' ) is Array or not checked . get ( 'operations' ) is Array or not checked . get ( 'initial' ) is Dictionary or not checked . get ( 'final' ) is Dictionary : return _fail ( 'RECORD_SHAPE' , -1 )
	var restored := Full . restore ( checked . initial )
	if not restored . ok : return _fail ( 'INITIAL_SNAPSHOT:' + str ( restored . error ) , -1 )
	var session : RefCounted = restored . session
	var cursor := 0
	var error := ''
	for operation in checked . operations :
		if not operation is Dictionary :
			error = 'OPERATION_SHAPE'
			break
		if operation . get ( 'op' ) == 'advance' :
			if not operation . get ( 'budget' ) is int or not operation . get ( 'status' ) is String :
				error = 'OPERATION_SHAPE'
				break
			var boundary : RefCounted = session . advance ( operation . budget )
			if String ( boundary . status ) != operation . status or String ( boundary . status ) in [ 'ERROR' , 'SPEC_GAP' ] :
				error = 'ADVANCE_DIVERGED'
				break
		elif operation . get ( 'op' ) == 'input' :
			if not operation . get ( 'index' ) is int or operation . index != cursor or cursor >= checked . inputs . size ( ) :
				error = 'INPUT_ORDER'
				break
			var entry : Variant = checked . inputs [ cursor ]
			var request : RefCounted = session . pending_request ( )
			if not entry is Dictionary or not entry . get ( 'raw' ) is Dictionary or not entry . get ( 'normalized' ) is Dictionary or not entry . get ( 'input_seq' ) is int or not entry . get ( 'request_digest' ) is String :
				error = 'INPUT_SHAPE'
				break
			if request == null or entry . input_seq != session . state . input_seq + 1 or Canonical . digest ( Rules . _request_to_dict ( request ) ) != entry . request_digest :
				error = 'REQUEST_DIVERGED'
				break
			var result : RefCounted = session . submit_decision ( request . seat_id , entry . raw )
			if not result . accepted or Canonical . digest ( result . decision ) != Canonical . digest ( entry . normalized ) :
				error = 'INPUT_DIVERGED'
				break
			cursor += 1
		else :
			error = 'UNKNOWN_OPERATION'
			break
	if error == '' and ( cursor != checked . inputs . size ( ) or Full . summaries ( session ) != checked . final ) : error = 'FINAL_DIVERGED'
	if error != '' :
		session . close ( )
		return _fail ( error , cursor )
	return { 'ok' : true , 'session' : session , 'input_count' : cursor , 'ai_calls' : 0 }
static func _fail ( error : String , index : int ) -> Dictionary :
	return { 'ok' : false , 'error' : error , 'input_index' : index , 'session' : null }
