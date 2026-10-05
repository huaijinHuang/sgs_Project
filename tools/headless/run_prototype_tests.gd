extends SceneTree
const Model = preload("res://src/presentation/prototype/prototype_session.gd")
const Table = preload("res://src/presentation/prototype/prototype_table.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Full = preload("res://src/rules/records/full_session_snapshot.gd")
const Context = preload("res://tests/framework/test_context.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var output_root: String = args[0] if args.size() > 0 else "res://.local/PrototypeQA/tests"
	if FileAccess.file_exists(output_root + "/results.md"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_root))
	var ctx := Context.new()
	ctx.begin_suite("playable_prototype")
	for seats in [5, 8]:
		ctx.begin_test("%d seats human input / privacy / file continuation / takeover" % seats)
		var m := Model.new()
		m.slot = output_root + "/slot%d.json" % seats
		m.delay_ms = 0
		ctx.check(m.start(20261003 + seats, seats, "normal"), "ordinary test-only opening")
		ctx.check(_reach_human(m), "actual human request reached")
		var observation: Dictionary = m.view()
		ctx.eq(observation.players.size(), seats, "visible table size")
		ctx.eq(observation.own_hand.size(), observation.own_hand_card_ids.size(), "only own hand faces")
		for player in observation.players:
			ctx.check(not player.has("hand_card_ids") and not player.has("hand"), "opponent hand IDs never in table data")
			if player.seat_id != 1 and not player.is_lord and player.alive: ctx.eq(player.identity_id, "", "unrevealed identity hidden")
		var before: Dictionary = Full.summaries(m.runner.session)
		var epoch: int = m.runner.controller_epoch
		ctx.check(not m.submit({"action_kind": "invalid"}).get("ok", false), "invalid human answer rejected")
		ctx.eq(Full.summaries(m.runner.session), before, "invalid draft does not change rules")
		ctx.check(not m.runner.stopped and m.selection.status == "EDITING", "human keeps editing")
		ctx.check(m.save().ok, "actual file saved")
		var choice := AI.new().choose(observation, observation.pending_request)
		ctx.check(choice.ok and m.submit(choice.payload).get("ok", false), "legal human answer accepted")
		ctx.check(m.load_saved().ok, "actual file restored")
		ctx.eq(Full.summaries(m.runner.session), before, "save continuation exact three summaries")
		ctx.check(m.runner.controller_epoch > epoch, "load expires old draft epoch")
		var saved_slot: String = m.slot
		m.slot = output_root + "/missing.json"
		ctx.check(not m.load_saved().ok, "missing save rejected")
		ctx.eq(Full.summaries(m.runner.session), before, "failed load retains live game")
		m.slot = saved_slot
		m.toggle_autoplay()
		ctx.check(m.autoplay and not m.human_waiting(), "AI takes over")
		m.step()
		m.toggle_autoplay()
		ctx.check(not m.autoplay and m.selection.draft.is_empty(), "human takeover discards stale draft")
		ctx.check(not m.runner.submit(1, choice.payload, epoch).ok, "stale epoch refused")
		m.toggle_autoplay()
		var finished := false
		for tick in range(10000):
			var result: Dictionary = m.step()
			if not result.get("ok", false): break
			if m.view().victory.get("finished", false):
				finished = true
				break
		ctx.check(finished, "actual complete game via same prototype wrapper")
		m.close()
		ctx.check(m.runner == null, "closed runner released")
		ctx.end_test()
	var table := Table.new()
	table.free()
	var file := FileAccess.open(output_root + "/results.md", FileAccess.WRITE)
	if file != null:
		file.store_string(ctx.to_markdown("可玩原型真实交互与存档自验", "B v1.3.9 / C-PROTOTYPE v1.0", "run_prototype_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _reach_human(m: RefCounted) -> bool:
	for tick in range(3000):
		if m.human_waiting(): return true
		if not m.step().get("ok", false): return false
	return false
