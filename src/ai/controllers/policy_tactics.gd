extends RefCounted

const Modes = preload("res://src/data/mode_repository.gd")
const BORROWED_SWORD := "jiedaosharen"
const V11_TACTIC_MODES := [Modes.MODE_ID_5, Modes.MODE_ID_8, Modes.MODE_ID_LANDLORD]
const BASE_DECK_SIZE := 160
const PEACH_COUNT := 13

static func mingge_removal_option(options: Array) -> String:
	var removals: Array = options.filter(func(option: Variant): return str(option) != "pass")
	return str(removals[-1]) if not removals.is_empty() else "pass"

static func should_pass_incomplete_response(observation: Dictionary, request: Dictionary, own: Dictionary, reason: String) -> bool:
	var context: Dictionary = request.get("context", {})
	var remaining := int(context.get("required_responses", 1)) - int(context.get("completed_responses", 0))
	if remaining <= request.get("card_candidates", []).size():
		return false
	var runtime: Dictionary = own.get("hero_runtime", {})
	if reason == "slash_target_response" and not context.get("armor_ignored", false):
		for face in own.get("equipment", []):
			if face.get("definition_id") == "baguazhen":
				return false # The next dodge opens a fresh Bagua judgment.
	if int(runtime.get("wuxianfeng_remaining", 0)) > 0 and int(observation.get("main_deck_count", 0)) + int(observation.get("discard_pile_count", 0)) > 0:
		return false
	if own.get("is_lord", false):
		var skills: Array = runtime.get("skills", [])
		var own_seat := int(own.get("seat_id", -1))
		var tiewan := skills.has("tiewan") and int(observation.get("turn", {}).get("turn_seat_id", -1)) != own_seat
		var factions: Array = own.get("faction_ids", [])
		for player in observation.get("players", []):
			if int(player.get("seat_id", -1)) == own_seat or not player.get("alive", false) or int(player.get("hand_count", 0)) == 0:
				continue
			var camp := str(player.get("camp_id", ""))
			if tiewan and (camp == "" or camp == str(own.get("camp_id", ""))):
				return false
			if skills.has("sangong") and player.get("faction_ids", []).any(func(id): return factions.has(id)):
				return false
	return true

## Base-deck prior for the number of Peaches held by known teammates. No hidden
## identity or hand contents enter the estimate, including when a helper flips.
static func teammate_rescue_chance(observation: Dictionary, target: Dictionary, damage: int) -> float:
	var camp := str(target.get("camp_id", ""))
	var needed := damage - int(target.get("health", 4)) + 1
	if camp.is_empty() or camp == "camp_spy" or needed < 1 or needed > PEACH_COUNT:
		return 0.0
	if target.get("hero_runtime", {}).get("longren_jimie", false):
		return 0.0
	var hand_count := 0
	for player in observation.get("players", []):
		var seat := int(player.get("seat_id", -1))
		if seat != int(target.get("seat_id", -1)) and seat != int(observation.get("observer_seat_id", -1)) and player.get("alive", false) and str(player.get("camp_id", "")) == camp:
			hand_count += int(player.get("hand_count", 0))
	hand_count = clampi(hand_count, 0, BASE_DECK_SIZE)
	if hand_count < needed:
		return 0.0
	if needed == 1:
		var no_peach := 1.0
		for i in range(mini(hand_count, BASE_DECK_SIZE - PEACH_COUNT + 1)):
			no_peach *= float(BASE_DECK_SIZE - PEACH_COUNT - i) / (BASE_DECK_SIZE - i)
		return 1.0 - no_peach
	var fewer := PackedFloat64Array()
	fewer.resize(needed)
	fewer[0] = 1.0
	for drawn in range(hand_count):
		for peaches in range(mini(drawn + 1, needed - 1), -1, -1):
			var stay := fewer[peaches] * maxi(0, BASE_DECK_SIZE - PEACH_COUNT - drawn + peaches)
			var gain := fewer[peaches - 1] * (PEACH_COUNT - peaches + 1) if peaches > 0 else 0.0
			fewer[peaches] = (stay + gain) / (BASE_DECK_SIZE - drawn)
	var total := 0.0
	for probability in fewer:
		total += probability
	return clampf(1.0 - total, 0.0, 1.0)

## The Fire Attack card has already left the user's hand. The skill cannot
## replace the revealed card or the matching discard.
static func fire_attack_can_resolve(request: Dictionary, actor: Dictionary, target: Dictionary) -> bool:
	return request.get("context", {}).get("damage_card_definition_id") != "huogong" or (int(actor.get("hand_count", 0)) > 0 and int(target.get("hand_count", 0)) > 0)
