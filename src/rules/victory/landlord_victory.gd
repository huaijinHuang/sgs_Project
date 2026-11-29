extends "res://src/rules/victory/classic_identity_victory.gd"

const Modes = preload("res://src/data/mode_repository.gd")


func _init() -> void:
	strategy_id = &"landlord"


func evaluate(alive_seats: Array, identities: Dictionary) -> Dictionary:
	var revealed := _revealed_identities(identities)
	if mode == null:
		return _not_finished(revealed)
	var landlord := _surviving_members_of_camp(alive_seats, identities, Modes.CAMP_LANDLORD)
	var farmers := _surviving_members_of_camp(alive_seats, identities, Modes.CAMP_FARMER)
	if landlord.is_empty():
		return _finished_result(2, Modes.CAMP_FARMER, alive_seats, identities, revealed, "地主阵亡，农民获胜。")
	if farmers.is_empty():
		return _finished_result(1, Modes.CAMP_LANDLORD, alive_seats, identities, revealed, "两名农民均已阵亡，地主获胜。")
	return _not_finished(revealed)


func victory_condition_text() -> String:
	return "地主阵亡时农民获胜；两名农民均阵亡且地主存活时地主获胜。"
