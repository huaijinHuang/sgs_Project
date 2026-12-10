extends SceneTree

const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Model = preload("res://src/presentation/ui/ui_session.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")
const Catalog = preload("res://src/data/hero_catalog.gd")
const Skills = preload("res://src/data/contract_skill_pool.gd")
const Observe = preload("res://src/rules/observation/observation_builder.gd")
const Codec = preload("res://src/presentation/controllers/decision_codec.gd")
const Enums = preload("res://src/data/f2_enums.gd")
const Play = preload("res://src/rules/turns/play_frame.gd")

var ctx := Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	ctx.begin_suite("契约场")
	await _selection_ui()
	await _honglian_qihai_ui()
	await _chunqiu_fortune_ui()
	await _fairy_chunqiu_ui()
	await _longgong_contract_marks_ui()
	_duzun_awakening()
	_match_round_trips()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _selection_ui() -> void:
	ctx.begin_test("大厅入口、选将选技、保存继续")
	root.size = Vector2i(1440, 900)
	var screen := Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.dev_heroes_enabled = false
	screen.model.slot = "res://.local/ContractModeTests/slot.json"
	screen.setup_seed = 20261122
	var entry: Button = screen.page_root.find_child("ModeContract", true, false)
	ctx.check(entry != null, "大厅存在契约场入口")
	if entry != null:
		await _tap(entry)
		ctx.eq(screen.page, "select", "打开契约场选将页")
		_check_selection_layout(screen)
		var hero_id: String = screen.model.candidates[0].hero_id
		await _tap(screen.hero_buttons[hero_id])
		ctx.check(screen.confirm_hero_button.disabled, "只选武将时无法确认")
		var candidates: Array = screen.model.skill_candidates
		ctx.eq(candidates.size(), 3, "选将后显示三个候选技能")
		var skill_id: String = candidates[0].skill_id
		ctx.check(not screen.model.choose_skill("not_offered"), "拒绝候选以外的技能")
		var choice: Button = screen.contract_panel.find_child("Skill_" + skill_id, true, false)
		ctx.check(choice != null, "候选技能有可操作按钮")
		if choice != null:
			await _tap(choice)
			root.size = Vector2i(1100, 800)
			await process_frame
			screen._layout()
			await process_frame
			_check_selection_layout(screen)
			screen.mobile_layout = true
			root.min_size = Vector2i.ZERO
			Screen.MobileLayout.configure(root)
			await process_frame
			screen._layout()
			await process_frame
			_check_selection_layout(screen)
			ctx.eq(screen.model.selected_hero, hero_id, "缩放时保留已选武将")
			ctx.eq(screen.model.selected_skill, skill_id, "缩放时保留已选技能")
			ctx.check(not screen.confirm_hero_button.disabled, "选完武将和契约技能后可以确认")
			await _tap(screen.confirm_hero_button)
			ctx.eq(screen.page, "table", "进入牌桌")
			ctx.eq(screen.obs.mode_id, String(Modes.MODE_ID_CONTRACT), "牌桌使用正确的模式")
			var own_seat: int = screen.model.player_seat
			var runtime: Dictionary = screen.obs.players[own_seat - 1].hero_runtime
			ctx.eq(runtime.contract_skill_id, skill_id, "契约技能进入真实武将状态")
			ctx.check(runtime.skills.has(skill_id), "规则层识别新增技能")
			screen._open_match_hero(own_seat)
			ctx.check(screen.modal_content.get_children().any(func(child: Node): return child.name == "MatchHeroScroll"), "可打开武将技能详情")
			screen._close_modal()
			screen._return_lobby()
			screen._load_game()
			ctx.eq(screen.page, "table", "从大厅继续契约场存档")
			if screen.page == "table":
				ctx.eq(screen.obs.players[own_seat - 1].hero_runtime.contract_skill_id, skill_id, "继续游戏保留所选技能")
			screen._return_lobby()
			screen._begin_mode(4)
			ctx.check(screen.model.skill_candidates.is_empty(), "传统 2v2 不显示契约候选")
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()

