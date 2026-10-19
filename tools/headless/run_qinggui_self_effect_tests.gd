extends "res://tools/headless/run_fairy_tests.gd"
const Play = preload("res://src/rules/turns/play_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/QingguiSelfEffects"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("qinggui_self_effects")
	for card in [Fixture.C_TAO_HEART, Fixture.C_WUZHONG, Fixture.C_TAOYUAN, Fixture.C_WUGU]:
		_physical_self_card(card)
	for cost in [1, 2, 3]:
		_virtual_self_card(cost)
	_ai_first_round()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("清贵光环自身牌效回归", "首轮实体牌、仙灵视为牌与实际收益", "run_qinggui_self_effect_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _physical_self_card(card: int) -> void:
	ctx.begin_test("first-round physical self card " + str(card))
	var session := _isolated("bonus")
	session.state.frames.clear()
	session.state.story_runtime.round = 1
	for player in session.state.players.values(): player.health = 2
	ctx.check(Fixture.give(session, 1, [card]), "physical card in hand")
	session.state.turn.begin_turn(1, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": 1}
	session.kernel.push_frame(play)
	session.advance()
	var targets: Array = session.kernel.alive_ring_counter_clockwise(1) if card in [Fixture.C_TAOYUAN, Fixture.C_WUGU] else [1]
	ctx.check(Fixture.use_card(session, 1, card, targets).accepted, "standard play request accepts self card")
	for _i in range(300):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR": ctx.check(false, result.message); break
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION: break
		_answer(session, {"pass": true} if request.can_pass else {"card_ids": request.card_candidates.slice(0, request.min_count)} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
	ctx.check(session.state.pending_request != null and session.state.pending_request.kind == Enums.ChoiceKind.CHOOSE_ACTION, "settlement returns to play")
	ctx.eq(session.store.player(1).health, 3 if card in [Fixture.C_TAO_HEART, Fixture.C_TAOYUAN] else 2, "own healing resolves through aura")
	ctx.eq(session.kernel.hand_count(1), 3 if card == Fixture.C_WUZHONG else 2 if card == Fixture.C_WUGU else 1, "own card gain resolves through aura")
	ctx.eq(session.store.card(card).current_zone_id, Zones.DISCARD_PILE, "used physical card finishes in discard")
	ctx.eq(Fixture.actions(session, "fairy_effect_prevented").size(), 0, "self card produces no immunity log")
	ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "card"), "other character cards still blocked")
	ctx.check(session.kernel.fairy.protected(session.kernel, 1, 2, "skill"), "other character skills still blocked")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _ai_first_round() -> void:
	ctx.begin_test("AI uses first-round xianling draw instead of passing")
	var session := _isolated("bonus")
	session.state.frames.clear()
	session.state.story_runtime.round = 1
	# Only the draw skill is affordable; the held Qi is used at turn boundaries.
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
		ctx.eq(choice.get("payload", {}).get("action_kind", ""), "xianling_1", level + " values its own first-round draw")
	session.close()
	ctx.end_test()

func _virtual_self_card(cost: int) -> void:
	ctx.begin_test("first-round xianling cost " + str(cost))
	var session := _isolated("xianling", 1, {"cost": cost})
	session.state.story_runtime.round = 1
	session.store.player(1).hero_runtime.xianling_level = 2
	for player in session.state.players.values(): player.health = 2
	_drain(session)
	ctx.eq(session.store.player(1).hero_runtime.energy, 3 - cost, "energy paid once")
	ctx.eq(session.kernel.hand_count(1), 3 if cost == 1 else 2 if cost == 3 else 1, "virtual self card gain resolves")
	ctx.eq(session.store.player(1).health, 3 if cost == 2 else 2, "virtual self healing resolves")
	ctx.eq(session.store.player(1).hero_runtime.bonus.size(), 5 if cost > 1 else 0, "finish bonus includes own actual gain")
	ctx.eq(Fixture.actions(session, "fairy_effect_prevented").size(), 0, "own virtual card produces no immunity log")
	_snapshot(session)
	session.close()
	ctx.end_test()
