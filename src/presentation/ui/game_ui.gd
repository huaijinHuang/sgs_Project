extends "res://src/presentation/prototype/prototype_table.gd"
const UIModel = preload("res://src/presentation/ui/ui_session.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const Tracker = preload("res://src/presentation/ui/public_tracker.gd")
const Backdrop = preload("res://src/presentation/ui/ui_backdrop.gd")
const TableBackground = preload("res://src/presentation/ui/table_background.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")
const RngService = preload("res://src/rules/randomness/rng_service.gd")
var tracker: RefCounted = Tracker.new()
var page: String = "lobby"
var page_root: Control
var top_root: Control
var action_root: HBoxContainer
var own_root: Control
var recent_root: Control
var modal_root: Control
var modal_content: VBoxContainer
var modal_kind: String = ""
var modal_tab: String = "operation"
var identities_label: Label
var phase_title: Label
var phase_note: Label
var speed_label: Label
var confirm_hero_button: Button
var selected_label: Label
var hero_buttons: Dictionary = {}
var seat_centers: Dictionary = {}
var play_queue: Array = []
var recent_cards: Array = []
var play_cursor: int = 0
var pending_plays: Dictionary = {}
var departures: Dictionary = {}
var display_hold: float = 0.0
var motion: Tween
var dialog_box: Panel
var _preview_identity: String = ""
var _counter_labels: Array = []
var hand_previous: Button
var hand_next: Button
var _last_public_anchor := Vector2.INF
var background_preferences: RefCounted = TableBackground.new()
var backdrop: Control
var background_dialog: FileDialog

func _ready() -> void:
	model.close()
	model = UIModel.new()
	setup_seed = _random_seed()
	super._ready()
	background_preferences.load_saved()
	backdrop = Backdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	move_child(backdrop, 1)
	action_root = HBoxContainer.new()
	action_root.add_theme_constant_override("separation", 10)
	add_child(action_root)
	own_root = Control.new()
	add_child(own_root)
	recent_root = Control.new()
	recent_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(recent_root)
	page_root = Control.new()
	page_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page_root)
	modal_root = Control.new()
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.visible = false
	add_child(modal_root)
	_layout()
	_show_page("lobby")

func _random_seed() -> int:
	# Entropy chooses an explicit lobby input; it never advances the session RNG.
	var entropy := Crypto.new().generate_random_bytes(4)
	if entropy.size() != 4:
		push_error("Unable to generate a new lobby seed; keeping the current seed.")
		return setup_seed
	var random := RngService.new()
	random.initialize(entropy.decode_u32(0))
	return random.next_int_in_range(1, 999999999)

func _build_top() -> void:
	top_root = Control.new()
	add_child(top_root)
	identities_label = _label(top_root, "", 18, GOLD)
	identities_label.position = Vector2(24, 20)
	phase_title = _label(top_root, "", 22, GOLD)
	phase_title.name = "PhaseTitle"
	phase_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	phase_note = _label(top_root, "", 13, MUTED)
	phase_note.name = "PhaseNote"
	phase_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var tools_row := HBoxContainer.new()
	tools_row.name = "Tools"
	tools_row.add_theme_constant_override("separation", 10)
	top_root.add_child(tools_row)
	_button(tools_row, UI.text("tracker"), func(): _open_modal("tracker"))
	_button(tools_row, UI.text("settings"), func(): _open_modal("settings"))
	_button(tools_row, UI.text("log"), func(): _open_modal("log"))
	var row := HBoxContainer.new()
	row.position = Vector2(24, 61)
	row.add_theme_constant_override("separation", 8)
	top_root.add_child(row)
	_button(row, UI.text("back"), _return_lobby)
	save_button = _button(row, Words.text("prototype.008"), func(): model.save(); _refresh(true))
	_button(row, Words.text("prototype.009"), _load_game)
	auto_button = _button(row, Words.text("prototype.010"), func(): model.toggle_autoplay(); _clear_draft(); _refresh(true))
	status_label = _label(top_root, "", 13, MUTED)
	status_label.position = Vector2(440, 72)
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _layout() -> void:
	if table_root == null: return
	table_root.position = Vector2(24, 110)
	table_root.size = Vector2(size.x - 48, size.y - 364)
	hand_root.position = Vector2(24, size.y - 238)
	hand_root.size = Vector2(size.x - 388, 214)
	side_root.position = Vector2(size.x * 0.30, size.y - 498)
	side_root.size = Vector2(226 if size.x < 1320 else 300, 182)
	_place_center_regions()
	top_root.get_node("Tools").position = Vector2(size.x - 312, 14)
	var compact: bool = size.x < 1320 or size.y < 860
	phase_title.position = Vector2((size.x - 330) * 0.5, 14)
	phase_title.size = Vector2(330, 32)
	phase_title.add_theme_font_size_override("font_size", 18 if compact else 22)
	phase_note.position = Vector2(phase_title.position.x, 48)
	phase_note.size = Vector2(330, 20)
	phase_note.add_theme_font_size_override("font_size", 12 if compact else 13)
	status_label.size = Vector2(size.x - 464, 24)
	if own_root != null:
		own_root.position = Vector2(size.x - 196, size.y - 244)
		own_root.size = Vector2(172, 220)
		action_root.position = Vector2(24, size.y - 300)
		position_recent_cards(false)
	if page_root != null and page != "table": _show_page(page)
	if modal_root != null and modal_root.visible:
		dialog_box.position = (size - dialog_box.size) * 0.5
	_refresh(true)

