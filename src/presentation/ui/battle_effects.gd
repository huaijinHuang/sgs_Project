extends Control
## Volumetric light-bloom combat effects from public UI events. No access to sessions, cards or RNG.
const MAX_EFFECTS := 18
const FLIGHT_TIME := 0.24
var enabled: bool = true
var active: Array = []

static func style_for(definition: Dictionary) -> String:
	var id := str(definition.get("definition_id", ""))
	if id in ["huosha", "huogong"]: return "fire"
	if id in ["leisha", "shandian"]: return "thunder"
	if id in ["sha", "juedou", "jiedaosharen"]: return "slash"
	if id in ["shan", "wuxiekeji"]: return "ward"
	if id in ["tao", "taoyuanjieyi"]: return "heal"
	if id == "tiesuolianhuan": return "chain"
	if definition.get("card_class", "") == "equipment": return "equip"
	return "trick"

static func tint_for(style: String) -> Color:
	return {"slash": Color("e6bc82"), "fire": Color("ff8c42"), "thunder": Color("7ab8ff"),
		"ward": Color("82d8c5"), "heal": Color("79d89c"), "chain": Color("9cb6cc"),
		"equip": Color("e2c478"), "trick": Color("dfc07e")}.get(style, Color("dfc07e"))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(clear_effects)

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled: clear_effects()

func clear_effects() -> void:
	active.clear()
	queue_redraw()

func advance(delta: float) -> void:
	if active.is_empty(): return
	for effect in active: effect.age += maxf(0, delta)
	active = active.filter(func(effect: Dictionary): return effect.age < effect.duration)
	queue_redraw()

func play_card(style: String, origin: Vector2, destination: Vector2, targets: Array, reveal: bool = false) -> void:
	if not enabled: return
	_push({"kind": "play", "style": style, "origin": origin, "destination": destination,
		"targets": targets.duplicate(), "reveal": reveal, "age": 0.0, "duration": 0.78})

func feedback(style: String, center: Vector2, amount: int, recovery: bool) -> void:
	if not enabled or amount <= 0: return
	_push({"kind": "feedback", "style": style, "center": center, "amount": amount,
		"recovery": recovery, "age": 0.0, "duration": 0.92})

func _push(effect: Dictionary) -> void:
	if active.size() >= MAX_EFFECTS: active.pop_front()
	active.append(effect)
	queue_redraw()

func _draw() -> void:
	for effect in active:
		if effect.kind == "play": _draw_play(effect)
		else: _draw_feedback(effect)

func _draw_play(effect: Dictionary) -> void:
	var age: float = effect.age
	var color := tint_for(effect.style)
	if age < FLIGHT_TIME:
		var progress := 1.0 - pow(1.0 - age / FLIGHT_TIME, 3)
		var head: Vector2 = effect.origin.lerp(effect.destination, progress)
		var tail: Vector2 = effect.origin.lerp(effect.destination, maxf(0, progress - 0.42))
		var flight_alpha := sin(progress * PI)
		_stroke(PackedVector2Array([tail, head]), color, flight_alpha, 2.8)
		_draw_bloom(head, 16.0, color, flight_alpha * 0.55)
		for index in range(8):
			var frac := float(index) / 7.0
			var point: Vector2 = tail.lerp(head, frac)
			draw_circle(point, 1.4 + frac * 2.8, Color(color.lightened(0.35), (0.10 + frac * 0.42) * flight_alpha))
	if age < 0.16: return
	var t := clampf((age - 0.16) / (effect.duration - 0.16), 0, 1)
	var alpha := sin(t * PI) * 0.88
	var center: Vector2 = effect.destination
	_draw_bloom(center, 36.0 + t * 28.0, color, alpha * 0.45)
	_draw_ring(center, 26.0 + t * 44.0, color, alpha * 0.42)
	_draw_sparks(center, t, color, alpha * 0.72, 10)
	if effect.reveal: return
	if effect.style in ["ward", "heal", "equip"]:
		_draw_symbol(effect.style, center, t, color, alpha)
		return
	for target in effect.targets:
		var endpoint: Vector2 = target
		if endpoint.distance_to(center) > 30:
			var tip := center.lerp(endpoint, minf(1, t * 3))
			_stroke(PackedVector2Array([center, tip]), color, alpha * 0.28, 1.6)
			_draw_bloom(tip, 12.0, color, alpha * 0.40)
		_draw_symbol(effect.style, endpoint, t, color, alpha)
	if effect.targets.is_empty(): _draw_symbol(effect.style, center, t, color, alpha)

func _draw_feedback(effect: Dictionary) -> void:
	var t: float = effect.age / effect.duration
	var alpha := minf(1, (1 - t) * 3)
	var color := tint_for(effect.style) if effect.recovery else Color("f08a6c")
	var center: Vector2 = effect.center
	_draw_bloom(center, 34.0 + t * 32.0, color, alpha * (1 - t) * 0.52)
	_draw_ring(center, 18.0 + t * 60.0, color, alpha * (1 - t) * 0.60)
	_draw_sparks(center, t, color, alpha * 0.9, 12)
	_draw_symbol(effect.style, center, t, tint_for(effect.style), alpha)
	var font := get_theme_font("font")
	var caption := ("+" if effect.recovery else "−") + str(effect.amount)
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var pos := center + Vector2(-width * 0.5, -38 - t * 44)
	pos.x = clampf(pos.x, 8, maxf(8, size.x - width - 8))
	pos.y = clampf(pos.y, 40, size.y - 12)
	_draw_bloom(pos + Vector2(width * 0.5, -12), 26.0, color, alpha * 0.38)
	draw_string_outline(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 6, Color(0.04, 0.06, 0.07, alpha * 0.94))
	draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(color.lightened(0.22), alpha))

