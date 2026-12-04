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
	_test_option_dispatch_fixes(ctx)
	_test_public_belief_inference(ctx)
	_test_spy_plan_hard(ctx)
	_test_zero_damage_attack_avoidance(ctx)
	_test_card_value_and_wine_economy(ctx)
	_test_snapshot_policy_version_and_restore(ctx)
	_test_hero_countermeasures_fangfei_and_boqing(ctx)
	_test_hero_countermeasures_qinbaisheng_tongfeng(ctx)
	_test_hero_countermeasures_longgong_and_honglian(ctx)
	_test_v10_skill_costs(ctx)
	_test_contract_armor_and_reach(ctx)
	_test_contract_tongfeng(ctx)
	_test_v10_team_plays(ctx)
	_test_v10_finishes(ctx)
	_test_round_two_engagements(ctx)
	_test_round_two_resources(ctx)
	_test_mingjie_and_team_peach(ctx)
	_test_live_policy_selection(ctx)
	_test_revised_combat_policies(ctx)
	_test_team_fire_attack(ctx)
	_test_team_chain_position(ctx)

func _test_team_chain_position(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 chain and recast compare actual linked seats and legal follow-ups")
	var new_policy := preload("res://src/ai/controllers/difficulty_ai_team_v14.gd")
	var old_policy := preload("res://src/ai/controllers/difficulty_ai_team_v13.gd")
	for tier in ["normal", "hard"]:
		var bot := new_policy.new()
		var old := old_policy.new()
		bot.configure(tier)
		old.configure(tier)
		var obs := _observation()
		obs.mode_id = "team_2v2"
		obs.players.resize(4)
		for p in obs.players:
			p.camp_id = "camp_team_a" if int(p.seat_id) <= 2 else "camp_team_b"
			p.health = 3
		obs.own_hand = [{"card_id": 10, "definition_id": "tiesuolianhuan"}, {"card_id": 11, "definition_id": "leisha", "suit": 0}]
		obs.own_hand_card_ids = [10, 11]
		var link := {"name": "use_card", "definition_id": "tiesuolianhuan", "card_id": 10, "targets": [3, 4]}
		var recast := {"name": "recast", "definition_id": "tiesuolianhuan", "card_id": 10}
		var slash := {"name": "use_card", "definition_id": "leisha", "card_id": 11, "targets": [3]}
		var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [link, recast]}
		obs.round = 1
		obs.players[3].hero_runtime = {"skills": ["qinggui_guanghuan"]}
		ctx.eq(old.choose(obs, req).payload.action_kind, "use_card", "legacy counts the protected second enemy")
		ctx.eq(bot.choose(obs, req).payload.action_kind, "recast", "one effective enemy alone cannot conduct")
		var restored := Registry.from_snapshot({1: bot.snapshot(), 2: old.snapshot()}, [1, 2])
		ctx.check(restored.ok, "mixed chain policy versions restore")
		ctx.eq(restored.registry.controllers[1].choose(obs, req).payload.action_kind, "recast", "v14 retains the new decision")
		ctx.eq(restored.registry.controllers[2].choose(obs, req).payload.action_kind, "use_card", "v13 retains the old decision")
		obs.round = 2
		obs.players[2].health = 1
		req.actions.append(slash)
		ctx.eq(bot.choose(obs, req).payload.card_id, 10, "link both enemies before an available elemental Slash")
		var immediate: float = bot._action_score(link, obs, req)
		req.actions.erase(slash)
		var future: float = bot._action_score(link, obs, req)
		ctx.check(immediate > future, "held but unusable Slash gets no immediate bonus")
		obs.players[2].equipment = [{"card_id": 51, "definition_id": "renwangdun"}]
		req.actions.append(slash)
		ctx.eq(bot._action_score(link, obs, req), future, "blocked black Slash adds no setup value")
		req.actions.erase(slash)
		obs.players[1].flags = ["CHAINED"]
		obs.players[1].health = 1
		ctx.eq(bot.choose(obs, req).payload.action_kind, "recast", "do not expose the sole chained one-HP ally")
		obs.players[2].flags = ["CHAINED"]
		link.targets = [2, 4]
		ctx.eq(bot.choose(obs, req).payload.targets, [2, 4], "unlink ally and add the second enemy in one action")
		obs.players[1].hero_runtime = {"mingjia_locked": true}
		link.targets = [2]
		ctx.eq(bot.choose(obs, req).payload.action_kind, "recast", "a locked ally cannot be unchained")
	ctx.end_test()

func _test_revised_combat_policies(ctx: RefCounted) -> void:
	ctx.begin_test("revised policies protect borrowed-sword targets and price actual rescue")
	var tactics := preload("res://src/ai/controllers/policy_tactics.gd")
	var public_ai := preload("res://src/ai/controllers/difficulty_ai_public_v12.gd")
	var obs := _observation()
	obs.mode_id = "team_2v2"
	obs.players = obs.players.slice(0, 4)
	for i in range(4):
		obs.players[i].camp_id = "camp_team_a" if i < 2 else "camp_team_b"
	var victim: Dictionary = obs.players[3]
	var helper: Dictionary = obs.players[2]
	var slash := {"name": "use_card", "card_id": 11, "definition_id": "sha", "targets": [4]}
	var borrow := {"name": "use_card", "card_id": 115, "definition_id": "jiedaosharen", "targets": [3], "forced_slash_target_seat_id": 2}
	var action := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [borrow, {"name": "pass"}]}
	var response := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "min_count": 1, "max_count": 1, "can_pass": true, "card_candidates": [11]}
	var option := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动命败", "pass"]}
	for script in [AI, public_ai]:
		for level in ["normal", "hard"]:
			var ai: RefCounted = script.new()
			ai.configure(level)
			borrow.forced_slash_target_seat_id = 2
			ctx.eq(ai.choose(obs, action).payload.action_kind, "pass", "do not make the weapon holder Slash an ally")
			borrow.forced_slash_target_seat_id = 4
			ctx.eq(ai.choose(obs, action).payload.forced_slash_target_seat_id, 4, "the legal hostile borrowed Slash gets a score")
			response.context = {"reason": "jiedaosharen_command", "forced_slash_target_seat_id": 2}
			ctx.check(ai.choose(obs, response).payload.get("pass", false), "concede the weapon rather than Slash a teammate")
			response.context.forced_slash_target_seat_id = 4
			ctx.eq(ai.choose(obs, response).payload.card_ids, [11], "hostile command target may still be attacked")
			obs.players[0].hero_runtime = {"skills": ["tiewan"]}
			response.context = {"reason": "duel_response", "required_responses": 2, "completed_responses": 0}
			ctx.check(ai.choose(obs, response).payload.get("pass", false), "non-lord Tiewan cannot supply another Slash")
			response.context.completed_responses = 1
			ctx.eq(ai.choose(obs, response).payload.card_ids, [11], "pay the remaining Slash")
			helper.hand_count = 0
			var no_rescue: float = ai._action_score(slash, obs, action)
			helper.hand_count = 8
			ctx.check(ai._action_score(slash, obs, action) < no_rescue, "a known enemy helper reduces the finishing bonus")
			helper.hand_count = 0
			obs.players[1].hand_count = 0
			victim.hand_count = 1
			option.context = {"reason": "jiantian_mingbai", "damage_card_definition_id": "huogong", "target_seat_id": 2, "damage_targets": [4]}
			ctx.eq(ai.choose(obs, option).payload.option, "pass", "Fire Attack source has no matching discard with an empty hand")
			obs.players[1].hand_count = 1
			ctx.eq(ai.choose(obs, option).payload.option, "发动命败", "a Fire Attack with both hands available may benefit")
			victim.hand_count = 0
	helper.hand_count = 1
	ctx.check(is_equal_approx(tactics.teammate_rescue_chance(obs, victim, 1), 13.0 / 160.0), "one unknown helper card uses the 13-Peach prior")
	ctx.eq(tactics.teammate_rescue_chance(obs, victim, 2), 0.0, "one hand card cannot cover two missing HP")
	helper.hand_count = 2
	ctx.check(is_equal_approx(tactics.teammate_rescue_chance(obs, victim, 2), (13.0 * 12.0) / (160.0 * 159.0)), "two Peaches are drawn without replacement")
	helper.camp_id = ""
	ctx.eq(tactics.teammate_rescue_chance(obs, victim, 1), 0.0, "unknown camps are not assumed to rescue")
	ctx.end_test()

