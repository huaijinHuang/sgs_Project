extends RefCounted
const Canonical = preload ( 'res://src/rules/records/canonical_codec.gd' )
const SCHEMA := 'f4b-file-1'
static func write_file ( path : String , value : Dictionary ) -> Dictionary :
	var file := FileAccess . open ( path + '.tmp' , FileAccess . WRITE )
	if file == null : return { 'ok' : false , 'error' : 'Cannot write %s: %s' % [ path , error_string ( FileAccess . get_open_error ( ) ) ] }
	file . store_string ( JSON . stringify ( { 'schema' : SCHEMA , 'digest' : Canonical . digest ( value ) , 'data' : Canonical . encode ( value ) } ) )
	file . flush ( )
	var status := file . get_error ( )
	file . close ( )
	if status != OK : return { 'ok' : false , 'error' : 'Write failed %s: %s' % [ path , error_string ( status ) ] }
	status = DirAccess . rename_absolute ( path + '.tmp' , path )
	return { 'ok' : status == OK , 'error' : '' if status == OK else 'Replace failed %s: %s' % [ path , error_string ( status ) ] }
static func read_file ( path : String ) -> Dictionary :
	var file := FileAccess . open ( path , FileAccess . READ )
	if file == null : return { 'ok' : false , 'error' : 'Cannot read %s: %s' % [ path , error_string ( FileAccess . get_open_error ( ) ) ] }
	var parser := JSON . new ( )
	var status := parser . parse ( file . get_as_text ( ) )
	file . close ( )
	if status != OK or not parser . data is Dictionary : return { 'ok' : false , 'error' : 'Invalid JSON: %s' % path }
	var envelope : Dictionary = parser . data
	if envelope . get ( 'schema' ) != SCHEMA : return { 'ok' : false , 'error' : 'Unsupported file schema' }
	var decoded := Canonical . decode ( envelope . get ( 'data' ) )
	if not decoded . ok or not decoded . get ( 'value' ) is Dictionary : return { 'ok' : false , 'error' : 'Invalid typed file data' }
	if Canonical . digest ( decoded . value ) != envelope . get ( 'digest' ) : return { 'ok' : false , 'error' : 'File digest mismatch' }
	return { 'ok' : true , 'value' : decoded . value }
