extends RefCounted
## Original offline WAV bank from project-development2 @ 7ba208a.
const STYLE_ID := "development2"
const AUDIO_FILES := {
	"click": "res://assets/audio/ui_click.wav",
	"card_play": "res://assets/audio/card_play.wav",
	"slash_hit": "res://assets/audio/slash_hit.wav",
	"fire_thunder": "res://assets/audio/fire_thunder.wav",
	"dodge_nullify": "res://assets/audio/dodge_nullify.wav",
	"heal_peach": "res://assets/audio/heal_peach.wav",
	"victory": "res://assets/audio/victory_fanfare.wav",
	"defeat": "res://assets/audio/defeat_ink.wav",
}
const CUE_MAP := {
	"click": "click", "select": "click",
	"slash": "card_play", "chain": "card_play", "equip": "card_play", "trick": "card_play",
	"fire": "fire_thunder", "thunder": "fire_thunder", "ward": "dodge_nullify",
	"heal": "heal_peach", "damage": "slash_hit", "victory": "victory", "defeat": "defeat",
}

static func load_bank() -> Dictionary:
	var sources := {}
	for cue in AUDIO_FILES:
		# As in the source SfxManager, read canonical 16-bit mono PCM directly;
		# playback also works before Godot has created its WAV import cache.
		var raw := FileAccess.get_file_as_bytes(AUDIO_FILES[cue])
		if raw.size() <= 44:
			push_error("Missing offline audio: " + AUDIO_FILES[cue])
			continue
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = int(raw.decode_u32(24))
		stream.stereo = false
		stream.data = raw.slice(44)
		sources[cue] = stream
	var bank := {}
	for cue in CUE_MAP:
		if sources.has(CUE_MAP[cue]): bank[cue] = sources[CUE_MAP[cue]]
	# The source has no death sound; leave that cue silent for this style.
	return bank
