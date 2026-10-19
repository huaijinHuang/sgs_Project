extends "res://tools/headless/run_fairy_tests.gd"
const Play = preload("res://src/rules/turns/play_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/ZunyaSelfCards/Rules"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("zunya_self_card_effects")
	for card in [Fixture.C_TAO_HEART, Fixture.C_WUZHONG, Fixture.C_TAOYUAN, Fixture.C_WUGU]:
		_physical_card(card, 1)
	for card in [Fixture.C_TAOYUAN, Fixture.C_WUGU]:
		_physical_card(card, 2)
	_ai_self_draw()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("尊雅自身牌效回归", "实际发动尊雅后使用实体牌、他人群体牌保护与三档 AI 自用仙灵", "run_zunya_self_effect_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _physical_card(card: int, source: int) -> void:
	ctx.begin_test("protected target receives card %d from seat %d" % [card, source])
	var session := _isolated("bonus")
	session.state.frames.clear()
	_activate_zunya(session)
	for player in session.state.players.values(): player.health = 2
	ctx.check(Fixture.give(session, source, [card]), "physical card in source hand")
	session.state.turn.begin_turn(source, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": source}
	session.kernel.push_frame(play)
	session.advance()
	var targets: Array = session.kernel.alive_ring_counter_clockwise(source) if card in [Fixture.C_TAOYUAN, Fixture.C_WUGU] else [source]
	ctx.check(Fixture.use_card(session, source, card, targets).accepted, "standard play accepts physical card")
	for _i in range(300):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR": ctx.check(false, result.message); break
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION: break
		_answer(session, {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
	ctx.check(session.state.pending_request != null and session.state.pending_request.kind == Enums.ChoiceKind.CHOOSE_ACTION, "settlement returns to play")
	ctx.eq(session.store.player(1).health, 3 if source == 1 and card in [Fixture.C_TAO_HEART, Fixture.C_TAOYUAN] else 2, "only self-used healing reaches protected target")
	ctx.eq(session.kernel.hand_count(1), 3 if source == 1 and card == Fixture.C_WUZHONG else 2 if source == 1 and card == Fixture.C_WUGU else 1, "only self-used draw reaches protected target")
	ctx.eq(session.store.card(card).current_zone_id, Zones.DISCARD_PILE, "used card finishes in discard")
	var prevented: Array = Fixture.actions(session, "fairy_effect_prevented")
	ctx.eq(prevented.size(), 0 if source == 1 else 1, "immunity log distinguishes card source")
	if source != 1:
		ctx.eq(session.store.player(source).health, 3 if card == Fixture.C_TAOYUAN else 2, "other player's own effect still resolves")
	ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "card"), "other character cards stay blocked")
	ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "skill"), "other character skills stay blocked")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _ai_self_draw() -> void:
	ctx.begin_test("AI uses self draw during active zunya")
	var session := _isolated("bonus")
	session.state.frames.clear()
	_activate_zunya(session)
	session.store.player(1).hero_runtime.energy = 1
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	var observation := Observe.build(session.kernel, 1)
	for level in ["easy", "normal", "hard"]:
		var controller := AI.new()
		controller.configure(level)
		var choice: Dictionary = controller.choose(observation, observation.pending_request)
		ctx.check(choice.get("ok", false), level + " chooses a legal action")
		ctx.eq(choice.get("payload", {}).get("action_kind", ""), "xianling_1", level + " values protected self draw")
		ctx.check(not controller._is_target_card_protected(1, observation), level + " recognizes its own card source")
	session.close()
	ctx.end_test()
