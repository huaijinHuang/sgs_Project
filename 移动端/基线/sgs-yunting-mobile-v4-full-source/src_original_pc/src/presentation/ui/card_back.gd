extends Control
const Visuals = preload ( 'res://src/presentation/ui/visual_theme.gd' )
func _init ( ) -> void :
	mouse_filter = Control . MOUSE_FILTER_IGNORE
func _draw ( ) -> void :
	var scale_factor := size / Vector2 ( 104 , 148 )
	draw_set_transform ( Vector2 . ZERO , 0 , scale_factor )
	var gold := Visuals . GOLD
	var faint := Visuals . BORDER_SOFT
	draw_rect ( Rect2 ( 8 , 8 , 88 , 132 ) , gold , false , 1.0 )
	draw_rect ( Rect2 ( 12 , 12 , 80 , 124 ) , faint , false , 1.0 )
	for x in range ( 16 , 90 , 12 ) :
		for y in range ( 18 , 134 , 12 ) :
			draw_polyline ( PackedVector2Array ( [ Vector2 ( x , y - 4 ) , Vector2 ( x + 4 , y ) , Vector2 ( x , y + 4 ) , Vector2 ( x - 4 , y ) , Vector2 ( x , y - 4 ) ] ) , faint , 0.8 , true )
	var center := Vector2 ( 52 , 70 )
	draw_colored_polygon ( PackedVector2Array ( [ center + Vector2 ( 0 , -42 ) , center + Vector2 ( 29 , 0 ) , center + Vector2 ( 0 , 42 ) , center + Vector2 ( -29 , 0 ) ] ) , Visuals . RECESSED )
	draw_polyline ( PackedVector2Array ( [ center + Vector2 ( 0 , -42 ) , center + Vector2 ( 29 , 0 ) , center + Vector2 ( 0 , 42 ) , center + Vector2 ( -29 , 0 ) , center + Vector2 ( 0 , -42 ) ] ) , gold , 1.5 , true )
	for y in [ 20 , 128 ] :
		draw_line ( Vector2 ( 40 , y ) , Vector2 ( 64 , y ) , gold , 1.0 )
		draw_circle ( Vector2 ( 52 , y ) , 2 , gold )
