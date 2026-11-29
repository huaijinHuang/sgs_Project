extends SceneTree

const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const Events = preload("res://src/rules/observation/event_projector.gd")
const BattleLog = preload("res://src/presentation/ui/battle_log.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const Snapshot = preload("res://src/rules/records/full_session_snapshot.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")

var ctx := Context.new()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ctx.begin_suite("斗地主场")
	await _selection_and_table()
	await _contract_selection_and_table()
	_prepare_skills()
	_bahu_slash_limit()
	_exchange()
	_tower_interactions()
	_farmer_death_rewards()
	_victory()
	_ai_matches(false)
	_ai_matches(true)
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)


func _selection_and_table() -> void:
	ctx.begin_test("大厅入口、选将抽身份、座次与强易操作")
	var model := Model.new()
	var player_seats := {}
	for seed_value in range(30):
		if model.prepare(seed_value, 3, "normal"):
			player_seats[int(model.opening.player_seat)] = seed_value
	ctx.eq(player_seats.size(), 3, "玩家可抽到地主和两名农民任一席")
	model.close()
	var screen := Screen.new()
	if not screen.mobile_layout:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(1440, 900)
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.dev_heroes_enabled = false
	screen.model.slot = "res://.local/LandlordModeTests/mobile_slot.json" if screen.mobile_layout else "res://.local/LandlordModeTests/slot.json"
	screen.setup_seed = int(player_seats.get(1, 0))
	await process_frame
	_check_lobby_layout(screen)
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 800) if screen.mobile_layout else Vector2i(1100, 800)
	await process_frame
	screen._layout()
	await process_frame
	_check_lobby_layout(screen)
	var entry: Button = screen.page_root.find_child("Mode3", true, false)
	ctx.check(entry != null, "大厅存在斗地主场入口")
	if entry != null:
		await _tap(entry)
		ctx.eq(screen.page, "landlord_modes", "大厅斗地主入口打开玩法选择")
		await _tap(screen.page_root.find_child("ModeLandlord", true, false))
		ctx.eq(screen.page, "select", "点击普通斗地主场进入选将页")
		ctx.check(screen.model.skill_candidates.is_empty(), "普通斗地主场无需选契约技能")
		ctx.eq(screen.model.opening.identity, "landlord", "选将页显示已抽取身份")
		ctx.eq(int(screen.model.opening.seat_number), 1, "地主显示为1号位")
		var hero_id: String = screen.model.candidates[0].hero_id
		await _tap(screen.hero_buttons[hero_id])
		await _tap(screen.confirm_hero_button)
		ctx.eq(screen.page, "table", "选将后进入三人牌桌")
		ctx.eq(screen.obs.mode_id, String(Modes.MODE_ID_LANDLORD), "游戏使用斗地主模式")
		ctx.eq(screen.obs.players.size(), 3, "牌桌恰有三名角色")
		ctx.eq(screen.obs.players[0].identity_id, "landlord", "地主公开")
		ctx.eq(screen.obs.players[1].identity_id, "farmer", "农民公开")
		ctx.eq(screen.obs.players[2].identity_id, "farmer", "另一农民公开")
		ctx.eq(int(screen.obs.players[0].max_health), int(Model.Pool.find(hero_id).max_health) + 1, "地主在武将基础体力上限上加一")
		ctx.eq(screen.obs.observer_seat_number, 1, "确认选将后保留身份与座次")
		ctx.check(screen.obs.players.all(func(player: Dictionary) -> bool:
			return screen._seat_card(int(player.seat_id)) != null), "三个席位均有操作区")
		# Start a deterministic hand without hero prompts to exercise the action controls.
		ctx.check(screen.model.start(91, 3, "normal"), "准备强易操作测试牌桌")
		screen._refresh(true)
		var skill: Button = screen.action_root.get_node_or_null("Skill_qiangyi")
		ctx.check(skill != null and skill.visible, "地主出牌阶段显示强易按钮")
		if skill != null:
			await _tap(skill)
			await _tap(screen.action_root.get_node("Confirm"))
			_advance_ui(screen)
			ctx.eq(_reason(screen.model.runner.session), "landlord_qiangyi_target", "发动强易后提示选择目标")
			await _tap(screen._seat_card(2))
			await _tap(screen.action_root.get_node("Confirm"))
			_advance_ui(screen)
			ctx.eq(_reason(screen.model.runner.session), "landlord_qiangyi_return", "暗取后必须选择归还牌")
			ctx.check(screen.action_root.get_node("Pass").disabled, "不能跳过归还")
			var first_card: Button = screen.hand_scroll.get_child(0).get_child(0)
			await _tap(first_card)
			await _tap(screen.action_root.get_node("Confirm"))
			_advance_ui(screen)
			ctx.eq(screen.obs.pending_request.get("kind_token", ""), "CHOOSE_ACTION", "归还后继续出牌阶段")
			screen._return_lobby()
			screen._load_game()
			ctx.eq(screen.page, "table", "从大厅继续斗地主存档")
			ctx.eq(screen.obs.mode_id, String(Modes.MODE_ID_LANDLORD), "继续游戏保留斗地主模式")
		await _check_farmer_reward_buttons(screen)
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()


