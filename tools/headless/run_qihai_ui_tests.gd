extends "res://tools/headless/run_qinbaisheng_ui_tests.gd"
const CleanupQ = preload("res://tools/headless/ui_audio_test_cleanup.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/Qihai/UI"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	screen.ui_audio.configure(false, 0)
	ctx.begin_suite("qihai_actual_controls")
	await _q_library()
	for seats in [5, 8]: await _q_selection(seats)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800), Vector2i(1280, 720)]:
		root.min_size = Vector2i.ZERO
		root.size = dimensions
		screen.mobile_layout = dimensions == Vector2i(1280, 720)
		await process_frame
		await _q_buttons_and_huang()
		await _q_area_controls()
		await _q_jueji_controls()
	ctx.begin_test("audio and model resources released")
	ctx.check(await CleanupQ.dispose_screen(self, screen), "cleanup")
	ctx.end_test()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("气海老祖真实控件验证", "合成鼠标点击真实按钮、手牌与目标；1440x900、1100x800、1280x720移动端界面配置", "run_qihai_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _q_library() -> void:
	ctx.begin_test("formal library three independent chapters, story and four skills")
	screen._show_page("pool")
	await process_frame
	var library: Control = screen.page_root.get_node("HeroLibrary")
	library.search.text = "气海老祖"
	library.search.text_changed.emit("气海老祖")
	for chapter in ["gusha_rank_eight", "gusha_pseudo_venerables", "gusha_fangyuan"]:
		var index: int = library._chapter_ids.find(chapter)
		ctx.check(index > 0, "chapter option")
		library.chapter_filter.select(index)
		library.chapter_filter.item_selected.emit(index)
		await process_frame
		ctx.eq(library.sections.get_child(1).get_child_count(), 1, "one matching hero")
		await _tap(library.sections.get_child(1).get_child(0))
		await _tap(screen.modal_content.get_node("DetailTabs/Tab_skills"))
		ctx.eq(screen.modal_content.get_node("DetailScroll/Body").get_child_count(), 8, "four names and four descriptions")
		await _capture("qihai_skills_" + chapter)
		await _tap(screen.dialog_box.get_node("Close"))
	ctx.end_test()

func _q_selection(seats: int) -> void:
	ctx.begin_test("random five selection and opening Hu save/load " + str(seats))
	ctx.check(_prepare_sampled_hero("qihai_laozu", seats, 20261024 + seats), "sample hero normally")
	screen._show_page("select")
	await process_frame
	ctx.eq(screen.hero_buttons.size(), 5, "exactly five choices")
	await _tap(screen.hero_buttons.qihai_laozu)
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "actual select enters game")
	var session: RefCounted = screen.model.runner.session
	ctx.eq(session.store.player(1).hero_id, &"qihai_laozu", "hero selected")
	ctx.eq(session.store.player(1).max_health, 6 if session.store.player(1).is_lord else 5, "base5 with normal lord bonus")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 1), seats, "actual opening Hu")
	ctx.check(screen.model.save().get("ok", false), "save")
	var before := Full.summaries(session)
	ctx.check(screen.model.load_saved().get("ok", false), "load")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "same rule/RNG/hidden Hu")
	screen._refresh(true)
	await _capture("qihai_opening_%d" % seats)
	ctx.end_test()

func _q_scene() -> RefCounted:
	ctx.check(screen.model.start(20261024, 5, "normal", [{"seat_id": 1, "hero_id": "qihai_laozu"}]), "fresh UI session")
	screen._show_page("table")
	var session := _isolate()
	for seat in session.state.seat_id_list():
		var ids: Array = session.zones.cards_in(session.store.player(seat).hand_zone_id)
		if not ids.is_empty(): session.zones.move_cards(session.kernel.make_move_request(session.store.player(seat).hand_zone_id, session.kernel.zone_discard_pile(), ids, &"fixture"))
		if seat != 1:
			session.store.player(seat).health = 20
			session.store.player(seat).max_health = 20
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	screen._layout()
	return session

