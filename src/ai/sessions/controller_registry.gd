extends RefCounted
const AI = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const DifficultyAI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const UniformAI = preload("res://src/ai/controllers/uniform_ai_controller.gd")
const Scripted = preload("res://src/ai/controllers/scripted_controller.gd")
const Player = preload("res://src/presentation/controllers/player_controller.gd")
var controllers: Dictionary = {}

func register(seat: int, controller: RefCounted) -> bool:
	if seat <= 0 or controller == null or controller.get_script() not in [AI, DifficultyAI, UniformAI, Scripted, Player]: return false
	controllers[seat] = controller
	return true

func snapshot() -> Dictionary:
	var result := {}
	var seats: Array = controllers.keys()
	seats.sort()
	for seat in seats: result[seat] = controllers[seat].snapshot()
	return result

static func from_snapshot(data: Dictionary, seats: Array) -> Dictionary:
	var registry: RefCounted = load("res://src/ai/sessions/controller_registry.gd").new()
	for seat in data:
		if not seat is int or not seats.has(seat) or not data[seat] is Dictionary: return {"ok": false, "error": "INVALID_CONTROLLER_SEAT"}
		var controller: RefCounted = null
		match data[seat].get("type"):
			"ai":
				if data[seat].get("policy_id") == AI.POLICY_ID: controller = AI.new()
				elif data[seat].get("policy_id") in [DifficultyAI.POLICY_ID, "hash-visible"]: controller = DifficultyAI.new()
				elif data[seat].get("policy_id") == UniformAI.POLICY_ID: controller = UniformAI.new()
			"scripted": controller = Scripted.new()
			"player": controller = Player.new()
		if controller == null or not controller.restore(data[seat]): return {"ok": false, "error": "INVALID_CONTROLLER_STATE"}
		registry.register(seat, controller)
	return {"ok": true, "registry": registry}
