## F6 Enhanced Bot Strategy Test Suite
## Covers: Information isolation (5p & 8p with verified mutations),
## Renwang Shield 4 suits, 1-HP Wine retention, Tiesuolianhuan elemental combo,
## Wuxiekeji timing, Equipment safety, Spy dynamic balancing,
## Songyoufeng softlock prevention, Policy versions & snapshot restore.
extends RefCounted
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Canonical = preload("res://src/rules/records/canonical_codec.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const Experiment = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Registry = preload("res://src/ai/sessions/controller_registry.gd")

func _observation(observer_seat: int = 1, observer_role: String = "loyalist") -> Dictionary:
	return {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": observer_seat,
		"own_hand_card_ids": [10, 11, 12, 13], "own_hand": [
			{"card_id": 10, "definition_id": "wuxiekeji", "suit": 1, "rank": 11},
			{"card_id": 11, "definition_id": "sha", "suit": 0, "rank": 7},
			{"card_id": 12, "definition_id": "tao", "suit": 2, "rank": 3},
			{"card_id": 13, "definition_id": "tengjia", "suit": 3, "rank": 2}],
		"processing": [], "round": 2,
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": observer_role, "is_lord": (observer_role == "lord"), "health": 3, "max_health": 4, "alive": true, "hand_count": 4, "equipment": [{"card_id": 50, "definition_id": "baguazhen"}]},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "health": 2, "max_health": 5, "alive": true, "hand_count": 3, "equipment": []},
			{"seat_id": 3, "camp_id": "", "identity_id": "", "health": 3, "max_health": 4, "alive": true, "hand_count": 2, "equipment": []},
			{"seat_id": 4, "camp_id": "camp_rebel", "identity_id": "rebel", "health": 1, "max_health": 4, "alive": true, "hand_count": 0, "equipment": []},
			{"seat_id": 5, "camp_id": "", "identity_id": "", "health": 4, "max_health": 4, "alive": true, "hand_count": 2, "equipment": []}]
	}

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_f6_ai_enhanced")
	_test_information_isolation(ctx)
	_test_renwangdun_four_suits(ctx)
	_test_wine_retention_at_low_hp(ctx)
	_test_tiesuolianhuan_combo_vs_recast(ctx)
	_test_songyoufeng_softlock_prevention(ctx)
	_test_wuxiekeji_harm_protection(ctx)
	_test_wuxiekeji_benefit_denial(ctx)
	_test_wuxiekeji_counter_nullify(ctx)
	_test_equipment_overwrite_protection(ctx)
	_test_focus_fire_low_health(ctx)
	_test_difficulty_tier_distinction(ctx)
	_test_spy_dynamic_balancing(ctx)
	_test_snapshot_policy_version_and_restore(ctx)

func _test_information_isolation(ctx: RefCounted) -> void:
	ctx.begin_test("strict information isolation: actual hidden mutations do not affect visible decisions (5p and 8p)")
	for seats in [5, 8]:
		for seed_value in [950001, 950002]:
			var runner: RefCounted = Experiment.new_runner(seed_value, seats, 1, "new_hard", "new_normal")
			ctx.check(runner != null, "runner created seats=%d seed=%d" % [seats, seed_value])
			if runner == null: continue
			runner.session.advance()
			var observer: int = runner.session.pending_request().seat_id
			var before: Dictionary = runner.projected_batch(observer, 0, "ai")
			
			# 1. Actually swap distinct hidden roles
			var hidden: Array = []
			for p in runner.session.state.players.values():
				if p.seat_id != observer and not p.is_lord: hidden.append(p)
			var roles_swapped := false
			for i in range(hidden.size()):
				if roles_swapped: break
				for j in range(i + 1, hidden.size()):
					if hidden[i].identity_id == hidden[j].identity_id: continue
					var tmp_role: StringName = hidden[i].identity_id
					var tmp_camp: StringName = hidden[i].camp_id
					hidden[i].identity_id = hidden[j].identity_id
					hidden[i].camp_id = hidden[j].camp_id
					hidden[j].identity_id = tmp_role
					hidden[j].camp_id = tmp_camp
					roles_swapped = true
					break
			ctx.check(roles_swapped, "distinct hidden roles actually swapped seats=%d" % seats)
			
			# 2. Actually mutate opponents' hidden hand faces
			var changed_hands := 0
			for p in runner.session.state.players.values():
				if p.seat_id == observer: continue
				for id in runner.session.zones.cards_in(p.hand_zone_id):
					var card: RefCounted = runner.session.state.cards[id]
					card.definition_id = &"sha" if card.definition_id == &"jiu" else &"jiu"
					changed_hands += 1
			ctx.check(changed_hands > 0, "opponents hidden hands actually modified seats=%d" % seats)
			
			# 3. Actually reverse draw deck order using Zones.MAIN_DECK
			var deck: RefCounted = runner.session.kernel.store.zone(Zones.MAIN_DECK)
			ctx.check(deck != null and deck.card_ids.size() > 1, "main deck has cards seats=%d" % seats)
			var top_before: int = deck.card_ids[0]
			deck.card_ids.reverse()
			ctx.check(deck.card_ids[0] != top_before, "draw deck order actually reversed seats=%d" % seats)
			
			var after: Dictionary = runner.projected_batch(observer, 0, "ai")
			ctx.eq(Canonical.digest(before), Canonical.digest(after), "visible observation digests identical seats=%d" % seats)
			
			for tier in ["easy", "normal", "hard"]:
				var a := AI.new()
				var b := AI.new()
				a.configure(tier)
				b.configure(tier)
				var obs_a: Dictionary = before.observation.duplicate(true)
				var obs_b: Dictionary = after.observation.duplicate(true)
				obs_a["public_events"] = before.events
				obs_b["public_events"] = after.events
				ctx.eq(a.choose(obs_a, obs_a.pending_request), b.choose(obs_b, obs_b.pending_request), "decisions strictly identical for " + tier)
			runner.close()
	ctx.end_test()