func _process(delta: float) -> void:
	if page != "table": return
	if modal_root.visible:
		if modal_kind == "tracker": _update_counter()
		return
	display_hold = maxf(0, display_hold - delta)
	_sync_plays()
	if not play_queue.is_empty() and display_hold <= 0:
		_show_play(play_queue.pop_front())
	if not qa_pause and play_queue.is_empty() and display_hold <= 0 and model.runner != null and not model.runner.stopped:
		if not obs.get("victory", {}).get("finished", false): model.step()
	_refresh()
	_sync_plays()

func _refresh(force: bool = false) -> void:
	if page != "table" or status_label == null: return
	super._refresh(force)
	var counts: Dictionary = tracker.remaining_identities(obs)
	var labels: Array = []
	for id in ["lord", "loyalist", "rebel", "spy"]:
		labels.append("%s %d" % [IDENTITIES[id], counts.get(StringName(id), 0)])
	identities_label.text = "  ·  ".join(labels)

func _show_page(next: String) -> void:
	page = next
	_apply_table_background()
	top_root.visible = next == "table"
	table_root.visible = next == "table"
	hand_root.visible = next == "table"
	side_root.visible = false
	own_root.visible = next == "table"
	recent_root.visible = next == "table"
	action_root.visible = next == "table"
	page_root.visible = next != "table"
	_clear(page_root)
	hero_buttons.clear()
	if next == "table":
		_clear_draft()
		last_request = ""
		_refresh(true)
		return
	_label(page_root, "三国杀 · 云庭", 24, GOLD).position = Vector2(40, 28)
	_label(page_root, UI.text("test_note"), 13, MUTED).position = Vector2(40, size.y - 44)
	if next == "lobby": _build_lobby()
	elif next == "select": _build_selection()
	elif next == "pool": _build_pool()

func _build_lobby() -> void:
	var content := VBoxContainer.new()
	content.position = Vector2(maxf(40, (size.x - 900) * 0.5), 150)
	content.size = Vector2(900, 580)
	content.add_theme_constant_override("separation", 20)
	page_root.add_child(content)
	_label(content, UI.text("lobby"), 46, INK)
	_label(content, "入席之前，选择属于你的战场。", 18, MUTED)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	content.add_child(row)
	for seats in [5, 8]:
		var entry := VBoxContainer.new()
		row.add_child(entry)
		var title := UI.text("five") if seats == 5 else UI.text("eight")
		var value: int = seats
		var button := _button(entry, "%s\n\n%d 人围桌 · 经典身份\n\n抽取身份  →  选择武将" % [title, seats], func(): _begin_mode(value), Vector2(438, 250))
		button.add_theme_font_size_override("font_size", 23)
		button.add_theme_stylebox_override("normal", _style(Color("203a3b"), GOLD if seats == 5 else JADE, 14))
		_label(entry, "主公 1 · 忠臣 1 · 反贼 2 · 内奸 1" if seats == 5 else "主公 1 · 忠臣 2 · 反贼 4 · 内奸 1", 14, MUTED)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 16)
	content.add_child(links)
	_button(links, UI.text("pool"), func(): _show_page("pool"), Vector2(150, 48))
	_button(links, UI.text("continue"), _load_game, Vector2(220, 48))
	_button(links, UI.text("settings"), func(): _open_modal("settings"), Vector2(150, 48))
	_label(content, "AI 难度、开局种子可在设置的「对局」中调整。", 14, MUTED)
	_label(content, model.message if model.message != Words.text("prototype.117") else "", 14, WARN)

func _begin_mode(seats: int) -> void:
	setup_seats = seats
	var difficulty: String = ["easy", "normal", "hard"][setup_level]
	if model.prepare(setup_seed, seats, difficulty):
		_preview_identity = str(model.opening.identity)
		_show_page("select")
	else:
		model.message = "开局准备失败，请检查开发武将池与牌表。"
		_show_page("lobby")

