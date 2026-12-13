extends RefCounted

const Cards = preload("res://src/data/card_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Tactics = preload("res://src/ai/controllers/policy_tactics.gd")
const SLASHES := ["sha", "huosha", "leisha"]
const AOE := ["nanmanruqin", "wanjianqifa"]
const STRIP := ["guohechaiqiao", "shunshouqianyang"]
const DELAY := ["lebusishu", "bingliangcunduan"]
const CHOICES := ["wu_yizhi", "wu_yaowei", "wu_longting", "wu_palace", "wu_anxu", "wu_jimo"]
const NO_UNMARKED_RESPONSE := "no_unmarked_response"
const MARKED_RESPONSE_REASONS := [
	"slash_target_response", "trick_response", "duel_response",
	"nullify_window", "rescue_dying", "qinglong_continue_slash",
]


static func decision(bot: RefCounted, observation: Dictionary, request: Dictionary) -> Dictionary:
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var options: Array = request.get("options", [])
	var payload := {"kind": str(request.kind_token)}
	match reason:
		"wu_yizhi":
			payload.option = "pass" if _gain_cancels_imminent_win(bot, own, 10, -1, observation) else _pick(options, "发动异志")
		"wu_anxu":
			payload.option = "pass" if _gain_cancels_imminent_win(bot, own, 10, -1, observation) else _pick(options, "发动暗蓄")
		"wu_yaowei":
			var target := int(context.get("target_seat_id", -1))
			if bot._known_friend(target, observation) or _yaowei_cancels_imminent_win(bot, own, target, observation):
				payload.option = "pass"
			else:
				payload.option = _pick(options, "获得全部手牌和装备")
		"wu_longting":
			var target := int(context.get("target_seat_id", -1))
			payload.option = "pass" if bot._known_friend(target, observation) else _first_non_pass(options)
		"wu_palace":
			payload.option = _pick(options, "移除一个奴令此牌失效") if _should_use_palace(bot, own, int(context.get("target_seat_id", -1)), observation) else "pass"
		"wu_jimo":
			payload.option = "pass" if _can_survive_dying(own, observation) else _pick(options, "发动赍殁")
	return {"ok": true, "payload": payload}


static func _pick(options: Array, preferred: String) -> String:
	if options.has(preferred): return preferred
	return _first_non_pass(options)


static func _first_non_pass(options: Array) -> String:
	for option in options:
		if str(option) != "pass": return str(option)
	return "pass"


static func has_ambitious_alive(observation: Dictionary, exclude_seat: int = -1) -> bool:
	for player in observation.get("players", []):
		if int(player.get("seat_id", -1)) != exclude_seat and player.get("alive", false) and player.get("identity_id", "") == "ambitious":
			return true
	return false


static func marked_card_ids(observation: Dictionary) -> Dictionary:
	var marked := {}
	for face in observation.get("own_hand", []):
		if face.get("longting_marked", false):
			marked[int(face.get("card_id", -1))] = true
	return marked


static func non_converted_unmarked_hand(observation: Dictionary) -> Array:
	var ids: Array = observation.get("own_hand_card_ids", []).duplicate()
	for face in observation.get("own_hand", []):
		if face.get("converted", false) or face.get("longting_marked", false):
			ids.erase(int(face.get("card_id", -1)))
	return ids


static func filter_request(bot: RefCounted, request: Dictionary, observation: Dictionary) -> Dictionary:
	var marked := marked_card_ids(observation)
	if marked.is_empty(): return request
	var kind := str(request.get("kind_token", ""))
	if kind == "CHOOSE_ACTION":
		var actions: Array = request.get("actions", [])
		var clean_materials := non_converted_unmarked_hand(observation).size() >= 2
		var filtered_actions := actions.filter(func(action: Dictionary):
			var aname := str(action.get("name", ""))
			if aname == "recast": return true
			if aname == "use_vision_slash": return clean_materials
			return not marked.has(int(action.get("card_id", -1))))
		if filtered_actions.is_empty() or filtered_actions.size() == actions.size():
			return request
		var copy := request.duplicate()
		copy["actions"] = filtered_actions
		return copy
	if kind != "CHOOSE_CARDS": return request
	var reason := str(request.get("context", {}).get("reason", ""))
	if reason == "jiedaosharen_command":
		var victim := int(request.get("context", {}).get("forced_slash_target_seat_id", -1))
		if bot._known_friend(victim, observation): return request
		var clean_slashes: Array = request.get("card_candidates", []).filter(func(id: int): return not marked.has(int(id)))
		if clean_slashes.is_empty(): return request
		var copy := request.duplicate()
		copy["card_candidates"] = clean_slashes
		return copy
	if reason not in MARKED_RESPONSE_REASONS and not reason.ends_with("_response"):
		return request
	if not request.get("can_pass", false):
		var unmarked_only: Array = request.get("card_candidates", []).filter(func(id: int): return not marked.has(int(id)))
		if unmarked_only.size() < int(request.get("min_count", 1)): return request
		var copy := request.duplicate()
		copy["card_candidates"] = unmarked_only
		return copy
	var clean: Array = request.get("card_candidates", []).filter(func(id: int): return not marked.has(int(id)))
	if clean.size() == request.get("card_candidates", []).size(): return request
	var copy := request.duplicate()
	copy["card_candidates"] = clean
	if clean.is_empty(): copy[NO_UNMARKED_RESPONSE] = true
	return copy


static func _can_survive_dying(own: Dictionary, observation: Dictionary) -> bool:
	var runtime: Dictionary = own.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	# Chunqiu heals directly to pre-dying HP and is not blocked by Longren Jimie.
	if skills.has("chunqiu") and int(runtime.get("fortune", 0)) > 0:
		return true
	if runtime.get("longren_jimie", false):
		return false
	var needed := 1 - int(own.get("health", 0))
	if needed <= 0: return true
	var rescue := 0
	var suited_cards := 0
	for face in observation.get("own_hand", []):
		if int(face.get("suit", -1)) in range(4):
			suited_cards += 1
		if face.get("longting_marked", false): continue
		if str(face.get("definition_id", "")) in ["tao", "jiu"]:
			rescue += 1
	if rescue >= needed: return true
	if needed == 1 and skills.has("sanqi") and int(runtime.get("sanqi_disabled_round", -1)) != int(observation.get("round", 0)) and suited_cards > 0:
		return true
	return false


static func _should_use_palace(bot: RefCounted, own: Dictionary, source_seat: int, observation: Dictionary) -> bool:
	var source: Dictionary = bot._player(source_seat, observation)
	if source.is_empty(): return true
	var nu := int(source.get("hero_runtime", {}).get("nu", 0))
	var processing: Array = observation.get("processing", [])
	var is_vision := processing.size() >= 2
	var face: Dictionary = processing[-1] if not processing.is_empty() else {}
	var definition := "sha" if is_vision else str(face.get("definition_id", ""))
	if bot._is_target_card_protected(int(own.get("seat_id", -1)), observation) and definition not in AOE + ["taoyuanjieyi", "wugufengdeng"]:
		return false
	if definition == "taoyuanjieyi":
		return bot._team_heal_value(observation, false) < -10.0
	if definition == "wugufengdeng":
		var daoxin := int(own.get("hero_runtime", {}).get("daoxin", 99))
		if own.get("hero_runtime", {}).get("skills", []).has("longming") and daoxin < 85:
			return false
		var allies := 0
		var enemies := 0
		for player in observation.get("players", []):
			if not player.get("alive", false): continue
			if int(player.get("seat_id", -1)) == int(own.get("seat_id", -1)) or bot._known_friend(int(player.get("seat_id", -1)), observation):
				allies += 1
			elif bot._relation(int(player.get("seat_id", -1)), observation) > 0.2:
				enemies += 1
		return enemies >= allies + 2 and nu >= 2
	if definition in STRIP and bot._known_friend(source_seat, observation):
		return not bot._removable_control(own)
	if definition == "tiesuolianhuan":
		return not own.get("flags", []).has("CHAINED") and not bot._known_friend(source_seat, observation)
	if definition == "lebusishu" and own.get("hero_runtime", {}).get("skills", []).has("huijian"):
		return false
	if definition in SLASHES:
		if _slash_blocked_by_own_armor(own, source, definition, -1 if is_vision else int(face.get("suit", -1))):
			return false
	if bot._known_friend(source_seat, observation) and definition not in SLASHES + AOE + ["juedou", "huogong", "lebusishu", "bingliangcunduan"]:
		return false
	return true


static func _slash_blocked_by_own_armor(own: Dictionary, attacker: Dictionary, definition: String, suit: int) -> bool:
	var attacker_skills: Array = attacker.get("hero_runtime", {}).get("skills", [])
	if attacker_skills.has("longya") or attacker_skills.has("jianmei"): return false
	for eq in attacker.get("equipment", []):
		if str(eq.get("definition_id", "")) == "qinggangjian": return false
	# If Mingbai tower could have penetrated armor, keep defense conservative when tower holder is hostile.
	for eq in own.get("equipment", []):
		var armor := str(eq.get("definition_id", ""))
		if armor == "tengjia" and definition == "sha":
			return true
		if armor == "renwangdun" and suit in [Cards.Suit.SPADE, Cards.Suit.CLUB]:
			return true
	return false


static func _yaowei_cancels_imminent_win(bot: RefCounted, own: Dictionary, target_seat: int, observation: Dictionary) -> bool:
	var target: Dictionary = bot._player(target_seat, observation)
	if target.is_empty() or int(target.get("health", 1)) > 0: return false
	# When the dying enemy still has hand cards, looting strips all Peaches/Wines before dying rescue!
	if int(target.get("hand_count", 0)) > 0: return false
	var trun: Dictionary = target.get("hero_runtime", {})
	if trun.get("skills", []).has("chunqiu") and int(trun.get("fortune", 0)) > 0: return false
	if Tactics.teammate_rescue_chance(observation, target, 1) > 0.01: return false
	return _gain_cancels_imminent_win(bot, own, 10, target_seat, observation)


static func _gain_cancels_imminent_win(bot: RefCounted, own: Dictionary, gain_amount: int, dying_target: int, observation: Dictionary) -> bool:
	if own.get("identity_id", "") == "ambitious": return false
	var runtime: Dictionary = own.get("hero_runtime", {})
	if not runtime.get("skills", []).has("longming"): return false
	var daoxin := int(runtime.get("daoxin", 0))
	if daoxin >= 85 or daoxin + gain_amount < 85: return false
	if has_ambitious_alive(observation): return false
	var camp := str(own.get("camp_id", ""))
	if camp == "" or camp == "camp_spy": return false
	var survivor_other_than_own := false
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat == int(own.get("seat_id", -1)) or seat == dying_target or not player.get("alive", false): continue
		survivor_other_than_own = true
	if not survivor_other_than_own:
		# If Wu Shuai would be the sole survivor anyway, becoming ambitious still wins immediately!
		return false
	if dying_target > 0:
		return _death_wins_for_camp(camp, dying_target, observation)
	return false


static func _death_wins_for_camp(camp: String, dead_seat: int, observation: Dictionary) -> bool:
	var dead: Dictionary = {}
	for p in observation.get("players", []):
		if int(p.get("seat_id", -1)) == dead_seat: dead = p
	if dead.is_empty(): return false
	if camp in ["camp_rebel", "camp_farmer"] and dead.get("is_lord", false):
		return true
	if Modes.has_public_camps(StringName(observation.get("mode_id", ""))):
		for player in observation.get("players", []):
			var seat := int(player.get("seat_id", -1))
			if seat == dead_seat or not player.get("alive", false): continue
			if str(player.get("camp_id", "")) != camp:
				return false
		return true
	return false


static func action_score(bot: RefCounted, action: Dictionary, observation: Dictionary, request: Dictionary, base: float) -> float:
	if bot.difficulty not in ["normal", "hard"]: return base
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var runtime: Dictionary = own.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	var aname := str(action.get("name", ""))
	var definition := str(action.get("definition_id", ""))
	var card_id := int(action.get("card_id", -1))
	var face: Dictionary = bot._face(card_id, observation) if card_id > 0 else {}
	var equip_def := str(face.get("definition_id", definition))

	# Equipping stolen or held Longgong Palace grants Nu generation and card invalidation.
	if equip_def == "longgong_palace" and aname == "use_card":
		return maxf(base, 48.0)

	if definition == "jiu" and aname == "use_card":
		if own.get("flags", []).has("JIU_BOOST_READY"):
			if not own.get("yaowei_wine_stacks", false): return -100.0
			return _yaowei_wine_setup_score(bot, own, observation, request, _pending_wine_bonus(own))
		if skills.has("yaowei"):
			base = maxf(base, _yaowei_wine_setup_score(bot, own, observation, request))

	# Yaowei boosted-Slash target preference: reward targets whose hand & equipment will be looted.
	if (definition in SLASHES or aname == "use_vision_slash") and skills.has("yaowei") and own.get("flags", []).has("JIU_BOOST_READY") and base > 0.0:
		for seat in action.get("targets", []):
			var target_seat := int(seat)
			if bot._relation(target_seat, observation) <= 0.2: continue
			base += _yaowei_loot_bonus(bot, own, action, target_seat, observation)

	# Longting mark bonus on Slashes: marking 1 card disables a 1-card enemy's sole dodge completely.
	if (definition in SLASHES or aname == "use_vision_slash") and _has_treasure(own, "longting") and base > 0.0:
		for seat in action.get("targets", []):
			var target: Dictionary = bot._player(int(seat), observation)
			var hc := int(target.get("hand_count", 0))
			if bot._relation(int(seat), observation) > 0.2 and hc > 0:
				base += 10.0 if hc == 1 else (5.0 if hc == 2 else 2.5)

	# Longgong Palace mark spread: dealing damage to an un-marked active enemy grants a Nu shield mark.
	if (definition in SLASHES + AOE + ["juedou", "huogong"] or aname == "use_vision_slash") and _has_treasure(own, "longgong_palace") and base > 0.0:
		for seat in action.get("targets", []):
			var target: Dictionary = bot._player(int(seat), observation)
			if bot._relation(int(seat), observation) > 0.2 and int(target.get("hero_runtime", {}).get("nu", 0)) == 0:
				if bot._predicted_damage(action, int(seat), observation) != 0:
					base += 6.0

	# Longxing alternating-color Slash sequencing: play free_slash (opposite color) first to preserve quota,
	# or play the more abundant Slash color first when last_slash_color is empty.
	if skills.has("longxing") and base > 0.0 and (definition in SLASHES or aname == "use_vision_slash"):
		base += _longxing_slash_order_bonus(own, action, face, observation, request)

	# Longxing Fire Attack discipline: all Hearts become Huogong, so avoid firing with zero remaining cards
	# or when no suit in hand can cheaply pay against non-critical targets.
	if skills.has("longxing") and definition == "huogong" and aname == "use_card":
		var remaining := int(observation.get("own_hand_card_ids", []).size()) - 1
		var refill: bool = int(runtime.get("wuxianfeng_remaining", 0)) > 0 \
			and int(own.get("hand_count", 0)) <= int(own.get("max_health", 0)) \
			and int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0)) > 0
		if remaining <= 0 and not refill:
			return -100.0

	# Imminent team win at Daoxin 75..79: take the guaranteed lethal finish (+5 Daoxin < 85) before optional
	# card-draw plays (+10 Daoxin -> 85 Ambitious) that would dissolve the winning team.
	if skills.has("longming") and own.get("identity_id", "") != "ambitious":
		var daoxin := int(runtime.get("daoxin", 0))
		if daoxin >= 75 and daoxin < 85 and base > 0.0:
			if (definition in ["wuzhongshengyou", "shunshouqianyang"] or aname == "recast") and _has_guaranteed_team_finisher(bot, own, daoxin, observation, request):
				return -5.0

	# Ambitious multi-way endgame focus: prioritize breaking cooperating multi-member enemy camps.
	if own.get("identity_id", "") == "ambitious" and base > 0.0 and (definition in SLASHES + ["juedou", "huogong"] + STRIP + DELAY or aname == "use_vision_slash"):
		for seat in action.get("targets", []):
			base += _ambitious_focus_bonus(int(seat), observation)

	return base


