extends Control
## Tabletop & Song-style chamfered plaque architectural border / ornament overlay.
const Visuals = preload("res://src/presentation/ui/visual_theme.gd")

@export var preset: String = "panel" # "panel", "mode_tile", "lobby_mode_card", "lobby_landlord_banner", "lobby_action_btn", "lobby_divider", "identity_scroll", "modal", "hand_dock"
@export var accent: Color = Visuals.GOLD
@export var ornament_alpha: float = 1.0
@export var badge: String = "" # "twin", "contract", "five", "eight", "landlord"

var _hover_t: float = 0.0
var _pressed: bool = false
var _focused: bool = false
var _hover_tween: Tween
var _wired_button: BaseButton

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	_bind_parent_button()

func _bind_parent_button() -> void:
	if preset not in ["lobby_mode_card", "lobby_landlord_banner", "lobby_action_btn"]:
		return
	var parent_node := get_parent()
	if not (parent_node is BaseButton):
		return
	_wired_button = parent_node as BaseButton
	_wired_button.mouse_entered.connect(_on_parent_hover.bind(true))
	_wired_button.mouse_exited.connect(_on_parent_hover.bind(false))
	_wired_button.button_down.connect(_on_parent_press.bind(true))
	_wired_button.button_up.connect(_on_parent_press.bind(false))
	_wired_button.focus_entered.connect(_on_parent_focus.bind(true))
	_wired_button.focus_exited.connect(_on_parent_focus.bind(false))

func _on_parent_hover(hovered: bool) -> void:
	if _wired_button != null and _wired_button.disabled:
		hovered = false
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	var target := 1.0 if hovered else 0.0
	if is_inside_tree():
		_hover_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_hover_tween.tween_method(_set_hover_t, _hover_t, target, 0.16)
	else:
		_set_hover_t(target)

func _set_hover_t(value: float) -> void:
	_hover_t = value
	queue_redraw()

func _on_parent_press(is_down: bool) -> void:
	_pressed = is_down
	queue_redraw()

func _on_parent_focus(is_focused: bool) -> void:
	_focused = is_focused
	queue_redraw()

func _draw() -> void:
	if size.x < 12 or size.y < 10:
		return
	var a := ornament_alpha
	match preset:
		"lobby_mode_card":
			_draw_lobby_plaque(false, a)
		"lobby_landlord_banner":
			_draw_lobby_plaque(true, a)
		"lobby_action_btn":
			_draw_lobby_action_btn(a)
		"lobby_divider":
			_draw_lobby_divider(a)
		"mode_tile":
			_draw_lobby_plaque(size.x > size.y * 2.5, a)
		"identity_scroll":
			var col_w := minf(204.0, size.x * 0.26)
			draw_rect(Rect2(2, 2, col_w, size.y - 4), Color(accent, 0.05 * a))
			draw_line(Vector2(col_w + 2, 22), Vector2(col_w + 2, size.y - 22), Color(accent, 0.24 * a), 1.0, true)
		"modal":
			if size.y > 100.0:
				draw_line(Vector2(24, 60), Vector2(size.x - 24, 60), Color(accent, 0.22 * a), 1.0, true)
		"hand_dock":
			if size.y > 46.0:
				draw_line(Vector2(18, 37), Vector2(size.x - 18, 37), Color(Visuals.GOLD, 0.14 * a), 1.0, true)
		_:
			pass

