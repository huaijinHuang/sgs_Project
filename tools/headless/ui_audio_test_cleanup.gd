extends RefCounted
## A stopped player can still have playback references on the audio thread.
## Observe their release instead of assuming a fixed delay is sufficient.

static func released(references: Array) -> bool:
	for reference in references:
		if reference.get_ref() != null: return false
	return true

static func wait_for_release(tree: SceneTree, references: Array, timeout_ms: int = 2000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not released(references) and Time.get_ticks_msec() < deadline:
		await tree.create_timer(0.02).timeout
	return released(references)

static func stream_references(audio: Node) -> Array:
	var references: Array = []
	for bank in audio.banks.values():
		for stream in bank.values(): references.append(weakref(stream))
	return references

static func playback_references(audio: Node) -> Array:
	var references: Array = []
	for voice in audio.players:
		if voice.has_stream_playback(): references.append(weakref(voice.get_stream_playback()))
	return references

static func dispose_screen(tree: SceneTree, screen: Control) -> bool:
	# Snapshot in a synchronous helper, so loop temporaries cannot retain a WAV
	# across the awaits below and make the observer itself keep it alive.
	var streams := stream_references(screen.ui_audio)
	# Prevent deferred hover/focus callbacks from starting another sound.
	screen.ui_audio.configure(false, 0.0)
	screen.ui_audio.stop()
	screen.model.close()
	screen.queue_free()
	await tree.process_frame
	# The bank is gone now. Any surviving WAV is retained by a playback.
	return await wait_for_release(tree, streams)
