extends Control
## Clean tabletop Guofeng card back with central bronze-jade diamond seal.
const Visuals = preload("res://src/presentation/ui/visual_theme.gd")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if size.x < 10 or size.y < 10: return
	var scale_factor := size / Vector2(104.0, 148.0)
	draw_set_transform(Vector2.ZERO, 0.0, scale_factor)
	var gold := Visuals.GOLD
	var jade := Visuals.JADE
	draw_rect(Rect2(6, 6, 92, 136), Visuals.RECESSED)
	draw_rect(Rect2(8, 8, 88, 132), Color(gold, 0.72), false, 1.1)
	draw_rect(Rect2(13, 13, 78, 122), Color(Visuals.BORDER_SOFT, 0.85), false, 1.0)
	var center := Vector2(52, 74)
	var outer := PackedVector2Array([
		center + Vector2(0, -40), center + Vector2(28, 0),
		center + Vector2(0, 40), center + Vector2(-28, 0)
	])
	draw_colored_polygon(outer, Visuals.SURFACE)
	draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), gold, 1.4, true)
	draw_circle(center, 15.0, Color(jade, 0.09))
	draw_arc(center, 15.0, 0, TAU, 40, Color(gold, 0.62), 1.0, true)
	draw_arc(center, 10.5, 0, TAU, 32, Color(jade, 0.45), 0.9, true)
	draw_circle(center, 3.2, Color(gold, 0.82))
	for y in [22.0, 126.0]:
		draw_line(Vector2(38, y), Vector2(66, y), Color(gold, 0.65), 1.0, true)
		draw_circle(Vector2(52, y), 2.0, Color(gold, 0.80))
	draw_set_transform(Vector2.ZERO)
