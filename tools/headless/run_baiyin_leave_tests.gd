extends "res://tools/headless/run_fairy_tests.gd"
const Play = preload("res://src/rules/turns/play_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/BaiyinLeave"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("baiyin_equipment_leave")
	_trick(1, 2, 1, Fixture.C_GUOHE)
	_trick(1, 2, 2, Fixture.C_GUOHE)
	_trick(2, 3, 2, Fixture.C_GUOHE)
	_trick(1, 2, 1, Fixture.C_SHUNSHOU)
	_trick(2, 1, 2, Fixture.C_SHUNSHOU)
	_trick(1, 2, 2, Fixture.C_GUOHE, true)
	_trick(2, 1, 1, Fixture.C_GUOHE)
	_trick(1, 2, 2, Fixture.C_GUOHE, false, true)
	for owner in [1, 2]: _replacement(owner)
	for mode in ["discard", "transfer", "hand", "failed", "dead"]: _move_case(mode)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("白银狮子离场回血回归", "芳菲拆桥、顺手、换装与无效移动边界", "run_baiyin_leave_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _begin_play(session: RefCounted, seat: int, round_number: int) -> void:
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": round_number, "remaining": [1, 2, 3, 4, 5]}
	session.state.turn.begin_turn(seat, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var play := Play.new()
	play.local = {"seat_id": seat}
	session.kernel.push_frame(play)
	session.advance()

func _settle_play(session: RefCounted, nullify: bool = false) -> void:
	for _i in range(300):
		var result: RefCounted = session.advance()
		if result.status == &"ERROR": ctx.check(false, result.message); return
		var request: RefCounted = session.state.pending_request
		if request == null: continue
		if request.kind == Enums.ChoiceKind.CHOOSE_ACTION: return
		if str(request.context.get("reason", "")) in ["effect_dismantle_pick", "effect_snatch_pick"]:
			ctx.check(request.options.has("card:83"), "armor is a visible legal choice")
			_answer(session, {"option": "card:83"})
		elif nullify and request.card_candidates.has(Fixture.C_WUXIE_A):
			_answer(session, {"card_ids": [Fixture.C_WUXIE_A]})
		elif request.can_pass:
			_answer(session, {"pass": true} if request.kind == Enums.ChoiceKind.CHOOSE_CARDS else {"option": "pass"})
		else:
			ctx.check(false, "unexpected mandatory request: " + str(request.context)); return
	ctx.check(false, "settlement returns to play within bound")

func _trick(source: int, target: int, round_number: int, card: int, full_health: bool = false, nullify: bool = false) -> void:
	ctx.begin_test("trick %d source %d target %d round %d full %s nullify %s" % [card, source, target, round_number, full_health, nullify])
	var session := _session()
	ctx.check(Fixture.place_equipment(session, target, Fixture.C_EQ_BAIYIN).ok, "target wears lion")
	var owner: RefCounted = session.store.player(target)
	owner.health = owner.max_health if full_health else 1
	var before: int = owner.health
	ctx.check(Fixture.give(session, source, [card]), "actor holds trick")
	if nullify: ctx.check(Fixture.give(session, target, [Fixture.C_WUXIE_A]), "target can nullify")
	_begin_play(session, source, round_number)
	ctx.check(Fixture.use_card(session, source, card, [target]).accepted, "play accepts declared trick")
	_settle_play(session, nullify)
	var blocked := nullify or (target == 1 and round_number == 1)
	var destination: StringName = owner.equipment_zone_id if blocked else session.store.player(source).hand_zone_id if card == Fixture.C_SHUNSHOU else Zones.DISCARD_PILE
	ctx.eq(session.store.card(Fixture.C_EQ_BAIYIN).current_zone_id, destination, "armor reaches expected zone")
	ctx.eq(owner.health, before if blocked or full_health else before + 1, "original armor owner heals once after actual loss")
	var heals := Fixture.actions(session, "baiyinshizi_heal_on_leave")
	ctx.eq(heals.size(), 0 if blocked else 1, "one leave timing per successful equipment loss")
	if not heals.is_empty():
		ctx.eq(int(heals[0].seat_id), target, "healing belongs to former owner")
		ctx.eq(int(heals[0].amount), 0 if full_health else 1, "healing capped at max health")
	_snapshot(session)
	session.close()
	ctx.end_test()

func _replacement(owner: int) -> void:
	ctx.begin_test("played armor replaces lion exactly once for owner " + str(owner))
	var session := _session()
	ctx.check(Fixture.place_equipment(session, owner, Fixture.C_EQ_BAIYIN).ok, "wear lion")
	session.store.player(owner).health = 1
	ctx.check(Fixture.give(session, owner, [Fixture.C_EQ_BAGUA]), "hold replacement")
	_begin_play(session, owner, 1)
	ctx.check(Fixture.use_card(session, owner, Fixture.C_EQ_BAGUA, [owner]).accepted, "use replacement armor")
	_settle_play(session)
	ctx.eq(session.store.player(owner).health, 2, "replacement heals only one health")
	ctx.eq(Fixture.actions(session, "baiyinshizi_heal_on_leave").size(), 1, "replacement has exactly one leave callback")
	ctx.eq(session.store.card(Fixture.C_EQ_BAIYIN).current_zone_id, Zones.DISCARD_PILE, "old armor discarded")
	ctx.eq(session.store.card(Fixture.C_EQ_BAGUA).current_zone_id, session.store.player(owner).equipment_zone_id, "new armor installed")
	session.close()
	ctx.end_test()

func _move_case(mode: String) -> void:
	ctx.begin_test("zone move boundary " + mode)
	var session := _session()
	session.state.frames.clear()
	session.state.pending_request = null
	var owner: RefCounted = session.store.player(2)
	owner.health = 1
	if mode == "hand":
		ctx.check(Fixture.give(session, 2, [Fixture.C_EQ_BAIYIN]), "lion in hand")
	else:
		ctx.check(Fixture.place_equipment(session, 2, Fixture.C_EQ_BAIYIN).ok, "lion equipped")
	if mode == "dead": owner.alive = false; owner.health = 0
	var before: int = owner.health
	var source: StringName = owner.hand_zone_id if mode == "hand" else owner.equipment_zone_id
	var destination: StringName = session.store.player(3).equipment_zone_id if mode == "transfer" else Zones.DISCARD_PILE
	var ids: Array = [Fixture.C_EQ_BAIYIN, Fixture.C_SHA_BLACK] if mode == "failed" else [Fixture.C_EQ_BAIYIN]
	var move: RefCounted = session.zones.move_cards(session.kernel.make_move_request(source, destination, ids, &"baiyin_leave_regression", {"seat_id": 1}))
	ctx.eq(move.ok, mode != "failed", "invalid batch rejects atomically")
	var should_heal := mode in ["discard", "transfer"]
	ctx.eq(owner.health, before + 1 if should_heal else before, "only living equipped owner heals after successful loss")
	ctx.eq(Fixture.actions(session, "baiyinshizi_heal_on_leave").size(), 1 if should_heal else 0, "no phantom equipment leave")
	ctx.eq(session.store.card(Fixture.C_EQ_BAIYIN).current_zone_id, source if mode == "failed" else destination, "actual card zone matches move result")
	if mode == "transfer": ctx.eq(session.store.player(3).health, session.store.player(3).max_health, "new owner does not receive healing")
	session.close()
	ctx.end_test()
