extends RefCounted
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Player = preload("res://src/presentation/controllers/player_controller.gd")
const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")

func _observation_2v2(observer_seat: int = 1) -> Dictionary:
	return {
		"ok": true,
		"mode_id": "team_2v2",
		"observer_seat_id": observer_seat,
		"round": 1,
		"turn_number": 1,
		"phase_index": 3,
		"turn_seat_id": observer_seat,
		"own_hand_card_ids": [101, 102, 103],
		"own_hand": [
			{"card_id": 101, "definition_id": "sha", "suit": "spade", "rank": 7},
			{"card_id": 102, "definition_id": "tao", "suit": "heart", "rank": 9},
			{"card_id": 103, "definition_id": "shan", "suit": "diamond", "rank": 2}
		],
		"processing": [],
		"public_events": [],
		"players": [
			{"seat_id": 1, "camp_id": "camp_team_a", "identity_id": "team_a", "health": 4, "max_health": 4, "alive": true, "hand_count": 3, "equipment": [], "judgment": [], "flags": []},
			{"seat_id": 2, "camp_id": "camp_team_b", "identity_id": "team_b", "health": 4, "max_health": 4, "alive": true, "hand_count": 3, "equipment": [], "judgment": [], "flags": []},
			{"seat_id": 3, "camp_id": "camp_team_b", "identity_id": "team_b", "health": 4, "max_health": 4, "alive": true, "hand_count": 3, "equipment": [], "judgment": [], "flags": []},
			{"seat_id": 4, "camp_id": "camp_team_a", "identity_id": "team_a", "health": 4, "max_health": 4, "alive": true, "hand_count": 3, "equipment": [], "judgment": [], "flags": []}
		]
	}

