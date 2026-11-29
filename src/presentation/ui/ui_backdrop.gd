extends Control
const Visuals = preload("res://src/presentation/ui/visual_theme.gd")

var background_texture: Texture2D
var table_mode: bool = false:
	set(value):
		table_mode = value
		queue_redraw()
var dimming: float = Visuals.DEFAULT_DIMMING

func set_dimming(value: float) -> void:
	dimming = clampf(value, 0.0, 0.65)
	queue_redraw()

func set_background(texture: Texture2D) -> void:
	background_texture = texture
	queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Visuals.BACKGROUND)
	if background_texture != null:
		if size.x <= 0 or size.y <= 0: return
		var image_size := background_texture.get_size()
		var scale := maxf(size.x / image_size.x, size.y / image_size.y)
		var source_size := size / scale
		var source := Rect2((image_size - source_size) * 0.5, source_size)
		draw_texture_rect_region(background_texture, Rect2(Vector2.ZERO, size), source)
		# Pure black lowers brightness without imposing a green/blue cast.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dimming))
		_draw_table_frame()
		return
	# Smooth warm Xuan-paper atmospheric wash (clean, no busy grain lines)
	for band in range(80):
		var t := float(band) / 79.0
		var shade := Visuals.SURFACE.lerp(Visuals.BACKGROUND, pow(t, 0.8) * 0.85).lerp(Visuals.HOVER, (1.0 - t) * 0.22)
		draw_rect(Rect2(0, size.y * band / 80.0, size.x, size.y / 80.0 + 2), shade)
	# Understated warm sun/moon halo
	var moon := Vector2(size.x * 0.83, size.y * 0.24)
	var disc_r := minf(size.x, size.y) * 0.056
	var mode_scale := 0.55 if table_mode else 1.0
	for ring in range(10, 0, -1):
		draw_circle(moon, disc_r + ring * 10.0, Color(Visuals.GOLD, 0.006 * mode_scale))
	draw_circle(moon, disc_r, Color(Visuals.GOLD, 0.085 if table_mode else 0.19))
	draw_circle(moon + Vector2(-disc_r * 0.14, -disc_r * 0.14), disc_r * 0.68, Color(Visuals.SURFACE, 0.14 * mode_scale))
	draw_arc(moon, disc_r + 8.0, -PI * 0.82, PI * 0.52, 72, Color(Visuals.GOLD, 0.20 * mode_scale), 1.0, true)
	# Five pale ink-wash mountain layers with gentle valley mist
	for layer in range(5):
		var t := float(layer) / 4.0
		var ridge := PackedVector2Array()
		for step in range(97):
			var x := size.x * step / 96.0
			var wave := step / 8.0
			var y := size.y * (0.47 + layer * 0.09) + (sin(wave * 0.7 + layer * 2.0) + sin(wave * 2.1 + layer) * 0.22 + sin(wave * 4.0) * 0.06) * size.y * (0.09 - layer * 0.01)
			ridge.append(Vector2(x, y))
		var points := PackedVector2Array([Vector2(0, size.y)])
		points.append_array(ridge)
		points.append(size)
		draw_colored_polygon(points, Visuals.LANDSCAPE_FAR.lerp(Visuals.LANDSCAPE_NEAR, t))
		if layer < 3:
			draw_polyline(ridge, Color(Visuals.MUTED, 0.075 * (1.0 - t * 0.3)), 1.0, true)
	# Song-style silk-mounted gallery perimeter frame & ornamental masthead rail
	if not table_mode:
		_draw_gallery_frame()
	_draw_table_frame()

