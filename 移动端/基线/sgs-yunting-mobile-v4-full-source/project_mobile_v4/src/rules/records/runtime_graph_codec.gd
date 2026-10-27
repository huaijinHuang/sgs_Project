extends RefCounted
const Frames = preload ( 'res://src/rules/settlement/frame_codec_registry.gd' )
const Support = preload ( 'res://src/rules/effects/pick_one_support.gd' )
const HANDLER_FIELDS := [ 'context' , 'done' , 'waiting' , 'result' , 'error_code' , 'error_message' ]
const FRAME_EXTRAS := {
	'SLASH' : [ '_await_choice_frame' , '_baguazhen_judgment_frame' ] ,
	'DAMAGE' : [ '_weapon_choice_frame' ] , 'CHAIN_CONDUCTION' : [ '_active_child_frame' ] ,
}
const HANDLER_EXTRAS := {
	'effect_guohechaiqiao' : [ '_support' ] , 'effect_shunshouqianyang' : [ '_support' ] ,
	'effect_juedou' : [ '_frame' , '_responder_seat_id' ] ,
	'effect_huogong' : [ '_frame' , '_shown_card_id' , '_phase' ] ,
	'effect_jiedaosharen' : [ '_frame' ] ,
	'effect_lebusishu' : [ '_judgment_frame' , '_judgment_result' ] ,
	'effect_bingliangcunduan' : [ '_judgment_frame' , '_judgment_result' ] ,
	'effect_shandian' : [ '_judgment_frame' , '_judgment_result' ] ,
}
const SUPPORT_FIELDS := [ 'frame' , 'waiting' , 'picked_card_ids' , 'discarding' ]
var _objects : Array = [ ]
var _records : Array = [ ]
var _error : String = ''
func export_graph ( frames : Array ) -> Dictionary :
	_objects = [ ]
	_records = [ ]
	_error = ''
	var roots : Array = [ ]
	for frame in frames : roots . append ( _encode ( frame ) )
	return { 'schema' : 'runtime-graph-1' , 'roots' : roots , 'objects' : _records , 'error' : _error }
func _descriptor ( object : RefCounted ) -> Dictionary :
	if object . has_method ( 'kind_token' ) :
		var token := Frames . frame_type_of ( object )
		if not Frames . FRAME_SCRIPTS . has ( token ) or object . get_script ( ) != Frames . FRAME_SCRIPTS [ token ] : return { }
		return { 'category' : 'frame' , 'type' : token , 'fields' : Frames . COMMON_FIELDS + [ 'kind' , 'local' ] + FRAME_EXTRAS . get ( token , [ ] ) }
	if object . get_script ( ) == Support : return { 'category' : 'support' , 'type' : 'pick_one' , 'fields' : SUPPORT_FIELDS }
	if object . has_method ( 'effect_id' ) :
		var token := String ( object . effect_id ( ) )
		return { 'category' : 'handler' , 'type' : token , 'fields' : HANDLER_FIELDS + HANDLER_EXTRAS . get ( token , [ ] ) }
	return { }
func _encode ( value : Variant ) -> Variant :
	if value is Object :
		if not value is RefCounted :
			_error = 'Unregistered runtime object'
			return null
		var existing := _objects . find ( value )
		if existing >= 0 : return { '$runtime_ref' : existing }
		var descriptor := _descriptor ( value )
		if descriptor . is_empty ( ) :
			_error = 'Unregistered runtime object'
			return null
		var index := _objects . size ( )
		_objects . append ( value )
		_records . append ( { } )
		var fields := { }
		for field in descriptor . fields : fields [ field ] = _encode ( value . get ( field ) )
		_records [ index ] = { 'category' : descriptor . category , 'type' : descriptor . type , 'fields' : fields }
		return { '$runtime_ref' : index }
	if value is Dictionary :
		var mapping := { }
		for key in value : mapping [ key ] = _encode ( value [ key ] )
		return mapping
	if value is Array :
		var items : Array = [ ]
		for item in value : items . append ( _encode ( item ) )
		return items
	return value
static func _refs ( value : Variant , result : Array ) -> void :
	if value is Dictionary :
		if value . has ( '$runtime_ref' ) :
			result . append ( value [ '$runtime_ref' ] )
		else :
			for key in value : _refs ( value [ key ] , result )
	elif value is Array :
		for item in value : _refs ( item , result )
static func _visit ( index : int , records : Array , active : Dictionary , visited : Dictionary ) -> bool :
	if active . has ( index ) : return false
	if visited . has ( index ) : return true
	if index < 0 or index >= records . size ( ) or not records [ index ] is Dictionary : return false
	active [ index ] = true
	var refs : Array = [ ]
	_refs ( records [ index ] . get ( 'fields' , { } ) , refs )
	for ref in refs :
		if not ref is int or not _visit ( ref , records , active , visited ) : return false
	active . erase ( index )
	visited [ index ] = true
	return true
