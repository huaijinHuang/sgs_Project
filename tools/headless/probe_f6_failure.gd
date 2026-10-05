extends SceneTree
const Files = preload("res://src/rules/records/snapshot_codec.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")

func _initialize() -> void:
	var read := Files.read_file("res://.local/F6/release_games/8_normal_900101_record.json")
	if not read.ok:
		print(read)
		quit(1)
		return
	var restored := Full.restore(read.value.initial)
	if not restored.ok:
		print(restored)
		quit(1)
		return
	var session: RefCounted = restored.session
	var count := 0
	for op in read.value.operations:
		if op.op == "advance":
			var boundary: RefCounted = session.advance(op.budget)
			if String(boundary.status) in ["ERROR", "SPEC_GAP"]:
				var frames: Array = []
				for frame in session.state.frames: frames.append({"kind": frame.kind_token(), "local": frame.local, "cursor": frame.step_cursor})
				print(JSON.stringify({"inputs": count, "error": String(boundary.error_code), "message": boundary.message, "frames": frames, "last_events": session.journal.events.slice(maxi(0, session.journal.size()-12))}))
				break
		else:
			var entry: Dictionary = read.value.inputs[op.index]
			var request: RefCounted = session.pending_request()
			var result: RefCounted = session.submit_decision(request.seat_id, entry.raw)
			if not result.accepted:
				print("replay rejected " + String(result.error_code))
				break
			count += 1
	session.close()
	quit(0)
