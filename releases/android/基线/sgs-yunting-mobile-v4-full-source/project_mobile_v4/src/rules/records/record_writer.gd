extends RefCounted
const Full = preload ( 'res://src/rules/records/full_session_snapshot.gd' )
const Canonical = preload ( 'res://src/rules/records/canonical_codec.gd' )
var record : Dictionary = { }
var requires_input_summaries : bool = true
func begin ( session : RefCounted , controllers : Dictionary ) -> void :
	record = { 'schema' : 'f4b-record-1' , 'initial' : Full . export_session ( session ) ,
		'controllers' : controllers . duplicate ( true ) , 'inputs' : [ ] , 'operations' : [ ] , 'final' : Full . summaries ( session ) }
func note_advance ( session : RefCounted , budget : int , status : String ) -> void :
	record . operations . append ( { 'op' : 'advance' , 'budget' : budget , 'status' : status , 'after' : Full . summaries ( session ) } )
	record . final = Full . summaries ( session )
func note_input ( session : RefCounted , raw : Dictionary , normalized : Dictionary , request_digest : String , before : Dictionary ) -> void :
	var entry := { 'input_seq' : session . state . input_seq , 'raw' : raw . duplicate ( true ) , 'normalized' : normalized . duplicate ( true ) ,
		'request_digest' : request_digest , 'before' : before , 'after' : Full . summaries ( session ) }
	record . inputs . append ( entry )
	record . operations . append ( { 'op' : 'input' , 'index' : record . inputs . size ( ) - 1 } )
	record . final = entry . after . duplicate ( true )
func export_record ( ) -> Dictionary :
	var result := record . duplicate ( true )
	result [ 'digest' ] = Canonical . digest ( record )
	return result
