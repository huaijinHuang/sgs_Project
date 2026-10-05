extends RefCounted
const Modes = preload("res://src/data/mode_repository.gd")
var cards: Dictionary = {}

func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/basic_deck_160.json"))
	var suits := ["黑桃", "红桃", "梅花", "方块"]
	var ranks := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
	for row in data.cards:
		cards[int(row.instance_id)] = {"card_id": int(row.instance_id), "definition_id": row.definition_id,
			"suit": suits.find(row.suit), "rank": ranks.find(str(row.rank)) + 1}

func counter(observation: Dictionary) -> Dictionary:
	var discarded := {}
	for face in observation.get("discard_pile", []): discarded[int(face.card_id)] = true
	var counts := [0, 0, 0, 0]
	var total := 0
	for id in cards:
		if discarded.has(id): continue
		total += 1
		counts[int(cards[id].suit)] += 1
	return {"total": total, "suits": counts, "main_deck": observation.get("main_deck_count", 0),
		"discard": observation.get("discard_pile_count", 0)}

func remaining_identities(observation: Dictionary) -> Dictionary:
	var mode: RefCounted = Modes.by_id(StringName(str(observation.get("mode_id", ""))))
	if mode == null: return {}
	var count: int = observation.get("players", []).size()
	var result: Dictionary = mode.identity_counts_by_players.get(count, {}).duplicate(true)
	for player in observation.get("players", []):
		if not player.alive and str(player.identity_id) != "":
			var id := StringName(str(player.identity_id))
			result[id] = maxi(0, int(result.get(id, 0)) - 1)
	return result

func played_face(payload: Dictionary) -> Dictionary:
	var id := int(payload.get("card_id", -1))
	if cards.has(id): return cards[id].duplicate(true)
	if id == -1 and str(payload.get("definition_id", "")) != "":
		return {"card_id": -1, "definition_id": payload.definition_id, "suit": -1, "rank": -1, "virtual": true}
	return {}
