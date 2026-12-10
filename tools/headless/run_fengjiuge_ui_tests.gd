extends "res://tools/headless/run_fairy_ui_tests.gd"

const AudioCleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")
const PhaseFrame = preload("res://src/rules/turns/phase_frame.gd")


func _run() -> void:
	output = "res://.local/Fengjiuge/UI"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.dev_heroes_enabled = false
	screen.model.set_fangfei_skin("", false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("fengjiuge_ui")
	await _selection_and_marks()
	await _skinned_teammate()
	await _unmarked_view()
	await _restricted_identity_draft()
	await _identity_badge_switches()
	ctx.begin_test("release UI and session")
	ctx.check(await AudioCleanup.dispose_screen(self, screen), "clean up")
	ctx.end_test()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)


func _selection_and_marks() -> void:
	ctx.begin_test("draft Fengjiuge, mark on an actual teammate, and restore an earlier save")
	var prepared := _prepare_sampled_hero("fengjiuge", 4, 702)
	ctx.check(prepared, "Fengjiuge appears among the five candidates")
	if not prepared:
		ctx.end_test()
		return
	screen._show_page("select")
	await process_frame
	await _tap(screen.hero_buttons.fengjiuge)
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "enter the match from the hero picker")
	if screen.model.runner == null:
		ctx.end_test()
		return
	var session: RefCounted = screen.model.runner.session
	var owner: int = screen.model.player_seat
	var runtime: Dictionary = session.store.player(owner).hero_runtime
	ctx.check(not runtime.has("energy") and not runtime.has("xianling_level"), "Fengjiuge has no fairy resources")
	_verify_fengjiuge_strip()
	var marked: Array = session.state.players.values().filter(
		func(player: RefCounted): return int(player.hero_runtime.get("tianming", 0)) > 0)
	ctx.eq(marked.size(), 1, "exactly one marked character")
	if marked.is_empty():
		ctx.end_test()
		return
	var marked_seat: int = marked[0].seat_id
	ctx.check(marked_seat != owner and session.kernel.rules_query().same_camp(marked_seat, owner), "teammate received Tianming")
	for dimensions in [Vector2i(1440, 900), Vector2i(1280, 720)]:
		screen.mobile_layout = dimensions.x == 1280
		root.size = dimensions
		await process_frame
		screen._layout()
		screen._refresh(true)
		await process_frame
		_verify_badge(marked_seat, 1)
		_verify_fengjiuge_strip()
	# Older sessions initialized unused fields. A loaded match still renders only real skills.
	runtime.merge({"energy": 0, "energy_max": 0, "xianling_level": 1})
	ctx.check(screen.model.save().get("ok", false), "save old runtime shape")
	ctx.check(screen.model.load_saved().get("ok", false), "restore old runtime shape")
	screen._refresh(true)
	await process_frame
	_verify_fengjiuge_strip()
	_verify_badge(marked_seat, 1)
	session = screen.model.runner.session
	runtime = session.store.player(owner).hero_runtime
	session.kernel.fengjiuge.set_mark(session.kernel, marked_seat, "tianming", 2)
	screen._refresh(true)
	await process_frame
	_verify_badge(marked_seat, 2)
	session.kernel.fengjiuge.set_mark(session.kernel, marked_seat, "tianming", 0)
	screen._refresh(true)
	await process_frame
	var badge: Label = screen.table_root.get_node("Seat%d/TianmingMark" % marked_seat)
	ctx.check(not badge.is_visible_in_tree(), "removed Tianming hides its badge")
	session.kernel.fengjiuge.add_charge(session.kernel, owner, 3)
	screen._refresh(true)
	await process_frame
	var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
	var own_card: Button = screen.own_root.get_node("Seat%d" % owner)
	ctx.check(strip.get_children().any(func(node: Node): return node is Label and node.text == "蓄力 3/3"), "full 3/3 charge updates in strip")
	ctx.eq(own_card.get_node("SeatState").text, "命歌1级 · 蓄力3/3", "full 3/3 charge updates on seat card")
	await _show_xunji(session, owner, 1)
	await _confirm_xunji(["升级命歌", "消耗蓄力提升上限"], "消耗蓄力提升上限")
	screen._refresh(true)
	await process_frame
	ctx.check(strip.get_children().any(func(node: Node): return node is Label and node.text == "蓄力 0/4"), "expanded 0/4 cap updates in strip")
	ctx.eq(own_card.get_node("SeatState").text, "命歌1级 · 蓄力0/4", "expanded 0/4 cap updates on seat card")
	session.kernel.fengjiuge.add_charge(session.kernel, owner, 4)
	await _show_xunji(session, owner, 2)
	await _confirm_xunji(["升级命歌", "消耗蓄力提升上限"], "升级命歌")
	screen._refresh(true)
	await process_frame
	ctx.check(strip.get_children().any(func(node: Node): return node is Label and node.text == "命歌 2级"), "level 2 displayed in strip")
	ctx.check(strip.get_children().any(func(node: Node): return node is Label and node.text == "蓄力 1/4"), "level 2 remaining charge and cap 4 displayed")
	ctx.eq(own_card.get_node("SeatState").text, "命歌2级 · 蓄力1/4", "level 2 charge and cap displayed on seat card")
	session.kernel.fengjiuge.add_charge(session.kernel, owner, 3)
	await _show_xunji(session, owner, 3)
	ctx.eq(runtime.get("xunji_charge"), 4, "expansion waits for a click even with one option")
	await _confirm_xunji(["消耗蓄力提升上限"])
	ctx.eq([runtime.get("xunji_charge"), runtime.get("xunji_charge_max")], [0, 5], "confirmation spends charges and expands to 5")
	session.kernel.fengjiuge.add_charge(session.kernel, owner, 5)
	await _show_xunji(session, owner, 4)
	ctx.eq(runtime.get("mingge_level"), 2, "upgrade waits for a click even with one option")
	await _confirm_xunji(["升级命歌"])
	screen._refresh(true)
	await process_frame
	ctx.check(strip.get_children().any(func(node: Node): return node is Label and node.text == "命歌 3级"), "level 3 displayed in strip")
	ctx.check(not strip.get_children().any(func(node: Node): return node is Label and node.text.contains("蓄力")), "level 3 hides charge counter")
	ctx.eq(own_card.get_node("SeatState").text, "命歌 3级 · 命运", "level 3 seat state shows Mingyun")
	ctx.end_test()