func _draw_lobby_plaque(is_banner: bool, a: float) -> void:
	var w := size.x
	var h := size.y
	if w < 48.0 or h < 48.0:
		return
	var press_y := 1.5 if _pressed else (-1.0 * _hover_t)
	var rect := Rect2(Vector2(0.0, press_y), Vector2(w, h))
	var cut := 13.0 if is_banner else 12.0
	var ins := 5.5
	var step := 8.0

	# 1. Soft layered architectural drop shadow matching the chamfered octagon
	var shadow_spread := 0.5 if _pressed else lerpf(1.0, 1.35, _hover_t)
	var shadow_y := 1.5 if _pressed else lerpf(3.2, 5.2, _hover_t)
	for layer in range(3, 0, -1):
		var expand := float(layer) * 1.45 * shadow_spread
		var s_rect := Rect2(
			rect.position + Vector2(-expand * 0.35, shadow_y + float(layer) * 1.1),
			rect.size + Vector2(expand * 0.7, expand * 0.45)
		)
		var alpha := (0.045 if _pressed else lerpf(0.052, 0.072, _hover_t)) * (4.0 - float(layer)) / 3.0
		draw_colored_polygon(_chamfer_poly(s_rect, cut + 1.0), Color(0.18, 0.15, 0.10, alpha * a))

	# 2. Warm Xuan-paper / ivory-silk plaque surface
	var base_fill := Visuals.PRESSED if _pressed else Visuals.SURFACE.lerp(Visuals.CARD_HOVER, _hover_t)
	var outer_pts := _chamfer_poly(rect, cut)
	draw_colored_polygon(outer_pts, Color(base_fill, a))

	# Subtle warm top bevel wash & seamless feathered left-spine atmosphere (no hard seam)
	var wash_alpha := (0.060 if _pressed else lerpf(0.036, 0.078, _hover_t)) * a
	var band_x0 := rect.position.x + ins + 1.0
	var band_x1 := band_x0 + (96.0 if is_banner else 72.0)
	var band_y0 := rect.position.y + ins + step
	var band_y1 := rect.end.y - ins - step
	if band_y1 > band_y0 + 4.0:
		var band_pts := PackedVector2Array([
			Vector2(band_x0, band_y0),
			Vector2(band_x1, band_y0),
			Vector2(band_x1, band_y1),
			Vector2(band_x0, band_y1),
		])
		var band_cols := PackedColorArray([
			Color(accent, wash_alpha * 0.72),
			Color(accent, 0.0),
			Color(accent, 0.0),
			Color(accent, wash_alpha * 0.72),
		])
		draw_polygon(band_pts, band_cols)
	var top_sheen := PackedVector2Array([
		Vector2(rect.position.x + cut, rect.position.y + 1.5),
		Vector2(rect.end.x - cut, rect.position.y + 1.5),
		Vector2(rect.end.x - cut + 2.0, rect.position.y + 4.5),
		Vector2(rect.position.x + cut - 2.0, rect.position.y + 4.5),
	])
	draw_colored_polygon(top_sheen, Color(1.0, 0.99, 0.96, (0.28 if _pressed else 0.65) * a))

	# 3. Outer chamfered structural frame (crisp bronze-accent stroke)
	var edge_base := Visuals.BORDER.lerp(accent, 0.52)
	var edge_color := edge_base.lerp(accent, _hover_t * 0.85)
	if _pressed:
		edge_color = accent.darkened(0.08)
	draw_polyline(_closed_poly(outer_pts), Color(edge_color, lerpf(0.78, 0.96, _hover_t) * a), 1.5, true)

	# 4. Inner stepped-notch classical hairline frame (宋式回折内框)
	var inner_rect := rect.grow(-ins)
	var inner_pts := _stepped_inner_poly(inner_rect, step)
	var inner_color := Visuals.GOLD.lerp(accent, lerpf(0.38, 0.78, _hover_t))
	draw_polyline(_closed_poly(inner_pts), Color(inner_color, lerpf(0.28, 0.52, _hover_t) * a), 1.0, true)

	# 5. Hand-fitted bronze corner clasps along the four 45° chamfers + corner diamond pins
	var clasp_color := accent.lerp(Visuals.GOLD_EDGE, 0.22 * (1.0 - _hover_t))
	var clasp_alpha := lerpf(0.86, 1.0, _hover_t) * a
	var wing := 14.0 if is_banner else 12.0
	_draw_chamfer_clasps(rect, cut, wing, Color(clasp_color, clasp_alpha), lerpf(2.05, 2.45, _hover_t))

	# Crisp tiny diamond stud nestled in each chamfer-and-step miter pocket
	var pin_offset := (cut * 0.5 + ins + step) * 0.5
	var pin_r := lerpf(2.2, 2.7, _hover_t)
	var pin_col := Color(clasp_color, lerpf(0.56, 0.90, _hover_t) * a)
	for cx in [rect.position.x + pin_offset, rect.end.x - pin_offset]:
		for cy in [rect.position.y + pin_offset, rect.end.y - pin_offset]:
			_draw_diamond(Vector2(cx, cy), pin_r, pin_col, true)

	# 6. Left vertical beveled bookmark spine (replaces the old flat top bar)
	var spine_x := rect.position.x + ins + 8.5
	var spine_top := rect.position.y + (22.0 if is_banner else 21.0)
	var spine_bot := rect.end.y - (22.0 if is_banner else 21.0)
	if spine_bot > spine_top + 16.0:
		_draw_vertical_ribbon(spine_x, spine_top, spine_bot, 3.0, Color(accent, lerpf(0.76, 0.96, _hover_t) * a))

	# 7. Mode-specific layout ornament: divider + geometric seal badge
	if is_banner:
		# Symmetric right-side subtle accent bar + vertical separator before action text
		var right_spine_x := rect.end.x - ins - 8.5
		_draw_vertical_ribbon(right_spine_x, spine_top + 8.0, spine_bot - 8.0, 2.0, Color(accent, lerpf(0.28, 0.52, _hover_t) * a))
		var sep_x := rect.end.x - 182.0
		if sep_x > rect.position.x + 260.0:
			draw_line(Vector2(sep_x, rect.position.y + 24.0), Vector2(sep_x, rect.end.y - 24.0), Color(accent, lerpf(0.20, 0.36, _hover_t) * a), 1.0, true)
			_draw_diamond(Vector2(sep_x, rect.position.y + 21.0), 2.1, Color(accent, lerpf(0.32, 0.56, _hover_t) * a), true)
			_draw_diamond(Vector2(sep_x, rect.end.y - 21.0), 2.1, Color(accent, lerpf(0.32, 0.56, _hover_t) * a), true)
			_draw_mode_seal(Vector2(sep_x - 38.0, rect.get_center().y), 16.0, Color(accent, lerpf(0.38, 0.68, _hover_t) * a))
	else:
		# Subtle horizontal hairline separating summary and action CTA
		var rule_y := rect.end.y - 49.0
		if rule_y > rect.position.y + 84.0:
			var r_left := rect.position.x + 26.0
			var r_right := rect.end.x - 22.0
			draw_line(Vector2(r_left, rule_y), Vector2(r_right, rule_y), Color(accent, lerpf(0.16, 0.32, _hover_t) * a), 1.0, true)
			_draw_diamond(Vector2(r_left, rule_y), 2.0, Color(accent, lerpf(0.36, 0.64, _hover_t) * a), true)
		# Crisp miniature geometric seal emblem in the top-right corner
		_draw_mode_seal(Vector2(rect.end.x - 34.0, rect.position.y + 36.0), 13.5, Color(accent, lerpf(0.36, 0.66, _hover_t) * a))

	# 8. Keyboard focus halo
	if _focused:
		var focus_pts := _chamfer_poly(rect.grow(2.5), cut + 1.5)
		draw_polyline(_closed_poly(focus_pts), Color(Visuals.GOLD_EDGE, 0.72 * a), 1.8, true)

