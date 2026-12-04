extends RefCounted
const F2Enums = preload ( 'res://src/data/f2_enums.gd' )
const EventJournalScript = preload ( 'res://src/rules/records/event_journal.gd' )
const StepResultScript = preload ( 'res://src/rules/settlement/step_result.gd' )
const STEP_ASK := 0
const STEP_RESOLVE := 1
const STEP_DONE := 2
var frame_id : int = -1
var kind : int = F2Enums . FrameKind . EFFECT_CHOICE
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
func kind_token ( ) -> String :
	return F2Enums . frame_kind_token ( kind )
func frame_type ( ) -> String :
	return kind_token ( )
func frame_schema ( ) -> String :
	return F2Enums . frame_schema_of ( frame_type ( ) )
func step_name ( ) -> String :
	match step_cursor :
		STEP_ASK :
			return 'EFFECT_CHOICE_ASK'
		STEP_RESOLVE :
			return 'EFFECT_CHOICE_RESOLVE'
		_ :
			return 'EFFECT_CHOICE_DONE'
func decision ( ) -> Dictionary :
	return local . get ( 'decision' , { } )
func step ( ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	match step_cursor :
		STEP_ASK :
			return _step_ask ( )
		STEP_RESOLVE :
			step_cursor = STEP_DONE
			done = true
			result_code = &'effect_choice_answered'
			return StepResultScript . make_ok ( )
		_ :
			done = true
			return StepResultScript . make_ok ( )
func _step_ask ( ) -> RefCounted :
	if bool ( local . get ( 'request_published' , false ) ) :
		step_cursor = STEP_RESOLVE
		return StepResultScript . make_ok ( )
	var request : RefCounted = host . make_choice_for_frame ( self )
	request . kind = int ( local . get ( 'choice_kind' , F2Enums . ChoiceKind . CHOOSE_CARDS ) )
	request . seat_id = int ( local . get ( 'seat_id' , source_seat_id ) )
	request . card_candidates = Array ( local . get ( 'card_candidates' , [ ] ) )
	request . target_candidates = Array ( local . get ( 'target_candidates' , [ ] ) )
	request . options = Array ( local . get ( 'options' , [ ] ) )
	request . min_count = int ( local . get ( 'min_count' , 0 ) )
	request . max_count = int ( local . get ( 'max_count' , 0 ) )
	request . min_targets = int ( local . get ( 'min_targets' , 0 ) )
	request . max_targets = int ( local . get ( 'max_targets' , 0 ) )
	request . can_pass = bool ( local . get ( 'can_pass' , false ) )
	request . context = ( local . get ( 'context' , { } ) as Dictionary ) . duplicate ( true )
	host . publish_request ( self , request )
	local [ 'request_published' ] = true
	step_cursor = STEP_RESOLVE
	return StepResultScript . make_input ( request )
func handle_decision ( decision_input : Dictionary ) -> RefCounted :
	if host == null or host . is_closed ( ) :
		return StepResultScript . make_error ( &'HOST_RELEASED' , '结算宿主已关闭或释放' )
	local [ 'decision' ] = decision_input . duplicate ( true )
	step_cursor = STEP_RESOLVE
	return StepResultScript . make_ok ( )
func on_request_overtaken ( ) -> void :
	local . erase ( 'decision' )
	local [ 'request_published' ] = false
func cursor_state ( ) -> Dictionary :
	return {
		'frame_id' : frame_id ,
		'kind' : kind_token ( ) ,
		'frame_type' : frame_type ( ) ,
		'frame_schema' : frame_schema ( ) ,
		'parent_frame_id' : parent_frame_id ,
		'step_cursor' : step_cursor ,
		'step_name' : step_name ( ) ,
		'source_seat_id' : source_seat_id ,
		'processing_card_ids' : Array ( processing_card_ids ) ,
		'done' : done ,
		'result_code' : String ( result_code ) ,
		'local' : local . duplicate ( true ) ,
	}
