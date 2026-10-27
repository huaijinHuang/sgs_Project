extends RefCounted
const ERROR_NONE := &''
const ERROR_NO_SESSION := &'NO_SESSION'
const ERROR_NO_PENDING_REQUEST := &'NO_PENDING_REQUEST'
const ERROR_WRONG_SEAT := &'WRONG_SEAT'
const ERROR_STALE_REQUEST_ID := &'STALE_REQUEST_ID'
const ERROR_STALE_REVISION := &'STALE_REVISION'
const ERROR_STALE_TOKEN := &'STALE_TOKEN'
const ERROR_ALREADY_ANSWERED := &'ALREADY_ANSWERED'
const ERROR_WRONG_KIND := &'WRONG_KIND'
const ERROR_MALFORMED_INPUT := &'MALFORMED_INPUT'
const ERROR_CARD_NOT_CANDIDATE := &'CARD_NOT_CANDIDATE'
const ERROR_TARGET_NOT_CANDIDATE := &'TARGET_NOT_CANDIDATE'
const ERROR_COUNT_OUT_OF_RANGE := &'COUNT_OUT_OF_RANGE'
const ERROR_OPTION_NOT_CANDIDATE := &'OPTION_NOT_CANDIDATE'
const ERROR_SEAT_NOT_ALIVE := &'SEAT_NOT_ALIVE'
const ERROR_RULE_REJECTED := &'RULE_REJECTED'
const ERROR_NO_ACTIVE_FRAME := &'NO_ACTIVE_FRAME'
const ERROR_PROTOCOL_MISMATCH := &'PROTOCOL_MISMATCH'
const ERROR_CROSS_SESSION := &'CROSS_SESSION'
var accepted : bool = false
var error_code : StringName = ERROR_NONE
var message : String = ''
var request_id : StringName = &''
var request_seq : int = 0
var seat_id : int = -1
var revision_before : int = 0
var revision_after : int = 0
var input_seq : int = 0
var based_on_revision : int = 0
var decision : Dictionary = { }
func reject ( p_error_code : StringName , p_message : String , p_revision : int ) -> void :
	accepted = false
	error_code = p_error_code
	message = p_message
	revision_before = p_revision
	revision_after = p_revision
func accept ( p_request_id : StringName , p_request_seq : int , p_seat_id : int ) -> void :
	accepted = true
	error_code = ERROR_NONE
	message = ''
	request_id = p_request_id
	request_seq = p_request_seq
	seat_id = p_seat_id
func to_dict ( ) -> Dictionary :
	return {
		'accepted' : accepted ,
		'error_code' : String ( error_code ) ,
		'message' : message ,
		'request_id' : String ( request_id ) ,
		'request_seq' : request_seq ,
		'seat_id' : seat_id ,
		'revision_before' : revision_before ,
		'revision_after' : revision_after ,
		'based_on_revision' : based_on_revision ,
		'input_seq' : input_seq ,
		'decision' : decision . duplicate ( true ) ,
	}
