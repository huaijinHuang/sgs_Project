extends RefCounted

const Cards = preload("res://src/data/card_enums.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const SLASHES := ["sha", "huosha", "leisha"]
const AOE := ["nanmanruqin", "wanjianqifa"]
const STRIP := ["guohechaiqiao", "shunshouqianyang"]
const DELAY := ["lebusishu", "bingliangcunduan"]
const CHOICES := ["hudao", "xunji", "mingge_prepare", "mingge", "mingge_count", "weilaishen"]


static func decision(bot: RefCounted, observation: Dictionary, request: Dictionary) -> Dictionary:
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var kind := str(request.kind_token)
	var payload := {"kind": kind}
	match reason:
		"hudao":
			var singer := _singer(observation)
			payload.option = "转移给凤九歌" if _transfer(bot, own, singer, context, observation) else "pass"
		"xunji":
			payload.option = "发动寻己" if request.options.has("发动寻己") else request.options[0]
		"mingge_prepare":
			payload.option = "发动命歌" if _draw_pool(observation) > 0 else "pass"
		"mingge", "mingge_count":
			var budget := int(context.get("remaining_budget", maxi(0, int(own.health) - 1)))
			var spent := int(context.get("removed_total", 0))
			if reason == "mingge":
				var best := best_removal(bot, own, observation, request.get("target_candidates", []), budget, spent)
				payload.targets = [best.seat] if not best.is_empty() else []
			else:
				var target := int(context.get("target_seat_id", -1))
				var best := best_removal(bot, own, observation, [target], budget, spent)
				payload.option = best.option if not best.is_empty() and request.options.has(best.option) else "pass"
		"weilaishen":
			var cards: Array = request.get("card_candidates", []).duplicate()
			bot._sort_cards(cards, observation, false)
			cards = cards.slice(0, 9)
			if cards.size() < 9 or not _should_pay_for_future_self(bot, own, observation, cards):
				payload.pass = true
			else:
				payload.card_ids = cards
	return {"ok": true, "payload": payload}


static func action_score(bot: RefCounted, action: Dictionary, observation: Dictionary, base: float) -> float:
	var definition := str(action.get("definition_id", ""))
	if action.get("name") != "mingge" and definition not in SLASHES + AOE + ["tao", "jiu", "huogong", "wuzhongshengyou", "guohechaiqiao", "shunshouqianyang"]:
		return base
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var level := int(own.get("hero_runtime", {}).get("mingge_level", 0))
	if action.get("name") == "mingge":
		var targets: Array = []
		for player in observation.players:
			targets.append(int(player.seat_id))
		var best := best_removal(bot, own, observation, targets, maxi(0, int(own.health) - 1), 0)
		return 28.0 + 4.0 * float(best.value) if not best.is_empty() else -100.0
	if definition in AOE and base > 0.0:
		for target in observation.players:
			if not target.alive or target.seat_id == own.seat_id or bot._is_target_card_protected(int(target.seat_id), observation): continue
			if target.equipment.any(func(face: Dictionary): return face.definition_id == "tengjia"): continue
			var adjustment := damage_adjustment(bot, target, observation, 1)
			base += maxf(-8.0, adjustment * 0.2)
		return base
	if level == 3:
		if definition == "wuzhongshengyou": return base + 20.0
		if definition in ["guohechaiqiao", "shunshouqianyang"] and base > 0.0:
			for seat in action.get("targets", []):
				var target: Dictionary = bot._player(int(seat), observation)
				if bot._relation(int(seat), observation) > 0.2 and not bot._is_target_card_protected(int(seat), observation) \
						and int(target.hand_count) + target.equipment.size() + target.treasure.size() > 1:
					return base + 12.0
	if level in [1, 2] and base > 0.0 and definition == "tao" and int(own.health) == 1:
		if bot.fengjiuge_transition_enabled and _full_for_level_three(own):
			return base
		if bot.get("wushuai_counter_enabled") != false and _enemy_holds_palace(bot, own, observation):
			# At 1-HP Mingjia incoming damage applies 0 HP loss and grants 0 Nu; healing to 2 HP feeds Nu marks to Longgong Palace.
			return -5.0
		# At the floor a peach also buys another slot at discard, but the bot can
		# first use draws, equipment and attacks that can change the turn's outcome.
		return 24.0 if level == 1 else 18.0
	if level in [1, 2] and base > 0.0 and definition in SLASHES + ["jiu", "huogong"] and int(own.hand_count) >= 9:
		var face: Dictionary = bot._face(int(action.get("card_id", -1)), observation)
		if int(face.get("suit", -1)) in [Cards.Suit.HEART, Cards.Suit.DIAMOND]:
			var reds: Array = []
			for card in observation.own_hand:
				if int(card.suit) in [Cards.Suit.HEART, Cards.Suit.DIAMOND]: reds.append(int(card.card_id))
			if reds.size() == 9 and _should_pay_for_future_self(bot, own, observation, reds):
				for seat in action.get("targets", []):
					var target: Dictionary = bot._player(int(seat), observation)
					if int(target.get("health", 4)) <= 1 and not _armored(target) and not _protected(target, _singer(observation)):
						return base
				return -1.0
	return base


static func damage_adjustment(bot: RefCounted, target: Dictionary, observation: Dictionary, damage: int) -> float:
	var runtime: Dictionary = target.get("hero_runtime", {})
	if bot.fengjiuge_counter_enabled and int(runtime.get("mingge_level", 0)) == 3 and damage >= int(target.get("health", 4)) \
			and damage > 0 and bot._relation(int(target.seat_id), observation) > 0.2:
		# Removing the singer ends both sides of the aura. A live Chunqiu can buy another life.
		if not runtime.get("skills", []).has("chunqiu") or int(runtime.get("fortune", 0)) <= 0: return 16.0
	var armored := _armored(target)
	if damage == 0 or not armored and int(runtime.get("tianming", 0)) <= 0:
		return 0.0
	if bot._relation(int(target.seat_id), observation) <= 0.2:
		return 0.0
	var hp := int(target.health)
	var hit := maxi(1, damage)
	if armored:
		# Low health still shrinks hand capacity. At the floor only pressure on
		# remaining responses or equipment is worth a hit.
		if hp <= 1:
			if int(target.hand_count) == 0: return -100.0
			return -42.0
		if hit >= hp: return -37.0
		return -4.0
	var singer := _singer(observation)
	if not _protected(target, singer): return 0.0
	if hit >= hp:
		# Forced transfer makes the advertised finishing hit impossible.
		if int(singer.seat_id) == int(observation.observer_seat_id): return -100.0
		return -80.0 if target.is_lord else -70.0
	if int(singer.health) <= 2 or hp <= 2: return -28.0
	return -14.0


static func at_health_floor(player: Dictionary) -> bool:
	return player.get("alive", false) and int(player.get("health", 0)) == 1 and _armored(player)


static func floor_attack_score(bot: RefCounted, action: Dictionary, observation: Dictionary) -> Variant:
	var definition := str(action.get("definition_id", ""))
	var targets: Array = action.get("targets", [])
	if definition in AOE:
		if not at_health_floor(_singer(observation)): return null
		for seat in targets:
			var other: Dictionary = bot._player(int(seat), observation)
			if at_health_floor(other) or bot._known_friend(int(seat), observation) or bot._is_target_card_protected(int(seat), observation): continue
			if other.get("equipment", []).any(func(face: Dictionary): return face.definition_id == "tengjia"): continue
			return null
		return -100.0
	var slash: bool = definition in SLASHES or action.get("name") == "use_vision_slash"
	if not slash and definition not in ["huogong", "juedou"]: return null
	if targets.size() != 1: return null
	var seat := int(targets[0])
	var target: Dictionary = bot._player(seat, observation)
	if not at_health_floor(target): return null
	if bot._known_friend(seat, observation) or bot._is_target_card_protected(seat, observation): return -100.0
	var damage: int = bot._predicted_damage(action, seat, observation)
	if damage == 0: return -100.0
	var gain: float = bot._chain_collateral_score(action, seat, observation, maxi(1, damage))
	if slash and int(action.get("card_id", -1)) > 0 and bot._relation(seat, observation) > 0.2:
		gain = maxf(gain, _weapon_strip_value(bot, target, observation))
	return gain - 15.0


static func _weapon_strip_value(bot: RefCounted, target: Dictionary, observation: Dictionary) -> float:
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	for weapon in own.get("equipment", []):
		match str(weapon.get("definition_id", "")):
			"hanbingjian":
				var cards := int(target.get("hand_count", 0)) + Array(target.get("equipment", [])).size()
				return 12.0 * mini(cards, 2)
			"qilingong":
				for face in target.get("equipment", []):
					if face.definition_id in ["chitu", "dayuan", "zihuangfeidian", "dilu", "jueying", "zhuahuangfeidian", "hualiu"]:
						return 20.0
	return 0.0


static func filter_floor_candidates(bot: RefCounted, request: Dictionary, observation: Dictionary) -> Dictionary:
	if not request.get("can_pass", false): return request
	var reason := str(request.get("context", {}).get("reason", ""))
	if reason == "qinglong_continue_slash":
		var seat := int(request.context.get("target_seat_id", -1))
		if at_health_floor(bot._player(seat, observation)):
			var filtered := request.duplicate()
			filtered.card_candidates = request.get("card_candidates", []).filter(func(id: int):
				return _card_chain_gain(bot, id, seat, observation) > 0.0)
			return filtered
	if request.get("kind_token", "") != "CHOOSE_TARGETS": return request
	if reason not in ["qinbaisheng_quanjian", "qihai_huang_target", "wuyong_songyoufeng_target"]: return request
	var targets: Array = request.get("target_candidates", [])
	var allowed := targets.filter(func(seat: int): return not at_health_floor(bot._player(seat, observation)))
	if allowed.size() == targets.size(): return request
	var filtered := request.duplicate()
	filtered.target_candidates = allowed
	return filtered


static func skip_floor_payment(bot: RefCounted, reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason not in ["guanshifu_discard_two", "qinglong_continue_slash", "huogong_discard", "qihai_huang_boost"]: return false
	var context: Dictionary = request.get("context", {})
	var seat := int(context.get("target_seat_id", -1))
	if not at_health_floor(bot._player(seat, observation)): return false
	if reason == "qihai_huang_boost": return true
	if reason == "huogong_discard":
		return bot._chain_collateral_score({"definition_id": "huogong"}, seat, observation, 1) <= 0.0
	if reason == "guanshifu_discard_two": return _card_chain_gain(bot, int(context.get("card_id", -1)), seat, observation) <= 0.0
	return request.get("card_candidates", []).is_empty()


static func _card_chain_gain(bot: RefCounted, id: int, seat: int, observation: Dictionary) -> float:
	var face: Dictionary = bot._face(id, observation)
	return bot._chain_collateral_score(face, seat, observation, 1)


static func floor_weapon_option(bot: RefCounted, options: Array, request: Dictionary, observation: Dictionary) -> String:
	var context: Dictionary = request.get("context", {})
	if context.get("reason", "") != "weapon_damage_alternative": return ""
	var seat := int(context.get("target_seat_id", -1))
	if not at_health_floor(bot._player(seat, observation)) or bot._relation(seat, observation) <= 0.2: return ""
	if options.has("qilingong_discard_mount"): return "qilingong_discard_mount"
	if options.has("hanbingjian_discard_two"):
		var face: Dictionary = bot._face(int(context.get("card_id", -1)), observation)
		if bot._chain_collateral_score(face, seat, observation, 1) <= 24.0:
			return "hanbingjian_discard_two"
	return ""


static func qihai_action_score(bot: RefCounted, skill: String, observation: Dictionary, protect_floor: bool) -> float:
	if bot.fengjiuge_strategy_enabled and harms_guardian(bot, {"name": skill}, observation): return -100.0
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var hu := int(own.get("hu_count", 0))
	var cards: Array = observation.get("own_hand_card_ids", []).duplicate()
	for face in observation.get("own_hand", []):
		if face.get("definition_id", "") == "jiantian_ta" and int(face.get("durability", 0)) > 0: cards.erase(int(face.card_id))
	bot._sort_cards(cards, observation, false)
	var alive: Array = observation.get("players", []).filter(func(p: Dictionary): return p.get("alive", false))
	var cost: int = alive.size() if skill == "qihai" else hu
	var cost_value := 0.0
	if skill != "jueji":
		for id in cards.slice(0, cost): cost_value += bot._card_value(int(id), observation) * 0.25
	var best := -100.0
	var total := 0.0
	var enemy_lord_killed := false
	var team_survivor := false
	var wushuai_enabled: bool = bot.get("wushuai_counter_enabled") != false
	var own_ambitious: bool = wushuai_enabled and own.get("identity_id", "") == "ambitious"
	var surviving_ambitious := false
	var public_camps := Modes.has_public_camps(StringName(observation.get("mode_id", "")))
	var all_enemies_fall := public_camps or own_ambitious
	for player in alive:
		var target := int(player.seat_id)
		if target == int(observation.observer_seat_id): continue
		var rel: float = bot._relation(target, observation)
		if bot._is_target_card_protected(target, observation):
			if rel > 0:
				all_enemies_fall = false
				if wushuai_enabled and player.get("identity_id", "") == "ambitious": surviving_ambitious = true
			elif bot._known_friend(target, observation): team_survivor = true
			continue
		var amount := 1
		if skill == "huang":
			if rel > 0 and not bot._known_friend(target, observation):
				best = maxf(best, bot._huang_value(target, observation, cards.slice(hu)))
			continue
		if skill == "jueji":
			amount = ceili(float(hu) / float(bot._visible_distance(target, int(observation.observer_seat_id), observation) + 1))
			if own.get("hero_runtime", {}).get("skills", []).has("qizong"): amount += int(own.hero_runtime.get("shang_count", 0))
			# Jueji is ordinary damage and retains armor reduction.
			for equip in player.get("equipment", []):
				if equip.get("definition_id", "") == "baiyinshizi": amount = mini(amount, 1)
		if protect_floor and _armored(player):
			if skill == "qihai" and at_health_floor(player): continue
			amount = mini(amount, maxi(0, int(player.health) - 1))
		var lethal: bool = amount >= int(player.get("health", 4)) and amount > 0
		if skill == "jueji":
			var runtime: Dictionary = player.get("hero_runtime", {})
			var skills: Array = runtime.get("skills", [])
			if skills.has("chunqiu") and int(runtime.get("fortune", 0)) > 0: lethal = false
			if skills.has("longjia") or (skills.has("qizong") and int(player.get("hand_count", 0)) > 0): lethal = false
			if skills.has("jiandun") and int(player.get("hand_count", 0)) >= 2: lethal = false
			if rel > 0 and (not lethal or int(player.get("hand_count", 0)) > 0):
				all_enemies_fall = false
				if wushuai_enabled and player.get("identity_id", "") == "ambitious": surviving_ambitious = true
			if bot._known_friend(target, observation) and not lethal: team_survivor = true
		if skill == "jueji" and player.get("is_lord", false) and lethal:
			if rel <= 0: return -100.0
			enemy_lord_killed = true
		var value := rel * (18.0 * amount + (40.0 if lethal else 0.0))
		if skill == "qihai" and rel > 0: value += minf(16.0, float(player.get("hand_count", 0)) * 2.0)
		total += value
		if rel > 0 and not bot._known_friend(target, observation): best = maxf(best, value)
	if skill == "jueji":
		if all_enemies_fall: return total + 100.0
		if own_ambitious or own.get("is_lord", false) or own.get("identity_id", "") == "spy": return -100.0
		if enemy_lord_killed and not surviving_ambitious: return total + 100.0
		if public_camps and not team_survivor: return -100.0
		return total - 90.0 if int(own.get("health", 5)) <= 2 else -100.0
	if skill == "huang": return best - cost_value
	return total - cost_value + 5.0


static func songyoufeng_score(bot: RefCounted, observation: Dictionary, protect_floor: bool) -> float:
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	var count := int(own.get("ren_count", 0))
	if count < 2: return -100.0
	var best_target_score := -100.0
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat == int(observation.observer_seat_id) or not player.get("alive", false): continue
		var health := int(player.get("health", 0))
		if health <= 0 or count < 2 * health: continue
		if bot._known_friend(seat, observation) or protect_floor and at_health_floor(player): continue
		if bot._visible_distance(int(observation.observer_seat_id), seat, observation) != 1: continue
		if bot._is_target_card_protected(seat, observation): continue
		var t_score: float = bot._target_score(seat, observation)
		if t_score > best_target_score:
			best_target_score = t_score
	if best_target_score <= -50.0: return -100.0
	return 20.0 + best_target_score


static func counter_action_score(bot: RefCounted, action: Dictionary, observation: Dictionary, request: Dictionary, base: float) -> float:
	if base <= 0.0: return base
	var definition := str(action.get("definition_id", ""))
	if definition == "jiu": return _wine_score(bot, observation, request, base)
	if definition not in STRIP and definition not in DELAY: return base
	for seat in action.get("targets", []):
		var target: Dictionary = bot._player(int(seat), observation)
		if target.get("hero_id", "") != "fengjiuge" or bot._known_friend(int(seat), observation) \
				or bot._relation(int(seat), observation) <= 0.2 or bot._is_target_card_protected(int(seat), observation):
			continue
		var level := int(target.get("hero_runtime", {}).get("mingge_level", 0))
		var hand := int(target.get("hand_count", 0))
		match definition:
			"lebusishu":
				if not target.get("hero_runtime", {}).get("skills", []).has("huijian") and not target.get("flags", []).has("FLIPPED"):
					base += 12.0 if level >= 2 or hand >= 8 else 6.0
			"bingliangcunduan":
				# Level two still draws in Prepare. Level three loses the doubled Draw-phase cards.
				if level == 3 and not target.get("flags", []).has("FLIPPED"): base += 13.0
			_:
				if hand > 0 and level < 3: base += 10.0 if hand in [8, 9, 10] else 4.0
	return base


static func counter_pick(bot: RefCounted, options: Array, request: Dictionary, observation: Dictionary) -> String:
	var seat := int(request.get("context", {}).get("target_seat_id", -1))
	var target: Dictionary = bot._player(seat, observation)
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	if protects_marked_seat(own, target) and bot._known_friend(seat, observation):
		for face in target.get("judgment", []):
			var choice := "card:%d" % int(face.card_id)
			if options.has(choice) and bot._harmful_control(face, target): return choice
	if not options.has("random_hand"): return ""
	if target.get("hero_id", "") != "fengjiuge" or not _armored(target) or bot._known_friend(seat, observation) \
			or bot._relation(seat, observation) <= 0.2:
		return ""
	# A blind take can push nine cards below the cost of Future Self without seeing any red cards.
	return "random_hand" if int(target.get("hand_count", 0)) in [8, 9, 10] else ""


static func save_ally_defense(bot: RefCounted, reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason == "slash_target_response":
		var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
		if not _safe_floor(own) or int(own.get("hero_runtime", {}).get("tianming", 0)) <= 0: return false
		var singer := _singer(observation)
		if not _protected(own, singer) or not _safe_floor(singer) or not _same_side(own, singer, observation):
			return false
		var attacker: Dictionary = bot._player(int(request.get("context", {}).get("source_seat_id", -1)), observation)
		return _safe_attacker(attacker)
	if reason != "nullify_window": return false
	var window: Dictionary = observation.get("nullify_window", {})
	# These area tricks open a separate nullify window for each target.
	if not window.get("expected_effective", false) or window.get("trick_face", {}).get("definition_id", "") not in AOE:
		return false
	var seat := int(window.get("target_seat_id", -1))
	if seat < 1 or not bot._known_friend(seat, observation): return false
	var target: Dictionary = bot._player(seat, observation)
	if not _safe_floor(target): return false
	if not _armored(target):
		var singer := _singer(observation)
		if not _protected(target, singer) or not _safe_floor(singer) or not bot._known_friend(int(singer.seat_id), observation):
			return false
		# A friendly target can also be the spy's mark. Don't help an unconfirmed singer.
		if not _same_side(target, singer, observation) and inferred_camp(singer, observation) == "": return false
	return _safe_attacker(bot._player(int(window.get("trick_source_seat_id", -1)), observation))


static func _wine_score(bot: RefCounted, observation: Dictionary, request: Dictionary, base: float) -> float:
	var singer := _singer(observation)
	if not _armored(singer): return base
	var checked_protection := false
	var useful_bonus := false
	var false_finisher := false
	for candidate in request.get("actions", []):
		if candidate.get("definition_id", "") not in SLASHES and candidate.get("name", "") != "use_vision_slash": continue
		if bot._harms_known_friend(candidate, observation): continue
		for seat in candidate.get("targets", []):
			if bot._relation(int(seat), observation) <= 0.2: continue
			var target: Dictionary = bot._player(int(seat), observation)
			var plain: int = bot._predict_slash_damage(candidate, int(seat), observation, false)
			var boosted: int = bot._predict_slash_damage(candidate, int(seat), observation, true)
			if boosted <= plain: continue
			var hp := int(target.health)
			if not _armored(target) and not _protected(target, singer):
				if plain < hp and boosted >= hp: return base
				useful_bonus = useful_bonus or plain < hp
				continue
			checked_protection = true
			false_finisher = false_finisher or (plain < hp and boosted >= hp)
			# The armor floors HP at one. A lethal hit on the marked seat is redirected.
			if _armored(target):
				useful_bonus = useful_bonus or plain < hp - 1
			elif boosted < hp:
				useful_bonus = true
			elif plain >= hp and bot._relation(int(singer.seat_id), observation) > 0.2:
				useful_bonus = useful_bonus or plain < int(singer.health) - 1
	if not checked_protection: return base
	if not useful_bonus: return -1.0
	return minf(base, 16.0) if false_finisher else base


static func _safe_floor(player: Dictionary) -> bool:
	return int(player.get("health", 0)) == 1 and not player.get("flags", []).has("CHAINED")


static func _safe_attacker(attacker: Dictionary) -> bool:
	if attacker.is_empty(): return false
	var skills: Array = attacker.get("hero_runtime", {}).get("skills", [])
	if skills.has("quanjian") or skills.has("huang"): return false
	for equipment in attacker.get("equipment", []):
		if equipment.definition_id in ["hanbingjian", "qilinong"]: return false
	return true


static func save_defense(bot: RefCounted, reason: String, observation: Dictionary, request: Dictionary) -> bool:
	if reason != "slash_target_response": return false
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	if not _safe_floor(own) or not _armored(own): return false
	var source := int(request.get("context", {}).get("source_seat_id", -1))
	return _safe_attacker(bot._player(source, observation))


static func best_removal(bot: RefCounted, own: Dictionary, observation: Dictionary, targets: Array, budget: int, spent: int) -> Dictionary:
	var best := {}
	var best_value := 0.0
	var enemy_has_palace := false
	if bot.get("wushuai_counter_enabled") != false:
		for p in observation.get("players", []):
			var pseat := int(p.get("seat_id", -1))
			if pseat != int(own.seat_id) and p.get("alive", false) and not bot._known_friend(pseat, observation) and bot._relation(pseat, observation) > 0.2:
				if p.get("treasure", []).any(func(face: Dictionary): return face.get("definition_id", "") == "longgong_palace"):
					enemy_has_palace = true
					break
	for seat in targets:
		if int(seat) == int(own.seat_id): continue
		var target: Dictionary = bot._player(int(seat), observation)
		if not target.get("alive", false): continue
		var relation: float = bot._relation(int(seat), observation)
		var ally: bool = bot._known_friend(int(seat), observation) or relation <= -0.5
		var runtime: Dictionary = target.get("hero_runtime", {})
		var fortune := int(runtime.get("fortune", 0))
		var shang := int(runtime.get("shang_count", 0))
		var nu := int(runtime.get("nu", 0))
		for count in range(1, mini(budget, fortune) + 1):
			if ally or relation <= 0.2 or not runtime.get("skills", []).has("chunqiu"): break
			var cost := _health_cost(int(own.health), spent, count)
			var value := relation * (3.5 * count + (9.0 if count == fortune else 0.0)) - cost
			if value > best_value:
				best_value = value
				best = {"seat": seat, "option": "移除%d个气运" % count, "value": value}
		for count in range(1, mini(budget, shang) + 1):
			if not runtime.get("skills", []).has("qizong"): break
			var benefit := 0.0
			if ally and shang >= 11:
				if shang - count < 10: break
				benefit = (9.0 if shang >= 12 else 5.0) if shang - count <= 10 else 4.5
			elif not ally and relation > 0.2 and shang < 12:
				benefit = relation * (3.8 if shang >= 5 else 2.8) * count
			var value := benefit - _health_cost(int(own.health), spent, count)
			if value > best_value:
				best_value = value
				best = {"seat": seat, "option": "移除%d个殇" % count, "value": value}
		if enemy_has_palace and ally and int(target.get("hand_count", 0)) >= 2:
			for count in range(1, mini(budget, nu) + 1):
				var value := 3.6 * count - _health_cost(int(own.health), spent, count)
				if value > best_value:
					best_value = value
					best = {"seat": seat, "option": "移除%d个奴" % count, "value": value}
	return best


static func _health_cost(health: int, spent: int, count: int) -> float:
	var cost := 0.0
	for remaining in range(health - spent - count, health - spent):
		cost += 3.0 if remaining == 1 else (2.5 if remaining == 2 else 2.0)
	return cost


static func _full_for_level_three(player: Dictionary) -> bool:
	var runtime: Dictionary = player.get("hero_runtime", {})
	return int(runtime.get("mingge_level", 0)) == 2 and int(runtime.get("xunji_charge", 0)) >= 5


static func _should_pay_for_future_self(bot: RefCounted, own: Dictionary, observation: Dictionary, cards: Array) -> bool:
	var value := _switch_value(bot, own, observation, cards)
	if bot.fengjiuge_transition_enabled and value < INF and _full_for_level_three(own) \
			and not own.get("flags", []).has("FLIPPED") and not _lord_at_risk_before_switch(own, observation):
		# Xunji will reach the same level before the next Draw phase.
		return false
	return value > 0.0


static func _lord_at_risk_before_switch(own: Dictionary, observation: Dictionary) -> bool:
	if StringName(own.camp_id) not in [Modes.CAMP_LORD, Modes.CAMP_SPY]: return false
	# The lord's death can end an identity match before the free upgrade.
	return observation.players.any(func(player: Dictionary):
		return player.alive and player.is_lord and not _armored(player) \
			and int(player.health) <= 1 and int(player.hand_count) <= 1)


static func _switch_value(bot: RefCounted, own: Dictionary, observation: Dictionary, cards: Array = []) -> float:
	var mode: RefCounted = Modes.by_id(StringName(observation.mode_id))
	if mode == null: return -INF
	var camp := StringName(own.camp_id)
	var destination: StringName = mode.opposing_camp(camp)
	if camp == destination: return -INF
	var public_camps := Modes.has_public_camps(mode.mode_id)
	var spy := camp == Modes.CAMP_SPY
	var current_strength := 0.0
	var destination_strength := 0.0
	var current_count := 0
	var destination_count := 0
	var others := 0
	var lord: Dictionary = {}
	for player in observation.players:
		if not player.alive or player.seat_id == own.seat_id: continue
		others += 1
		if player.is_lord: lord = player
		var visible := StringName(player.camp_id)
		if bot.fengjiuge_transition_enabled and visible == &"" and int(player.get("hero_runtime", {}).get("tianming", 0)) > 0:
			# The singer knows which side her opening mark was granted to.
			visible = Modes.CAMP_LORD if spy else camp
		var power := _strength(player)
		if visible == destination:
			destination_strength += power
			destination_count += 1
		elif visible == camp:
			current_strength += power
			current_count += 1
		elif visible == &"":
			var relation: float = bot._relation(int(player.seat_id), observation)
			if spy:
				# In identity games a spy has no allies; only evidence of anti-lord
				# play makes an unrevealed seat a likely future partner.
				var tendency := float(bot.lord_tendency.get(int(player.seat_id), 0))
				destination_strength += power * clampf(0.4 + tendency * 0.08, 0.08, 0.85)
			else:
				var probability := clampf(0.5 + 0.4 * relation, 0.1, 0.9)
				destination_strength += power * probability
				current_strength += power * (1.0 - probability)
	if destination_count == others and (public_camps or lord.get("camp_id", "") == destination):
		return INF
	if public_camps and destination_count == 0: return -INF
	var hp := int(own.health)
	var hand := int(own.hand_count) - cards.size()
	var guards := 0
	for face in observation.get("own_hand", []):
		if face.definition_id in ["tao", "jiu", "shan"] and not cards.has(int(face.card_id)):
			guards += 1
	var loss_of_armor := 8.0 if hp >= 3 else (13.0 if hp == 2 else 22.0)
	if hp == 1 and guards == 0: loss_of_armor += 8.0
	if int(own.get("hero_runtime", {}).get("shang_count", 0)) == 12: loss_of_armor += 15.0
	var draw_cost := float(cards.size()) * 1.4
	for id in cards:
		var face: Dictionary = bot._face(int(id), observation)
		if face.get("definition_id", "") in ["tao", "wuxiekeji"]: draw_cost += 2.0
	var aura_edge := 3.0 + maxf(0.0, float(destination_count - current_count)) * 2.0
	if int(own.get("hero_runtime", {}).get("mingge_level", 1)) == 2 and not spy:
		aura_edge -= 6.0 + float(current_count) * 1.5
	if Modes.is_landlord_mode(mode.mode_id) and destination == Modes.CAMP_LANDLORD:
		aura_edge += 5.0
	if destination == Modes.CAMP_REBEL and not lord.is_empty() and not _armored(lord):
		var lord_hp := int(lord.health)
		if lord_hp <= 2:
			aura_edge += 11.0 - 2.0 * lord_hp
			if int(lord.hand_count) <= 1: aura_edge += 5.0
	if spy and others > 1: aura_edge += 9.0
	if hand <= 1 and not cards.is_empty(): draw_cost += 5.0
	return destination_strength - current_strength + aura_edge - loss_of_armor - draw_cost


static func _strength(player: Dictionary) -> float:
	var value: float = 6.0 + 2.5 * float(player.health) + 0.9 * mini(int(player.hand_count), 10) + 1.2 * player.equipment.size()
	if player.get("flags", []).has("FLIPPED"): value -= 4.0
	var runtime: Dictionary = player.get("hero_runtime", {})
	if runtime.get("skills", []).has("chunqiu"): value += 1.5 * int(runtime.get("fortune", 0))
	if runtime.get("skills", []).has("quanjian") and not runtime.get("quanjian_used", false): value += 6.0
	return value


static func _transfer(bot: RefCounted, own: Dictionary, singer: Dictionary, context: Dictionary, observation: Dictionary) -> bool:
	if not _protected(own, singer): return false
	var damage := int(context.get("damage_amount", 1))
	var own_after := int(own.health) - damage
	var singer_hp := int(singer.health)
	var paid := mini(damage, maxi(0, singer_hp - 1))
	var can_draw := _draw_pool(observation) > 0
	var is_ally := _same_side(own, singer, observation)
	if bot.fengjiuge_transition_enabled:
		if _transfer_exposes_chained_ally(bot, own, singer, context, observation):
			return false
		if is_ally and own_after >= 2 and _can_keep_level_two(own, singer, damage, observation):
			return false
	if not is_ally and inferred_camp(singer, observation) != "":
		return own_after <= 1 or damage >= 2 or not can_draw and paid == 0
	if int(context.get("source_seat_id", -1)) == int(singer.seat_id) and own_after > 1 and not is_ally:
		return false
	if not bot.fengjiuge_transition_enabled and _transfer_exposes_chained_ally(bot, own, singer, context, observation):
		return false
	if can_draw or paid < damage or own_after <= 2: return true
	return singer_hp - paid > own_after


static func _transfer_exposes_chained_ally(bot: RefCounted, own: Dictionary, singer: Dictionary, context: Dictionary, observation: Dictionary) -> bool:
	if not singer.get("flags", []).has("CHAINED") or own.get("flags", []).has("CHAINED") \
			or int(context.get("attribute", -1)) not in [Cards.DamageAttribute.FIRE, Cards.DamageAttribute.THUNDER]:
		return false
	for player in observation.players:
		if player.alive and player.seat_id not in [singer.seat_id, own.seat_id] and player.get("flags", []).has("CHAINED") \
				and bot._known_friend(int(player.seat_id), observation) and not _armored(player) \
				and int(player.health) <= int(context.get("damage_amount", 1)):
			return true
	return false


static func _can_keep_level_two(own: Dictionary, singer: Dictionary, damage: int, observation: Dictionary) -> bool:
	var runtime: Dictionary = singer.get("hero_runtime", {})
	if int(runtime.get("mingge_level", 0)) != 2 or int(runtime.get("xunji_charge_max", 0)) != 5 \
			or int(runtime.get("xunji_charge", 0)) != 4 or not Modes.has_public_camps(StringName(observation.mode_id)):
		return false
	var friendly_strength := -2.5 * float(damage)
	var enemy_strength := 0.0
	for player in observation.players:
		if not player.alive or player.seat_id == singer.seat_id: continue
		if player.camp_id == own.camp_id:
			friendly_strength += _strength(player)
		else:
			enemy_strength += _strength(player)
	return friendly_strength >= enemy_strength


static func _same_side(own: Dictionary, singer: Dictionary, observation: Dictionary) -> bool:
	var camp := str(own.get("camp_id", ""))
	if camp == "" or camp == str(Modes.CAMP_SPY) or camp.begins_with("camp_ambitious_") or singer.get("identity_id", "") == "ambitious":
		return false
	var visible := inferred_camp(singer, observation)
	# The initial mark is same-camp except for the spy, who marks the lord side.
	if visible == "": return camp != str(Modes.CAMP_LORD)
	return camp == visible


static func protects_marked_seat(holder: Dictionary, singer: Dictionary) -> bool:
	return singer.get("alive", false) and singer.get("hero_id", "") == "fengjiuge" and _protected(holder, singer)


static func inferred_camp(player: Dictionary, observation: Dictionary) -> String:
	var camp := str(player.get("camp_id", ""))
	if camp != "" or player.get("hero_id", "") != "fengjiuge": return camp
	var level := int(player.get("hero_runtime", {}).get("mingge_level", 0))
	for marked in observation.get("players", []):
		if int(marked.get("hero_runtime", {}).get("tianming", 0)) <= 0: continue
		var marked_camp := str(marked.get("camp_id", ""))
		if level == 3:
			if marked_camp == str(Modes.CAMP_REBEL): return str(Modes.CAMP_LORD)
			if marked_camp == str(Modes.CAMP_LORD): return str(Modes.CAMP_REBEL)
		elif protects_marked_seat(marked, player):
			if marked_camp == str(Modes.CAMP_REBEL): return str(Modes.CAMP_REBEL)
			if marked_camp == str(Modes.CAMP_LORD): return _lord_side_singer_camp(player, observation)
	return ""


static func _lord_side_singer_camp(singer: Dictionary, observation: Dictionary) -> String:
	# A lord-side mark permits either a loyalist or a spy. Count only identities
	# visible to the Bot, including its own and those revealed by death.
	var mode: RefCounted = Modes.by_id(StringName(observation.get("mode_id", "")))
	if mode == null or Modes.has_public_camps(mode.mode_id): return ""
	var loyalists := 0
	for player in observation.players:
		if player.seat_id == singer.seat_id: continue
		if player.get("identity_id", "") == str(Modes.IDENTITY_SPY): return str(Modes.CAMP_LORD)
		if player.get("identity_id", "") == str(Modes.IDENTITY_LOYALIST): loyalists += 1
	var total: int = mode.identity_count(observation.players.size()).get(Modes.IDENTITY_LOYALIST, 0)
	return str(Modes.CAMP_SPY) if total > 0 and loyalists >= total else ""


static func harms_guardian(bot: RefCounted, action: Dictionary, observation: Dictionary) -> bool:
	var definition := str(action.get("definition_id", ""))
	var name := str(action.get("name", ""))
	if definition not in AOE + ["tiesuolianhuan", "huosha", "leisha", "huogong"] and name not in ["qihai", "jueji"]: return false
	var singer := _own_guardian(bot, observation)
	if singer.is_empty(): return false
	var seat := int(singer.seat_id)
	if name in ["qihai", "jueji"]: return true
	if bot._is_target_card_protected(seat, observation): return false
	if definition in AOE:
		return not singer.equipment.any(func(face: Dictionary): return face.definition_id == "tengjia")
	if definition == "tiesuolianhuan":
		return name != "recast" and action.get("targets", []).has(seat) and not singer.flags.has("CHAINED")
	return _chains_to_guardian(bot, singer, action.get("targets", []), observation)


static func guardian_can_be_hit_by_followup(bot: RefCounted, reason: String, request: Dictionary, observation: Dictionary) -> bool:
	if reason not in ["huogong_discard", "qinglong_continue_slash", "guanshifu_discard_two"]: return false
	var singer := _own_guardian(bot, observation)
	if singer.is_empty(): return false
	var context: Dictionary = request.get("context", {})
	var target := int(context.get("target_seat_id", -1))
	if target == int(singer.seat_id): return true
	if reason == "qinglong_continue_slash": return false
	var card: Dictionary = bot._face(int(context.get("card_id", -1)), observation)
	return (reason == "huogong_discard" or card.get("definition_id", "") in ["huosha", "leisha"]) \
		and _chains_to_guardian(bot, singer, [target], observation)


static func guardian_followup_request(bot: RefCounted, request: Dictionary, observation: Dictionary) -> Dictionary:
	var context: Dictionary = request.get("context", {})
	if context.get("reason", "") != "qinglong_continue_slash" or not request.get("can_pass", false): return request
	var singer := _own_guardian(bot, observation)
	if singer.is_empty() or not _chains_to_guardian(bot, singer, [int(context.get("target_seat_id", -1))], observation): return request
	var filtered := request.duplicate()
	filtered.card_candidates = request.get("card_candidates", []).filter(func(id: int):
		return bot._face(id, observation).get("definition_id", "") not in ["huosha", "leisha"])
	return filtered


static func _own_guardian(bot: RefCounted, observation: Dictionary) -> Dictionary:
	var own: Dictionary = bot._player(int(observation.observer_seat_id), observation)
	if int(own.get("hero_runtime", {}).get("tianming", 0)) <= 0: return {}
	var singer := _singer(observation)
	return singer if protects_marked_seat(own, singer) and bot._known_friend(int(singer.seat_id), observation) else {}


static func _chains_to_guardian(bot: RefCounted, singer: Dictionary, targets: Array, observation: Dictionary) -> bool:
	if not singer.get("flags", []).has("CHAINED") or bot._is_target_card_protected(int(singer.seat_id), observation): return false
	for target in targets:
		var origin: Dictionary = bot._player(int(target), observation)
		if origin.get("flags", []).has("CHAINED"): return true
	return false


static func _singer(observation: Dictionary) -> Dictionary:
	for player in observation.players:
		if player.get("hero_id", "") == "fengjiuge" and player.alive: return player
	return {}


static func _armored(player: Dictionary) -> bool:
	return player.get("hero_runtime", {}).get("skills", []).has("feng_mingjia")


static func _protected(player: Dictionary, singer: Dictionary) -> bool:
	return int(player.get("hero_runtime", {}).get("tianming", 0)) > 0 \
		and singer.get("hero_runtime", {}).get("skills", []).has("hudao")


static func _draw_pool(observation: Dictionary) -> int:
	return int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0))


static func _enemy_holds_palace(bot: RefCounted, own: Dictionary, observation: Dictionary) -> bool:
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat == int(own.get("seat_id", -1)) or not player.get("alive", false): continue
		if bot._known_friend(seat, observation) or bot._relation(seat, observation) <= 0.2: continue
		if player.get("treasure", []).any(func(face: Dictionary): return face.get("definition_id", "") == "longgong_palace"):
			return true
	return false