func _check_farmer_reward_buttons(screen: Control) -> void:
	ctx.check(screen.model.start(91, 3, "normal", [], 3), "准备真人农民牌桌")
	var session: RefCounted = screen.model.runner.session
	var survivor: RefCounted = session.store.player(3)
	survivor.health = 2
	session.kernel.consume_pending_request()
	session.kernel.start_death(2, 1, &"landlord_test")
	session.advance()
	screen._refresh(true)
	ctx.check(screen.side_root.visible, "只向存活的真人农民显示奖励操作区")
	var buttons: Array = screen.choice_scroll.get_child(0).get_children() if screen.choice_scroll != null else []
	var labels := buttons.map(func(button: Button) -> String: return button.text)
	ctx.eq(labels, ["摸两张牌", "回复1点体力"], "阵亡奖励的两个操作按钮可见")
	if labels.has("回复1点体力"):
		await _tap(buttons[labels.find("回复1点体力")])
		await _tap(screen.action_root.get_node("Confirm"))
		session.advance()
		ctx.eq(survivor.health, 3, "点击确认后回复一点体力")


func _contract_selection_and_table() -> void:
	ctx.begin_test("斗地主契约场入口、选将选技、存档和再来一局")
	var screen := Screen.new()
	if not screen.mobile_layout:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(1440, 900)
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.dev_heroes_enabled = false
	screen.model.delay_ms = 0
	screen.model.slot = "res://.local/LandlordModeTests/mobile_contract.json" if screen.mobile_layout else "res://.local/LandlordModeTests/contract.json"
	screen.setup_seed = 67
	await _tap(screen.page_root.find_child("Mode3", true, false))
	var row: HBoxContainer = screen.page_root.find_child("LandlordModes", true, false)
	ctx.eq(row.get_child_count(), 2, "中转页只有两种斗地主玩法")
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1280, 800) if screen.mobile_layout else Vector2i(1100, 800)
	await process_frame
	screen._layout()
	await process_frame
	row = screen.page_root.find_child("LandlordModes", true, false)
	for card in row.get_children():
		var area: Rect2 = card.get_global_rect()
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(area), "玩法卡片完整可点击")
		for child in card.get_children():
			if child is Label:
				ctx.check(area.encloses(child.get_global_rect()), "玩法文字完整位于卡片内")
	await _tap(screen.page_root.get_node("BackToLobby"))
	ctx.eq(screen.page, "lobby", "玩法选择页可返回大厅")
	await _tap(screen.page_root.find_child("Mode3", true, false))
	await _tap(screen.page_root.find_child("ModeLandlord", true, false))
	await _tap(screen.page_root.find_child("BackFromSelection", true, false))
	ctx.eq(screen.page, "landlord_modes", "普通斗地主选将可返回玩法选择")
	await _tap(screen.page_root.find_child("ModeLandlordContract", true, false))
	ctx.eq(screen.page, "select", "契约斗地主打开选将选技")
	await _tap(screen.page_root.find_child("BackFromSelection", true, false))
	ctx.eq(screen.page, "landlord_modes", "契约斗地主选将可返回玩法选择")
	ctx.check(screen.model.opening.is_empty(), "返回时丢弃未确认的选将")
	await _tap(screen.page_root.find_child("ModeLandlordContract", true, false))
	ctx.eq(screen.page_root.get_node("SelectionStep").text, "斗地主·契约场", "选将标题显示玩法名称")
	var role := str(screen.model.opening.identity)
	ctx.check(role in ["landlord", "farmer"], "选将按斗地主显示身份")
	ctx.eq(screen.page_root.find_child("Team", true, false).text, screen.IDENTITIES.get(role), "契约选将显示地主或农民")
	var hero_id: String = screen.model.candidates[0].hero_id
	await _tap(screen.hero_buttons[hero_id])
	ctx.check(screen.confirm_hero_button.disabled, "只选武将无法确认")
	ctx.eq(screen.model.skill_candidates.size(), 3, "选将后提供三个契约技能")
	var skill_id: String = screen.model.skill_candidates[0].skill_id
	await _tap(screen.contract_panel.find_child("Skill_" + skill_id, true, false))
	ctx.check(not screen.confirm_hero_button.disabled, "选完武将和契约技能后才能确认")
	await _tap(screen.confirm_hero_button)
	ctx.eq(screen.page, "table", "确认契约后进入牌桌")
	ctx.eq(screen.obs.mode_id, String(Modes.MODE_ID_LANDLORD_CONTRACT), "牌桌使用独立的斗地主契约模式")
	ctx.eq(screen.obs.players.map(func(player: Dictionary): return player.identity_id), ["landlord", "farmer", "farmer"], "保留一地主两农民的公开身份")
	for player: Dictionary in screen.obs.players:
		var base_health := int(Model.Pool.find(player.hero_id).max_health)
		ctx.eq(int(player.max_health), base_health + (1 if player.is_lord else 0), "契约场仅为地主提高体力上限")
	ctx.eq(screen.identities_label.text, "地主 1  ·  农民 2", "牌桌显示斗地主阵营人数")
	var own := int(screen.model.player_seat)
	ctx.eq(screen.obs.players[own - 1].hero_runtime.contract_skill_id, skill_id, "玩家获得所选契约技能")
	ctx.check(screen.obs.players.all(func(player: Dictionary) -> bool:
		return not player.hero_runtime.get("contract_skill_id", "").is_empty()), "三名角色都获得契约技能")
	var session: RefCounted = screen.model.runner.session
	ctx.check(session.kernel.landlord.owns_skills(session.kernel, 1), "地主保留飞扬、跋扈和强易")
	ctx.check(not session.kernel.landlord.owns_skills(session.kernel, 2), "农民不获得地主技能")
	screen._return_lobby()
	screen._load_game()
	ctx.eq(screen.page, "table", "大厅可以继续斗地主契约存档")
	ctx.eq(screen.obs.mode_id, String(Modes.MODE_ID_LANDLORD_CONTRACT), "继续游戏保留模式")
	ctx.eq(screen.obs.players[own - 1].hero_runtime.contract_skill_id, skill_id, "继续游戏保留契约技能")

	screen.model.toggle_autoplay()
	for _step in range(2500):
		var tick: Dictionary = screen.model.runner.tick()
		if not tick.ok or tick.status == "FINISHED": break
	screen._refresh(true)
	ctx.check(screen.obs.get("victory", {}).get("finished", false), "契约场可正常进行到胜负结算")
	screen._show_page("result")
	var result := screen.page_root.get_node_or_null("MatchResult")
	ctx.check(result != null, "斗地主契约场可进入结算页")
	if result != null:
		ctx.check(result.get_children().any(func(child: Node) -> bool:
			return child is Label and child.text.contains("斗地主·契约场")), "结算页显示模式名称")
		await _tap(result.find_child("Rematch", true, false))
		ctx.eq(screen.page, "select", "再来一局进入选将")
		ctx.eq(screen.model.opening.get("mode_id"), Modes.MODE_ID_LANDLORD_CONTRACT, "再来一局保持斗地主契约模式")
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()