func restore_graph ( graph : Dictionary , host : RefCounted ) -> Dictionary :
	if graph . get ( 'schema' ) != 'runtime-graph-1' or graph . get ( 'error' , '' ) != '' : return _fail ( 'Invalid runtime schema' )
	if not graph . get ( 'objects' ) is Array or not graph . get ( 'roots' ) is Array : return _fail ( 'Invalid runtime containers' )
	var records : Array = graph . objects
	var visited := { }
	for index in range ( records . size ( ) ) :
		if not _visit ( index , records , { } , visited ) : return _fail ( 'Dangling or cyclic runtime reference' )
	var objects : Array = [ ]
	for record in records :
		if record . size ( ) != 3 or not record . get ( 'category' ) is String or not record . get ( 'type' ) is String : return _fail ( 'Invalid runtime descriptor' )
		var object : RefCounted = null
		var token := str ( record . get ( 'type' , '' ) )
		match record . get ( 'category' , '' ) :
			'frame' : object = Frames . new_frame ( token )
			'support' :
				if token == 'pick_one' : object = Support . new ( )
			'handler' : object = host . effect_registry ( ) . create_handler ( StringName ( token ) , host , { } )
		if object == null : return _fail ( 'Unregistered runtime type: ' + token )
		var descriptor := _descriptor ( object )
		var fields : Variant = record . get ( 'fields' )
		if not fields is Dictionary or descriptor . is_empty ( ) or fields . size ( ) != descriptor . fields . size ( ) : return _fail ( 'Runtime fields mismatch' )
		for field in fields :
			if not descriptor . fields . has ( field ) : return _fail ( 'Unknown runtime field: ' + str ( field ) )
			var default_value : Variant = object . get ( field )
			var encoded_value : Variant = fields [ field ]
			if default_value == null :
				if encoded_value != null :
					if not encoded_value is Dictionary or encoded_value . size ( ) != 1 or not encoded_value . get ( '$runtime_ref' ) is int : return _fail ( 'Invalid object reference field' )
					var referenced : Dictionary = records [ int ( encoded_value [ '$runtime_ref' ] ) ]
					var category := 'support' if field == '_support' else 'frame'
					if referenced . get ( 'category' ) != category : return _fail ( 'Wrong object reference type' )
			if default_value != null :
				var expected_type := typeof ( default_value )
				if expected_type == TYPE_STRING_NAME : expected_type = TYPE_STRING
				var actual_type := typeof ( encoded_value )
				if actual_type == TYPE_STRING_NAME : actual_type = TYPE_STRING
				if expected_type != actual_type : return _fail ( 'Runtime field type mismatch: ' + str ( field ) )
		if record . category == 'frame' :
			if not fields . local is Dictionary : return _fail ( 'Invalid frame local' )
			for key in [ 'handler' , 'effect_frame' , 'nullify_frame' , 'trick_frame' ] :
				if fields . local . has ( key ) and fields . local [ key ] != null :
					var ref : Variant = fields . local [ key ]
					if not ref is Dictionary or ref . size ( ) != 1 or not ref . get ( '$runtime_ref' ) is int : return _fail ( 'Invalid local runtime reference' )
					if records [ int ( ref [ '$runtime_ref' ] ) ] . category != ( 'handler' if key == 'handler' else 'frame' ) : return _fail ( 'Wrong local runtime reference type' )
			var cursor_limit : int = 6 if token == 'TURN' else fields . target_seat_ids . size ( )
			if not fields . local is Dictionary or int ( fields . step_cursor ) < 0 or int ( fields . target_cursor ) < 0 or int ( fields . target_cursor ) > cursor_limit : return _fail ( 'Invalid frame cursor: ' + token )
			var constants : Dictionary = object . get_script ( ) . get_script_constant_map ( )
			var max_step := int ( constants . get ( 'STEP_DONE' , 3 ) )
			if token == 'TRICK' : max_step = 10
			if token == 'EFFECT' : max_step = 1000000
			if int ( fields . step_cursor ) > max_step : return _fail ( 'Invalid frame step' )
		object . host = host
		objects . append ( object )
	for index in range ( records . size ( ) ) :
		for field in records [ index ] . fields :
			objects [ index ] . set ( field , _decode ( records [ index ] . fields [ field ] , objects ) )
	var roots : Array = [ ]
	for ref in graph . roots :
		if not ref is Dictionary or ref . size ( ) != 1 or not ref . get ( '$runtime_ref' ) is int : return _fail ( 'Invalid runtime root' )
		var index := int ( ref [ '$runtime_ref' ] )
		if index < 0 or index >= objects . size ( ) or records [ index ] . category != 'frame' : return _fail ( 'Invalid root type' )
		if roots . has ( objects [ index ] ) : return _fail ( 'Duplicate runtime root' )
		roots . append ( objects [ index ] )
	return { 'ok' : true , 'frames' : roots }
static func _decode ( value : Variant , objects : Array ) -> Variant :
	if value is Dictionary :
		if value . has ( '$runtime_ref' ) : return objects [ int ( value [ '$runtime_ref' ] ) ]
		var mapping := { }
		for key in value : mapping [ key ] = _decode ( value [ key ] , objects )
		return mapping
	if value is Array :
		var items : Array = [ ]
		for item in value : items . append ( _decode ( item , objects ) )
		return items
	return value
static func _fail ( error : String ) -> Dictionary :
	return { 'ok' : false , 'error' : error }