func _draw_symbol(style: String, center: Vector2, t: float, color: Color, alpha: float) -> void:
	match style:
		"slash":
			# Volumetric glowing crescent blade sweep + white-hot core impact flare
			var s := 0.75 + t * 0.35
			var points := PackedVector2Array()
			for index in range(21):
				var f := float(index) / 20.0
				points.append(center + Vector2(-52 + f * 104, 42 - f * 84 + sin(f * PI) * 16.0) * s)
			_stroke(points, color, alpha, 4.2)
			_draw_bloom(center, 26.0 * (1.0 - t * 0.35), color.lightened(0.4), alpha * 0.65)
		"fire":
			# Volumetric rising ember spheres & glowing flame core
			_draw_bloom(center, 40.0 + t * 18.0, Color("ff6e2e"), alpha * 0.55)
			for index in range(12):
				var phase := float(index) / 12.0
				var angle := phase * TAU + t * 0.5
				var pt := center + Vector2(cos(angle) * (14.0 + t * 38.0), sin(angle) * 18.0 - t * (26.0 + float(index % 4) * 10.0))
				var r := (4.8 - t * 2.4) * (0.7 + float(index % 3) * 0.25)
				_draw_bloom(pt, r * 3.0, Color("ff7a30"), alpha * 0.65)
				draw_circle(pt, r, Color("fff0b8", alpha * 0.9))
		"thunder":
			# Volumetric plasma core + clean bright electric bolts
			_draw_bloom(center, 38.0, color.lightened(0.3), alpha * 0.58)
			for branch in range(3):
				var points := PackedVector2Array()
				for index in range(8):
					var f := float(index) / 7.0
					var jitter := sin(index * 2.5 + branch * 2.0) * 16.0 + (branch - 1) * 12.0
					points.append(center + Vector2(jitter, -54.0 + f * 108.0) * (0.82 + t * 0.26))
				_stroke(points, color.lightened(0.35) if branch == 0 else color, alpha * (1.0 - branch * 0.22), 2.8 if branch == 0 else 1.5)
		"heal":
			# Soft volumetric jade-peach light bloom + floating translucent luminous orbs
			_draw_bloom(center, 42.0 + t * 22.0, color, alpha * 0.55)
			_draw_ring(center, 22.0 + t * 28.0, color.lightened(0.25), alpha * 0.65)
			for i in range(8):
				var a := i * TAU / 8.0 + t * 0.4
				var pt := center + Vector2(cos(a) * (18.0 + t * 18.0), sin(a) * 14.0 - t * (28.0 + float(i % 3) * 8.0))
				_draw_bloom(pt, 7.5, color.lightened(0.3), alpha * 0.55)
				draw_circle(pt, 2.4 * (1.0 - t * 0.3), Color(1.0, 0.99, 0.95, alpha * 0.9))
		"ward":
			# Luminous 3D-feel protective dome ripple
			var r := 32.0 + t * 20.0
			_draw_bloom(center, r * 1.15, color, alpha * 0.42)
			_draw_ring(center, r, color.lightened(0.2), alpha * 0.90)
			_draw_ring(center, r * 0.72, Color(1, 1, 1), alpha * 0.45)
		"chain":
			for index in range(5):
				var offset := Vector2((index - 2) * 15.0, sin(index * 0.9 + t * 3.0) * 6.0)
				var lc := center + offset
				draw_arc(lc, 10.0, 0, TAU, 24, Color(0.06, 0.10, 0.12, alpha * 0.45), 4.0, true)
				draw_arc(lc, 10.0, 0, TAU, 24, Color(color.lightened(0.2), alpha * 0.92), 2.2, true)
		_:
			_draw_bloom(center, 36.0 + t * 20.0, color, alpha * 0.48)
			_draw_ring(center, 26.0 + t * 26.0, color.lightened(0.2), alpha * 0.68)

func _draw_bloom(center: Vector2, radius: float, color: Color, alpha: float) -> void:
	for step in range(5, 0, -1):
		var frac := float(step) / 5.0
		draw_circle(center, radius * frac, Color(color, alpha * (0.14 if step > 1 else 0.32)))

func _draw_ring(center: Vector2, radius: float, color: Color, alpha: float) -> void:
	draw_arc(center, radius, 0, TAU, 64, Color(color, alpha * 0.22), 5.5, true)
	draw_arc(center, radius, 0, TAU, 64, Color(color.lightened(0.35), alpha), 1.6, true)

func _draw_sparks(center: Vector2, t: float, color: Color, alpha: float, count: int) -> void:
	for index in range(count):
		var direction := Vector2.from_angle(index * TAU / float(count) + 0.35)
		var reach := 16.0 + t * (46.0 + float(index % 3) * 14.0)
		var point := center + direction * reach + Vector2(0, t * t * 18.0)
		draw_circle(point, 2.2 * (1.0 - t * 0.55), Color(color.lightened(0.35), alpha * (1.0 - t)))
		draw_circle(point, 1.1 * (1.0 - t * 0.55), Color(1, 1, 1, alpha * (1.0 - t) * 0.85))

func _stroke(points: PackedVector2Array, color: Color, alpha: float, width: float) -> void:
	draw_polyline(points, Color(color, alpha * 0.14), width + 11.0, true)
	draw_polyline(points, Color(color, alpha * 0.30), width + 5.0, true)
	draw_polyline(points, Color(color.lightened(0.40), alpha), width, true)
