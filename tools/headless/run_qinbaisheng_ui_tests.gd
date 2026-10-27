extends "res://tools/headless/run_longgong_ui_tests.gd"
const CleanupQin = preload("res://tools/headless/ui_audio_test_cleanup.gd")
const Play = preload("res://src/rules/turns/play_frame.gd")
const Use = preload("res://src/rules/settlement/card_use_frame.gd")
const Delayed = preload("res://src/rules/settlement/delayed_trick_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Qinbaisheng/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("qinbaisheng_actual_controls")
	await _qin_library()
	for seats in [5, 8]: await _qin_selection(seats)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		await _qin_selection(5)
		await _qin_controls()
		await _qin_delayed_response()
	ctx.begin_test("screen audio and model resources released")
	ctx.check(await CleanupQin.dispose_screen(self, screen), "cleanup")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("秦百胜控件交互验证", "合成鼠标事件点击真实控件；1440x900、1100x800；逐张展示虚拟杀", "run_qinbaisheng_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _tap(control: Control) -> void:
	if capture: await RenderingServer.frame_post_draw
	await super._tap(control)

func _qin_library() -> void:
	ctx.begin_test("Qinbaisheng appears independently in rank seven and shadow sect chapters")
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	library.testing.set_pressed_no_signal(false)
	library.state.test_only = false
	library._refresh()
	library.search.text = "秦百胜"
	library.search.text_changed.emit("秦百胜")
	for chapter in ["gusha_rank_seven", "gusha_shadow_sect"]:
		var index: int = library._chapter_ids.find(chapter)
		ctx.check(index > 0, "independent chapter option " + chapter)
		library.chapter_filter.select(index)
		library.chapter_filter.item_selected.emit(index)
		await process_frame
		ctx.eq(library.sections.get_child_count(), 2, "only selected chapter and grid")
		ctx.eq(library.sections.get_child(1).get_child_count(), 1, "one Qinbaisheng in selected chapter")
		await _capture("qinbaisheng_library_" + chapter)
		await _tap(library.sections.get_child(1).get_child(0))
		ctx.check(screen.modal_root.visible, "actual tile click")
		await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
		ctx.eq(screen.modal_content.get_node("DetailScroll/Body").get_child_count(), 6, "three skill names and descriptions")
		await _capture("qinbaisheng_skills_" + chapter)
		await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _qin_selection(seats: int) -> void:
	ctx.begin_test("actual selection and save/load " + str(seats))
	screen.model.dev_heroes_enabled = true
	ctx.check(_prepare_sampled_hero("qinbaisheng", seats, 20261013 + seats), "prepare")
	screen._show_page("select")
	await process_frame
	ctx.check(screen.hero_buttons.has("qinbaisheng"), "Qinbaisheng in five candidates")
	await _tap(screen.hero_buttons.qinbaisheng)
	ctx.eq(screen.model.selected_hero, "qinbaisheng", "physical hero selection")
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "enters table")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_id, &"qinbaisheng", "rule hero")
	ctx.eq(session.store.player(1).max_health, 4 if session.store.player(1).is_lord else 3, "3/3 base plus ordinary lord bonus")
	ctx.check(screen.model.save().get("ok", false), "save")
	var before := Full.summaries(session)
	ctx.check(screen.model.load_saved().get("ok", false), "load")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "same save")
	screen._refresh(true)
	await _capture("qinbaisheng_opening_%d_%dx%d" % [seats, root.size.x, root.size.y])
	ctx.end_test()

func _give_qin(session: RefCounted, definition: StringName) -> int:
	for id in session.zones.cards_in(session.kernel.zone_main_deck()):
		if session.store.card(id).definition_id != definition: continue
		ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 1, [id], &"qin_ui_fixture"), "give card")
		return int(id)
	ctx.check(false, "fixture missing " + str(definition))
	return -1

func _click_hand_qin(id: int) -> void:
	var button: Button
	for child in screen.hand_scroll.get_child(0).get_children():
		if child is Button and int(child.get_meta("card_id", -1)) == id: button = child; break
	ctx.check(button != null, "hand control exists")
	if button == null: return
	screen.hand_scroll.ensure_control_visible(button)
	await _tap(button)

