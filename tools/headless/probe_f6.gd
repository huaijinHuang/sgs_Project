extends SceneTree
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seats := int(args[0]) if args.size() > 0 else 5
	var level := str(args[1]) if args.size() > 1 else "normal"
	var seed_value := int(args[2]) if args.size() > 2 else 600100
	var runner: RefCounted = Fixture.new_runner(seed_value, seats, level)
	var result := Lab.run(runner)
	print(JSON.stringify(result))
	var file := FileAccess.open("res://.local/F6/probe_%d_%s_%d.json" % [seats, level, seed_value], FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
	if runner != null: runner.close()
	quit(0 if result.ok and file != null else 1)