func _draw_lobby_action_btn(a: float) -> void:
	var w := size.x
	var h := size.y
	if w < 28.0 or h < 24.0:
		return
	var press_y := 1.2 if _pressed else (-0.6 * _hover_t)
	var rect := Rect2(Vector2(0.0, press_y), Vector2(w, h))
	var cut := 7.0

	# Soft compact shadow
	var sh_y := 1.0 if _pressed else lerpf(2.2, 3.4, _hover_t)
	for layer in range(2, 0, -1):
		var expand := float(layer) * 1.1
		var s_rect := Rect2(rect.position + Vector2(-expand * 0.25, sh_y + float(layer) * 0.8), rect.size + Vector2(expand * 0.5, expand * 0.3))
		draw_colored_polygon(_chamfer_poly(s_rect, cut + 0.6), Color(0.18, 0.15, 0.10, (0.04 if _pressed else 0.055) * a))

	# Warm tablet surface
	var fill := Visuals.PRESSED if _pressed else Visuals.RAISED.lerp(Visuals.SURFACE, _hover_t * 0.85)
	var outer_pts := _chamfer_poly(rect, cut)
	draw_colored_polygon(outer_pts, Color(fill, a))

	# Delicate top inner highlight
	draw_line(
		Vector2(rect.position.x + cut + 1.0, rect.position.y + 1.5),
		Vector2(rect.end.x - cut - 1.0, rect.position.y + 1.5),
		Color(1.0, 0.99, 0.96, (0.20 if _pressed else 0.55) * a), 1.0, true
	)

	# Outer chamfered bronze frame + subtle inner chamfer hairline
	var edge_col := Visuals.BORDER.lerp(Visuals.GOLD_EDGE, lerpf(0.32, 0.92, _hover_t))
	draw_polyline(_closed_poly(outer_pts), Color(edge_col, lerpf(0.84, 0.98, _hover_t) * a), 1.4, true)
	var inner_pts := _chamfer_poly(rect.grow(-3.5), maxf(3.5, cut - 2.0))
	draw_polyline(_closed_poly(inner_pts), Color(Visuals.GOLD, lerpf(0.16, 0.34, _hover_t) * a), 1.0, true)

	# Compact bronze corner accents + side center diamond rivets
	_draw_chamfer_clasps(rect, cut, 6.0, Color(Visuals.GOLD_EDGE, lerpf(0.55, 0.92, _hover_t) * a), 1.8)
	var rivet_col := Color(Visuals.GOLD_EDGE, lerpf(0.36, 0.80, _hover_t) * a)
	_draw_diamond(Vector2(rect.position.x + 11.0, rect.get_center().y), 2.1, rivet_col, true)
	_draw_diamond(Vector2(rect.end.x - 11.0, rect.get_center().y), 2.1, rivet_col, true)

	if _focused:
		draw_polyline(_closed_poly(_chamfer_poly(rect.grow(2.2), cut + 1.2)), Color(Visuals.GOLD_EDGE, 0.72 * a), 1.6, true)

