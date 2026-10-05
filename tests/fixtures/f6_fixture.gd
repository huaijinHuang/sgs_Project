## Ordinary F5 test-only content; explicit outer strategy selection.
extends RefCounted
const F5 = preload("res://tests/fixtures/f5_fixture.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")

static func new_runner(seed_value: int, seats: int, level: String = "normal", overrides: Dictionary = {}) -> RefCounted:
	var runner: RefCounted = F5.new_runner(seed_value, seats)
	if runner == null: return null
	for seat in runner.session.state.seat_id_list():
		var controller := AI.new()
		if not controller.configure(str(overrides.get(seat, level))) or not runner.registry.register(int(seat), controller):
			runner.close()
			return null
	# Restart metadata at the untouched opening; no RNG or rule mutation.
	runner.writer.begin(runner.session, runner.registry.snapshot())
	return runner
