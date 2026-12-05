extends "res://src/rules/victory/classic_identity_victory.gd"

const Modes = preload("res://src/data/mode_repository.gd")


func _init() -> void:
	strategy_id = &"landlord"


func evaluate(alive_seats: Array, identities: Dictionary, camps: Dictionary = {}, _lord_seat_id: int = -1) -> Dictionary:
	var revealed := _revealed_identities(identities, camps)
	if mode == null:
		return _not_finished(revealed)
	var landlord := _surviving_members_of_camp(alive_seats, identities, Modes.CAMP_LANDLORD, camps)
	var farmers := _surviving_members_of_camp(alive_seats, identities, Modes.CAMP_FARMER, camps)
	var original_size: int = mode.identity_count(identities.size()).get(Modes.IDENTITY_LANDLORD, 1)
	var switched := _surviving_members_of_camp(identities.keys(), identities, Modes.CAMP_LANDLORD, camps).size() != original_size
	if landlord.is_empty():
		return _finished_result(2, Modes.CAMP_FARMER, alive_seats, identities, revealed, "地主阵营无存活角色，农民获胜。" if switched else "地主阵亡，农民获胜。", camps)
	if farmers.is_empty():
		return _finished_result(1, Modes.CAMP_LANDLORD, alive_seats, identities, revealed, "农民阵营无存活角色，地主获胜。" if switched else "两名农民均已阵亡，地主获胜。", camps)
	return _not_finished(revealed)


func victory_condition_text() -> String:
	return "一方阵营没有存活角色时，另一方获胜。"
