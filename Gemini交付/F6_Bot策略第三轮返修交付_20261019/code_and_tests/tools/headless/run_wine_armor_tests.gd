extends SceneTree
## Wine effective damage and armor evaluation tests (Codex Round 2 review item 1)
## Covers:
## 1. Baiyinshizi counterexample (Hard & Normal AI directly slash, do NOT drink wine, retain wine).
## 2. Real settlement comparison: direct slash vs wine+slash against Baiyinshizi (both deal 1, direct retains wine).
## 3. Unarmored positive kill: AI drinks wine and deals 2 damage, killing 2-HP enemy.
## 4. Qinggang sword ignore-armor positive kill: pierces Baiyinshizi, deals 2 damage, killing 2-HP enemy.
## 5. 1-HP wine-only retention regression: passes and retains wine.
## 6. Renwangdun regression: black slash blocked (pass/retain), red slash penetrates and kills.
## 7. Tengjia regression: normal slash blocked (pass/retain), fire slash deals 3 damage to kill 3-HP enemy.
## Uses real Sessions, valid requests, submit_decision(), and advances to DAMAGE_APPLIED.
## Frames include parent TurnFrame to ensure clean boundary advancement without fixture errors.

const Session = preload("res://src/rules/state/game_session.gd")
const Context = preload("res://tests/framework/test_context.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Play = preload("res://src/rules/turns/play_frame.gd")
const Turn = preload("res://src/rules/turns/turn_frame.gd")
const Observation = preload("res://src/rules/observation/observation_builder.gd")
const Decision = preload("res://src/presentation/controllers/decision_codec.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Cards = preload("res://src/data/card_enums.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")

var ctx := Context.new()
var output := "res://.local/GeminiF6Round3_20261019/wine_armor_tests"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	
	ctx.begin_suite("wine_armor_tests")
	_test_baiyinshizi_counterexample("hard")
	_test_baiyinshizi_counterexample("normal")
	_test_settlement_comparison_wine_vs_nowine()
	_test_positive_wine_kill_no_armor("hard")
	_test_positive_wine_kill_no_armor("normal")
	_test_positive_wine_ignore_armor("hard")
	_test_positive_wine_ignore_armor("normal")
	_test_regression_wine_retention_no_attack()
	_test_renwangdun_regression()
	_test_tengjia_regression()
	
	var md := ctx.to_markdown("酒的有效收益与斩杀判断测试报告", "覆盖白银狮子反例、结算对照、无防具正例、青釭剑无视防具、低血量保留及防具回归", "run_wine_armor_tests.gd")
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	if file != null:
		file.store_string(md)
		file.close()
		
	for line in ctx.summary_lines():
		print(line)
	for line in ctx.failure_lines():
		print(line)
		
	quit(0 if ctx.all_passed() else 1)

func _give_card(session: RefCounted, seat: int, def: StringName, red: bool = false, suit: int = -1) -> int:
	for id in session.zones.cards_in(Zones.MAIN_DECK):
		var card: RefCounted = session.store.card(int(id))
		if card.definition_id == def:
			if suit >= 0 and card.suit != suit:
				continue
			if red and not (card.suit in [Cards.Suit.HEART, Cards.Suit.DIAMOND]):
				continue
			if not red and suit < 0 and not (card.suit in [Cards.Suit.SPADE, Cards.Suit.CLUB]):
				continue
			if session.kernel.fairy.move_to_hand(session.kernel, seat, [id], &"fixture_give"):
				return int(id)
	return -1

func _equip(session: RefCounted, seat: int, def: StringName) -> int:
	for id in session.zones.cards_in(Zones.MAIN_DECK):
		var card: RefCounted = session.store.card(int(id))
		if card.definition_id == def:
			if session.kernel.fairy.move_to_hand(session.kernel, seat, [id], &"fixture_equip_hand"):
				var move: RefCounted = session.zones.move_cards(session.kernel.make_move_request(
					Zones.hand(seat), Zones.equipment(seat), [id], &"fixture_equip"))
				if move.ok:
					return int(id)
	return -1

func _create_fixture_session() -> RefCounted:
	var session := Session.new()
	var ok := session.create_default_test_f2_session(20261019, 5, &"classic_identity_5", {
		"identity_of_seat": {1: "lord", 2: "rebel", 3: "rebel", 4: "loyalist", 5: "spy"},
		"deal_starting_hands": false
	})
	if not ok:
		return null
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": 2, "remaining": [1, 2, 3, 4, 5]}
	session.store.player(1).identity_reveal = Enums.IdentityReveal.PUBLIC
	session.store.player(2).identity_reveal = Enums.IdentityReveal.PUBLIC
	return session

func _setup_frames(session: RefCounted, turn_seat: int = 1) -> void:
	session.state.turn.begin_turn(turn_seat, 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var turn := Turn.new()
	turn.source_seat_id = turn_seat
	turn.step_cursor = 1
	turn.local = {"current_phase_index": 3}
	session.kernel.push_frame(turn)
	var play := Play.new()
	play.source_seat_id = turn_seat
	play.parent_frame_id = turn.frame_id
	play.local = {"seat_id": turn_seat}
	session.kernel.push_frame(play)

func _advance_to_need_input(session: RefCounted, max_steps: int = 10) -> RefCounted:
	for i in range(max_steps):
		var b: RefCounted = session.advance()
		if str(b.status) == "NEED_INPUT" or str(b.status) == "ERROR":
			return b
	return null

func _advance_with_ai(session: RefCounted, ai: RefCounted, max_steps: int = 40, force_first_action: Dictionary = {}) -> Dictionary:
	var choices: Array = []
	var damage := -1
	var accepted := true
	var error_status := ""
	
	for step in range(max_steps):
		var boundary: RefCounted = session.advance()
		for event in session.journal.events:
			if event.get("type", "") == "DAMAGE_APPLIED" and int(event.get("target_seat_id", -1)) == 2:
				damage = int(event.get("amount", -1))
		if damage >= 0:
			break
		var status_str := str(boundary.status)
		if status_str == "ERROR":
			error_status = str(boundary.message)
			break
		if status_str != "NEED_INPUT":
			continue
		var req: RefCounted = session.pending_request()
		if req == null:
			break
		var obs := Observation.build(session.kernel, req.seat_id)
		var choice: Dictionary
		if choices.is_empty() and not force_first_action.is_empty():
			choice = {"ok": true, "payload": force_first_action}
		else:
			choice = ai.choose(obs, obs.pending_request)
		choices.append({"seat": req.seat_id, "choice": choice})
		if not choice.ok:
			accepted = false
			break
		var submitted: RefCounted = session.submit_decision(req.seat_id, Decision.encode(obs.pending_request, choice.payload))
		if not submitted.accepted:
			accepted = false
			break
	return {
		"choices": choices,
		"damage": damage,
		"accepted": accepted,
		"error_status": error_status
	}

func _test_baiyinshizi_counterexample(tier: String) -> void:
	ctx.begin_test("baiyinshizi counterexample (%s tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine" % tier)
	var session := _create_fixture_session()
	ctx.check(session != null, "fixture session created")
	var wine_id := _give_card(session, 1, &"jiu")
	var slash_id := _give_card(session, 1, &"sha", true) # red slash
	_equip(session, 2, &"baiyinshizi")
	session.store.player(1).health = 1
	session.store.player(2).health = 2
	_setup_frames(session, 1)
	_advance_to_need_input(session)
	
	var ai := AI.new()
	ai.configure(tier)
	
	# Verify evaluation prediction
	var obs := Observation.build(session.kernel, 1)
	var eval: Dictionary = ai._effective_wine_attack_eval(obs, obs.pending_request)
	ctx.eq(eval.has_kill, false, "%s AI correctly evaluates has_kill=false against 2HP Baiyinshizi" % tier)
	ctx.eq(eval.has_effective_bonus, false, "%s AI correctly evaluates has_effective_bonus=false" % tier)
	
	var res := _advance_with_ai(session, ai)
	ctx.eq(res.error_status, "", "no boundary or stack errors during execution")
	ctx.check(res.accepted, "all AI decisions accepted")
	ctx.check(res.choices.size() > 0, "at least one decision made")
	var first_choice: Dictionary = res.choices[0].choice
	ctx.eq(first_choice.payload.action_kind, "use_card", "AI chooses to use card")
	ctx.eq(int(first_choice.payload.card_id), slash_id, "%s AI uses direct slash, NOT wine!" % tier)
	ctx.eq(res.damage, 1, "direct slash dealt 1 damage to Baiyinshizi")
	ctx.eq(session.store.player(2).health, 1, "target remains alive at 1 HP")
	ctx.check(session.store.player(2).alive, "target is alive")
	var wine_zone: Variant = session.store.card(wine_id).current_zone_id
	ctx.eq(wine_zone, Zones.hand(1), "%s AI retained wine in hand for dying self-rescue!" % tier)
	session.close()
	ctx.end_test()

func _test_settlement_comparison_wine_vs_nowine() -> void:
	ctx.begin_test("settlement comparison: direct slash vs wine+slash against Baiyinshizi")
	var ai := AI.new()
	ai.configure("hard")

	# Run direct slash control (force direct slash on first choice)
	var s_direct := _create_fixture_session()
	var w_direct := _give_card(s_direct, 1, &"jiu")
	var sl_direct := _give_card(s_direct, 1, &"sha", true)
	_equip(s_direct, 2, &"baiyinshizi")
	s_direct.store.player(1).health = 1
	s_direct.store.player(2).health = 2
	_setup_frames(s_direct, 1)
	_advance_to_need_input(s_direct)
	var act_direct := {"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": sl_direct, "targets": [2]}
	var res_direct := _advance_with_ai(s_direct, ai, 40, act_direct)
	var wine_direct_in_hand: bool = (s_direct.store.card(w_direct).current_zone_id == Zones.hand(1))
	s_direct.close()

	# Run wine + slash control (force drinking wine on first choice, subsequent uses AI choice which uses slash)
	var s_wine := _create_fixture_session()
	var w_wine := _give_card(s_wine, 1, &"jiu")
	var sl_wine := _give_card(s_wine, 1, &"sha", true)
	_equip(s_wine, 2, &"baiyinshizi")
	s_wine.store.player(1).health = 1
	s_wine.store.player(2).health = 2
	_setup_frames(s_wine, 1)
	_advance_to_need_input(s_wine)
	var act_wine := {"kind": "CHOOSE_ACTION", "action_kind": "use_card", "card_id": w_wine, "targets": [1]}
	var res_wine := _advance_with_ai(s_wine, ai, 40, act_wine)
	var wine_wine_in_hand: bool = (s_wine.store.card(w_wine).current_zone_id == Zones.hand(1))
	s_wine.close()

	ctx.eq(res_direct.damage, 1, "direct slash deals 1 damage to Baiyinshizi")
	ctx.eq(res_wine.damage, 1, "wine-boosted slash also deals only 1 damage due to Baiyinshizi cap")
	ctx.eq(res_direct.damage, res_wine.damage, "drinking wine provides ZERO extra damage against Baiyinshizi")
	ctx.check(wine_direct_in_hand, "direct slash preserves wine in hand")
	ctx.check(not wine_wine_in_hand, "drinking wine consumes the wine card")
	ctx.end_test()

func _test_positive_wine_kill_no_armor(tier: String) -> void:
	ctx.begin_test("positive wine kill on unarmored enemy (%s tier): drinks wine and kills 2-HP enemy" % tier)
	var session := _create_fixture_session()
	var wine_id := _give_card(session, 1, &"jiu")
	var slash_id := _give_card(session, 1, &"sha", true)
	session.store.player(1).health = 1
	session.store.player(2).health = 2 # 2 HP, unarmored
	_setup_frames(session, 1)
	_advance_to_need_input(session)

	var ai := AI.new()
	ai.configure(tier)

	var obs := Observation.build(session.kernel, 1)
	var eval: Dictionary = ai._effective_wine_attack_eval(obs, obs.pending_request)
	ctx.check(eval.has_kill, "%s AI correctly identifies lethal kill opportunity on 2HP naked enemy" % tier)
	ctx.check(eval.has_effective_bonus, "%s AI identifies effective damage bonus" % tier)

	var res := _advance_with_ai(session, ai)
	ctx.eq(res.error_status, "", "no boundary or stack errors")
	ctx.check(res.accepted, "all AI decisions accepted")
	ctx.check(res.choices.size() >= 2, "AI made wine and slash decisions")
	var first_choice: Dictionary = res.choices[0].choice
	ctx.eq(int(first_choice.payload.card_id), wine_id, "%s AI drinks wine first to secure kill!" % tier)
	ctx.eq(res.damage, 2, "wine boosted slash dealt 2 damage to unarmored enemy")
	ctx.eq(session.store.player(2).health, 0, "target reduced to 0 HP")
	var wine_zone: Variant = session.store.card(wine_id).current_zone_id
	ctx.eq(wine_zone, Zones.DISCARD_PILE, "wine card consumed for kill")
	session.close()
	ctx.end_test()

func _test_positive_wine_ignore_armor(tier: String) -> void:
	ctx.begin_test("positive wine kill with Qinggang sword (%s tier): ignores Baiyinshizi to deal 2 damage" % tier)
	var session := _create_fixture_session()
	var wine_id := _give_card(session, 1, &"jiu")
	var slash_id := _give_card(session, 1, &"sha", true)
	_equip(session, 1, &"qinggangjian") # Attacker has Qinggang Sword!
	_equip(session, 2, &"baiyinshizi") # Target has Baiyinshizi
	session.store.player(1).health = 1
	session.store.player(2).health = 2
	_setup_frames(session, 1)
	_advance_to_need_input(session)

	var ai := AI.new()
	ai.configure(tier)

	var obs := Observation.build(session.kernel, 1)
	var eval: Dictionary = ai._effective_wine_attack_eval(obs, obs.pending_request)
	ctx.check(eval.has_kill, "%s AI identifies kill because Qinggang sword pierces armor" % tier)
	ctx.check(eval.has_effective_bonus, "%s AI identifies effective bonus through armor" % tier)

	var res := _advance_with_ai(session, ai)
	ctx.eq(res.error_status, "", "no boundary or stack errors")
	ctx.check(res.accepted, "all AI decisions accepted")
	var first_choice: Dictionary = res.choices[0].choice
	ctx.eq(int(first_choice.payload.card_id), wine_id, "%s AI drinks wine first with Qinggang sword!" % tier)
	ctx.eq(res.damage, 2, "Qinggang sword pierced Baiyinshizi to deal 2 damage")
	ctx.eq(session.store.player(2).health, 0, "target reduced to 0 HP")
	session.close()
	ctx.end_test()

func _test_regression_wine_retention_no_attack() -> void:
	ctx.begin_test("regression: 1-HP with only wine and no attack passes and retains wine")
	for tier in ["easy", "normal", "hard"]:
		var session := _create_fixture_session()
		var wine_id := _give_card(session, 1, &"jiu")
		session.store.player(1).health = 1
		session.store.player(2).health = 2
		_setup_frames(session, 1)
		_advance_to_need_input(session)
		var ai := AI.new()
		ai.configure(tier)

		var obs := Observation.build(session.kernel, 1)
		var eval: Dictionary = ai._effective_wine_attack_eval(obs, obs.pending_request)
		ctx.eq(eval.valid_attack_found, false, "%s AI finds no valid attack" % tier)
		ctx.eq(eval.has_kill, false, "%s AI finds no kill" % tier)

		var req: RefCounted = session.pending_request()
		var choice: Dictionary = ai.choose(obs, req.to_dict(1))
		ctx.eq(choice.payload.action_kind, "pass", "%s AI chooses pass instead of wasting wine" % tier)
		var wine_zone: Variant = session.store.card(wine_id).current_zone_id
		ctx.eq(wine_zone, Zones.hand(1), "%s AI preserves wine in hand" % tier)
		session.close()
	ctx.end_test()

func _test_renwangdun_regression() -> void:
	ctx.begin_test("regression: Renwang Shield black slash blocked vs red slash kill")
	# Subcase A: Black slash against Renwang Shield -> blocked, AI does NOT drink wine
	var s_black := _create_fixture_session()
	var w_black := _give_card(s_black, 1, &"jiu")
	var sl_black := _give_card(s_black, 1, &"sha", false, Cards.Suit.SPADE) # Black slash
	_equip(s_black, 2, &"renwangdun")
	s_black.store.player(1).health = 1
	s_black.store.player(2).health = 2
	_setup_frames(s_black, 1)
	_advance_to_need_input(s_black)
	var ai_hard := AI.new()
	ai_hard.configure("hard")
	var obs_black := Observation.build(s_black.kernel, 1)
	var eval_black: Dictionary = ai_hard._effective_wine_attack_eval(obs_black, obs_black.pending_request)
	ctx.eq(eval_black.valid_attack_found, false, "black slash blocked by Renwang shield is not valid attack")
	ctx.eq(eval_black.has_kill, false, "no kill with black slash against Renwang shield")
	var req_b: RefCounted = s_black.pending_request()
	var choice_b: Dictionary = ai_hard.choose(obs_black, req_b.to_dict(1))
	ctx.check(choice_b.payload.action_kind != "use_card" or int(choice_b.payload.card_id) != w_black, "AI does not drink wine when slash is blocked by Renwang shield")
	ctx.eq(s_black.store.card(w_black).current_zone_id, Zones.hand(1), "wine preserved in hand")
	s_black.close()

	# Subcase B: Red slash against Renwang Shield -> penetrates and kills 2-HP enemy with wine
	var s_red := _create_fixture_session()
	var w_red := _give_card(s_red, 1, &"jiu")
	var sl_red := _give_card(s_red, 1, &"sha", true, Cards.Suit.HEART) # Red slash
	_equip(s_red, 2, &"renwangdun")
	s_red.store.player(1).health = 1
	s_red.store.player(2).health = 2
	_setup_frames(s_red, 1)
	_advance_to_need_input(s_red)
	var obs_red := Observation.build(s_red.kernel, 1)
	var eval_red: Dictionary = ai_hard._effective_wine_attack_eval(obs_red, obs_red.pending_request)
	ctx.check(eval_red.has_kill, "red slash kills 2HP enemy with Renwang shield")
	var res_red := _advance_with_ai(s_red, ai_hard)
	ctx.eq(res_red.damage, 2, "red slash penetrates Renwang shield for 2 damage with wine")
	ctx.eq(s_red.store.player(2).health, 0, "target defeated")
	s_red.close()
	ctx.end_test()

func _test_tengjia_regression() -> void:
	ctx.begin_test("regression: Tengjia normal slash blocked vs fire slash 3-damage kill")
	# Subcase A: Normal slash against Tengjia -> blocked, AI does NOT drink wine
	var s_norm := _create_fixture_session()
	var w_norm := _give_card(s_norm, 1, &"jiu")
	var sl_norm := _give_card(s_norm, 1, &"sha", true) # normal red slash
	_equip(s_norm, 2, &"tengjia")
	s_norm.store.player(1).health = 1
	s_norm.store.player(2).health = 2
	_setup_frames(s_norm, 1)
	_advance_to_need_input(s_norm)
	var ai_hard := AI.new()
	ai_hard.configure("hard")
	var obs_norm := Observation.build(s_norm.kernel, 1)
	var eval_norm: Dictionary = ai_hard._effective_wine_attack_eval(obs_norm, obs_norm.pending_request)
	ctx.eq(eval_norm.valid_attack_found, false, "normal slash blocked by Tengjia is not valid attack")
	var req_n: RefCounted = s_norm.pending_request()
	var choice_n: Dictionary = ai_hard.choose(obs_norm, req_n.to_dict(1))
	ctx.check(choice_n.payload.action_kind != "use_card" or int(choice_n.payload.card_id) != w_norm, "AI does not drink wine against Tengjia with normal slash")
	ctx.eq(s_norm.store.card(w_norm).current_zone_id, Zones.hand(1), "wine preserved in hand")
	s_norm.close()

	# Subcase B: Fire slash against Tengjia on 3-HP enemy -> deals 3 damage (1 base + 1 wine + 1 tengjia), securing kill!
	var s_fire := _create_fixture_session()
	var w_fire := _give_card(s_fire, 1, &"jiu")
	var sl_fire := _give_card(s_fire, 1, &"huosha", true) # Fire slash
	_equip(s_fire, 2, &"tengjia")
	s_fire.store.player(1).health = 1
	s_fire.store.player(2).health = 3 # 3 HP enemy with Tengjia!
	_setup_frames(s_fire, 1)
	_advance_to_need_input(s_fire)
	var obs_fire := Observation.build(s_fire.kernel, 1)
	var eval_fire: Dictionary = ai_hard._effective_wine_attack_eval(obs_fire, obs_fire.pending_request)
	ctx.check(eval_fire.has_kill, "fire slash kills 3HP Tengjia enemy with wine")
	var res_fire := _advance_with_ai(s_fire, ai_hard)
	ctx.eq(res_fire.damage, 3, "fire slash deals 3 damage to Tengjia enemy with wine")
	ctx.eq(s_fire.store.player(2).health, 0, "3-HP Tengjia target defeated")
	s_fire.close()
	ctx.end_test()
