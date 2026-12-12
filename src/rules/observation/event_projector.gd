## Whitelist historical visibility; never infer past secrecy from a card's current zone.
extends RefCounted
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
## Battle log actions. Tianming grants are filtered by viewer before projection.
const LOG_ACTION_FIELDS := {
	"longming": ["amount", "total"], "wu_grant": ["skill"], "wu_nu": ["total"], "wu_used": ["skill"],
	"wu_mark": [], "wu_invalid": [], "wu_palace": [], "wu_jimo": [], "wu_rumeng": ["skill"],
	"hudao_mark": [], "xunji_charge": ["amount", "charges", "charge_max"], "xunji_expand": ["cost", "charge_max"], "xunji_upgrade": ["cost", "charges", "charge_max", "level"], "mingge_level": ["level"],
	"honglian_mingjie": ["amount", "weights"], "honglian_mingjie_weights": ["weights", "round"],
	"honglian_mingjia": ["targets"], "honglian_chunqiu": ["fortune", "health"],
	"honglian_huiwu_awakened": [], "honglian_shilian_awakened": [], "honglian_duzun_awakened": [],
	"honglian_huiwu_record": ["hand_count", "health"], "honglian_huiwu_restored": ["hand_count", "health"],
	"honglian_shilian_judged": ["hearts", "card_id"], "honglian_zhouli": ["definition_id"],
	"honglian_zhouli_next": ["definition_id", "count"], "honglian_guangyin": ["temporary"],
	"qihai_hu_added": ["count", "remaining"], "qihai_cleared": [],
	"jueji_activated": ["count", "targets", "amounts"],
	"zunya_activated": ["round"], "fanghua_resolved": ["suit_count", "energy", "energy_restored", "level"],
	"fairy_effect_prevented": ["effect_kind", "reason", "round", "protection_skill"],
	"mingbai_pierced_fairy": ["effect_kind", "protection_skill", "card_id"],
	"liuli_loss_prevented": [], "jiantian_viewed": ["view_kind", "count"],
	"longzu_activated": ["targets"], "jinghun_states_cleared": [],
	"chain_toggle": ["chained_before", "chained_after", "card_id"],
	"chain_damaged_and_reset": [], "conduct_chain_reset": [],
	"harvest_gained": ["gained_card_id"], "recast": ["card_id", "definition_id"],
	"zhuqueyushan_convert_to_fire": ["card_id"], "qinggangjian_ignore_armor": [],
	"tengjia_immune_normal_slash": [], "tengjia_immune_aoe": [],
	"baguazhen_judgment": ["is_red"], "baguazhen_judgment_no_result": [],
	"guanshifu_force_damage": [], "qinglongyanyuedao_continue_slash": ["card_id"],
	"gudingdao_bonus": ["bonus"], "fangtianhuaji_last_hand_card_declared": ["targets", "target_count"],
	"wine_damage_boost": [], "wine_boost_consumed": [],
	"indulgence_judgment": ["passed"], "supply_shortage_judgment": ["passed"],
	"delayed_trick_skipped_phase": ["phase"], "phase_skipped": ["phase", "reason"],
	"turn_skipped": ["reason"],
	"landlord_bahu": ["card_id"], "landlord_qiangyi": [],
}

