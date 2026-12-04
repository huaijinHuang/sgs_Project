extends RefCounted
const ERROR_NONE := &''
const STATUS_NEED_INPUT := &'NEED_INPUT'
const STATUS_FINISHED := &'FINISHED'
const STATUS_BUDGET_YIELD := &'BUDGET_YIELD'
const STATUS_SPEC_GAP := &'SPEC_GAP'
const STATUS_ERROR := &'ERROR'
const STATUS_TOKENS := [ 'NEED_INPUT' , 'FINISHED' , 'BUDGET_YIELD' , 'SPEC_GAP' , 'ERROR' ]
var status : StringName = STATUS_NEED_INPUT
var error_code : StringName = ERROR_NONE
var message : String = ''
var steps : int = 0
var revision : int = 0
var journal_seq : int = 0
var request : RefCounted = null
var victory : RefCounted = null
func is_finished ( ) -> bool :
	return status == STATUS_FINISHED
func needs_input ( ) -> bool :
	return status == STATUS_NEED_INPUT
func is_boundary ( ) -> bool :
	return status == STATUS_NEED_INPUT or status == STATUS_FINISHED
func to_dict ( ) -> Dictionary :
	return {
		'status' : String ( status ) ,
		'error_code' : String ( error_code ) ,
		'message' : message ,
		'steps' : steps ,
		'revision' : revision ,
		'journal_seq' : journal_seq ,
		'request_id' : String ( request . request_id ) if request != null else '' ,
		'finished' : victory != null ,
	}
func to_line ( ) -> String :
	var parts := PackedStringArray ( )
	parts . append ( 'status=%s' % String ( status ) )
	parts . append ( 'steps=%d' % steps )
	parts . append ( 'rev=%d' % revision )
	parts . append ( 'journal=%d' % journal_seq )
	if request != null :
		parts . append ( '| %s' % request . to_line ( ) )
	if victory != null :
		parts . append ( '| victory %s' % victory . to_line ( ) )
	if message != '' :
		parts . append ( '| %s' % message )
	return ' ' . join ( parts )
