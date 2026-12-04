extends Control
## Local appearance only; it never reads a session or consumes match randomness.
const REAL := "res://assets/芳菲仙子原画/夜灯下的静谧书房少女.png"
const DIVINE := "res://assets/芳菲仙子原画/月下紫藤仙姝阅卷图.png"
const VIDEO := "res://assets/effects/fangfei/portrait.ogv"
const ROTATE_SECONDS := 4.0
const MODES := ["real", "divine", "dynamic"]
const NAMES := {"real": "夜灯书香", "divine": "月下芳菲", "dynamic": "芳菲流韵 · 动态"}
const Veil = preload("res://src/presentation/ui/hero_skin_veil.gd")
static var _textures: Dictionary = {}
var mode: String = ""
var preview: bool = false
var elapsed: float = 0.0
var art_index: int = 0
var picture: TextureRect
var video: VideoStreamPlayer
var veil: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	picture = TextureRect.new()
	picture.name = "OriginalArt"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	video = VideoStreamPlayer.new()
	video.name = "AnimatedArt"
	video.expand = true
	video.loop = true
	video.volume_db = -80
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(video)
	veil = Veil.new()
	veil.name = "EdgeVeil"
	add_child(veil)
	visibility_changed.connect(_sync_visibility)
	resized.connect(_fit)
	_fit()

func configure(value: String, dimensions: Vector2, as_preview: bool = false) -> void:
	preview = as_preview
	size = dimensions
	if mode != value:
		mode = value
		elapsed = 0
		art_index = 1 if mode == "divine" else 0
		video.stop()
		video.stream = null
		if mode == "dynamic":
			video.stream = load(VIDEO)
			video.play()
		elif mode in ["real", "divine"]:
			_show_original()
	visible = mode in MODES
	picture.visible = mode in ["real", "divine"]
	video.visible = mode == "dynamic"
	_fit()
	queue_redraw()
	_sync_visibility()

func _show_original() -> void:
	var path: String = [REAL, DIVINE][art_index]
	if not _textures.has(path): _textures[path] = load(path)
	picture.texture = _textures[path]
	_fit()

func restart_selection() -> void:
	elapsed = 0
	art_index = 1 if mode == "divine" else 0
	if mode in ["real", "divine"]: _show_original()
	elif mode == "dynamic":
		video.stop()
		video.play()
		_sync_visibility()

func _process(delta: float) -> void:
	if is_visible_in_tree(): advance(delta)

func advance(delta: float) -> void:
	if preview or mode not in ["real", "divine"]: return
	elapsed += maxf(0, delta)
	if elapsed >= ROTATE_SECONDS:
		art_index = (art_index + int(elapsed / ROTATE_SECONDS)) % 2
		elapsed = fmod(elapsed, ROTATE_SECONDS)
		_show_original()

func _fit() -> void:
	if picture == null: return
	picture.size = size
	picture.position = Vector2.ZERO
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not preview and picture.texture != null:
		var source_size := picture.texture.get_size()
		var scale_factor := maxf(size.x / source_size.x, size.y / source_size.y) * 1.10
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.size = source_size * scale_factor
		# Center the subject in the visible area beside the slim name rail.
		# Keep the top of the source so the header stays above the face.
		picture.position.x = clampf(size.x * 0.56 - picture.size.x * 0.62, size.x - picture.size.x, 0)
	var source_aspect := 368.0 / 480.0
	var height := minf(size.y, size.x / source_aspect) if preview else maxf(size.y, size.x / source_aspect) * 1.04
	video.size = Vector2(height * source_aspect, height)
	video.position = (size - video.size) * 0.5
	if not preview:
		video.position.x = clampf(size.x * 0.56 - video.size.x * 0.62, size.x - video.size.x, 0)
		video.position.y = 0
	veil.size = size
	veil.visible = not preview
	queue_redraw()

func _sync_visibility() -> void:
	if video != null: video.paused = not is_visible_in_tree()

func _exit_tree() -> void:
	if video != null:
		video.stop()
		video.stream = null
