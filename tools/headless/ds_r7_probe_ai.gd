## R7 failure-analysis recorder for the FROZEN v6 strategy (the 1560-game validation policy).
## Pinned to the frozen baseline copy, NOT the live controller: the Lead is concurrently
## editing src/ai/controllers/difficulty_ai_controller.gd into v7, and analysis of the
## frozen validation rows must stay on the byte-identical v6 behaviour.
## Subclasses the frozen controller so game behaviour is byte-identical; logging only.
extends "res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v6_difficulty_ai_controller.gd"

const KEEP_EVENT_KEYS := [
	"seat_id", "source_seat_id", "target_seat_id", "health_before", "health_after", "amount",
	"attribute", "count", "phase", "winning_camp", "reason_code", "reason", "cause", "card_id",
	"card_ids", "definition_id", "identity_id", "camp_id", "targets", "target_index", "target_count",
	"trick_nullified", "expected_effective", "use_effective", "action", "prevented",
	"prevent_reason", "damage_amount", "slash_index", "durability", "dying_seat_id",
	"required_responses", "completed_responses",
]

var records: Array = []

func _faces(list: Array) -> Array:
	var out: Array = []
	for face in list:
		if not face is Dictionary:
			continue
		out.append({
			"id": int(face.get("card_id", -1)),
			"def": str(face.get("definition_id", "")),
			"suit": int(face.get("suit", -1)),
			"rank": int(face.get("rank", 0)),
		})
	return out

func _defs(list: Array) -> Array:
	var out: Array = []
	for face in list:
		if face is Dictionary:
			out.append(str(face.get("definition_id", "")))
	return out

func _face_of(card_id: int, observation: Dictionary) -> Dictionary:
	var face := _face(card_id, observation)
	return {"id": card_id, "def": str(face.get("definition_id", "")),
		"suit": int(face.get("suit", -1)), "rank": int(face.get("rank", 0))}

func _player_rows(observation: Dictionary) -> Array:
	var out: Array = []
	for p in observation.get("players", []):
		out.append({
			"seat": int(p.get("seat_id", -1)),
			"hero": str(p.get("hero_id", "")),
			"hp": int(p.get("health", 0)),
			"max": int(p.get("max_health", 0)),
			"hand": int(p.get("hand_count", 0)),
			"alive": bool(p.get("alive", false)),
			"dying": bool(p.get("dying", false)),
			"lord": bool(p.get("is_lord", false)),
			"reveal": int(p.get("identity_reveal", 0)),
			"ident": str(p.get("identity_id", "")),
			"camp": str(p.get("camp_id", "")),
			"equip": _faces(p.get("equipment", [])),
			"judge": _defs(p.get("judgment", [])),
			"treasure": _defs(p.get("treasure", [])),
			"flags": p.get("flags", []).duplicate(),
			"faction": str(p.get("faction_id", "")),
			"skills": p.get("hero_runtime", {}).get("skills", []).duplicate(),
		})
	return out

func _event_delta(observation: Dictionary) -> Array:
	var out: Array = []
	for ev in observation.get("public_events", []):
		var p: Dictionary = ev.get("payload", {})
		var keep := {}
		for key in KEEP_EVENT_KEYS:
			if p.has(key):
				keep[key] = p[key]
		if p.has("card_face"):
			keep["face"] = p["card_face"]
		if p.has("trick_face"):
			keep["trick_face"] = p["trick_face"]
		if p.has("public_card_faces"):
			keep["public_faces"] = p["public_card_faces"]
		if p.has("window"):
			var w: Dictionary = p["window"]
			keep["window"] = {
				"trick_face": w.get("trick_face", {}),
				"target_seat_id": int(w.get("target_seat_id", -1)),
				"expected_effective": bool(w.get("expected_effective", false)),
				"trick_nullified": bool(w.get("trick_nullified", false)),
				"depth": int(w.get("depth", 0)),
			}
		out.append({"seq": int(ev.get("seq", 0)), "type": str(ev.get("type", "")), "p": keep})
	return out

func _cancelled_now(observation: Dictionary) -> Array:
	var out: Array = []
	var cur_key := _state_key(observation)
	for name in cancelled_actions.keys():
		if str(cancelled_actions[name]) == cur_key:
			out.append(str(name))
	return out

func _relation_rows(observation: Dictionary) -> Array:
	var out: Array = []
	var own_seat := int(observation.get("observer_seat_id", -1))
	for p in observation.get("players", []):
		var seat := int(p.get("seat_id", -1))
		if seat == own_seat or not p.get("alive", false):
			continue
		out.append({
			"seat": seat,
			"rel": _relation(seat, observation),
			"friend": _known_friend(seat, observation),
			"score": _target_score(seat, observation),
			"dist": _visible_distance(own_seat, seat, observation),
		})
	return out