func _test_live_policy_selection(ctx: RefCounted) -> void:
	ctx.begin_test("new matches and human autoplay select the evaluated mode policy")
	var model_script := preload("res://src/presentation/prototype/prototype_session.gd")
	for seats in [3, 4, 5, 8]:
		var model := model_script.new()
		ctx.check(model.start(28101, seats, "normal"), "start real lobby session")
		var version := "14-team" if seats == 4 else "12"
		ctx.eq(model.runner.registry.controllers[2].snapshot().policy_version, version, "opponent version for %d seats" % seats)
		model.toggle_autoplay()
		ctx.eq(model.runner.registry.controllers[1].snapshot().policy_version, version, "autoplay version for %d seats" % seats)
		model.close()
	var model := model_script.new()
	ctx.check(model.start(28101, 4, "hard"), "start hard team match")
	ctx.eq(model.runner.registry.controllers[2].snapshot().policy_version, "13-team", "hard opponents retain v13")
	model.toggle_autoplay()
	ctx.eq(model.runner.registry.controllers[1].snapshot().policy_version, "13-team", "hard autoplay retains v13")
	model.close()
	for mode in [&"contract_2v2", &"landlord_contract_3"]:
		ctx.eq(model._ai(mode).snapshot().policy_version, "12-v10", "contract mode retains its previous combat policy")
	ctx.end_test()

func _test_team_fire_attack(ctx: RefCounted) -> void:
	ctx.begin_test("2v2 Fire Attack prices the same-suit payment at both windows")
	var team_ai := preload("res://src/ai/controllers/difficulty_ai_team_v13.gd")
	var old_ai := preload("res://src/ai/controllers/difficulty_ai_public_v12.gd")
	for tier in ["normal", "hard"]:
		var bot := team_ai.new()
		var old := old_ai.new()
		bot.configure(tier)
		old.configure(tier)
		var obs := _observation()
		obs.mode_id = "team_2v2"
		obs.players.resize(4)
		var own: Dictionary = obs.players[0]
		var target: Dictionary = obs.players[3]
		target.hand_count = 1
		var fire := {"name": "use_card", "definition_id": "huogong", "card_id": 10, "targets": [4]}
		var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [fire, {"name": "pass"}]}
		obs.own_hand = [{"definition_id": "huogong", "card_id": 10, "suit": 1}]
		obs.own_hand_card_ids = [10]
		own.hand_count = 1
		ctx.eq(old.choose(obs, req).payload.action_kind, "use_card", "v12 used its last Fire Attack against a one-HP enemy")
		ctx.eq(bot.choose(obs, req).payload.action_kind, "pass", "spent Fire Attack cannot pay its own suit")
		own.hero_runtime = {"wuxianfeng_remaining": 2}
		obs.main_deck_count = 50
		target.equipment = [{"definition_id": "tengjia"}]
		# A possible refill adds value even with no matching card currently held.
		target.flags = ["CHAINED"]
		obs.players[2].flags = ["CHAINED"]
		obs.players[2].camp_id = target.camp_id
		obs.players[2].health = 1
		ctx.check(bot._action_score(fire, obs, req) > -10.0, "live refill has positive expected proceeds")
		own.hero_runtime = {}
		target.flags = []
		target.equipment = []
		target.health = 4
		for i in range(4):
			obs.own_hand.append({"definition_id": "sha", "card_id": 20 + i, "suit": 0})
			obs.own_hand_card_ids.append(20 + i)
		own.hand_count = 5
		ctx.eq(bot.choose(obs, req).payload.action_kind, "pass", "four same-suit costs still cover only one suit")
		for i in range(4): obs.own_hand[i + 1].suit = i
		ctx.eq(bot.choose(obs, req).payload.action_kind, "use_card", "four cheap suits cover an ordinary reveal")
		target.flags = ["CHAINED"]
		obs.players[2].flags = []
		obs.players[1].flags = ["CHAINED"]
		obs.players[1].health = 1
		ctx.eq(bot.choose(obs, req).payload.action_kind, "pass", "avoid conducting the hit to a dying-line teammate")
		target.flags = []
		req = {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "can_pass": true, "min_count": 0, "max_count": 1, "card_candidates": [30], "context": {"reason": "huogong_discard", "target_seat_id": 4}}
		obs.own_hand = [{"definition_id": "tao", "card_id": 30, "suit": 1}]
		obs.own_hand_card_ids = [30]
		own.hand_count = 1
		ctx.eq(old.choose(obs, req).payload.card_ids, [30], "v12 paid the only Peach for ordinary damage")
		ctx.check(bot.choose(obs, req).payload.get("pass", false), "save Peach against a healthy enemy")
		obs.own_hand.append({"definition_id": "shandian", "card_id": 31, "suit": 1})
		obs.own_hand_card_ids.append(31)
		own.hand_count = 2
		req.card_candidates = [30, 31]
		ctx.eq(bot.choose(obs, req).payload.card_ids, [31], "pay the cheaper legal match")
		target.health = 2
		target.equipment = [{"definition_id": "tengjia"}]
		req.card_candidates = [30]
		ctx.eq(bot.choose(obs, req).payload.card_ids, [30], "spend even a Peach when fire can finish a two-HP Vine target")
		var restored := Registry.from_snapshot({1: bot.snapshot(), 2: old.snapshot()}, [1, 2])
		ctx.check(restored.ok, "mixed versions restore")
		target.health = 4
		target.equipment = []
		ctx.check(restored.registry.controllers[1].choose(obs, req).payload.get("pass", false), "v13 retains new discard decision after load")
		ctx.eq(restored.registry.controllers[2].choose(obs, req).payload.card_ids, [30], "v12 save retains original discard decision")
	ctx.end_test()

func _test_mingjie_and_team_peach(ctx: RefCounted) -> void:
	ctx.begin_test("Red Lotus prepares a profitable lightning chain and reserves a teammate's rescue")
	var ai := AI.new()
	ai.configure("hard")
	var obs := _observation()
	var own: Dictionary = obs.players[0]
	own.health = 1
	own.hero_runtime = {"skills": ["mingjie", "chunqiu"], "fortune": 8}
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [{"name": "pass"}, {"name": "use_card", "card_id": 90, "definition_id": "tiesuolianhuan", "targets": [1, 4]}]}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "connect durable owner and enemy before next Mingjie")
	obs.players[1].flags = ["CHAINED"]
	ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "preserve wounded lord when that same chain would include it")
	obs.players[1].flags = []
	obs.round = 9
	ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "do not plan for a tenth-round Mingjie")
	req.actions[1] = {"name": "use_card", "card_id": 12, "definition_id": "tao", "targets": [1]}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "save peach for wounded ally with plenty of fortune")
	own.hero_runtime.fortune = 0
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "heal normally after exhausting fortune")
	ctx.end_test()