func _qin_controls() -> void:
	ctx.begin_test("Hunya selection, Quanjian action/target/cost and five virtual displays %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	session.store.player(1).health = 3
	var target := -1
	for seat in session.state.alive_seat_id_list():
		if seat != 1 and not session.store.player(seat).hero_runtime.has("skills"): target = seat; break
	ctx.check(target > 0, "ordinary fixture target")
	if target < 0: ctx.end_test(); return
	session.store.player(target).health = 40
	session.store.player(target).max_health = 40
	for _i in range(5):
		var dodge := _give_qin(session, &"shan")
		ctx.check(session.kernel.fairy.move_to_hand(session.kernel, target, [dodge], &"qin_ui_fixture"), "opponent holds real Dodge")
	var first := _give_qin(session, &"shan")
	var second := _give_qin(session, &"shan")
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "qinbaisheng_hunya", "Hunya before actions")
	ctx.check(screen._request_hint(screen.obs.pending_request).contains("魂压"), "named Hunya prompt")
	await _click_hand_qin(first)
	await _click_hand_qin(second)
	ctx.eq(screen.draft.get("card_ids", []).size(), 2, "two real hand clicks")
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "discard confirmation enabled")
	await _capture("hunya_selected_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.store.player(1).hero_runtime.hunya_remaining, 2, "actual discard gives2")
	ctx.eq(session.store.card(first).current_zone_id, session.kernel.zone_discard_pile(), "first cost discarded")
	var button: Button
	for child in screen.own_root.get_node("SkillStrip").get_children():
		if child is Button and child.text.contains("拳剑"): button = child
	ctx.check(button != null, "limited action available")
	if button == null: ctx.end_test(); return
	await _tap(button)
	ctx.eq(screen.draft.get("action_kind", ""), "quanjian", "real skill button")
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "qinbaisheng_quanjian", "select target before HP cost")
	ctx.eq(session.store.player(1).health, 3, "target cancel remains safe")
	await _tap(screen.table_root.get_node("Seat%d" % target))
	ctx.eq(screen.draft.targets, [target], "actual target click")
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "one target confirms")
	await _capture("quanjian_target_%dx%d" % [root.size.x, root.size.y])
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	ctx.check(session.store.player(1).hero_runtime.quanjian_used, "limited flag committed")
	ctx.eq(session.store.player(1).health, 1, "actual cost to1")
	ctx.check(screen.model.save().get("ok", false), "save inside combo")
	var loaded: Dictionary = screen.model.load_saved()
	ctx.check(loaded.get("ok", false), "load inside combo: " + str(loaded))
	session = screen.model.runner.session
	var response_indices: Array = []
	for _i in range(200):
		if session.state.pending_request != null:
			if session.state.pending_request.kind_token() == "CHOOSE_ACTION": break
			var declared: int = session.kernel.journal.events.filter(func(e: Dictionary): return e.type == "CARD_RESPONDED" and e.get("skill_id", "") == "quanjian").size()
			response_indices.append(declared)
			ctx.check(declared > 2, "first two Slashes forbid response despite real Dodge in hand")
			ctx.eq(session.state.pending_request.context.get("reason", ""), "slash_target_response", "remaining Slashes resume Dodge response")
			ctx.check(not session.state.pending_request.card_candidates.is_empty(), "opponent can Dodge after Hunya expires")
			var seat: int = session.state.pending_request.seat_id
			var view := Observe.build(session.kernel, seat)
			var response: RefCounted = session.submit_decision(seat, Codec.encode(view.pending_request, {"pass": true}))
			ctx.check(response.accepted, "opponent pass response fixture: " + response.message)
			if not response.accepted: break
		var result: RefCounted = session.advance()
		ctx.check(result.status != &"ERROR", "combo advance")
	screen._refresh(true)
	ctx.eq(response_indices, [3, 4, 5], "only Slashes three through five open Dodge windows after save/load")
	ctx.eq(session.store.player(1).hero_runtime.hunya_remaining, 0, "first two virtual Slashes consume Hunya")
	ctx.eq(session.store.player(target).health, 25, "combo damage1+2+3+4+5")
	screen._sync_plays()
	var virtuals: Array = screen.play_queue.filter(func(item: Dictionary): return item.get("face", {}).get("virtual", false) and item.get("face", {}).get("definition_id", "") == "sha")
	ctx.eq(virtuals.size(), 5, "five queued virtual Slashes, no dedup by -1 ID")
	ctx.check(not screen.own_root.get_node("SkillStrip").get_children().any(func(child: Node): return child is Button and child.text.contains("拳剑")), "limited button unavailable")
	for i in range(virtuals.size()):
		screen._show_play(virtuals[i])
		await process_frame
		ctx.eq(screen.recent_cards[-1].face.definition_id, "sha", "central real panel")
		ctx.check(screen.recent_cards[-1].face.virtual, "virtual face")
		ctx.eq(screen.recent_cards[-1].seq, virtuals[i].seq, "independent central event")
		screen.position_recent_cards(false)
		await process_frame
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.recent_cards[-1].node.get_global_rect()), "central panel in viewport")
		await _capture("quanjian_slash_%d_%dx%d" % [i + 1, root.size.x, root.size.y])
	ctx.end_test()

