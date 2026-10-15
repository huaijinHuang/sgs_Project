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
	draw_rect(Rect2(Vector2.ZERO, size), Color("0c1822"))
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
	for band in range(80):
		var shade := Color("0c1822").lerp(Color("23454b"), 0.62 * (1.0 - float(band) / 79))
		draw_rect(Rect2(0, size.y * band / 80.0, size.x, size.y / 80.0 + 2), shade)
	# A bronze moon and distant mountain ridges form a quiet, scalable ink landscape.
	var moon := Vector2(size.x * 0.83, size.y * 0.25)
	for ring in range(8, 0, -1):
		draw_circle(moon, 54 + ring * 9, Color(0.88, 0.75, 0.48, 0.006))
	draw_circle(moon, 52, Color("d8ba7b", 0.08 if table_mode else 0.20))
	draw_arc(moon, 60, -PI * 0.8, PI * 0.5, 80, Color("d8ba7b", 0.18), 1, true)
	for layer in range(5):
		var points := PackedVector2Array([Vector2(0, size.y)])
		for step in range(97):
			var x := size.x * step / 96.0
			var wave := step / 8.0
			var y := size.y * (0.48 + layer * 0.09) + (sin(wave * 0.7 + layer * 2) + sin(wave * 2.3 + layer) * 0.22 + sin(wave * 4.2) * 0.08) * size.y * (0.09 - layer * 0.009)
			points.append(Vector2(x, y))
		points.append(size)
		draw_colored_polygon(points, Color("243f46").lerp(Color("0c1d27"), layer / 4.0))
		if layer < 2: draw_polyline(points.slice(1, points.size() - 1), Color("83ada3", 0.08), 1, true)
	_draw_clouds()
	# Gallery frame and understated gold navigation rule.
	draw_line(Vector2(40, 82), Vector2(size.x - 40, 82), Color("d8ba7b", 0.22), 1)
	for x in [20.0, size.x - 20]:
		draw_line(Vector2(x, 22), Vector2(x, size.y - 22), Color("d8ba7b", 0.09), 1)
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
	# A fine bronze compass suggests the table's central seal without competing with cards.
	for index in range(24):
		var angle := index * TAU / 24
		var radial := Vector2.from_angle(angle)
		var length := 9.0 if index % 3 == 0 else 4.0
		draw_line(center + radial * 84, center + radial * (84 + length), Color(0.85, 0.73, 0.48, 0.09), 1, true)
	for side in [-1, 1]:
		var x: float = size.x * 0.5 + side * 142
		draw_line(Vector2(x, center.y), Vector2(x + side * 65, center.y), Color(0.85, 0.73, 0.48, 0.10), 1, true)
	for x in [24.0, size.x - 24]:
		var direction := 1 if x < size.x * 0.5 else -1
		for y in [116.0, dock_top - 12]:
			var down := 1 if y < center.y else -1
			draw_line(Vector2(x, y), Vector2(x + direction * 24, y), Color(0.85, 0.73, 0.48, 0.40), 1, true)
			draw_line(Vector2(x, y), Vector2(x, y + down * 16), Color(0.85, 0.73, 0.48, 0.40), 1, true)

func _draw_clouds() -> void:
	# Static engraved cloud ribbons: no texture dependency or continuous redraw.
	for side in [-1, 1]:
		for row in range(4):
			var origin := Vector2(size.x * (0.08 if side == -1 else 0.92), size.y * (0.24 + row * 0.115))
			var points := PackedVector2Array()
			for index in range(65):
				var t := float(index) / 64
				var radius := 26 * (1 - t * 0.7)
				var angle := t * TAU * 1.6
				points.append(origin + Vector2(side * (cos(angle) * radius + t * 80), sin(angle) * radius * 0.45))
			draw_polyline(points, Color(0.61, 0.75, 0.66, 0.09), 1, true)
			draw_line(origin + Vector2(side * 35, 14), origin + Vector2(side * 150, 14), Color(0.85, 0.73, 0.48, 0.045), 1, true)
