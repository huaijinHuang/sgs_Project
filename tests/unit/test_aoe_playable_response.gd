extends RefCounted
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Events = preload("res://src/rules/records/event_journal.gd")

func run(ctx: RefCounted) -> void:
	ctx.begin_suite("test_aoe_playable_response")
	ctx.begin_test("用户试玩种子：南蛮三人出杀、一人受伤，公共牌区展示三张响应牌")
	var m := Model.new()
	m.delay_ms = 0
	var heroes := [
		{"seat_id": 1, "hero_id": "ui_test_01", "label": "试将·青岚", "max_health": 4},
		{"seat_id": 2, "hero_id": "ui_test_12", "label": "试将·白岳", "max_health": 4},
		{"seat_id": 3, "hero_id": "ui_test_03", "label": "试将·玄川", "max_health": 4},
		{"seat_id": 4, "hero_id": "ui_test_10", "label": "试将·秋照", "max_health": 4},
		{"seat_id": 5, "hero_id": "ui_test_04", "label": "试将·金朔", "max_health": 4},
	]
	ctx.check(m.start(484789079, 5, "normal", heroes), "以原始种子重建独立试玩局")
	ctx.check(_reach_action(m), "进入真人出牌阶段")
	ctx.check(m.submit({"action_kind": "use_card", "card_id": 53, "targets": [1]}).get("ok", false), "先装备截图中的麒麟弓")
	ctx.check(_reach_action(m), "装备结算后可继续出牌")
	ctx.check(m.submit({"action_kind": "use_card", "card_id": 100, "targets": [2, 3, 4, 5]}).get("ok", false), "使用截图中的梅花七南蛮入侵")
	ctx.check(_reach_action(m), "完整完成每位 AI 的无懈及出杀响应")
	var s: RefCounted = m.runner.session
	var responses := Fixture.events(s, Events.EVENT_CARD_RESPONDED)
	ctx.eq(responses.size(), 3, "三名 AI 实际打出杀并生成公开记录")
	ctx.eq(Fixture.event_count(s, Events.EVENT_DAMAGE_APPLIED), 1, "仅原四号位未出杀而受伤")
	for seat in [2, 4, 5]:
		ctx.eq(s.kernel.hand_count(seat), 3, "成功响应的 AI 手牌从四张减至三张")
		ctx.eq(int(s.store.player(seat).health), 4, "成功响应的 AI 不掉血")
	ctx.eq(int(s.store.player(3).health), 3, "原四号位受到一点伤害")
	var table := Screen.new()
	table.model.close()
	table.model = m
	table.obs = m.view()
	table._sync_plays()
	var displayed := []
	for play in table.play_queue:
		var face: Dictionary = play.get("face", {})
		if face.get("definition_id", "") in ["sha", "huosha", "leisha"]:
			displayed.append(int(face.card_id))
	var expected := []
	for event in responses:
		expected.append(int(event.card_id))
		ctx.eq(s.store.card(int(event.card_id)).current_zone_id, s.kernel.zone_discard_pile(), "AI 响应牌已弃置")
	ctx.eq(displayed, expected, "真实牌桌展示队列包含全部响应牌，顺序与公开事件一致")
	table.free()
	m.close()
	ctx.end_test()

func _reach_action(m: RefCounted) -> bool:
	for tick in range(300):
		if m.human_waiting():
			var request: Dictionary = m.view().pending_request
			if request.get("kind_token", "") == "CHOOSE_ACTION": return true
			if not m.submit({"pass": true}).get("ok", false): return false
		elif not m.step().get("ok", false):
			return false
	return false
