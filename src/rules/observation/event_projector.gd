## Whitelist historical visibility; never infer past secrecy from a card's current zone.
extends RefCounted
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const CardEnums = preload("res://src/data/card_enums.gd")

static func project(kernel: RefCounted, events: Array, seat: int, kind: String = "auto") -> Dictionary:
	var access := Observation.resolve_observer(kernel, seat, kind)
	if not access.ok: return access
	seat = int(access.seat)
	var result: Array = []
	for event in events:
		var event_type := str(event.get("type", ""))
		var data: Dictionary = event
		var payload := {}
		for key in ["seat_id", "source_seat_id", "target_seat_id", "health_before", "health_after", "amount", "attribute", "count", "phase", "winning_camp", "reason_code"]:
			if data.has(key): payload[key] = data[key]
		if event_type == "DECISION_ACCEPTED" and int(data.get("seat_id", -1)) == seat:
			# Own private decisions only, never another participant's selected card.
			payload["decision"] = data.get("decision", {}).duplicate(true)
			payload["input_seq"] = data.get("input_seq", 0)
		if event_type == "ZONE_MOVE":
			for key in ["source_zone_id", "target_zone_id", "count"]:
				if data.has(key): payload[key] = data[key]
			var source: RefCounted = kernel.state.zone(StringName(str(data.get("source_zone_id", ""))))
			var target: RefCounted = kernel.state.zone(StringName(str(data.get("target_zone_id", ""))))
			var visible := false
			if source != null and target != null and target.kind not in [CardEnums.ZoneKind.MAIN_DECK, CardEnums.ZoneKind.OUT_OF_GAME]:
				visible = _public_zone(source) or _public_zone(target) or source.kind == CardEnums.ZoneKind.HAND and source.owner_seat_id == seat or target.kind == CardEnums.ZoneKind.HAND and target.owner_seat_id == seat
			if visible and not data.get("cards_masked", false):
				payload["card_ids"] = data.get("card_ids", []).duplicate()
				payload["displaced_card_ids"] = data.get("displaced_card_ids", []).duplicate()
			else: payload["cards_masked"] = true
		if event_type == "CARDS_DRAWN" and int(data.get("seat_id", -1)) == seat:
			payload["card_ids"] = data.get("drawn_card_ids", data.get("card_ids", [])).duplicate()
		if event_type in ["CARD_USED", "CARD_RESPONDED", "IDENTITY_REVEALED", "GAME_FINISHED"]:
			for key in ["card_id", "card_ids", "definition_id", "identity_id", "camp_id", "revealed_identities", "surviving_members"]:
				if data.has(key): payload[key] = data[key]
		if event_type in ["CARD_USED", "CARD_RESPONDED"]:
			# Declared use/response objects are public, including rescue and duel context.
			for key in ["targets", "dying_seat_id", "against_card_id", "context"]:
				if data.has(key): payload[key] = data[key]
			if event_type == "CARD_USED" and data.has("effect_scope_id"):
				var scope: RefCounted = kernel.scope(int(data.effect_scope_id))
				if scope != null:
					var against: RefCounted = kernel.store.card(int(scope.source_card_id))
					payload["effect_target"] = {"seat_id": int(scope.source_seat_id),
						"card_id": int(scope.source_card_id), "definition_id": String(against.definition_id) if against != null else ""}
		if event_type == "PHASE_ACTION" and str(data.get("action", "")) in ["pin_dian_reveal", "huogong_reveal", "harvest_reveal", "judgment_revealed", "judgment_replaced", "treasure_judgment_chosen", "judgment_effective", "judgment_no_result"]:
			for key in ["action", "revealed", "results", "card_id", "final_card_id", "definition_id", "suit", "rank", "shown_card_id", "revealed_card_ids", "reason", "reason_text", "trick_card_id"]:
				if data.has(key): payload[key] = data[key]
			if str(data.get("action", "")) in ["judgment_effective", "judgment_no_result"]:
				payload["trick_face"] = Observation.card_face(kernel, int(data.get("trick_card_id", -1)))
		if event_type == "PHASE_ACTION" and str(data.get("action", "")) == "trick_nullify_window_closed":
			var scope: RefCounted = kernel.scope(int(data.get("scope_id", -1)))
			if scope != null:
				payload["action"] = "trick_nullify_window_closed"
				payload["window"] = Observation.nullify_scope(kernel, scope)
				for key in ["target_index", "target_count"]:
					if data.has(key): payload.window[key] = data[key]
		result.append({"seq": event.get("seq", 0), "type": event_type, "payload": payload.duplicate(true)})
	return {"ok": true, "events": result}

static func _public_zone(zone: RefCounted) -> bool:
	return zone.kind in [CardEnums.ZoneKind.DISCARD_PILE, CardEnums.ZoneKind.PROCESSING, CardEnums.ZoneKind.EQUIPMENT, CardEnums.ZoneKind.JUDGMENT, CardEnums.ZoneKind.TREASURE]