func _test_round_two_engagements(ctx: RefCounted) -> void:
	ctx.begin_test("duel exchange, removal before the last defense, and multi-response windows")
	var ai := AI.new()
	ai.configure("hard")
	var obs := _observation()
	var own: Dictionary = obs.players[0]
	var enemy: Dictionary = obs.players[3]
	enemy.hand_count = 4
	enemy.health = 3
	own.health = 1
	obs.own_hand = [{"definition_id": "juedou", "card_id": 10}]
	obs.own_hand_card_ids = [10]
	ctx.check(absf(ai._duel_hit_chance(own, enemy, obs) - 0.272311) < 0.00001, "four random cards, no slashes for a counter")
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [{"name": "use_card", "card_id": 10, "definition_id": "juedou", "targets": [4]}, {"name": "pass"}]}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "decline a likely losing duel at one HP")
	own.hero_runtime = {"skills": ["hunya"], "hunya_remaining": 1}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "unrespondable duel removes the counterattack")
	own.hero_runtime = {}
	enemy.hand_count = 1
	enemy.health = 1
	obs.own_hand = [{"definition_id": "sha", "card_id": 10}, {"definition_id": "guohechaiqiao", "card_id": 11}]
	obs.own_hand_card_ids = [10, 11]
	req.actions = [{"name": "use_card", "card_id": 10, "definition_id": "sha", "targets": [4]}, {"name": "use_card", "card_id": 11, "definition_id": "guohechaiqiao", "targets": [4]}, {"name": "pass"}]
	ctx.eq(ai.choose(obs, req).payload.card_id, 11, "remove last hidden card before committing kill attempt")
	var response := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "min_count": 1, "max_count": 1, "card_candidates": [10], "can_pass": true, "context": {"reason": "duel_response", "required_responses": 2, "completed_responses": 0}}
	ctx.check(ai.choose(obs, response).payload.get("pass", false), "save single slash against two-slash demand")
	response.context.completed_responses = 1
	ctx.eq(ai.choose(obs, response).payload.card_ids, [10], "pay the final response")
	response.context = {"reason": "slash_target_response", "required_responses": 2, "completed_responses": 0, "armor_ignored": false}
	obs.own_hand[0].definition_id = "shan"
	own.equipment = [{"card_id": 50, "definition_id": "baguazhen"}]
	ctx.eq(ai.choose(obs, response).payload.card_ids, [10], "a second Bagua judgment may supply the other dodge")
	response.context.armor_ignored = true
	ctx.check(ai.choose(obs, response).payload.get("pass", false), "pierced armor cannot supply the missing dodge")
	ctx.end_test()

func _test_round_two_resources(ctx: RefCounted) -> void:
	ctx.begin_test("AOE pressure, Chunqiu recovery and Hunya burst")
	var ai := AI.new()
	ai.configure("normal")
	var obs := _observation()
	obs.players.resize(4)
	obs.mode_id = "team_2v2"
	for i in range(4): obs.players[i].camp_id = "camp_team_a" if i < 2 else "camp_team_b"
	obs.players[1].health = 4
	obs.players[3].health = 1
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [{"name": "use_card", "card_id": 30, "definition_id": "nanmanruqin"}, {"name": "pass"}]}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "pressure empty one-HP enemy while ally can absorb damage")
	obs.players[1].health = 2
	ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "protect endangered ally")
	var own: Dictionary = obs.players[0]
	own.health = 1
	own.hero_runtime = {"skills": ["chunqiu"], "fortune": 8}
	own.equipment = []
	obs.main_deck_count = 60
	var response := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "can_pass": true, "min_count": 1, "max_count": 1, "card_candidates": [12], "context": {"reason": "slash_target_response"}}
	ctx.check(ai.choose(obs, response).payload.get("pass", false), "healthy fortune and empty reserves justify taking a hit")
	own.flags = ["CHAINED"]
	ctx.eq(ai.choose(obs, response).payload.card_ids, [12], "avoid uncertain chained damage")
	own.hero_runtime = {"skills": ["hunya", "quanjian"]}
	obs.players[2].hand_count = 3
	obs.players[3].alive = false
	response.context = {"reason": "qinbaisheng_hunya"}
	response.max_count = 4
	response.card_candidates = obs.own_hand_card_ids
	ctx.eq(ai.choose(obs, response).payload.card_ids.size(), 2, "two affordable charges cover a three-HP target")
	ctx.end_test()

func _test_v10_skill_costs(ctx: RefCounted) -> void:
	ctx.begin_test("draft, Fanghua and Bahu compare the resources being exchanged")
	var draft := preload("res://src/ai/contract_draft.gd")
	var offer := [{"skill_id": "benghuai"}, {"skill_id": "qihai"}, {"skill_id": "hunya"}]
	ctx.eq(draft.choose(offer, {}, &"landlord_contract_3", 1), "qihai", "landlord can hit two opponents")
	ctx.eq(draft.choose(offer, {}, &"landlord_contract_3", 2), "hunya", "farmer accounts for hitting the other farmer")
	var ai := AI.new()
	ai.configure("hard")
	var obs := _observation()
	var req := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "min_count": 1, "max_count": 1, "card_candidates": [20, 21], "context": {"reason": "fairy_fanghua_pick"}}
	obs.pending_request = {"context": {"private_faces": [{"card_id": 20, "definition_id": "guohechaiqiao"}, {"card_id": 21, "definition_id": "tao"}]}}
	ctx.eq(ai.choose(obs, req).payload.card_ids, [21], "take the more valuable privately offered card")
	obs.mode_id = "landlord_3"
	obs.players[0].judgment = [{"card_id": 30, "definition_id": "bingliangcunduan"}, {"card_id": 31, "definition_id": "lebusishu"}]
	req.merge({"min_count": 2, "max_count": 2, "can_pass": true, "card_candidates": [10, 12], "context": {"reason": "landlord_bahu_cost"}}, true)
	ctx.check(ai.choose(obs, req).payload.get("pass", false), "keep peach and nullify in hand")
	req.card_candidates = [11, 13]
	ctx.eq(ai.choose(obs, req).payload.card_ids.size(), 2, "pay two cheaper cards to retain play phase")
	req.merge({"min_count": 1, "max_count": 1, "can_pass": false, "card_candidates": [30, 31], "context": {"reason": "landlord_bahu_judgment"}}, true)
	ctx.eq(ai.choose(obs, req).payload.card_ids, [31], "clear the same higher-value judgment that justified payment")
	req.merge({"min_count": 2, "max_count": 2, "can_pass": true, "card_candidates": [11, 13], "context": {"reason": "qihai_huang_boost", "target_seat_id": 4}}, true)
	obs.players[0].hu_count = 2
	ctx.check(ai.choose(obs, req).payload.get("pass", false), "keep the optional Hu payment when base damage already reaches target HP")
	obs.players[3].health = 3
	ctx.eq(ai.choose(obs, req).payload.card_ids.size(), 2, "pay the same cards for two useful extra damage")
	ctx.end_test()

func _test_contract_tongfeng(ctx: RefCounted) -> void:
	ctx.begin_test("Tongfeng draft depends on who can exploit the kill")
	var draft := preload("res://src/ai/contract_draft.gd")
	var heroes := preload("res://src/presentation/ui/hero_pool.gd")
	var landlord := &"landlord_contract_3"
	var team := &"contract_2v2"
	var boqing := heroes.find("boqing")
	var offer := [{"skill_id": "hunya"}, {"skill_id": "tongfeng"}, {"skill_id": "benghuai"}]
	ctx.eq(draft.choose(offer, boqing, landlord, 2, draft.Revision.ARMOR_AND_REACH), "hunya", "frozen draft broke the tie by offer order")
	for seat in [2, 3]:
		ctx.eq(draft.choose(offer, boqing, landlord, seat), "hunya", "ordinary farmers keep their prior active alternative")
		ctx.eq(draft.choose(offer, boqing, landlord, seat, draft.Revision.TONGFENG_TRIAL), "tongfeng", "reproduce the trial farmer premium")
	offer.reverse()
	ctx.eq(draft.choose(offer, boqing, landlord, 1), "hunya", "landlord death skips Tongfeng regardless of offer order")
	ctx.eq(draft.choose(offer, boqing, landlord, 2), "tongfeng", "farmers retain the original tie in either offer order")
	ctx.eq(draft.choose(offer, boqing, team, 1), "tongfeng", "team seat one can still punish an enemy killer")
	for hero_id in ["honglian_mozun", "qihai_laozu"]:
		for mode in [team, landlord]:
			ctx.eq(draft.choose(offer, heroes.find(hero_id), mode, 3), "hunya", "prefer a living skill with revival or a sourceless finisher")
	offer = [{"skill_id": "huang"}, {"skill_id": "tongfeng"}, {"skill_id": "mingjie"}]
	ctx.eq(draft.choose(offer, boqing, landlord, 2), "huang", "retain active pressure against the landlord")
	ctx.eq(draft.choose(offer, boqing, team, 2), "huang", "one enemy's HP does not cover both enemy seats")
	offer = [{"skill_id": "mingjie"}, {"skill_id": "benghuai"}, {"skill_id": "tongfeng"}]
	ctx.eq(draft.choose(offer, boqing, landlord, 1), "tongfeng", "a zero-return pick beats two intrinsic penalties")
	ctx.end_test()

