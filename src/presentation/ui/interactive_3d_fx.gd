extends Control
## Focused 3D card-play deal-flip & selection light-sweep controller.
## Zero hover micro-tilt or idle cost: completely dormant at rest.

const GlintShader = preload("res://src/presentation/ui/shaders/interactive_3d_glint.gdshader")

var target: Control
var settings: WeakRef
var rim_color: Color = Color("f2e4c2")

var _glint_rect: ColorRect
var _mat: ShaderMaterial
var _sweep_pos: float = -0.6
var _sweep_alpha: float = 0.0
var _sweep_active: bool = false
var _sweep_speed: float = 3.2
var _flight_tilt: float = 0.0

static func attach(host: Control, model: RefCounted, accent: Color = Color("f2e4c2")) -> Control:
	if host == null or host.is_queued_for_deletion():
		return null
	var existing: Control = host.get_node_or_null("Interactive3DFX")
	if existing != null:
		existing.rim_color = accent
		if existing._mat != null:
			existing._mat.set_shader_parameter("rim_color", accent)
		return existing
	var fx := preload("res://src/presentation/ui/interactive_3d_fx.gd").new()
	fx.name = "Interactive3DFX"
	fx.target = host
	fx.settings = weakref(model)
	fx.rim_color = accent
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(fx)
	return fx

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	_glint_rect = ColorRect.new()
	_glint_rect.name = "Glint3D"
	_glint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glint_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = GlintShader
	_mat.set_shader_parameter("rim_color", rim_color)
	_mat.set_shader_parameter("rect_size", size)
	_glint_rect.material = _mat
	add_child(_glint_rect)
	resized.connect(_sync_rect)
	set_process(false)

func _sync_rect() -> void:
	if _mat != null:
		_mat.set_shader_parameter("rect_size", size)

func _effects_on() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var model: RefCounted = settings.get_ref() if settings != null else null
	return model != null and model.effects_enabled

func trigger_glint_sweep(speed: float = 3.2, peak: float = 0.78) -> void:
	if not _effects_on(): return
	_sweep_pos = -0.35
	_sweep_alpha = peak
	_sweep_speed = speed
	_sweep_active = true
	set_process(true)

func play_deal_flip(travel_dx: float = 0.0, duration: float = 0.26) -> void:
	# Tactile 3D tabletop card deal-flip: direction-aware perspective turn + overhead lamp catchlight
	if not _effects_on(): return
	var dir := 1.0 if travel_dx > 24.0 else (-1.0 if travel_dx < -24.0 else -0.65)
	target.pivot_offset = target.size * 0.5
	target.scale = Vector2(0.74, 1.06)
	target.rotation = deg_to_rad(4.6 * dir)
	_flight_tilt = dir
	if _mat != null:
		_mat.set_shader_parameter("flight_tilt", _flight_tilt)
	trigger_glint_sweep(3.8, 0.92)
	var tw := target.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "scale", Vector2.ONE, duration)
	tw.tween_property(target, "rotation", 0.0, duration)
	tw.tween_method(_set_flight_tilt, _flight_tilt, 0.0, duration)

func _set_flight_tilt(value: float) -> void:
	_flight_tilt = value
	if _mat != null:
		_mat.set_shader_parameter("flight_tilt", _flight_tilt)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _sweep_active:
		_sweep_pos += _sweep_speed * dt
		if _sweep_pos >= 1.45:
			_sweep_active = false
			_sweep_alpha = 0.0
			_sweep_pos = -0.6
	if _mat != null:
		_mat.set_shader_parameter("sweep_pos", _sweep_pos)
		_mat.set_shader_parameter("sweep_alpha", _sweep_alpha if _sweep_active else 0.0)
		_mat.set_shader_parameter("flight_tilt", _flight_tilt)
		_mat.set_shader_parameter("rect_size", size)
	if not _sweep_active and absf(_flight_tilt) < 0.002:
		_flight_tilt = 0.0
		if _mat != null:
			_mat.set_shader_parameter("sweep_alpha", 0.0)
			_mat.set_shader_parameter("flight_tilt", 0.0)
		set_process(false)