func _build_selection() -> void:
	var width: float = minf(1080, size.x - 80)
	var left: float = (size.x - width) * 0.5
	var identity_panel := Panel.new()
	identity_panel.position = Vector2(left, 112)
	identity_panel.size = Vector2(width, 218)
	identity_panel.add_theme_stylebox_override("panel", _style(Color("203a3b"), GOLD, 14))
	page_root.add_child(identity_panel)
	_label(identity_panel, UI.text("your_identity"), 16, MUTED).position = Vector2(28, 22)
	_label(identity_panel, str(IDENTITIES.get(model.opening.identity, "")), 46, GOLD).position = Vector2(28, 58)
	var descriptions := {"lord": "与忠臣同心，击败反贼与内奸。", "loyalist": "守护主公，协助主公阵营获胜。", "rebel": "与反贼同伴协作，击败主公。", "spy": "隐忍周旋，成为最后的胜者。"}
	_label(identity_panel, str(descriptions.get(model.opening.identity, "")), 20, INK).position = Vector2(230, 42)
	_label(identity_panel, "%s · 你操作 %d 号位\n主公位：1 号 · 其他身份保持隐藏" % [UI.text("five") if setup_seats == 5 else UI.text("eight"), int(model.opening.seat_number)], 16, MUTED).position = Vector2(230, 92)
	_label(identity_panel, "请选择下方武将，再确认入席。本页不会推进对局。", 15, JADE).position = Vector2(230, 161)
	_label(page_root, UI.text("candidate"), 22, GOLD).position = Vector2(left, 356)
	var row := HBoxContainer.new()
	var compact: bool = size.y < 860
	row.position = Vector2(left, 392 if compact else 406)
	row.add_theme_constant_override("separation", 18)
	page_root.add_child(row)
	var card_width: float = (width - 72) / 5.0
	for hero in model.candidates:
		var id: String = hero.hero_id
		var button := _hero_tile(row, hero, Vector2(card_width, 232 if compact else 252), func(): _select_hero(id))
		hero_buttons[id] = button
		if model.selected_hero == id: button.add_theme_stylebox_override("normal", _style(Color("2c4642"), GOLD, 12))
	selected_label = _label(page_root, UI.text("select_hint") if model.selected_hero == "" else UI.text("selected") + "：" + str(Pool.find(model.selected_hero).label), 16, JADE)
	selected_label.position = Vector2(left, 638 if compact else 680)
	var commands := HBoxContainer.new()
	commands.position = Vector2(left, 682 if compact else 724)
	commands.add_theme_constant_override("separation", 16)
	page_root.add_child(commands)
	confirm_hero_button = _button(commands, UI.text("confirm_hero"), _confirm_hero, Vector2(300, 48))
	confirm_hero_button.disabled = model.selected_hero == ""
	_button(commands, UI.text("back"), _return_lobby, Vector2(150, 48))

func _hero_tile(parent: Node, hero: Dictionary, dimensions: Vector2, callback: Callable) -> Button:
	var button := _button(parent, "", callback, dimensions)
	button.add_theme_stylebox_override("normal", _style(Color("24353c"), BORDER, 12))
	var emblem := _label(button, str(hero.emblem), 72, Color(str(hero.color)).lightened(0.28))
	emblem.position = Vector2(0, 25)
	emblem.size.x = dimensions.x
	emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := _label(button, str(hero.label), 20, INK)
	title.position = Vector2(0, 151)
	title.size.x = dimensions.x
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note := _label(button, "体力 4  ·  无技能\n测试武将", 13, MUTED)
	note.position = Vector2(0, 185)
	note.size.x = dimensions.x
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = str(hero.label) + "\n" + UI.text("test_hero")
	for child in button.get_children(): child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button

func _select_hero(id: String) -> void:
	if not model.choose_hero(id): return
	for key in hero_buttons:
		hero_buttons[key].add_theme_stylebox_override("normal", _style(Color("2c4642") if id == key else Color("24353c"), GOLD if id == key else BORDER, 12))
	selected_label.text = UI.text("selected") + "：" + str(Pool.find(id).label)
	confirm_hero_button.disabled = false

func _confirm_hero() -> void:
	if not model.confirm_hero(): return
	_reset_plays()
	_show_page("table")
	setup_seed = _random_seed()

func _build_pool() -> void:
	_label(page_root, "武将池 · 开发测试", 32, GOLD).position = Vector2(40, 110)
	_label(page_root, UI.text("pool_note"), 15, MUTED).position = Vector2(40, 164)
	_button(page_root, UI.text("back"), _return_lobby).position = Vector2(size.x - 190, 28)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, 215)
	scroll.size = Vector2(size.x - 80, size.y - 285)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 6 if size.x >= 1320 else 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(grid)
	for hero in Pool.all():
		var row: Dictionary = hero
		_hero_tile(grid, hero, Vector2((size.x - 80 - (grid.columns - 1) * 18) / grid.columns, 252), func(): _open_hero_detail(row))

func _open_hero_detail(hero: Dictionary) -> void:
	_open_modal("hero")
	_label(modal_content, str(hero.label), 28, GOLD)
	_label(modal_content, str(hero.emblem), 76, Color(str(hero.color)).lightened(0.3))
	_label(modal_content, "基础体力 4 · 无技能测试武将", 18, INK)
	_dialog_text("用于验证选将、将框和牌桌流程。正式武将及主动技能将在需求方完成设计后接入。")

func _return_lobby() -> void:
	if model.runner != null:
		model.save()
		model.close()
	model.cancel_opening()
	obs.clear()
	_clear_draft()
	_reset_plays()
	_show_page("lobby")

func _load_game() -> void:
	var result: Dictionary = model.load_saved()
	if result.get("ok", false):
		model.cancel_opening()
		_reset_plays()
		_show_page("table")
	elif page != "table": _show_page(page)
	else: _refresh(true)