func _test_contract_armor_and_reach(ctx: RefCounted) -> void:
	ctx.begin_test("contract picks value additional armor piercing and reachable enemies")
	var draft := preload("res://src/ai/contract_draft.gd")
	var heroes := preload("res://src/presentation/ui/hero_pool.gd")
	var team := &"contract_2v2"
	var farmers := &"landlord_contract_3"
	var offer := [{"skill_id": "jianmei"}, {"skill_id": "yinren"}, {"skill_id": "mingjie"}]
	var dragon := heroes.find("longgong")
	ctx.eq(draft.choose(offer, dragon, team, 1), "yinren", "Longya already pierces all armor")
	ctx.eq(draft.choose(offer, dragon, team, 1, draft.Revision.ORIGINAL), "jianmei", "old draft spent a slot duplicating native piercing")
	offer = [{"skill_id": "longya"}, {"skill_id": "hunya"}, {"skill_id": "benghuai"}]
	var boqing := heroes.find("boqing")
	ctx.eq(draft.choose(offer, boqing, team, 2), "longya", "reach opens the opposite enemy for repeated Slashes")
	for seat in [1, 2, 3]:
		ctx.eq(draft.choose(offer, boqing, farmers, seat), "hunya", "three-seat ring offers only situational extra reach")
	offer = [{"skill_id": "huang"}, {"skill_id": "jianmei"}, {"skill_id": "benghuai"}]
	ctx.eq(draft.choose(offer, heroes.find("qinbaisheng"), team, 3), "jianmei", "piercing applies to Qin's played Slashes")
	ctx.eq(draft.choose(offer, heroes.find("wuyong"), team, 3), "huang", "ordinary single Slash does not get Qin's premium")
	offer = [{"skill_id": "jianmei"}, {"skill_id": "longya"}, {"skill_id": "benghuai"}]
	for mode in [farmers, team]:
		ctx.eq(draft.choose(offer, heroes.find("qinbaisheng"), mode, 1), "longya", "piercing plus reach beats piercing alone")
		offer.reverse()
		ctx.eq(draft.choose(offer, heroes.find("qinbaisheng"), mode, 1), "longya", "dominance survives offer order")
	ctx.end_test()

func _test_v10_team_plays(ctx: RefCounted) -> void:
	ctx.begin_test("heal self, clear ally judgment and preserve the friendly effect")
	var ai := AI.new()
	ai.configure("hard")
	var obs := _observation()
	for player in obs.players: player.health = player.max_health
	obs.players[0].health = 2
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [{"name": "use_card", "card_id": 90, "definition_id": "taoyuanjieyi"}, {"name": "pass"}]}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "the user also receives global healing")
	obs.players[1].judgment = [{"card_id": 77, "definition_id": "lebusishu"}]
	req.actions[0] = {"name": "use_card", "card_id": 90, "definition_id": "guohechaiqiao", "targets": [2]}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "dismantle control from ally")
	req = {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["random_hand", "card:77"], "context": {"reason": "effect_dismantle_pick", "target_seat_id": 2}}
	ctx.eq(ai.choose(obs, req).payload.option, "card:77", "second window removes exactly the ally's delayed trick")
	obs.nullify_window = {"trick_face": {"definition_id": "guohechaiqiao"}, "trick_source_seat_id": 1, "target_seat_id": 2, "expected_effective": true}
	req = {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "min_count": 1, "max_count": 1, "can_pass": true, "card_candidates": [10], "context": {"reason": "nullify_window"}}
	ctx.check(ai.choose(obs, req).payload.get("pass", false), "let the ally's rescue trick resolve")
	ctx.end_test()

