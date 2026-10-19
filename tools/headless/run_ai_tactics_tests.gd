extends "res://tools/headless/run_wine_armor_tests.gd"
const Samples = preload("res://tests/unit/test_f6_ai_enhanced.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Registry = preload("res://src/ai/sessions/controller_registry.gd")

func _run() -> void:
	output = "res://.local/AIOptimization_20261019/tactics"
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	ctx.begin_suite("ai_v9_tactics")
	_test_relations()
	_test_revealed_override()
	_test_chain_choices()
	_test_pending_wine()
	_test_weapon_setup("qinggangjian", "tengjia", 1)
	_test_weapon_setup("gudingdao", "", 2)
	_test_real_fan(false)
	_test_real_fan(true)
	_test_real_chain()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("AI v9 tactical regression", "Visible decisions and real rule settlement", "run_ai_tactics_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _request(actions: Array) -> Dictionary:
	return {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": actions + [{"name": "pass"}]}

func _test_relations() -> void:
	ctx.begin_test("public evidence direction across tiers, camps and table sizes")
	for seats in [5, 8]:
		for role in ["lord", "loyalist", "rebel"]:
			for helping in [false, true]:
				for tier in ["easy", "normal", "hard"]:
					var obs: Dictionary = Samples.new()._observation()
					obs.mode_id = "classic_identity_%d" % seats
					obs.players[0].identity_id = role
					obs.players[0].camp_id = "camp_rebel" if role == "rebel" else "camp_lord"
					obs.players[0].is_lord = role == "lord"
					obs.players[1].is_lord = role != "lord"
					obs.players[1].identity_id = "" if role == "lord" else "lord"
					obs.players[1].camp_id = "" if role == "lord" else "camp_lord"
					obs.players[3].identity_id = ""
					obs.players[3].camp_id = ""
					if seats == 8:
						for seat in [6, 7, 8]:
							var p: Dictionary = obs.players[4].duplicate(true)
							p.seat_id = seat
							obs.players.append(p)
					obs.public_events = []
					for seq in [1, 2]:
						obs.public_events.append({"seq": seq, "type": "HEALTH_RECOVERED" if helping else "DAMAGE_APPLIED", "payload": {"source_seat_id": 3, "target_seat_id": 1 if role == "lord" else 2, "amount": 1, "cause": "tao" if helping else "slash"}})
					var ai := AI.new()
					ai.configure(tier)
					var req := _request([{"name": "use_card", "definition_id": "sha", "card_id": 11, "targets": [3]}])
					var before := Canonical.digest(obs)
					var choice := ai.choose(obs, req)
					var enemy: bool = helping if role == "rebel" else not helping
					# In 5p the observer loyalist exhausts that role. Legacy ordinary
					# policy then treats all unknowns as enemies; preserve that baseline.
					var legacy_exhausted: bool = seats == 5 and role == "loyalist" and tier != "hard"
					var expected_enemy: bool = enemy or legacy_exhausted
					ctx.check(ai._relation(3, obs) > 0 if expected_enemy else ai._relation(3, obs) < 0, "%s %s %dp evidence direction" % [tier, role, seats])
					if tier != "easy": ctx.eq(choice.payload.action_kind, "use_card" if expected_enemy else "pass", "visible evidence drives attack/pass")
					var saved := ai.snapshot()
					ai.choose(obs, req)
					ctx.eq(ai.lord_tendency, saved.lord_tendency, "same public events are not learned twice")
					var restored := Registry.from_snapshot({1: saved}, [1])
					ctx.check(restored.ok, "v9 snapshot restores")
					ctx.eq(restored.registry.controllers[1].choose(obs, req), ai.choose(obs, req), "next choice deterministic after restore")
					ctx.eq(Canonical.digest(obs), before, "detached observation unchanged")
	ctx.end_test()

func _test_revealed_override() -> void:
	ctx.begin_test("revealed enemy overrides stale inferred friendship")
	var obs: Dictionary = Samples.new()._observation()
	var ai := AI.new()
	ai.configure("hard")
	ai.lord_tendency[4] = -12
	ctx.eq(ai._known_friend(4, obs), false, "revealed rebel is not filtered as ally")
	ctx.eq(ai.choose(obs, _request([{"name": "use_card", "definition_id": "sha", "card_id": 11, "targets": [4]}])).payload.action_kind, "use_card", "attacks revealed enemy")
	ctx.end_test()

func _chain_obs() -> Dictionary:
	var obs: Dictionary = Samples.new()._observation()
	obs.own_hand = [{"card_id": 11, "definition_id": "huosha", "suit": 1}]
	obs.own_hand_card_ids = [11]
	obs.players[3].health = 3
	obs.players[3].flags = ["CHAINED"]
	return obs

func _test_chain_choices() -> void:
	ctx.begin_test("hard avoids lethal allied chain and exploits enemy chain")
	var obs := _chain_obs()
	obs.players[1].health = 1
	obs.players[1].flags = ["CHAINED"]
	var req := _request([{"name": "use_card", "definition_id": "huosha", "card_id": 11, "targets": [4]}])
	var hard := AI.new()
	hard.configure("hard")
	var normal := AI.new()
	normal.configure("normal")
	ctx.eq(hard.choose(obs, req).payload.action_kind, "pass", "hard protects chained 1-HP lord")
	ctx.eq(normal.choose(obs, req).payload.action_kind, "use_card", "normal baseline remains unchanged")
	obs.players[1].flags = []
	obs.players[2].flags = ["CHAINED"]
	obs.players[2].identity_id = "rebel"
	obs.players[2].camp_id = "camp_rebel"
	ctx.eq(hard.choose(obs, req).payload.action_kind, "use_card", "hard attacks enemy-only chain")
	obs.players[3].equipment = [{"definition_id": "renwangdun"}]
	obs.own_hand[0].suit = Cards.Suit.SPADE
	ctx.eq(hard._predicted_damage(req.actions[0], 4, obs), 0, "blocked origin cannot start conduction")
	ctx.eq(hard.choose(obs, req).payload.action_kind, "pass", "collateral reward never bypasses origin immunity")
	ctx.end_test()

func _test_pending_wine() -> void:
	ctx.begin_test("pending wine uses public flag when choosing effective damage")
	var obs := _chain_obs()
	obs.players[0].flags = ["JIU_BOOST_READY"]
	var ai := AI.new()
	ai.configure("hard")
	var slash := {"name": "use_card", "definition_id": "sha", "card_id": 11, "targets": [4]}
	ctx.eq(ai._predicted_damage(slash, 4, obs), 2, "ready wine adds one")
	obs.players[3].equipment = [{"definition_id": "baiyinshizi"}]
	ctx.eq(ai._predicted_damage(slash, 4, obs), 1, "lion caps boosted damage")
	ctx.end_test()

func _test_weapon_setup(weapon: String, armor: String, expected_damage: int) -> void:
	ctx.begin_test("real equip then slash: " + weapon)
	var s := _create_fixture_session()
	var weapon_id := _give_card(s, 1, StringName(weapon), false)
	if weapon_id < 0: weapon_id = _give_card(s, 1, StringName(weapon), true)
	_give_card(s, 1, &"sha", true)
	if armor != "": _equip(s, 2, StringName(armor))
	s.store.player(2).health = 4
	s.store.player(3).alive = false
	s.store.player(4).alive = false
	_setup_frames(s)
	_advance_to_need_input(s)
	var ai := AI.new()
	ai.configure("hard")
	var before := Observation.build(s.kernel, 1)
	var digest := Canonical.digest(before)
	ai.choose(before, before.pending_request)
	ctx.eq(Canonical.digest(before), digest, "weapon simulation never mutates observation")
	var result := _advance_with_ai(s, ai)
	ctx.check(result.accepted and result.error_status == "", "all actions legal")
	ctx.eq(int(result.choices[0].choice.payload.get("card_id", -1)), weapon_id, "equips weapon before consuming slash")
	ctx.eq(result.damage, expected_damage, "actual settlement benefits from setup")
	s.close()
	ctx.end_test()

func _test_real_fan(ally_chained: bool) -> void:
	ctx.begin_test("real fan request and settlement, chained ally=" + str(ally_chained))
	var s := _create_fixture_session()
	var slash := _give_card(s, 1, &"sha", true)
	_equip(s, 1, &"zhuqueyushan")
	_equip(s, 2, &"tengjia")
	s.store.player(2).health = 4
	s.store.player(3).alive = false
	s.store.player(4).alive = false
	s.store.player(5).health = 1
	s.store.player(2).set_flag(Enums.StateFlag.CHAINED, ally_chained)
	s.store.player(5).set_flag(Enums.StateFlag.CHAINED, ally_chained)
	_setup_frames(s)
	_advance_to_need_input(s)
	var obs := Observation.build(s.kernel, 1)
	var decision := {"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": slash, "targets": [2]}
	ctx.check(s.submit_decision(1, Decision.encode(obs.pending_request, decision)).accepted, "declared slash accepted")
	_advance_to_need_input(s, 30)
	obs = Observation.build(s.kernel, 1)
	ctx.eq(obs.pending_request.context.get("reason"), "zhuqueyushan_convert", "real fan prompt reached")
	ctx.eq(obs.pending_request.context.get("targets"), [2], "declared targets projected to owner")
	ctx.eq(obs.pending_request.context.get("card_id"), slash, "declared card projected to owner")
	ctx.eq(Observation.build(s.kernel, 5).pending_request.get("candidates_visible"), false, "other seat cannot act on owner request")
	var ai := AI.new()
	ai.configure("hard")
	var result := _advance_with_ai(s, ai)
	ctx.check(result.accepted and result.error_status == "", "fan decision legal")
	ctx.eq(result.choices[0].choice.payload.option, "keep_normal" if ally_chained else "convert_to_fire", "fan weighs armor benefit against ally risk")
	ctx.eq(s.store.player(2).health, 4 if ally_chained else 2, "real damage agrees with conversion choice")
	ctx.eq(s.store.player(5).health, 1, "chained ally survives")
	s.close()
	ctx.end_test()

func _test_real_chain() -> void:
	ctx.begin_test("actual conduction reapplies recipient armor but not source wine or piercing")
	var s := _create_fixture_session()
	var fire := _give_card(s, 1, &"huosha", true)
	_equip(s, 1, &"qinggangjian")
	_equip(s, 3, &"baiyinshizi")
	for seat in [2, 3]:
		s.store.player(seat).health = 4
		s.store.player(seat).set_flag(Enums.StateFlag.CHAINED, true)
	s.kernel.note_jiu_boost(1)
	_setup_frames(s)
	_advance_to_need_input(s)
	var obs := Observation.build(s.kernel, 1)
	var ai := AI.new()
	ai.configure("hard")
	var action := {"name": "use_card", "definition_id": "huosha", "card_id": fire, "targets": [2]}
	ctx.eq(ai._predicted_damage(action, 2, obs), 2, "wine boosts origin to two")
	ctx.eq(ai._chain_collateral_score(action, 2, obs, 2), 16.0, "lion recipient contributes only one damage")
	ctx.check(s.submit_decision(1, Decision.encode(obs.pending_request, {"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": fire, "targets": [2]})).accepted, "fire slash accepted")
	var ended := false
	for i in range(100):
		var boundary: RefCounted = s.advance()
		ctx.check(str(boundary.status) != "ERROR", "no rule boundary error")
		if str(boundary.status) != "NEED_INPUT": continue
		var req: RefCounted = s.pending_request()
		if req.seat_id == 1 and req.kind_token() == "CHOOSE_ACTION":
			ended = true
			break
		var view := Observation.build(s.kernel, req.seat_id)
		var response := AI.new()
		response.configure("hard")
		var choice := response.choose(view, view.pending_request)
		ctx.check(choice.ok and s.submit_decision(req.seat_id, Decision.encode(view.pending_request, choice.payload)).accepted, "response accepted")
	ctx.check(ended, "whole conduction completed")
	ctx.eq(s.store.player(2).health, 2, "origin received two")
	ctx.eq(s.store.player(3).health, 3, "lion recipient received one despite source Qinggang")
	s.close()
	ctx.end_test()