func _honglian_qihai_ui() -> void:
	ctx.begin_test("红莲魔尊能在出牌阶段点击契约技能气海")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1440, 900)
	var screen := Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.dev_heroes_enabled = false
	screen.model.delay_ms = 0
	screen.model.slot = "res://.local/ContractModeTests/qihai_slot.json"
	# 红莲魔尊可选且能借到气海，首个真人请求为石莲。
	screen.setup_seed = 35
	await _tap(screen.page_root.find_child("ModeContract", true, false))
	var honglian: Button = screen.hero_buttons.get("honglian_mozun")
	ctx.check(honglian != null, "固定种子提供红莲魔尊")
	if honglian == null:
		await Cleanup.dispose_screen(self, screen)
		ctx.end_test()
		return
	await _tap(honglian)
	var qihai_offer: Button = screen.contract_panel.find_child("Skill_qihai", true, false)
	ctx.check(qihai_offer != null, "固定种子提供契约技能气海")
	if qihai_offer == null:
		await Cleanup.dispose_screen(self, screen)
		ctx.end_test()
		return
	await _tap(qihai_offer)
	await _tap(screen.confirm_hero_button)
	var prepare_request := _advance_to_human_request(screen)
	ctx.eq(prepare_request.get("context", {}).get("reason"), "honglian_shilian", "进入红莲魔尊的准备阶段")
	var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
	ctx.check(strip.get_node_or_null("Skill_qihai") == null, "准备阶段不显示气海发动按钮")
	var shilian: Button = strip.get_node("Skill_shilian")
	ctx.check(not shilian.disabled, "准备阶段仍可发动石莲")
	await _tap(screen.action_root.get_node("Pass"))
	var request := _advance_to_human_request(screen)
	ctx.eq(request.get("kind_token"), "CHOOSE_ACTION", "进入自己的出牌阶段")
	ctx.check(request.get("actions", []).any(func(action: Dictionary): return action.name == "qihai"), "规则层允许发动气海")
	var qihai: Button
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		await process_frame
		qihai = strip.get_node_or_null("Skill_qihai")
		ctx.check(qihai != null and not qihai.disabled and qihai.is_visible_in_tree(), "%s 技能栏显示可点击的气海" % dimensions)
		if qihai != null:
			ctx.check(Rect2(screen.global_position, screen.size).encloses(qihai.get_global_rect()), "%s 气海按钮完整显示" % dimensions)
	if qihai != null:
		await _tap(qihai)
		ctx.eq(screen.draft.get("action_kind"), "qihai", "点击按钮选中气海")
		await _tap(screen.action_root.get_node("Confirm"))
		var cost := _advance_to_human_request(screen)
		ctx.eq(cost.get("context", {}).get("reason"), "qihai_cost", "确认后进入气海弃牌流程")
		ctx.eq(cost.get("min_count"), 4, "需要弃置与存活人数相同的四张手牌")
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()