func _check_lobby_layout(screen: Control) -> void:
	var row: HBoxContainer = screen.page_root.find_child("LobbyModes", true, false)
	var links: HBoxContainer = screen.page_root.find_child("LobbyLinks", true, false)
	ctx.eq(row.get_child_count(), 4, "其他四个模式按钮同排")
	var first: Rect2 = row.get_child(0).get_global_rect()
	var previous := Rect2()
	for child in row.get_children():
		var tile: Rect2 = child.get_global_rect()
		ctx.eq(tile.size, first.size, "所有模式卡等宽等高")
		ctx.eq(tile.position.y, first.position.y, "所有模式卡顶边对齐")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(tile), "模式卡完整位于大厅内")
		ctx.check(not tile.intersects(previous), "相邻入口互不遮挡")
		for label in child.get_children():
			if label is Label:
				ctx.check(tile.encloses(label.get_global_rect()), "模式卡内文字框完整可见")
		previous = tile
	var landlord: Button = screen.page_root.find_child("Mode3", true, false)
	var banner := landlord.get_global_rect()
	ctx.check(banner.position.y > first.end.y and banner.end.y < links.global_position.y,
		"斗地主单独位于四个模式下方、快捷按钮上方")
	ctx.check(banner.position.x > first.position.x and banner.end.x < previous.end.x, "斗地主入口略窄于上排整体")
	ctx.check(absf(banner.get_center().x - (first.position.x + previous.end.x) * 0.5) <= 1,
		"斗地主入口水平居中")
	ctx.check(banner.size.y >= 112, "斗地主入口留出加高后的内容空间")
	ctx.check(links.position.y >= 20 and links.global_position.y - banner.end.y >= 34,
		"快捷按钮下移并与斗地主入口保持间距")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(links.get_global_rect()), "底部快捷入口完整位于大厅内")
	ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(banner), "斗地主入口完整位于大厅内")
	for label in landlord.get_children():
		if label is Label:
			ctx.check(banner.encloses(label.get_global_rect()), "斗地主入口内文字框完整可见")


