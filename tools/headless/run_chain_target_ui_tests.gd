extends "res://tools/headless/render_target_choices.gd"
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
var chain_screen: Control

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	var output: String = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("chain_target_mouse_controls")
	for seats in [5, 8]:
		for non_lord in [false, true]:
			ctx.begin_test("%d seats, human lord=%s: every single/pair through mouse input" % [seats, not non_lord])
			chain_screen = Screen.new()
			root.add_child(chain_screen)
			chain_screen.qa_pause = true
			chain_screen.set_process(false)
			var identities: Dictionary = (F2.FIXED_IDENTITIES_5 if seats == 5 else F2.FIXED_IDENTITIES_8).duplicate()
			if non_lord:
				identities[1] = identities[3]
				identities[3] = &"lord"
			var session: RefCounted = F3.new_session(20261007, seats, StringName("classic_identity_%d" % seats), {"identity_of_seat": identities})
			ctx.check(F3.give(session, 1, [F3.C_TIESUO, F3.C_SHA_BLACK, F3.C_GUOHE]), "own chain and other target cards")
			for seat in range(2, seats + 1): F3.give(session, seat, [50 + seat])
			F3.set_chained(session, 1, true)
			F3.set_chained(session, 2, true)
			for step in range(100):
				session.advance()
				var request: RefCounted = session.pending_request()
				if request == null: break
				if request.kind_token() == "CHOOSE_ACTION" and request.seat_id == 1: break
				var answer: Dictionary = F2.pass_answer(session) if request.kind_token() == "CHOOSE_ACTION" else F2.cards_answer(session, request.card_candidates.slice(0, request.min_count))
				ctx.check(session.submit_decision(request.seat_id, answer).accepted, "advance other seats to human turn")
			chain_screen.model.runner = Runner.new()
			chain_screen.model.runner.registry.register(1, Player.new())
			chain_screen.model.runner.attach(session)
			chain_screen.model.slot = output + "/slot%d_%s.json" % [seats, non_lord]
			chain_screen._show_page("table")
			chain_screen.set_process(false)
			var before := Full.summaries(session)
			var legal: Array = session.kernel.action_validator().legal_targets(1, F3.C_TIESUO, Enums.ActionKind.USE_CARD)
			ctx.eq(legal.size(), seats, "all living characters including self are legal")
			for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
				root.size = dimensions
				await process_frame
				chain_screen._layout()
				chain_screen.set_process(false)
				await _select_chain()
				for target in legal:
					await _click(_hero(int(target)))
					_check_draft(session, [int(target)])
					await _click(_hero(int(target)))
					ctx.check(chain_screen.draft.is_empty(), "click same hero deselects last target")
					ctx.check(_button_text(chain_screen.action_root, UI.text("play")).disabled, "zero targets cannot confirm use")
				for first in range(legal.size()):
					for second in range(first + 1, legal.size()):
						# Reverse click order also matches the rule-owned complete action.
						await _click(_hero(int(legal[second])))
						await _click(_hero(int(legal[first])))
						_check_draft(session, [int(legal[first]), int(legal[second])])
						await _click(_hero(int(legal[first])))
						_check_draft(session, [int(legal[second])])
						await _click(_hero(int(legal[second])))
						ctx.check(chain_screen.draft.is_empty(), "two selected targets can both be cancelled")
				ctx.eq(Full.summaries(session), before, "all mouse selection and cancellation leave rules unchanged")
				await _click(_hero(1))
				await _click(_hero(seats))
				await _click(_hero(2))
				_check_draft(session, [1, seats])
				ctx.check(chain_screen.model.message.contains("最多选择两名"), "third click explains selection limit")
				if args.has("capture"):
					await process_frame
					await RenderingServer.frame_post_draw
					ctx.eq(root.get_texture().get_image().save_png(output + "/chain_targets%d_%s_%dx%d.png" % [seats, non_lord, dimensions.x, dimensions.y]), OK, "capture selected pair")
			# Target portraits and the contextual action bar replace the old popup.
			await _select_chain()
			ctx.check(not chain_screen.side_root.visible, "chain selection has no action popup")
			for target in [1, seats]:
				await _click(_hero(target))
			_check_draft(session, [1, seats])
			var recast_button := _button_text(chain_screen.action_root, "重铸")
			ctx.check(recast_button != null and recast_button.visible, "recast remains in action bar")
			if recast_button != null:
				await _click(recast_button)
			ctx.eq(chain_screen.draft.get("action_kind", ""), "recast", "recast can be selected without targets")
			ctx.check(chain_screen.draft.get("targets", []).is_empty(), "recast clears previous selected pair")
			var pending: Dictionary = chain_screen.obs.pending_request
			ctx.check(session.preview_decision(str(pending.request_id), Codec.encode(pending, chain_screen._payload())).ok, "recast draft remains legal")
			await _click(_hero(1))
			_check_draft(session, [1])
			ctx.eq(Full.summaries(session), before, "portrait and recast draft cause no early rule input")
			# Leaving iron-chain selection must not keep a stale multi-target filter.
			await _click(_button_text(chain_screen.hand_root, chain_screen._card_text(F3.C_GUOHE).replace(" ", "\n\n")))
			await _click(_hero(3))
			ctx.eq(chain_screen.draft.get("targets", []), [3], "switch to a single-target card works")
			await _select_chain()
			await _click(_hero(1))
			await _click(_hero(seats))
			var seq: int = session.state.input_seq
			await _click(_button_text(chain_screen.action_root, UI.text("play")))
			ctx.eq(session.state.input_seq, seq + 1, "confirm submits one actual two-target use")
			_settle(session)
			chain_screen._refresh(true)
			var used: Array = session.journal.by_type(&"CARD_USED")
			ctx.eq(used[-1].targets, [1, seats], "settlement gets both designated targets")
			ctx.check(not chain_screen.own_root.get_node("Seat1").has_node("ChainOverlay"), "already chained self resets")
			ctx.check(chain_screen.table_root.get_node("Seat%d" % seats).has_node("ChainOverlay"), "second target gains chain")
			ctx.check(chain_screen.table_root.get_node("Seat2").has_node("ChainOverlay"), "unselected third target unchanged")
			chain_screen.model.close()
			chain_screen.queue_free()
			await process_frame
			ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file == null: ctx.record_harness_failure("evidence", "cannot save results")
	else:
		file.store_string(ctx.to_markdown("铁索连环一至两目标实际鼠标回归", "UI target selection", "run_chain_target_ui_tests.gd"))
		file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _hero(seat: int) -> Button:
	return (chain_screen.own_root if seat == 1 else chain_screen.table_root).get_node("Seat%d" % seat)