func _show_xunji(session: RefCounted, owner: int, turn_number: int) -> void:
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.turn.begin_turn(owner, turn_number)
	session.state.turn.enter_phase(Enums.Phase.PREPARE, 0)
	var prepare := PhaseFrame.new()
	prepare.local = {"seat_id": owner, "phase": Enums.Phase.PREPARE}
	session.kernel.push_frame(prepare)
	session.advance()
	screen._refresh(true)
	await process_frame


func _confirm_xunji(labels: Array, selection: String = "") -> void:
	var request: Dictionary = screen.obs.get("pending_request", {})
	ctx.eq(request.get("context", {}).get("reason"), "xunji", "Xunji opens in the actual table UI")
	var confirm: Button = screen.action_root.get_node("Confirm")
	var pass_button: Button = screen.action_root.get_node("Pass")
	ctx.check(pass_button.disabled and not pass_button.is_visible_in_tree(), "mandatory Xunji has no Pass control")
	ctx.eq(confirm.disabled, labels.size() > 1, "a lone effect is selected while two effects require a choice")
	if screen.choice_scroll == null:
		ctx.check(false, "Xunji options are visible")
		return
	var buttons: Array = screen.choice_scroll.get_child(0).get_children().filter(func(node: Node): return node is Button)
	ctx.eq(buttons.map(func(button: Button): return button.text.trim_prefix("✓ ")), labels, "only available effects are displayed")
	if selection != "":
		for button in buttons:
			if button.text == selection:
				await _tap(button)
				break
	ctx.check(not confirm.disabled, "confirmation is enabled")
	await _tap(confirm)
	var session: RefCounted = screen.model.runner.session
	ctx.check(session.state.pending_request == null, "table accepts confirmation: " + screen.model.message)
	# The test pauses the regular frame loop. Allow the accepted skill frame to settle.
	ctx.check(session.kernel.step_once().status != &"ERROR", "accepted Xunji resolves")