static func counter_action_score(bot: RefCounted, action: Dictionary, observation: Dictionary, request: Dictionary, base: float) -> float:
	if bot.difficulty not in ["normal", "hard"]: return base
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var own_nu := int(own.get("hero_runtime", {}).get("nu", 0))
	var aname := str(action.get("name", ""))
	var definition := str(action.get("definition_id", ""))

	# Longzu (龙人寂灭) one-shot execution on enemy Longren (Zedao+ Wu Shuai or Rumeng Zedao heir).
	if aname == "longzu":
		var enemy_longren := 0
		var enemy_pre_jimo := false
		for player in observation.get("players", []):
			var seat := int(player.get("seat_id", -1))
			if not player.get("alive", false) or str(player.get("faction_id", "")) != "longren": continue
			if bot._is_target_card_protected(seat, observation): continue
			if seat == int(own.get("seat_id", -1)) or bot._known_friend(seat, observation) or bot._relation(seat, observation) < -0.2:
				return -100.0
			if bot._relation(seat, observation) > 0.2:
				enemy_longren += 1
				if int(player.get("hero_runtime", {}).get("daoxin", 99)) < 99 and not player.get("hero_runtime", {}).get("skills", []).has("jimo"):
					enemy_pre_jimo = true
		if enemy_longren > 0:
			return maxf(base, 92.0 if enemy_pre_jimo else 82.0)

	# Never drink Wine if every legal Slash target holds enemy Longgong Palace while we carry Nu > 0.
	if definition == "jiu" and aname == "use_card" and own_nu > 0 and base > 0.0:
		if not _has_unblocked_wine_slash_target(bot, own, observation, request):
			return -25.0

	if base <= 0.0: return base

	# When carrying Nu > 0 against an enemy equipped with Longgong Palace:
	# AoEs and high-investment cards targeting that enemy will have the WHOLE card cancelled for 1 Nu.
	# Prefer hitting non-Palace enemies first, or probing Palace with a cheap single-target card to burn Nu.
	if own_nu > 0:
		var has_other_enemy := _has_non_palace_enemy(bot, own, observation)
		if definition in AOE and _aoe_reaches_enemy_palace(bot, own, observation):
			if has_other_enemy or _has_any_palace_probe(bot, request, observation):
				return -15.0
			return maxf(2.0, base - 12.0)
		for seat in action.get("targets", []):
			var target: Dictionary = bot._player(int(seat), observation)
			if not _is_enemy_palace_holder(bot, target, observation): continue
			var has_probe := _has_cheap_palace_probe(bot, int(seat), own, request, observation)
			var has_non_slash_probe := _has_non_slash_palace_probe(bot, int(seat), request, observation)
			if (definition in SLASHES or aname == "use_vision_slash") and own.get("flags", []).has("JIU_BOOST_READY"):
				base = (base - 35.0) if (has_other_enemy or has_probe) else maxf(2.0, base - 18.0)
			elif definition in ["juedou", "huogong", "lebusishu", "bingliangcunduan"]:
				base = (base - 26.0) if (has_other_enemy or has_probe) else maxf(2.0, base - 12.0)
			elif definition in SLASHES:
				if has_non_slash_probe:
					# Save the 1/turn Slash quota so Slash can fire after Dismantle/Snatch burns Nu!
					base -= 18.0
				elif _has_non_palace_slash_alternative(bot, request, observation):
					base -= 10.0
			elif definition == "guohechaiqiao":
				# Cheap single-target probe to burn 1 Nu without spending Slash quota.
				base += 6.0

	# Counterplay against enemy Wu Shuai / Longgong Palace / Longxing:
	if definition in AOE:
		for target in observation.get("players", []):
			var seat := int(target.get("seat_id", -1))
			if seat == int(own.get("seat_id", -1)) or not target.get("alive", false): continue
			if bot._relation(seat, observation) <= 0.2 or bot._is_target_card_protected(seat, observation): continue
			if target.get("equipment", []).any(func(eq: Dictionary): return eq.get("definition_id", "") == "tengjia"): continue
			var tskills: Array = target.get("hero_runtime", {}).get("skills", [])
			if definition == "wanjianqifa" and tskills.has("longxing") and int(target.get("hand_count", 0)) >= 2:
				# Longxing converts all red cards, leaving 0 Dodges in hand.
				base += 10.0
			elif definition == "nanmanruqin" and tskills.has("longxing") and int(target.get("hand_count", 0)) >= 3:
				base -= 4.0

	for seat in action.get("targets", []):
		var target_seat := int(seat)
		var target: Dictionary = bot._player(target_seat, observation)
		if bot._known_friend(target_seat, observation) or bot._relation(target_seat, observation) <= 0.2: continue
		if bot._is_target_card_protected(target_seat, observation): continue
		var trun: Dictionary = target.get("hero_runtime", {})
		var tskills: Array = trun.get("skills", [])
		var daoxin := int(trun.get("daoxin", 0))
		var unblocked_by_palace := own_nu == 0 or not _has_treasure(target, "longgong_palace")

		# Unmarked seat stripping enemy Longgong Palace frees the whole team from Nu cancellations!
		if definition in STRIP and own_nu == 0 and _has_treasure(target, "longgong_palace"):
			base += 18.0 if definition == "shunshouqianyang" else 14.0

		# High-Daoxin / Longxing control: Indulgence shuts down alternating-Slash & Fire Attack burst;
		# Supply Shortage also denies the +10 Daoxin from Draw phase.
		if definition == "lebusishu" and unblocked_by_palace and not target.get("flags", []).has("FLIPPED") and not tskills.has("huijian"):
			if tskills.has("longxing") or daoxin >= 70: base += 12.0
			elif daoxin >= 40: base += 6.0
		elif definition == "bingliangcunduan" and unblocked_by_palace and not target.get("flags", []).has("FLIPPED"):
			if daoxin >= 40 and daoxin < 85: base += 9.0
			elif tskills.has("longxing"): base += 6.0

		# Longxing converts all Heart/Diamond cards, so target holds 0 hand Dodges but ~38% hand Slashes!
		if tskills.has("longxing") and unblocked_by_palace:
			if definition in SLASHES or aname == "use_vision_slash":
				var has_bagua: bool = not bot._can_ignore_armor(observation, definition) and target.get("equipment", []).any(func(eq: Dictionary): return eq.get("definition_id", "") == "baguazhen")
				if not has_bagua and int(target.get("hand_count", 0)) >= 2:
					base += 10.0
			elif definition == "juedou" and int(target.get("hand_count", 0)) >= 2:
				base -= 10.0

	return base