func _prepare_skills() -> void:
	ctx.begin_test("跋扈与飞扬的阶段顺序、放弃与弃牌")
	ctx.check(Screen.LANDLORD_SKILLS["跋扈"].contains("次数上限加一"), "技能详情将出杀次数加一归入跋扈")
	for activate in [true, false]:
		var session := _new_session()
		var player: RefCounted = session.store.player(1)
		var judgment := _place_delayed_trick(session, player)
		session.advance()
		ctx.eq(_reason(session), "landlord_bahu_cost", "判定区有牌时提示可发动飞扬")
		ctx.eq(session.kernel.hand_count(1), 5, "开局四张后，跋扈在准备阶段摸一张")
		var prepare_start := _phase_order(session, "PHASE_STARTED", Enums.Phase.PREPARE)
		var prepare_end := _phase_order(session, "PHASE_ENDED", Enums.Phase.PREPARE)
		var bahu: Array = session.journal.events.filter(func(event: Dictionary) -> bool:
			return event.type == "CARDS_DRAWN" and event.get("reason", "") == "landlord_feiyang")
		ctx.check(bahu.size() == 1 and bahu[0].seq > prepare_start and bahu[0].seq < prepare_end,
			"飞扬询问出现时，跋扈已在准备阶段摸了一张")
		ctx.eq(_phase_order(session, "PHASE_STARTED", Enums.Phase.JUDGMENT), -1, "飞扬询问时尚未进入判定阶段")
		ctx.eq(_phase_order(session, "PHASE_STARTED", Enums.Phase.DRAW), -1, "飞扬询问时尚未进入摸牌阶段")
		var battle_log := BattleLog.new(Observe.build(session.kernel, 1), {})
		var draw_events: Array = Events.project(session.kernel, bahu, 1).events
		ctx.check(draw_events.size() == 1 and battle_log.line(draw_events[0]).contains("因跋扈摸了1张牌"), "战报将额外摸牌记为跋扈")
		if activate:
			var cost: Array = session.pending_request().card_candidates.slice(0, 2)
			ctx.check(not _submit(session, {"card_ids": [cost[0]]}), "飞扬拒绝只交一张手牌")
			ctx.check(_submit(session, {"card_ids": cost}), "接受选中的两张手牌")
			session.advance()
			ctx.eq(_reason(session), "landlord_bahu_judgment", "地主选择要弃置的判定牌")
			var restored := Snapshot.restore(Snapshot.export_session(session))
			ctx.check(restored.ok, "飞扬选判定牌时可恢复快照")
			ctx.check(_submit(session, {"card_ids": [judgment]}), "确认移除选中的判定牌")
			session.advance()
			if restored.ok:
				ctx.check(_submit(restored.session, {"card_ids": [judgment]}), "恢复后可继续飞扬")
				restored.session.advance()
				ctx.eq(Snapshot.summaries(restored.session), Snapshot.summaries(session), "恢复后的结算一致")
				restored.session.close()
			var discard: Array = session.zones.cards_in(Zones.DISCARD_PILE)
			ctx.check(discard.has(judgment) and cost.all(func(id: int) -> bool: return discard.has(id)),
				"弃两张手牌并弃置一张判定牌")
			ctx.eq(session.kernel.hand_count(1), 5, "飞扬弃二后仍正常进入摸牌阶段摸二")
			var feiyang: Array = session.journal.events.filter(func(event: Dictionary) -> bool:
				return event.type == "PHASE_ACTION" and event.get("action", "") == "landlord_bahu")
			var draw_start := _phase_order(session, "PHASE_STARTED", Enums.Phase.DRAW)
			ctx.check(feiyang.size() == 1 and feiyang[0].seq > prepare_end and feiyang[0].seq < draw_start,
				"飞扬在跋扈之后、摸牌阶段前完成")
			var discard_events: Array = Events.project(session.kernel, feiyang, 1).events
			ctx.check(discard_events.size() == 1 and battle_log.line(discard_events[0]).contains("发动【飞扬】"), "战报将移除判定牌记为飞扬")
		else:
			ctx.check(_submit(session, {"pass": true}), "地主可以放弃飞扬")
			session.advance(1)
			ctx.eq(session.kernel.hand_count(1), 5, "放弃飞扬无需弃手牌")
			ctx.check(session.zones.cards_in(player.judgment_zone_id).has(judgment), "放弃时保留判定牌给正常判定")
		session.close()
	ctx.end_test()


