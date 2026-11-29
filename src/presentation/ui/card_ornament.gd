extends Control
## Clean tabletop card linework underneath semantic card labels (trimmed, uncluttered).
const Effects = preload("res://src/presentation/ui/battle_effects.gd")
var style: String = "trick"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x < 30 or size.y < 40: return
	var accent := Effects.tint_for(style)
	var ink := accent.darkened(0.38)
	# Subtle upper tint & clean single inset tabletop border
	draw_rect(Rect2(4, 4, size.x - 8, 29), Color(accent, 0.065))
	draw_rect(Rect2(5, 5, size.x - 10, size.y - 10), Color(ink, 0.14), false, 1.0)
	# Quiet single hairline dividers
	draw_line(Vector2(10, 35), Vector2(size.x - 10, 35), Color(ink, 0.18), 1.0, true)
	var is_played := size.y >= 154.0
	if not is_played and size.y > 128.0:
		var footer_y := size.y - 31.0
		draw_line(Vector2(10, footer_y), Vector2(size.x - 10, footer_y), Color(ink, 0.16), 1.0, true)
	# Quiet understated central medallion watermark
	var center := Vector2(size.x * 0.5, 67.0 if is_played else 76.0)
	var radius := minf(size.x * 0.27, 26.0)
	draw_circle(center, radius, Color(ink, 0.028))
	draw_arc(center, radius, 0, TAU, 48, Color(ink, 0.10), 1.0, true)
	var c := Color(ink, 0.11)
	match style:
		"slash":
			draw_line(center + Vector2(-11, 11), center + Vector2(12, -12), c, 1.5, true)
			draw_line(center + Vector2(11, 11), center + Vector2(-12, -12), c, 1.2, true)
		"fire":
			draw_polyline(PackedVector2Array([
				center + Vector2(0, -14), center + Vector2(7, -1), center + Vector2(0, 11),
				center + Vector2(-7, -1), center + Vector2(0, -14)
			]), c, 1.2, true)
		"thunder":
			draw_polyline(PackedVector2Array([
				center + Vector2(4, -14), center + Vector2(-5, -1), center + Vector2(3, 0),
				center + Vector2(-5, 13)
			]), c, 1.4, true)
		"ward":
			draw_arc(center, radius * 0.58, 0, TAU, 32, c, 1.2, true)
		"heal":
			for i in range(5):
				var a := i * TAU / 5.0 - PI * 0.5
				draw_circle(center + Vector2.from_angle(a) * 8.5, 4.2, Color(ink, 0.06))
		"chain":
			draw_arc(center + Vector2(-5.5, 0), 6.5, 0, TAU, 20, c, 1.2, true)
			draw_arc(center + Vector2(5.5, 0), 6.5, 0, TAU, 20, c, 1.2, true)
		"equip":
			draw_polyline(PackedVector2Array([
				center + Vector2(0, -13), center + Vector2(13, 0),
				center + Vector2(0, 13), center + Vector2(-13, 0), center + Vector2(0, -13)
			]), c, 1.2, true)
		_:
			draw_polyline(PackedVector2Array([
				center + Vector2(0, -11), center + Vector2(11, 0),
				center + Vector2(0, 11), center + Vector2(-11, 0), center + Vector2(0, -11)
			]), c, 1.0, true)
	# Crisp minimalist top-right category seal stamp
	var seal := Vector2(size.x - 18.0, 20.0)
	draw_circle(seal, 8.2, Color(ink, 0.07))
	draw_arc(seal, 8.2, 0, TAU, 28, Color(ink, 0.58), 1.0, true)
	match style:
		"slash":
			draw_line(seal + Vector2(-3, 3.8), seal + Vector2(3.2, -4.2), Color(ink, 0.90), 1.4, true)
			draw_line(seal + Vector2(-3.6, 1.0), seal + Vector2(0.8, 3.8), Color(ink, 0.85), 1.1, true)
		"thunder":
			draw_polyline(PackedVector2Array([
				seal + Vector2(1.8, -4.6), seal + Vector2(-2.6, 0.0),
				seal + Vector2(1.8, 0.0), seal + Vector2(-1.8, 4.6)
			]), Color(ink, 0.90), 1.3, true)
		"fire":
			draw_colored_polygon(PackedVector2Array([
				seal + Vector2(0, -4.8), seal + Vector2(3.4, 2.0),
				seal + Vector2(0, 4.4), seal + Vector2(-3.0, 1.8)
			]), Color(ink, 0.78))
		"heal":
			for angle in [0.0, PI * 0.5]:
				var dir := Vector2.from_angle(angle) * 3.6
				draw_line(seal - dir, seal + dir, Color(ink, 0.88), 1.35, true)
		"ward":
			draw_arc(seal, 3.8, 0, TAU, 20, Color(ink, 0.85), 1.2, true)
		"chain":
			draw_arc(seal + Vector2(-2.0, 0), 2.5, 0, TAU, 16, Color(ink, 0.85), 1.1, true)
			draw_arc(seal + Vector2(2.0, 0), 2.5, 0, TAU, 16, Color(ink, 0.85), 1.1, true)
		"equip":
			draw_polyline(PackedVector2Array([
				seal + Vector2(0, -3.8), seal + Vector2(3.8, 0),
				seal + Vector2(0, 3.8), seal + Vector2(-3.8, 0), seal + Vector2(0, -3.8)
			]), Color(ink, 0.88), 1.2, true)
		_:
			draw_colored_polygon(PackedVector2Array([
				seal + Vector2(0, -3.6), seal + Vector2(3.0, 0),
				seal + Vector2(0, 3.6), seal + Vector2(-3.0, 0)
			]), Color(ink, 0.74))
