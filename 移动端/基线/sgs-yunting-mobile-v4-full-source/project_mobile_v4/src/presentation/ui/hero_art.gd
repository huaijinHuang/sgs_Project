extends Control
const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
var tint := Color ( '497b73' )
var health : int = -999
var max_health : int = 4
var alive : bool = true
var portrait_height : float = 100.0
var sidebar_width : float = 0.0
var portrait_rect := Rect2 ( )
func _ready ( ) -> void :
	mouse_filter = Control . MOUSE_FILTER_IGNORE
	resized . connect ( queue_redraw )
func _draw ( ) -> void :
	if sidebar_width > 0 :
		_draw_sidebar ( )
		return
	var color := tint if alive else Visuals . TEXT_DISABLED
	draw_rect ( Rect2 ( 5 , 5 , size . x - 10 , portrait_height ) , Color ( color , 0.15 ) )
	var wash := PackedVector2Array ( [ Vector2 ( 5 , 5 ) , Vector2 ( size . x - 5 , 5 ) , Vector2 ( size . x - 5 , portrait_height * 0.28 ) , Vector2 ( 5 , portrait_height * 0.8 ) ] )
	draw_colored_polygon ( wash , Color ( color , 0.09 ) )
	var center := Vector2 ( size . x * 0.5 , portrait_height * 0.52 + 10 )
	var radius := minf ( size . x * 0.27 , portrait_height * 0.34 )
	_draw_landscape ( Rect2 ( 6 , 6 , size . x - 12 , portrait_height - 2 ) , color )
	draw_circle ( center , radius , Color ( color , 0.1 ) )
	draw_arc ( center , radius , 0.15 , TAU - 0.15 , 64 , Color ( color . lightened ( 0.3 ) , 0.38 ) , 1 , true )
	draw_arc ( center , radius + 5 , 0.6 , PI + 0.7 , 40 , Color ( color , 0.24 ) , 1 , true )
	for side in [ -1 , 1 ] :
		var x : float = center . x + side * ( radius + 15 )
		draw_line ( Vector2 ( x , 34 ) , Vector2 ( x , portrait_height - 8 ) , Color ( color , 0.2 ) , 1 , true )
	draw_line ( Vector2 ( 12 , portrait_height + 5 ) , Vector2 ( size . x - 12 , portrait_height + 5 ) , Color ( color . lightened ( 0.3 ) , 0.28 ) , 1 , true )
	if health == -999 : return
	var pip_color := Visuals . DANGER if health <= 1 else Visuals . JADE
	for index in range ( mini ( max_health , 8 ) ) :
		var rect := Rect2 ( 12 + index * 12 , size . y - 77 , 9 , 11 )
		draw_rect ( rect , pip_color if alive and index < health else Visuals . HEALTH_EMPTY )
		draw_rect ( rect , Color ( pip_color , 0.35 ) , false , 1 )
func _draw_sidebar ( ) -> void :
	var color := tint if alive else Visuals . TEXT_DISABLED
	var compact : bool = size . y < 160
	var top_y : float = 22.0 if compact else 30.0
	draw_rect ( Rect2 ( 4 if compact else 6 , top_y , sidebar_width , size . y - top_y - 4 ) , Visuals . RECESSED )
	draw_line ( Vector2 ( sidebar_width + ( 3 if compact else 4 ) , top_y + 2 ) , Vector2 ( sidebar_width + ( 3 if compact else 4 ) , size . y - 5 ) , Color ( color . lightened ( 0.3 ) , 0.35 ) , 1 , true )
	if portrait_rect . size . y > 0 :
		draw_rect ( portrait_rect , Color ( color , 0.13 ) )
		_draw_landscape ( portrait_rect , color )
		for band in range ( 12 ) :
			var strip := Rect2 ( portrait_rect . position + Vector2 ( 0 , portrait_rect . size . y * band / 12 ) , Vector2 ( portrait_rect . size . x , portrait_rect . size . y / 12 + 1 ) )
			draw_rect ( strip , Color ( color . lightened ( 0.18 ) , 0.08 * ( 1.0 - band / 12.0 ) ) )
		var center := portrait_rect . get_center ( )
		var radius := minf ( portrait_rect . size . x * 0.3 , portrait_rect . size . y * 0.38 )
		draw_circle ( center , radius , Color ( color , 0.12 ) )
		draw_arc ( center , radius , 0.15 , TAU - 0.15 , 48 , Color ( color . lightened ( 0.3 ) , 0.35 ) , 1 , true )
		if radius >= 15 :
			draw_arc ( center , radius + 4 , PI * 0.15 , PI * 1.1 , 32 , Color ( Visuals . GOLD , 0.2 ) , 1 , true )
			for index in range ( 8 ) :
				var radial := Vector2 . from_angle ( index * TAU / 8 + PI * 0.125 )
				draw_line ( center + radial * ( radius - 3 ) , center + radial * ( radius + 2 ) , Color ( color . lightened ( 0.45 ) , 0.28 ) , 1 , true )
			for side in [ -1 , 1 ] :
				var x : float = portrait_rect . position . x + 5 if side == -1 else portrait_rect . end . x - 5
				var y := portrait_rect . position . y + 5
				draw_polyline ( PackedVector2Array ( [ Vector2 ( x , y + 10 ) , Vector2 ( x , y ) , Vector2 ( x - side * 10 , y ) ] ) , Color ( Visuals . GOLD , 0.26 ) , 1 , true )
	if health == -999 : return
	var count := mini ( max_health , 8 )
	var pitch : float = minf ( 8 , ( sidebar_width - 8 ) / maxi ( 1 , count ) )
	var start : float = 8 + ( sidebar_width - 8 - pitch * count ) * 0.5
	var pip_color := Visuals . DANGER if health <= 1 else Visuals . JADE
	var pip_y : float = 47.0 if compact else 61.0
	var pip_h : float = 5.0 if compact else 7.0
	for index in range ( count ) :
		var rect := Rect2 ( start + index * pitch , pip_y , pitch - 2 , pip_h )
		draw_rect ( rect , pip_color if alive and index < health else Visuals . HEALTH_EMPTY )
		draw_rect ( rect , Color ( pip_color , 0.35 ) , false , 1 )
func _draw_landscape ( rect : Rect2 , color : Color ) -> void :
	if rect . size . y < 28 : return
	for layer in range ( 3 ) :
		var ridge := PackedVector2Array ( [ Vector2 ( rect . position . x , rect . end . y ) ] )
		for index in range ( 21 ) :
			var u := float ( index ) / 20
			var height := 0.55 + layer * 0.13 + sin ( u * 9 + color . r * 7 + layer * 2 ) * 0.15 + sin ( u * 19 + layer ) * 0.04
			ridge . append ( rect . position + Vector2 ( u * rect . size . x , height * rect . size . y ) )
		ridge . append ( rect . end )
		draw_colored_polygon ( ridge , Color ( color . darkened ( 0.15 + layer * 0.1 ) , 0.16 ) )
