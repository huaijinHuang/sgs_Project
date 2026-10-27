extends 'res://src/rules/records/compact_record_writer.gd'
var _random_count : int = 0
func begin ( session : RefCounted , controllers : Dictionary ) -> void :
	record = { 'schema' : 'f6-random-record-1' , 'initial' : Full . export_session ( session ) ,
		'controllers' : controllers . duplicate ( true ) , 'inputs' : [ ] , 'operations' : [ ] , 'final' : { } , 'final_rng' : { } }
	_random_count = 0
func note_random ( operation : Dictionary ) -> void :
	record . operations . append ( operation . duplicate ( true ) )
	_random_count += 1
func note_input ( session : RefCounted , raw : Dictionary , normalized : Dictionary , request_digest : String , before : Dictionary ) -> void :
	super . note_input ( session , raw , normalized , request_digest , before )
	record . inputs [ -1 ] [ 'random_count' ] = _random_count
	_random_count = 0
func seal ( session : RefCounted ) -> void :
	super . seal ( session )
	record [ 'final_rng' ] = session . rng . snapshot ( )
