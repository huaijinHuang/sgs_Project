extends SceneTree
const Fixture = preload("res://tests/fixtures/f6_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func _initialize() -> void:
	var cold := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var samples: Array = []
	for index in range(6):
		if not _cycle(660000 + index):
			quit(1)
			return
		samples.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	print("F6 lifecycle cold=%d after_closed_cycles=%s" % [cold, str(samples)])
	var file := FileAccess.open("res://.local/F6/lifecycle.json", FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"cold": cold, "after_closed_cycles": samples}, "\t"))
	file.close()
	quit(0 if samples[-1] == samples[0] else 1)

func _cycle(seed_value: int) -> bool:
	var runner: RefCounted = Fixture.new_runner(seed_value, 5)
	var result := Lab.run(runner)
	runner.close()
	return result.ok
