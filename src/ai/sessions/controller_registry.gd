extends RefCounted
const AI = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const DifficultyAI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const DifficultyPublicAI = preload("res://src/ai/controllers/difficulty_ai_public_v12.gd")
const TeamAI = preload("res://src/ai/controllers/difficulty_ai_team_v13.gd")
const ChainAI = preload("res://src/ai/controllers/difficulty_ai_team_v14.gd")
const UniformAI = preload("res://src/ai/controllers/uniform_ai_controller.gd")
const Scripted = preload("res://src/ai/controllers/scripted_controller.gd")
const Player = preload("res://src/presentation/controllers/player_controller.gd")
const BASELINE_DIFFICULTY_PATH := "res://archive/独立审计与策略返修/F6_Bot策略优化交付_20261018/baseline_materials/baseline_difficulty_ai_controller.gd"
const REWORK1_DIFFICULTY_PATH := "res://archive/独立审计与策略返修/F6_Bot策略返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd"
const REWORK2_DIFFICULTY_PATH := "res://archive/独立审计与策略返修/F6_Bot策略第二轮返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd"
const REWORK3_DIFFICULTY_PATH := "res://archive/独立审计与策略返修/F6_Bot策略第三轮返修交付_20261019/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd"
## v6 handover snapshot, frozen before the DeepSeek round 1 strategy change.
const R7_FROZEN6_DIFFICULTY_PATH := "res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v6_difficulty_ai_controller.gd"
## v7 snapshot, frozen after the first 30-seed validation found a spy-plan regression.
const R8_FROZEN7_DIFFICULTY_PATH := "res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v7_difficulty_ai_controller.gd"
const FROZEN8_DIFFICULTY_PATH := "res://src/ai/controllers/legacy/difficulty_ai_v8.gd"
const FROZEN9_DIFFICULTY_PATH := "res://src/ai/controllers/legacy/difficulty_ai_v9.gd"
const FROZEN10_DIFFICULTY_PATH := "res://src/ai/controllers/legacy/difficulty_ai_v10.gd"
const FROZEN11_DIFFICULTY_PATH := "res://src/ai/controllers/legacy/difficulty_ai_v11.gd"
var controllers: Dictionary = {}

func register(seat: int, controller: RefCounted) -> bool:
	if seat <= 0 or controller == null: return false
	if not controller.has_method("choose") or not controller.has_method("snapshot") or not controller.has_method("restore"):
		return false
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
				var pid: String = str(data[seat].get("policy_id", ""))
				var ver: String = str(data[seat].get("policy_version", ""))
				if pid == AI.POLICY_ID:
					controller = AI.new()
				elif pid in [DifficultyAI.POLICY_ID, "hash-visible"]:
					if ver == DifficultyAI.POLICY_VERSION:
						controller = DifficultyAI.new()
					elif ver == DifficultyPublicAI.REVISED_POLICY_VERSION:
						controller = DifficultyPublicAI.new()
					elif ver == TeamAI.TEAM_POLICY_VERSION:
						controller = TeamAI.new()
					elif ver == ChainAI.CHAIN_POLICY_VERSION:
						controller = ChainAI.new()
					elif ver == "11":
						controller = load(FROZEN11_DIFFICULTY_PATH).new()
					elif ver == "10":
						controller = load(FROZEN10_DIFFICULTY_PATH).new()
					elif ver == "9":
						controller = load(FROZEN9_DIFFICULTY_PATH).new()
					elif ver == "8":
						controller = load(FROZEN8_DIFFICULTY_PATH).new()
					elif ver == "7":
						if ResourceLoader.exists(R8_FROZEN7_DIFFICULTY_PATH):
							var r8_script: GDScript = load(R8_FROZEN7_DIFFICULTY_PATH)
							controller = r8_script.new()
						else:
							return {"ok": false, "error": "LEGACY_POLICY_UNAVAILABLE:7"}
					elif ver == "6":
						if ResourceLoader.exists(R7_FROZEN6_DIFFICULTY_PATH):
							var r7_script: GDScript = load(R7_FROZEN6_DIFFICULTY_PATH)
							controller = r7_script.new()
						else:
							return {"ok": false, "error": "LEGACY_POLICY_UNAVAILABLE:6"}
					elif ver == "5":
						if ResourceLoader.exists(REWORK3_DIFFICULTY_PATH):
							var r3_script: GDScript = load(REWORK3_DIFFICULTY_PATH)
							controller = r3_script.new()
						else:
							return {"ok": false, "error": "LEGACY_POLICY_UNAVAILABLE:5"}
					elif ver == "4":
						if ResourceLoader.exists(REWORK2_DIFFICULTY_PATH):
							var r2_script: GDScript = load(REWORK2_DIFFICULTY_PATH)
							controller = r2_script.new()
						else:
							return {"ok": false, "error": "LEGACY_POLICY_UNAVAILABLE:4"}
					elif ver == "3":
						if ResourceLoader.exists(REWORK1_DIFFICULTY_PATH):
							var r1_script: GDScript = load(REWORK1_DIFFICULTY_PATH)
							controller = r1_script.new()
						else:
							return {"ok": false, "error": "LEGACY_POLICY_UNAVAILABLE:3"}
					elif ver == "2":
						if ResourceLoader.exists(BASELINE_DIFFICULTY_PATH):
							var baseline_script: GDScript = load(BASELINE_DIFFICULTY_PATH)
							controller = baseline_script.new()
						else:
							return {"ok": false, "error": "LEGACY_POLICY_UNAVAILABLE:2"}
					else:
						return {"ok": false, "error": "UNSUPPORTED_POLICY_VERSION:" + ver}
				elif pid == UniformAI.POLICY_ID:
					controller = UniformAI.new()
				else:
					return {"ok": false, "error": "UNKNOWN_AI_POLICY:" + pid}
			"scripted": controller = Scripted.new()
			"player": controller = Player.new()
			_: return {"ok": false, "error": "UNKNOWN_CONTROLLER_TYPE"}
		if controller == null or not controller.restore(data[seat]): return {"ok": false, "error": "INVALID_CONTROLLER_STATE"}
		registry.register(seat, controller)
	return {"ok": true, "registry": registry}
