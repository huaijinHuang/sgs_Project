extends "res://tools/headless/run_wuyong_tests.gd"

const Prototype = preload("res://src/presentation/prototype/prototype_session.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Play = preload("res://src/rules/turns/play_frame.gd")


func _run() -> void:
	ctx.begin_suite("wuyong_ai")
	for tier in ["normal", "hard"]:
		var prototype := Prototype.new()
		prototype.level = tier
		for mode in Modes.mode_ids():
			_choices(prototype._ai(mode), mode, tier)
		_combo(prototype._ai(Modes.MODE_ID_5), tier)
		_tiewan(prototype._ai(Modes.MODE_ID_5), tier)
		_collect_cards(prototype._ai(Modes.MODE_ID_5), tier)
		_endgame_rescue(prototype._ai(Modes.MODE_ID_5), tier)
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)


func _choices(bot: RefCounted, mode: StringName, tier: String) -> void:
	ctx.begin_test("%s %s: compare actual live controllers" % [mode, tier])
	var own := {"seat_id": 1, "hero_id": "wuyong", "alive": true, "camp_id": "camp_lord", "identity_id": "lord",
		"health": 4, "max_health": 4, "hand_count": 3, "ren_count": 3, "equipment": [],
		"hero_runtime": {"skills": ["qibing", "yinren"], "qibing_awakened": false, "yinren_slash_turn": -1}}
	var enemy := {"seat_id": 2, "camp_id": "camp_rebel", "alive": true, "health": 3, "hand_count": 3, "equipment": []}
	var ally := {"seat_id": 3, "camp_id": "camp_lord", "alive": true, "health": 1, "hand_count": 0, "equipment": []}
	var obs := {"ok": true, "mode_id": mode, "observer_seat_id": 1, "players": [own, enemy, ally], "turn": {"turn_number": 5},
		"own_hand_card_ids": [10, 11, 12], "own_hand": [{"card_id": 10, "definition_id": "huosha", "suit": 2},
			{"card_id": 11, "definition_id": "leisha", "suit": 0}, {"card_id": 12, "definition_id": "jiu"}]}
	var slash := {"name": "use_card", "definition_id": "huosha", "card_id": 10, "targets": [2]}
	var play := {"kind_token": "CHOOSE_ACTION", "candidates_visible": true, "context": {"slash_limit": 1},
		"actions": [slash, {"name": "use_card", "definition_id": "jiu", "card_id": 12}, {"name": "pass"}]}
	if mode == Modes.MODE_ID_2V2:
		var baseline: RefCounted = bot.get_script().new()
		baseline.configure(tier)
		baseline.wuyong_strategy_enabled = false
		ctx.eq(bot.choose(obs, play).payload, baseline.choose(obs, play).payload, "retain ordinary 2v2 focus-fire priorities")
	else:
		ctx.eq(bot.choose(obs, play).payload.action_kind, "pass", "do not drink or attack when banking for five")
	enemy.health = 2
	ctx.eq(bot.choose(obs, play).payload.get("card_id"), 12, "wine makes this attack lethal")
	own.flags = ["JIU_BOOST_READY"]
	play.actions.remove_at(1)
	ctx.eq(bot.choose(obs, play).payload.get("card_id"), 10, "finish the wine combo")
	own.flags = []
	enemy.health = 1
	ctx.eq(bot.choose(obs, play).payload.get("card_id"), 10, "take the finish")
	enemy.health = 3
	own.ren_count = 0
	var expected := "use_card" if mode == Modes.MODE_ID_2V2 else "pass"
	ctx.eq(bot.choose(obs, play).payload.action_kind, expected, "compare early pressure with two deposits")
	if Modes.is_team_mode(mode):
		enemy.hand_count = 2
		ctx.eq(bot.choose(obs, play).payload.action_kind, "use_card", "press a vulnerable enemy before five in 2v2")
		enemy.hand_count = 3
	play.context.slash_limit = 2
	ctx.eq(bot.choose(obs, play).payload.action_kind, "use_card", "multiple attacks can clear both Slashes")
	own.ren_count = 3
	own.hero_runtime.yinren_slash_turn = 5
	ctx.eq(bot.choose(obs, play).payload.action_kind, "use_card", "no banking after a Slash this turn")
	own.hero_runtime.yinren_slash_turn = -1
	obs.own_hand[2].definition_id = "wuxiekeji"
	var discard := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "min_count": 1, "max_count": 1,
		"card_candidates": [10, 11, 12], "context": {"reason": "discard_phase"}}
	ctx.eq(bot.choose(obs, discard).payload.card_ids, [12], "protect fifth mark at discard")
	obs.own_hand[2].definition_id = "shan"
	ctx.check(not bot.choose(obs, discard).payload.card_ids.has(12), "keep last dodge")
	own.hero_runtime.qibing_awakened = true
	own.hero_runtime.skills.append_array(["wuxianfeng", "songyoufeng"])
	own.ren_count = 5
	enemy.health = 2
	play.actions = [{"name": "songyoufeng"}, {"name": "wuxianfeng"}, {"name": "pass"}]
	ctx.eq(bot.choose(obs, play).payload.action_kind, "wuxianfeng", "do not spend four of five before refill")
	own.hand_count = 5
	play.actions.append({"name": "use_card", "definition_id": "wuzhongshengyou", "card_id": 18})
	ctx.eq(bot.choose(obs, play).payload.get("card_id"), 18, "play surplus before forced discard")
	play.actions = [{"name": "songyoufeng"}, {"name": "pass"}]
	own.hero_runtime.wuxianfeng_used = true
	enemy.wind_count = 1
	ctx.eq(bot.choose(obs, play).payload.action_kind, "pass", "do not stack or send to ally")
	var choose := {"kind_token": "CHOOSE_TARGETS", "candidates_visible": true, "can_pass": true,
		"target_candidates": [2, 3], "min_targets": 1, "context": {"reason": "wuyong_songyoufeng_target"}}
	ctx.eq(bot.choose(obs, choose).payload.targets, [], "same exclusions at prompt")
	enemy.wind_count = 0
	ctx.eq(bot.choose(obs, choose).payload.targets, [2], "wind available again after expiry")
	ctx.eq(choose.target_candidates, [2, 3], "input remains detached")
	var bank := {"kind_token": "CHOOSE_CARDS", "can_pass": true, "candidates_visible": true,
		"min_count": 0, "max_count": 1, "card_candidates": [10], "context": {"reason": "wuyong_yinren_cards"}}
	own.hand_count = 1
	obs.own_hand = obs.own_hand.slice(0, 1)
	obs.own_hand_card_ids = [10]
	ctx.eq(bot.choose(obs, bank).payload.card_ids, [], "keep lone response when no extra draw")
	own.hero_runtime.wuxianfeng_remaining = 3
	ctx.eq(bot.choose(obs, bank).payload.card_ids, [10], "banking refills under active wind")
	ctx.end_test()