static func project(kernel: RefCounted, events: Array, seat: int, kind: String = "auto") -> Dictionary:
	var access := Observation.resolve_observer(kernel, seat, kind)
	if not access.ok: return access
	seat = int(access.seat)
	var result: Array = []
	for event in events:
		var event_type := str(event.get("type", ""))
		var data: Dictionary = event
		if event_type == "PHASE_ACTION" and data.get("action", "") == "hudao_mark" \
				and not kernel.fengjiuge.can_see_tianming(kernel, seat, int(data.get("seat_id", -1))):
			# Keep the event cursor advancing without exposing the action or recipient.
			result.append({"seq": event.get("seq", 0), "type": "", "payload": {}})
			continue
		var payload := {}
		for key in ["seat_id", "source_seat_id", "target_seat_id", "health_before", "health_after", "amount", "attribute", "count", "phase", "winning_camp", "reason_code"]:
			if data.has(key): payload[key] = data[key]
		if event_type in ["CARDS_DRAWN", "HEALTH_RECOVERED", "HEALTH_LOST", "DAMAGE_APPLIED", "DAMAGE_TIMING", "HAND_DISCARDED", "SLASH_DODGED", "DYING_STARTED", "DYING_RESCUED"]:
			for key in ["requested", "empty_draw_count", "reason", "cause", "before", "after", "card_id", "timing", "prevented", "prevent_reason", "action", "hand_size_after", "hand_limit", "amount_before", "amount_after", "original_target_seat_id"]:
				if data.has(key): payload[key] = data[key]
		if event_type == "DAMAGE_APPLIED":
			# A Hudao redirect is logged immediately before its applied damage.
			# Preserve the publicly declared recipient for identity inference.
			var previous_index := int(event.get("seq", 0)) - 2
			if previous_index >= 0 and previous_index < kernel.journal.events.size():
				var previous: Dictionary = kernel.journal.events[previous_index]
				if previous.get("timing", "") == "HUDAO_TRANSFERRED" and previous.get("source_seat_id") == data.get("source_seat_id") \
						and previous.get("target_seat_id") == data.get("target_seat_id"):
					payload["original_target_seat_id"] = int(previous.original_target_seat_id)
		if event_type == "CARDS_DRAWN":
			# Some handlers append an immediate summary of the same ZoneService draw.
			var index := int(event.get("seq", 0)) - 2
			if index >= 0 and index < kernel.journal.events.size():
				var previous: Dictionary = kernel.journal.events[index]
				var summary: bool = data.get("draw_summary", false) or (not data.get("card_ids", []).is_empty() or data.get("reason") != previous.get("reason")) and str(data.get("reason", "")) in ["trick_wuzhongshengyou", "recast_draw", "cixiongshuangguijian"]
				payload["draw_summary_duplicate"] = summary and previous.get("type", "") == "CARDS_DRAWN" and previous.get("seat_id") == data.get("seat_id") and previous.get("card_ids", []) == data.get("card_ids", []) and previous.get("requested") == data.get("requested")
		if event_type == "DECISION_ACCEPTED" and int(data.get("seat_id", -1)) == seat:
			# Own private decisions only, never another participant's selected card.
			payload["decision"] = data.get("decision", {}).duplicate(true)
			payload["input_seq"] = data.get("input_seq", 0)
		if event_type == "ZONE_MOVE":
			for key in ["source_zone_id", "target_zone_id", "count", "reason", "actor_seat_id"]:
				if data.has(key): payload[key] = data[key]
			var source: RefCounted = kernel.state.zone(StringName(str(data.get("source_zone_id", ""))))
			var target: RefCounted = kernel.state.zone(StringName(str(data.get("target_zone_id", ""))))
			if source != null and target != null:
				payload["source_owner"] = source.owner_seat_id
				payload["target_owner"] = target.owner_seat_id
				payload["source_kind"] = source.kind
				payload["target_kind"] = target.kind
			for key in ["seat_id", "source_seat_id", "target_seat_id"]:
				if data.get("context", {}).has(key): payload[key] = data.context[key]
			var is_snatch := str(data.get("reason", "")) == "trick_snatch"
			var visible := false
			if source != null and target != null and target.kind not in [CardEnums.ZoneKind.MAIN_DECK, CardEnums.ZoneKind.OUT_OF_GAME]:
				visible = is_snatch or _public_zone(source) or _public_zone(target) or source.kind == CardEnums.ZoneKind.HAND and source.owner_seat_id == seat or target.kind == CardEnums.ZoneKind.HAND and target.owner_seat_id == seat
			if visible and not data.get("cards_masked", false):
				payload["card_ids"] = data.get("card_ids", []).duplicate()
				payload["displaced_card_ids"] = data.get("displaced_card_ids", []).duplicate()
			else: payload["cards_masked"] = true
			if source != null and target != null and target.kind not in [CardEnums.ZoneKind.MAIN_DECK, CardEnums.ZoneKind.OUT_OF_GAME] and (is_snatch or _public_zone(source) or _public_zone(target)) and not data.get("cards_masked", false):
				payload["public_card_faces"] = _log_faces(kernel, data.get("card_ids", []))
				payload["displaced_faces"] = _log_faces(kernel, data.get("displaced_card_ids", []))
		if event_type == "CARDS_DRAWN" and int(data.get("seat_id", -1)) == seat:
			payload["card_ids"] = data.get("drawn_card_ids", data.get("card_ids", [])).duplicate()
		if event_type in ["CARD_USED", "CARD_RESPONDED", "IDENTITY_REVEALED", "GAME_FINISHED"]:
			for key in ["card_id", "card_ids", "definition_id", "identity_id", "camp_id", "revealed_identities", "surviving_members"]:
				if data.has(key): payload[key] = data[key]
		if event_type == "PHASE_ACTION" and str(data.get("action", "")) in ["longgong_shang_added", "longjia_resolved", "sangong_response_supplied", "sanqi_resolved"]:
			for key in ["action", "count", "prevented", "suit_count", "judgments"]:
				if data.has(key): payload[key] = data[key]
		if event_type == "PHASE_ACTION" and str(data.get("action", "")) in ["hunya_activated", "hunya_consumed", "quanjian_activated", "quanjian_hit", "tongfeng_resolved"]:
			for key in ["action", "count", "remaining", "hits", "next_damage", "flipped"]:
				if data.has(key): payload[key] = data[key]
		if event_type == "PHASE_ACTION" and str(data.get("action", "")) in ["tiewan_collected", "tiewan_response_supplied", "yinren_added", "qibing_awakened", "songyoufeng_sent", "wuxianfeng_activated", "wuxianfeng_tick"]:
			for key in ["action", "count", "remaining"]:
				if data.has(key): payload[key] = data[key]
		if event_type == "PHASE_ACTION" and str(data.get("action", "")) in ["siming_loss", "mingbai_consumed", "max_health_reduced"]:
			for key in ["action", "prevented", "max_health", "max_health_before", "durability", "reason"]:
				if data.has(key): payload[key] = data[key]
		if event_type in ["CARD_USED", "CARD_RESPONDED"]:
			# Declared use/response objects are public, including rescue and duel context.
			for key in ["targets", "dying_seat_id", "against_card_id", "context", "virtual", "skill_id", "xianling_level", "slash_index", "energy_cost", "uncounterable", "forced_slash_target_seat_id", "vision_weapon", "cause"]:
				if data.has(key): payload[key] = data[key]
			if event_type == "CARD_USED" and data.has("effect_scope_id"):
				var scope: RefCounted = kernel.scope(int(data.effect_scope_id))
				if scope != null:
					payload["effect_target_face"] = Observation.scope_face(kernel, scope)
					var against: RefCounted = kernel.store.card(int(scope.source_card_id))
					payload["effect_target"] = {"seat_id": int(scope.source_seat_id),
						"card_id": int(scope.source_card_id), "definition_id": String(against.definition_id) if against != null else ""}
			payload["card_face"] = _log_face(kernel, int(data.get("card_id", -1)))
			if not payload.card_face.is_empty() and data.get("definition_id", "") != "":
				payload.card_face.definition_id = data.definition_id
			if not payload.has("definition_id") and not payload.card_face.is_empty(): payload["definition_id"] = payload.card_face.definition_id
			payload["material_faces"] = _log_faces(kernel, data.get("source_card_ids", data.get("card_ids", [])))
			payload["against_face"] = _log_face(kernel, int(data.get("against_card_id", -1)))
		if event_type in ["DAMAGE_APPLIED", "HEALTH_RECOVERED", "SLASH_DODGED"]:
			payload["card_face"] = _log_face(kernel, int(data.get("card_id", -1)))
		if event_type == "HAND_DISCARDED": payload["public_card_faces"] = _log_faces(kernel, data.get("card_ids", []))
		if event_type == "PHASE_ACTION" and LOG_ACTION_FIELDS.has(str(data.get("action", ""))):
			payload["action"] = data.action
			for key in LOG_ACTION_FIELDS[str(data.action)]:
				if data.has(key): payload[key] = data[key]
			if data.has("gained_card_id"): payload["gained_face"] = _log_face(kernel, int(data.gained_card_id))
			if data.has("card_id"): payload["card_face"] = _log_face(kernel, int(data.card_id))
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

static func _log_face(kernel: RefCounted, card_id: int) -> Dictionary:
	var face := Observation.card_face(kernel, card_id)
	# Durability changes over time; a historical card label uses its immutable face.
	face.erase("durability")
	if face.erase("converted"):
		face.definition_id = String(kernel.store.card(card_id).printed_definition_id)
	return face

static func _log_faces(kernel: RefCounted, ids: Array) -> Array:
	var result: Array = []
	for id in ids: result.append(_log_face(kernel, int(id)))
	return result

static func _public_zone(zone: RefCounted) -> bool:
	return zone.kind in [CardEnums.ZoneKind.DISCARD_PILE, CardEnums.ZoneKind.PROCESSING, CardEnums.ZoneKind.EQUIPMENT, CardEnums.ZoneKind.JUDGMENT, CardEnums.ZoneKind.TREASURE]