func _chunqiu_fortune_ui() -> void:
	ctx.begin_test("借到春秋的角色在武将牌上分别显示当前气运")
	var catalog := Catalog.new()
	catalog.load_default()
	var pool := Skills.available(catalog)
	var heroes := ["qinbaisheng", "fangfei_xianzi", "qihai_laozu", "honglian_mozun"]
	var rows := []
	for index in range(heroes.size()):
		rows.append({"seat_id": index + 1, "hero_id": heroes[index]})
	var seed_value := 1
	for candidate in range(1, 1000):
		var fairy_offer := Skills.offer(pool, catalog.find(heroes[1]), candidate, 2)
		var qihai_offer := Skills.offer(pool, catalog.find(heroes[2]), candidate, 3)
		if fairy_offer.any(func(skill: Dictionary): return skill.skill_id == "chunqiu") and qihai_offer.any(func(skill: Dictionary): return skill.skill_id == "chunqiu"):
			seed_value = candidate
			break
	var skills := {1: Skills.offer(pool, catalog.find(heroes[0]), seed_value, 1)[0].skill_id, 2: "chunqiu", 3: "chunqiu", 4: Skills.offer(pool, catalog.find(heroes[3]), seed_value, 4)[0].skill_id}
	var screen := Screen.new()
	root.size = Vector2i(1440, 900)
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	var started: bool = screen.model.start(seed_value, 4, "normal", rows, 1, skills)
	ctx.check(started, "进入指定春秋组合的真实契约场")
	if started:
		screen._show_page("table")
		for mobile in [false, true]:
			screen.mobile_layout = mobile
			screen.model.set_fangfei_skin("real" if mobile else "", false)
			if mobile: Screen.MobileLayout.configure(root)
			await process_frame
			screen._layout()
			await process_frame
			for seat in [2, 3]:
				var card: Button = screen.table_root.get_node("Seat%d" % seat)
				var badge: Label = card.get_node_or_null("ChunqiuFortune")
				ctx.check(badge != null and badge.is_visible_in_tree(), "席位 %d 显示气运" % seat)
				if badge != null:
					ctx.eq(badge.text, "气运 9", "开局显示初始气运")
					var rect := badge.get_global_rect()
					ctx.check(card.get_global_rect().encloses(rect), "气运完整留在武将牌内")
					var text_width := badge.get_theme_font("font").get_string_size(badge.text, HORIZONTAL_ALIGNMENT_LEFT, -1, badge.get_theme_font_size("font_size")).x
					ctx.check(text_width + badge.get_theme_stylebox("normal").get_minimum_size().x <= rect.size.x, "气运文字完整显示")
					ctx.check(not rect.intersects(card.get_node("SeatState").get_global_rect()), "气运与原生状态分行")
					ctx.check(not rect.intersects(card.get_node("Equipment").get_global_rect()), "气运行不覆盖公开牌")
		ctx.check(screen.table_root.get_node("Seat2/HeroSkin").visible, "移动布局覆盖芳菲皮肤")
		ctx.check(screen.table_root.get_node_or_null("Seat4/ChunqiuFortune") == null, "红莲魔尊沿用原有状态栏")
		var session: RefCounted = screen.model.runner.session
		var holder: RefCounted = session.store.player(2)
		holder.hero_runtime.fortune = 1
		session.kernel.consume_pending_request()
		session.kernel.apply_health_loss(2, holder.health)
		session.kernel.start_dying_if_needed(2, 1)
		session.advance()
		var request: Dictionary = Observe.project_request(session.state.pending_request, 2)
		ctx.eq(request.get("context", {}).get("reason"), "honglian_chunqiu", "借到的春秋实际触发")
		var answer := Codec.encode(request, {"option": "气运-1，恢复并摸牌"})
		ctx.check(session.submit_decision(2, answer).accepted, "发动春秋")
		session.advance()
		screen._refresh(true)
		var fairy_fortune: Label = screen.table_root.get_node_or_null("Seat2/ChunqiuFortune")
		var qihai_fortune: Label = screen.table_root.get_node_or_null("Seat3/ChunqiuFortune")
		ctx.eq(fairy_fortune.text if fairy_fortune != null else "", "气运 0", "发动后刷新至零")
		ctx.eq(qihai_fortune.text if qihai_fortune != null else "", "气运 9", "其他角色气运独立")
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()

