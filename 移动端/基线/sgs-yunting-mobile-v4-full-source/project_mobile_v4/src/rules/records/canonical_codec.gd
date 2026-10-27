extends RefCounted
static func encode ( value : Variant ) -> Variant :
	match typeof ( value ) :
		TYPE_NIL : return [ 'nil' ]
		TYPE_BOOL : return [ 'bool' , value ]
		TYPE_INT : return [ 'int' , str ( value ) ]
		TYPE_FLOAT : return [ 'float' , str ( value ) ]
		TYPE_STRING , TYPE_STRING_NAME : return [ 'str' , String ( value ) ]
		TYPE_ARRAY :
			var items : Array = [ ]
			for item in value : items . append ( encode ( item ) )
			return [ 'array' , items ]
		TYPE_DICTIONARY :
			var ordered : Array = [ ]
			for key in value :
				var encoded_key : Variant = encode ( key )
				ordered . append ( [ JSON . stringify ( encoded_key ) , [ encoded_key , encode ( value [ key ] ) ] ] )
			ordered . sort_custom ( func ( a : Array , b : Array ) -> bool : return a [ 0 ] < b [ 0 ] )
			var pairs : Array = [ ]
			for entry in ordered : pairs . append ( entry [ 1 ] )
			return [ 'dict' , pairs ]
	return [ 'unsupported' ]
static func decode ( value : Variant ) -> Dictionary :
	if not value is Array or value . is_empty ( ) : return { 'ok' : false , 'error' : 'Invalid typed value' }
	var tag : Variant = value [ 0 ]
	if tag == 'nil' and value . size ( ) == 1 : return { 'ok' : true , 'value' : null }
	if value . size ( ) != 2 : return { 'ok' : false , 'error' : 'Invalid typed arity' }
	var body : Variant = value [ 1 ]
	match tag :
		'bool' :
			if body is bool : return { 'ok' : true , 'value' : body }
		'int' :
			if body is String and body . is_valid_int ( ) and str ( int ( body ) ) == body :
				return { 'ok' : true , 'value' : int ( body ) }
		'float' :
			if body is String and body . is_valid_float ( ) : return { 'ok' : true , 'value' : float ( body ) }
		'str' :
			if body is String : return { 'ok' : true , 'value' : body }
		'array' , 'dict' :
			if not body is Array : return { 'ok' : false , 'error' : 'Invalid container' }
			var items : Array = [ ]
			var mapping := { }
			for item in body :
				if tag == 'array' :
					var decoded := decode ( item )
					if not decoded . ok : return decoded
					items . append ( decoded . value )
				else :
					if not item is Array or item . size ( ) != 2 : return { 'ok' : false , 'error' : 'Invalid pair' }
					var key := decode ( item [ 0 ] )
					var val := decode ( item [ 1 ] )
					if not key . ok or not val . ok : return { 'ok' : false , 'error' : 'Invalid pair value' }
					if not ( key . value is String or key . value is int ) or mapping . has ( key . value ) :
						return { 'ok' : false , 'error' : 'Invalid or duplicate dictionary key' }
					mapping [ key . value ] = val . value
			return { 'ok' : true , 'value' : items if tag == 'array' else mapping }
	return { 'ok' : false , 'error' : 'Unsupported typed value' }
static func digest ( value : Variant ) -> String :
	return JSON . stringify ( encode ( value ) ) . sha256_text ( )