static func counter_pick(bot: RefCounted, options: Array, request: Dictionary, observation: Dictionary, stealing: bool) -> String:
	var seat := int(request.get("context", {}).get("target_seat_id", -1))
	var target: Dictionary = bot._player(seat, observation)
	if target.is_empty() or bot._known_friend(seat, observation) or bot._relation(seat, observation) <= 0.2:
		return ""
	for face in target.get("treasure", []):
		if str(face.get("definition_id", "")) == "longgong_palace":
			var choice := "card:%d" % int(face.get("card_id", -1))
			if options.has(choice):
				# Stealing or destroying Rank-8 Longgong Palace removes Nu shield & mark generation.
				if stealing or int(target.get("hand_count", 0)) != 1 or _any_ally_has_nu(bot, observation):
					return choice
	return ""


static func card_value_adjustment(card_id: int, face: Dictionary, own: Dictionary, observation: Dictionary) -> float:
	var runtime: Dictionary = own.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	var bonus := 0.0
	var definition := str(face.get("definition_id", ""))
	if definition == "longgong_palace":
		return 28.0
	# Yizhi Club Wines do not count toward hand limit; never discard them ahead of ordinary cards.
	if runtime.get("yizhi_ids", []).has(card_id):
		bonus += 18.0
	# Under Longxing all red Peaches convert to Fire Attack / Fire Slash, making Wine the sole self-rescue card.
	if definition == "jiu" and skills.has("longxing"):
		var wines := 0
		for c in observation.get("own_hand", []):
			if str(c.get("definition_id", "")) == "jiu" and not c.get("longting_marked", false):
				wines += 1
		if wines <= 1:
			bonus += 24.0
		elif int(own.get("health", 4)) <= 3:
			bonus += 12.0
	return bonus


