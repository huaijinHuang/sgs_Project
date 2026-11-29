extends Control
## Forged steel iron chain along the portrait footer, driven by public CHAINED state.
var portrait_rect := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var area := portrait_rect
	if area.size.y <= 0:
		area = Rect2(8, 32, maxf(0, size.x - 16), maxf(22, size.y - 185))
	if area.size.x < 18: return
	var y := area.end.y - 6.0
	var start := Vector2(area.position.x + 7, y)
	var finish := Vector2(area.end.x - 7, y)
	_draw_chain(start, finish)
	_draw_clasp(start)
	_draw_clasp(finish)
	draw_set_transform(Vector2.ZERO)

func _draw_chain(start: Vector2, finish: Vector2) -> void:
	var length := start.distance_to(finish)
	var count := maxi(2, int(length / 8.5))
	var step := length / count
	# Edge-on links sit behind the open links; alternating planes read as real forged iron chain.
	for plane in [1, 0]:
		for index in range(count + 1):
			if index % 2 != plane: continue
			var center := start.lerp(finish, float(index) / count)
			var slim: bool = plane == 1
			var radius := Vector2(step * 0.65, 1.35 if slim else 3.35)
			var ring := _ellipse_arc(radius, 0, TAU, 32)
			# Grounding drop shadow
			draw_set_transform(center + Vector2(0, 1.15))
			draw_polyline(ring, Color(0.025, 0.04, 0.045, 0.72), 3.4, true)
			# Forged dark steel body
			draw_set_transform(center)
			draw_polyline(ring, Color("384950") if slim else Color("495c64"), 2.3, true)
			# Brushed iron midtone
			draw_polyline(ring, Color("7c9097") if slim else Color("9db0b5"), 1.0, true)
			# Crisp top-edge metallic specular bevel
			draw_polyline(_ellipse_arc(radius, PI * 1.12, PI * 1.88, 12), Color("bac9cd") if slim else Color("e4ecea"), 0.75, true)

func _draw_clasp(point: Vector2) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_circle(point + Vector2(0, 0.8), 3.5, Color(0.03, 0.04, 0.05, 0.55))
	draw_circle(point, 3.3, Color("465860"))
	draw_circle(point, 2.0, Color("93a6ac"))
	draw_circle(point + Vector2(-0.6, -0.6), 0.9, Color("e8f0ee"))

func _ellipse_arc(radius: Vector2, start: float, finish: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in range(segments + 1):
		var angle := lerpf(start, finish, float(point) / segments)
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
