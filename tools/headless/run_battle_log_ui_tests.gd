extends "res://tools/headless/run_battle_effects_ui_tests.gd"
const Project = preload("res://src/rules/observation/event_projector.gd")
const Log = preload("res://src/presentation/ui/battle_log.gd")
const Game = preload("res://src/rules/state/game_session.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Use = preload("res://src/rules/settlement/card_use_frame.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "res://.local/BattleLog"
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("detailed_public_battle_log")
	for seats in [5, 8]:
		await _battle_log(seats)
		await _draw_log(seats)
		await _hidden_log(seats)
		await _response_logs(seats)
	await _skill_logs()
	await _mingbai_pierce_log()
	_edge_cases()
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("详细战况：真实出牌、结算、暗牌与存档回归", "5/8 players", "run_battle_log_ui_tests.gd"))
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _lines() -> PackedStringArray:
	screen._refresh(true)
	var result := PackedStringArray()
	for event in screen.model.events:
		var line: String = screen._event_line(event)
		if line != "": result.append(line)
	return result

func _capture(title: String) -> void:
	if not capture: return
	await process_frame
	await process_frame
	RenderingServer.force_draw()
	ctx.eq(root.get_texture().get_image().save_png(output + "/" + title + ".png"), OK, "save actual viewport evidence")

func _has(lines: PackedStringArray, fragment: String) -> bool:
	for line in lines:
		if line.contains(fragment): return true
	return false

func _battle_log(seats: int) -> void:
	ctx.begin_test("%d seats actual mouse play, damage, recovery, save/load and long log" % seats)
	var session := _start(seats, Fixture.C_SHA_BLACK)
	ctx.check(Fixture.give(session, 1, [Fixture.C_TAO_HEART]), "give own healing card")
	ctx.check(Fixture.advance_to_play(session), "reach play")
	var target_before: int = session.store.player(2).health
	screen._refresh(true)
	await _click(_hand(Fixture.C_SHA_BLACK))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, "确认出牌"))
	ctx.check(_wait_for(session, "slash_target_response"), "target response window")
	ctx.check(Fixture.cards_request(session, 2, []).accepted, "decline dodge")
	_drive_to_play(session)
	var lines := _lines()
	var face := Observe.card_face(session.kernel, Fixture.C_SHA_BLACK)
	var formatted := Log.new(screen.obs, screen.text_names).card(face)
	ctx.check(_has(lines, "对" + Log.new(screen.obs, screen.text_names).actor(2) + "使用" + formatted), "used card names user, target, actual suit/rank")
	ctx.check(_has(lines, "造成1点普通伤害（体力 %d→%d）" % [target_before, target_before - 1]), "settled damage records exact amount and before/after")
	Fixture.deal_damage(session, 1, 1, 2, Cards.DamageAttribute.NORMAL)
	_drive_to_play(session)
	var healing_before: int = session.store.player(1).health
	screen._refresh(true)
	await _click(_hand(Fixture.C_TAO_HEART))
	await _click(_button_text(screen.action_root, "确认出牌"))
	_drive_to_play(session)
	lines = _lines()
	ctx.check(_has(lines, "回复1点体力（体力 %d→%d）" % [healing_before, healing_before + 1]), "actual healing records amount and before/after")
	var before := Full.summaries(session)
	ctx.check(screen.model.save().ok, "save detailed log")
	screen._load_game()
	screen.set_process(false)
	ctx.eq(_lines(), lines, "save/load reconstructs identical historical lines")
	ctx.eq(Full.summaries(screen.model.runner.session), before, "formatting does not mutate rules/RNG")
	FileAccess.open(output + "/battle%d.txt" % seats, FileAccess.WRITE).store_string("\n".join(lines))
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen._open_modal("log")
		await process_frame
		await process_frame
		await process_frame
		var log: RichTextLabel = screen.modal_content.find_child("PublicLog", true, false)
		ctx.check(log != null, "battle log opens")
		if log != null:
			ctx.eq(log.text, "\n".join(lines), "all historical records visible without truncation")
			ctx.check(screen.dialog_box.get_global_rect().encloses(log.get_global_rect()), "long log fits modal bounds")
			ctx.check(log.get_line_count() > lines.size(), "detailed rows wrap")
		await _capture("public_log%d_%dx%d" % [seats, dimensions.x, dimensions.y])
		screen._close_modal()
	ctx.end_test()

