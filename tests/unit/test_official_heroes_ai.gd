## Comprehensive test suite for all 6 playable original heroes with AI strategy.
## Covers:
## 1. Explicit enumeration of all 6 playable original heroes in data/heroes/original_catalog.json:
##    wuyong, jiantian_tazhu, longgong, fangfei_xianzi, qinbaisheng, boqing.
## 2. Deterministic interactive skill protocol tests for each hero's exclusive requests.
## 3. Full games guaranteed to include all 6 playable original heroes across difficulty tiers.
## 4. Verification of legal choices, zero diagnostics, and clean victory termination.
extends RefCounted
const Session = preload("res://src/rules/state/game_session.gd")
const Runner = preload("res://src/ai/sessions/session_runner.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const AI = preload("res://src/ai/controllers/difficulty_ai_controller.gd")
const Compact = preload("res://src/rules/records/compact_record_writer.gd")
const Catalog = preload("res://src/data/hero_catalog.gd")

const PLAYABLE_ORIGINAL_HEROES := [
	"wuyong",
	"jiantian_tazhu",
	"longgong",
	"fangfei_xianzi",
	"qinbaisheng",
	"boqing"
]

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_official_heroes_ai")
	_test_catalog_enumeration(ctx)
	_test_wuyong_skill_protocols(ctx)
	_test_jiantian_skill_protocols(ctx)
	_test_longgong_skill_protocols(ctx)
	_test_fangfei_skill_protocols(ctx)
	_test_qinbaisheng_skill_protocols(ctx)
	_test_boqing_skill_protocols(ctx)
	_test_all_playable_heroes_full_games_8p(ctx)
	_test_playable_heroes_full_games_5p(ctx)

func _test_catalog_enumeration(ctx: RefCounted) -> void:
	ctx.begin_test("catalog enumeration: all 6 playable original heroes exist and are marked playable")
	var catalog: RefCounted = Catalog.new()
	ctx.check(catalog.load_default(), "catalog loaded")
	for hid in PLAYABLE_ORIGINAL_HEROES:
		var hero: Dictionary = catalog.find(hid)
		ctx.check(not hero.is_empty(), "hero exists: " + hid)
		ctx.check(hero.get("playable", false), "hero marked playable: " + hid)
	ctx.end_test()

func _test_wuyong_skill_protocols(ctx: RefCounted) -> void:
	ctx.begin_test("wuyong skill protocols: songyoufeng, tiewan, and yinren")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10, 11],
		"turn": {"turn_number": 5, "phase_index": 3, "turn_seat_id": 1},
		"own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 4, "max_health": 4, "hand_count": 2, "ren_count": 2, "equipment": [], "hero_runtime": {"qibing_awakened": false}},
			{"seat_id": 2, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 4, "max_health": 5, "hand_count": 3, "equipment": []},
			{"seat_id": 3, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "equipment": []}
		]
	}
	# 1. Option: tiewan offer & response
	var req_tw := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动铁腕", "自行响应"], "context": {"reason": "wuyong_tiewan_response"}}
	var res_tw := ai.choose(obs, req_tw)
	ctx.check(res_tw.ok, "tiewan response ok")
	ctx.eq(res_tw.payload.option, "发动铁腕", "chooses activate tiewan")
	
	# 2. Yinren Slash selection
	var req_yr := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "can_pass": true, "card_candidates": [10, 11], "min_count": 0, "max_count": 2, "context": {"reason": "wuyong_yinren_cards"}}
	var res_yr := ai.choose(obs, req_yr)
	ctx.check(res_yr.ok, "yinren choice ok")
	ctx.eq(res_yr.payload.card_ids, [10, 11], "stores the available Slashes as Xiao")
	
	# 3. Target: songyoufeng target selection
	var req_syf_tgt := {"kind_token": "CHOOSE_TARGETS", "candidates_visible": true, "target_candidates": [2, 3], "min_targets": 1, "max_targets": 1, "context": {"reason": "wuyong_songyoufeng_target"}}
	var res_syf_tgt := ai.choose(obs, req_syf_tgt)
	ctx.check(res_syf_tgt.ok, "songyoufeng target ok")
	ctx.eq(res_syf_tgt.payload.targets, [3], "filters out lord ally 2, targets enemy rebel 3")
	
	# 4. Songyoufeng exact Xiao selection
	var req_syf_c := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "card_candidates": [90, 91, 92], "min_count": 2, "max_count": 2, "context": {"reason": "wuyong_songyoufeng_cards"}}
	var res_syf_c := ai.choose(obs, req_syf_c)
	ctx.check(res_syf_c.ok, "songyoufeng cards ok")
	ctx.eq(res_syf_c.payload.card_ids, [90, 91], "chooses exactly the number of Xiao required")
	ctx.end_test()