func _bahu_slash_limit() -> void:
	ctx.begin_test("跋扈增加一次出杀次数，旧存档恢复时刷新候选")
	var session := _new_session()
	var slashes: Array = [Fixture.C_SHA_RED, Fixture.card_ids_of(&"huosha")[0], Fixture.C_SHA_BLACK]
	ctx.check(Fixture.give(session, 1, slashes), "给地主三张杀")
	var spear: int = Fixture.card_ids_of(&"zhangbashemao")[0]
	ctx.check(Fixture.place_equipment(session, 1, spear).ok, "为地主装备丈八蛇矛")
	ctx.eq(session.kernel.action_validator().slash_limit_per_turn(2), 1, "农民出杀上限仍为一次")
	session.advance()
	ctx.eq(session.pending_request().context.get("slash_limit"), 2, "地主出牌候选公布两次上限")
	ctx.check(Fixture.use_card(session, 1, slashes[0], [2]).accepted, "地主使用第一张普通杀")
	session.advance()
	ctx.check(_submit(session, {"pass": true}), "农民放弃响应第一张杀")
	session.advance()
	ctx.eq(session.kernel.slash_used_this_turn(), 1, "第一张杀消耗一次")
	var old_request: RefCounted = session.pending_request()
	ctx.check(old_request.actions.any(func(action: Dictionary) -> bool:
		return action.name == "use_vision_slash"), "丈八蛇矛可以使用第二次出杀额度")
	old_request.context["slash_limit"] = 1
	var validator: RefCounted = session.kernel.action_validator()
	old_request.card_candidates = old_request.card_candidates.filter(func(card_id: int) -> bool:
		return not validator.is_slash_definition(session.kernel.instance_definition_id(card_id)))
	old_request.actions = old_request.actions.filter(func(action: Dictionary) -> bool:
		if action.name == "use_vision_slash":
			return false
		return action.name != "use_card" or not validator.is_slash_definition(session.kernel.instance_definition_id(action.card_id)))
	var play: RefCounted = session.kernel.stack.top()
	play.local["actions_snapshot"] = old_request.actions
	old_request.token = session.kernel.request_token(play, old_request)
	var restored := Snapshot.restore(Snapshot.export_session(session))
	ctx.check(restored.ok, "旧地主出牌请求可以读档")
	if restored.ok:
		session.close()
		session = restored.session
	ctx.eq(session.pending_request().context.get("slash_limit"), 2, "读档后的次数上限为两次")
	ctx.eq(session.kernel.slash_used_this_turn(), 1, "读档保留已经使用的一次")
	ctx.check(Fixture.use_card(session, 1, slashes[1], [3]).accepted, "读档后可使用第二张火杀")
	session.advance()
	ctx.check(_submit(session, {"pass": true}), "农民放弃响应第二张杀")
	session.advance()
	ctx.eq(session.kernel.slash_used_this_turn(), 2, "第二张杀消耗一次")
	ctx.check(not session.pending_request().card_candidates.has(slashes[2]), "第三张杀不在出牌候选内")
	ctx.check(not session.pending_request().actions.any(func(action: Dictionary) -> bool:
		return action.name == "use_vision_slash"), "额度用完后，丈八蛇矛也不能再出杀")
	ctx.check(not Fixture.use_card(session, 1, slashes[2], [2]).accepted, "提交第三张杀会被拒绝")
	session.close()
	ctx.end_test()


