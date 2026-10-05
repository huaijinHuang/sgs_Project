extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const Harvest = preload("res://tests/unit/test_f6_harvest_short_deck.gd")

func _initialize() -> void:
	var ctx := Context.new()
	Harvest.new().run(ctx)
	if ctx.finished_case_count("test_f6_harvest_short_deck") != 4 or ctx.open_case_count("test_f6_harvest_short_deck") != 0: ctx.record_harness_failure("test_f6_harvest_short_deck", "four cases required")
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