func _render_table() -> void:
	_clear(table_root)
	_clear(own_root)
	seat_centers.clear()
	if obs.is_empty(): return
	var seats: int = obs.players.size()
	var compact: bool = size.x < 1320 or size.y < 860
	var dimensions := Vector2(128, 178) if compact else Vector2(148, 206)
	var centers: Array = [Vector2(0.93, 0.58), Vector2(0.74, 0.29), Vector2(0.26, 0.29), Vector2(0.07, 0.58)] if seats == 5 else [Vector2(0.93, 0.60), Vector2(0.79, 0.39), Vector2(0.66, 0.22), Vector2(0.50, 0.22), Vector2(0.34, 0.22), Vector2(0.21, 0.39), Vector2(0.07, 0.60)]
	if seats == 5:
		centers[1].y = 0.21
		centers[2].y = 0.21
	_place_center_regions()
	if _public_anchor() != _last_public_anchor: position_recent_cards(false)
	for player in obs.players:
		var seat := int(player.seat_id)
		if seat == 1:
			_render_seat(own_root, player, Vector2.ZERO, Vector2(172, 220))
			seat_centers[seat] = own_root.position + Vector2(86, 110)
		else:
			var center: Vector2 = centers[_relative_seat_index(seat) - 1] * table_root.size
			_render_seat(table_root, player, center - dimensions * 0.5, dimensions)
			seat_centers[seat] = table_root.position + center
	var phase_names := ["准备", "判定", "摸牌", "出牌", "弃牌", "结束"]
	var turn: Dictionary = obs.get("turn", {})
	var phase := int(turn.get("phase", -1))
	var heading := "%d 号位 · %s阶段" % [_seat_number(int(turn.get("turn_seat_id", 0))), phase_names[phase] if phase >= 0 and phase < 6 else "准备"]
	if obs.get("victory", {}).get("finished", false):
		var camps := {"camp_lord": "主公阵营获胜", "camp_rebel": "反贼阵营获胜", "camp_spy": "内奸获胜"}
		heading = str(camps.get(obs.victory.get("winning_camp", ""), "本局结束"))
	phase_title.text = heading
	phase_note.text = "第 %d 回合 · 摸牌堆 %d · 弃牌堆 %d" % [int(turn.get("turn_number", 0)), int(obs.get("main_deck_count", 0)), int(obs.get("discard_pile_count", 0))]
	var public_label := _label(table_root, UI.text("public_area") + " · " + UI.text("recent"), 12, MUTED)
	public_label.name = "PublicAreaLabel"
	public_label.position = _public_anchor() - table_root.position - Vector2(0, 26)
	public_label.size = Vector2(226, 20)
	public_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	public_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	public_label.tooltip_text = public_label.text
	_render_skill_strip()

func _render_seat(parent: Control, player: Dictionary, pos: Vector2, dimensions: Vector2) -> void:
	var seat := int(player.seat_id)
	var selected: bool = selected_target == seat or draft.get("targets", []).has(seat)
	var active: bool = int(obs.get("turn", {}).get("turn_seat_id", -1)) == seat
	var edge: Color = GOLD if selected or active else JADE if seat == 1 else BORDER
	var card := _button(parent, "", func(): _seat_clicked(seat), dimensions)
	card.position = pos
	card.size = dimensions
	card.add_theme_stylebox_override("normal", _style(Color("24353c") if player.alive else Color("20282b"), edge, 12))
	var hero := Pool.find(str(player.hero_id))
	var emblem := str(hero.get("emblem", "将"))
	var tint := Color(str(hero.get("color", "497b73"))).lightened(0.25)
	_label(card, "%d 号 · %s%s" % [_seat_number(seat), "你" if seat == 1 else "AI", " · 阵亡" if not player.alive else ""], 13, JADE if seat == 1 else INK).position = Vector2(12, 9)
	var glyph := _label(card, emblem, 32 if dimensions.y < 200 else 44, tint if player.alive else MUTED)
	glyph.position = Vector2(0, 26)
	glyph.size.x = dimensions.x
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _label(card, str(player.label), 14, INK)
	info.position = Vector2(12, dimensions.y - 103)
	info.size.x = dimensions.x - 24
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(card, str(IDENTITIES.get(player.identity_id, "身份未知")), 13, GOLD).position = Vector2(12, dimensions.y - 80)
	_label(card, "体力 %d/%d · 手牌 %d" % [player.health, player.max_health, player.hand_count], 12, JADE).position = Vector2(12, dimensions.y - 58)
	var extras: Array = []
	for zone in ["equipment", "judgment", "treasure"]:
		for face in player.get(zone, []): extras.append(_card_name(face))
	var equipment := _label(card, " · ".join(extras) if not extras.is_empty() else "无装备 / 判定牌", 10, MUTED)
	equipment.position = Vector2(12, dimensions.y - 37)
	equipment.size.x = dimensions.x - 24
	equipment.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var states := {"CHAINED": "横置", "FLIPPED": "翻面", "DYING": "濒死", "JIU_BOOST_READY": "酒"}
	var flags: Array = []
	for flag in player.flags:
		if states.has(str(flag)): flags.append(states[str(flag)])
	_label(card, " · ".join(flags) if not flags.is_empty() else "无技能测试将", 10, WARN if not flags.is_empty() else MUTED).position = Vector2(12, dimensions.y - 18)
	card.tooltip_text = "%s\n%s\n%s" % [player.label, IDENTITIES.get(player.identity_id, "身份未知"), " · ".join(extras)]
	for child in card.get_children(): child.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _render_skill_strip() -> void:
	var strip := VBoxContainer.new()
	strip.position = Vector2(-144, 6)
	strip.size.x = 136
	own_root.add_child(strip)
	# Only real legal candidates may create a usable button. No invented skill actions.
	var request: Dictionary = obs.get("pending_request", {})
	var found := false
	if request.get("candidates_visible", false) and not model.autoplay:
		for action in request.get("actions", []):
			if not action.has("skill_id"): continue
			var value: Dictionary = action.duplicate(true)
			_button(strip, str(action.get("skill_label", action.skill_id)), func(): _choose_action(value), Vector2(136, 38))
			found = true
	if not found: _label(strip, UI.text("no_skill"), 12, MUTED)

