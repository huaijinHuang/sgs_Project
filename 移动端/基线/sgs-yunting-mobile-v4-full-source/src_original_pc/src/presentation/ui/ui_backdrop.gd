extends Control
const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
var background_texture : Texture2D
var table_mode : bool = false
var dimming : float = Visuals . DEFAULT_DIMMING
func set_dimming ( value : float ) -> void :
	dimming = clampf ( value , 0.0 , 0.65 )
	queue_redraw ( )
func set_background ( texture : Texture2D ) -> void :
	background_texture = texture
	queue_redraw ( )
func _ready ( ) -> void :
	mouse_filter = Control . MOUSE_FILTER_IGNORE
	resized . connect ( queue_redraw )
func _draw ( ) -> void :
	draw_rect ( Rect2 ( Vector2 . ZERO , size ) , Visuals . BACKGROUND )
	if background_texture != null :
		if size . x <= 0 or size . y <= 0 : return
		var image_size := background_texture . get_size ( )
		var scale := maxf ( size . x / image_size . x , size . y / image_size . y )
		var source_size := size / scale
		var source := Rect2 ( ( image_size - source_size ) * 0.5 , source_size )
		draw_texture_rect_region ( background_texture , Rect2 ( Vector2 . ZERO , size ) , source )
		draw_rect ( Rect2 ( Vector2 . ZERO , size ) , Color ( 0 , 0 , 0 , dimming ) )
		_draw_table_frame ( )
		return
	for band in range ( 80 ) :
		var shade := Visuals . BACKGROUND . lerp ( Visuals . HOVER , 0.62 * ( 1.0 - float ( band ) / 79 ) )
		draw_rect ( Rect2 ( 0 , size . y * band / 80.0 , size . x , size . y / 80.0 + 2 ) , shade )
	var moon := Vector2 ( size . x * 0.83 , size . y * 0.25 )
	for ring in range ( 8 , 0 , -1 ) :
		draw_circle ( moon , 54 + ring * 9 , Color ( Visuals . GOLD , 0.006 ) )
	draw_circle ( moon , 52 , Color ( Visuals . GOLD , 0.08 if table_mode else 0.2 ) )
	draw_arc ( moon , 60 , - PI * 0.8 , PI * 0.5 , 80 , Color ( Visuals . GOLD , 0.18 ) , 1 , true )
	for layer in range ( 5 ) :
		var points := PackedVector2Array ( [ Vector2 ( 0 , size . y ) ] )
		for step in range ( 97 ) :
			var x := size . x * step / 96.0
			var wave := step / 8.0
			var y := size . y * ( 0.48 + layer * 0.09 ) + ( sin ( wave * 0.7 + layer * 2 ) + sin ( wave * 2.3 + layer ) * 0.22 + sin ( wave * 4.2 ) * 0.08 ) * size . y * ( 0.09 - layer * 0.009 )
			points . append ( Vector2 ( x , y ) )
		points . append ( size )
		draw_colored_polygon ( points , Visuals . LANDSCAPE_FAR . lerp ( Visuals . LANDSCAPE_NEAR , layer / 4.0 ) )
		if layer < 2 : draw_polyline ( points . slice ( 1 , points . size ( ) - 1 ) , Color ( Visuals . MUTED , 0.08 ) , 1 , true )
	_draw_clouds ( )
	draw_line ( Vector2 ( 40 , 82 ) , Vector2 ( size . x - 40 , 82 ) , Color ( Visuals . GOLD , 0.22 ) , 1 )
	for x in [ 20.0 , size . x - 20 ] :
		draw_line ( Vector2 ( x , 22 ) , Vector2 ( x , size . y - 22 ) , Color ( Visuals . GOLD , 0.09 ) , 1 )
	_draw_table_frame ( )
func _draw_table_frame ( ) -> void :
	if not table_mode : return
	draw_rect ( Rect2 ( 0 , 0 , size . x , 104 ) , Visuals . RECESSED )
	draw_line ( Vector2 ( 24 , 103 ) , Vector2 ( size . x - 24 , 103 ) , Color ( Visuals . GOLD , 0.4 ) , 1 , true )
	var dock_top := size . y - 316
	draw_rect ( Rect2 ( 0 , dock_top , size . x , 316 ) , Color ( Visuals . RECESSED , 0.96 ) )
	draw_line ( Vector2 ( 24 , dock_top ) , Vector2 ( size . x - 24 , dock_top ) , Color ( Visuals . BORDER , 0.8 ) , 1 , true )
	var center := Vector2 ( size . x * 0.5 , ( 104 + dock_top ) * 0.5 )
	for radius in [ 72.0 , 78.0 ] :
		draw_arc ( center , radius , 0 , TAU , 96 , Color ( Visuals . GOLD , 0.055 ) , 1 , true )
	for index in range ( 24 ) :
		var angle := index * TAU / 24
		var radial := Vector2 . from_angle ( angle )
		var length := 9.0 if index % 3 == 0 else 4.0
		draw_line ( center + radial * 84 , center + radial * ( 84 + length ) , Color ( Visuals . GOLD , 0.09 ) , 1 , true )
	for side in [ -1 , 1 ] :
		var x : float = size . x * 0.5 + side * 142
		draw_line ( Vector2 ( x , center . y ) , Vector2 ( x + side * 65 , center . y ) , Color ( Visuals . GOLD , 0.1 ) , 1 , true )
	for x in [ 24.0 , size . x - 24 ] :
		var direction := 1 if x < size . x * 0.5 else -1
		for y in [ 116.0 , dock_top - 12 ] :
			var down := 1 if y < center . y else -1
			draw_line ( Vector2 ( x , y ) , Vector2 ( x + direction * 24 , y ) , Color ( Visuals . GOLD , 0.4 ) , 1 , true )
			draw_line ( Vector2 ( x , y ) , Vector2 ( x , y + down * 16 ) , Color ( Visuals . GOLD , 0.4 ) , 1 , true )
func _draw_clouds ( ) -> void :
	for side in [ -1 , 1 ] :
		for row in range ( 4 ) :
			var origin := Vector2 ( size . x * ( 0.08 if side == -1 else 0.92 ) , size . y * ( 0.24 + row * 0.115 ) )
			var points := PackedVector2Array ( )
			for index in range ( 65 ) :
				var t := float ( index ) / 64
				var radius := 26 * ( 1 - t * 0.7 )
				var angle := t * TAU * 1.6
				points . append ( origin + Vector2 ( side * ( cos ( angle ) * radius + t * 80 ) , sin ( angle ) * radius * 0.45 ) )
			draw_polyline ( points , Color ( Visuals . MUTED , 0.06 ) , 1 , true )
			draw_line ( origin + Vector2 ( side * 35 , 14 ) , origin + Vector2 ( side * 150 , 14 ) , Color ( Visuals . GOLD , 0.045 ) , 1 , true )