func _test_v10_finishes(ctx: RefCounted) -> void:
	ctx.begin_test("pressure Chunqiu, Quanjian armor, Wuyong awakening and spy terminal condition")
	var ai := AI.new()
	ai.configure("hard")
	var obs := _observation()
	obs.players[2].camp_id = "camp_rebel"
	obs.players[3].hero_runtime = {"skills": ["chunqiu"], "fortune": 9}
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [
		{"name": "use_card", "card_id": 11, "definition_id": "sha", "targets": [3]},
		{"name": "use_card", "card_id": 11, "definition_id": "sha", "targets": [4]}, {"name": "pass"}]}
	ctx.eq(ai.choose(obs, req).payload.targets, [3], "avoid funding a full-fortune enemy with eight new cards")
	obs.players[3].hero_runtime.fortune = 0
	ctx.eq(ai.choose(obs, req).payload.targets, [4], "finish the same enemy when their fortune runs out")
	obs.players[0].equipment = [{"card_id": 40, "definition_id": "qinggangjian"}]
	obs.players[3].equipment = [{"card_id": 41, "definition_id": "tengjia"}]
	var skill := {"kind_token": "CHOOSE_TARGETS", "candidates_visible": true, "min_targets": 1, "target_candidates": [3, 4], "context": {"reason": "qinbaisheng_quanjian"}}
	ctx.eq(ai.choose(obs, skill).payload.targets, [3], "Five played slashes cannot use the equipped Qinggang Sword")
	obs.players[0].hero_runtime = {"skills": ["yinren", "qibing"], "qibing_awakened": false}
	obs.players[0].ren_count = 4
	req.actions.remove_at(1)
	ctx.eq(ai.choose(obs, req).payload.action_kind, "pass", "bank the fifth mark over an ordinary nonlethal attack")
	obs.players[2].health = 1
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "take an immediate finish before banking")
	obs.players[0].identity_id = "spy"
	obs.players[0].camp_id = "camp_spy"
	var rescue := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "min_count": 1, "max_count": 1, "can_pass": true, "card_candidates": [12], "context": {"reason": "rescue_dying", "dying_seat_id": 2}}
	ctx.eq(ai.choose(obs, rescue).payload.card_ids, [12], "spy preserves the lord before the duel")
	for p in obs.players.slice(2): p.alive = false
	ctx.check(ai.choose(obs, rescue).payload.get("pass", false), "spy lets the lord fall in the final duel")
	ctx.end_test()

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
	ctx.begin_test("wine retention and usage: play phase vs dying rescue across tiers")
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
	
	# Discard phase: retains wine
	var req_discard := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "card_candidates": [10, 11], "min_count": 1, "max_count": 1, "context": {"reason": "discard_phase"}}
	var choice_disc := ai.choose(obs, req_discard)
	ctx.check(choice_disc.ok, "discard choice ok")
	ctx.eq(choice_disc.payload.card_ids, [11], "discards slash 11, retains wine 10")
	
	# Scenario 1: 1 HP, only Wine and Pass available (no follow-up attack).
	# Across easy, normal, hard: MUST choose pass, must NOT drink wine!
	var act_wine := {"name": "use_card", "definition_id": "jiu", "card_id": 10, "targets": [1]}
	var req_wine_only := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [act_wine, {"name": "pass"}], "context": {}}
	for tier in ["easy", "normal", "hard"]:
		var tier_ai := AI.new()
		tier_ai.configure(tier)
		var c_no_slash := tier_ai.choose(obs, req_wine_only)
		ctx.eq(c_no_slash.payload.action_kind, "pass", tier + " passes instead of drinking wine when having no slash")
	
	# Scenario 2: 1 HP, Wine + Slash present, but enemy has Renwang Shield against black slash (no effective attack).
	var obs_shield := obs.duplicate(true)
	obs_shield.players[2].equipment = [{"definition_id": "renwangdun"}] # Seat 3 has Renwang Shield
	var act_black_slash := {"name": "use_card", "definition_id": "sha", "card_id": 11, "targets": [3]}
	var req_blocked := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [act_wine, act_black_slash, {"name": "pass"}], "context": {}}
	for tier in ["easy", "normal", "hard"]:
		var tier_ai := AI.new()
		tier_ai.configure(tier)
		var c_blocked := tier_ai.choose(obs_shield, req_blocked)
		ctx.check(c_blocked.payload.action_kind != "use_card" or c_blocked.payload.card_id != 10, tier + " does not drink wine when slash is blocked by Renwang Shield")
	
	# Scenario 3: 1 HP, Wine + Slash present against 3-HP enemy (effective attack, but not a kill).
	# Normal & Hard attack with slash directly without wasting the survival wine.
	var req_effective := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [act_wine, act_black_slash, {"name": "pass"}], "context": {}}
	var hard_ai := AI.new()
	hard_ai.configure("hard")
	var c_eff := hard_ai.choose(obs, req_effective)
	ctx.eq(c_eff.payload.action_kind, "use_card", "hard chooses to attack")
	ctx.eq(c_eff.payload.card_id, 11, "hard attacks with slash directly without drinking survival wine at 1 HP")
	
	# Scenario 4: 1 HP, Wine + Slash present against 2-HP enemy (clear lethal kill opportunity!).
	# Wine boost (+1) deals 2 damage, securing the kill. AI should proactively drink wine.
	var obs_kill := obs.duplicate(true)
	obs_kill.players[2].health = 2 # Enemy seat 3 has 2 HP
	for tier in ["easy", "normal", "hard"]:
		var tier_ai := AI.new()
		tier_ai.configure(tier)
		var c_kill := tier_ai.choose(obs_kill, req_effective)
		ctx.eq(c_kill.payload.action_kind, "use_card", tier + " uses card for kill opportunity")
		ctx.eq(c_kill.payload.card_id, 10, tier + " drinks wine first to secure kill on 2-HP enemy")
	
	# Scenario 5: Dying self-rescue. Observer at 0 HP (dying).
	# Has both Wine (10) and Peach (12). AI rescues self with Wine first, saving Peach.
	var obs_dying := obs.duplicate(true)
	obs_dying.players[0].health = 0
	obs_dying.own_hand = [{"card_id": 10, "definition_id": "jiu"}, {"card_id": 12, "definition_id": "tao"}]
	var req_rescue := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "card_candidates": [10, 12], "min_count": 1, "max_count": 1, "context": {"reason": "rescue_dying", "dying_seat_id": 1}}
	for tier in ["normal", "hard"]:
		var tier_ai := AI.new()
		tier_ai.configure(tier)
		var c_rescue := tier_ai.choose(obs_dying, req_rescue)
		ctx.eq(c_rescue.payload.card_ids, [10], tier + " rescues self using wine before peach")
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
	obs.public_events = [{"seq": 10, "type": "PHASE_ACTION", "payload": {"action": "fixture_request"}}]
	var req_targets := {"kind_token": "CHOOSE_TARGETS", "candidates_visible": true, "target_candidates": [2, 5], "min_targets": 1, "max_targets": 1, "context": {"reason": "wuyong_songyoufeng_target"}}
	obs.public_events = [{"seq": 11, "type": "PHASE_ACTION", "payload": {"action": "fixture_target_prompt"}}]
	var choice_t := ai.choose(obs, req_targets)
	ctx.eq(choice_t.payload.targets, [], "targets filtered to empty")
	ctx.check(ai.cancelled_actions.has("songyoufeng"), "recorded cancellation")
	
	# Public events sequence advances to 12 (as normal inquiry/cancel events occur)
	obs.public_events = [{"seq": 12, "type": "PHASE_ACTION", "payload": {"action": "fixture_cancel_complete"}}]
	var choice2 := ai.choose(obs, req_action)
	ctx.eq(choice2.payload.action_kind, "pass", "does not repeat songyoufeng after public event progress")
	
	# Also verify inserted response (like nullify_window pass) does not corrupt cancelled_actions
	var nullify_req := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "can_pass": true, "card_candidates": [10], "min_count": 1, "max_count": 1, "context": {"reason": "nullify_window"}}
	obs["nullify_window"] = {"trick_face": {"definition_id": "lebusishu"}, "target_seat_id": 4, "expected_effective": true}
	var inserted_choice := ai.choose(obs, nullify_req)
	ctx.check(inserted_choice.payload.get("pass", false), "passes inserted nullify on enemy")
	ctx.check(not ai.cancelled_actions.has("pass"), "inserted response pass does not falsely blacklist unrelated action")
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

func _test_option_dispatch_fixes(ctx: RefCounted) -> void:
	ctx.begin_test("option dispatch: baguazhen activation, dismantle/snatch value pick, fire conversion")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1, "round": 2,
		"public_events": [], "own_hand": [], "own_hand_card_ids": [],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "loyalist", "alive": true, "health": 4, "max_health": 4, "hand_count": 1, "equipment": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 5, "max_health": 5, "hand_count": 3, "equipment": []},
			{"seat_id": 3, "camp_id": "", "identity_id": "", "alive": true, "health": 4, "max_health": 4, "hand_count": 4, "equipment": [{"card_id": 83, "definition_id": "baiyinshizi"}], "judgment": [], "treasure": []},
			{"seat_id": 4, "camp_id": "", "identity_id": "", "alive": true, "health": 4, "max_health": 4, "hand_count": 4, "equipment": [{"card_id": 60, "definition_id": "tengjia"}], "judgment": [], "treasure": []},
			{"seat_id": 5, "camp_id": "", "identity_id": "", "alive": true, "health": 4, "max_health": 4, "hand_count": 1, "equipment": [{"card_id": 70, "definition_id": "dilu"}], "judgment": [], "treasure": []}
		]
	}
	var bazh := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["decline", "use_baguazhen"], "context": {"reason": "baguazhen_confirm"}}
	var bazh_res := ai.choose(obs, bazh)
	ctx.eq(bazh_res.payload.option, "use_baguazhen", "baguazhen confirm activates the free judgement")
	var cixiong := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["activate_cixiong_shuang_gu_jian", "decline"], "context": {"reason": "cixiongshuangguijian_confirm"}}
	ctx.eq(ai.choose(obs, cixiong).payload.option, "activate_cixiong_shuang_gu_jian", "cixiong weapon confirm still activates")
	var dismantle := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["card:83", "random_hand"], "context": {"reason": "effect_dismantle_pick", "target_seat_id": 3}}
	ctx.eq(ai.choose(obs, dismantle).payload.option, "card:83", "dismantle prefers visible armour over a 4-card hand")
	var snatch := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["card:70", "random_hand"], "context": {"reason": "effect_snatch_pick", "target_seat_id": 5}}
	ctx.eq(ai.choose(obs, snatch).payload.option, "random_hand", "snatch prefers a lone hand card over a mount")
	var convert := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["convert_to_fire", "keep_normal"], "context": {"reason": "zhuqueyushan_convert", "target_seat_id": 4}}
	ctx.eq(ai.choose(obs, convert).payload.option, "convert_to_fire", "fire conversion against tengjia")
	var keep := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["convert_to_fire", "keep_normal"], "context": {"reason": "zhuqueyushan_convert", "target_seat_id": 3}}
	ctx.eq(ai.choose(obs, keep).payload.option, "keep_normal", "normal slash kept when fire has no benefit")
	ctx.end_test()