func _render_hand() -> void:
	super._render_hand()
	var row: HBoxContainer = hand_scroll.get_child(0)
	if size.x < 1320 and obs.get("own_hand", []).size() >= 6:
		row.add_theme_constant_override("separation", 8)
		for card in row.get_children(): card.custom_minimum_size.x = 104
	for child in hand_root.get_children():
		if child is Label and child.text == Words.text("prototype.042"):
			child.text = "点击可用手牌，选择目标并在上方确认。"
	hand_previous = _button(hand_root, "‹", func(): _scroll_hand(-1), Vector2(32, 28))
	hand_previous.name = "HandPrevious"
	hand_previous.position = Vector2(hand_root.size.x - 90, 2)
	hand_previous.tooltip_text = "向左查看手牌"
	hand_next = _button(hand_root, "›", func(): _scroll_hand(1), Vector2(32, 28))
	hand_next.name = "HandNext"
	hand_next.position = Vector2(hand_root.size.x - 48, 2)
	hand_next.tooltip_text = "向右查看手牌"
	var bar := hand_scroll.get_h_scroll_bar()
	bar.value_changed.connect(func(_value: float): _update_hand_scroll_controls())
	bar.changed.connect(_update_hand_scroll_controls)
	_update_hand_scroll_controls()
	call_deferred("_update_hand_scroll_controls")

func _scroll_hand(direction: int) -> void:
	hand_scroll.scroll_horizontal += direction * int(hand_scroll.size.x * 0.75)

func _update_hand_scroll_controls() -> void:
	if not is_instance_valid(hand_scroll) or not is_instance_valid(hand_next): return
	var bar := hand_scroll.get_h_scroll_bar()
	var last: float = maxf(0, bar.max_value - bar.page)
	hand_previous.visible = last > 1
	hand_next.visible = last > 1
	hand_previous.disabled = bar.value <= 0
	hand_next.disabled = bar.value >= last - 1

func _wrapped(parent: Node, value: String) -> Label:
	var label := _label(parent, value, 13, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = side_root.size.x - 36
	return label

func _render_side() -> void:
	_clear(side_root)
	settings_root = null
	choices_root = VBoxContainer.new()
	choices_root.position = Vector2(12, 9)
	var content_width: float = side_root.size.x - 24
	choices_root.size = Vector2(content_width, 164)
	side_root.add_child(choices_root)
	var request: Dictionary = obs.get("pending_request", {})
	var waiting: bool = _choices_visible()
	side_root.visible = waiting
	if waiting:
		var hint := _label(choices_root, _request_hint(request), 13, JADE)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = content_width
		choice_scroll = ScrollContainer.new()
		choice_scroll.custom_minimum_size = Vector2(content_width, 108)
		choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		choices_root.add_child(choice_scroll)
		var choices := VBoxContainer.new()
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice_scroll.add_child(choices)
		_build_choices(choices, request)
		for child in choices.get_children():
			if child is Button: child.custom_minimum_size.x = content_width - 12
	_clear(action_root)
	var confirm_title := UI.text("play") if request.get("kind_token") == "CHOOSE_ACTION" else UI.text("respond")
	var confirm := _button(action_root, confirm_title, func(): _submit_ui(_payload()), Vector2(170, 44))
	confirm.disabled = not waiting or draft.is_empty()
	var pass_title := UI.text("end_phase") if request.get("kind_token") == "CHOOSE_ACTION" else UI.text("pass")
	var pass_button := _button(action_root, pass_title, func(): _submit_ui(_pass_payload(request)), Vector2(190, 44))
	pass_button.disabled = not waiting or not _can_pass(request)
	var cancel := _button(action_root, UI.text("cancel"), func(): _clear_draft(); _refresh(true), Vector2(130, 44))
	cancel.disabled = draft.is_empty() and selected_card < 0 and selected_target < 0
	var message := _label(action_root, UI.text("choose") if waiting else UI.text("waiting"), 13, MUTED)
	message.custom_minimum_size = Vector2(0, 44)
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if obs.get("victory", {}).get("finished", false): message.text = "本局结束，可返回大厅再开一局。"

func _card_clicked(card_id: int) -> void:
	super._card_clicked(card_id)
	_auto_choose_single()

func _seat_clicked(seat: int) -> void:
	super._seat_clicked(seat)
	_auto_choose_single()

func _auto_choose_single() -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if request.get("kind_token") != "CHOOSE_ACTION" or selected_card < 0: return
	var matches: Array = []
	for action in request.get("actions", []):
		if int(action.get("card_id", -1)) != selected_card: continue
		if selected_target >= 0 and not action.get("targets", []).has(selected_target) and int(action.get("forced_slash_target_seat_id", -1)) != selected_target: continue
		matches.append(action)
	if matches.size() == 1: _choose_action(matches[0])

func _submit_ui(payload: Dictionary) -> void:
	model.submit(payload)
	_refresh(true)
	_sync_plays()

func _sync_plays() -> void:
	for event in model.events:
		var seq := int(event.seq)
		if seq <= play_cursor: continue
		play_cursor = seq
		if str(event.type) == "ZONE_MOVE":
			var p: Dictionary = event.payload
			for value in p.get("card_ids", []):
				var id := int(value)
				if p.get("target_zone_id", "") == "zone:processing":
					if pending_plays.has(id):
						play_queue.append(pending_plays[id])
						pending_plays.erase(id)
					else: departures[id] = seq
				elif p.get("source_zone_id", "") == "zone:processing": departures.erase(id)
			continue
		if str(event.type) not in ["CARD_USED", "CARD_RESPONDED"]: continue
		var face: Dictionary = tracker.played_face(event.payload)
		if face.is_empty(): continue
		var play := {"face": face, "seat": int(event.payload.get("seat_id", event.payload.get("source_seat_id", 1))),
			"targets": _played_targets(event), "effect_target": event.payload.get("effect_target", {}).duplicate(), "seq": seq}
		var id := int(face.card_id)
		if str(event.type) == "CARD_RESPONDED" or face.get("virtual", false) or departures.has(id):
			play_queue.append(play)
			departures.erase(id)
		else: pending_plays[id] = play
	# A masked cost (e.g. nullify) still has a public used-card declaration and public
	# processing/discard face. A declaration awaiting conversion remains in hand.
	var public_ids := {}
	for zone in ["processing", "discard_pile"]:
		for face in obs.get(zone, []): public_ids[int(face.card_id)] = true
	for id in pending_plays.keys():
		if public_ids.has(id):
			play_queue.append(pending_plays[id])
			pending_plays.erase(id)
	play_queue.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.seq) < int(b.seq))