func _qin_delayed_response() -> void:
	ctx.begin_test("Hunya delayed trick judgment permits actual Nullify controls %dx%d" % [root.size.x, root.size.y])
	var session := _isolate()
	session.state.turn.begin_turn(1, int(session.state.turn.turn_number) + 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	session.store.player(1).hero_runtime.hunya_remaining = 1
	var id := _give_qin(session, &"lebusishu")
	var nullify_id := _give_qin(session, &"wuxiekeji")
	var target := -1
	for seat in session.state.alive_seat_id_list():
		if seat != 1 and not session.store.player(seat).hero_runtime.has("skills"): target = seat; break
	ctx.check(target > 0, "ordinary delayed target")
	if target < 0: ctx.end_test(); return
	var use := Use.new()
	use.source_seat_id = 1
	use.target_seat_ids = [target]
	use.local = {"card_id": id}
	session.kernel.push_frame(use)
	for _i in range(50):
		if session.state.frames.is_empty(): break
		var result: RefCounted = session.kernel.step_once()
		ctx.check(result.status != &"ERROR", "place Hunya delayed fixture")
	ctx.eq(session.store.player(1).hero_runtime.hunya_remaining, 0, "delayed consumes Hunya")
	ctx.eq(session.store.card(id).current_zone_id, session.store.player(target).judgment_zone_id, "delayed placed")
	ctx.check(screen.model.save().get("ok", false), "save placed delayed")
	ctx.check(screen.model.load_saved().get("ok", false), "load placed delayed")
	session = _isolate()
	session.state.turn.begin_turn(target, int(session.state.turn.turn_number) + 1)
	session.state.turn.enter_phase(Enums.Phase.JUDGMENT, Enums.Phase.JUDGMENT)
	var delayed := Delayed.new()
	delayed.local = {"card_id": id, "judged_seat_id": target}
	session.kernel.push_frame(delayed)
	session.advance()
	screen._refresh(true)
	await process_frame
	ctx.eq(session.state.pending_request.context.reason, "nullify_window", "judgment Nullify window")
	ctx.eq(session.state.pending_request.seat_id, 1, "human can respond")
	ctx.check(screen.judgment_root.visible, "actual response panel visible")
	var yes: Button = screen.judgment_panel.get_node("Responses/Yes")
	ctx.check(not yes.disabled, "yes enabled with Nullify")
	await _capture("hunya_delayed_nullify_window_%dx%d" % [root.size.x, root.size.y])
	await _tap(yes)
	await _click_hand_qin(nullify_id)
	ctx.eq(screen.draft.get("card_ids", []), [nullify_id], "actual Nullify hand click")
	var confirm: Button = screen.judgment_panel.get_node("Responses/Use")
	ctx.check(not confirm.disabled, "actual Nullify use enabled")
	await _capture("hunya_delayed_nullify_selected_%dx%d" % [root.size.x, root.size.y])
	var accepted_before: int = session.kernel.accepted_inputs().size()
	await _tap(confirm)
	ctx.eq(session.kernel.accepted_inputs().size(), accepted_before + 1, "actual response accepted")
	session.advance()
	ctx.check(session.store.card(nullify_id).current_zone_id != session.store.player(1).hand_zone_id, "real response consumes Nullify")
	ctx.end_test()