func _exchange() -> void:
	ctx.begin_test("强易的暗取、交还、每人一次与中途读档")
	var session := _new_session()
	session.advance()
	var landlord: RefCounted = session.store.player(1)
	var farmer: RefCounted = session.store.player(2)
	var initial_hand: Array = session.zones.cards_in(landlord.hand_zone_id)
	var farmer_hand: Array = session.zones.cards_in(farmer.hand_zone_id)
	ctx.check(_submit(session, {"action_kind": "qiangyi"}), "地主有强易动作")
	session.advance()
	ctx.check(not _submit(session, {"targets": [1]}), "强易不能选择自己")
	ctx.check(_submit(session, {"targets": []}), "暗取前可以取消")
	session.advance()
	ctx.check(_submit(session, {"action_kind": "qiangyi"}), "取消不消耗次数")
	session.advance()
	ctx.check(_submit(session, {"targets": [2]}), "选择第一名农民")
	session.advance()
	ctx.eq(_reason(session), "landlord_qiangyi_return", "暗取一张后请求交还")
	var taken: Array = session.zones.cards_in(landlord.hand_zone_id).filter(func(id: int) -> bool:
		return not initial_hand.has(id))
	ctx.check(taken.size() == 1 and farmer_hand.has(taken[0]), "只从目标手中暗取一张")
	ctx.check(not _submit(session, {"pass": true}), "归还请求不能放弃")
	ctx.check(not Observe.build(session.kernel, 3).pending_request.has("card_candidates"), "旁观农民看不到归还候选")
	var restored := Snapshot.restore(Snapshot.export_session(session))
	ctx.check(restored.ok, "暗取与归还之间可以恢复存档")
	if restored.ok:
		session.close()
		session = restored.session
	ctx.check(_submit(session, {"card_ids": [initial_hand[0]]}), "可归还另一张手牌")
	session.advance()
	ctx.check(session.zones.cards_in(farmer.hand_zone_id).has(initial_hand[0]), "所选手牌实际交给该农民")
	var projected := Events.project(session.kernel, session.journal.events, 3)
	var private_moves: Array = projected.events.filter(func(event: Dictionary) -> bool:
		return event.type == "ZONE_MOVE" and str(event.payload.get("reason", "")).begins_with("landlord_qiangyi_"))
	ctx.check(private_moves.size() == 2 and private_moves.all(func(event: Dictionary) -> bool:
		return event.payload.get("cards_masked", false) and not event.payload.has("card_ids") and not event.payload.has("public_card_faces")),
		"暗取与交还均不公开牌面")
	ctx.check(_submit(session, {"action_kind": "qiangyi"}), "同一出牌阶段仍可对另一名农民发动")
	session.advance()
	ctx.eq(session.pending_request().target_candidates, [3], "已用目标在读档后仍不可重复选择")
	ctx.check(_submit(session, {"targets": [3]}), "可对第二名农民发动")
	session.advance()
	var current: Array = session.zones.cards_in(landlord.hand_zone_id)
	ctx.check(_submit(session, {"card_ids": [current.back()]}), "可以交还刚取得的手牌")
	session.advance()
	ctx.check(not session.pending_request().actions.any(func(action: Dictionary) -> bool:
		return action.name == "qiangyi"), "两名农民各用一次后强易不再可用")
	session.close()
	ctx.end_test()