func _submit_bot(session: RefCounted, bot: RefCounted, reason: String) -> Dictionary:
	if not _until(session, reason): return {}
	var view := Observe.build(session.kernel, 1, "ai")
	var choice: Dictionary = bot.choose(view, view.pending_request)
	ctx.check(choice.ok, "valid decision for " + reason)
	_answer(session, choice.payload)
	return choice.payload


func _combo(bot: RefCounted, tier: String) -> void:
	ctx.begin_test(tier + ": bank, awaken, transfer two, spend three in a real play phase")
	var session := _session()
	bot.lord_tendency[2] = 12
	_ren(session, 3)
	_give(session, 1, &"sha")
	_give(session, 1, &"leisha")
	session.kernel.wuyong.push(session.kernel, "turn_end", 1)
	ctx.eq(_submit_bot(session, bot, "wuyong_yinren_cards").get("card_ids", []).size(), 2, "store both")
	_drain(session)
	session.state.turn.begin_turn(1, 2)
	session.kernel.wuyong.prepare(session.kernel, 1)
	session.store.player(2).health = 1
	session.state.turn.enter_phase(Enums.Phase.PLAY, 3)
	session.kernel.push_frame(Play.new())
	ctx.eq(_submit_bot(session, bot, "").get("action_kind"), "songyoufeng", "send first")
	ctx.eq(_submit_bot(session, bot, "wuyong_songyoufeng_target").get("targets"), [2], "inferred enemy")
	ctx.eq(_submit_bot(session, bot, "wuyong_songyoufeng_cards").get("card_ids", []).size(), 2, "exact cost")
	ctx.eq(_submit_bot(session, bot, "").get("action_kind"), "wuxianfeng", "then activate")
	_drain(session)
	ctx.eq(session.zones.cards_in(session.kernel.wuyong.wind_zone(2)).size(), 2, "transfer committed")
	ctx.eq(session.kernel.hand_count(1), 5, "refilled to lord's max HP")
	session.close()
	ctx.end_test()


