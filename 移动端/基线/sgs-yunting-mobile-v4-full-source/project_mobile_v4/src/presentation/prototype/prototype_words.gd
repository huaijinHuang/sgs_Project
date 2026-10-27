extends RefCounted
static var _texts : Dictionary = { }
static var _options : Dictionary = { }
static func text ( key : String ) -> String :
	if _texts . is_empty ( ) :
		var data : Variant = JSON . parse_string ( FileAccess . get_file_as_string ( 'res://data/text/prototype_text_zh.json' ) )
		if data is Dictionary :
			_texts = data . get ( 'texts' , { } )
			_options = data . get ( 'options' , { } )
	return str ( _texts . get ( key , key ) )
static func option ( value : Variant ) -> String :
	text ( 'prototype.option_unknown' )
	return str ( _options . get ( str ( value ) , str ( value ) if value is int or value is float else text ( 'prototype.option_unknown' ) ) )