func _draw_log(seats: int) -> void:
	ctx.begin_test("%d seats actual Wuzhong draw quantity and duplicate suppression" % seats)
	var session := _start(seats, Fixture.C_WUZHONG)
	ctx.check(Fixture.advance_to_play(session), "reach play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_WUZHONG))
	await _click(_button_text(screen.action_root, "确认出牌"))
	_drive_to_play(session)
	var lines := _lines()
	var matches := 0
	for line in lines:
		if line.contains("因无中生有摸了2张牌"): matches += 1
	ctx.eq(matches, 1, "same physical draw appears exactly once")
	var batch := Project.project(session.kernel, session.journal.events, -2, "spectator")
	for event in batch.events:
		if event.type == "CARDS_DRAWN":
			ctx.check(not event.payload.has("card_ids") and not event.payload.has("card_face"), "spectator cannot see any drawn faces")
	ctx.end_test()

func _hidden_log(seats: int) -> void:
	ctx.begin_test("%d seats snatched hidden card stays secret even after later public discard" % seats)
	var session := _start(seats, Fixture.C_SHUNSHOU)
	if not _use_and_wait(session, Fixture.C_SHUNSHOU):
		ctx.end_test()
		return
	var hidden: Array = session.zones.cards_in(session.store.player(2).hand_zone_id).duplicate()
	ctx.check(_press(screen.target_pick_panel, "暗手牌"), "choose actual anonymous hand back")
	_drive_to_play(session)
	var gained := -1
	for id in hidden:
		if session.store.card(id).current_zone_id == session.store.player(1).hand_zone_id: gained = int(id)
	ctx.check(gained > 0, "one private card actually gained")
	var original_move: Dictionary = {}
	for event in session.journal.events:
		if event.type == "ZONE_MOVE" and event.get("reason", "") == "trick_snatch": original_move = event
	ctx.check(not original_move.is_empty(), "recorded snatch move")
	if gained > 0: ctx.check(session.kernel.send_to_discard([gained], &"qa_later_public_discard", {"seat_id": 1}).ok, "later expose the card")
	for observer in [1, 2, -2]:
		var result := Project.project(session.kernel, [original_move], observer, "spectator" if observer == -2 else "player")
		var payload: Dictionary = result.events[0].payload
		ctx.check(not payload.has("public_card_faces"), "historical hidden transfer never infers face from current discard")
		ctx.check(not screen._event_line(result.events[0]).contains("黑桃") and not screen._event_line(result.events[0]).contains("红桃"), "battle log shows only hidden gain quantity")
	ctx.end_test()

func _response_logs(seats: int) -> void:
	ctx.begin_test("%d seats dodge and nullify records reflect actual cancelled effects" % seats)
	var session := _start(seats, Fixture.C_SHA_BLACK)
	ctx.check(Fixture.advance_to_play(session), "reach real slash play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_SHA_BLACK))
	await _click(_hero(2))
	await _click(_button_text(screen.action_root, "确认出牌"))
	ctx.check(_wait_for(session, "slash_target_response"), "real dodge window")
	ctx.check(Fixture.cards_request(session, 2, [Fixture.C_SHAN_HEART]).accepted, "actual physical Shan")
	_drive_to_play(session)
	var lines := _lines()
	var card_text := Log.new(screen.obs, screen.text_names).card(Observe.card_face(session.kernel, Fixture.C_SHAN_HEART))
	ctx.check(_has(lines, "打出" + card_text), "response includes physical suit/rank")
	ctx.check(_has(lines, "的闪抵消"), "actual cancellation logged")
	ctx.check(not _has(lines, "造成1点普通伤害"), "dodge cannot invent damage")
	session = _start(seats, Fixture.C_WUZHONG)
	ctx.check(Fixture.give(session, 2, [Fixture.C_WUXIE_A]), "give actual nullify")
	ctx.check(Fixture.advance_to_play(session), "reach real Wuzhong play")
	screen._refresh(true)
	await _click(_hand(Fixture.C_WUZHONG))
	await _click(_button_text(screen.action_root, "确认出牌"))
	var responded := false
	for _i in range(100):
		session.advance()
		var request: RefCounted = session.pending_request()
		if request == null or request.context.get("phase", "") == "PLAY": break
		if request.context.get("reason", "") != "nullify_window":
			ctx.check(false, "unexpected nullify request")
			break
		var ids := [Fixture.C_WUXIE_A] if request.seat_id == 2 and not responded else []
		ctx.check(Fixture.cards_request(session, request.seat_id, ids).accepted, "legal nullify chain response")
		if not ids.is_empty(): responded = true
	lines = _lines()
	ctx.check(responded, "actual nullify used")
	ctx.check(_has(lines, "被无懈可击抵消"), "cancelled Wuzhong recorded")
	ctx.check(not _has(lines, "因无中生有摸了2张牌"), "cancelled trick cannot invent effect")
	ctx.end_test()

func _edge_cases() -> void:
	ctx.begin_test("empty draw, virtual skills and old event compatibility")
	var log := Log.new(screen.obs, screen.text_names)
	ctx.check(log.line({"type": "CARDS_DRAWN", "payload": {"seat_id": 2, "count": 0, "requested": 2}}).contains("摸了0张牌（应摸2张，牌堆不足）"), "empty draw is honest")
	var virtual := log.line({"type": "CARD_USED", "payload": {"seat_id": 1, "targets": [1], "definition_id": "wuzhongshengyou", "virtual": true, "skill_id": "xianling", "energy_cost": 1}})
	ctx.check(virtual.contains("仙灵") and virtual.contains("消耗1点仙气") and virtual.contains("视为牌"), "virtual cards record skill/cost without invented suit/rank")
	ctx.check(not virtual.contains("黑桃") and not virtual.contains("红桃"), "no invented physical card for virtual use")
	ctx.check(log.line({"type": "HEALTH_RECOVERED", "payload": {"seat_id": 1, "amount": 0}}).contains("回复0点"), "zero recovery is honest")
	ctx.check(log.line({"type": "CARD_USED", "payload": {"seat_id": 1, "definition_id": "sha"}}).contains("使用【杀】"), "legacy projected fields do not crash")
	var pierced := log.line({"type": "PHASE_ACTION", "payload": {"action": "mingbai_pierced_fairy", "seat_id": 1, "source_seat_id": 2, "protection_skill": "qinggui_guanghuan", "effect_kind": "card"}})
	ctx.check(pierced.contains("清贵光环") and pierced.contains("命败") and pierced.contains("未能防止"), "Mingbai pierce line names the fairy protection")
	var zunya_pierced := log.line({"type": "PHASE_ACTION", "payload": {"action": "mingbai_pierced_fairy", "seat_id": 1, "source_seat_id": 2, "protection_skill": "zunya", "effect_kind": "card"}})
	ctx.check(zunya_pierced.contains("尊雅"), "Mingbai pierce line resolves Zunya")
	ctx.end_test()

func _skill_session(hero: String, extra: Array = [], round_number: int = 2, hero_seat: int = 1) -> RefCounted:
	var session := Game.new()
	ctx.check(session.create_default_test_f2_session(20261013, 5, &"classic_identity_5", {"deal_starting_hands": false, "original_heroes": [{"seat_id": hero_seat, "hero_id": hero}] + extra}), "create real original hero")
	session.state.frames.clear()
	session.state.pending_request = null
	session.state.story_runtime = {"round": round_number, "remaining": [1, 2, 3, 4, 5]}
	screen.model.close()
	screen.model.start(20261013, 5)
	screen.model.runner.attach(session)
	screen.model._cursor = 0
	screen.model.events.clear()
	return session

func _skill_answer(session: RefCounted, payload: Dictionary) -> void:
	var request: RefCounted = session.pending_request()
	var view := Observe.build(session.kernel, request.seat_id)
	ctx.check(session.submit_decision(request.seat_id, Codec.encode(view.pending_request, payload)).accepted, "accept real skill choice")

func _skill_logs() -> void:
	ctx.begin_test("real skill effects identify owners, resources, and private viewing without faces")
	var session := _skill_session("jiantian_tazhu")
	session.kernel.jiantian.boundary(session.kernel, 2, "before_turn")
	ctx.check(_wait_for(session, "jiantian_before_turn"), "real private-view activation")
	_skill_answer(session, {"option": "观看"})
	ctx.check(_wait_for(session, "jiantian_view"), "viewing request")
	var lines := _lines()
	ctx.check(_has(lines, "发动【监天】，观看牌堆顶的牌（共5张，仅发动者可见）"), "skill log identifies effect and exact count")
	var projected := Project.project(session.kernel, session.journal.events, -2, "spectator")
	for event in projected.events:
		if event.payload.get("action", "") == "jiantian_viewed":
			ctx.check(not event.payload.has("private_faces") and not event.payload.has("card_ids") and not event.payload.has("card_face"), "private skill reveals no cards")
	var pierced_event := {"seq": 9001, "type": "PHASE_ACTION", "action": "mingbai_pierced_fairy", "seat_id": 1, "source_seat_id": 2, "protection_skill": "qinggui_guanghuan", "effect_kind": "card", "card_id": -1}
	var pierced_projection := Project.project(session.kernel, [pierced_event], -2, "spectator")
	var pierced_payload: Dictionary = pierced_projection.events[0].payload
	ctx.eq(pierced_payload.get("action", ""), "mingbai_pierced_fairy", "pierce log action projected")
	ctx.eq(pierced_payload.get("protection_skill", ""), "qinggui_guanghuan", "pierce log protection projected")
	ctx.check(screen._event_line(pierced_projection.events[0]).contains("被【命败】强制穿透"), "pierce log rendered from projected event")
	session = _skill_session("fangfei_xianzi")
	var top: Array = []
	for suit in [0, 1, 2, 3, 0]:
		for id in session.zones.cards_in(Zones.MAIN_DECK):
			if session.store.card(id).suit == suit and not top.has(id):
				top.append(id)
				break
	var deck: Array = session.store.zone(Zones.MAIN_DECK).card_ids
	for id in top: deck.erase(id)
	for index in range(top.size() - 1, -1, -1): deck.push_front(top[index])
	session.store.player(1).health -= 1
	session.store.player(1).hero_runtime.energy = 1
	session.kernel.fairy.push(session.kernel, "fanghua", 1, [1])
	ctx.check(_wait_for(session, "fairy_fanghua"), "Fanghua activation")
	_skill_answer(session, {"option": "发动芳华"})
	ctx.check(_wait_for(session, "fairy_fanghua_reveal"), "four-suit private result")
	_skill_answer(session, {"option": "确定"})
	for _index in range(20):
		session.advance()
		if session.state.frames.is_empty() or session.pending_request() != null: break
	lines = _lines()
	ctx.check(_has(lines, "发动【芳华】，顶牌共4种花色"), "actual Fanghua result logged")
	ctx.check(_has(lines, "回复1点仙气；当前仙气2，仙灵等级2"), "actual resources logged")
	ctx.check(_has(lines, "通过【芳华】获得5张牌") and _has(lines, "因芳华摸了5张牌"), "gain and extra draw quantities are separate")
	FileAccess.open(output + "/skills.txt", FileAccess.WRITE).store_string("\n".join(lines))
	screen._open_modal("log")
	await _capture("skill_log_1100x800")
	screen._close_modal()
	ctx.end_test()

func _mingbai_pierce_log() -> void:
	ctx.begin_test("real Mingbai pierce against Qinggui appears in the battle log")
	# 1号位监天塔主（宝物区塔），2号位芳菲仙子（首轮清贵光环），3号位普通角色使用杀。
	var session := _skill_session("fangfei_xianzi", [{"seat_id": 1, "hero_id": "jiantian_tazhu"}], 1, 2)
	session.state.turn.begin_turn(3, int(session.state.turn.turn_number) + 1)
	session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
	var sha := int(Fixture.card_ids_of(&"sha")[0])
	ctx.check(Fixture.give(session, 3, [sha]), "give real Sha to the damage card user")
	var use := Use.new()
	use.source_seat_id = 3
	use.target_seat_ids = [2]
	use.local = {"card_id": sha}
	session.kernel.push_frame(use)
	ctx.check(_wait_for(session, "jiantian_mingbai"), "Mingbai offered for the damage card")
	_skill_answer(session, {"option": "发动命败"})
	var hp: int = session.store.player(2).health
	for _index in range(200):
		if session.state.frames.is_empty(): break
		var request: RefCounted = session.pending_request()
		if request != null:
			ctx.check(false, "unexpected request after Mingbai")
			_skill_answer(session, {"option": "pass"})
			continue
		var result: RefCounted = session.kernel.step_once()
		if result.status == &"ERROR":
			ctx.check(false, "advance: " + result.message)
			break
	ctx.eq(session.store.player(2).health, hp - 1, "Qinggui protection is pierced by real Mingbai")
	var lines := _lines()
	ctx.check(_has(lines, "的【清贵光环】被【命败】强制穿透"), "battle log states the aura was pierced")
	var file := FileAccess.open(output + "/mingbai_pierce.txt", FileAccess.WRITE)
	if file != null: file.store_string("\n".join(lines))
	ctx.check(screen.model.save().ok, "save session with pierce event")
	screen._load_game()
	screen.set_process(false)
	ctx.check(_has(_lines(), "的【清贵光环】被【命败】强制穿透"), "pierce line survives save/load")
	ctx.end_test()
