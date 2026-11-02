extends Control
## A silent fullscreen scene, driven only by detached presentation events.
const VIDEO_PATH := "res://assets/effects/fangfei/play.ogv"
const Blend = preload("res://assets/effects/fangfei/fullscreen_blend.gdshader")
const DURATION := 4.0
var player: VideoStreamPlayer
var age: float = 0.0
var playing: bool = false
var presentation_count: int = 0

static func event_caption(event: Dictionary, observation: Dictionary, definitions: Dictionary) -> String:
	var own := false
	for row in observation.get("players", []):
		if int(row.seat_id) == 1 and str(row.get("hero_id", "")) == "fangfei_xianzi": own = true
	if not own: return ""
	var p: Dictionary = event.get("payload", {})
	if int(p.get("seat_id", p.get("source_seat_id", -1))) != 1: return ""
	match str(event.get("type", "")):
		"CARD_USED", "CARD_RESPONDED":
			if str(p.get("skill_id", "")) == "xianling": return "仙灵"
			if definitions.get(str(p.get("definition_id", "")), {}).get("card_class", "") == "basic": return "基本牌"
		"PHASE_ACTION":
			return {"zunya_activated": "尊雅", "fanghua_resolved": "芳华", "fairy_effect_prevented": "尊雅" if p.get("protection_skill", "") == "zunya" else "清贵光环"}.get(str(p.get("action", "")), "")
		"ZONE_MOVE":
			if p.get("reason", "") == "lianbu" and int(p.get("target_owner", -1)) == 1: return "莲步"
	return ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	player = VideoStreamPlayer.new()
	player.name = "Video"
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.expand = true
	player.volume_db = -80
	var blend := ShaderMaterial.new()
	blend.shader = Blend
	player.material = blend
	add_child(player)
	player.finished.connect(clear_effect)
	hide()

func present(_title: String, bounds: Rect2) -> void:
	# Rapid consecutive uses share the current clip instead of stacking or
	# repeatedly restarting its first frame. The next use after it ends starts anew.
	if playing: return
	fit_bounds(bounds)
	player.stream = load(VIDEO_PATH)
	if player.stream == null: return
	age = 0
	playing = true
	presentation_count += 1
	modulate.a = 0
	show()
	player.play()

func fit_bounds(bounds: Rect2) -> void:
	position = bounds.position
	size = bounds.size
	player.position = Vector2.ZERO
	player.size = size
	var aspect := size.x / maxf(size.y, 1)
	var source_aspect := 1280.0 / 720.0
	var sample_scale := Vector2(minf(1, aspect / source_aspect), minf(1, source_aspect / maxf(aspect, 0.01)))
	player.material.set_shader_parameter("sample_scale", sample_scale)

func advance(delta: float, paused: bool = false) -> void:
	if not playing: return
	player.paused = paused
	if paused: return
	age += maxf(0, delta)
	var fade_in := smoothstep(0.0, 0.35, age)
	var fade_out := 1.0 - smoothstep(DURATION - 0.6, DURATION, age)
	modulate.a = minf(fade_in, fade_out)
	if age >= DURATION: clear_effect()

func clear_effect() -> void:
	playing = false
	hide()
	if player != null:
		player.stop()
		player.stream = null