func _played_targets(event: Dictionary) -> Array:
	var payload: Dictionary = event.payload
	var targets: Array = payload.get("targets", []).duplicate()
	if not targets.is_empty(): return targets
	if str(event.type) == "CARD_USED":
		var definition: Dictionary = card_rules.get(str(payload.get("definition_id", "")), {})
		if definition.get("target_rule", {}).get("kind", "") == "self": return [int(payload.seat_id)]
		return []
	if payload.has("dying_seat_id"): return [int(payload.dying_seat_id)]
	if not payload.has("source_seat_id"): return []
	var source := int(payload.source_seat_id)
	if source != int(payload.get("seat_id", -1)): return [source]
	# In a duel the original user also responds; their opponent is the declared target.
	if payload.get("context", "") == "juedou":
		for index in range(model.events.size() - 1, -1, -1):
			var used: Dictionary = model.events[index]
			if int(used.seq) >= int(event.seq) or str(used.type) != "CARD_USED": continue
			if int(used.payload.get("card_id", -1)) == int(payload.get("against_card_id", -1)):
				return used.payload.get("targets", []).duplicate()
	return []

func _played_caption(play: Dictionary) -> String:
	var user := "%d号" % _seat_number(int(play.seat))
	var definition: Dictionary = card_rules.get(str(play.face.get("definition_id", "")), {})
	if definition.get("tags", []).has("aoe"): return "%s 使用" % user
	var effect_target: Dictionary = play.get("effect_target", {})
	if not effect_target.is_empty():
		return "%s 对 %d号的%s" % [user, _seat_number(int(effect_target.seat_id)), _card_name(effect_target)]
	var targets: Array = play.get("targets", [])
	if targets.is_empty():
		return "%s 对 当前效果" % user if str(play.face.get("definition_id", "")) == "wuxiekeji" else "%s 对 未指定对象" % user
	if targets.size() == 1:
		return "%s 对 %s" % [user, "自己" if int(targets[0]) == int(play.seat) else "%d号" % _seat_number(int(targets[0]))]
	var numbers: Array = []
	for target in targets: numbers.append(str(_seat_number(int(target))))
	return "%s 对 %s号" % [user, "、".join(numbers)]

func _show_play(play: Dictionary) -> void:
	if recent_cards.size() >= 3:
		var old: Dictionary = recent_cards.pop_front()
		old.node.queue_free()
	var panel := Panel.new()
	panel.size = Vector2(106, 158)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(Color("f2ead8"), GOLD, 8))
	recent_root.add_child(panel)
	var face: Dictionary = play.face
	var suits := ["♠", "♥", "♣", "♦"]
	var ranks := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
	var ink := Color("ae514c") if int(face.suit) in [1, 3] else Color("283333")
	var caption := "视为牌" if face.get("virtual", false) else "%s %s" % [suits[int(face.suit)], ranks[int(face.rank)]]
	_label(panel, caption, 18, ink).position = Vector2(12, 10)
	var title := _label(panel, _card_name(face), 18, ink)
	title.position = Vector2(12, 50)
	title.size.x = 82
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var divider := ColorRect.new()
	divider.name = "UsageDivider"
	divider.position = Vector2(8, 98)
	divider.size = Vector2(90, 1)
	divider.color = Color(0.39, 0.43, 0.38, 0.25)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(divider)
	var usage := _label(panel, "", 11, Color("43544e"))
	usage.name = "UsageLabel"
	usage.position = Vector2(8, 104)
	usage.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	usage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	usage.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	usage.size = Vector2(90, 48)
	var description := _played_caption(play)
	usage.text = description.replace(" 对 ", "\n对 ").replace(" 使用", "\n使用")
	usage.mouse_filter = Control.MOUSE_FILTER_PASS
	usage.tooltip_text = description
	var origin: Vector2 = hand_root.position + Vector2(hand_root.size.x * 0.5, 70) if int(play.seat) == 1 else seat_centers.get(int(play.seat), hand_root.position)
	panel.position = origin - panel.size * 0.5
	recent_cards.append({"node": panel, "face": face, "seq": play.seq, "seat": play.seat})
	position_recent_cards(true)
	display_hold = model.delay_ms / 1000.0

