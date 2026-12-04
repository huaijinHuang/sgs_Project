extends RefCounted
enum StepStatus {
	DONE ,
	WAIT ,
	ERROR ,
}
const IMPLEMENTED := true
var _host_ref : WeakRef = null
var host : RefCounted :
	get :
		return _host_ref . get_ref ( ) if _host_ref != null else null
	set ( value ) :
		_host_ref = weakref ( value ) if value != null else null
var context : Dictionary = { }
var done : bool = false
var waiting : bool = false
var result : Dictionary = { }
var error_code : StringName = &''
var error_message : String = ''
func initialize ( p_host : RefCounted , p_context : Dictionary ) -> void :
	host = p_host
	context = p_context . duplicate ( true )
	done = false
	waiting = false
	result = { }
	error_code = &''
	error_message = ''
func effect_id ( ) -> StringName :
	return &''
func interactive ( ) -> bool :
	return false
func response_requirement ( ) -> StringName :
	return &''
func response_label ( ) -> String :
	var need := response_requirement ( )
	if need == &'' :
		return ''
	return '打出「%s」' % String ( need )
func resolve ( _p_context : Dictionary ) -> Dictionary :
	if not require_live_host ( ) :
		return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
	return { 'ok' : true , 'error' : '' }
func prepare_global ( _p_context : Dictionary ) -> Dictionary :
	if not require_live_host ( ) :
		return { 'ok' : false , 'code' : 'HOST_RELEASED' , 'error' : error_message }
	return { 'ok' : true }
func require_live_host ( ) -> bool :
	if host != null and not host . is_closed ( ) :
		return true
	error_code = &'HOST_RELEASED'
	error_message = '牌效宿主已关闭或释放'
	return false
func step ( ) -> int :
	if not require_live_host ( ) :
		return StepStatus . ERROR
	done = true
	return StepStatus . DONE
func on_response_declined ( ) -> void :
	done = true
func on_response_made ( _card_ids : Array ) -> void :
	pass
func target_seat_id ( ) -> int :
	return int ( context . get ( 'target_seat_id' , -1 ) )
func source_seat_id ( ) -> int :
	return int ( context . get ( 'source_seat_id' , -1 ) )
func card_id ( ) -> int :
	return int ( context . get ( 'card_id' , -1 ) )
func scope_id ( ) -> int :
	return int ( context . get ( 'scope_id' , -1 ) )
func attribute ( ) -> int :
	return int ( context . get ( 'attribute' , 0 ) )