func _test_renwangdun_four_suits(ctx: RefCounted) -> void:
	ctx.begin_test("renwangdun four suits evaluation: spade and club penalized, heart and diamond unpenalized")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10],
		"own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": []},
			{"seat_id": 2, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5, "hand_count": 2, "equipment": []},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 0, "equipment": [{"definition_id": "renwangdun", "card_id": 60}]},
			{"seat_id": 4, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 4, "max_health": 4, "hand_count": 0, "equipment": []},
			{"seat_id": 5, "identity_id": "", "camp_id": "", "alive": true, "health": 3, "max_health": 4, "hand_count": 2, "equipment": []}
		]
	}
	var action_renwang := {"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [3]}
	var action_naked := {"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [4]}
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [action_renwang, action_naked, {"name": "pass"}], "context": {}}
	
	# SPADE (0, Black)
	obs.own_hand[0].suit = CardEnums.Suit.SPADE
	var score_spade := ai._action_score(action_renwang, obs, req)
	var dec_spade := ai.choose(obs, req)
	ctx.eq(dec_spade.payload.targets, [4], "black spade slash avoids renwangdun target")
	
	# CLUB (2, Black)
	obs.own_hand[0].suit = CardEnums.Suit.CLUB
	var score_club := ai._action_score(action_renwang, obs, req)
	var dec_club := ai.choose(obs, req)
	ctx.eq(dec_club.payload.targets, [4], "black club slash avoids renwangdun target")
	ctx.eq(score_spade, score_club, "spade and club black slashes have identical score")
	
	# HEART (1, Red)
	obs.own_hand[0].suit = CardEnums.Suit.HEART
	var score_heart := ai._action_score(action_renwang, obs, req)
	var dec_heart := ai.choose(obs, req)
	ctx.eq(dec_heart.payload.targets, [3], "red heart slash hits renwangdun target with lower hp")
	
	# DIAMOND (3, Red)
	obs.own_hand[0].suit = CardEnums.Suit.DIAMOND
	var score_diamond := ai._action_score(action_renwang, obs, req)
	var dec_diamond := ai.choose(obs, req)
	ctx.eq(dec_diamond.payload.targets, [3], "red diamond slash hits renwangdun target with lower hp")
	ctx.eq(score_heart, score_diamond, "heart and diamond red slashes have identical score")
	ctx.check(score_heart > score_spade, "red slash scores higher against renwangdun than black slash")
	ctx.end_test()

func _test_wine_retention_at_low_hp(ctx: RefCounted) -> void:
	ctx.begin_test("wine retention at 1 HP: discards slash and retains wine for survival")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10, 11],
		"own_hand": [{"card_id": 10, "definition_id": "jiu", "suit": 1, "rank": 3}, {"card_id": 11, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 1, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 2, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5, "hand_count": 2, "equipment": []},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": []}
		]
	}
	var val_wine := ai._card_value(10, obs)
	var val_slash := ai._card_value(11, obs)
	ctx.check(val_wine > val_slash, "wine value at 1 HP is higher than slash")
	
	var req := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "card_candidates": [10, 11], "min_count": 1, "max_count": 1, "context": {"reason": "discard_phase"}}
	var choice := ai.choose(obs, req)
	ctx.check(choice.ok, "choice ok")
	ctx.eq(choice.payload.card_ids, [11], "discards slash 11, retains wine 10")
	ctx.end_test()