func _test_jiantian_skill_protocols(ctx: RefCounted) -> void:
	ctx.begin_test("jiantian_tazhu skill protocols: mingbai option and judgment choice")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10],
		"own_hand": [{"card_id": 10, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 3, "max_health": 4, "hand_count": 1, "treasure": [{"card_id": 70, "definition_id": "jiantian_ta", "durability": 3}]},
			{"seat_id": 2, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5, "hand_count": 2}
		]
	}
	# 1. Option: mingbai when enemies take damage
	var req_mb := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动命败", "pass"], "context": {"reason": "jiantian_mingbai", "damage_targets": [2]}}
	var res_mb := ai.choose(obs, req_mb)
	ctx.check(res_mb.ok, "mingbai option ok")
	ctx.eq(res_mb.payload.option, "发动命败", "activates mingbai against lord")
	
	# 2. Judgment choice
	var req_jc := {"kind_token": "JUDGMENT_CHOICE", "candidates_visible": true, "options": ["确认"], "context": {"reason": "jiantian_judgment", "rank_min": 1, "rank_max": 13}}
	var res_jc := ai.choose(obs, req_jc)
	ctx.check(res_jc.ok, "judgment choice ok")
	ctx.check(res_jc.payload.get("rank", 0) >= 1 and res_jc.payload.get("rank", 0) <= 13, "rank within [1, 13]")
	ctx.end_test()

func _test_longgong_skill_protocols(ctx: RefCounted) -> void:
	ctx.begin_test("longgong skill protocols: longjia, sanqi, longzu, and rescue")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10],
		"players": [
			{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5, "faction_id": "tianting"}
		]
	}
	var req_lj := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动龙甲", "pass"], "context": {"reason": "longgong_longjia"}}
	var res_lj := ai.choose(obs, req_lj)
	ctx.eq(res_lj.payload.option, "发动龙甲", "activates longjia")
	
	var req_sq := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动三气归来", "pass"], "context": {"reason": "longgong_sanqi"}}
	var res_sq := ai.choose(obs, req_sq)
	ctx.eq(res_sq.payload.option, "发动三气归来", "activates sanqi")
	
	var req_lz := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动龙人寂灭", "pass"], "context": {"reason": "longgong_longzu"}}
	var res_lz := ai.choose(obs, req_lz)
	ctx.eq(res_lz.payload.option, "发动龙人寂灭", "activates longzu")
	
	var req_res := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["使用桃", "使用酒", "pass"], "context": {"reason": "longgong_sanqi_rescue"}}
	var res_res := ai.choose(obs, req_res)
	ctx.eq(res_res.payload.option, "使用桃", "uses tao for rescue")

	# Test 1: Dying with only spade cards in hand must activate sanqi rescue rather than pass
	var obs_spade := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [101],
		"own_hand": [{"card_id": 101, "definition_id": "sha", "suit": 0, "rank": 7}],
		"players": [
			{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 0, "max_health": 5, "faction_id": "tianting"}
		]
	}
	var req_res_spade := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["pass", "spade"], "context": {"reason": "longgong_sanqi_rescue"}}
	var res_res_spade := ai.choose(obs_spade, req_res_spade)
	ctx.eq(res_res_spade.payload.option, "spade", "activates sanqi rescue with spade instead of passing")

	# Test 2: Value selection - prefer discarding low-value single club slash over preserving diamond dodges
	var obs_defense := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [102, 103, 104],
		"own_hand": [
			{"card_id": 102, "definition_id": "sha", "suit": 2, "rank": 8},
			{"card_id": 103, "definition_id": "shan", "suit": 3, "rank": 2},
			{"card_id": 104, "definition_id": "shan", "suit": 3, "rank": 3}
		],
		"players": [
			{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 0, "max_health": 5, "faction_id": "tianting"}
		]
	}
	var req_res_defense := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["club", "diamond", "pass"], "context": {"reason": "longgong_sanqi_rescue"}}
	var res_res_defense := ai.choose(obs_defense, req_res_defense)
	ctx.eq(res_res_defense.payload.option, "club", "discards single club sha to retain diamond dodges")

	# Test 3: Value selection - prefer discarding spade slash over heart peach
	var obs_peach := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [105, 106],
		"own_hand": [
			{"card_id": 105, "definition_id": "sha", "suit": 0, "rank": 9},
			{"card_id": 106, "definition_id": "tao", "suit": 1, "rank": 5}
		],
		"players": [
			{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 0, "max_health": 5, "faction_id": "tianting"}
		]
	}
	var req_res_peach := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["heart", "pass", "spade"], "context": {"reason": "longgong_sanqi_rescue"}}
	var res_res_peach := ai.choose(obs_peach, req_res_peach)
	ctx.eq(res_res_peach.payload.option, "spade", "discards spade sha to retain heart peach")
	ctx.end_test()

