extends Control
const Effects = preload ( 'res://src/presentation/ui/battle_effects.gd' )
var style : String = 'trick'
func _ready ( ) -> void :
	mouse_filter = Control . MOUSE_FILTER_IGNORE
	resized . connect ( queue_redraw )
func _draw ( ) -> void :
	if size . x < 30 : return
	var ink := Effects . tint_for ( style ) . darkened ( 0.36 )
	for y in range ( 8 , int ( size . y ) - 6 , 5 ) :
		draw_line ( Vector2 ( 7 , y ) , Vector2 ( size . x - 7 , y ) , Color ( 0.42 , 0.36 , 0.23 , 0.025 ) , 1 )
	draw_line ( Vector2 ( 9 , size . y - 8 ) , Vector2 ( size . x - 9 , size . y - 8 ) , Color ( ink , 0.2 ) , 1 )
	var center := Vector2 ( size . x * 0.5 , 78 )
	draw_arc ( center , 27 , 0 , TAU , 48 , Color ( ink , 0.09 ) , 1.0 , true )
	for side in [ -1 , 1 ] :
		var x : float = 6 if side == -1 else size . x - 6
		draw_line ( Vector2 ( x , 39 ) , Vector2 ( x , 92 ) , Color ( ink , 0.23 ) , 1 , true )
		draw_line ( Vector2 ( x , 39 ) , Vector2 ( x + side * -8 , 39 ) , Color ( ink , 0.23 ) , 1 , true )
		draw_line ( Vector2 ( x , 92 ) , Vector2 ( x + side * -8 , 92 ) , Color ( ink , 0.23 ) , 1 , true )
	var seal := Vector2 ( size . x - 18 , 22 )
	draw_arc ( seal , 8 , 0 , TAU , 32 , Color ( ink , 0.65 ) , 1 , true )
	match style :
		'slash' :
			draw_line ( seal + Vector2 ( -3 , 4 ) , seal + Vector2 ( 3 , -5 ) , Color ( ink , 0.9 ) , 1.4 , true )
			draw_line ( seal + Vector2 ( -4 , 1 ) , seal + Vector2 ( 1 , 4 ) , Color ( ink , 0.9 ) , 1.2 , true )
		'thunder' :
			draw_polyline ( PackedVector2Array ( [ seal + Vector2 ( 2 , -5 ) , seal + Vector2 ( -3 , 0 ) , seal + Vector2 ( 2 , 0 ) , seal + Vector2 ( -2 , 5 ) ] ) , Color ( ink , 0.9 ) , 1.3 , true )
		'fire' :
			draw_colored_polygon ( PackedVector2Array ( [ seal + Vector2 ( 0 , -5 ) , seal + Vector2 ( 4 , 3 ) , seal + Vector2 ( 0 , 5 ) , seal + Vector2 ( -3 , 2 ) ] ) , Color ( ink , 0.7 ) )
		'heal' :
			for angle in [ 0.0 , PI * 0.5 ] :
				var direction := Vector2 . from_angle ( angle ) * 4
				draw_line ( seal - direction , seal + direction , Color ( ink , 0.85 ) , 1.3 , true )
		_ :
			draw_colored_polygon ( PackedVector2Array ( [ seal + Vector2 ( 0 , -4 ) , seal + Vector2 ( 3 , 0 ) , seal + Vector2 ( 0 , 4 ) , seal + Vector2 ( -3 , 0 ) ] ) , Color ( ink , 0.7 ) )
