extends Control

var background_texture: Texture2D

func set_background(texture: Texture2D) -> void:
	background_texture = texture
	queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("101c23"))
	if background_texture != null:
		if size.x <= 0 or size.y <= 0: return
		var image_size := background_texture.get_size()
		var scale := maxf(size.x / image_size.x, size.y / image_size.y)
		var source_size := size / scale
		var source := Rect2((image_size - source_size) * 0.5, source_size)
		draw_texture_rect_region(background_texture, Rect2(Vector2.ZERO, size), source)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.18))
		return
	for band in range(60):
		var shade := Color("101c23").lerp(Color("284b49"), 0.50 * (1.0 - float(band) / 59))
		draw_rect(Rect2(0, size.y * band / 60.0, size.x, size.y / 60.0 + 2), shade)
	for layer in range(3):
		var points := PackedVector2Array([Vector2(0, size.y)])
		for step in range(17):
			var x := size.x * step / 16.0
			var y := size.y * (0.58 + layer * 0.08) + sin(step * 1.1 + layer * 2) * size.y * 0.075
			points.append(Vector2(x, y))
		points.append(size)
		draw_colored_polygon(points, Color("203b3d").lerp(Color("122329"), layer / 2.0))
	var center := Vector2(size.x * 0.51, size.y * 0.45)
	for radius in [105.0, 118.0, 240.0]:
		draw_arc(center, radius, 0, TAU, 96, Color(0.52, 0.72, 0.65, 0.07), 1.0, true)
	draw_line(Vector2(24, 102), Vector2(size.x - 24, 102), Color("34474b"), 1)
