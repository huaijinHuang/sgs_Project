extends RefCounted
const SkillDefinitionScript = preload ( 'res://src/rules/skills/skill_definition.gd' )
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
var next_instance_id : int = 0
var instances : Dictionary = { }
var definitions : Dictionary = { }
var load_errors : PackedStringArray = PackedStringArray ( )
var _host_ref : WeakRef = null
var _host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
func initialize ( host : RefCounted ) -> void :
	_host = host
func register_definition ( data : Dictionary ) -> bool :
	var definition : RefCounted = SkillDefinitionScript . new ( )
	definition . load_from_dict ( data )
	if not definition . parse_errors . is_empty ( ) :
		for message in definition . parse_errors :
			load_errors . append ( '技能 %s：%s' % [ String ( definition . definition_id ) , message ] )
		return false
	if definitions . has ( definition . definition_id ) :
		load_errors . append ( '技能定义 ID 重复：%s' % String ( definition . definition_id ) )
		return false
	definitions [ definition . definition_id ] = definition
	return true
func definition ( definition_id : StringName ) -> RefCounted :
	if definitions . has ( definition_id ) :
		return definitions [ definition_id ]
	return null
func grant ( seat_id : int , definition_id : StringName ) -> RefCounted :
	var def : RefCounted = definition ( definition_id )
	if def == null :
		load_errors . append ( '未登记的技能定义：%s' % String ( definition_id ) )
		return null
	next_instance_id += 1
	var instance : RefCounted = SkillInstance . new ( )
	instance . setup ( next_instance_id , seat_id , def )
	instance . kernel = _host
	instances [ next_instance_id ] = instance
	if _host != null :
		_host . log_event ( &'PHASE_ACTION' , {
			'seat_id' : seat_id ,
			'action' : 'skill_granted' ,
			'skill_instance_id' : next_instance_id ,
			'skill_id' : String ( definition_id ) ,
			'skill_type' : def . type_token ( ) ,
			'is_test_only' : def . is_test_only ,
		} )
	return instance
func revoke ( instance_id : int , reason : String = 'skill_replaced' ) -> bool :
	if not instances . has ( instance_id ) :
		return false
	var instance : RefCounted = instances [ instance_id ]
	instance . active = false
	if _host != null :
		_host . log_event ( &'PHASE_ACTION' , {
			'seat_id' : int ( instance . owner_seat_id ) ,
			'action' : 'skill_revoked' ,
			'skill_instance_id' : instance_id ,
			'skill_id' : String ( instance . definition_id ) ,
			'reason' : reason ,
		} )
	return true
func instances_of ( seat_id : int ) -> Array :
	var result : Array = [ ]
	var keys : Array = instances . keys ( )
	keys . sort ( )
	for key in keys :
		var instance : RefCounted = instances [ int ( key ) ]
		if int ( instance . owner_seat_id ) == seat_id and instance . active :
			result . append ( instance )
	return result
func triggered_instances ( timing : String , event_context : Dictionary = { } ) -> Array :
	var candidates : Array = [ ]
	for key in instances . keys ( ) :
		var instance : RefCounted = instances [ int ( key ) ]
		if not instance . active or not instance . can_trigger ( timing , event_context ) :
			continue
		candidates . append ( instance )
	var turn_seat := -1
	if _host != null and _host . state . turn != null :
		turn_seat = int ( _host . state . turn . turn_seat_id )
	var order : Array = _host . seat_ring_counter_clockwise ( turn_seat ) if _host != null and turn_seat >= 0 else [ ]
	var ranked : Array = [ ]
	for instance in candidates :
		var rank := 0
		for index in range ( order . size ( ) ) :
			if int ( order [ index ] ) == int ( instance . owner_seat_id ) :
				rank = index
				break
		ranked . append ( {
			'instance' : instance ,
			'mandatory' : instance . mandatory ( ) ,
			'seat_rank' : rank ,
			'instance_id' : int ( instance . instance_id ) ,
		} )
	ranked . sort_custom ( func ( a : Dictionary , b : Dictionary ) -> bool :
		if bool ( a [ 'mandatory' ] ) != bool ( b [ 'mandatory' ] ) :
			return bool ( a [ 'mandatory' ] )
		if int ( a [ 'seat_rank' ] ) != int ( b [ 'seat_rank' ] ) :
			return int ( a [ 'seat_rank' ] ) < int ( b [ 'seat_rank' ] )
		return int ( a [ 'instance_id' ] ) < int ( b [ 'instance_id' ] )
	)
	var result : Array = [ ]
	for entry in ranked :
		result . append ( entry [ 'instance' ] )
	return result
