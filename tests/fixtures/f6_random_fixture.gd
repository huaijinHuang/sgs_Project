extends RefCounted
const F5 = preload("res://tests/fixtures/f5_fixture.gd")
const Uniform = preload("res://src/ai/controllers/uniform_ai_controller.gd")
const Difficulty = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Writer = preload("res://src/rules/records/random_record_writer.gd")

static func new_runner(seed_value: int, seats: int, focal_seat: int = -1, focal_policy: String = "uniform") -> RefCounted:
	var runner: RefCounted = F5.new_runner(seed_value, seats)
	if runner == null: return null
	for seat in runner.session.state.seat_id_list():
		var controller: RefCounted = Uniform.new()
		if int(seat) == focal_seat and focal_policy == "hard":
			controller = Difficulty.new()
			controller.configure("hard")
		runner.registry.register(int(seat), controller)
	runner.writer = Writer.new()
	runner.writer.begin(runner.session, runner.registry.snapshot())
	return runner