func _request(kind: String) -> Dictionary:
	return {
		"kind_token": kind,
		"candidates_visible": true,
		"session_id": "test_2v2_ai_session",
		"seq": 1,
		"context": {}
	}

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_team_2v2_ai")

	ctx.begin_test("ai whitelists team_2v2 mode and rejects invalid mode")
	var ai := AI.new()
	ai.configure("hard")
	var obs := _observation_2v2(1)
	var req := _request("CHOOSE_ACTION")
	req.actions = [{"name": "pass"}]
	var res := ai.choose(obs, req)
	ctx.check(res.get("ok", false), "team_2v2 accepted")
	ctx.eq(res.payload.action_kind, "pass", "action chosen")

	obs.mode_id = "invalid_mode_xyz"
	var invalid_res := ai.choose(obs, req)
	ctx.check(not invalid_res.get("ok", false), "invalid mode rejected")
	ctx.eq(invalid_res.get("error", ""), "UNSUPPORTED_AI_MODE", "proper error returned")
	ctx.end_test()

	ctx.begin_test("zero-privilege hidden invariance: hidden variables do not alter decision")
	var obs1 := _observation_2v2(1)
	var obs2 := _observation_2v2(1)
	# Perturb hidden information: draw pile count and deck order
	obs1["main_deck_count"] = 50
	obs2["main_deck_count"] = 10
	obs1["discard_pile_count"] = 5
	obs2["discard_pile_count"] = 25
	var req_inv := _request("CHOOSE_ACTION")
	req_inv.actions = [
		{"name": "use_card", "card_id": 101, "definition_id": "sha", "targets": [2]},
		{"name": "use_card", "card_id": 101, "definition_id": "sha", "targets": [3]},
		{"name": "pass"}
	]
	var ai1 := AI.new()
	ai1.configure("hard")
	var ai2 := AI.new()
	ai2.configure("hard")
	var c1 := ai1.choose(obs1, req_inv)
	var c2 := ai2.choose(obs2, req_inv)
	ctx.eq(c1.payload.action_kind, c2.payload.action_kind, "same action kind")
	ctx.eq(c1.payload.targets, c2.payload.targets, "same targets regardless of hidden state")
	ctx.end_test()

	ctx.begin_test("friendly fire prevention: seat 1 never attacks teammate seat 4")
	var obs_ff := _observation_2v2(1)
	var req_ff := _request("CHOOSE_ACTION")
	req_ff.actions = [
		{"name": "use_card", "card_id": 101, "definition_id": "sha", "targets": [4]},
		{"name": "pass"}
	]
	for level in ["easy", "normal", "hard"]:
		var ai_ff := AI.new()
		ai_ff.configure(level)
		var decision := ai_ff.choose(obs_ff, req_ff)
		ctx.eq(decision.payload.action_kind, "pass", "excluded teammate attack under " + level)
	ctx.end_test()

	ctx.begin_test("focus fire priority: attacks prefer lower-HP enemy")
	var obs_focus := _observation_2v2(1)
	obs_focus.players[1]["health"] = 4 # Seat 2 (enemy) high HP
	obs_focus.players[2]["health"] = 1 # Seat 3 (enemy) low HP
	var req_focus := _request("CHOOSE_ACTION")
	req_focus.actions = [
		{"name": "use_card", "card_id": 101, "definition_id": "sha", "targets": [2]},
		{"name": "use_card", "card_id": 101, "definition_id": "sha", "targets": [3]},
		{"name": "pass"}
	]
	for level in ["normal", "hard"]:
		var ai_focus := AI.new()
		ai_focus.configure(level)
		var choice := ai_focus.choose(obs_focus, req_focus)
		ctx.eq(choice.payload.targets, [3], "focus fire on low HP enemy (seat 3) under " + level)
	ctx.end_test()

	ctx.begin_test("peach rescue dying: 100% saves teammate and self, never saves enemy")
	var obs_peach := _observation_2v2(1)
	var req_teammate := _request("CHOOSE_CARDS")
	req_teammate.merge({
		"card_candidates": [102],
		"min_count": 0,
		"max_count": 1,
		"can_pass": true,
		"context": {"reason": "rescue_dying", "dying_seat_id": 4} # Teammate
	}, true)
	var req_enemy := _request("CHOOSE_CARDS")
	req_enemy.merge({
		"card_candidates": [102],
		"min_count": 0,
		"max_count": 1,
		"can_pass": true,
		"context": {"reason": "rescue_dying", "dying_seat_id": 2} # Enemy
	}, true)
	var req_self := _request("CHOOSE_CARDS")
	req_self.merge({
		"card_candidates": [102],
		"min_count": 0,
		"max_count": 1,
		"can_pass": true,
		"context": {"reason": "rescue_dying", "dying_seat_id": 1} # Self
	}, true)

	for level in ["easy", "normal", "hard"]:
		var ai_p := AI.new()
		ai_p.configure(level)
		var choice_tm := ai_p.choose(obs_peach, req_teammate)
		ctx.eq(choice_tm.payload.card_ids, [102], "saves teammate under " + level)

		var choice_en := ai_p.choose(obs_peach, req_enemy)
		ctx.check(choice_en.payload.get("pass", false), "passes on enemy under " + level)

		var choice_sl := ai_p.choose(obs_peach, req_self)
		ctx.eq(choice_sl.payload.card_ids, [102], "saves self under " + level)
	ctx.end_test()

	ctx.begin_test("aoe caution: nanmanruqin vetoed unless teammate has tengjia")
	var obs_aoe := _observation_2v2(1)
	obs_aoe.own_hand.append({"card_id": 104, "definition_id": "nanmanruqin"})
	obs_aoe.own_hand_card_ids.append(104)
	var req_aoe := _request("CHOOSE_ACTION")
	req_aoe.actions = [
		{"name": "use_card", "card_id": 104, "definition_id": "nanmanruqin", "targets": []},
		{"name": "pass"}
	]

	# Teammate has no armor: AOE harms friend
	var ai_aoe := AI.new()
	ai_aoe.configure("hard")
	var choice_unsafe := ai_aoe.choose(obs_aoe, req_aoe)
	ctx.eq(choice_unsafe.payload.action_kind, "pass", "vetoes nanman when teammate vulnerable")

	# Teammate equips Tengjia: immune to nanman
	obs_aoe.players[3]["equipment"] = [{"card_id": 201, "definition_id": "tengjia"}]
	var choice_safe := ai_aoe.choose(obs_aoe, req_aoe)
	ctx.eq(choice_safe.payload.action_kind, "use_card", "allows nanman when teammate has tengjia")
	ctx.eq(choice_safe.payload.card_id, 104, "nanman card chosen")
	ctx.end_test()

	ctx.begin_test("delayed trick suppression: lebusishu prefers immediately next-acting enemy")
	var obs_le := _observation_2v2(1)
	obs_le.seat_order = [1, 4, 3, 2]
	obs_le.own_hand.append({"card_id": 105, "definition_id": "lebusishu"})
	obs_le.own_hand_card_ids.append(105)
	# The next seat is an ally; seat 3 is the next enemy in this projection.
	var req_le := _request("CHOOSE_ACTION")
	req_le.actions = [
		{"name": "use_card", "card_id": 105, "definition_id": "lebusishu", "targets": [2]},
		{"name": "use_card", "card_id": 105, "definition_id": "lebusishu", "targets": [3]},
		{"name": "pass"}
	]
	var ai_le := AI.new()
	ai_le.configure("hard")
	var choice_le := ai_le.choose(obs_le, req_le)
	ctx.eq(choice_le.payload.targets, [3], "lebusishu suppresses the next enemy in actual turn order")
	ctx.end_test()

	ctx.begin_test("2v2 bot 4-player full session simulation")
	var runner := Runner.new()
	runner.writer = Compact.new()
	var session := Session.new()
	var heroes: Array = []
	for seat in range(1, 5):
		heroes.append({"seat_id": seat, "hero_id": "test_hero_%d" % seat, "label": "测试武将%d" % seat, "max_health": 4})
	var created: bool = session.create_default_test_f2_session(42, 4, StringName("team_2v2"), {"test_heroes": heroes})
	ctx.check(created, "2v2 session created successfully")
	for seat in session.state.seat_id_list():
		var bot := AI.new()
		bot.configure("hard")
		runner.registry.register(int(seat), bot)
	runner.attach(session)

	var step_count := 0
	for _step in range(120):
		var tick_result := runner.tick()
		step_count += 1
		var status: String = tick_result.get("status", "")
		if status == "GAME_OVER":
			break
		ctx.check(status in ["ACCEPTED", "NEED_INPUT", "GAME_OVER", "NO_REQUEST"], "step %d tick valid: %s" % [step_count, status])

	ctx.check(step_count > 10, "simulated multiple valid game steps without deadlock: %d" % step_count)
	runner.close()
	ctx.end_test()

	ctx.begin_test("2v2 ui session lifecycle: prepare, choose_hero, confirm_hero, start table")
	var ui_model: RefCounted = load("res://src/presentation/ui/ui_session.gd").new()
	var prep_ok: bool = ui_model.prepare(12345, 4, "normal")
	ctx.check(prep_ok, "ui session prepare 2v2 successful")
	ctx.eq(ui_model.opening.get("seats"), 4, "seats is 4")
	var assigned_seat: int = int(ui_model.opening.get("player_seat", 0))
	ctx.check(assigned_seat >= 1 and assigned_seat <= 4, "assigned player seat is 1..4")
	ctx.check(ui_model.opening.get("identity") in ["team_a", "team_b"], "player identity is team_a or team_b")
	ctx.check(ui_model.candidates.size() >= 5, "5 hero candidates prepared")
	var first_hero: String = ui_model.candidates[0].hero_id
	ctx.check(ui_model.choose_hero(first_hero), "choose candidate hero")
	var confirm_ok: bool = ui_model.confirm_hero()
	ctx.check(confirm_ok, "confirm hero and start 2v2 game")
	ctx.check(ui_model.runner != null, "runner attached")
	var table_obs: Dictionary = ui_model.view()
	ctx.eq(table_obs.get("mode_id"), "team_2v2", "view reflects 2v2 mode")
	ctx.eq(table_obs.get("players", []).size(), 4, "4 players on table")
	ctx.eq(int(table_obs.get("observer_seat_id", 0)), assigned_seat, "table observer seat matches assigned player seat")
	ui_model.close()
	ctx.end_test()

	ctx.begin_test("2v2 random seating distribution and explicit seating")
	var seat_counts := {1: 0, 2: 0, 3: 0, 4: 0}
	var RngService = preload("res://src/rules/randomness/rng_service.gd")
	for s in range(1001, 1051):
		var test_model: RefCounted = load("res://src/presentation/ui/ui_session.gd").new()
		test_model.prepare(s, 4, "normal")
		var s_seat: int = int(test_model.opening.get("player_seat", 0))
		seat_counts[s_seat] = seat_counts.get(s_seat, 0) + 1
		test_model.close()
	ctx.check(seat_counts[1] > 0, "seat 1 was assigned in random seeds")
	ctx.check(seat_counts[2] > 0, "seat 2 was assigned in random seeds")
	ctx.check(seat_counts[3] > 0, "seat 3 was assigned in random seeds")
	ctx.check(seat_counts[4] > 0, "seat 4 was assigned in random seeds")

	# Test explicit player seat 3 (seat_id 3 is 3号位, Tiger team)
	var tiger_model: RefCounted = load("res://src/presentation/ui/ui_session.gd").new()
	ctx.check(tiger_model.prepare(8888, 4, "normal", 3), "prepare with explicit seat 3")
	ctx.eq(int(tiger_model.opening.get("player_seat")), 3, "player seat is 3")
	ctx.eq(str(tiger_model.opening.get("identity")), "team_b", "seat 3 is team_b (虎队)")
	ctx.eq(int(tiger_model.opening.get("seat_number")), 3, "seat 3 is 3 号位")
	ctx.check(tiger_model.choose_hero(tiger_model.candidates[0].hero_id), "choose hero for tiger")
	ctx.check(tiger_model.confirm_hero(), "confirm hero for seat 3")
	ctx.eq(tiger_model.player_seat, 3, "prototype_session player_seat is 3")
	var tiger_obs: Dictionary = tiger_model.view()
	ctx.eq(int(tiger_obs.get("observer_seat_id")), 3, "observer_seat_id is 3")
	var p_ctrl: RefCounted = tiger_model.runner.registry.controllers.get(3)
	var ai_ctrl: RefCounted = tiger_model.runner.registry.controllers.get(1)
	ctx.check(p_ctrl is Player, "seat 3 controller is Player")
	ctx.eq(ai_ctrl.snapshot().get("policy_version"), "14-team", "normal team seat uses the revised chain policy")
	tiger_model.close()

	# Test explicit player seat 2 (seat_id 2 is 4号位, Dragon team)
	var dragon_model: RefCounted = load("res://src/presentation/ui/ui_session.gd").new()
	ctx.check(dragon_model.prepare(9999, 4, "normal", 2), "prepare with explicit seat 2")
	ctx.eq(int(dragon_model.opening.get("player_seat")), 2, "player seat is 2")
	ctx.eq(str(dragon_model.opening.get("identity")), "team_a", "seat 2 is team_a (龙队)")
	ctx.eq(int(dragon_model.opening.get("seat_number")), 4, "seat 2 is 4 号位")
	ctx.check(dragon_model.choose_hero(dragon_model.candidates[0].hero_id), "choose hero for dragon")
	ctx.check(dragon_model.confirm_hero(), "confirm hero for seat 2")
	ctx.eq(dragon_model.player_seat, 2, "prototype_session player_seat is 2")
	var dragon_obs: Dictionary = dragon_model.view()
	ctx.eq(int(dragon_obs.get("observer_seat_id")), 2, "observer_seat_id is 2")
	var dp_ctrl: RefCounted = dragon_model.runner.registry.controllers.get(2)
	ctx.check(dp_ctrl is Player, "seat 2 controller is Player")
	dragon_model.close()
	ctx.end_test()
