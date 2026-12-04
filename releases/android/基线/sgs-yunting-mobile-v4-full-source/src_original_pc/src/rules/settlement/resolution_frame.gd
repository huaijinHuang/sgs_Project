extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const ChoiceRequestScript = preload ( 'res://src/rules/settlement/choice_request.gd' )
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . TURN
var parent_frame_id : int = -1
var step_cursor : int = 0
var source_seat_id : int = -1
var target_seat_ids : Array = [ ]
var target_cursor : int = 0
var processing_card_ids : Array = [ ]
var local : Dictionary = { }
var processed_tokens : Dictionary = { }
var done : bool = false
var result_code : StringName = &''
var _host_ref : WeakRef = null
var host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
func initialize ( p_host : RefCounted ) -> void :
	host = p_host
	_setup ( )
func _setup ( ) -> void :
	pass
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func step_name ( ) -> String :
	return 'STEP_%d' % step_cursor
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var result : RefCounted = StepResultScript . new ( )
	result . error_code = &'FRAME_NOT_IMPLEMENTED'
	result . message = '结算帧未实现 step()：%s' % kind_token ( )
	result . status = StepResultScript . STATUS_ERROR
	return result
func handle_decision ( decision : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	var result : RefCounted = StepResultScript . new ( )
	result . error_code = &'FRAME_REJECTS_DECISION'
	result . message = '结算帧不接受答复：%s' % kind_token ( )
	result . status = StepResultScript . STATUS_ERROR
	return result
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'target_seat_ids' : Array ( target_seat_ids ) ,
		'target_cursor' : target_cursor ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'processed_tokens' : processed_tokens . duplicate ( true ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : _serializable_local ( ) ,
	}
func _serializable_local ( ) -> Dictionary :
	var result := { }
	var keys : Array = local . keys ( )
	keys . sort ( )
	for key in keys :
		var value : Variant = local [ key ]
		if value is Array :
			result [ String ( key ) ] = Array ( value )
		elif value is Dictionary :
			result [ String ( key ) ] = ( value as Dictionary ) . duplicate ( true )
		else :
			result [ String ( key ) ] = value
	return result
func on_request_overtaken ( ) -> void :
	pass
func needs_reask ( ) -> bool :
	return false
func make_request ( p_kind : int ) -> RefCounted :
	var request : RefCounted = ChoiceRequestScript . new ( )
	request . kind = p_kind
	request . frame_id = frame_id
	request . revision = int ( host . state_revision ( ) )
	return request
func publish_request ( request : RefCounted ) -> RefCounted :
	return host . publish_request ( self , request )
