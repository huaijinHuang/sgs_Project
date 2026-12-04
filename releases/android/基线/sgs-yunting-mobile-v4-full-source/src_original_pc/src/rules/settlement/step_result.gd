extends RefCounted
const STATUS_OK := &'OK'
const STATUS_NEED_INPUT := &'NEED_INPUT'
const STATUS_ERROR := &'ERROR'
const STATUS_SPEC_GAP := &'SPEC_GAP'
var status : StringName = STATUS_OK
var error_code : StringName = &''
var message : String = ''
var request : RefCounted = null
static func make_ok ( ) -> RefCounted :
	var result : RefCounted = load ( 'res://src/rules/settlement/step_result.gd' ) . new ( )
	result . status = STATUS_OK
	return result
static func make_input ( request : RefCounted ) -> RefCounted :
	var result : RefCounted = load ( 'res://src/rules/settlement/step_result.gd' ) . new ( )
	result . status = STATUS_NEED_INPUT
	result . request = request
	return result
static func make_error ( p_error_code : StringName , p_message : String ) -> RefCounted :
	var result : RefCounted = load ( 'res://src/rules/settlement/step_result.gd' ) . new ( )
	result . status = STATUS_ERROR
	result . error_code = p_error_code
	result . message = p_message
	return result
static func make_spec_gap ( p_message : String ) -> RefCounted :
	var result : RefCounted = load ( 'res://src/rules/settlement/step_result.gd' ) . new ( )
	result . status = STATUS_SPEC_GAP
	result . error_code = &'SPEC_GAP'
	result . message = p_message
	return result
func to_dict ( ) -> Dictionary :
	return {
		'status' : String ( status ) ,
		'error_code' : String ( error_code ) ,
		'message' : message ,
		'has_request' : request != null ,
	}
