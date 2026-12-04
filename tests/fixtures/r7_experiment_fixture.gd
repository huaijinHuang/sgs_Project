extends RefCounted
## R7 formal experiment fixture.
## Equivalent to the accepted F6 fixture (tests/fixtures/f6_experiment_fixture.gd):
## identical board creation, paired hero-pool shuffle, focal/opponent seat wiring and
## writer selection. Only the supported policy names differ (v7 / v6 frozen / v2 frozen / uniform).

const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const RandomWriter = preload("res://src/rules/records/random_record_writer.gd")

# v7 = the live controller being optimized this round (may still be v6 bytes while tooling is written).
const V7AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const V8AI = preload("res://src/ai/controllers/legacy/difficulty_ai_v8.gd")
# v6 = frozen copy handed over from the previous round.
const V6AI = preload("res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v6_difficulty_ai_controller.gd")
# v2 = frozen copy of the original v2 baseline.
const V2AI = preload("res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/v2_baseline_difficulty_ai_controller.gd")
const UniformAI = preload("res://src/ai/controllers/uniform_ai_controller.gd")

const SUPPORTED_POLICIES := ["v9_hard", "v9_normal", "v8_hard", "v8_normal", "v7_hard", "v7_normal", "v7_easy", "v6_hard", "v6_normal", "v6_easy", "v2_hard", "v2_normal", "v2_easy", "uniform"]

static func is_supported_policy(policy_name: String) -> bool:
	return policy_name in SUPPORTED_POLICIES

static func create_controller(policy_name: String) -> RefCounted:
	if policy_name in ["v8_hard", "v8_normal", "v9_hard", "v9_normal"]:
		var ai: RefCounted = V8AI.new() if policy_name.begins_with("v8_") else V7AI.new()
		ai.configure(policy_name.get_slice("_", 1))
		return ai
	match policy_name:
		"v7_hard":
			var v7 := V7AI.new()
			v7.configure("hard")
			return v7
		"v7_normal":
			var v7 := V7AI.new()
			v7.configure("normal")
			return v7
		"v7_easy":
			var v7 := V7AI.new()
			v7.configure("easy")
			return v7
		"v6_hard":
			var v6 := V6AI.new()
			v6.configure("hard")
			return v6
		"v6_normal":
			var v6 := V6AI.new()
			v6.configure("normal")
			return v6
		"v6_easy":
			var v6 := V6AI.new()
			v6.configure("easy")
			return v6
		"v2_hard":
			var v2 := V2AI.new()
			v2.configure("hard")
			return v2
		"v2_normal":
			var v2 := V2AI.new()
			v2.configure("normal")
			return v2
		"v2_easy":
			var v2 := V2AI.new()
			v2.configure("easy")
			return v2
		"uniform":
			return UniformAI.new()
		_:
			var fallback := V7AI.new()
			fallback.configure("normal")
			return fallback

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
