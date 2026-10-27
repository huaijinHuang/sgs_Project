extends RefCounted
const Full = preload ( 'res://src/rules/records/full_session_snapshot.gd' )
const Canonical = preload ( 'res://src/rules/records/canonical_codec.gd' )
const Rules = preload ( 'res://src/rules/state/session_snapshot.gd' )
const Files = preload ( 'res://src/rules/records/snapshot_codec.gd' )
const Registry = preload ( 'res://src/ai/sessions/controller_registry.gd' )
const Observation = preload ( 'res://src/rules/observation/observation_builder.gd' )
static func replay_file ( path : String ) -> Dictionary :
	var read := Files . read_file ( path )
	if not read . ok : return read
	if not read . value is Dictionary : return _fail ( 'RECORD_SHAPE' , -1 )
	return replay ( read . value )
static func replay ( record : Dictionary ) -> Dictionary :
	var checked := record . duplicate ( true )
	var digest := str ( checked . get ( 'digest' , '' ) )
	checked . erase ( 'digest' )
	if checked . get ( 'schema' ) != 'f6-random-record-1' or digest != Canonical . digest ( checked ) : return _fail ( 'RECORD_VERSION_OR_DIGEST' , -1 )
	for key in [ 'initial' , 'final' , 'final_rng' , 'controllers' ] :
		if not checked . get ( key ) is Dictionary : return _fail ( 'RECORD_SHAPE' , -1 )
	if not checked . get ( 'inputs' ) is Array or not checked . get ( 'operations' ) is Array : return _fail ( 'RECORD_SHAPE' , -1 )
	var restored := Full . restore ( checked . initial )
	if not restored . ok : return _fail ( 'INITIAL_SNAPSHOT:' + str ( restored . error ) , -1 )
	var session : RefCounted = restored . session
	var controllers := Registry . from_snapshot ( checked . controllers , session . state . seat_id_list ( ) )
	if not controllers . ok :
		session . close ( )
		return _fail ( 'CONTROLLER_VERSION' , -1 )
	controllers . registry . controllers . clear ( )
	var cursor := 0
	var random_count := 0
	var error := ''
	for operation in checked . operations :
		if not operation is Dictionary :
			error = 'OPERATION_SHAPE'
			break
		match operation . get ( 'op' ) :
			'advance' :
				if random_count != 0 or not operation . get ( 'budget' ) is int or not operation . get ( 'status' ) is String :
					error = 'ADVANCE_ORDER_OR_SHAPE'
					break
				var boundary : RefCounted = session . advance ( operation . budget )
				if String ( boundary . status ) != operation . status or String ( boundary . status ) in [ 'ERROR' , 'SPEC_GAP' ] :
					error = 'ADVANCE_DIVERGED'
					break
			'random' :
				error = _consume_random ( session , checked . controllers , operation , random_count )
				if error != '' : break
				random_count += 1
			'input' :
				if not operation . get ( 'index' ) is int or operation . index != cursor or cursor >= checked . inputs . size ( ) :
					error = 'INPUT_ORDER'
					break
				var entry : Variant = checked . inputs [ cursor ]
				var request : RefCounted = session . pending_request ( )
				if not entry is Dictionary or not entry . get ( 'raw' ) is Dictionary or not entry . get ( 'normalized' ) is Dictionary or not entry . get ( 'input_seq' ) is int or not entry . get ( 'request_digest' ) is String or not entry . get ( 'random_count' ) is int :
					error = 'INPUT_SHAPE'
					break
				if request == null or entry . input_seq != session . state . input_seq + 1 or Canonical . digest ( Rules . _request_to_dict ( request ) ) != entry . request_digest :
					error = 'REQUEST_DIVERGED'
					break
				var uniform : bool = checked . controllers . get ( request . seat_id , { } ) . get ( 'policy_id' ) == 'uniform-visible'
				if entry . random_count != random_count or ( uniform and random_count == 0 ) or ( not uniform and random_count != 0 ) :
					error = 'RANDOM_COUNT_DIVERGED'
					break
				var result : RefCounted = session . submit_decision ( request . seat_id , entry . raw )
				if not result . accepted or Canonical . digest ( result . decision ) != Canonical . digest ( entry . normalized ) :
					error = 'INPUT_DIVERGED'
					break
				cursor += 1
				random_count = 0
			_ :
				error = 'UNKNOWN_OPERATION'
				break
		if error != '' : break
	if error == '' and ( random_count != 0 or cursor != checked . inputs . size ( ) or Full . summaries ( session ) != checked . final or session . rng . snapshot ( ) != checked . final_rng ) : error = 'FINAL_DIVERGED'
	if error != '' :
		session . close ( )
		return _fail ( error , cursor )
	return { 'ok' : true , 'session' : session , 'input_count' : cursor , 'ai_calls' : 0 }
static func _consume_random ( session : RefCounted , controllers : Dictionary , operation : Dictionary , index : int ) -> String :
	for key in [ 'seat_id' , 'draw_index' , 'low' , 'high' , 'value' ] :
		if not operation . get ( key ) is int : return 'RANDOM_SHAPE'
	for key in [ 'before' , 'after' ] :
		if not operation . get ( key ) is Dictionary : return 'RANDOM_SHAPE'
	if not operation . get ( 'request_id' ) is String or not operation . get ( 'request_digest' ) is String : return 'RANDOM_SHAPE'
	var request : RefCounted = session . pending_request ( )
	if request == null or operation . request_id != String ( request . request_id ) or operation . seat_id != request . seat_id or operation . draw_index != index or operation . request_digest != Canonical . digest ( Rules . _request_to_dict ( request ) ) : return 'RANDOM_REQUEST_DIVERGED'
	if controllers . get ( request . seat_id , { } ) . get ( 'policy_id' ) != 'uniform-visible' : return 'RANDOM_POLICY_DIVERGED'
	var observed := Observation . build ( session . kernel , request . seat_id )
	if not observed . get ( 'ok' , false ) or not observed . get ( 'pending_request' , { } ) . get ( 'candidates_visible' , false ) : return 'RANDOM_OBSERVATION_DIVERGED'
	if operation . low < 0 or operation . high < operation . low or operation . high > 10000 or operation . value < operation . low or operation . value > operation . high : return 'RANDOM_RANGE'
	if session . rng . snapshot ( ) != operation . before : return 'RANDOM_BEFORE_DIVERGED'
	var value : int = session . rng . next_int_in_range ( operation . low , operation . high )
	if value != operation . value or session . rng . snapshot ( ) != operation . after : return 'RANDOM_RESULT_DIVERGED'
	return ''
static func _fail ( error : String , index : int ) -> Dictionary :
	return { 'ok' : false , 'error' : error , 'input_index' : index , 'session' : null }
