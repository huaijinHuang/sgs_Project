extends Control
## Soft edge contrast for labels; no opaque panel crosses the portrait's body.
var left: GradientTexture2D
var top: GradientTexture2D
var bottom: GradientTexture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	left = _ramp(0.86, false)
	top = _ramp(0.76, true)
	bottom = _ramp(0.85, true, true)
	resized.connect(queue_redraw)
	queue_redraw()

func _ramp(alpha: float, vertical: bool, reverse: bool = false) -> GradientTexture2D:
	var paper := Color("f8f5ed")
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	gradient.colors = PackedColorArray([Color(paper, alpha), Color(paper, alpha * 0.92), Color(paper, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill_from = Vector2(0, 1) if reverse else Vector2.ZERO
	texture.fill_to = Vector2.ZERO if reverse else Vector2(0, 1) if vertical else Vector2(1, 0)
	return texture

func _draw() -> void:
	if left == null: return
	draw_texture_rect(left, Rect2(0, 0, 44, size.y), false)
	draw_texture_rect(top, Rect2(0, 0, size.x, 28), false)
	draw_texture_rect(bottom, Rect2(0, size.y - 28, size.x, 28), false)