func _test_fangfei_skill_protocols(ctx: RefCounted) -> void:
	ctx.begin_test("fangfei_xianzi skill protocols: fanghua, liuli, lianbu, and qi")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10],
		"players": [
			{"seat_id": 1, "identity_id": "loyalist", "camp_id": "camp_lord", "alive": true, "health": 2, "max_health": 4}
		]
	}
	var req_fh := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["发动芳华", "pass"], "context": {"reason": "fairy_fanghua"}}
	var res_fh := ai.choose(obs, req_fh)
	ctx.eq(res_fh.payload.option, "发动芳华", "activates fanghua")
	
	var req_ll := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["获得净魂仙气", "pass"], "context": {"reason": "fairy_liuli_gain"}}
	var res_ll := ai.choose(obs, req_ll)
	ctx.eq(res_ll.payload.option, "获得净魂仙气", "gains jinghun xianqi")
	
	var req_lb := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["获得无懈可击", "获得闪", "pass"], "context": {"reason": "fairy_lianbu"}}
	var res_lb := ai.choose(obs, req_lb)
	ctx.eq(res_lb.payload.option, "获得无懈可击", "prefers wuxiekeji from lianbu")
	ctx.end_test()

func _test_qinbaisheng_skill_protocols(ctx: RefCounted) -> void:
	ctx.begin_test("qinbaisheng skill protocols: quanjian and hunya")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10, 11],
		"players": [
			{"seat_id": 1, "identity_id": "rebel", "camp_id": "camp_rebel", "alive": true, "health": 4, "max_health": 4, "hand_count": 2},
			{"seat_id": 2, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 3, "max_health": 5, "hand_count": 3}
		]
	}
	var req_qj := {"kind_token": "CHOOSE_TARGETS", "candidates_visible": true, "target_candidates": [2], "min_targets": 1, "max_targets": 1, "context": {"reason": "qinbaisheng_quanjian"}}
	var res_qj := ai.choose(obs, req_qj)
	ctx.check(res_qj.ok, "quanjian target ok")
	ctx.eq(res_qj.payload.targets, [2], "quanjian targets enemy lord")
	
	var req_hy := {"kind_token": "CHOOSE_CARDS", "candidates_visible": true, "can_pass": true, "card_candidates": [10, 11], "min_count": 1, "max_count": 2, "context": {"reason": "qinbaisheng_hunya"}}
	var res_hy := ai.choose(obs, req_hy)
	ctx.check(res_hy.ok, "hunya choice ok")
	ctx.end_test()

func _test_boqing_skill_protocols(ctx: RefCounted) -> void:
	ctx.begin_test("boqing skill protocols: draw offer")
	var ai := AI.new()
	ai.configure("hard")
	var obs := {
		"ok": true, "mode_id": "classic_identity_5", "observer_seat_id": 1,
		"round": 2, "public_events": [], "own_hand_card_ids": [10],
		"players": [{"seat_id": 1, "identity_id": "lord", "camp_id": "camp_lord", "is_lord": true, "alive": true, "health": 4, "max_health": 4}]
	}
	var req_dr := {"kind_token": "CHOOSE_OPTION", "candidates_visible": true, "options": ["摸一张牌", "放弃"], "context": {"reason": "boqing_draw_offer"}}
	var res_dr := ai.choose(obs, req_dr)
	ctx.check(res_dr.ok, "draw offer ok")
	ctx.eq(res_dr.payload.option, "摸一张牌", "accepts draw offer")
	ctx.end_test()

