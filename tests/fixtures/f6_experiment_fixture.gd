extends RefCounted
## F6 formal experiment fixture supporting paired evaluations across New AI, Baseline AI, and Uniform AI.

const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const RandomWriter = preload("res://src/rules/records/random_record_writer.gd")

const NewAI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const BaselineAI = preload("res://archive/独立审计与策略返修/F6_Bot策略优化交付_20261018/baseline_materials/baseline_difficulty_ai_controller.gd")
const UniformAI = preload("res://src/ai/controllers/uniform_ai_controller.gd")

static func create_controller(policy_name: String) -> RefCounted:
	match policy_name:
		"new_hard":
			var ai := NewAI.new()
			ai.configure("hard")
			return ai
		"new_normal":
			var ai := NewAI.new()
			ai.configure("normal")
			return ai
		"new_easy":
			var ai := NewAI.new()
			ai.configure("easy")
			return ai
		"baseline_hard":
			var ai := BaselineAI.new()
			ai.configure("hard")
			return ai
		"baseline_normal":
			var ai := BaselineAI.new()
			ai.configure("normal")
			return ai
		"baseline_easy":
			var ai := BaselineAI.new()
			ai.configure("easy")
			return ai
		"uniform":
			return UniformAI.new()
		_:
			var ai := NewAI.new()
			ai.configure("normal")
			return ai

static func new_runner(seed_value: int, seats: int, focal_seat: int, focal_policy: String, opponent_policy: String) -> RefCounted:
	var rows := Pool.shuffled(seed_value, true)
	if rows.size() < seats: return null
	var runner := Runner.new()
	var has_uniform := (focal_policy == "uniform" or opponent_policy == "uniform")
	runner.writer = RandomWriter.new() if has_uniform else Compact.new()
	
	var session := Session.new()
	var heroes: Array = []
	for seat in range(1, seats + 1):
		var h: Dictionary = rows[seat - 1]
		heroes.append({
			"seat_id": seat,
			"hero_id": h.hero_id,
			"label": h.label,
			"max_health": h.max_health,
			"faction_id": h.get("faction_id", ""),
			"gender": h.get("gender", 0)
		})
	var catalog: RefCounted = load("res://src/data/hero_catalog.gd").new()
	catalog.load_default()
	var originals: Array = []
	var tests: Array = []
	for row in heroes:
		if catalog.find(str(row.hero_id)).is_empty():
			tests.append(row)
		else:
			originals.append({"seat_id": row.seat_id, "hero_id": row.hero_id})
	if not session.create_default_test_f2_session(seed_value, seats, StringName("classic_identity_%d" % seats), {"test_heroes": tests, "original_heroes": originals}):
		session.close()
		return null
	for seat in session.state.seat_id_list():
		var p_name := focal_policy if int(seat) == focal_seat else opponent_policy
		var controller := create_controller(p_name)
		runner.registry.register(int(seat), controller)
	runner.attach(session)
	return runner
