extends SceneTree
const Audio = preload("res://src/presentation/ui/ui_audio.gd")
const Context = preload("res://tests/framework/test_context.gd")
const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")
var ctx := Context.new()
var sound: Node

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[0] if not args.is_empty() else "res://.local/AudioStyle"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	sound = Audio.new()
	root.add_child(sound)
	sound.set_process(false)
	sound.configure(true, 0.65)
	ctx.begin_suite("selectable_sound_banks_and_responsive_clicks")
	ctx.begin_test("hover, windows and judgment stay silent")
	for index in range(50):
		for cue in Audio.SILENT_CUES: sound.play(cue)
	ctx.eq(sound.played_count, 0, "decorative requests produce no sound")
	ctx.end_test()
	ctx.begin_test("rapid direct clicks bypass battle clocks without stealing battle voice")
	sound.play("damage")
	var start_clicks: int = sound.played_count
	var battle_stream: AudioStream = sound.players[1].stream
	for index in range(20):
		sound._process(0.1)
		sound.play("click" if index % 2 == 0 else "select")
	ctx.eq(sound.played_count, start_clicks + 20, "every intentional 100ms click gets feedback")
	ctx.eq(sound.players[1].stream, battle_stream, "clicks never replace battle sound")
	sound.play("select")
	ctx.eq(sound.played_count, start_clicks + 20, "same-frame duplicate feedback is suppressed")
	sound.stop()
	ctx.end_test()
	ctx.begin_test("rapid mixed events cannot bypass shared battle cooldown")
	sound.play("damage")
	var battle_start: int = sound.played_count
	for cue in ["heal", "slash", "fire", "thunder", "chain", "death", "ward"]:
		sound._process(0.1)
		sound.play(cue)
	ctx.eq(sound.played_count, battle_start, "mixed cues and an AOE burst share one cooldown")
	sound._process(0.5)
	sound.play("heal")
	ctx.eq(sound.played_count, battle_start + 1, "a later important event can sound")
	ctx.end_test()
	ctx.begin_test("same-cue burst remains bounded at every playback speed")
	for step in [0.05, 0.35, 0.65]:
		sound.stop()
		var start: int = sound.played_count
		for index in range(30):
			sound._process(step)
			sound.play("damage")
		ctx.check(sound.played_count - start <= ceili(30 * step / (Audio.REPEAT_GAP_MS / 1000)) + 1, "repeated hits respect slower cue interval")
	ctx.end_test()
	ctx.begin_test("victory replaces effects and protects quiet ending")
	sound.stop()
	sound.play("damage")
	var count: int = sound.played_count
	sound.play("victory")
	ctx.eq(sound.played_count, count + 1, "victory is not lost behind hit cooldown")
	for cue in ["click", "heal", "death", "victory", "defeat"]: sound.play(cue)
	ctx.eq(sound.played_count, count + 2, "ending suppresses repeated battle cues but still permits a direct click")
	ctx.end_test()
	ctx.begin_test("mute, zero volume and reset")
	sound.stop()
	count = sound.played_count
	sound.configure(false, 0.65)
	sound.play("damage")
	sound.configure(true, 0)
	sound.play("damage")
	ctx.eq(sound.played_count, count, "muting and zero gain remain silent")
	sound.configure(true, 0.65)
	sound.stop()
	sound.play("heal")
	ctx.eq(sound.played_count, count + 1, "new match resets cooldowns")
	sound.configure(true, 0.4)
	for voice in sound.players:
		ctx.check(absf(voice.volume_db - linear_to_db(0.4) - float(voice.get_meta("cue_gain_db", -1.0))) < 0.001, "volume changes preserve per-cue gain")
	sound.configure(true, 0.65)
	ctx.end_test()
	ctx.begin_test("soft attack and bounded waveform")
	var fingerprints: Array = []
	for palette in Audio.Palette.STYLES:
		sound.set_style(str(palette.id))
		var fingerprint: PackedByteArray = sound.clips.click.data
		for previous in fingerprints: ctx.check(fingerprint != previous, "styles have distinct waveforms")
		fingerprints.append(fingerprint)
		if palette.id == Audio.Development2.STYLE_ID: _check_imported_bank()
		else: _check_bank(str(palette.id))
	ctx.eq(sound.banks.size(), Audio.Palette.STYLES.size(), "all sound banks cache independently")
	sound.set_style("invalid-style")
	ctx.eq(sound.style, Audio.Palette.DEFAULT, "unknown style safely falls back")
	ctx.end_test()
	ctx.begin_test("preview cancellation and exported samples")
	sound.preview()
	ctx.check(sound.preview_active, "preview starts")
	sound.cancel_preview()
	count = sound.played_count
	await create_timer(1.0).timeout
	ctx.check(not sound.preview_active, "closing preview cancels sequence")
	ctx.eq(sound.played_count, count, "cancelled preview never resumes its next cue")
	sound.preview()
	sound.set_style("qin")
	count = sound.played_count
	await create_timer(1.0).timeout
	ctx.check(not sound.preview_active, "switching style cancels previous audition")
	ctx.eq(sound.played_count, count, "old bank never resumes after switch")
	for palette in Audio.Palette.STYLES:
		sound.set_style(str(palette.id))
		_export_sample(output + "/" + str(palette.label) + "_试听.wav")
	ctx.end_test()
	ctx.begin_test("cached banks released before audio server shutdown")
	battle_stream = null
	var streams := AudioCleanup.stream_references(sound)
	sound.configure(false, 0.0)
	sound.stop()
	sound.queue_free()
	await process_frame
	ctx.check(await AudioCleanup.wait_for_release(self, streams), "all banks release their buffers")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("六套音效风格与点击反馈回归", "separate input voices, original WAV bank, levels and preview cancellation", "run_audio_style_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _check_imported_bank() -> void:
	var seen := {}
	ctx.eq(sound.clips.size(), Audio.Development2.CUE_MAP.size(), "all imported cue aliases are available")
	for cue in Audio.Development2.CUE_MAP:
		var source_cue: String = Audio.Development2.CUE_MAP[cue]
		var raw := FileAccess.get_file_as_bytes(Audio.Development2.AUDIO_FILES[source_cue])
		var clip: AudioStreamWAV = sound.clips[cue]
		ctx.eq(raw.slice(0, 4).get_string_from_ascii(), "RIFF", "source is a WAV container")
		ctx.eq(int(raw.decode_u16(20)), 1, "source is PCM")
		ctx.eq(int(raw.decode_u16(22)), 1, "source is mono")
		ctx.eq(int(raw.decode_u16(34)), 16, "source is 16-bit")
		ctx.eq(raw.slice(36, 40).get_string_from_ascii(), "data", "source has canonical PCM header")
		ctx.eq(int(raw.decode_u32(40)), raw.size() - 44, "complete source sample data")
		ctx.eq(clip.data, raw.slice(44), "original source waveform preserved for " + cue)
		ctx.eq(clip.mix_rate, int(raw.decode_u32(24)), "source sample rate preserved")
		seen[source_cue] = true
	ctx.eq(seen.size(), 8, "all eight source assets are used")
	var count: int = sound.played_count
	sound.play("death")
	ctx.eq(sound.played_count, count, "source style keeps unsupported death cue silent")

func _check_bank(palette: String) -> void:
	for cue in sound.clips:
		var clip: AudioStreamWAV = sound.clips[cue]
		var peak := 0
		var largest_step := 0
		var previous := 0
		var energy := 0.0
		for index in range(clip.data.size() / 2):
			var sample := clip.data.decode_s16(index * 2)
			peak = maxi(peak, absi(sample))
			largest_step = maxi(largest_step, absi(sample - previous))
			previous = sample
			energy += pow(sample / 32768.0, 2)
		var rms := sqrt(energy / (clip.data.size() / 2))
		var output_db := linear_to_db(rms * 0.65) + Audio.cue_gain_db(cue)
		ctx.check(peak > 0 and peak <= ceili(Audio.PEAK_CEILING * 32768), "normalized clip has peak headroom: " + cue)
		ctx.check(largest_step < 14000, "no isolated full-scale impulse: " + palette + "/" + cue)
		ctx.check(output_db >= -26 and output_db <= -17, "audible RMS range at default gain: " + cue)
		print("AUDIO_LEVEL %s/%s rms_db_at_65pct=%.1f peak_db=%.1f" % [palette, cue, output_db, linear_to_db(peak / 32768.0)])
		ctx.eq(clip.data.decode_s16(0), 0, "onset starts at zero")

func _export_sample(path: String) -> void:
	var demo := PackedByteArray()
	for item in [["click", 0.12], ["select", 0.12], ["click", 0.18], ["slash", 1.0], ["damage", 1.0], ["heal", 0.6], ["victory", 0.3]]:
		var clip: AudioStreamWAV = sound.clips[item[0]]
		# Match production per-category gain at the default master volume.
		var gain := 0.65 * db_to_linear(Audio.cue_gain_db(item[0]))
		var data := clip.data.duplicate()
		for index in range(data.size() / 2): data.encode_s16(index * 2, int(data.decode_s16(index * 2) * gain))
		demo.append_array(data)
		demo.resize(demo.size() + int(item[1] * Audio.RATE) * 2)
	var preview := AudioStreamWAV.new()
	preview.format = AudioStreamWAV.FORMAT_16_BITS
	preview.mix_rate = Audio.RATE
	preview.data = demo
	ctx.eq(preview.save_to_wav(path), OK, "export representative sequence")
