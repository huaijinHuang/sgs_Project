extends RefCounted
static var _texts : Dictionary = { }
static func text ( key : String ) -> String :
	if _texts . is_empty ( ) : _texts = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/text/ui_text_zh.json' ) )
	return str ( _texts . get ( key , key ) )