func _tiewan(bot: RefCounted, tier: String) -> void:
	ctx.begin_test(tier + ": Tiewan decisions use projected rescue and nullify prompts")
	bot.lord_tendency[2] = 12
	for target in [1, 2]:
		var session := _session()
		session.state.turn.turn_seat_id = 2
		_give(session, 4, &"tao")
		session.store.player(target).health = 0
		session.kernel.start_dying_if_needed(target, -1)
		_until(session, "wuyong_tiewan_response")
		var view := Observe.build(session.kernel, 1, "ai")
		ctx.eq(view.pending_request.context.get("dying_seat_id"), target, "public dying seat")
		ctx.check(not Observe.build(session.kernel, -2).pending_request.has("context"), "no spectator request context")
		var choice: Dictionary = bot.choose(view, view.pending_request)
		ctx.eq(choice.payload.option, "发动铁腕" if target == 1 else "自行响应", "do not force an enemy rescue")
		_answer(session, choice.payload)
		session.close()
	for target in [1, 2]:
		var trick_session := _session()
		trick_session.state.turn.turn_seat_id = 2
		_give(trick_session, 4, &"wuxiekeji")
		var trick := Trick.new()
		trick.source_seat_id = 2
		trick.target_seat_ids = [target]
		trick.local = {"card_id": _give(trick_session, 2, &"wuzhongshengyou")}
		trick_session.kernel.push_frame(trick)
		var response := _submit_bot(trick_session, bot, "wuyong_tiewan_response")
		ctx.eq(response.get("option"), "自行响应" if target == 1 else "发动铁腕", "counter only hostile draw")
		trick_session.close()
	ctx.end_test()


func _collect_cards(bot: RefCounted, tier: String) -> void:
	ctx.begin_test(tier + ": Wu faction is not evidence of team membership")
	var session := _session()
	session.store.player(2).faction_id = &"wujia"
	_give(session, 2, &"shan")
	_give(session, 1, &"tao")
	session.kernel.wuyong.push(session.kernel, "tiewan_offer", 1)
	ctx.eq(_submit_bot(session, bot, "wuyong_tiewan_offer").get("option"), "pass", "do not strip an unknown seat")
	_drain(session)
	bot.lord_tendency[2] = 12
	session.kernel.wuyong.push(session.kernel, "tiewan_offer", 1)
	ctx.eq(_submit_bot(session, bot, "wuyong_tiewan_offer").get("option"), "发动铁腕", "collect hostile hand")
	_drain(session)
	session.kernel.wuyong.push(session.kernel, "turn_end", 1)
	ctx.eq(_submit_bot(session, bot, "wuyong_tiewan_return").get("card_ids"), [], "return zero to enemy")
	_drain(session)
	ctx.eq(session.kernel.hand_count(1), 2, "kept both cards")
	session.close()
	ctx.end_test()


func _endgame_rescue(bot: RefCounted, tier: String) -> void:
	ctx.begin_test(tier + ": an unknown survivor can still be a spy after rebels die")
	var session := _session()
	var peach := _give(session, 1, &"tao")
	var obs := Observe.build(session.kernel, 1, "ai")
	for index in [1, 2]:
		obs.players[index].alive = false
		obs.players[index].identity_id = "rebel"
		obs.players[index].camp_id = "camp_rebel"
	var options := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动铁腕", "自行响应"],
		"context": {"reason": "wuyong_tiewan_response", "original_reason": "rescue_dying", "dying_seat_id": 5}}
	var rescue := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "can_pass": true,
		"card_candidates": [peach], "min_count": 1, "max_count": 1, "context": {"reason": "rescue_dying", "dying_seat_id": 5}}
	ctx.eq(bot.choose(obs, options).payload.option, "自行响应", "no compulsory Peach on counts alone")
	ctx.check(bot.choose(obs, rescue).payload.get("pass", false), "decline with own Peach too")
	bot.lord_tendency[5] = -6
	ctx.eq(bot.choose(obs, options).payload.option, "发动铁腕", "positive evidence of help still matters")
	ctx.eq(bot.choose(obs, rescue).payload.get("card_ids"), [peach], "save inferred ally")
	session.close()
	ctx.end_test()