func _draw_lobby_divider(a: float) -> void:
	var y := size.y * 0.5
	var w := size.x
	if w < 40.0:
		return
	var left_x := 6.0
	var right_x := w - 6.0
	# Left & right ornamental diamond clasps + clean dual-weight bronze rule
	_draw_diamond(Vector2(left_x, y), 3.4, Color(accent, 0.65 * a), true)
	_draw_diamond(Vector2(left_x + 11.0, y), 1.9, Color(accent, 0.42 * a), true)
	draw_line(Vector2(left_x + 18.0, y), Vector2(right_x - 18.0, y), Color(accent, 0.34 * a), 1.15, true)
	draw_line(Vector2(left_x + 18.0, y + 3.0), Vector2(right_x - 18.0, y + 3.0), Color(accent, 0.11 * a), 1.0, true)
	_draw_diamond(Vector2(right_x - 11.0, y), 1.9, Color(accent, 0.36 * a), true)
	_draw_diamond(Vector2(right_x, y), 3.0, Color(accent, 0.48 * a), false, 1.1)

func _draw_mode_seal(center: Vector2, half: float, color: Color) -> void:
	# Understated chamfered square seal frame with crisp geometric mode motif
	var seal_rect := Rect2(center - Vector2(half, half), Vector2(half * 2.0, half * 2.0))
	var pts := _chamfer_poly(seal_rect, 3.8)
	draw_colored_polygon(pts, Color(color.r, color.g, color.b, color.a * 0.12))
	draw_polyline(_closed_poly(pts), color, 1.15, true)
	var inner_c := Color(color.r, color.g, color.b, minf(1.0, color.a * 1.15))
	var r := half * 0.54
	match badge:
		"twin":
			# Interlocking twin diamonds (2v2 龙虎对阵)
			_draw_diamond(center + Vector2(-r * 0.42, 0.0), r * 0.66, inner_c, false, 1.25)
			_draw_diamond(center + Vector2(r * 0.42, 0.0), r * 0.66, inner_c, false, 1.25)
			_draw_diamond(center, 1.8, inner_c, true)
		"contract":
			# Concentric rotated seal knot (契约印信)
			var sq := Rect2(center - Vector2(r * 0.56, r * 0.56), Vector2(r * 1.12, r * 1.12))
			draw_rect(sq, inner_c, false, 1.15)
			_draw_diamond(center, r * 0.82, inner_c, false, 1.15)
		"five":
			# Five-star / five-seat balanced pentagon seal
			var pent := PackedVector2Array()
			for i in range(5):
				var ang := -PI * 0.5 + float(i) * TAU / 5.0
				pent.append(center + Vector2.from_angle(ang) * r * 0.88)
			draw_polyline(_closed_poly(pent), inner_c, 1.15, true)
			draw_circle(center, 1.9, inner_c)
		"eight":
			# Octagonal Bagua-inspired double ring seal (八阵)
			var oct := _chamfer_poly(Rect2(center - Vector2(r * 0.86, r * 0.86), Vector2(r * 1.72, r * 1.72)), r * 0.5)
			draw_polyline(_closed_poly(oct), inner_c, 1.15, true)
			draw_arc(center, r * 0.40, 0.0, TAU, 24, inner_c, 1.1, true)
		"landlord":
			# Triple-peak crown / grand tripartite crest (斗地主 1v2)
			var crown := PackedVector2Array([
				center + Vector2(-r * 0.92, r * 0.52),
				center + Vector2(-r * 0.72, -r * 0.42),
				center + Vector2(-r * 0.28, r * 0.06),
				center + Vector2(0.0, -r * 0.76),
				center + Vector2(r * 0.28, r * 0.06),
				center + Vector2(r * 0.72, -r * 0.42),
				center + Vector2(r * 0.92, r * 0.52),
			])
			draw_polyline(crown, inner_c, 1.35, true)
			draw_line(center + Vector2(-r * 0.82, r * 0.72), center + Vector2(r * 0.82, r * 0.72), inner_c, 1.2, true)
		_:
			_draw_diamond(center, r * 0.7, inner_c, false, 1.15)

