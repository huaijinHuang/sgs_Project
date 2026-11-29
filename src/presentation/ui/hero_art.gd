extends Control
const Visuals = preload("res://src/presentation/ui/visual_theme.gd")
## Clean tabletop hero portrait seal & sculpted health pips; read-only decorative layer.
var tint := Color("497b73")
var health: int = -999
var max_health: int = 4
var alive: bool = true
var portrait_height: float = 100.0
var sidebar_width: float = 0.0
var portrait_rect := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if sidebar_width > 0:
		_draw_sidebar()
		return
	var color := tint if alive else Visuals.TEXT_DISABLED
	var p_rect := Rect2(6, 6, size.x - 12, portrait_height)
	_draw_portrait_scene(p_rect, color)
	draw_line(Vector2(12, portrait_height + 7), Vector2(size.x - 12, portrait_height + 7), Color(color.lightened(0.25), 0.30), 1.0, true)
	if health == -999: return
	var pip_color := Visuals.DANGER if health <= 1 else Visuals.JADE
	for index in range(mini(max_health, 8)):
		var rect := Rect2(12 + index * 12, size.y - 77, 9, 11)
		_draw_health_pip(rect, pip_color, alive and index < health)

func _draw_sidebar() -> void:
	var color := tint if alive else Visuals.TEXT_DISABLED
	draw_rect(Rect2(6, 30, sidebar_width, maxf(0, size.y - 36)), Visuals.RECESSED)
	draw_line(Vector2(8, 29), Vector2(size.x - 8, 29), Color(Visuals.GOLD, 0.18), 1.0, true)
	draw_line(Vector2(sidebar_width + 4, 32), Vector2(sidebar_width + 4, size.y - 7), Color(color.lightened(0.25), 0.35), 1.0, true)
	if portrait_rect.size.y > 0:
		_draw_portrait_scene(portrait_rect, color)
	if health == -999: return
	var count := mini(max_health, 8)
	var pitch: float = minf(8.2, (sidebar_width - 8) / maxi(1, count))
	var start: float = 8 + (sidebar_width - 8 - pitch * count) * 0.5
	var pip_color := Visuals.DANGER if health <= 1 else Visuals.JADE
	for index in range(count):
		var rect := Rect2(start + index * pitch, 61, maxf(4.0, pitch - 2.0), 7.2)
		_draw_health_pip(rect, pip_color, alive and index < health)

func _draw_portrait_scene(rect: Rect2, color: Color) -> void:
	if rect.size.x < 14 or rect.size.y < 14: return
	draw_rect(rect, Color(color, 0.14))
	# Soft vertical atmospheric wash
	for band in range(10):
		var strip := Rect2(rect.position + Vector2(0, rect.size.y * band / 10.0), Vector2(rect.size.x, rect.size.y / 10.0 + 1.0))
		draw_rect(strip, Color(color.lightened(0.20), 0.09 * (1.0 - band / 10.0)))
	_draw_landscape(rect, color)
	# Understated double-ring hero seal behind the calligraphy emblem
	var center := rect.get_center() + (Vector2(0, 5) if sidebar_width == 0 else Vector2.ZERO)
	var radius := minf(rect.size.x * 0.29, rect.size.y * 0.36)
	if radius >= 11:
		draw_circle(center, radius, Color(Visuals.SURFACE, 0.20))
		draw_circle(center, radius, Color(color, 0.09))
		draw_arc(center, radius, 0.12, TAU - 0.12, 56, Color(color.lightened(0.26), 0.42), 1.1, true)
		if radius >= 16:
			draw_arc(center, radius + 4.5, 0.55, PI + 0.65, 36, Color(Visuals.GOLD, 0.22), 1.0, true)
	draw_rect(rect, Color(color.darkened(0.16), 0.22), false, 1.0)

func _draw_landscape(rect: Rect2, color: Color) -> void:
	if rect.size.y < 26: return
	var phase := color.r * 7.0 + color.g * 3.0
	for layer in range(3):
		var ridge := PackedVector2Array([Vector2(rect.position.x, rect.end.y)])
		for index in range(21):
			var u := float(index) / 20.0
			var height := 0.54 + layer * 0.13 + sin(u * 8.5 + phase + layer * 2.0) * 0.14 + sin(u * 18.0 + layer) * 0.035
			ridge.append(rect.position + Vector2(u * rect.size.x, clampf(height, 0.28, 0.94) * rect.size.y))
		ridge.append(rect.end)
		draw_colored_polygon(ridge, Color(color.darkened(0.14 + layer * 0.10), 0.16))

func _draw_health_pip(rect: Rect2, active_color: Color, filled: bool) -> void:
	if filled:
		draw_rect(rect, active_color)
		draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2(maxf(1.0, rect.size.x - 2.0), maxf(1.5, rect.size.y * 0.32))), active_color.lightened(0.24))
		draw_rect(rect, Color(active_color.darkened(0.28), 0.60), false, 1.0)
	else:
		draw_rect(rect, Visuals.HEALTH_EMPTY)
		draw_rect(rect, Color(active_color, 0.30), false, 1.0)