func _skinned_teammate() -> void:
	ctx.begin_test("Fangfei's portrait skin keeps the Tianming badge separate from status text")
	screen.mobile_layout = false
	root.size = Vector2i(1440, 900)
	screen.model.set_fangfei_skin("real", false)
	var started: bool = screen.model.start(702, 4, "normal",
		[{"seat_id": 1, "hero_id": "fengjiuge"}, {"seat_id": 2, "hero_id": "fangfei_xianzi"}], 2)
	ctx.check(started, "start with both heroes")
	if started:
		screen._show_page("table")
		screen._refresh(true)
		await process_frame
		_verify_badge(2, 1, screen.own_root)
		ctx.check(_grant_in_battle_log(), "the holder can see the grant in the battle log")
		ctx.check(screen.own_root.get_node("Seat2/HeroSkin").is_visible_in_tree(), "skin is rendered")
		var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
		var fairy_status: bool = strip.get_children().any(func(node: Node):
			return node is Label and node.text.contains("仙气") and node.text.contains("仙灵"))
		ctx.check(fairy_status, "real Fairy resources still display")
	ctx.end_test()


func _unmarked_view() -> void:
	ctx.begin_test("unmarked seat sees no Tianming badge, tooltip or battle log entry")
	var started: bool = screen.model.start(702, 4, "normal",
		[{"seat_id": 1, "hero_id": "fengjiuge"}, {"seat_id": 2, "hero_id": "fangfei_xianzi"}], 3)
	ctx.check(started, "enter the same match from an unmarked seat")
	if started:
		screen._show_page("table")
		await process_frame
		var card: Button = screen.table_root.get_node("Seat2")
		ctx.check(card.get_node_or_null("TianmingMark") == null, "holder's badge is absent")
		ctx.check(not card.tooltip_text.contains("天命"), "holder's tooltip omits the mark")
		ctx.check(not _grant_in_battle_log(), "battle log omits the private opening grant")
	ctx.end_test()


func _grant_in_battle_log() -> bool:
	return screen.model.events.any(func(event: Dictionary): return screen._event_line(event).contains("获得【天命】标记"))


func _verify_badge(seat: int, count: int, parent: Control = null) -> void:
	if parent == null: parent = screen.table_root
	var card: Button = parent.get_node("Seat%d" % seat)
	var badge: Label = card.get_node_or_null("TianmingMark")
	ctx.check(badge != null and badge.is_visible_in_tree(), "Tianming has its own visible label")
	if badge == null:
		return
	ctx.eq(badge.text, "天命 ×%d" % count, "marker count")
	var rect := badge.get_global_rect()
	ctx.check(card.get_global_rect().encloses(rect), "marker stays inside its hero card")
	ctx.check(not rect.intersects(card.get_node("SeatState").get_global_rect()), "marker avoids the seat status")
	var equipment: Control = card.get_node("Equipment")
	if equipment.is_visible_in_tree():
		ctx.check(not rect.intersects(equipment.get_global_rect()), "marker avoids the equipment area")


func _verify_fengjiuge_strip() -> void:
	var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
	var labels: Array = strip.get_children().filter(func(node: Node): return node is Label)
	ctx.check(labels.any(func(label: Label): return label.text == "命歌 1级"), "initial Mingge level displayed")
	ctx.check(labels.any(func(label: Label): return label.text == "蓄力 0/3"), "initial Xunji charge count displayed")
	ctx.check(not labels.any(func(label: Label): return label.text.contains("仙气") or label.text.contains("仙灵")),
		"Fengjiuge strip has no unrelated Fairy resources")