func _q_fill(session: RefCounted, count: int, seat: int = 1) -> Array:
	var ids: Array = session.zones.cards_in(session.kernel.zone_main_deck()).slice(0, count)
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, seat, ids, &"qihai_ui_fixture"), "fill")
	return ids

func _q_play(session: RefCounted) -> void:
	var frame := Play.new()
	frame.local = {"seat_id": 1}
	session.kernel.push_frame(frame)
	session.advance()
	screen._refresh(true)
	await process_frame

func _q_activate(id: String) -> void:
	var button: Button = screen.own_root.get_node("SkillStrip/Skill_" + id)
	ctx.check(not button.disabled, "skill enabled " + id)
	await _tap(button)
	ctx.eq(screen.draft.get("action_kind", ""), id, "actual skill button chooses action")
	await _tap(screen.action_root.get_node("Confirm"))
	screen.model.runner.session.advance()
	screen._refresh(true)
	await process_frame

func _q_cost(ids: Array) -> void:
	for id in ids: await _click_hand_qin(int(id))
	ctx.eq(screen.draft.get("card_ids", []).size(), ids.size(), "actual hand selections")
	ctx.check(not screen.action_root.get_node("Confirm").disabled, "exact count ready")
	await _tap(screen.action_root.get_node("Confirm"))
	screen.model.runner.session.advance()
	screen._refresh(true)
	await process_frame

func _q_buttons_and_huang() -> void:
	ctx.begin_test("all three buttons, disabled costs, target/cost/boost and central virtual card " + str(root.size))
	var session := _q_scene()
	await _q_play(session)
	for id in ["qihai", "huang", "jueji"]:
		var button: Button = screen.own_root.get_node("SkillStrip/Skill_" + id)
		ctx.check(button.is_visible_in_tree(), "button visible")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(button.get_global_rect()), "button within screen")
		ctx.eq(button.disabled, id != "jueji", "unaffordable skills disabled")
	var ids := _q_fill(session, 10)
	# Rebuild the play request so that new hand costs are legal candidates.
	session.state.pending_request = null
	session.state.frames.clear()
	await _q_play(session)
	for id in ["qihai", "huang", "jueji"]: ctx.check(not screen.own_root.get_node("SkillStrip/Skill_" + id).disabled, "three usable buttons")
	await _capture("qihai_three_buttons_%dx%d" % [root.size.x, root.size.y])
	await _q_activate("huang")
	ctx.eq(session.state.pending_request.context.reason, "qihai_huang_target", "target request")
	await _tap(screen.table_root.get_node("Seat3"))
	await _tap(screen.action_root.get_node("Confirm"))
	session.advance()
	screen._refresh(true)
	ctx.eq(session.state.pending_request.context.reason, "qihai_huang_cost", "cost request")
	await _q_cost(ids.slice(0, 5))
	ctx.eq(session.state.pending_request.context.reason, "qihai_huang_boost", "optional extra cost")
	ctx.eq(screen.obs.pending_request.context.hu_count, 5, "projected Hu count for prompt")
	ctx.check(screen.model.save().get("ok", false), "save mid skill")
	ctx.check(screen.model.load_saved().get("ok", false), "load mid skill")
	session = screen.model.runner.session
	screen._refresh(true)
	await _capture("huang_boost_%dx%d" % [root.size.x, root.size.y])
	await _q_cost(ids.slice(5, 10))
	ctx.eq(session.store.player(3).health, 14, "actual6 damage")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 1), 5, "Hu retained")
	screen._sync_plays()
	var virtuals: Array = screen.play_queue.filter(func(item: Dictionary): return item.get("face", {}).get("virtual", false) and item.get("face", {}).get("definition_id", "") == "sha")
	ctx.check(not virtuals.is_empty(), "public virtual Slash queued")
	if not virtuals.is_empty():
		screen._show_play(virtuals[-1])
		await _capture("huang_virtual_slash_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()

func _q_area_controls() -> void:
	ctx.begin_test("Qihai button, missed-target cleanup and automatic face-down Hu gain " + str(root.size))
	var session := _q_scene()
	_q_fill(session, 1, 3)
	var dodges: Array = session.zones.cards_in(session.kernel.zone_main_deck()).filter(func(id: int): return session.store.card(id).definition_id == &"shan")
	var dodge := int(dodges[0])
	ctx.check(session.kernel.fairy.move_to_hand(session.kernel, 3, [dodge], &"fixture"), "opponent Dodge fixture")
	var ids := _q_fill(session, 5)
	await _q_play(session)
	await _q_activate("qihai")
	ctx.eq(session.state.pending_request.context.reason, "qihai_cost", "Qihai cost")
	await _q_cost(ids)
	for _i in range(300):
		if session.state.pending_request != null:
			if session.state.pending_request.kind_token() == "CHOOSE_ACTION": break
			var request: RefCounted = session.state.pending_request
			ctx.check(request.context.get("reason", "") != "qihai_gain_hu", "no optional Hu prompt")
			if request.context.get("reason", "") == "qihai_clear":
				ctx.eq(request.context.target_seat_id, 3, "undamaged target")
				screen._refresh(true)
				ctx.check(screen._request_hint(screen.obs.pending_request).contains("%d号位" % session.kernel.seat_number(3)), "prompt uses displayed seat number")
				await _capture("qihai_clear_%dx%d" % [root.size.x, root.size.y])
				await _click_option("弃置全部手牌和装备")
				session.advance()
				continue
			var view := Observe.build(session.kernel, request.seat_id)
			var payload := {"card_ids": [dodge]} if request.seat_id == 3 and request.context.get("need", "") == "shan" else {"pass": true}
			ctx.check(session.submit_decision(request.seat_id, Codec.encode(view.pending_request, payload)).accepted, "opponent response fixture")
		session.advance()
	ctx.eq(session.state.pending_request.kind_token(), "CHOOSE_ACTION", "returns directly to play actions")
	screen._refresh(true)
	await _capture("qihai_automatic_hu_%dx%d" % [root.size.x, root.size.y])
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 1), 6, "automatically gains one Hu without an option")
	for seat in [2, 4, 5]: ctx.eq(session.store.player(seat).health, 19, "other seats hit")
	ctx.eq(session.store.player(3).health, 20, "Dodge target unharmed")
	ctx.eq(session.kernel.hand_count(3), 0, "real cleanup choice discards remaining hand")
	ctx.check(screen.own_root.get_node("Seat1/SeatState").text.contains("乎 6"), "own public counter updates")
	ctx.end_test()

