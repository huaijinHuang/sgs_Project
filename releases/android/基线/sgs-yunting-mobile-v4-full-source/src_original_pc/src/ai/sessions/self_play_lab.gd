extends RefCounted
const Regression = preload ( 'res://src/ai/sessions/headless_regression.gd' )
const Full = preload ( 'res://src/rules/records/full_session_snapshot.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
static func run ( runner : RefCounted , max_ticks : int = 10000 ) -> Dictionary :
	if runner == null or runner . session == null : return { 'ok' : false , 'error' : 'MISSING_SESSION' }
	var problem := Regression . check_state ( runner . session )
	if problem != '' : return { 'ok' : false , 'error' : problem }
	for controller in runner . registry . controllers . values ( ) :
		if controller . has_method ( 'public_event_cursor' ) and int ( controller . think_delay_ms ) != 0 : return { 'ok' : false , 'error' : 'SELF_PLAY_REQUIRES_ZERO_DELAY' }
	var rows : Array = [ ]
	for player in runner . session . state . players . values ( ) :
		var controller : RefCounted = runner . registry . controllers . get ( player . seat_id )
		rows . append ( { 'seat' : player . seat_id , 'identity' : String ( player . identity_id ) , 'camp' : String ( player . camp_id ) , 'policy' : controller . snapshot ( ) if controller != null else { } } )
	var started := Time . get_ticks_usec ( )
	var base_memory := int ( Performance . get_monitor ( Performance . MEMORY_STATIC ) )
	var peak_memory := base_memory
	var tick_times : Array = [ ]
	var invariant_us := 0
	for index in range ( maxi ( 0 , max_ticks ) ) :
		var tick_start := Time . get_ticks_usec ( )
		var tick : Dictionary = runner . tick ( )
		tick_times . append ( Time . get_ticks_usec ( ) - tick_start )
		peak_memory = maxi ( peak_memory , int ( Performance . get_monitor ( Performance . MEMORY_STATIC ) ) )
		if not tick . get ( 'ok' , false ) : return { 'ok' : false , 'error' : str ( tick ) , 'ticks' : index + 1 , 'seed' : runner . session . rng . get_seed ( ) }
		var invariant_start := Time . get_ticks_usec ( )
		problem = Regression . check_state ( runner . session )
		invariant_us += Time . get_ticks_usec ( ) - invariant_start
		if problem != '' : return { 'ok' : false , 'error' : problem , 'ticks' : index + 1 }
		if tick . get ( 'status' ) == 'NEED_INPUT' : return { 'ok' : false , 'error' : 'UNANSWERED_AUTOMATED_REQUEST' }
		if tick . get ( 'status' ) == 'FINISHED' :
			var session : RefCounted = runner . session
			if session . state . victory == null or not session . state . victory . finished or session . state . termination_state != 2 or session . pending_request ( ) != null or not session . state . frames . is_empty ( ) or not session . zones . cards_in ( Zones . PROCESSING ) . is_empty ( ) : return { 'ok' : false , 'error' : 'INCOMPLETE_TERMINAL_CLEANUP' }
			var seal_start := Time . get_ticks_usec ( )
			if runner . writer . has_method ( 'seal' ) : runner . writer . seal ( session )
			var seal_us := Time . get_ticks_usec ( ) - seal_start
			var summary_start := Time . get_ticks_usec ( )
			var terminal_summaries : Dictionary = runner . writer . record . final . duplicate ( true ) if runner . writer . has_method ( 'seal' ) else Full . summaries ( session )
			var summary_us := Time . get_ticks_usec ( ) - summary_start
			var result := { 'ok' : true , 'seed' : session . rng . get_seed ( ) , 'seats' : rows . size ( ) , 'ticks' : index + 1 ,
				'turns' : session . state . turn . turn_number , 'inputs' : session . state . input_seq , 'events' : session . journal . size ( ) ,
				'elapsed_us' : Time . get_ticks_usec ( ) - started , 'victory' : session . state . victory . to_dict ( ) ,
				'summaries' : terminal_summaries , 'participants' : rows ,
				'memory_static_base_bytes' : base_memory , 'memory_static_peak_bytes' : peak_memory ,
				'memory_static_delta_bytes' : peak_memory - base_memory ,
				'decision_us' : distribution ( runner . decision_times_us ) , 'tick_us' : distribution ( tick_times ) }
			if runner . profiling_enabled :
				result [ 'profile_us' ] = runner . profile_us . duplicate ( )
				result . profile_us [ 'strict_invariants' ] = invariant_us
				result . profile_us [ 'terminal_seal' ] = seal_us
				result . profile_us [ 'terminal_summaries' ] = summary_us
			return result
	return { 'ok' : false , 'error' : 'TICK_LIMIT_EXCEEDED' , 'seed' : runner . session . rng . get_seed ( ) , 'ticks' : maxi ( 0 , max_ticks ) }
static func distribution ( values : Array ) -> Dictionary :
	if values . is_empty ( ) : return { 'count' : 0 , 'mean' : 0.0 , 'p95' : 0 , 'max' : 0 }
	var sorted := values . duplicate ( )
	sorted . sort ( )
	var total := 0.0
	for value in sorted : total += float ( value )
	return { 'count' : sorted . size ( ) , 'mean' : total / sorted . size ( ) , 'p95' : sorted [ mini ( sorted . size ( ) - 1 , int ( ceil ( sorted . size ( ) * 0.95 ) ) - 1 ) ] , 'max' : sorted [ -1 ] }