func _test_tiesuolianhuan_combo_vs_recast(ctx: RefCounted) -> void:
	ctx.begin_test("tiesuolianhuan elemental combo: chains 2 enemies when holding fire slash instead of recasting")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10, 11],
		"own_hand": [{"card_id": 10, "definition_id": "tiesuolianhuan", "suit": 0, "rank": 11}, {"card_id": 11, "definition_id": "huosha", "suit": 1, "rank": 8}],
		"players": [
			{"seat_id": 1, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 3, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 2, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 4, "max_health": 5, "hand_count": 3, "equipment": []},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": [], "flags": []},
			{"seat_id": 4, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": [], "flags": []}
		]
	}
	var act_chain := {"name": "use_card", "definition_id": "tiesuolianhuan", "card_id": 10, "targets": [3, 4]}
	var act_recast := {"name": "recast", "definition_id": "tiesuolianhuan", "card_id": 10}
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [act_chain, act_recast, {"name": "pass"}], "context": {}}
	
	var chain_score := ai._action_score(act_chain, obs, req)
	var recast_score := ai._action_score(act_recast, obs, req)
	ctx.check(chain_score > recast_score, "chaining 2 enemies with fire slash scores higher than recast")
	var choice := ai.choose(obs, req)
	ctx.eq(choice.payload.action_kind, "use_card", "chooses to chain enemies")
	ctx.eq(choice.payload.targets, [3, 4], "targets two unchained enemies")
	ctx.end_test()

func _test_songyoufeng_softlock_prevention(ctx: RefCounted) -> void:
	ctx.begin_test("songyoufeng softlock prevention: no loop when no legal enemy targets at distance 1")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 3, "public_events": [], "own_hand_card_ids": [10],
		"turn": {"turn_number": 35, "phase_index": 3, "turn_seat_id": 1},
		"own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 4, "max_health": 4, "hand_count": 1, "ren_count": 2, "equipment": []},
			{"seat_id": 2, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 3, "max_health": 4, "hand_count": 3, "equipment": []},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": false, "health": 0, "max_health": 4, "hand_count": 0, "equipment": []},
			{"seat_id": 4, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 4, "max_health": 4, "hand_count": 0, "equipment": []},
			{"seat_id": 5, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 5, "max_health": 5, "hand_count": 4, "equipment": []}
		]
	}
	var act_song := {"name": "songyoufeng", "label": "送友风", "targets": [], "card_id": -1}
	var req_action := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [act_song, {"name": "pass"}], "context": {}}
	
	# Seat 1 neighbors are seat 5 (Lord, friend) and seat 2 (Loyalist, friend)
	# Seat 4 (Rebel) has distance 2 (not 1)
	var score := ai._action_score(act_song, obs, req_action)
	ctx.check(score <= -50.0, "songyoufeng scored negative when no enemy at distance 1")
	var choice1 := ai.choose(obs, req_action)
	ctx.eq(choice1.payload.action_kind, "pass", "chooses pass instead of songyoufeng without targets")
	
	# Simulate cancellation memory in case action was forced
	ai.last_attempted_action = "songyoufeng"
	ai.last_attempted_state_key = ai._state_key(obs)
	var req_targets := {"kind_token": "CHOOSE_TARGETS", "candidates_visible": true, "target_candidates": [2, 5], "min_targets": 1, "max_targets": 1, "context": {"reason": "wuyong_songyoufeng_target"}}
	var choice_t := ai.choose(obs, req_targets)
	ctx.eq(choice_t.payload.targets, [], "targets filtered to empty")
	ctx.check(ai.cancelled_actions.has("songyoufeng"), "recorded cancellation")
	
	# Next CHOOSE_ACTION in same state must not choose songyoufeng
	var choice2 := ai.choose(obs, req_action)
	ctx.eq(choice2.payload.action_kind, "pass", "does not repeat songyoufeng after cancellation")
	ctx.end_test()