func _fairy_chunqiu_ui() -> void:
	ctx.begin_test("玩家用芳菲仙子借春秋时仍可发动仙灵")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1440, 900)
	var screen := Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.dev_heroes_enabled = false
	screen.model.slot = "res://.local/ContractModeTests/fairy_chunqiu_slot.json"
	var started := false
	for seed_value in range(1, 100):
		if not screen.model.prepare(seed_value, 4, "normal", 0, true): continue
		if not screen.model.choose_hero("fangfei_xianzi"): continue
		if not screen.model.choose_skill("chunqiu"): continue
		started = screen.model.confirm_hero()
		break
	ctx.check(started, "从真实候选中选中芳菲仙子和春秋")
	if started:
		screen._show_page("table")
		var seat: int = screen.model.player_seat
		var session: RefCounted = screen.model.runner.session
		session.state.frames.clear()
		session.state.pending_request = null
		session.state.turn.begin_turn(seat, 1)
		session.state.turn.enter_phase(Enums.Phase.PLAY, Enums.Phase.PLAY)
		var play := Play.new()
		play.local = {"seat_id": seat}
		session.kernel.push_frame(play)
		session.advance()
		screen._refresh(true)
		ctx.check(screen.model.save().ok, "保存带有春秋的芳菲仙子出牌阶段")
		for mobile in [false, true]:
			screen.mobile_layout = mobile
			if mobile: Screen.MobileLayout.configure(root)
			screen._load_game()
			await process_frame
			var request: Dictionary = screen.obs.get("pending_request", {})
			ctx.eq(request.get("kind_token"), "CHOOSE_ACTION", "读档恢复自己的出牌阶段")
			var card: Button = screen.own_root.get_node("Seat%d" % seat)
			var fortune: Label = card.get_node_or_null("ChunqiuFortune")
			ctx.eq(fortune.text if fortune != null else "", "气运 9", "保留春秋气运")
			var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
			for id in ["huiwu", "shilian", "zhouli", "guangyin"]:
				ctx.check(not strip.has_node("Skill_" + id), "技能栏没有未获得的红莲技能 " + id)
			var fairy_buttons := strip.get_children().filter(func(child: Node): return child is Button and child.text.contains("仙灵"))
			ctx.eq(fairy_buttons.size(), 3, "桌面及移动布局均显示三个仙灵按钮")
			if not fairy_buttons.is_empty():
				await _tap(fairy_buttons[0])
				ctx.eq(screen.draft.get("action_kind"), "xianling_1", "点击无中生有对应的仙灵按钮")
				await _tap(screen.action_root.get_node("Confirm"))
				_advance_to_human_request(screen)
				ctx.eq(screen.model.runner.session.store.player(seat).hero_runtime.energy, 2, "仙灵结算并消耗一点仙气")
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()