func validate ( ) -> bool :
	if not load_errors . is_empty ( ) :
		return false
	return true
class SkillInstance extends RefCounted :
	var instance_id : int = -1
	var owner_seat_id : int = -1
	var definition_id : StringName = &''
	var skill_type : int = 0
	var is_mandatory : bool = false
	var active : bool = true
	var usage : Dictionary = { }
	var timings : PackedStringArray = PackedStringArray ( )
	var definition : RefCounted = null
	var _kernel_ref : WeakRef = null
	var kernel : RefCounted :
		get :
			return _kernel_ref . get_ref ( ) if _kernel_ref != null else null
		set ( value ) :
			_kernel_ref = weakref ( value ) if value != null else null
	func setup ( p_instance_id : int , p_owner_seat_id : int , p_definition : RefCounted ) -> void :
		instance_id = p_instance_id
		owner_seat_id = p_owner_seat_id
		definition = p_definition
		definition_id = p_definition . definition_id
		skill_type = int ( p_definition . skill_type )
		is_mandatory = bool ( p_definition . mandatory )
		timings = p_definition . timings
		active = true
		usage = { }
	func mandatory ( ) -> bool :
		return is_mandatory
	func has_timing ( timing : String ) -> bool :
		return timings . has ( timing )
	func can_trigger ( timing : String , _event_context : Dictionary ) -> bool :
		if not active :
			return false
		if not timings . has ( timing ) :
			return false
		if definition != null and bool ( definition . requires_lord ) :
			if _owner_is_lord ( ) == false :
				return false
		if definition != null and int ( definition . usage_limit ) == 3 :
			if usage_used ( 'game' ) >= 1 :
				return false
		return true
	func _owner_is_lord ( ) -> bool :
		if kernel == null :
			return false
		var player : RefCounted = kernel . store . player ( owner_seat_id )
		return player != null and bool ( player . is_lord )
	func _limit_key ( ) -> String :
		if definition == null :
			return 'unlimited'
		match int ( definition . usage_limit ) :
			1 :
				var turn_number := 0
				if kernel != null and kernel . state . turn != null :
					turn_number = int ( kernel . state . turn . turn_number )
				return 'turn=%d:seat=%d' % [ turn_number , owner_seat_id ]
			2 :
				var phase := -1
				var turn := 0
				if kernel != null and kernel . state . turn != null :
					phase = int ( kernel . state . turn . phase )
					turn = int ( kernel . state . turn . turn_number )
				return 'turn=%d:phase=%d:seat=%d' % [ turn , phase , owner_seat_id ]
			3 :
				return 'game:seat=%d' % owner_seat_id
			_ :
				return 'unlimited'
	func usage_used ( scope : String ) -> int :
		if scope == 'game' :
			return int ( usage . get ( 'game' , 0 ) )
		return int ( usage . get ( _limit_key ( ) , 0 ) )
	func note_used ( ) -> void :
		if definition == null :
			return
		if int ( definition . usage_limit ) == 0 :
			return
		var key := _limit_key ( )
		if key == 'unlimited' :
			return
		usage [ key ] = int ( usage . get ( key , 0 ) ) + 1
		if int ( definition . usage_limit ) == 3 :
			usage [ 'game' ] = int ( usage . get ( 'game' , 0 ) ) + 1
	func set_marker ( key : String , value : int ) -> void :
		usage [ 'marker:%s' % key ] = value
	func marker ( key : String ) -> int :
		return int ( usage . get ( 'marker:%s' % key , 0 ) )
	func to_dict ( ) -> Dictionary :
		var keys : Array = usage . keys ( )
		keys . sort ( )
		var usage_out := { }
		for key in keys :
			usage_out [ str ( key ) ] = int ( usage [ key ] )
		return {
			'instance_id' : instance_id ,
			'owner_seat_id' : owner_seat_id ,
			'definition_id' : String ( definition_id ) ,
			'skill_type' : skill_type ,
			'mandatory' : is_mandatory ,
			'active' : active ,
			'timings' : Array ( timings ) ,
			'usage' : usage_out ,
		}