func _test_wuxiekeji_harm_protection(ctx: RefCounted) -> void:
	ctx.begin_test("hard and normal use wuxiekeji to protect allies from harmful tricks")
	var obs := _observation(1, "loyalist")
	obs["nullify_window"] = {
		"trick_face": {"definition_id": "lebusishu"},
		"trick_source_seat_id": 4,
		"target_seat_id": 2,
		"expected_effective": true,
		"depth": 0
	}
	var req := {
		"kind_token": "CHOOSE_CARDS",
		"candidates_visible": true,
		"can_pass": true,
		"card_candidates": [10],
		"min_count": 1,
		"max_count": 1,
		"context": {"reason": "nullify_window"}
	}
	for tier in ["normal", "hard"]:
		var ai := AI.new()
		ai.configure(tier)
		var choice := ai.choose(obs, req)
		ctx.check(choice.ok, "choice ok " + tier)
		ctx.eq(choice.payload.get("pass", false), false, "does not pass wuxie on lord " + tier)
		ctx.eq(choice.payload.get("card_ids", []), [10], "plays wuxie " + tier)
	ctx.end_test()

func _test_wuxiekeji_benefit_denial(ctx: RefCounted) -> void:
	ctx.begin_test("hard uses wuxiekeji to deny enemy beneficial trick")
	var obs := _observation(1, "loyalist")
	obs["nullify_window"] = {
		"trick_face": {"definition_id": "wuzhongshengyou"},
		"trick_source_seat_id": 4,
		"target_seat_id": 4,
		"expected_effective": true,
		"depth": 0
	}
	var req := {
		"kind_token": "CHOOSE_CARDS",
		"candidates_visible": true,
		"can_pass": true,
		"card_candidates": [10],
		"min_count": 1,
		"max_count": 1,
		"context": {"reason": "nullify_window"}
	}
	var ai := AI.new()
	ai.configure("hard")
	var choice := ai.choose(obs, req)
	ctx.check(choice.ok, "choice ok")
	ctx.eq(choice.payload.get("pass", false), false, "hard does not pass on rebel wuzhong")
	ctx.eq(choice.payload.get("card_ids", []), [10], "hard cancels rebel wuzhong")
	ctx.end_test()

func _test_wuxiekeji_counter_nullify(ctx: RefCounted) -> void:
	ctx.begin_test("hard counter-nullifies when enemy tries to cancel ally trick")
	var obs := _observation(1, "loyalist")
	obs["nullify_window"] = {
		"trick_face": {"definition_id": "wuzhongshengyou"},
		"trick_source_seat_id": 2,
		"target_seat_id": 2,
		"expected_effective": false,
		"depth": 1
	}
	var req := {
		"kind_token": "CHOOSE_CARDS",
		"candidates_visible": true,
		"can_pass": true,
		"card_candidates": [10],
		"min_count": 1,
		"max_count": 1,
		"context": {"reason": "nullify_window"}
	}
	var ai := AI.new()
	ai.configure("hard")
	var choice := ai.choose(obs, req)
	ctx.check(choice.ok, "choice ok")
	ctx.eq(choice.payload.get("pass", false), false, "hard counter-nullifies")
	ctx.eq(choice.payload.get("card_ids", []), [10], "plays wuxie")
	ctx.end_test()

func _test_equipment_overwrite_protection(ctx: RefCounted) -> void:
	ctx.begin_test("normal and hard do not overwrite baguazhen with inferior armor")
	var obs := _observation(1, "loyalist")
	var req := {
		"kind_token": "CHOOSE_ACTION",
		"candidates_visible": true,
		"actions": [
			{"name": "use_card", "card_id": 13, "definition_id": "tengjia", "targets": []},
			{"name": "pass"}
		],
		"context": {}
	}
	for tier in ["normal", "hard"]:
		var ai := AI.new()
		ai.configure(tier)
		var choice := ai.choose(obs, req)
		ctx.eq(choice.payload.action_kind, "pass", "refuses to overwrite baguazhen with tengjia " + tier)
	ctx.end_test()

func _test_focus_fire_low_health(ctx: RefCounted) -> void:
	ctx.begin_test("focus fire: prioritizes finishing off 1-HP enemy")
	var obs := _observation(1, "loyalist")
	var req := {
		"kind_token": "CHOOSE_TARGETS",
		"candidates_visible": true,
		"target_candidates": [4, 5],
		"min_targets": 1,
		"max_targets": 1,
		"context": {}
	}
	var ai := AI.new()
	ai.configure("hard")
	var choice := ai.choose(obs, req)
	ctx.eq(choice.payload.targets, [4], "focuses 1-HP rebel")
	ctx.end_test()

