extends Control
## One fine steel chain along the portrait footer, driven by public CHAINED state.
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
	_draw_chain(Vector2(area.position.x + 7, y), Vector2(area.end.x - 7, y))
	draw_set_transform(Vector2.ZERO)

func _draw_chain(start: Vector2, finish: Vector2) -> void:
	var length := start.distance_to(finish)
	var count := maxi(2, int(length / 9.0))
	var step := length / count
	# Edge-on links sit behind the open links; alternating planes read as real chain.
	for plane in [1, 0]:
		for index in range(count + 1):
			if index % 2 != plane: continue
			var center := start.lerp(finish, float(index) / count)
			var slim: bool = plane == 1
			var radius := Vector2(step * 0.64, 1.25 if slim else 3.1)
			var ring := _ellipse_arc(radius, 0, TAU, 32)
			draw_set_transform(center + Vector2(0, 0.8))
			draw_polyline(ring, Color(0.025, 0.045, 0.05, 0.7), 3.0, true)
			draw_set_transform(center)
			draw_polyline(ring, Color("43565d") if slim else Color("52666e"), 2.0, true)
			draw_polyline(ring, Color("86999f") if slim else Color("a1afb3"), 0.8, true)
			# Restrained top-edge bevel, following the oval rather than a circular arc.
			draw_polyline(_ellipse_arc(radius, PI * 1.12, PI * 1.88, 12), Color("b0bfc3") if slim else Color("d4dcda"), 0.65, true)

func _ellipse_arc(radius: Vector2, start: float, finish: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in range(segments + 1):
		var angle := lerpf(start, finish, float(point) / segments)
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