func _restricted_identity_draft() -> void:
	for scenario in [[5, false, "lord"], [8, false, "lord"], [3, false, "landlord"], [3, true, "landlord"]]:
		var seats: int = scenario[0]
		var contract: bool = scenario[1]
		var identity: String = scenario[2]
		ctx.begin_test("restrict Fengjiuge for %s in %s" % [identity, screen.Modes.default_mode_id(seats, contract)])
		var seed := -1
		var sampled: Array = []
		for candidate_seed in range(256):
			sampled = SelectionPool.shuffled(candidate_seed, true, false)
			if sampled[0].hero_id != "fengjiuge":
				continue
			if screen.model.prepare(candidate_seed, seats, "normal", 1, contract) and screen.model.opening.identity == identity:
				seed = candidate_seed
				break
		ctx.check(seed >= 0, "found seed with Fengjiuge first in the unfiltered pool")
		if seed < 0:
			ctx.end_test()
			continue
		screen.setup_seats = seats
		screen._show_page("select")
		await process_frame
		ctx.eq(screen.hero_buttons.size(), 5, "restricted seat still gets five tiles")
		ctx.check(not screen.hero_buttons.has("fengjiuge"), "no Fengjiuge tile for the restricted seat")
		ctx.eq(screen.model.candidates, sampled.slice(1, 6), "skip Fengjiuge and fill from the same shuffle")
		ctx.check(not screen.model.choose_hero("fengjiuge"), "restricted seat cannot select Fengjiuge")

		ctx.check(screen.model.prepare(seed, seats, "normal", 2, contract), "same seed with a human on another seat")
		screen._show_page("select")
		await process_frame
		ctx.check(screen.hero_buttons.has("fengjiuge"), "other seat still has the Fengjiuge tile")
		await _tap(screen.hero_buttons[sampled[1].hero_id])
		if contract:
			var skill_button: Control = screen.contract_panel.find_child("Skill_" + screen.model.skill_candidates[0].skill_id, true, false)
			await _tap(skill_button)
		await _tap(screen.confirm_hero_button)
		ctx.eq(screen.page, "table", "other seat can confirm and start")
		if screen.page == "table":
			var bot: RefCounted = screen.model.runner.session.store.player(1)
			ctx.eq(str(bot.identity_id), identity, "bot has the restricted starting identity")
			ctx.check(bot.hero_id != &"fengjiuge", "automatic pick skips Fengjiuge for the restricted seat")
		ctx.end_test()


func _identity_badge_switches() -> void:
	ctx.begin_test("the player's identity badge reflects Mingge conversion")
	screen.mobile_layout = false
	root.size = Vector2i(1440, 900)
	for scenario in [[5, 702, "rebel", "反贼", "忠臣"], [5, 702, "spy", "内奸", "反贼"],
			[4, 702, "team_a", "龙", "虎"], [3, 67, "farmer", "农民", "地主"]]:
		var seats: int = scenario[0]
		var seed: int = scenario[1]
		var chosen_seat := -1
		for candidate_seed in range(seed, seed + 40):
			for seat in range(1, seats + 1):
				if not screen.model.prepare(candidate_seed, seats, "normal", seat):
					continue
				var has_fengjiuge: bool = screen.model.candidates.any(func(hero: Dictionary): return hero.hero_id == "fengjiuge")
				if screen.model.opening.identity == scenario[2] and has_fengjiuge:
					chosen_seat = seat
					break
			if chosen_seat > 0:
				break
		ctx.check(chosen_seat > 0, "candidate available to the specified starting role")
		if chosen_seat < 0:
			continue
		screen.setup_seats = seats
		screen._show_page("select")
		await process_frame
		await _tap(screen.hero_buttons.fengjiuge)
		await _tap(screen.confirm_hero_button)
		ctx.eq(screen.page, "table", "real draft enters the match")
		var hero_card: Button = screen.own_root.get_node("Seat%d" % chosen_seat)
		ctx.eq(hero_card.get_node("Identity").text, scenario[3], "old badge before Mingge")
		var host: RefCounted = screen.model.runner.session.kernel
		if scenario[2] == "spy":
			var marked: Array = host.state.players.values().filter(
				func(player: RefCounted): return int(player.hero_runtime.get("tianming", 0)) > 0)
			ctx.eq(marked.size(), 1, "drafting Fengjiuge as the spy marks one player at match start")
			if marked.size() == 1:
				_verify_badge(marked[0].seat_id, 1)
		host.fengjiuge.advance(host, chosen_seat, 3)
		screen._refresh(true)
		await process_frame
		ctx.eq(hero_card.get_node("Identity").text, scenario[4], "new badge after Mingge")
	ctx.end_test()
