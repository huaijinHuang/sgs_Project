extends SceneTree

const TestContextScript = preload("res://tests/framework/test_context.gd")
const Enhanced = preload("res://tests/unit/test_f6_ai_enhanced.gd")
const OfficialHeroes = preload("res://tests/unit/test_official_heroes_ai.gd")
const F6 = preload("res://tests/unit/test_f6_ai.gd")

func _initialize() -> void:
	var ctx: RefCounted = TestContextScript.new()
	F6.new().run(ctx)
	Enhanced.new().run(ctx)
	OfficialHeroes.new().run(ctx)
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