static func save_defense_for_anxu(bot: RefCounted, reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason != "slash_target_response" or bot.difficulty not in ["normal", "hard"]: return false
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var runtime: Dictionary = own.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	if not skills.has("anxu") or not skills.has("yizhi"): return false
	# Only tank at high health when main deck has cards for Anxu + Yizhi and 1 damage is safe.
	if int(own.get("health", 0)) < 5 or int(observation.get("main_deck_count", 0)) < 2: return false
	if own.get("flags", []).has("CHAINED"): return false
	if own.get("identity_id", "") != "ambitious" and int(runtime.get("daoxin", 0)) in range(70, 85):
		# Do not rush 85 Ambitious when playing on a multi-member team that still has living allies.
		for player in observation.get("players", []):
			var seat := int(player.get("seat_id", -1))
			if seat != int(own.get("seat_id", -1)) and player.get("alive", false) and bot._known_friend(seat, observation):
				return false
	var source := int(request.get("context", {}).get("source_seat_id", -1))
	var attacker: Dictionary = bot._player(source, observation)
	if attacker.is_empty(): return false
	if attacker.get("flags", []).has("JIU_BOOST_READY"): return false
	var arun: Dictionary = attacker.get("hero_runtime", {})
	var askills: Array = arun.get("skills", [])
	if askills.has("qizong") and int(arun.get("shang_count", 0)) > 0: return false
	if askills.has("quanjian") or askills.has("huang"): return false
	for eq in attacker.get("equipment", []):
		if str(eq.get("definition_id", "")) in ["hanbingjian", "qilingong", "gudingdao"]:
			return false
	return true


static func skip_costly_fire_discard(bot: RefCounted, reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason != "huogong_discard" or bot.difficulty not in ["normal", "hard"]: return false
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var skills: Array = own.get("hero_runtime", {}).get("skills", [])
	if not skills.has("longxing"): return false
	var target_seat := int(request.get("context", {}).get("target_seat_id", -1))
	var target: Dictionary = bot._player(target_seat, observation)
	var damage := 1
	for eq in target.get("equipment", []):
		if str(eq.get("definition_id", "")) == "tengjia": damage += 1
		if str(eq.get("definition_id", "")) == "baiyinshizi": damage = 1
	if damage >= int(target.get("health", 4)):
		return false # Always pay to secure a dying/kill threshold!
	# Under Longxing, do not throw away the sole life-saving Wine (or Peach) for 1 non-lethal chip damage.
	var candidates: Array = request.get("card_candidates", [])
	if candidates.is_empty(): return true
	for id in candidates:
		if bot._card_value(int(id), observation) < 38.0:
			return false
	return true


static func pressure_adjustment(bot: RefCounted, target: Dictionary, observation: Dictionary) -> float:
	var seat := int(target.get("seat_id", -1))
	if seat < 1 or bot._relation(seat, observation) <= 0.2: return 0.0
	var runtime: Dictionary = target.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	var bonus := 0.0
	if target.get("identity_id", "") == "ambitious":
		bonus += 10.0
	if skills.has("longxing"):
		bonus += 8.0
	elif skills.has("longming") and int(runtime.get("daoxin", 0)) >= 55:
		bonus += 5.0
	return bonus


static func _slash_unanswered(hand_count: int, needs_two: bool) -> float:
	var n := clampi(hand_count, 0, 160)
	var zero := 1.0
	var one := 0.0
	for i in range(n):
		one = (one * (137 - i) + zero * 24) / (160 - i)
		zero *= float(maxi(0, 136 - i)) / (160 - i)
		if zero == 0.0 and one == 0.0: break
	return zero + one if needs_two else zero


static func _pending_wine_bonus(own: Dictionary) -> int:
	return 1 + int(own.get("hero_runtime", {}).get("yaowei_wine_extra", 0))


static func _yaowei_wine_setup_score(bot: RefCounted, own: Dictionary, observation: Dictionary, request: Dictionary, pending: int = 0) -> float:
	var wines := 0
	for face in observation.get("own_hand", []):
		if str(face.get("definition_id", "")) == "jiu" and not face.get("longting_marked", false):
			wines += 1
	if int(own.get("health", 4)) <= 1 and wines <= 1:
		return -10.0
	var best := -100.0
	var has_court := _has_treasure(own, "longting")
	var forced: bool = int(own.get("hero_runtime", {}).get("hunya_remaining", 0)) > 0 or own.get("hero_runtime", {}).get("skills", []).has("duzun")
	var wushuang: bool = own.get("hero_runtime", {}).get("skills", []).has("wushuang")
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		var aname := str(candidate.get("name", ""))
		if def not in SLASHES and aname != "use_vision_slash": continue
		if bot._harms_known_friend(candidate, observation): continue
		for seat in candidate.get("targets", []):
			var target_seat := int(seat)
			if bot._relation(target_seat, observation) <= 0.2: continue
			var target: Dictionary = bot._player(target_seat, observation)
			if not target.get("alive", false): continue
			if int(own.get("hero_runtime", {}).get("nu", 0)) > 0 and _has_treasure(target, "longgong_palace"):
				continue
			var boosted := int(bot._predict_slash_damage(candidate, target_seat, observation, true, pending + 1))
			if not _yaowei_can_deal_gt_one(target, observation, boosted):
				continue
			var loot_cards := int(target.get("hand_count", 0)) + Array(target.get("equipment", [])).size()
			var current := int(bot._predict_slash_damage(candidate, target_seat, observation, pending > 0, pending))
			var health := int(target.get("health", 4))
			var lethal_upgrade: bool = current < health and boosted >= health \
				and not target.get("hero_runtime", {}).get("skills", []).has("feng_mingjia")
			# An additional Wine is worth spending only if this Slash can now put the target into dying.
			if pending > 0 and not lethal_upgrade: continue
			if loot_cards <= 0 and not lethal_upgrade:
				continue
			var hit_prob := 1.0
			if not forced and not target.get("hero_runtime", {}).get("skills", []).has("longxing"):
				var effective_hand := maxi(0, int(target.get("hand_count", 0)) - (1 if has_court else 0))
				hit_prob = _slash_unanswered(effective_hand, wushuang)
			var expected_loot := hit_prob * (6.5 * float(loot_cards) + (12.0 if loot_cards >= 2 else 6.0))
			if expected_loot < 10.0 and not lethal_upgrade:
				continue
			var slash_base := float(bot._action_score(candidate, observation, request))
			best = maxf(best, maxf(slash_base + 8.0, 36.0 + expected_loot))
	return best


static func _yaowei_loot_bonus(bot: RefCounted, own: Dictionary, action: Dictionary, target_seat: int, observation: Dictionary) -> float:
	var target: Dictionary = bot._player(target_seat, observation)
	if int(own.get("hero_runtime", {}).get("nu", 0)) > 0 and _has_treasure(target, "longgong_palace"):
		return -25.0
	var boosted := int(bot._predict_slash_damage(action, target_seat, observation, true, _pending_wine_bonus(own)))
	if not _yaowei_can_deal_gt_one(target, observation, boosted):
		return 0.0
	var loot_cards := int(target.get("hand_count", 0)) + Array(target.get("equipment", [])).size()
	if loot_cards <= 0: return 0.0
	var has_court := _has_treasure(own, "longting")
	var forced: bool = int(own.get("hero_runtime", {}).get("hunya_remaining", 0)) > 0 or own.get("hero_runtime", {}).get("skills", []).has("duzun")
	var hit_prob := 1.0
	if not forced and not target.get("hero_runtime", {}).get("skills", []).has("longxing"):
		var effective_hand := maxi(0, int(target.get("hand_count", 0)) - (1 if has_court else 0))
		hit_prob = _slash_unanswered(effective_hand, own.get("hero_runtime", {}).get("skills", []).has("wushuang"))
	return hit_prob * (6.0 * float(loot_cards) + 8.0)


static func _yaowei_can_deal_gt_one(target: Dictionary, observation: Dictionary, boosted: int) -> bool:
	if boosted <= 1: return false
	# Feng Jiuge Mingjia clamps HP at 1, so applied_amount = min(boosted, health - 1).
	var trun: Dictionary = target.get("hero_runtime", {})
	if trun.get("skills", []).has("feng_mingjia") and int(target.get("health", 1)) <= 2:
		return false
	if trun.get("tianming", 0) > 0:
		for p in observation.get("players", []):
			if p.get("alive", false) and p.get("hero_id", "") == "fengjiuge" and p.get("hero_runtime", {}).get("skills", []).has("hudao"):
				if int(target.get("health", 4)) <= boosted and int(p.get("health", 3)) <= 2 and p.get("hero_runtime", {}).get("skills", []).has("feng_mingjia"):
					return false
	return true


static func _longxing_slash_order_bonus(own: Dictionary, action: Dictionary, face: Dictionary, observation: Dictionary, request: Dictionary) -> float:
	if str(action.get("name", "")) == "use_vision_slash":
		# Vision Slash is colorless (resets last_slash_color to "" and consumes quota); keep behind entity Slashes.
		for candidate in request.get("actions", []):
			if str(candidate.get("definition_id", "")) in SLASHES:
				return -12.0
		return 0.0
	var suit := int(face.get("suit", -1))
	if suit not in range(4): return 0.0
	var current_color := "red" if suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND] else "black"
	var last_color := str(own.get("hero_runtime", {}).get("last_slash_color", ""))
	if last_color != "":
		# Opposite color is free_slash (spends 0 Slash quota and flips last_slash_color for the next card).
		return 9.0 if current_color != last_color else -3.0
	# When last_slash_color == "", starting with the more abundant Slash color in hand maximizes B-R-B / R-B-R length.
	var reds := 0
	var blacks := 0
	for c in observation.get("own_hand", []):
		if c.get("longting_marked", false): continue
		if str(c.get("definition_id", "")) in SLASHES:
			var s := int(c.get("suit", -1))
			if s in [Cards.Suit.HEART, Cards.Suit.DIAMOND]: reds += 1
			elif s in [Cards.Suit.SPADE, Cards.Suit.CLUB]: blacks += 1
	if reds > blacks and current_color == "red": return 6.0
	if blacks > reds and current_color == "black": return 6.0
	return 0.0


static func _has_guaranteed_team_finisher(bot: RefCounted, own: Dictionary, daoxin: int, observation: Dictionary, request: Dictionary) -> bool:
	if daoxin + 5 >= 85 or has_ambitious_alive(observation): return false
	var camp := str(own.get("camp_id", ""))
	if camp == "" or camp == "camp_spy": return false
	var has_teammate := false
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat != int(own.get("seat_id", -1)) and player.get("alive", false) and str(player.get("camp_id", "")) == camp:
			has_teammate = true
			break
	if not has_teammate: return false
	var forced: bool = int(own.get("hero_runtime", {}).get("hunya_remaining", 0)) > 0 or own.get("hero_runtime", {}).get("skills", []).has("duzun")
	var has_court := _has_treasure(own, "longting")
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		var aname := str(candidate.get("name", ""))
		if def not in SLASHES and aname != "use_vision_slash": continue
		if bot._harms_known_friend(candidate, observation): continue
		for seat in candidate.get("targets", []):
			var target_seat := int(seat)
			var target: Dictionary = bot._player(target_seat, observation)
			if not _death_wins_for_camp(camp, target_seat, observation): continue
			if int(own.get("hero_runtime", {}).get("nu", 0)) > 0 and _has_treasure(target, "longgong_palace"): continue
			var dmg := int(bot._predicted_damage(candidate, target_seat, observation))
			if dmg < int(target.get("health", 4)): continue
			var hc := int(target.get("hand_count", 0))
			var trun: Dictionary = target.get("hero_runtime", {})
			if trun.get("skills", []).has("chunqiu") and int(trun.get("fortune", 0)) > 0: continue
			if trun.get("skills", []).has("feng_mingjia") or trun.get("skills", []).has("longjia"): continue
			if not forced and not trun.get("skills", []).has("longxing") and hc > (1 if has_court else 0): continue
			if hc == 0 and Tactics.teammate_rescue_chance(observation, target, dmg) == 0.0:
				return true
	return false


static func _ambitious_focus_bonus(target_seat: int, observation: Dictionary) -> float:
	var target: Dictionary = {}
	for p in observation.get("players", []):
		if int(p.get("seat_id", -1)) == target_seat: target = p
	if target.is_empty(): return 0.0
	var camp := str(target.get("camp_id", ""))
	if camp == "" or camp.begins_with("camp_ambitious_") or camp == "camp_spy":
		return 0.0
	var same_camp_alive := 0
	for p in observation.get("players", []):
		if p.get("alive", false) and str(p.get("camp_id", "")) == camp:
			same_camp_alive += 1
	# Break multi-member cooperating teams before they gang up on the solo Ambitious hero.
	return 6.0 if same_camp_alive >= 2 else 0.0


static func _has_treasure(player: Dictionary, definition_id: String) -> bool:
	for face in player.get("treasure", []):
		if str(face.get("definition_id", "")) == definition_id:
			return true
	return false


static func _is_enemy_palace_holder(bot: RefCounted, target: Dictionary, observation: Dictionary) -> bool:
	var seat := int(target.get("seat_id", -1))
	return seat > 0 and target.get("alive", false) and _has_treasure(target, "longgong_palace") \
		and not bot._known_friend(seat, observation) and bot._relation(seat, observation) > 0.1


static func _aoe_reaches_enemy_palace(bot: RefCounted, own: Dictionary, observation: Dictionary) -> bool:
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat == int(own.get("seat_id", -1)) or not player.get("alive", false): continue
		if _is_enemy_palace_holder(bot, player, observation):
			return true
	return false


static func _has_unblocked_wine_slash_target(bot: RefCounted, own: Dictionary, observation: Dictionary, request: Dictionary) -> bool:
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		var aname := str(candidate.get("name", ""))
		if def not in SLASHES and aname != "use_vision_slash": continue
		if bot._harms_known_friend(candidate, observation): continue
		for seat in candidate.get("targets", []):
			var target_seat := int(seat)
			if bot._relation(target_seat, observation) <= 0.0: continue
			var target: Dictionary = bot._player(target_seat, observation)
			if not target.get("alive", false): continue
			if int(own.get("hero_runtime", {}).get("nu", 0)) > 0 and _has_treasure(target, "longgong_palace"):
				continue
			if bot._predict_slash_damage(candidate, target_seat, observation, true) > bot._predict_slash_damage(candidate, target_seat, observation, false):
				return true
	return false


static func _has_non_palace_slash_alternative(bot: RefCounted, request: Dictionary, observation: Dictionary) -> bool:
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		var aname := str(candidate.get("name", ""))
		if def not in SLASHES and aname != "use_vision_slash": continue
		if bot._harms_known_friend(candidate, observation): continue
		for seat in candidate.get("targets", []):
			var target_seat := int(seat)
			if bot._relation(target_seat, observation) <= 0.2: continue
			var target: Dictionary = bot._player(target_seat, observation)
			if target.get("alive", false) and not _has_treasure(target, "longgong_palace") and not bot._is_target_card_protected(target_seat, observation):
				return true
	return false


static func _any_ally_has_nu(bot: RefCounted, observation: Dictionary) -> bool:
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if player.get("alive", false) and (seat == int(observation.observer_seat_id) or bot._known_friend(seat, observation)):
			if int(player.get("hero_runtime", {}).get("nu", 0)) > 0:
				return true
	return false


static func _has_non_palace_enemy(bot: RefCounted, own: Dictionary, observation: Dictionary) -> bool:
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat == int(own.get("seat_id", -1)) or not player.get("alive", false): continue
		if bot._known_friend(seat, observation) or bot._relation(seat, observation) <= 0.1: continue
		if not _has_treasure(player, "longgong_palace"):
			return true
	return false


static func _has_any_palace_probe(bot: RefCounted, request: Dictionary, observation: Dictionary) -> bool:
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		if def not in SLASHES + STRIP + ["tiesuolianhuan"]: continue
		if bot._harms_known_friend(candidate, observation): continue
		for seat in candidate.get("targets", []):
			if _is_enemy_palace_holder(bot, bot._player(int(seat), observation), observation):
				return true
	return false


static func _has_cheap_palace_probe(bot: RefCounted, palace_seat: int, own: Dictionary, request: Dictionary, observation: Dictionary) -> bool:
	var unboosted: bool = not own.get("flags", []).has("JIU_BOOST_READY")
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		if def in STRIP + ["tiesuolianhuan"] or (unboosted and def in SLASHES):
			if Array(candidate.get("targets", [])).has(palace_seat) and not bot._harms_known_friend(candidate, observation):
				return true
	return false


static func _has_non_slash_palace_probe(bot: RefCounted, palace_seat: int, request: Dictionary, observation: Dictionary) -> bool:
	for candidate in request.get("actions", []):
		var def := str(candidate.get("definition_id", ""))
		if def in STRIP + ["tiesuolianhuan"]:
			if Array(candidate.get("targets", [])).has(palace_seat) and not bot._harms_known_friend(candidate, observation):
				return true
	return false