func _test_all_playable_heroes_full_games_8p(ctx: RefCounted) -> void:
	ctx.begin_test("all 6 playable original heroes full 8p games across difficulty tiers")
	# Explicit lineup containing all 6 playable original heroes plus 2 test heroes
	var lineup_8p := [
		"wuyong", "jiantian_tazhu", "longgong", "fangfei_xianzi",
		"qinbaisheng", "boqing", "ui_test_01", "ui_test_02"
	]
	for level in ["easy", "normal", "hard"]:
		for seed_val in [83001, 83002]:
			var runner := _create_explicit_runner(seed_val, lineup_8p, level)
			ctx.check(runner != null, "runner created 8p level=%s seed=%d" % [level, seed_val])
			if runner == null: continue
			var result := Lab.run(runner, 12000)
			ctx.check(result.ok, "game completed cleanly 8p level=%s seed=%d: %s" % [level, seed_val, str(result.get("error", ""))])
			ctx.eq(runner.diagnostics.size(), 0, "zero illegal diagnostics 8p level=%s seed=%d" % [level, seed_val])
			ctx.check(result.get("victory", {}).get("finished", false), "victory reached 8p level=%s seed=%d" % [level, seed_val])
			runner.close()
	ctx.end_test()

func _test_playable_heroes_full_games_5p(ctx: RefCounted) -> void:
	ctx.begin_test("playable original heroes full 5p games across difficulty tiers")
	var lineup_5p_a := ["wuyong", "jiantian_tazhu", "longgong", "fangfei_xianzi", "qinbaisheng"]
	var lineup_5p_b := ["boqing", "wuyong", "jiantian_tazhu", "longgong", "fangfei_xianzi"]
	for level in ["easy", "normal", "hard"]:
		for seed_val in [84001, 84002]:
			for lineup in [lineup_5p_a, lineup_5p_b]:
				var runner := _create_explicit_runner(seed_val, lineup, level)
				ctx.check(runner != null, "runner created 5p level=%s seed=%d" % [level, seed_val])
				if runner == null: continue
				var result := Lab.run(runner, 12000)
				ctx.check(result.ok, "game completed cleanly 5p level=%s seed=%d" % [level, seed_val])
				ctx.eq(runner.diagnostics.size(), 0, "zero illegal diagnostics 5p level=%s seed=%d" % [level, seed_val])
				ctx.check(result.get("victory", {}).get("finished", false), "victory reached 5p level=%s seed=%d" % [level, seed_val])
				runner.close()
	ctx.end_test()

static func _create_explicit_runner(seed_value: int, hero_ids: Array, level: String) -> RefCounted:
	var seats := hero_ids.size()
	var runner := Runner.new()
	runner.writer = Compact.new()
	var session := Session.new()
	var catalog: RefCounted = Catalog.new()
	catalog.load_default()
	var originals: Array = []
	var tests: Array = []
	for i in range(seats):
		var seat := i + 1
		var hid: String = str(hero_ids[i])
		var h: Dictionary = catalog.find(hid)
		if not h.is_empty():
			originals.append({"seat_id": seat, "hero_id": hid})
		else:
			var test_h: Dictionary = Pool.find(hid)
			tests.append({
				"seat_id": seat,
				"hero_id": test_h.get("hero_id", hid),
				"label": test_h.get("label", hid),
				"max_health": test_h.get("max_health", 4),
				"faction_id": test_h.get("faction_id", ""),
				"gender": test_h.get("gender", 0)
			})
	if not session.create_default_test_f2_session(seed_value, seats, StringName("classic_identity_%d" % seats), {"test_heroes": tests, "original_heroes": originals}):
		session.close()
		return null
	for seat in session.state.seat_id_list():
		var controller := AI.new()
		controller.configure(level, 0)
		runner.registry.register(int(seat), controller)
	runner.attach(session)
	return runner