func _public_anchor() -> Vector2:
	if obs.get("players", []).size() == 5:
		var dimensions := Vector2(128, 178) if size.x < 1320 or size.y < 860 else Vector2(148, 206)
		var top_bottom: float = table_root.position.y + table_root.size.y * 0.21 + dimensions.y * 0.5
		var y: float = maxf(size.y - 516, top_bottom + 34)
		var x: float = (size.x - 226) * 0.5
		if _choices_visible(): x = (size.x - side_root.size.x - 24 - 226) * 0.5 + side_root.size.x + 24
		return Vector2(x, y)
	return Vector2(size.x * 0.59 - 88, size.y - 476)

func _choices_visible() -> bool:
	return obs.get("pending_request", {}).get("candidates_visible", false) and not model.autoplay and not obs.get("victory", {}).get("finished", false)

func _place_center_regions() -> void:
	if obs.get("players", []).size() == 5:
		side_root.position = _public_anchor() - Vector2(side_root.size.x + 24, 22)
	else: side_root.position = Vector2(size.x * 0.30, size.y - 498)

func position_recent_cards(animated: bool) -> void:
	if motion != null and motion.is_running(): motion.kill()
	if animated:
		motion = create_tween()
		motion.set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var anchor := _public_anchor()
	_last_public_anchor = anchor
	for index in range(recent_cards.size()):
		var card: Control = recent_cards[index].node
		# Print captions inside each card's exposed area rather than above other cards.
		var exposed_width := 44.0 if index < recent_cards.size() - 1 else 90.0
		card.get_node("UsageLabel").size.x = exposed_width
		card.get_node("UsageDivider").size.x = exposed_width
		var target := anchor + Vector2(index * 60, (recent_cards.size() - index - 1) * 6)
		card.modulate.a = 1.0 - (recent_cards.size() - index - 1) * 0.18
		if animated: motion.tween_property(card, "position", target, 0.24)
		else: card.position = target

func _reset_plays() -> void:
	if motion != null and motion.is_running(): motion.kill()
	play_queue.clear()
	recent_cards.clear()
	play_cursor = 0
	pending_plays.clear()
	departures.clear()
	display_hold = 0
	if recent_root != null: _clear(recent_root)

func _open_modal(kind: String) -> void:
	_clear(modal_root)
	modal_root.visible = true
	modal_kind = kind
	_counter_labels.clear()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.add_child(shade)
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _close_modal())
	dialog_box = Panel.new()
	dialog_box.size = Vector2(560, 440)
	dialog_box.position = (size - dialog_box.size) * 0.5
	dialog_box.add_theme_stylebox_override("panel", _style(PANEL, GOLD, 14))
	modal_root.add_child(dialog_box)
	var heading: String = UI.text(kind) if kind in ["settings", "tracker", "log"] else "武将资料"
	_label(dialog_box, heading, 25, GOLD).position = Vector2(24, 19)
	_button(dialog_box, UI.text("close"), _close_modal, Vector2(78, 34)).position = Vector2(458, 15)
	modal_content = VBoxContainer.new()
	modal_content.position = Vector2(24, 74)
	modal_content.size = Vector2(512, 340)
	modal_content.add_theme_constant_override("separation", 14)
	dialog_box.add_child(modal_content)
	if kind == "settings": _settings_content()
	elif kind == "tracker": _tracker_content()
	elif kind == "log": _log_content()

func _close_modal() -> void:
	if background_dialog != null: background_dialog.hide()
	modal_root.visible = false
	modal_kind = ""