func _draw_gallery_frame() -> void:
	if size.x < 180.0 or size.y < 140.0:
		return
	var m := 14.0
	var cut := 14.0
	var x0 := m
	var y0 := m
	var x1 := size.x - m
	var y1 := size.y - m
	var outer := PackedVector2Array([
		Vector2(x0 + cut, y0), Vector2(x1 - cut, y0),
		Vector2(x1, y0 + cut), Vector2(x1, y1 - cut),
		Vector2(x1 - cut, y1), Vector2(x0 + cut, y1),
		Vector2(x0, y1 - cut), Vector2(x0, y0 + cut),
		Vector2(x0 + cut, y0),
	])
	draw_polyline(outer, Color(Visuals.GOLD, 0.24), 1.1, true)
	# Fine inner companion hairline around the perimeter
	var im := m + 4.5
	var icut := cut - 2.0
	var ix0 := im
	var iy0 := im
	var ix1 := size.x - im
	var iy1 := size.y - im
	var inner := PackedVector2Array([
		Vector2(ix0 + icut, iy0), Vector2(ix1 - icut, iy0),
		Vector2(ix1, iy0 + icut), Vector2(ix1, iy1 - icut),
		Vector2(ix1 - icut, iy1), Vector2(ix0 + icut, iy1),
		Vector2(ix0, iy1 - icut), Vector2(ix0, iy0 + icut),
		Vector2(ix0 + icut, iy0),
	])
	draw_polyline(inner, Color(Visuals.GOLD, 0.11), 1.0, true)
	# Crisp architectural bronze corner brackets + corner studs at all 4 viewport corners
	var wing := 20.0
	var bracket_col := Color(Visuals.GOLD_EDGE, 0.56)
	draw_polyline(PackedVector2Array([Vector2(x0, y0 + cut + wing), Vector2(x0, y0 + cut), Vector2(x0 + cut, y0), Vector2(x0 + cut + wing, y0)]), bracket_col, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(x1 - cut - wing, y0), Vector2(x1 - cut, y0), Vector2(x1, y0 + cut), Vector2(x1, y0 + cut + wing)]), bracket_col, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(x1, y1 - cut - wing), Vector2(x1, y1 - cut), Vector2(x1 - cut, y1), Vector2(x1 - cut - wing, y1)]), bracket_col, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(x0 + cut + wing, y1), Vector2(x0 + cut, y1), Vector2(x0, y1 - cut), Vector2(x0, y1 - cut - wing)]), bracket_col, 2.0, true)
	# Refined masthead rail with end-cap diamonds
	var rail_y := 76.0
	var rail_l := 36.0
	var rail_r := size.x - 36.0
	if rail_r > rail_l + 40.0:
		draw_line(Vector2(rail_l, rail_y), Vector2(rail_r, rail_y), Color(Visuals.GOLD, 0.28), 1.1, true)
		draw_line(Vector2(rail_l + 10.0, rail_y + 3.0), Vector2(rail_r - 10.0, rail_y + 3.0), Color(Visuals.GOLD, 0.10), 1.0, true)
		for rx in [rail_l, rail_r]:
			draw_colored_polygon(PackedVector2Array([
				Vector2(rx, rail_y - 2.8), Vector2(rx + 2.8, rail_y),
				Vector2(rx, rail_y + 2.8), Vector2(rx - 2.8, rail_y),
			]), Color(Visuals.GOLD_EDGE, 0.45))

func _draw_table_frame() -> void:
	if not table_mode: return
	# Quiet opaque reading surfaces keep uploaded backgrounds usable as well.
	draw_rect(Rect2(0, 0, size.x, 104), Visuals.RECESSED)
	for i in range(4):
		draw_rect(Rect2(0, 104 + i * 2, size.x, 2), Color(0.16, 0.14, 0.10, 0.045 * (1.0 - i / 4.0)))
	draw_line(Vector2(24, 103), Vector2(size.x - 24, 103), Color(Visuals.GOLD, 0.38), 1.0, true)
	var dock_top := size.y - 316
	for i in range(4):
		draw_rect(Rect2(0, dock_top - (i + 1) * 2, size.x, 2), Color(0.16, 0.14, 0.10, 0.038 * (1.0 - i / 4.0)))
	draw_rect(Rect2(0, dock_top, size.x, 316), Color(Visuals.RECESSED, 0.96))
	draw_line(Vector2(24, dock_top), Vector2(size.x - 24, dock_top), Color(Visuals.BORDER, 0.78), 1.0, true)
	# Understated tabletop central compass seal (never competes with cards)
	var center := Vector2(size.x * 0.5, (104 + dock_top) * 0.5)
	draw_arc(center, 72.0, 0, TAU, 88, Color(Visuals.GOLD, 0.075), 1.0, true)
	draw_arc(center, 79.0, 0, TAU, 88, Color(Visuals.GOLD, 0.048), 1.0, true)
	for index in range(12):
		var angle := index * TAU / 12.0
		var radial := Vector2.from_angle(angle)
		var length := 8.0 if index % 3 == 0 else 4.0
		draw_line(center + radial * 83.0, center + radial * (83.0 + length), Color(Visuals.GOLD, 0.10), 1.0, true)
	for side in [-1, 1]:
		var x: float = size.x * 0.5 + side * 136.0
		draw_line(Vector2(x, center.y), Vector2(x + side * 62.0, center.y), Color(Visuals.GOLD, 0.10), 1.0, true)
	# Clean single-stroke tabletop corner marks
	for x in [24.0, size.x - 24.0]:
		var direction := 1 if x < size.x * 0.5 else -1
		for y in [116.0, dock_top - 12.0]:
			var down := 1 if y < center.y else -1
			draw_line(Vector2(x, y), Vector2(x + direction * 22.0, y), Color(Visuals.GOLD, 0.34), 1.0, true)
			draw_line(Vector2(x, y), Vector2(x, y + down * 15.0), Color(Visuals.GOLD, 0.34), 1.0, true)
