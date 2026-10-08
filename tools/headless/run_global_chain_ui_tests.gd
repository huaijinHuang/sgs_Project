extends "res://tools/headless/run_chain_target_ui_tests.gd"

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	var output: String = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("global_chain_mouse_controls")
	root.size = Vector2i(1440, 900)
	for seats in [5, 8]:
		for definition in [&"huosha", &"leisha"]:
			ctx.begin_test("%d seats %s: real mouse uses different chain cards then damages all groups" % [seats, definition])
			chain_screen = Screen.new()
			root.add_child(chain_screen)
			chain_screen.qa_pause = true
			chain_screen.set_process(false)
			var session: RefCounted = F3.new_session(20261007, seats, StringName("classic_identity_%d" % seats))
			var ids: Array = F3.card_ids_of(&"tiesuolianhuan")
			var slash := int(F3.card_ids_of(definition)[0])
			var groups: Array = [[2, 3], [4, 5]] if seats == 5 else [[2, 3], [4, 5], [6, 7], [1]]
			var hand: Array = ids.slice(0, groups.size())
			hand.append(slash)
			ctx.check(F3.give(session, 1, hand), "deal different chain cards and elemental slash")
			ctx.check(F3.advance_to_play(session), "reach human play phase")
			chain_screen.model.runner = Runner.new()
			chain_screen.model.runner.registry.register(1, Player.new())
			chain_screen.model.runner.attach(session)
			chain_screen.model.slot = output + "/slot%d_%s.json" % [seats, definition]
			chain_screen._show_page("table")
			chain_screen.set_process(false)
			var chained: Array = []
			for index in range(groups.size()):
				await _click(_button_text(chain_screen.hand_root, chain_screen._card_text(int(ids[index])).replace(" ", "\n\n")))
				for seat in groups[index]: await _click(_hero(int(seat)))
				ctx.eq(chain_screen.draft.get("targets", []), groups[index], "mouse selected this separate chain group")
				await _click(_button_text(chain_screen.action_root, UI.text("play")))
				_settle(session)
				chain_screen._refresh(true)
				chained.append_array(groups[index])
				for seat in chained:
					ctx.check(_hero(int(seat)).has_node("ChainOverlay"), "all previous chain uses stay visible")
			var health := {}
			for player in chain_screen.obs.players: health[int(player.seat_id)] = int(player.health)
			if args.has("capture"): await _capture_global(output, "global%d_%s_before" % [seats, definition])
			await _click(_button_text(chain_screen.hand_root, chain_screen._card_text(slash).replace(" ", "\n\n")))
			await _click(_hero(2))
			ctx.eq(chain_screen.draft.get("targets", []), [2], "elemental slash aimed at first chain group")
			await _click(_button_text(chain_screen.action_root, UI.text("play")))
			_settle(session)
			chain_screen._refresh(true)
			var actual: Array = []
			for event in session.journal.by_type(&"DAMAGE_APPLIED"): actual.append(int(event.target_seat_id))
			var expected: Array = [2, 5, 4, 3] if seats == 5 else [2, 1, 7, 6, 5, 4, 3]
			ctx.eq(actual, expected, "same-card and different-card targets all receive conduction in order")
			for player in chain_screen.obs.players:
				var seat := int(player.seat_id)
				ctx.eq(player.health, health[seat] - (1 if chained.has(seat) else 0), "UI health matches global conduction")
				ctx.check(not _hero(seat).has_node("ChainOverlay"), "all damaged chain groups visibly reset")
			if args.has("capture"): await _capture_global(output, "global%d_%s_after" % [seats, definition])
			chain_screen.model.close()
			chain_screen.queue_free()
			await process_frame
			ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot write results")
	else: file.store_string(ctx.to_markdown("跨多张铁索的全场传导实际鼠标回归", "global chained state", "run_global_chain_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _capture_global(output: String, title: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	ctx.eq(root.get_texture().get_image().save_png(output + "/" + title + ".png"), OK, "save conduction screenshot")
