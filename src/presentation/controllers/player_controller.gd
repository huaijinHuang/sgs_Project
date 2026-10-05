extends RefCounted
## Submission lives outside rule state. A draft is bound to a request and controller epoch.
var queued: Dictionary = {}

func queue(payload: Dictionary, request_id: String, epoch: int) -> void:
	queued = {"payload": payload.duplicate(true), "request_id": request_id, "epoch": epoch}

func choose(_observation: Dictionary, request: Dictionary) -> Dictionary:
	if queued.is_empty(): return {"ok": true, "waiting": true}
	var draft := queued.duplicate(true)
	queued.clear()
	if draft.request_id != request.get("request_id"): return {"ok": false, "error": "EXPIRED_PLAYER_DRAFT"}
	return {"ok": true, "payload": draft.payload, "epoch": draft.epoch}

func snapshot() -> Dictionary:
	return {"type": "player"}

func restore(data: Dictionary) -> bool:
	queued.clear()
	return data.get("type") == "player"
