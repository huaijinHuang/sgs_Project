extends RefCounted
const DESIGN_SIZE := Vector2i ( 1280 , 800 )
static func enabled ( ) -> bool :
	return OS . has_feature ( 'android' ) or OS . get_cmdline_user_args ( ) . has ( '--mobile-preview' )
static func configure ( window : Window ) -> void :
	window . content_scale_size = DESIGN_SIZE
	window . content_scale_mode = Window . CONTENT_SCALE_MODE_CANVAS_ITEMS
	window . content_scale_aspect = Window . CONTENT_SCALE_ASPECT_EXPAND
	if not OS . has_feature ( 'android' ) :
		window . size = Vector2i ( 1200 , 540 )
		for argument in OS . get_cmdline_user_args ( ) :
			if argument . begins_with ( '--preview-size=' ) :
				var dimensions := argument . trim_prefix ( '--preview-size=' ) . split ( 'x' )
				if dimensions . size ( ) == 2 and dimensions [ 0 ] . to_int ( ) > 0 and dimensions [ 1 ] . to_int ( ) > 0 :
					window . size = Vector2i ( dimensions [ 0 ] . to_int ( ) , dimensions [ 1 ] . to_int ( ) )
static func font_size ( requested : int ) -> int :
	return maxi ( 16 , requested )
