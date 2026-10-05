## AUTH-F5-001 / B v1.3.5: test-only heroes, ordinary shuffled opening.
extends RefCounted
const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const AI = preload("res://src/ai/controllers/baseline_ai_controller.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")

static func new_runner(seed_value: int, seats: int) -> RefCounted:
	var runner := Runner.new()
	runner.writer = Compact.new()
	var session := Session.new()
	var heroes: Array = []
	for seat in range(1, seats + 1):
		heroes.append({"seat_id": seat, "hero_id": "f5_test_%d" % seat,
			"label": "测试角色%d" % seat, "max_health": 4})
	if not session.create_default_test_f2_session(seed_value, seats,
		StringName("classic_identity_%d" % seats), {"test_heroes": heroes}):
		session.close()
		return null
	for seat in session.state.seat_id_list():
		runner.registry.register(int(seat), AI.new())
	runner.attach(session)
	return runner