func _select_chain() -> void:
	var cancel := _button_text(chain_screen.action_root, UI.text("cancel"))
	if cancel != null and not cancel.disabled: await _click(cancel)
	await _click(_button_text(chain_screen.hand_root, chain_screen._card_text(F3.C_TIESUO).replace(" ", "\n\n")))
	ctx.eq(chain_screen.selected_card, F3.C_TIESUO, "mouse selects chain card")
	ctx.eq(chain_screen.selected_target, -1, "old single-target filter cleared")

func _check_draft(session: RefCounted, targets: Array) -> void:
	ctx.eq(chain_screen.draft.get("targets", []), targets, "clicks create the exact target set")
	ctx.eq(chain_screen.draft.get("card_id", -1), F3.C_TIESUO, "chain card stays selected")
	ctx.check(not _button_text(chain_screen.action_root, UI.text("play")).disabled, "one or two targets enable confirm")
	var request: Dictionary = chain_screen.obs.pending_request
	ctx.check(session.preview_decision(str(request.request_id), Codec.encode(request, chain_screen._payload())).ok, "mouse draft passes authoritative preview")

func _settle(session: RefCounted) -> void:
	for index in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("phase", "") == "PLAY": return
		ctx.check(F3.cards_request(session, request.seat_id, []).accepted, "pass nullify while settling chain")