func _test_public_belief_inference(ctx: RefCounted) -> void:
	ctx.begin_test("hard belief: public aggression and rescue events move relations and block neutral aggression")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_8", "observer_seat_id": 1, "round": 3,
		"own_hand_card_ids": [10], "own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"public_events": [
			{"seq": 1, "type": "DAMAGE_APPLIED", "payload": {"source_seat_id": 3, "target_seat_id": 2, "amount": 1, "cause": "slash"}},
			{"seq": 2, "type": "DAMAGE_APPLIED", "payload": {"source_seat_id": 3, "target_seat_id": 2, "amount": 1, "cause": "slash"}},
			{"seq": 3, "type": "HEALTH_RECOVERED", "payload": {"source_seat_id": 4, "target_seat_id": 2, "amount": 1, "cause": "rescue_tao"}},
			{"seq": 4, "type": "HEALTH_RECOVERED", "payload": {"source_seat_id": 4, "target_seat_id": 2, "amount": 1, "cause": "rescue_tao"}}
		],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "loyalist", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 1, "equipment": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5, "hand_count": 2, "equipment": []},
			{"seat_id": 3, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 4, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 5, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 6, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 7, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 8, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []}
		]
	}
	ai._learn(obs)
	ctx.check(ai._relation(3, obs) > 0.5, "repeated lord damage makes the actor a hard enemy")
	ctx.check(ai._relation(4, obs) < -0.5, "repeated lord rescue makes the actor a hard friend")
	ctx.eq(ai._known_friend(4, obs), true, "inferred lord helper counts as a known friend")
	ctx.eq(ai._known_friend(3, obs), false, "inferred lord attacker is not a friend")
	var actions := [
		{"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [5]},
		{"name": "pass"}
	]
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": actions, "context": {}}
	ctx.eq(ai.choose(obs, req).payload.action_kind, "use_card", "lord camp attacks an anonymous seat when rebels are the majority of unknowns")
	var rebel_obs: Dictionary = obs.duplicate(true)
	var rebel_players: Array = rebel_obs.players.duplicate(true)
	rebel_players[0]["camp_id"] = "camp_rebel"
	rebel_players[0]["identity_id"] = "rebel"
	rebel_obs.players = rebel_players
	rebel_obs.own_hand = [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}]
	var rebel_ai := AI.new()
	rebel_ai.configure("hard")
	ctx.eq(rebel_ai.choose(rebel_obs, req).payload.action_kind, "pass", "rebel passes instead of hitting a likely ally among unknowns")
	var actions2 := [
		{"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [3]},
		{"name": "pass"}
	]
	var req2 := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": actions2, "context": {}}
	ctx.eq(ai.choose(obs, req2).payload.action_kind, "use_card", "hard attacks the inferred rebel")
	ctx.eq(ai.choose(obs, req2).payload.targets, [3], "hard attack keeps the inferred rebel target")
	ctx.end_test()

func _test_spy_plan_hard(ctx: RefCounted) -> void:
	ctx.begin_test("hard spy relation stays on the handover v6 semantics after the v7 spy plan was reverted")
	var ai := AI.new()
	ai.configure("hard")
	var players := [
		{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 2, "max_health": 5, "hand_count": 2, "equipment": []},
		{"seat_id": 2, "camp_id": "camp_rebel", "identity_id": "rebel", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
		{"seat_id": 3, "camp_id": "camp_lord", "identity_id": "loyalist", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
		{"seat_id": 4, "camp_id": "camp_spy", "identity_id": "spy", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
		{"seat_id": 5, "camp_id": "", "identity_id": "", "is_lord": false, "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []}
	]
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 4, "round": 4,
		"own_hand": [], "own_hand_card_ids": [], "public_events": [], "players": players
	}
	ai._learn(obs)
	ctx.check(ai._relation(1, obs) < 0, "spy shields a low-hp lord (v6 semantics)")
	ctx.check(ai._relation(2, obs) > 0, "spy treats a revealed rebel as an enemy (v6 semantics)")
	ctx.check(ai._relation(5, obs) > 0, "spy keeps a positive relation to no-information seats (v6 semantics)")
	var players_1v1: Array = players.duplicate(true)
	players_1v1[1].alive = false
	players_1v1[2].alive = false
	players_1v1[4].alive = false
	var obs_1v1 := obs.duplicate(true)
	obs_1v1.players = players_1v1
	ctx.eq(ai._relation(1, obs_1v1), 1.0, "1v1 with the lord is always an enemy duel")
	ctx.end_test()

func _test_zero_damage_attack_avoidance(ctx: RefCounted) -> void:
	ctx.begin_test("attack discipline: no wasted damage against tengjia/renwangdun, normal tier still attacks")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1, "round": 3,
		"public_events": [], "own_hand_card_ids": [10],
		"own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "loyalist", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 5, "max_health": 5, "hand_count": 2, "equipment": []},
			{"seat_id": 3, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": [{"card_id": 60, "definition_id": "tengjia"}]},
			{"seat_id": 4, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": []},
			{"seat_id": 5, "camp_id": "", "identity_id": "", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []}
		]
	}
	var actions := [
		{"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [3]},
		{"name": "pass"}
	]
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": actions, "context": {}}
	var hard_ai := AI.new()
	hard_ai.configure("hard")
	ctx.eq(hard_ai.choose(obs, req).payload.action_kind, "pass", "hard does not slash a tengjia target with a normal slash")
	var actions2 := [
		{"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [4]},
		{"name": "pass"}
	]
	var req2 := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": actions2, "context": {}}
	var normal_ai := AI.new()
	normal_ai.configure("normal")
	ctx.eq(normal_ai.choose(obs, req2).payload.action_kind, "use_card", "normal tier still attacks an exposed rebel")
	ctx.eq(hard_ai.choose(obs, req2).payload.targets, [4], "hard attacks the exposed rebel as well")
	ctx.eq(normal_ai.choose(obs, req).payload.action_kind, "pass", "normal tier also skips a tengjia slash")
	ctx.end_test()

func _test_card_value_and_wine_economy(ctx: RefCounted) -> void:
	ctx.begin_test("card economy: tao value uses max health, wine kept without an effective bonus")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1, "round": 3,
		"public_events": [], "own_hand_card_ids": [10, 11, 12],
		"own_hand": [
			{"card_id": 10, "definition_id": "tao", "suit": 2, "rank": 3},
			{"card_id": 11, "definition_id": "jiu", "suit": 3, "rank": 9},
			{"card_id": 12, "definition_id": "shan", "suit": 1, "rank": 2}
		],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "loyalist", "alive": true, "health": 3, "max_health": 4, "hand_count": 3, "equipment": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 4, "max_health": 5, "hand_count": 2, "equipment": []},
			{"seat_id": 3, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 2, "max_health": 4, "hand_count": 2, "equipment": [{"card_id": 61, "definition_id": "baiyinshizi"}]},
			{"seat_id": 4, "camp_id": "", "identity_id": "", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 5, "camp_id": "", "identity_id": "", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []}
		]
	}
	ctx.eq(ai._card_value(10, obs), 55.0, "tao discard value uses max_health - health, not a fixed 5 hp")
	var wine_action := {"name": "use_card", "definition_id": "jiu", "card_id": 11, "targets": []}
	var actions := [
		wine_action,
		{"name": "use_card", "definition_id": "sha", "card_id": 13, "targets": [3]},
		{"name": "pass"}
	]
	var obs2 := obs.duplicate(true)
	obs2.own_hand.append({"card_id": 13, "definition_id": "sha", "suit": 0, "rank": 5})
	obs2.own_hand_card_ids.append(13)
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": actions, "context": {}}
	ctx.check(ai._action_score(wine_action, obs2, req) < 0.0, "wine is rejected when baiyinshizi caps the boost and no kill is possible")
	ctx.check(ai._action_score(wine_action, obs2, req) == -20.0, "wine rejection keeps the fixed non-effective penalty")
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
	ctx.eq(copy.registry.controllers[1].get_script().resource_path, "res://archive/独立审计与策略返修/F6_Bot策略优化交付_20261018/baseline_materials/baseline_difficulty_ai_controller.gd", "restores exact baseline script without silent replacement")
	frozen.close()
	copy.close()
	
	var new_ai: RefCounted = AI.new()
	new_ai.configure("hard")
	var new_snap: Dictionary = new_ai.snapshot()
	ctx.eq(new_snap.get("policy_version"), "12", "new AI policy has version 12")
	var v11_snap := new_snap.duplicate(true)
	v11_snap.policy_version = "11"
	var v11_restored := Registry.from_snapshot({1: v11_snap}, [1])
	ctx.check(v11_restored.ok and v11_restored.registry.controllers[1].get_script().resource_path == Registry.FROZEN11_DIFFICULTY_PATH, "v11 restores its original controller")
	var public_ai := Registry.DifficultyPublicAI.new()
	public_ai.configure("hard", 42)
	var public_save := public_ai.snapshot()
	var public_restore := Registry.from_snapshot({1: public_save}, [1])
	ctx.check(public_restore.ok, "revised public policy can be restored")
	if public_restore.ok:
		ctx.eq(public_restore.registry.controllers[1].snapshot(), public_save, "public policy preserves its version and settings")
	var v10_snap := new_snap.duplicate(true)
	v10_snap.policy_version = "10"
	var v10_restored := Registry.from_snapshot({1: v10_snap}, [1])
	ctx.check(v10_restored.ok and v10_restored.registry.controllers[1].get_script().resource_path == Registry.FROZEN10_DIFFICULTY_PATH, "v10 save uses original strategy")
	var v9_snap := new_snap.duplicate(true)
	v9_snap["policy_version"] = "9"
	var v9_restored := Registry.from_snapshot({1: v9_snap}, [1])
	ctx.check(v9_restored.ok, "v9 save remains readable")
	ctx.eq(v9_restored.registry.controllers[1].get_script().resource_path, Registry.FROZEN9_DIFFICULTY_PATH, "v9 restores the frozen policy")
	var v8_snap := new_snap.duplicate(true)
	v8_snap["policy_version"] = "8"
	var v8_restored := Registry.from_snapshot({1: v8_snap}, [1])
	ctx.check(v8_restored.ok, "v8 save remains readable")
	ctx.eq(v8_restored.registry.controllers[1].get_script().resource_path, Registry.FROZEN8_DIFFICULTY_PATH, "v8 restores the frozen policy")

	# v7 archive snapshot must restore its own frozen script, never v8 silently.
	var r7_snap := {"policy_id": "difficulty-visible", "policy_version": "7", "type": "ai", "schema": "f6-ai-1", "difficulty": "hard", "think_delay_ms": 0, "decisions": 0, "event_cursor": 0, "lord_tendency": {}, "cancelled_actions": {}, "last_attempted_action": "", "last_attempted_state_key": ""}
	var r7_res: Dictionary = Registry.from_snapshot({1: r7_snap}, [1])
	ctx.check(r7_res.ok, "loaded v7 snapshot successfully")
	ctx.eq(r7_res.registry.controllers[1].get_script().resource_path, "res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v7_difficulty_ai_controller.gd", "restores exact version 7 script without silent replacement")

	# v6 handover snapshot must restore its own frozen script, never v7 silently.
	var r6_snap := {"policy_id": "difficulty-visible", "policy_version": "6", "type": "ai", "schema": "f6-ai-1", "difficulty": "hard", "think_delay_ms": 0, "decisions": 0, "event_cursor": 0, "lord_tendency": {}, "cancelled_actions": {}, "last_attempted_action": "", "last_attempted_state_key": ""}
	var r6_res: Dictionary = Registry.from_snapshot({1: r6_snap}, [1])
	ctx.check(r6_res.ok, "loaded handover (version 6) snapshot successfully")
	ctx.eq(r6_res.registry.controllers[1].get_script().resource_path, "res://archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v6_difficulty_ai_controller.gd", "restores exact version 6 script without silent replacement")
	
	# Verify version 5 archive restores exact version 5 script without silent replacement
	var r3_snap := {"policy_id": "difficulty-visible", "policy_version": "5", "type": "ai", "schema": "f6-ai-1", "difficulty": "hard", "think_delay_ms": 0, "decisions": 0, "event_cursor": 0, "lord_tendency": {}, "cancelled_actions": {}, "last_attempted_action": "", "last_attempted_state_key": ""}
	var r3_res: Dictionary = Registry.from_snapshot({1: r3_snap}, [1])
	ctx.check(r3_res.ok, "loaded rework 3 (version 5) snapshot successfully")
	ctx.eq(r3_res.registry.controllers[1].get_script().resource_path, "res://archive/独立审计与策略返修/F6_Bot策略第三轮返修交付_20261019/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", "restores exact version 5 script without silent replacement")
	
	# Verify version 4 archive restores exact version 4 script without silent replacement
	var r2_snap := {"policy_id": "difficulty-visible", "policy_version": "4", "type": "ai", "schema": "f6-ai-1", "difficulty": "hard", "think_delay_ms": 0, "decisions": 0, "event_cursor": 0, "lord_tendency": {}, "cancelled_actions": {}, "last_attempted_action": "", "last_attempted_state_key": ""}
	var r2_res: Dictionary = Registry.from_snapshot({1: r2_snap}, [1])
	ctx.check(r2_res.ok, "loaded rework 2 (version 4) snapshot successfully")
	ctx.eq(r2_res.registry.controllers[1].get_script().resource_path, "res://archive/独立审计与策略返修/F6_Bot策略第二轮返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", "restores exact version 4 script without silent replacement")
	
	# Verify version 3 archive restores exact version 3 script without silent replacement
	var r1_snap := {"policy_id": "difficulty-visible", "policy_version": "3", "type": "ai", "schema": "f6-ai-1", "difficulty": "hard", "think_delay_ms": 0, "decisions": 0, "event_cursor": 0, "lord_tendency": {}, "cancelled_actions": {}, "last_attempted_action": "", "last_attempted_state_key": ""}
	var r1_res: Dictionary = Registry.from_snapshot({1: r1_snap}, [1])
	ctx.check(r1_res.ok, "loaded rework 1 (version 3) snapshot successfully")
	ctx.eq(r1_res.registry.controllers[1].get_script().resource_path, "res://archive/独立审计与策略返修/F6_Bot策略返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", "restores exact version 3 script without silent replacement")
	
	# Corrupted snapshot field validations & atomic state protection
	var original_state: Dictionary = new_ai.snapshot()
	
	# 1. cancelled_actions as a String (Codex issue 2 reproduction)
	var bad_cancelled_str: Dictionary = original_state.duplicate(true)
	bad_cancelled_str["cancelled_actions"] = "invalid_string"
	bad_cancelled_str["difficulty"] = "normal"
	bad_cancelled_str["decisions"] = 999
	ctx.eq(new_ai.restore(bad_cancelled_str), false, "rejects string cancelled_actions")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after string cancelled_actions rejection")
	
	# 2. cancelled_actions with non-string key or value
	var bad_cancelled_key: Dictionary = original_state.duplicate(true)
	bad_cancelled_key["cancelled_actions"] = {123: "key"}
	ctx.eq(new_ai.restore(bad_cancelled_key), false, "rejects integer key in cancelled_actions")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after invalid cancelled key")
	
	var bad_cancelled_val: Dictionary = original_state.duplicate(true)
	bad_cancelled_val["cancelled_actions"] = {"songyoufeng": 123}
	ctx.eq(new_ai.restore(bad_cancelled_val), false, "rejects integer value in cancelled_actions")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after invalid cancelled value")
	
	# 3. last_attempted_action / last_attempted_state_key type errors
	var bad_act_type: Dictionary = original_state.duplicate(true)
	bad_act_type["last_attempted_action"] = 123
	ctx.eq(new_ai.restore(bad_act_type), false, "rejects integer last_attempted_action")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after bad act type")
	
	var bad_key_type: Dictionary = original_state.duplicate(true)
	bad_key_type["last_attempted_state_key"] = true
	ctx.eq(new_ai.restore(bad_key_type), false, "rejects boolean last_attempted_state_key")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after bad key type")
	
	# 4. Correlation mismatch: action without key or key without action
	var mismatch_act: Dictionary = original_state.duplicate(true)
	mismatch_act["last_attempted_action"] = "songyoufeng"
	mismatch_act["last_attempted_state_key"] = ""
	ctx.eq(new_ai.restore(mismatch_act), false, "rejects action present but state key empty")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after correlation mismatch")
	
	var mismatch_key: Dictionary = original_state.duplicate(true)
	mismatch_key["last_attempted_action"] = ""
	mismatch_key["last_attempted_state_key"] = "some_state_key"
	ctx.eq(new_ai.restore(mismatch_key), false, "rejects action empty but state key present")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after correlation mismatch")
	
	# 5. Cancelled actions key correlation mismatch
	var mismatch_cancelled: Dictionary = original_state.duplicate(true)
	mismatch_cancelled["cancelled_actions"] = {"songyoufeng": "key_A"}
	mismatch_cancelled["last_attempted_action"] = "songyoufeng"
	mismatch_cancelled["last_attempted_state_key"] = "key_B"
	ctx.eq(new_ai.restore(mismatch_cancelled), false, "rejects cancelled action key mismatch with last_attempted_state_key")
	ctx.eq(new_ai.snapshot(), original_state, "state unchanged after cancelled correlation mismatch")

	# 6. Tampered policy version
	var tampered: Dictionary = new_snap.duplicate(true)
	tampered["policy_version"] = "99"
	var reg_res: Dictionary = Registry.from_snapshot({1: tampered}, [1])
	ctx.eq(reg_res.ok, false, "rejects tampered policy version 99")
	ctx.end_test()

func _test_hero_countermeasures_fangfei_and_boqing(ctx: RefCounted) -> void:
	ctx.begin_test("hero countermeasures: round-1 fangfei immunity and boqing huijian lebusishu immunity")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1, "round": 1,
		"public_events": [], "own_hand_card_ids": [10, 11, 12],
		"own_hand": [
			{"card_id": 10, "definition_id": "guohechaiqiao", "suit": 0, "rank": 3},
			{"card_id": 11, "definition_id": "lebusishu", "suit": 1, "rank": 6},
			{"card_id": 12, "definition_id": "sha", "suit": 0, "rank": 7}
		],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "loyalist", "alive": true, "health": 4, "max_health": 4, "hand_count": 3, "equipment": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 5, "max_health": 5, "hand_count": 3, "equipment": []},
			{"seat_id": 3, "camp_id": "camp_rebel", "identity_id": "rebel", "hero_id": "fangfei_xianzi", "alive": true, "health": 3, "max_health": 3, "hand_count": 3, "equipment": [], "hero_runtime": {"skills": ["qinggui_guanghuan"]}},
			{"seat_id": 4, "camp_id": "camp_rebel", "identity_id": "rebel", "hero_id": "boqing", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": [], "hero_runtime": {"skills": ["huijian"]}},
			{"seat_id": 5, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []}
		]
	}
	# Hard tier avoids targeting round-1 Fangfei with guohechaiqiao
	var req_chai := {
		"kind_token": "CHOOSE_ACTION", "candidates_visible": true,
		"actions": [
			{"name": "use_card", "definition_id": "guohechaiqiao", "card_id": 10, "targets": [3]},
			{"name": "use_card", "definition_id": "guohechaiqiao", "card_id": 10, "targets": [5]},
			{"name": "pass"}
		],
		"context": {}
	}
	var res_chai := ai.choose(obs, req_chai)
	ctx.eq(res_chai.payload.targets, [5], "dismantle targets exposed rebel 5 instead of immune fangfei in round 1")
	
	# Hard tier avoids lebusishu on Boqing (immune via huijian)
	var req_le := {
		"kind_token": "CHOOSE_ACTION", "candidates_visible": true,
		"actions": [
			{"name": "use_card", "definition_id": "lebusishu", "card_id": 11, "targets": [4]},
			{"name": "use_card", "definition_id": "lebusishu", "card_id": 11, "targets": [5]},
			{"name": "pass"}
		],
		"context": {}
	}
	var res_le := ai.choose(obs, req_le)
	ctx.eq(res_le.payload.targets, [5], "lebusishu targets exposed rebel 5 instead of immune boqing")
	ctx.end_test()

func _test_hero_countermeasures_qinbaisheng_tongfeng(ctx: RefCounted) -> void:
	ctx.begin_test("hero countermeasures: lord avoids striking fatal blow on qinbaisheng to dodge tongfeng flip")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1, "round": 2,
		"public_events": [], "own_hand_card_ids": [10],
		"own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 4, "max_health": 5, "hand_count": 2, "equipment": [], "flags": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "loyalist", "alive": true, "health": 2, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 3, "camp_id": "camp_rebel", "identity_id": "rebel", "hero_id": "qinbaisheng", "alive": true, "health": 1, "max_health": 3, "hand_count": 0, "equipment": [], "hero_runtime": {"skills": ["tongfeng"]}},
			{"seat_id": 4, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 5, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 2, "equipment": []}
		]
	}
	var req := {
		"kind_token": "CHOOSE_ACTION", "candidates_visible": true,
		"actions": [
			{"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [3]},
			{"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [4]},
			{"name": "pass"}
		],
		"context": {}
	}
	var res := ai.choose(obs, req)
	ctx.eq(res.payload.targets, [4], "healthy lord attacks rebel 4 to avoid tongfeng lethal penalty on qinbaisheng")
	
	# In 1v1 duel, lord finishes off qinbaisheng to take immediate victory
	var obs_1v1 := obs.duplicate(true)
	var p1v1 := [
		{"seat_id": 1, "camp_id": "camp_lord", "identity_id": "lord", "is_lord": true, "alive": true, "health": 4, "max_health": 5, "hand_count": 2, "equipment": []},
		{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "loyalist", "alive": false, "health": 0, "max_health": 4, "hand_count": 0},
		{"seat_id": 3, "camp_id": "camp_rebel", "identity_id": "rebel", "hero_id": "qinbaisheng", "alive": true, "health": 1, "max_health": 3, "hand_count": 0, "equipment": [], "hero_runtime": {"skills": ["tongfeng"]}},
		{"seat_id": 4, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": false, "health": 0, "max_health": 4, "hand_count": 0},
		{"seat_id": 5, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": false, "health": 0, "max_health": 4, "hand_count": 0}
	]
	obs_1v1.players = p1v1
	var res_1v1 := ai.choose(obs_1v1, req)
	ctx.eq(res_1v1.payload.targets, [3], "lord finishes qinbaisheng in 1v1 for game-ending victory")
	ctx.end_test()

func _test_hero_countermeasures_longgong_and_honglian(ctx: RefCounted) -> void:
	ctx.begin_test("Dragon Armor uses the judgment colour independently of the attack")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1, "round": 2,
		"public_events": [], "own_hand_card_ids": [10, 11],
		"own_hand": [
			{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7},
			{"card_id": 11, "definition_id": "sha", "suit": 1, "rank": 8}
		],
		"players": [
			{"seat_id": 1, "camp_id": "camp_rebel", "identity_id": "rebel", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "equipment": []},
			{"seat_id": 2, "camp_id": "camp_lord", "identity_id": "lord", "hero_id": "longgong", "is_lord": true, "alive": true, "health": 2, "max_health": 2, "hand_count": 2, "equipment": [], "hero_runtime": {"skills": ["longjia"]}}
		]
	}
	var act_black := {"name": "use_card", "definition_id": "sha", "card_id": 10, "targets": [2]}
	var act_red := {"name": "use_card", "definition_id": "sha", "card_id": 11, "targets": [2]}
	var req := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "actions": [act_black, act_red, {"name": "pass"}], "context": {}}
	var score_b := ai._action_score(act_black, obs, req)
	var score_r := ai._action_score(act_red, obs, req)
	ctx.eq(score_r, score_b, "otherwise identical red and black slashes have equal value against longjia")
	ctx.end_test()
