extends Control

var background_texture: Texture2D
var table_mode: bool = false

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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.06, 0.07, 0.32))
		_draw_table_frame()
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
	_draw_table_frame()

func _draw_table_frame() -> void:
	if not table_mode: return
	# Quiet opaque reading surfaces keep uploaded backgrounds usable as well.
	draw_rect(Rect2(0, 0, size.x, 104), Color(0.04, 0.09, 0.11, 0.91))
	draw_line(Vector2(24, 103), Vector2(size.x - 24, 103), Color(0.85, 0.73, 0.48, 0.40), 1, true)
	var dock_top := size.y - 316
	draw_rect(Rect2(0, dock_top, size.x, 316), Color(0.04, 0.09, 0.11, 0.78))
	draw_line(Vector2(24, dock_top), Vector2(size.x - 24, dock_top), Color(0.52, 0.72, 0.65, 0.30), 1, true)
	var center := Vector2(size.x * 0.5, (104 + dock_top) * 0.5)
	for radius in [72.0, 78.0]:
		draw_arc(center, radius, 0, TAU, 96, Color(0.85, 0.73, 0.48, 0.055), 1, true)
	for x in [24.0, size.x - 24]:
		var direction := 1 if x < size.x * 0.5 else -1
		for y in [116.0, dock_top - 12]:
			var down := 1 if y < center.y else -1
			draw_line(Vector2(x, y), Vector2(x + direction * 24, y), Color(0.85, 0.73, 0.48, 0.40), 1, true)
			draw_line(Vector2(x, y), Vector2(x, y + down * 16), Color(0.85, 0.73, 0.48, 0.40), 1, true)
