## Uses only the acting seat's projection. The engine owns all skill costs and timings.
extends RefCounted

const Fengjiuge = preload("res://src/ai/controllers/fengjiuge_tactics.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const SLASHES := ["sha", "huosha", "leisha"]
const AWAKEN := 5
const RESERVE := 3


static func action_score(bot: RefCounted, action: Dictionary, obs: Dictionary, request: Dictionary) -> Variant:
	var name := str(action.get("name", ""))
	var definition := str(action.get("definition_id", ""))
	if name not in ["tiewan", "songyoufeng", "wuxianfeng", "use_vision_slash"] and definition not in SLASHES and definition != "jiu":
		return null
	var own: Dictionary = bot._player(int(obs.observer_seat_id), obs)
	match name:
		"tiewan": return 45.0 if _collect(bot, obs) else -100.0
		"songyoufeng":
			var reserve := RESERVE if request.get("actions", []).any(func(a: Dictionary): return a.name == "wuxianfeng") else 0
			return _wind_target(bot, obs, own, reserve).score
		"wuxianfeng":
			# Spend useful cards before the initial discard to max HP. Once at
			# or below the cap, every further play can already draw a replacement.
			return 1.0 if int(own.hand_count) > int(own.max_health) else 90.0
	# Ordinary 2v2 keeps its established focus-fire priorities, including
	# the hard tier's existing fifth-mark exception. Still plan both winds.
	if StringName(obs.mode_id) == Modes.MODE_ID_2V2 or not _can_bank(own, obs): return null
	var count := 0
	for face in obs.get("own_hand", []):
		if face.get("definition_id") in SLASHES: count += 1
	if count == 0: return null
	if definition == "jiu":
		# Do not spend wine for an attack we intend to skip.
		for follow in request.get("actions", []):
			if follow.get("definition_id") not in SLASHES and follow.get("name") != "use_vision_slash": continue
			if not bot._harms_known_friend(follow, obs) and _worth_attack(bot, own, obs, request, follow, count, true):
				return null
		return -1.0
	if not _worth_attack(bot, own, obs, request, action, count, own.get("flags", []).has("JIU_BOOST_READY")):
		return -1.0
	return null


static func _can_bank(own: Dictionary, obs: Dictionary) -> bool:
	var runtime: Dictionary = own.get("hero_runtime", {})
	return runtime.get("skills", []).has("qibing") and not runtime.get("qibing_awakened", false) \
		and int(runtime.get("yinren_slash_turn", -1)) != int(obs.get("turn", {}).get("turn_number", 0))


static func _worth_attack(bot: RefCounted, own: Dictionary, obs: Dictionary, request: Dictionary, action: Dictionary, count: int, wine: bool) -> bool:
	var ren := int(own.get("ren_count", 0))
	for target in action.get("targets", []):
		var seat := int(target)
		var player: Dictionary = bot._player(seat, obs)
		var damage: int = bot._predict_slash_damage(action, seat, obs, wine)
		if damage <= 0 or bot._relation(seat, obs) <= 0.0: continue
		if damage >= int(player.health): return true
		# Do not rule out an entire volley from a contract skill.
		var volley := mini(count, int(request.get("context", {}).get("slash_limit", 1)))
		if StringName(obs.mode_id) == Modes.MODE_ID_CONTRACT and volley > 1 and volley >= int(player.health): return true
		if ren + count >= AWAKEN: continue
		if damage > 1 or bot._chain_collateral_score(action, seat, obs, damage) > 0.0: return true
		if volley > 1: return true
		if StringName(obs.mode_id) == Modes.MODE_ID_CONTRACT and int(player.hand_count) <= 2 and int(player.health) <= 3: return true
		# A single Slash already clears the hand for Yinren. With several,
		# playing just one loses both the whole deposit and the next draw.
		if count == 1 or int(own.health) == 1 or int(player.hand_count) == 0: return true
		if int(player.health) == 2 and int(player.hand_count) <= 1: return true
	return false


static func _wind_target(bot: RefCounted, obs: Dictionary, own: Dictionary, reserve: int, legal: Variant = null) -> Dictionary:
	var best := {"seat": -1, "score": -100.0}
	for player in obs.players:
		var seat := int(player.seat_id)
		var hp := int(player.get("health", 0))
		if seat == int(own.seat_id) or not player.get("alive", false) or hp <= 0: continue
		if legal != null and not legal.has(seat): continue
		if legal == null and bot._visible_distance(int(own.seat_id), seat, obs) != 1: continue
		if (legal == null or reserve > 0) and int(own.get("ren_count", 0)) < 2 * hp + reserve: continue
		# Adding an even stack cannot accelerate the next tick.
		if int(player.get("wind_count", 0)) > 0 or bot._known_friend(seat, obs) or bot._relation(seat, obs) <= 0.0: continue
		if bot._is_target_card_protected(seat, obs) or Fengjiuge.at_health_floor(player): continue
		var score: float = 20.0 + bot._target_score(seat, obs) - 2.0 * hp
		if own.get("identity_id") == "rebel" and player.get("is_lord", false): score += 12.0
		if score > best.score or (score == best.score and seat < best.seat):
			best = {"seat": seat, "score": score}
	# Send surplus before paying all remaining marks for the limited skill.
	if best.seat > 0 and reserve > 0: best.score = 95.0
	return best


static func prepare_request(bot: RefCounted, obs: Dictionary, request: Dictionary) -> Dictionary:
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
	if reason not in ["wuyong_songyoufeng_target", "wuyong_tiewan_return", "wuyong_yinren_cards", "discard_phase"]: return request
	var own: Dictionary = bot._player(int(obs.observer_seat_id), obs)
	var runtime: Dictionary = own.get("hero_runtime", {})
	var filtered := request.duplicate()
	if reason == "wuyong_songyoufeng_target":
		var ready: bool = runtime.get("skills", []).has("wuxianfeng") and not runtime.get("wuxianfeng_used", false)
		var reserve := RESERVE if ready and int(own.get("ren_count", 0)) >= RESERVE else 0
		var best := _wind_target(bot, obs, own, reserve, request.get("target_candidates", []))
		filtered.target_candidates = [best.seat] if best.seat > 0 else []
	elif reason == "wuyong_yinren_cards":
		# An empty hand doubles to zero. Keep a response if we can neither
		# unlock a skill nor refill, and banking the last card buys no draw.
		var cards: Array = request.get("card_candidates", [])
		if runtime.get("qibing_awakened", false) and int(runtime.get("wuxianfeng_remaining", 0)) == 0 \
				and cards.size() == int(own.hand_count) and int(own.get("ren_count", 0)) >= 2:
			filtered.card_candidates = cards.slice(0, cards.size() - 1)
	elif reason == "wuyong_tiewan_return":
		var recipient := int(context.get("target_seat_id", -1))
		if not bot._known_friend(recipient, obs) or int(own.hand_count) <= 1:
			filtered.card_candidates = []
	elif _can_bank(own, obs):
		var needed := AWAKEN - int(own.get("ren_count", 0))
		var cards: Array = request.get("card_candidates", []).duplicate()
		var required := int(request.get("min_count", 0))
		var slashes := cards.filter(func(id: int): return bot._face(id, obs).get("definition_id") in SLASHES)
		if needed > 0 and slashes.size() >= needed and cards.size() - required >= needed:
			# Protect exactly the missing marks, below Peach and the last Dodge.
			var values := {}
			for id in cards: values[id] = bot._card_value(id, obs)
			for id in slashes.slice(0, needed): values[id] = 31.0
			cards.sort_custom(func(a: int, b: int): return values[a] < values[b] if values[a] != values[b] else a < b)
			filtered.card_candidates = cards.slice(0, required)
	return filtered


static func _collect(bot: RefCounted, obs: Dictionary) -> bool:
	for player in obs.players:
		var seat := int(player.seat_id)
		if seat == int(obs.observer_seat_id) or not player.alive or int(player.hand_count) == 0: continue
		if player.get("faction_ids", []).has("wujia") and not bot._is_target_card_protected(seat, obs) \
				and not bot._known_friend(seat, obs) and bot._relation(seat, obs) > 0.0:
			return true
	return false


static func uncertain_rescue(bot: RefCounted, obs: Dictionary, context: Dictionary) -> bool:
	var own: Dictionary = bot._player(int(obs.observer_seat_id), obs)
	if not own.get("is_lord", false) or not own.get("hero_runtime", {}).get("skills", []).has("tiewan"): return false
	var seat := int(context.get("dying_seat_id", -1))
	if bot._known_friend(seat, obs) or bot._player(seat, obs).get("camp_id", "") != "": return false
	# With rebels eliminated the remaining hidden seats can still include a spy.
	# Do not spend the lord's or a helper's Peach solely on the role-count prior.
	return bot._remaining_role_count("rebel", obs) == 0 and bot._remaining_role_count("spy", obs) > 0 \
		and int(bot.lord_tendency.get(seat, 0)) > -4


static func option(bot: RefCounted, obs: Dictionary, request: Dictionary) -> String:
	var context: Dictionary = request.get("context", {})
	var reason := str(context.get("reason", ""))
	if reason == "wuyong_tiewan_offer": return "发动铁腕" if _collect(bot, obs) else "pass"
	if reason != "wuyong_tiewan_response": return ""
	# The first eligible ally cannot refuse. Apply the same rescue and
	# counterspell checks as when paying from our own hand.
	var original := str(context.get("original_reason", ""))
	if original not in ["rescue_dying", "nullify_window"]: return ""
	var view := obs
	if original == "nullify_window":
		var windows: Array = obs.get("suspended_nullify_windows", [])
		if windows.is_empty(): return "自行响应"
		view = obs.duplicate()
		view.nullify_window = windows.back()
	return "自行响应" if bot._pass_cards(original, view, request) else "发动铁腕"
