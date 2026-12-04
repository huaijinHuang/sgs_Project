extends 'res://src/rules/records/record_writer.gd'
const SCHEMA := 'f5-record-1'
func _init ( ) -> void :
	requires_input_summaries = false
func begin ( session : RefCounted , controllers : Dictionary ) -> void :
	record = { 'schema' : SCHEMA , 'initial' : Full . export_session ( session ) ,
		'controllers' : controllers . duplicate ( true ) , 'inputs' : [ ] , 'operations' : [ ] , 'final' : { } }
func note_advance ( _session : RefCounted , budget : int , status : String ) -> void :
	record . operations . append ( { 'op' : 'advance' , 'budget' : budget , 'status' : status } )
func note_input ( session : RefCounted , raw : Dictionary , normalized : Dictionary , request_digest : String , _before : Dictionary ) -> void :
	record . inputs . append ( { 'input_seq' : session . state . input_seq , 'raw' : raw . duplicate ( true ) ,
		'normalized' : normalized . duplicate ( true ) , 'request_digest' : request_digest } )
	record . operations . append ( { 'op' : 'input' , 'index' : record . inputs . size ( ) - 1 } )
func seal ( session : RefCounted ) -> void :
	record . final = Full . summaries ( session )
