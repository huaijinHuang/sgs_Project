extends SceneTree
const Context = preload("res://tests/framework/test_context.gd")
const Suite = preload("res://tests/unit/test_official_heroes_ai.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var evidence_path := "res://.local/F6Official/all_tests.md"
	if args.size() > 0 and args[0] != "":
		evidence_path = args[0]
	if evidence_path.begins_with("res://"):
		evidence_path = ProjectSettings.globalize_path(evidence_path)
	var dir := evidence_path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		quit(1)
		return
	var ctx := Context.new()
	var suite := Suite.new()
	suite.run(ctx)
	var file := FileAccess.open(evidence_path, FileAccess.WRITE)
	if file != null:
		file.store_string(ctx.to_markdown("F6 Official Heroes Full Game AI Tests", "A v1.10 / rule B v1.3.5 / outer AI B v1.3.6 / f6-official-heroes", "run_official_heroes_ai_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