func _q_jueji_controls() -> void:
	ctx.begin_test("Jueji button explicit cancel then forced death " + str(root.size))
	var session := _q_scene()
	await _q_play(session)
	await _q_activate("jueji")
	ctx.eq(session.state.pending_request.context.reason, "qihai_jueji", "explicit dangerous confirmation")
	ctx.check(screen._request_hint(screen.obs.pending_request).contains("若对局仍未结束，你强制阵亡"), "conditional forced death visible")
	await _tap(screen.action_root.get_node("Pass"))
	session.advance()
	screen._refresh(true)
	ctx.check(not session.store.player(1).hero_runtime.jueji_used, "cancel preserves limited")
	await _q_activate("jueji")
	await _capture("jueji_confirm_%dx%d" % [root.size.x, root.size.y])
	await _click_option("发动绝计")
	for _i in range(200):
		if not session.store.player(1).alive or session.kernel.is_finished_session(): break
		session.advance()
	screen._refresh(true)
	ctx.check(not session.store.player(1).alive, "actual direct death")
	ctx.eq(session.kernel.qihai.hu_count(session.kernel, 1), 0, "all Hu gone")
	ctx.check(session.store.player(1).hero_runtime.jueji_used, "limited used")
	ctx.check(screen.own_root.get_node("SkillStrip/Skill_jueji").disabled, "limited button remains visible disabled")
	await _capture("jueji_after_%dx%d" % [root.size.x, root.size.y])
	ctx.end_test()
