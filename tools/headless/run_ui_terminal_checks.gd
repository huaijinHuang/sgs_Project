extends SceneTree
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Tracker = preload("res://src/presentation/ui/public_tracker.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or FileAccess.file_exists(args[0] + "/results.md"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[0]))
	var ctx := Context.new()
	ctx.begin_suite("UI-01 terminal public projection")
	ctx.begin_test("public identity result applied to rows, rules never written")
	var model := Model.new()
	model.slot = args[1]
	ctx.check(model.load_saved().get("ok", false), "load real completed eight-seat signal-game save")
	var before := Full.summaries(model.runner.session)
	var observation: Dictionary = model.view()
	ctx.check(observation.victory.finished, "actual terminal state")
	var public_roles := {}
	for row in observation.victory.revealed_identities: public_roles[int(row.seat_id)] = row.identity_id
	var alive := 0
	for player in observation.players:
		ctx.eq(player.identity_id, public_roles[int(player.seat_id)], "public terminal identity displayed")
		if player.alive: alive += 1
	var counts: Dictionary = Tracker.new().remaining_identities(observation)
	var total := 0
	for value in counts.values(): total += int(value)
	ctx.eq(total, alive, "remaining identity totals equal surviving players")
	observation.players[0].identity_id = "mutated_ui_copy"
	ctx.eq(model.view().players[0].identity_id, public_roles[1], "UI copy detached")
	ctx.eq(Full.summaries(model.runner.session), before, "terminal display cannot change rules")
	model.close()
	model.start(3, 5, "normal")
	var ongoing: Dictionary = model.view()
	for player in ongoing.players:
		if player.seat_id != 1 and not player.is_lord: ctx.eq(player.identity_id, "", "ongoing identities remain hidden")
	model.close()
	ctx.end_test()
	var file := FileAccess.open(args[0] + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("UI-01 终局公开身份定向检查", "B/C-UI v1.0", "run_ui_terminal_checks.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)