func _tower_interactions() -> void:
	ctx.begin_test("飞扬和强易沿用监天塔保护")
	var session := _new_session({"original_heroes": [{"seat_id": 1, "hero_id": "jiantian_tazhu"}]})
	var player: RefCounted = session.store.player(1)
	var tower: int = session.zones.cards_in(player.treasure_zone_id)[0]
	var move: RefCounted = session.zones.make_request(player.treasure_zone_id, player.hand_zone_id, [tower], &"landlord_test")
	ctx.check(session.zones.move_cards(move).ok, "将地主的监天塔放到其手牌")
	var judgment := _place_delayed_trick(session, player)
	session.advance()
	var cost: Array = session.pending_request().card_candidates
	ctx.check(not cost.has(tower), "飞扬排除受保护的监天塔")
	ctx.check(_submit(session, {"card_ids": cost.slice(0, 2)}), "飞扬仍可选择两张普通手牌")
	session.advance()
	ctx.check(_submit(session, {"card_ids": [judgment]}), "正常移除判定区的牌")
	session.advance()
	ctx.check(_submit(session, {"action_kind": "qiangyi"}), "地主可发动强易")
	session.advance()
	ctx.check(_submit(session, {"targets": [2]}), "强易选择农民")
	session.advance()
	var health_before: int = player.max_health
	ctx.check(_submit(session, {"card_ids": [tower]}), "选择交还监天塔时触发司命")
	session.advance()
	ctx.eq(player.max_health, health_before - 1, "司命按原规则降低体力上限")
	ctx.eq(_reason(session), "landlord_qiangyi_return", "移牌被防止后仍需归还一张牌")
	cost = session.pending_request().card_candidates
	ctx.check(not cost.has(tower) and not cost.is_empty(), "重新提供可继续归还的牌")
	ctx.check(_submit(session, {"card_ids": [cost[0]]}), "交还另一张牌完成交换")
	session.advance()
	ctx.eq(session.pending_request().kind_token(), "CHOOSE_ACTION", "地主继续正常出牌")
	session.close()
	ctx.end_test()


func _farmer_death_rewards() -> void:
	ctx.begin_test("农民阵亡奖励结算与存档")
	for option: String in ["摸两张牌", "回复1点体力"]:
		var session := _new_session()
		session.advance()
		var survivor: RefCounted = session.store.player(3)
		survivor.health = 2
		var hand: int = session.kernel.hand_count(3)
		var landlord_hand: int = session.kernel.hand_count(1)
		session.kernel.consume_pending_request()
		# 有击杀者和无来源的阵亡均由存活队友领奖。
		session.kernel.start_death(2, 1 if option == "摸两张牌" else -1, &"landlord_test")
		session.advance()
		ctx.eq(_reason(session), "landlord_farmer_death_reward", "农民确认阵亡后请求队友选择")
		var request: RefCounted = session.pending_request()
		ctx.check(request != null and request.seat_id == 3, "奖励由存活农民选择")
		ctx.check(request != null and not Observe.project_request(request, 1).candidates_visible, "地主看不到候选选项")
		ctx.check(not _submit(session, {"option": "pass"}), "阵亡奖励只接受两个有效选项")
		if option == "回复1点体力":
			var restored := Snapshot.restore(Snapshot.export_session(session))
			ctx.check(restored.ok, "奖励选择和阵亡结算可恢复")
			if restored.ok:
				session.close()
				session = restored.session
				survivor = session.store.player(3)
		ctx.check(_submit(session, {"option": option}), "接受选择：" + option)
		session.advance()
		ctx.eq(session.kernel.hand_count(3), hand + (2 if option == "摸两张牌" else 0), "选择仅结算对应摸牌")
		ctx.eq(survivor.health, 3 if option == "回复1点体力" else 2, "选择仅结算对应体力回复")
		ctx.eq(session.kernel.hand_count(1), landlord_hand, "地主没有农民阵亡奖励")
		ctx.check(session.state.victory == null, "奖励结束后继续对局")
		session.close()
	ctx.end_test()


