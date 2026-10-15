extends Node
## Original synthesized cues, cached once. Uses no global/game RNG and no downloads.
## Only presentation events may call this node; sound never drives settlement.
const RATE := 22050
const MAX_VOICES := 8
var enabled: bool = true
var volume: float = 0.55
var streams: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var last_played: Dictionary = {}
var played_counts: Dictionary = {}

func _ready() -> void:
	for cue in ["hover", "click", "select", "turn", "deal", "slash", "fire", "thunder", "ward", "heal", "chain", "equip", "trick", "damage", "judgment", "victory", "defeat"]:
		streams[cue] = _synthesize(cue)
	for index in range(MAX_VOICES):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)

func configure(active: bool, level: float) -> void:
	enabled = active
	volume = clampf(level, 0, 1)
	for voice in voices:
		voice.volume_db = linear_to_db(maxf(0.0001, volume))
		if not enabled or volume == 0: voice.stop()

func reset() -> void:
	for voice in voices: voice.stop()
	last_played.clear()

func _exit_tree() -> void:
	# Release playback and its buffers before the audio server shuts down.
	reset()
	for voice in voices: voice.stream = null
	streams.clear()
	voices.clear()

func play(cue: String) -> void:
	if not enabled or volume <= 0 or not streams.has(cue): return
	var now := Time.get_ticks_msec()
	var interval := 100 if cue == "hover" else 45
	if now - int(last_played.get(cue, -1000)) < interval: return
	last_played[cue] = now
	var voice: AudioStreamPlayer
	for item in voices:
		if not item.playing:
			voice = item
			break
	if voice == null:
		if cue == "hover": return
		voice = voices[0]
	voice.stream = streams[cue]
	voice.volume_db = linear_to_db(volume) + (-8.0 if cue == "hover" else 0.0)
	voice.play()
	played_counts[cue] = int(played_counts.get(cue, 0)) + 1

func _synthesize(cue: String) -> AudioStreamWAV:
	var duration := 1.65 if cue in ["victory", "defeat"] else 0.52 if cue in ["thunder", "heal", "turn"] else 0.30
	if cue == "hover": duration = 0.065
	if cue in ["click", "select"]: duration = 0.14
	var frequencies := {"hover": 880.0, "click": 620.0, "select": 740.0, "turn": 523.25,
		"deal": 280.0, "slash": 160.0, "fire": 110.0, "thunder": 62.0,
		"ward": 698.46, "heal": 659.25, "chain": 330.0, "equip": 440.0,
		"trick": 392.0, "damage": 100.0, "judgment": 587.33}
	var count := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	# Deterministic local noise: never advances the simulation's random stream.
	var noise_state: int = 7183
	for index in range(count):
		var t := float(index) / RATE
		var sample := 0.0
		if cue in ["victory", "defeat"]:
			var notes := [523.25, 659.25, 783.99, 1046.5] if cue == "victory" else [392.0, 349.23, 293.66, 261.63]
			for n in range(notes.size()):
				var age := t - n * 0.21
				if age >= 0:
					sample += (sin(TAU * notes[n] * age) + 0.22 * sin(TAU * notes[n] * 2.003 * age)) * exp(-age * 4.5) * minf(1, age * 100) * 0.18
		else:
			var frequency: float = frequencies.get(cue, 440.0)
			var envelope := minf(1, t * 180) * exp(-t * (12 if duration < 0.4 else 7)) * minf(1, (duration - t) * 80)
			var phase := TAU * frequency * t
			sample = (sin(phase) + 0.25 * sin(phase * 2.006) + 0.10 * sin(phase * 3.01)) * envelope * 0.32
			if cue in ["slash", "fire", "thunder", "damage", "deal"]:
				noise_state = (noise_state * 48271) % 2147483647
				var noise := float(noise_state) / 1073741823.5 - 1.0
				sample = (sin(phase * (1.0 - t * 0.6)) * 0.24 + noise * (0.12 if cue == "deal" else 0.25)) * envelope
		data.encode_s16(index * 2, int(clampf(sample, -0.85, 0.85) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