func _dialog_text(value: String) -> Label:
	var label := _label(modal_content, value, 14, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 500
	return label

func _settings_content() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	modal_content.add_child(tabs)
	_button(tabs, UI.text("operation"), func(): modal_tab = "operation"; _open_modal("settings"), Vector2(130, 38))
	_button(tabs, UI.text("match"), func(): modal_tab = "match"; _open_modal("settings"), Vector2(130, 38))
	_button(tabs, UI.text("background"), func(): modal_tab = "background"; _open_modal("settings"), Vector2(130, 38))
	if modal_tab == "operation":
		speed_label = _label(modal_content, "", 20, JADE)
		_update_speed_label()
		var slider := HSlider.new()
		slider.name = "AISpeed"
		slider.min_value = 1
		slider.max_value = 5
		slider.step = 1
		slider.value = model.speed
		slider.custom_minimum_size = Vector2(500, 38)
		slider.value_changed.connect(func(value: float): model.set_speed(int(value)); display_hold = minf(display_hold, model.delay_ms / 1000.0); _update_speed_label())
		modal_content.add_child(slider)
		_dialog_text("慢                    中等                    快")
		_dialog_text(UI.text("speed_note"))
	elif modal_tab == "background":
		_background_content()
	else:
		var row := HBoxContainer.new()
		modal_content.add_child(row)
		_label(row, UI.text("difficulty"), 16, INK)
		level_picker = OptionButton.new()
		for value in ["简单", "普通", "困难"]: level_picker.add_item(value)
		level_picker.select(setup_level)
		level_picker.item_selected.connect(func(index: int): setup_level = index)
		row.add_child(level_picker)
		_label(modal_content, UI.text("seed"), 16, INK)
		seed_input = SpinBox.new()
		seed_input.min_value = 1
		seed_input.max_value = 999999999
		seed_input.value = setup_seed
		seed_input.value_changed.connect(func(value: float): setup_seed = int(value))
		modal_content.add_child(seed_input)
		_button(modal_content, UI.text("new_seed"), func(): setup_seed = _random_seed(); seed_input.value = setup_seed)
		_dialog_text("对局选项用于下一次从大厅开局。当前身份与候选武将在过渡页中保持固定。")

func _background_content() -> void:
	var preview := Backdrop.new()
	preview.name = "BackgroundPreview"
	preview.custom_minimum_size = Vector2(512, 140)
	preview.set_background(background_preferences.texture)
	modal_content.add_child(preview)
	var commands := HBoxContainer.new()
	commands.add_theme_constant_override("separation", 12)
	modal_content.add_child(commands)
	_button(commands, UI.text("upload_background"), _choose_background, Vector2(244, 38))
	_button(commands, UI.text("reset_background"), _restore_background, Vector2(244, 38))
	_dialog_text(UI.text("background_note"))
	var status := _dialog_text(background_preferences.message if background_preferences.message != "" else
		("当前使用自定义背景。" if background_preferences.texture != null else "当前使用默认背景。"))
	status.name = "BackgroundStatus"

func _choose_background() -> void:
	if background_dialog == null: _create_background_dialog()
	background_dialog.popup_centered_clamped(Vector2i(880, 560))

func _create_background_dialog() -> void:
	background_dialog = FileDialog.new()
	background_dialog.name = "BackgroundFileDialog"
	background_dialog.access = FileDialog.ACCESS_FILESYSTEM
	background_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	background_dialog.use_native_dialog = true
	background_dialog.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp,*.bmp ; 图片"])
	background_dialog.mode_overrides_title = false
	background_dialog.title = UI.text("upload_background")
	background_dialog.file_selected.connect(_background_selected)
	add_child(background_dialog)

func _background_selected(path: String) -> void:
	background_preferences.import_image(path)
	_apply_table_background()
	if modal_root.visible and modal_kind == "settings" and modal_tab == "background":
		_open_modal("settings")

func _restore_background() -> void:
	background_preferences.restore_default()
	_apply_table_background()
	_open_modal("settings")

func _apply_table_background() -> void:
	if backdrop != null:
		backdrop.set_background(background_preferences.texture if page == "table" else null)

func _update_speed_label() -> void:
	var names := ["慢", "较慢", "中等", "较快", "快"]
	speed_label.text = "%s · %s（%.2f 秒）" % [UI.text("ai_speed"), names[model.speed - 1], model.delay_ms / 1000.0]

func _tracker_content() -> void:
	if model.runner == null:
		_dialog_text("进入牌桌后可查看本局记牌器。")
		return
	_label(modal_content, UI.text("counter_total"), 17, MUTED)
	_counter_labels.append(_label(modal_content, "", 40, GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	modal_content.add_child(row)
	for index in range(4): _counter_labels.append(_label(row, "", 20, WARN if index in [1, 3] else INK))
	_counter_labels.append(_label(modal_content, "", 15, JADE))
	_dialog_text(UI.text("counter_note"))
	_update_counter()

func _update_counter() -> void:
	if _counter_labels.size() != 6: return
	var count: Dictionary = tracker.counter(model.view())
	_counter_labels[0].text = "%d 张" % count.total
	var suits := ["♠", "♥", "♣", "♦"]
	for index in range(4): _counter_labels[index + 1].text = "%s %d" % [suits[index], count.suits[index]]
	_counter_labels[5].text = "当前摸牌堆 %d 张 · 当前弃牌堆 %d 张" % [count.main_deck, count.discard]

func _log_content() -> void:
	var inset := MarginContainer.new()
	inset.name = "PublicLogInset"
	inset.custom_minimum_size = Vector2(512, 320)
	inset.add_theme_constant_override("margin_top", 12)
	inset.add_theme_constant_override("margin_bottom", 12)
	modal_content.add_child(inset)
	var log := RichTextLabel.new()
	log.name = "PublicLog"
	log.custom_minimum_size = Vector2(512, 296)
	log.scroll_following = true
	log.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	inset.add_child(log)
	var lines := PackedStringArray()
	for event in model.events:
		var line := _event_line(event)
		if line != "": lines.append(line)
	log.text = "\n".join(lines) if not lines.is_empty() else "暂无公开战况。"
	_fit_log_rows(log)

func _fit_log_rows(log: RichTextLabel) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(log): return
	var row_height: float = log.get_line_height(0)
	if log.get_line_count() > 1: row_height = log.get_line_offset(1) - log.get_line_offset(0)
	if row_height <= 0: return
	log.custom_minimum_size.y = floorf(296 / row_height) * row_height
	log.get_parent().custom_minimum_size.y = log.custom_minimum_size.y + 24
	await get_tree().process_frame
	if not is_instance_valid(log): return
	var bar := log.get_v_scroll_bar()
	bar.step = row_height
	bar.value = maxf(0, bar.max_value - bar.page)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if modal_root.visible: _close_modal()
		elif page == "table": _clear_draft(); _refresh(true)