func _victory() -> void:
	ctx.begin_test("农民与地主的胜负条件")
	var session := _new_session()
	session.advance()
	ctx.eq(session.state.turn.turn_seat_id, 1, "地主先行动")
	ctx.eq(session.store.player(1).max_health, 5, "地主开局体力上限增加一点")
	ctx.eq(session.store.player(1).health, 5, "地主以增加后的体力上限开局")
	var survivor_hand: int = session.kernel.hand_count(3)
	session.kernel.consume_pending_request()
	session.kernel.start_death(2, 1, &"landlord_test")
	session.advance()
	ctx.check(not session.store.player(2).alive, "第一名农民完成阵亡结算")
	ctx.eq(session.kernel.hand_count(3), survivor_hand + 2, "满体力的存活农民直接摸两张牌")
	ctx.check(session.state.victory == null, "仅一名农民阵亡时继续对局")
	session.kernel.consume_pending_request()
	session.kernel.start_death(3, 1, &"landlord_test")
	session.advance()
	ctx.check(session.state.victory != null and session.state.victory.winning_camp == Modes.CAMP_LANDLORD,
		"两名农民皆阵亡时地主获胜")
	ctx.check(session.pending_request() == null, "最后一名农民阵亡时直接结算胜负")
	session.close()
	session = _new_session()
	session.advance()
	session.kernel.consume_pending_request()
	session.kernel.start_death(1, 2, &"landlord_test")
	session.advance()
	ctx.check(session.state.victory != null and session.state.victory.winning_camp == Modes.CAMP_FARMER,
		"地主阵亡时农民获胜")
	session.close()
	ctx.end_test()


func _ai_matches(contract: bool) -> void:
	ctx.begin_test("斗地主契约 AI 整局" if contract else "带原生武将技能的斗地主 AI 整局")
	var model := Model.new()
	model.delay_ms = 0
	model.slot = "res://.local/LandlordModeTests/ai.json"
	for seed_value in range(63, 69):
		model.dev_heroes_enabled = seed_value % 2 == 0
		if not model.prepare(seed_value, 3, "hard" if seed_value % 2 == 0 else "normal", 0, contract):
			ctx.check(false, "选将准备失败，种子 %d" % seed_value)
			continue
		model.choose_hero(model.candidates[0].hero_id)
		if contract: model.choose_skill(model.skill_candidates[0].skill_id)
		if not model.confirm_hero():
			ctx.check(false, "无法开局，种子 %d" % seed_value)
			continue
		model.toggle_autoplay()
		for _step in range(2500):
			var tick: Dictionary = model.runner.tick()
			if not tick.ok:
				ctx.check(false, "AI 推进失败，种子 %d：%s" % [seed_value, tick])
				break
			if tick.status == "FINISHED":
				break
		ctx.check(model.runner.session.state.victory != null, "AI 可打到胜负结算，种子 %d" % seed_value)
		model.close()
	ctx.end_test()


func _new_session(options: Dictionary = {}) -> RefCounted:
	var session := Model.Session.new()
	ctx.check(session.create_default_test_f2_session(57, 3, Modes.MODE_ID_LANDLORD, options), "创建三人规则会话")
	return session


func _place_delayed_trick(session: RefCounted, player: RefCounted) -> int:
	var judgment: int = session.zones.cards_in(Zones.MAIN_DECK).filter(func(id: int) -> bool:
		return session.kernel.instance_definition_id(id) == &"lebusishu")[0]
	var move: RefCounted = session.zones.make_request(Zones.MAIN_DECK, player.judgment_zone_id, [judgment], &"landlord_test")
	ctx.check(session.zones.move_cards(move).ok, "放置延时锦囊")
	return judgment


func _submit(session: RefCounted, payload: Dictionary) -> bool:
	var pending: RefCounted = session.pending_request()
	if pending == null: return false
	var choice := Observe.project_request(pending, int(pending.seat_id))
	return session.submit_decision(int(pending.seat_id), Codec.encode(choice, payload)).accepted


func _reason(session: RefCounted) -> String:
	var request: RefCounted = session.pending_request()
	return "" if request == null else str(request.context.get("reason", ""))


func _phase_order(session: RefCounted, event_type: String, phase: int) -> int:
	for event in session.journal.events:
		if event.type == event_type and event.get("phase", -1) == phase:
			return int(event.seq)
	return -1


func _advance_ui(screen: Control) -> void:
	screen.model.step()
	screen._refresh(true)


func _tap(button: Button) -> void:
	await process_frame
	var position := root.get_final_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = pressed
		root.push_input(event)
		await process_frame
