## Diagnostic inventory controller: records every decision of the current strategy.
## Subclasses the live strategy so behaviour is byte-identical; only adds logging.
extends "res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v6_difficulty_ai_controller.gd"

const ATTACK_DEFS := ["sha", "huosha", "leisha", "juedou", "huogong", "shunshouqianyang", "guohechaiqiao", "lebusishu", "bingliangcunduan", "jiedao"]
const EXPLICIT_OPTION_REASONS := ["wuyong_tiewan_offer", "wuyong_tiewan_response", "wuyong_yinren", "boqing_draw_offer", "jiantian_mingbai", "longgong_sanqi_suit", "longgong_longjia", "longgong_sanqi", "longgong_longzu", "longgong_sanqi_rescue", "fairy_fanghua", "fairy_liuli_gain", "fairy_lianbu", "fairy_zunya", "fairy_qi_offer", "fairy_qi_region", "fairy_qi_states", "baguazhen_confirm", "cixiongshuangguijian_confirm", "cixiongshuangguijian_choice"]

var log_rows: Array = []

func _relation_bucket(rel: float) -> String:
	if rel > 0.05: return "enemy"
	if rel < -0.05: return "friend"
	return "neutral"

func choose(observation: Dictionary, request: Dictionary) -> Dictionary:
	var kind := str(request.get("kind_token", ""))
	var row := {
		"round": int(observation.get("round", 0)),
		"turn_number": int(observation.get("turn", {}).get("turn_number", 0)),
		"kind": kind,
		"reason": str(request.get("context", {}).get("reason", "")),
		"difficulty": difficulty,
	}
	var own := _player(int(observation.get("observer_seat_id", -1)), observation)
	row["own_seat"] = int(observation.get("observer_seat_id", -1))
	row["own_identity"] = str(own.get("identity_id", ""))
	row["own_camp"] = str(own.get("camp_id", ""))
	row["own_hp"] = int(own.get("health", 0))
	row["own_hand"] = observation.get("own_hand", []).size()
	var result := super.choose(observation, request)
	row["ok"] = bool(result.get("ok", false))
	row["error"] = str(result.get("error", ""))
	var payload: Dictionary = result.get("payload", {})

	match kind:
		"CHOOSE_ACTION":
			var actions: Array = request.get("actions", [])
			var chosen_name := str(payload.get("action_kind", ""))
			var chosen_def := ""
			var chosen: Dictionary = {}
			var chosen_card := int(payload.get("card_id", -2))
			var chosen_targets: Array = payload.get("targets", [])
			for action in actions:
				if chosen_card >= 0 and int(action.get("card_id", -1)) != chosen_card: continue
				var atargets: Array = action.get("targets", [])
				if str(atargets) != str(chosen_targets): continue
				chosen = action
				break
			if chosen.is_empty():
				for action in actions:
					if str(action.get("name", "")) == chosen_name:
						chosen = action
						break
			if not chosen.is_empty():
				chosen_def = str(chosen.get("definition_id", ""))
				if chosen_targets.is_empty(): chosen_targets = chosen.get("targets", [])
			row["chosen"] = chosen_name
			row["chosen_def"] = chosen_def
			row["n_actions"] = actions.size()
			row["action_scores"] = []
			for action in actions:
				row["action_scores"].append([str(action.get("name", "")), str(action.get("definition_id", "")), _action_score(action, observation, request)])
			row["action_scores"].sort_custom(func(a: Array, b: Array) -> bool: return float(a[2]) > float(b[2]))
			if row["action_scores"].size() > 6: row["action_scores"] = row["action_scores"].slice(0, 6)
			var target_buckets: Array = []
			var protected_hit := false
			var zero_damage_hit := false
			var target_info: Array = []
			if not chosen.is_empty() and (chosen_def in ATTACK_DEFS or chosen_name == "use_vision_slash"):
				for tgt in chosen_targets:
					var seat := int(tgt)
					var rel := _relation(seat, observation)
					target_buckets.append(_relation_bucket(rel))
					if _is_target_card_protected(seat, observation): protected_hit = true
					var predicted := 0
					if chosen_def in ["sha", "huosha", "leisha"] or chosen_name == "use_vision_slash":
						predicted = _predict_slash_damage(chosen, seat, observation, false)
						if predicted <= 0: zero_damage_hit = true
					var tp := _player(seat, observation)
					target_info.append({"seat": seat, "rel": rel, "hp": int(tp.get("health", 0)), "hand": int(tp.get("hand_count", 0)), "pred_dmg": predicted})
			row["attack"] = chosen_def in ATTACK_DEFS or chosen_name == "use_vision_slash"
			row["target_buckets"] = target_buckets
			row["protected_hit"] = protected_hit
			row["zero_damage_hit"] = zero_damage_hit
			row["target_info"] = target_info
			row["is_pass"] = chosen_name == "pass"
			if not chosen.is_empty() and (chosen_def in ATTACK_DEFS or chosen_name == "use_vision_slash") and target_buckets.has("neutral"):
				row["debug_chosen_raw"] = chosen
				row["debug_relations"] = {}
				row["debug_target_scores"] = {}
				for p in observation.get("players", []):
					var ps := int(p.get("seat_id", -1))
					row["debug_relations"][ps] = _relation(ps, observation)
					row["debug_target_scores"][ps] = _target_score(ps, observation)
				row["debug_living"] = 0
				row["debug_players"] = []
				for p in observation.get("players", []):
					row["debug_players"].append([int(p.get("seat_id", -1)), str(p.get("camp_id", "")), str(p.get("alive", false)), int(p.get("health", 0)), int(p.get("hand_count", 0)), str(p.get("is_lord", false)), str(p.get("equipment", []))])
			row["is_wine"] = chosen_def == "jiu"
			row["is_tao"] = chosen_def == "tao"
			row["passed_over_attack"] = false
			if chosen_name == "pass" or chosen_def not in ["sha", "huosha", "leisha", "juedou", "huogong"]:
				for action in actions:
					var adef := str(action.get("definition_id", ""))
					if adef in ["sha", "huosha", "leisha"]:
						for tgt in action.get("targets", []):
							if _relation(int(tgt), observation) > 0.05 and not _harms_known_friend(action, observation):
								row["passed_over_attack"] = true
								break
					if row["passed_over_attack"]: break
		"CHOOSE_CARDS":
			row["chosen"] = "pass" if bool(payload.get("pass", false)) else str(payload.get("card_ids", []))
			row["n_candidates"] = request.get("card_candidates", []).size()
			row["min_count"] = int(request.get("min_count", 0))
			row["max_count"] = int(request.get("max_count", 0))
		"CHOOSE_TARGETS":
			row["chosen"] = str(payload.get("targets", []))
			row["n_candidates"] = request.get("target_candidates", []).size()
			var buckets: Array = []
			for tgt in payload.get("targets", []):
				buckets.append(_relation_bucket(_relation(int(tgt), observation)))
			row["target_buckets"] = buckets
		"CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE":
			var options: Array = request.get("options", [])
			row["chosen"] = str(payload.get("option", "pass" if bool(payload.get("pass", false)) else ""))
			row["options"] = options
			row["is_default_first"] = not (row["reason"] in EXPLICIT_OPTION_REASONS)
		_:
			row["chosen"] = str(payload)
	log_rows.append(row)
	return result

