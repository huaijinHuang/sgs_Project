extends RefCounted
const DESIGN_SIZE := Vector2i ( 960 , 520 )
static func enabled ( ) -> bool :
	return OS . has_feature ( 'android' ) or OS . get_cmdline_user_args ( ) . has ( '--mobile-preview' )
static func configure ( window : Window ) -> void :
	window . content_scale_size = DESIGN_SIZE
	window . content_scale_mode = Window . CONTENT_SCALE_MODE_CANVAS_ITEMS
	window . content_scale_aspect = Window . CONTENT_SCALE_ASPECT_EXPAND
	if not OS . has_feature ( 'android' ) :
		window . size = Vector2i ( 1144 , 520 )
		for argument in OS . get_cmdline_user_args ( ) :
			if argument . begins_with ( '--preview-size=' ) :
				var dimensions := argument . trim_prefix ( '--preview-size=' ) . split ( 'x' )
				if dimensions . size ( ) == 2 and dimensions [ 0 ] . to_int ( ) > 0 and dimensions [ 1 ] . to_int ( ) > 0 :
					window . size = Vector2i ( dimensions [ 0 ] . to_int ( ) , dimensions [ 1 ] . to_int ( ) )
static func get_safe_area ( ) -> Rect2i :
	if DisplayServer . has_method ( 'get_safe_area' ) :
		return DisplayServer . call ( 'get_safe_area' )
	return DisplayServer . get_display_safe_area ( )
static func safe_rect ( canvas_size : Vector2 ) -> Rect2 :
	var screen := Vector2 ( DisplayServer . window_get_size ( ) )
	var safe := Rect2 ( get_safe_area ( ) )
	var left : float = 12.0
	var top : float = 6.0
	var right : float = 12.0
	var bottom : float = 6.0
	if screen . x > 0.0 and screen . y > 0.0 and safe . size . x > 0.0 and safe . size . y > 0.0 :
		left = maxf ( left , safe . position . x / screen . x * canvas_size . x )
		top = maxf ( top , safe . position . y / screen . y * canvas_size . y )
		right = maxf ( right , ( screen . x - safe . end . x ) / screen . x * canvas_size . x )
		bottom = maxf ( bottom , ( screen . y - safe . end . y ) / screen . y * canvas_size . y )
		for cutout in DisplayServer . get_display_cutouts ( ) :
			var rect : Rect2 = Rect2 ( cutout )
			if rect . position . x <= 8.0 and rect . end . x < screen . x * 0.25 :
				left = maxf ( left , rect . end . x / screen . x * canvas_size . x + 6.0 )
			if rect . end . x >= screen . x - 8.0 and rect . position . x > screen . x * 0.75 :
				right = maxf ( right , ( screen . x - rect . position . x ) / screen . x * canvas_size . x + 6.0 )
			if rect . position . y <= 8.0 and rect . end . y < screen . y * 0.2 :
				top = maxf ( top , rect . end . y / screen . y * canvas_size . y + 4.0 )
	if enabled ( ) :
		var aspect : float = canvas_size . x / maxf ( 1.0 , canvas_size . y )
		var side_pad : float = 24.0 if aspect >= 1.85 else 12.0
		left = maxf ( left , side_pad )
		right = maxf ( right , side_pad )
		top = maxf ( top , 6.0 )
		bottom = maxf ( bottom , 6.0 )
	return Rect2 ( left , top , maxf ( 320.0 , canvas_size . x - left - right ) , maxf ( 240.0 , canvas_size . y - top - bottom ) )
static func font_size ( requested : int ) -> int :
	if requested <= 11 : return 12
	if requested <= 12 : return 13
	return mini ( 64 , requested )
