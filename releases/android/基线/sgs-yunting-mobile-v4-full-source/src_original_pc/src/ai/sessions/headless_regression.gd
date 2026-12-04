extends RefCounted
const Full = preload ( 'res://src/rules/records/full_session_snapshot.gd' )
const Zones = preload ( 'res://src/rules/zones/zone_ids.gd' )
const DEFAULT_MAX_TICKS := 10000
static func run_to_end ( runner : RefCounted , max_ticks : int = DEFAULT_MAX_TICKS ) -> Dictionary :
	if runner == null or runner . session == null :
		return { 'ok' : false , 'error' : 'MISSING_SESSION' }
	var initial := check_state ( runner . session )
	if initial != '' : return _failure ( runner , initial , 0 )
	for index in range ( maxi ( 0 , max_ticks ) ) :
		if index > 0 and index % 100 == 0 :
			print ( 'F5 progress seed=%d ticks=%d turn=%d inputs=%d' % [ runner . session . rng . get_seed ( ) , index , runner . session . state . turn . turn_number , runner . session . state . input_seq ] )
		var tick : Dictionary = runner . tick ( )
		if not tick . get ( 'ok' , false ) : return _failure ( runner , str ( tick ) , index + 1 )
		var problem := check_state ( runner . session )
		if problem != '' : return _failure ( runner , problem , index + 1 )
		if tick . get ( 'status' ) == 'FINISHED' :
			var session : RefCounted = runner . session
			if session . state . victory == null or not session . state . victory . finished or session . state . termination_state != 2 or session . pending_request ( ) != null or not session . state . frames . is_empty ( ) or not session . zones . cards_in ( Zones . PROCESSING ) . is_empty ( ) :
				return _failure ( runner , 'INCOMPLETE_TERMINAL_CLEANUP' , index + 1 )
			if runner . writer . has_method ( 'seal' ) : runner . writer . seal ( session )
			return { 'ok' : true , 'ticks' : index + 1 , 'turns' : session . state . turn . turn_number ,
				'input_count' : session . state . input_seq , 'event_count' : session . journal . size ( ) ,
				'summaries' : Full . summaries ( session ) , 'victory' : session . state . victory . to_dict ( ) }
		if tick . get ( 'status' ) == 'NEED_INPUT' :
			return _failure ( runner , 'UNANSWERED_AUTOMATED_REQUEST' , index + 1 )
	return _failure ( runner , 'TICK_LIMIT_EXCEEDED' , maxi ( 0 , max_ticks ) )
static func check_state ( session : RefCounted ) -> String :
	var violations : PackedStringArray = session . zones . collect_invariant_violations ( )
	if not violations . is_empty ( ) : return 'INVARIANT:' + ';' . join ( violations )
	if session . zones . total_cards_in_zones ( ) != session . state . cards . size ( ) : return 'CARD_CONSERVATION'
	for player in session . state . players . values ( ) :
		if player . health > player . max_health :
			return 'PLAYER_STATE:%d' % player . seat_id
		if not player . alive and not session . zones . all_character_cards ( player . seat_id ) . is_empty ( ) :
			var in_death_settlement := false
			for frame in session . state . frames :
				if frame . has_method ( 'dead_seat_id' ) and frame . dead_seat_id ( ) == player . seat_id :
					in_death_settlement = true
					break
			if not in_death_settlement :
				return 'PLAYER_STATE:%d' % player . seat_id
	return ''
static func _failure ( runner : RefCounted , error : String , ticks : int ) -> Dictionary :
	var session : RefCounted = runner . session
	var request : RefCounted = session . pending_request ( )
	return { 'ok' : false , 'error' : error , 'ticks' : ticks , 'seed' : session . rng . get_seed ( ) ,
		'turn' : session . state . turn . to_dict ( ) , 'request' : request . to_line ( ) if request != null else 'none' ,
		'input_count' : session . state . input_seq , 'event_count' : session . journal . size ( ) }