func _snapshot(observation: Dictionary, request: Dictionary) -> Dictionary:
	var own := _player(int(observation.get("observer_seat_id", -1)), observation)
	var kind := str(request.get("kind_token", ""))
	var context: Dictionary = request.get("context", {})
	var row := {
		"i": records.size(),
		"kind": kind,
		"reason": str(context.get("reason", "")),
		"round": int(observation.get("round", 0)),
		"turn": int(observation.get("turn", {}).get("turn_number", 0)),
		"phase": int(observation.get("turn", {}).get("phase_index", 0)),
		"turn_seat": int(observation.get("turn", {}).get("turn_seat_id", -1)),
		"self": {
			"seat": int(observation.get("observer_seat_id", -1)),
			"ident": str(own.get("identity_id", "")),
			"camp": str(own.get("camp_id", "")),
			"hp": int(own.get("health", 0)),
			"max": int(own.get("max_health", 0)),
			"hand": _faces(observation.get("own_hand", [])),
			"equip": _faces(own.get("equipment", [])),
			"flags": own.get("flags", []).duplicate(),
			"ren": int(own.get("ren_count", 0)),
		},
		"players": _player_rows(observation),
		"events": _event_delta(observation),
		"rel": _relation_rows(observation),
		"tendency": lord_tendency.duplicate(true),
		"cancelled": cancelled_actions.size(),
		"cancelled_now": _cancelled_now(observation),
		"last_action": last_attempted_action,
		"nullify_window": observation.get("nullify_window", {}),
	}
	# Request shape (owner-visible) and per-candidate scoring.
	match kind:
		"CHOOSE_ACTION":
			var actions: Array = request.get("actions", [])
			var rows: Array = []
			for action in actions:
				var aname := str(action.get("name", ""))
				var adef := str(action.get("definition_id", ""))
				var item := {
					"name": aname,
					"def": adef,
					"card": int(action.get("card_id", -1)),
					"targets": action.get("targets", []).duplicate(),
					"forced": int(action.get("forced_slash_target_seat_id", -1)),
					"score": _action_score(action, observation, request),
					"harm": _harms_known_friend(action, observation),
				}
				var is_attack := adef in ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", "jiedao"] or aname == "use_vision_slash"
				if is_attack:
					var preds: Array = []
					for target in action.get("targets", []):
						var seat := int(target)
						var d := {"seat": seat, "rel": _relation(seat, observation)}
						if adef in ["sha", "huosha", "leisha"] or aname == "use_vision_slash":
							d["dmg"] = _predict_slash_damage(action, seat, observation, false)
							var tp := _player(seat, observation)
							d["armor"] = _defs(tp.get("equipment", []))
							d["thp"] = int(tp.get("health", 0))
							d["dist"] = _visible_distance(int(observation.get("observer_seat_id", -1)), seat, observation)
							d["protected"] = _is_target_card_protected(seat, observation)
						preds.append(d)
					item["preds"] = preds
				rows.append(item)
			row["actions"] = rows
			if request.get("actions", []).size() > 0:
				row["action_count"] = actions.size()
		"CHOOSE_CARDS":
			var cards: Array = request.get("card_candidates", [])
			var card_rows: Array = []
			for card_id in cards:
				var f := _face_of(int(card_id), observation)
				f["value"] = _card_value(int(card_id), observation)
				card_rows.append(f)
			row["cards"] = card_rows
			row["min"] = int(request.get("min_count", 0))
			row["max"] = int(request.get("max_count", 0))
			row["can_pass"] = bool(request.get("can_pass", false))
			row["pass_rule"] = _pass_cards(str(context.get("reason", "")), observation, request)
			row["ctx"] = {
				"dying_seat_id": int(context.get("dying_seat_id", -1)),
				"target_seat_id": int(context.get("target_seat_id", -1)),
				"damage_amount": int(context.get("damage_amount", 0)),
				"required_responses": int(context.get("required_responses", 0)),
				"completed_responses": int(context.get("completed_responses", 0)),
				"slash_limit": int(context.get("slash_limit", 0)),
				"slash_used_this_turn": int(context.get("slash_used_this_turn", 0)),
			}
		"CHOOSE_TARGETS":
			var targets: Array = request.get("target_candidates", [])
			var trows: Array = []
			for seat in targets:
				trows.append({"seat": int(seat), "rel": _relation(int(seat), observation),
					"friend": _known_friend(int(seat), observation),
					"score": _target_score(int(seat), observation),
					"dist": _visible_distance(int(observation.get("observer_seat_id", -1)), int(seat), observation)})
			row["targets"] = trows
			row["min"] = int(request.get("min_targets", 0))
		"CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE":
			row["options"] = request.get("options", []).duplicate()
			row["can_pass"] = bool(request.get("can_pass", false))
	return row

func choose(observation: Dictionary, request: Dictionary) -> Dictionary:
	# Advance the public-event cursor first so relations/tendency reflect this request.
	_learn(observation)
	var row := _snapshot(observation, request)
	var out: Dictionary = super.choose(observation, request)
	row["out"] = out
	records.append(row)
	return out