func _longgong_contract_marks_ui() -> void:
	ctx.begin_test("芳菲仙子借龙祖时不显示殇，气宗仍显示殇")
	var catalog := Catalog.new()
	catalog.load_default()
	var pool := Skills.available(catalog)
	var heroes := ["fangfei_xianzi", "qinbaisheng", "longgong", "qihai_laozu"]
	var rows := []
	for index in range(heroes.size()):
		rows.append({"seat_id": index + 1, "hero_id": heroes[index]})
	var screen := Screen.new()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1440, 900)
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.slot = "res://.local/ContractModeTests/longgong_contract_marks_slot.json"
	var started := false
	for seed_value in range(1, 1000):
		if not Skills.offer(pool, catalog.find(heroes[0]), seed_value, 1).any(func(skill): return skill.skill_id == "longzu"): continue
		if not Skills.offer(pool, catalog.find(heroes[1]), seed_value, 2).any(func(skill): return skill.skill_id == "qizong"): continue
		var skills := {1: "longzu", 2: "qizong", 3: Skills.offer(pool, catalog.find(heroes[2]), seed_value, 3)[0].skill_id, 4: Skills.offer(pool, catalog.find(heroes[3]), seed_value, 4)[0].skill_id}
		started = screen.model.start(seed_value, 4, "normal", rows, 1, skills)
		break
	ctx.check(started, "用真实候选开始包含龙祖和气宗的契约场")
	if started:
		var session: RefCounted = screen.model.runner.session
		var actions: Array = session.kernel.longgong.play_actions(session.kernel, 1)
		ctx.check(actions.any(func(action): return action.skill_id == "longzu"), "芳菲仙子仍可发动龙祖")
		session.kernel.longgong.add_shang(session.kernel, 2, 1)
		screen._show_page("table")
		ctx.check(screen.model.save().ok, "保存带有龙祖和气宗的对局")
		for mobile in [false, true]:
			screen.mobile_layout = mobile
			screen.model.set_fangfei_skin("real" if mobile else "", false)
			if mobile:
				Screen.MobileLayout.configure(root)
				screen._return_lobby()
				screen._load_game()
				ctx.eq(screen.page, "table", "从大厅继续该契约场存档")
				if screen.page != "table": break
			await process_frame
			screen._layout()
			await process_frame
			var fairy_card: Button = screen.own_root.get_node("Seat1")
			var fairy_mark: Label = fairy_card.get_node_or_null("ShangMark")
			ctx.check(fairy_mark == null or not fairy_mark.is_visible_in_tree(), "芳菲仙子借龙祖时武将牌没有殇标记")
			var strip: VBoxContainer = screen.own_root.get_node("SkillStrip")
			ctx.check(not strip.get_children().any(func(child): return child is Label and (child.text.contains("殇") or child.text.contains("三气归来"))), "技能栏没有气宗状态")
			for seat in [2, 3]:
				var mark: Label = screen.table_root.get_node_or_null("Seat%d/ShangMark" % seat)
				ctx.eq(mark.text if mark != null and mark.is_visible_in_tree() else "", "殇 %d" % (1 if seat == 2 else 0), "借用或原生气宗均显示正确的殇数")
			var qizong_state: Label = screen.table_root.get_node("Seat2/SeatState")
			ctx.eq(qizong_state.text, "殇1/13", "只借气宗的角色没有龙祖状态")
	await Cleanup.dispose_screen(self, screen)
	ctx.end_test()

func _advance_to_human_request(screen: Control) -> Dictionary:
	for _step in range(30):
		var request: Dictionary = screen.obs.get("pending_request", {})
		if request.get("candidates_visible", false): return request
		if not screen.model.step().ok: break
		screen._refresh(true)
	return {}

func _check_selection_layout(screen: Control) -> void:
	var scroll: ScrollContainer = screen.page_root.get_node("ContractSelectionScroll")
	var skill_area: Rect2 = screen.contract_panel.get_global_rect()
	var confirm: Rect2 = screen.confirm_hero_button.get_global_rect()
	var viewport := Rect2(screen.global_position, screen.size)
	ctx.eq(screen.hero_buttons.size(), 5, "同一排显示全部五张武将牌")
	for button in screen.hero_buttons.values():
		var card: Rect2 = button.get_global_rect()
		ctx.check(card.size.y >= 278 and scroll.get_global_rect().encloses(card), "武将牌保持完整高度且在可见区域内")
		ctx.check(card.end.y + 16 <= skill_area.position.y, "武将牌与技能区留有间距")
	ctx.check(scroll.get_global_rect().encloses(skill_area), "技能区全部可见")
	ctx.check(viewport.encloses(confirm) and not confirm.intersects(scroll.get_global_rect()), "确认按钮固定在内容区下方")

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