func _draw_vertical_ribbon(x: float, y0: float, y1: float, width: float, color: Color) -> void:
	var hw := width * 0.5
	var tip := width * 0.95
	var poly := PackedVector2Array([
		Vector2(x, y0),
		Vector2(x + hw, y0 + tip),
		Vector2(x + hw, y1 - tip),
		Vector2(x, y1),
		Vector2(x - hw, y1 - tip),
		Vector2(x - hw, y0 + tip),
	])
	draw_colored_polygon(poly, color)

func _draw_chamfer_clasps(rect: Rect2, cut: float, wing: float, color: Color, width: float) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	# Top-left
	draw_polyline(PackedVector2Array([
		Vector2(x0, y0 + cut + wing), Vector2(x0, y0 + cut),
		Vector2(x0 + cut, y0), Vector2(x0 + cut + wing, y0)
	]), color, width, true)
	# Top-right
	draw_polyline(PackedVector2Array([
		Vector2(x1 - cut - wing, y0), Vector2(x1 - cut, y0),
		Vector2(x1, y0 + cut), Vector2(x1, y0 + cut + wing)
	]), color, width, true)
	# Bottom-right
	draw_polyline(PackedVector2Array([
		Vector2(x1, y1 - cut - wing), Vector2(x1, y1 - cut),
		Vector2(x1 - cut, y1), Vector2(x1 - cut - wing, y1)
	]), color, width, true)
	# Bottom-left
	draw_polyline(PackedVector2Array([
		Vector2(x0 + cut + wing, y1), Vector2(x0 + cut, y1),
		Vector2(x0, y1 - cut), Vector2(x0, y1 - cut - wing)
	]), color, width, true)

func _draw_diamond(center: Vector2, r: float, color: Color, filled: bool, width: float = 1.0) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -r),
		center + Vector2(r, 0.0),
		center + Vector2(0.0, r),
		center + Vector2(-r, 0.0),
	])
	if filled:
		draw_colored_polygon(pts, color)
	else:
		draw_polyline(_closed_poly(pts), color, width, true)

func _chamfer_poly(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.45)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	return PackedVector2Array([
		Vector2(x0 + c, y0),
		Vector2(x1 - c, y0),
		Vector2(x1, y0 + c),
		Vector2(x1, y1 - c),
		Vector2(x1 - c, y1),
		Vector2(x0 + c, y1),
		Vector2(x0, y1 - c),
		Vector2(x0, y0 + c),
	])

func _stepped_inner_poly(rect: Rect2, step: float) -> PackedVector2Array:
	var s := minf(step, minf(rect.size.x, rect.size.y) * 0.25)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	return PackedVector2Array([
		Vector2(x0 + s, y0),
		Vector2(x1 - s, y0),
		Vector2(x1 - s, y0 + s),
		Vector2(x1, y0 + s),
		Vector2(x1, y1 - s),
		Vector2(x1 - s, y1 - s),
		Vector2(x1 - s, y1),
		Vector2(x0 + s, y1),
		Vector2(x0 + s, y1 - s),
		Vector2(x0, y1 - s),
		Vector2(x0, y0 + s),
		Vector2(x0 + s, y0 + s),
	])

func _closed_poly(pts: PackedVector2Array) -> PackedVector2Array:
	var closed := PackedVector2Array(pts)
	if not pts.is_empty():
		closed.append(pts[0])
	return closed