func _test_difficulty_tier_distinction(ctx: RefCounted) -> void:
	ctx.begin_test("difficulty tier behavioral distinction in response to wuxie window")
	var obs := _observation(1, "loyalist")
	obs["nullify_window"] = {
		"trick_face": {"definition_id": "lebusishu"},
		"trick_source_seat_id": 4,
		"target_seat_id": 2,
		"expected_effective": true,
		"depth": 0
	}
	var req := {
		"kind_token": "CHOOSE_CARDS",
		"candidates_visible": true,
		"can_pass": true,
		"card_candidates": [10],
		"min_count": 1,
		"max_count": 1,
		"context": {"reason": "nullify_window"}
	}
	var easy_ai := AI.new()
	easy_ai.configure("easy")
	var hard_ai := AI.new()
	hard_ai.configure("hard")
	var easy_res := easy_ai.choose(obs, req)
	var hard_res := hard_ai.choose(obs, req)
	ctx.eq(easy_res.payload.get("pass", false), true, "easy passes wuxie window")
	ctx.eq(hard_res.payload.get("pass", false), false, "hard actively uses wuxie")
	ctx.end_test()

func _test_spy_dynamic_balancing(ctx: RefCounted) -> void:
	ctx.begin_test("spy dynamic balancing across game stages")
	var ai := AI.new()
	ai.configure("hard")
	
	# Stage 1: Mid-game with 4 alive (Lord, Loyalist, Rebel, Spy). Lord low health.
	var obs_mid := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 4,
		"players": [
			{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 2, "max_health": 5},
			{"seat_id": 2, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 3, "max_health": 4},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 4, "max_health": 4},
			{"seat_id": 4, "identity_id": "spy", "camp_id": "camp_spy", "alive": true, "health": 4, "max_health": 4}
		]
	}
	var rel_lord_mid := ai._relation(1, obs_mid)
	var rel_rebel_mid := ai._relation(3, obs_mid)
	ctx.check(rel_lord_mid < 0, "spy protects low HP lord in midgame")
	ctx.check(rel_rebel_mid > 0, "spy targets rebel in midgame")
	
	# Stage 2: 1v1 End game (only Lord and Spy alive)
	var obs_1v1 := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 4,
		"players": [
			{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5},
			{"seat_id": 2, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": false, "health": 0, "max_health": 4},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": false, "health": 0, "max_health": 4},
			{"seat_id": 4, "identity_id": "spy", "camp_id": "camp_spy", "alive": true, "health": 4, "max_health": 4}
		]
	}
	var rel_lord_1v1 := ai._relation(1, obs_1v1)
	ctx.eq(rel_lord_1v1, 1.0, "spy treats lord as sole enemy in 1v1 duel")
	ctx.end_test()

func _test_snapshot_policy_version_and_restore(ctx: RefCounted) -> void:
	ctx.begin_test("snapshot policy version and restore: distinct versions and rejection of tampered state")
	var frozen: RefCounted = Experiment.new_runner(850001, 5, 1, "baseline_hard", "baseline_normal")
	var snap: Dictionary = frozen.snapshot()
	var pol: Dictionary = snap["controllers"][1]
	ctx.eq(pol.get("policy_version"), "2", "baseline policy has version 2")
	
	var copy: RefCounted = Runner.new()
	var loaded: Dictionary = copy.load_snapshot(snap)
	ctx.check(loaded.ok, "loaded baseline snapshot successfully")
	ctx.eq(copy.registry.controllers[1].get_script().resource_path, "res://Gemini交付/F6_Bot策略优化交付_20261018/baseline_materials/baseline_difficulty_ai_controller.gd", "restores exact baseline script without silent replacement")
	frozen.close()
	copy.close()
	
	var new_ai: RefCounted = AI.new()
	new_ai.configure("hard")
	var new_snap: Dictionary = new_ai.snapshot()
	ctx.eq(new_snap.get("policy_version"), "3", "new AI policy has version 3")
	
	# Tampered policy version
	var tampered: Dictionary = new_snap.duplicate(true)
	tampered["policy_version"] = "99"
	var reg_res: Dictionary = Registry.from_snapshot({1: tampered}, [1])
	ctx.eq(reg_res.ok, false, "rejects tampered policy version 99")
	ctx.end_test()