func _duzun_awakening() -> void:
	ctx.begin_test("借用的独尊在第十轮开始时觉醒")
	var catalog := Catalog.new()
	catalog.load_default()
	var pool := Skills.available(catalog)
	var heroes := ["qinbaisheng", "fangfei_xianzi", "qihai_laozu", "honglian_mozun"]
	var seed_value := 1
	while not Skills.offer(pool, catalog.find(heroes[1]), seed_value, 2).any(func(skill): return skill.skill_id == "duzun") and seed_value < 100:
		seed_value += 1
	var rows := []
	var skills := {}
	for index in range(heroes.size()):
		var seat := index + 1
		rows.append({"seat_id": seat, "hero_id": heroes[index]})
		skills[seat] = "duzun" if seat == 2 else Skills.offer(pool, catalog.find(heroes[index]), seed_value, seat)[0].skill_id
	var model := Model.new()
	var started: bool = model.start(seed_value, 4, "normal", rows, 1, skills)
	ctx.check(started, "进入指定独尊组合的契约场")
	if started:
		var session: RefCounted = model.runner.session
		ctx.check(not session.kernel.fairy.has_skill(session.kernel, 2, "duzun"), "借用者开局尚未获得独尊")
		ctx.check(not session.kernel.fairy.has_skill(session.kernel, 4, "duzun"), "红莲魔尊开局尚未获得独尊")
		session.state.story_runtime = {"round": 9, "remaining": []}
		session.kernel.fairy.before_turn(session.kernel, 1)
		ctx.eq(session.state.story_runtime.round, 10, "首个回合进入第十轮")
		ctx.check(session.kernel.fairy.has_skill(session.kernel, 2, "duzun"), "借用者在轮首获得独尊")
		ctx.check(session.kernel.fairy.has_skill(session.kernel, 4, "duzun"), "红莲魔尊同时获得独尊")
	model.close()
	ctx.end_test()

func _match_round_trips() -> void:
	ctx.begin_test("不同种子混合原生技能与契约技能，并验证 AI 和快照")
	var catalog := Catalog.new()
	catalog.load_default()
	var pool := Skills.available(catalog)
	var model := Model.new()
	model.delay_ms = 0
	var seen := {}
	for seed_value in range(120, 148):
		model.dev_heroes_enabled = seed_value % 2 == 0
		if not model.prepare(seed_value, 4, "normal", 1, true):
			ctx.check(false, "无法准备契约场 %d" % seed_value)
			continue
		var hero: Dictionary = model.candidates[seed_value % model.candidates.size()]
		model.choose_hero(hero.hero_id)
		ctx.eq(model.skill_candidates, Skills.offer(pool, hero, seed_value, 1), "独立种子可复现候选")
		var candidates: Array = model.skill_candidates.map(func(skill: Dictionary): return skill.skill_id)
		ctx.eq(candidates.size(), 3, "三项候选")
		ctx.eq(candidates.count(candidates[0]) + candidates.count(candidates[1]) + candidates.count(candidates[2]), 3, "候选互异")
		ctx.check(hero.get("skills", []).all(func(skill: Dictionary): return not candidates.has(skill.skill_id)), "候选排除原生技能")
		model.choose_skill(candidates[0])
		if not model.confirm_hero():
			ctx.check(false, "无法开始契约场 %d：%s" % [seed_value, model.message])
			continue
		var opening: Dictionary = model.view()
		for player in opening.players:
			var id: String = player.hero_runtime.contract_skill_id
			seen[id] = true
			ctx.eq(player.hero_runtime.skills.has(id), id != "duzun" or int(opening.round) >= 10, "所选技能按规则生效")
		ctx.eq(model.runner.session.kernel.victory_strategy.strategy_id, Modes.VICTORY_STRATEGY_2V2, "复用传统 2v2 的胜负判定")
		model.toggle_autoplay()
		var play_to_end := seed_value in [120, 127, 133]
		for _step in range(4000 if play_to_end else 80):
			var tick: Dictionary = model.runner.tick()
			if not tick.ok:
				ctx.check(false, "AI 推进失败 %d：%s" % [seed_value, str(tick)])
				break
			if model.runner.session.state.victory != null: break
		if play_to_end:
			ctx.check(model.runner.session.state.victory != null, "契约场可正常打到胜负结算 %d" % seed_value)
		var restored: Dictionary = model.runner.load_snapshot(model.runner.snapshot())
		ctx.check(restored.ok, "混合技能快照可恢复 %d：%s" % [seed_value, str(restored.get("message", restored.get("error", "")))])
		model.close()
	ctx.check(seen.size() >= 16, "多种技能进入实际对局")
	ctx.end_test()
