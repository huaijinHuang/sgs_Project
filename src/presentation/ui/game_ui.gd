extends "res://src/presentation/prototype/prototype_table.gd"
const UIModel = preload("res://src/presentation/ui/ui_session.gd")
const MobileLayout = preload("res://src/presentation/ui/mobile_layout.gd")
const LANDLORD_SKILLS := {
	"跋扈": "准备阶段摸一张牌。出牌阶段，你使用【杀】的次数上限加一。",
	"飞扬": "跋扈之后、判定阶段开始前，你可以弃置两张手牌，再弃置判定区的一张牌。",
	"强易": "出牌阶段暗取一名其他角色的一张手牌，再选择一张手牌交还。整局对每名其他角色各限一次。",
}
var mobile_layout: bool = MobileLayout.enabled()
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
const HeroLibrary = preload("res://src/presentation/ui/hero_library.gd")
const HeroCatalog = preload("res://src/data/hero_catalog.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const ContractSkills = preload("res://src/data/contract_skill_pool.gd")
var library_filters := {"world_id": "", "chapter_id": "", "query": "", "test_only": false}
var detail_hero: Dictionary = {}
var detail_tab: String = "story"
var fairy_choice_panel: Panel
var zhouli_name_picker: ColorRect
var _zhouli_name_key: String = ""
var longgong_judgment_panel: Panel
var _fairy_choice_key: String = ""
const Tracker = preload("res://src/presentation/ui/public_tracker.gd")
const Backdrop = preload("res://src/presentation/ui/ui_backdrop.gd")
const HeroArt = preload("res://src/presentation/ui/hero_art.gd")
const HeroSkin = preload("res://src/presentation/ui/hero_skin.gd")
const EquipmentHelp = preload("res://src/presentation/ui/equipment_help.gd")
var seat_menu: Control
var _seat_menu_id: int = -1
var _inspected_seat: int = -1
const ChainOverlay = preload("res://src/presentation/ui/chain_overlay.gd")
const CardBack = preload("res://src/presentation/ui/card_back.gd")
const BattleEffects = preload("res://src/presentation/ui/battle_effects.gd")
const HeroDynamicEffect = preload("res://src/presentation/ui/hero_dynamic_effect.gd")
const PUBLIC_DISCARD_CAPTIONS := {
	"trick_dismantle": "过河拆桥弃置",
	"hanbingjian_discard": "寒冰剑弃置",
	"jiandun": "剑遁弃置",
}
var hero_dynamic_effect: Control
var _dynamic_floor: int = 0
const CardOrnament = preload("res://src/presentation/ui/card_ornament.gd")
const UIOrnament = preload("res://src/presentation/ui/ui_ornament.gd")
const Interactive3DFX = preload("res://src/presentation/ui/interactive_3d_fx.gd")
const VisualTheme = preload("res://src/presentation/ui/visual_theme.gd")
const UIAudio = preload("res://src/presentation/ui/ui_audio.gd")
const AudioPalette = preload("res://src/presentation/ui/audio_palette.gd")
const MatchResult = preload("res://src/presentation/ui/match_result.gd")
var ui_audio: Node
var _result_presented: bool = false
var _audio_floor: int = 0
var _result_button: Button
var battle_effects: Control
var _feedback_floor: int = 0
const TableBackground = preload("res://src/presentation/ui/table_background.gd")
const UI = preload("res://src/presentation/ui/ui_words.gd")
const RngService = preload("res://src/rules/randomness/rng_service.gd")
const CardEnums = preload("res://src/data/card_enums.gd")
const F2Enums = preload("res://src/data/f2_enums.gd")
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
var contract_panel: Control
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
var _counter_name_labels: Dictionary = {}
var _counter_class_labels: Dictionary = {}
var hand_previous: Button
var hand_next: Button
var _last_public_anchor := Vector2.INF
var background_preferences: RefCounted = TableBackground.new()
var backdrop: Control
var background_dialog: FileDialog
var harvest_root: Control
var harvest_panel: Panel
var harvest_buttons: Dictionary = {}
var _harvest_render_key: String = ""
var target_pick_root: Control
var target_pick_panel: Panel
var target_pick_buttons: Array = []
var _target_pick_render_key: String = ""
var judgment_root: Control
var judgment_panel: Panel
var _judgment_render_key: String = ""
var _nullify_selecting_request: String = ""
var _nullify_collapsed: bool = false
var _nullify_position := Vector2.INF
var _nullify_dragging: bool = false
var _nullify_hovered: bool = false
var _nullify_mouse_position := Vector2.INF
var _nullify_hover_tween: Tween
const NULLIFY_HOVER_ALPHA: float = 0.85
const NULLIFY_HOVER_DURATION: float = 0.16
var _window_positions: Dictionary = {}
var _drag_window: String = ""
var _window_drag_offset := Vector2.ZERO
var _judgment_result: Dictionary = {}
var _judgment_hold: float = 0.0
var _last_result_holding: bool = false
var _nullify_history_key: String = ""
var _judgment_mode: String = ""
var _table_visual_key: String = ""
var _hand_topology_key: String = ""
var _side_visual_key: String = ""
var _hero_font: SystemFont
const DEFAULT_WINDOW_SIZE := Vector2i(1728, 1080)
var _windowed_size := DEFAULT_WINDOW_SIZE
var _windowed_position := Vector2i.ZERO
var _windowed_mode: Window.Mode = Window.MODE_WINDOWED
var _fullscreen_button: Button
var _last_layout_size := Vector2.ZERO

func _ready() -> void:
	if mobile_layout:
		MobileLayout.configure(get_window())
		get_tree().quit_on_go_back = false
	model.close()
	model = UIModel.new()
	ui_audio = UIAudio.new()
	ui_audio.name = "UIAudio"
	get_tree().node_added.connect(_on_ui_node_added)
	setup_seed = _random_seed()
	super._ready()
	add_child(ui_audio)
	ui_audio.configure(model.sound_enabled, model.sound_volume)
	ui_audio.set_style(model.sound_style)
	_wire_ui_tree(self)
	_apply_visual_theme()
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
	battle_effects = BattleEffects.new()
	battle_effects.name = "BattleEffects"
	battle_effects.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_effects.set_enabled(model.effects_enabled)
	add_child(battle_effects)
	page_root = Control.new()
	page_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page_root)
	hero_dynamic_effect = HeroDynamicEffect.new()
	hero_dynamic_effect.name = "HeroDynamicEffect"
	add_child(hero_dynamic_effect)
	seat_menu = Control.new()
	seat_menu.name = "SeatQuickMenu"
	seat_menu.hide()
	add_child(seat_menu)
	harvest_root = Control.new()
	harvest_root.name = "HarvestRoot"
	harvest_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	harvest_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	harvest_root.visible = false
	add_child(harvest_root)
	target_pick_root = Control.new()
	target_pick_root.name = "TargetPickRoot"
	target_pick_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	target_pick_root.visible = false
	add_child(target_pick_root)
	judgment_root = Control.new()
	judgment_root.name = "JudgmentRoot"
	judgment_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	judgment_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	judgment_root.visible = false
	add_child(judgment_root)
	get_window().focus_exited.connect(_stop_window_drag)
	get_window().focus_exited.connect(func(): _nullify_mouse_position = Vector2.INF; _reset_nullify_hover())
	modal_root = Control.new()
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.visible = false
	add_child(modal_root)
	_layout()
	_show_page("lobby")
	_fit_initial_window()

func _fit_initial_window() -> void:
	if mobile_layout: return
	var window := get_window()
	if DisplayServer.get_name() == "headless" or window.is_embedded(): return
	if window.mode != Window.MODE_WINDOWED or window.size != DEFAULT_WINDOW_SIZE: return
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	# Leave room for the title bar, borders and taskbar on smaller displays.
	var available := usable.size - Vector2i(48, 64)
	var factor := minf(1.0, minf(float(available.x) / DEFAULT_WINDOW_SIZE.x, float(available.y) / DEFAULT_WINDOW_SIZE.y))
	var fitted := Vector2i((Vector2(DEFAULT_WINDOW_SIZE) * factor).floor())
	# The old native minimum must not force the title bar off a small screen.
	window.min_size = window.min_size.min(fitted)
	window.size = fitted
	window.position = usable.position + (usable.size - window.size) / 2

func _label(parent: Node, value: String, font_size: int = 16, color: Color = INK) -> Label:
	return super._label(parent, value, MobileLayout.font_size(font_size) if mobile_layout else font_size, color)

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or not mobile_layout: return
	if not is_instance_valid(modal_root): return
	if modal_root.visible: _close_modal()
	elif page == "table": _open_modal("settings")
	elif page == "select": _back_from_selection()
	elif page != "lobby": _return_lobby()
	else: get_tree().quit()

func _is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func _toggle_fullscreen() -> void:
	var window := get_window()
	_stop_window_drag()
	if _is_fullscreen():
		window.mode = Window.MODE_WINDOWED
		window.size = _windowed_size
		window.position = _windowed_position
		window.mode = _windowed_mode
	else:
		_windowed_size = window.size
		_windowed_position = window.position
		_windowed_mode = window.mode
		window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	if is_instance_valid(_fullscreen_button):
		_fullscreen_button.text = "退出全屏（F11）" if _is_fullscreen() else "全屏显示（F11）"

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and is_instance_valid(seat_menu) and seat_menu.visible:
		var card := _seat_card(_seat_menu_id)
		if not seat_menu.get_global_rect().has_point(event.position) and (card == null or not card.get_global_rect().has_point(event.position)):
			_close_seat_menu()
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_nullify_mouse_position = event.position
		_update_nullify_hover()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()

func _apply_visual_theme() -> void:
	_hero_font = SystemFont.new()
	_hero_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "Arial"])
	_hero_font.font_weight = 700
	VisualTheme.apply(theme)
	hand_root.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.RECESSED, VisualTheme.BORDER))
	side_root.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.SURFACE, VisualTheme.BORDER))

func _on_ui_node_added(node: Node) -> void:
	if node is BaseButton and is_ancestor_of(node):
		_wire_button_ref.call_deferred(weakref(node))

func _wire_button_ref(button_ref: WeakRef) -> void:
	# A page can be rebuilt before this callback; never pass a freed typed object.
	var button: Object = button_ref.get_ref()
	if button is BaseButton and is_ancestor_of(button): _wire_button(button)

func _button(parent: Node, value: String, callback: Callable, min_size: Vector2 = Vector2(0, 38)) -> Button:
	if mobile_layout and min_size.y >= 34: min_size.y = maxf(44, min_size.y)
	var button := super._button(parent, value, callback, min_size)
	_wire_button(button)
	return button

func _wire_ui_tree(node: Node) -> void:
	if node is BaseButton: _wire_button(node)
	for child in node.get_children(): _wire_ui_tree(child)

func _wire_button(button: BaseButton) -> void:
	if button == null or button.is_queued_for_deletion() or button.has_meta("feedback_wired"): return
	button.set_meta("feedback_wired", true)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_entered.connect(func():
		if not button.disabled:
			_hover_feedback(button, true))
	button.mouse_exited.connect(func(): _hover_feedback(button, false))
	button.pressed.connect(func():
		_play_sound("select" if str(button.name).begins_with("Seat") or button.has_node("CardState") else "click"))

func _hover_feedback(button: BaseButton, highlighted: bool) -> void:
	if button.has_meta("hover_tween"):
		var previous: Tween = button.get_meta("hover_tween")
		if previous != null and previous.is_valid(): previous.kill()
	var target := Color(1.025, 1.025, 1.02) if highlighted and model.effects_enabled else Color.WHITE
	var tween := button.create_tween()
	button.set_meta("hover_tween", tween)
	tween.tween_property(button, "self_modulate", target, 0.12)

func _play_sound(cue: String) -> void:
	if is_instance_valid(ui_audio): ui_audio.play(cue)

func _animate_entry(control: Control) -> void:
	if not model.effects_enabled: return
	control.modulate.a = 0.55
	control.create_tween().tween_property(control, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _attach_3d_interaction(host: Control, accent: Color = Color("f2e4c2")) -> Control:
	return Interactive3DFX.attach(host, model, accent)

func _hero_surface(color: Color, edge: Color, emphasized: bool = false) -> StyleBoxFlat:
	var surface := _style(color, edge, 9)
	surface.set_border_width_all(2 if emphasized else 1)
	if not emphasized:
		surface.border_width_bottom = 2
	surface.anti_aliasing = true
	surface.anti_aliasing_size = 1.0
	surface.shadow_color = Color(0.20, 0.18, 0.13, 0.16 if emphasized else 0.12)
	surface.shadow_size = 7 if emphasized else 5
	surface.shadow_offset = Vector2(0, 3)
	return surface

func _seat_surface(color: Color, edge: Color, selected: bool, active: bool = false) -> StyleBoxFlat:
	var surface := _style(color, edge, 9)
	surface.anti_aliasing = true
	surface.anti_aliasing_size = 1.0
	if selected:
		surface.set_border_width_all(4)
		surface.shadow_color = Color(edge.r, edge.g, edge.b, 0.58)
		surface.shadow_size = 11
		surface.shadow_offset = Vector2.ZERO
	elif active:
		surface.set_border_width_all(2)
		surface.border_width_top = 3
		surface.shadow_color = Color(VisualTheme.GOLD, 0.30)
		surface.shadow_size = 8
		surface.shadow_offset = Vector2(0, 2)
	else:
		surface.set_border_width_all(1)
		surface.border_width_bottom = 2
		surface.shadow_color = Color(0.20, 0.18, 0.13, 0.13)
		surface.shadow_size = 5
		surface.shadow_offset = Vector2(0, 3)
	return surface

func _add_ui_ornament(parent: Control, preset: String, accent: Color = GOLD, alpha: float = 1.0, badge: String = "") -> Control:
	var ornament := UIOrnament.new()
	ornament.name = "UIOrnament"
	ornament.preset = preset
	ornament.accent = accent
	ornament.ornament_alpha = alpha
	ornament.badge = badge
	ornament.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(ornament)
	parent.move_child(ornament, 0)
	return ornament

func _apply_empty_button_style(button: BaseButton) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, empty)

func _hero_art(parent: Control, dimensions: Vector2, tint: Color, portrait_height: float) -> Control:
	var art := HeroArt.new()
	art.size = dimensions
	art.tint = tint
	art.portrait_height = portrait_height
	parent.add_child(art)
	return art

func _seat_dimensions() -> Vector2:
	return Vector2(144, 218) if size.x < 1320 or size.y < 860 else Vector2(172, 244)

func _hero_label(parent: Node, node_name: String, value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := _fixed_label(parent, node_name, value, rect, font_size, color)
	if not label.has_theme_font_override("font"): label.add_theme_font_override("font", _hero_font)
	return label

func _fixed_label(parent: Node, node_name: String, value: String, rect: Rect2, font_size: int, color: Color) -> Label:
	if mobile_layout: font_size = MobileLayout.font_size(font_size)
	var label: Label = parent.get_node_or_null(NodePath(node_name))
	if label == null:
		label = _label(parent, value, font_size, color)
		label.name = node_name
	if label.text != value: label.text = value
	if label.get_theme_color("font_color") != color: label.add_theme_color_override("font_color", color)
	if label.get_theme_font_size("font_size") != font_size: label.add_theme_font_size_override("font_size", font_size)
	label.show()
	label.position = rect.position
	label.size = rect.size
	# A smaller font invalidates Label's minimum size on the next layout pass.
	# Reapply the intended box after that pass when resizing a reused portrait.
	label.set_deferred("size", rect.size)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.tooltip_text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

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
	_result_button = _button(top_root, "对局结算", func(): _show_page("result"), Vector2(104, 34))
	_result_button.name = "ShowResult"
	_result_button.theme_type_variation = "AccentButton"
	_result_button.position = Vector2(440, 62)
	_result_button.hide()
	status_label = _label(top_root, "", 13, MUTED)
	status_label.position = Vector2(558, 72)
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _layout() -> void:
	if table_root == null: return
	if _last_layout_size != Vector2.ZERO and _last_layout_size != size: _close_seat_menu()
	_last_layout_size = size
	table_root.position = Vector2(24, 110)
	table_root.size = Vector2(size.x - 48, size.y - 364)
	hand_root.position = Vector2(24, size.y - 238)
	hand_root.size = Vector2(size.x - 400, 214)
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
	status_label.size = Vector2(size.x - 582, 24)
	if own_root != null:
		own_root.size = Vector2(200, 260) if compact else Vector2(220, 280)
		own_root.position = size - own_root.size - Vector2(24, 24)
		action_root.position = Vector2(24, size.y - 300)
		position_recent_cards(false)
	if page_root != null and page != "table": _show_page(page)
	if modal_root != null and modal_root.visible:
		if modal_kind == "tracker": _layout_tracker_dialog()
		if modal_kind in ["hero", "match_hero"]: _layout_hero_detail()
		if modal_kind == "wardrobe": _layout_wardrobe()
		dialog_box.position = (size - dialog_box.size) * 0.5
	_refresh(true)
	if is_instance_valid(hero_dynamic_effect) and hero_dynamic_effect.playing:
		hero_dynamic_effect.fit_bounds(_dynamic_effect_rect())

func _process(delta: float) -> void:
	_update_nullify_hover()
	if page != "table": return
	if not model.hero_dynamics_enabled or model.autoplay: hero_dynamic_effect.clear_effect()
	hero_dynamic_effect.advance(delta, modal_root.visible)
	if modal_root.visible:
		if modal_kind == "tracker": _update_counter()
		return
	battle_effects.advance(delta)
	display_hold = maxf(0, display_hold - delta)
	_judgment_hold = maxf(0, _judgment_hold - delta)
	_sync_plays()
	if not play_queue.is_empty() and display_hold <= 0:
		_show_play(play_queue.pop_front())
	if not qa_pause and play_queue.is_empty() and display_hold <= 0 and model.runner != null and not model.runner.stopped:
		if not obs.get("victory", {}).get("finished", false): model.step()
	# Consume events from this tick before hiding the just-closed live window.
	# Otherwise its result is queued after rendering and leaves one blank frame.
	_sync_plays()
	if not play_queue.is_empty() and display_hold <= 0:
		_show_play(play_queue.pop_front())
	_refresh()
	_sync_plays()
	_maybe_show_result()

func _refresh(force: bool = false) -> void:
	if page != "table" or status_label == null: return
	var holding := _result_holding()
	if holding != _last_result_holding: force = true
	_last_result_holding = holding
	super._refresh(force)
	# Choice-only changes can reuse the table; Stone Lotus still needs fresh enablement.
	_render_skill_strip()
	_render_fairy_choice()
	_render_longgong_judgments()
	_render_harvest(force)
	_render_target_pick(force)
	_render_judgment(force)
	_update_harvest_layer()
	_render_zhouli_name_picker()
	var counts: Dictionary = tracker.remaining_identities(obs)
	var labels: Array = []
	var mode_id := StringName(obs.get("mode_id", ""))
	if Modes.is_team_mode(mode_id):
		for id in ["team_a", "team_b"]:
			if counts.has(StringName(id)):
				var team_name := "龙队" if id == "team_a" else "虎队"
				labels.append("%s %d" % [team_name, counts.get(StringName(id), 0)])
	else:
		var roles := ["landlord", "farmer"] if Modes.is_landlord_mode(mode_id) else ["lord", "loyalist", "rebel", "spy"]
		for id in roles:
			if counts.has(StringName(id)):
				labels.append("%s %d" % [IDENTITIES[id], counts.get(StringName(id), 0)])
	identities_label.text = "  ·  ".join(labels)
	if is_instance_valid(_result_button): _result_button.visible = bool(obs.get("victory", {}).get("finished", false))

func _show_page(next: String) -> void:
	if next == "result":
		if not obs.get("victory", {}).get("finished", false): return
		_result_presented = true
	var changed := page != next
	page = next
	_apply_table_background()
	top_root.visible = next == "table"
	table_root.visible = next == "table"
	hand_root.visible = next == "table"
	side_root.visible = false
	own_root.visible = next == "table"
	recent_root.visible = next == "table"
	battle_effects.visible = next == "table"
	action_root.visible = next == "table"
	page_root.visible = next != "table"
	harvest_root.visible = next == "table" and not obs.get("harvest_pools", []).is_empty()
	if next != "table":
		_close_seat_menu()
		hero_dynamic_effect.clear_effect()
		if is_instance_valid(fairy_choice_panel): fairy_choice_panel.hide()
		if is_instance_valid(zhouli_name_picker): zhouli_name_picker.hide()
		if is_instance_valid(longgong_judgment_panel): longgong_judgment_panel.hide()
		battle_effects.clear_effects()
		_stop_window_drag()
		_reset_nullify_hover()
		judgment_root.hide()
		target_pick_root.hide()
		_clear(target_pick_root)
		target_pick_buttons.clear()
		_target_pick_render_key = ""
	_clear(page_root)
	hero_buttons.clear()
	if next == "table":
		_clear_draft()
		last_request = ""
		_side_visual_key = ""
		_table_visual_key = ""
		_refresh(true)
		return
	_label(page_root, str(ProjectSettings.get_setting("application/config/name")), 24, GOLD).position = Vector2(40, 28)
	_label(page_root, UI.text("test_note"), 13, MUTED).position = Vector2(40, size.y - 44)
	if next == "lobby": _build_lobby()
	elif next == "landlord_modes": _build_landlord_modes()
	elif next == "select": _build_selection()
	elif next == "pool": _build_pool()
	elif next == "result": _build_result()
	if changed: _animate_entry(page_root)

func _build_lobby() -> void:
	var mode_configs := [
		{
			"seats": 4,
			"title": UI.text("team_2v2"),
			"accent": WARN,
			"badge": "twin",
			"summary": "龙队 1／4 · 虎队 2／3",
			"tooltip": "2v2 组队场 · 龙争虎斗，与 4 号位队友配合全歼虎队"
		},
		{
			"seats": 4,
			"title": "契约场",
			"contract": true,
			"accent": Color("#6b6597"),
			"badge": "contract",
			"summary": "随机技能三选一",
			"tooltip": "沿用 2v2 组队规则，选将时从三个随机技能中选取一个带入对局。"
		},
		{
			"seats": 5,
			"title": UI.text("five"),
			"accent": GOLD,
			"badge": "five",
			"summary": "主公 1 · 忠臣 1\n反贼 2 · 内奸 1",
			"tooltip": "%s · 抽取身份，选择武将后入席" % UI.text("five")
		},
		{
			"seats": 8,
			"title": UI.text("eight"),
			"accent": JADE,
			"badge": "eight",
			"summary": "主公 1 · 忠臣 2\n反贼 4 · 内奸 1",
			"tooltip": "%s · 抽取身份，选择武将后入席" % UI.text("eight")
		},
		{
			"seats": 3,
			"title": "斗地主场",
			"accent": Color("#8d6338"),
			"badge": "landlord",
			"summary": "地主 1 · 农民 2",
			"tooltip": "选择斗地主场或斗地主·契约场。"
		}
	]
	var compact := size.y < 860
	var gap := 16
	var columns := mode_configs.size() - 1
	var available_width := minf(1240 if mobile_layout else 1200, size.x - 80)
	var card_width := floorf((available_width - gap * (columns - 1)) / columns)
	var width := columns * card_width + gap * (columns - 1)
	var content := VBoxContainer.new()
	content.position = Vector2((size.x - width) * 0.5, 98 if compact else 118)
	content.size.x = width
	content.add_theme_constant_override("separation", gap)
	page_root.add_child(content)
	_label(content, "云 庭  ·  群 英 会", 17, GOLD)
	_label(content, "一席风云，落子天下。", 44 if size.x < 1320 else 52, VisualTheme.PAPER)
	_label(content, "执掌武将，藏锋于心。选择你的战场，开启一场身份与谋略的交锋。", 17, MUTED)
	var divider := UIOrnament.new()
	divider.name = "LobbyDivider"
	divider.preset = "lobby_divider"
	divider.accent = GOLD
	divider.custom_minimum_size = Vector2(width, 14)
	content.add_child(divider)
	var row := HBoxContainer.new()
	row.name = "LobbyModes"
	row.add_theme_constant_override("separation", gap)
	content.add_child(row)
	var left_pad := 27.0
	var right_pad := 22.0
	for cfg in mode_configs:
		var title: String = cfg.title
		var value: int = cfg.seats
		var contract: bool = cfg.get("contract", false)
		var accent: Color = cfg.accent
		var badge: String = cfg.get("badge", "")
		var is_landlord := value == 3
		var dimensions := Vector2(floorf(width * 0.86), 114 if compact else 126) if is_landlord else Vector2(card_width, 174 if compact else 190)
		var callback := _show_page.bind("landlord_modes") if is_landlord else _begin_mode.bind(value, contract)
		var button := _button(content if is_landlord else row, title, callback, dimensions)
		button.name = "ModeContract" if contract else "Mode%d" % value
		button.tooltip_text = cfg.tooltip
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: button.add_theme_color_override(state, Color.TRANSPARENT)
		_apply_empty_button_style(button)
		_add_ui_ornament(button, "lobby_landlord_banner" if is_landlord else "lobby_mode_card", accent, 1.0, badge)
		var text_width := dimensions.x - left_pad - right_pad
		if is_landlord:
			button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var action_width := 136.0
			var intro_width := text_width - action_width - 80.0
			var intro_top := (dimensions.y - 64) * 0.5
			_fixed_label(button, "ModeTitle", title, Rect2(left_pad + 2.0, intro_top, intro_width, 36), 27, INK)
			_fixed_label(button, "ModeSummary", cfg.summary, Rect2(left_pad + 2.0, intro_top + 38, intro_width, 26), 16, MUTED)
			var action_rect := Rect2(dimensions.x - right_pad - 6.0 - action_width, (dimensions.y - 26) * 0.5, action_width, 26)
			_fixed_label(button, "ModeAction", "选择玩法  →", action_rect, 17, accent).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else:
			_fixed_label(button, "ModeTitle", title, Rect2(left_pad, 20, text_width - 34.0, 38), 26, INK)
			_fixed_label(button, "ModeSummary", cfg.summary, Rect2(left_pad, 62, text_width, 50), 15, MUTED)
			_fixed_label(button, "ModeAction", "选择武将  →", Rect2(left_pad, dimensions.y - 40, text_width, 26), 16, accent)
	var links_margin := MarginContainer.new()
	links_margin.add_theme_constant_override("margin_top", 20 if compact else 28)
	content.add_child(links_margin)
	var links := HBoxContainer.new()
	links.name = "LobbyLinks"
	links.add_theme_constant_override("separation", 16)
	links_margin.add_child(links)
	for entry in [
		{"text": UI.text("pool"), "cb": func(): _show_page("pool"), "size": Vector2(156, 48)},
		{"text": UI.text("continue"), "cb": _load_game, "size": Vector2(228, 48)},
		{"text": UI.text("settings"), "cb": func(): _open_modal("settings"), "size": Vector2(156, 48)},
	]:
		var link_btn := _button(links, entry.text, entry.cb, entry.size)
		_apply_empty_button_style(link_btn)
		var btn_frame := _add_ui_ornament(link_btn, "lobby_action_btn", GOLD)
		btn_frame.show_behind_parent = true
	_label(content, "AI 难度、开局种子可在设置的「对局」中调整。", 14, MUTED)
	_label(content, model.message if model.message != Words.text("prototype.117") else "", 14, WARN)

func _build_landlord_modes() -> void:
	var width := minf(940, size.x - 80)
	var left := (size.x - width) * 0.5
	var top := maxf(116, size.y * 0.24)
	var back := _button(page_root, "返回大厅", _return_lobby, Vector2(144, 46))
	back.name = "BackToLobby"
	back.position = Vector2(size.x - 184, 24)
	_label(page_root, "选择斗地主玩法", 34, GOLD).position = Vector2(left, top)
	var row := HBoxContainer.new()
	row.name = "LandlordModes"
	row.position = Vector2(left, top + 72)
	row.add_theme_constant_override("separation", 18)
	page_root.add_child(row)
	var dimensions := Vector2((width - 18) * 0.5, 182)
	for contract: bool in [false, true]:
		var mode := Modes.by_id(Modes.default_mode_id(3, contract))
		var accent := Color("#6b6597") if contract else Color("#8d6338")
		var button := _button(row, mode.display_name, _begin_mode.bind(3, contract), dimensions)
		button.name = "ModeLandlordContract" if contract else "ModeLandlord"
		_apply_empty_button_style(button)
		_add_ui_ornament(button, "lobby_mode_card", accent, 1.0, "contract" if contract else "landlord")
		_fixed_label(button, "ModeTitle", mode.display_name, Rect2(28, 24, dimensions.x - 102, 39), 27, INK)
		var summary := ("每人一个契约技能，" if contract else "地主先行动，") + "地主体力上限 +1\n农民阵亡后，队友可摸两张牌或回复1点体力"
		_fixed_label(button, "ModeSummary", summary, Rect2(28, 76, dimensions.x - 56, 48), 17, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_fixed_label(button, "ModeAction", "选择武将  →", Rect2(28, 136, dimensions.x - 56, 28), 17, accent)

func _begin_mode(seats: int, contract: bool = false) -> void:
	setup_seats = seats
	var difficulty: String = UIModel.NEW_GAME_DIFFICULTIES[setup_level]
	if model.prepare(setup_seed, seats, difficulty, 0, contract):
		_preview_identity = str(model.opening.identity)
		_show_page("select")
	else:
		model.message = "开局准备失败，请检查开发武将池与牌表。"
		_show_page("lobby")

func _build_selection() -> void:
	if model.opening.get("contract", false):
		_build_contract_selection()
		return
	var width: float = minf(1500 if mobile_layout else 1080, size.x - 80)
	var left: float = (size.x - width) * 0.5
	var guidance := "01  确认身份     /     02  挑选武将     /     03  入席交锋"
	var step := _fixed_label(page_root, "SelectionStep", guidance, Rect2(size.x - 620, 34, 580, 25), 15, MUTED)
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var identity_panel := Panel.new()
	identity_panel.position = Vector2(left, 112)
	identity_panel.size = Vector2(width, 218)
	var id_surface := _hero_surface(VisualTheme.SURFACE, GOLD, false)
	id_surface.set_corner_radius_all(14)
	identity_panel.add_theme_stylebox_override("panel", id_surface)
	page_root.add_child(identity_panel)
	var id_accents := {"lord": GOLD, "loyalist": JADE, "rebel": WARN, "spy": VisualTheme.SPECIAL, "team_a": GOLD, "team_b": WARN, "landlord": GOLD, "farmer": JADE}
	_add_ui_ornament(identity_panel, "identity_scroll", id_accents.get(str(model.opening.identity), GOLD))
	_label(identity_panel, UI.text("your_identity"), 16, MUTED).position = Vector2(28, 22)
	var is_2v2 := setup_seats == 4
	var is_landlord_mode := setup_seats == 3
	var my_seat: int = int(model.opening.get("seat_number", 1))
	var teammate_seat: int = 4 if my_seat == 1 else (1 if my_seat == 4 else (3 if my_seat == 2 else 2))
	var my_team: String = "龙队" if str(model.opening.identity) == "team_a" else "虎队"
	var enemy_team: String = "虎队" if my_team == "龙队" else "龙队"
	var enemy_seats: String = "2/3" if my_team == "龙队" else "1/4"

	var identity_display: String = my_team if is_2v2 else str(IDENTITIES.get(model.opening.identity, ""))
	_label(identity_panel, identity_display, 46, GOLD).position = Vector2(28, 58)
	var team_desc: String = "与 %d 号位队友同属【%s】，全歼【%s】获胜！" % [teammate_seat, my_team, enemy_team]
	var descriptions := {
		"lord": "与忠臣同心，击败反贼与内奸。",
		"loyalist": "守护主公，协助主公阵营获胜。",
		"rebel": "与反贼同伴协作，击败主公。",
		"spy": "隐忍周旋，成为最后的胜者。",
		"landlord": "你是 1 号位地主，率先行动。两名农民都阵亡时获胜。",
		"farmer": "与另一名农民联手。1 号位地主阵亡时，农民阵营获胜。",
		"team_a": team_desc,
		"team_b": team_desc
	}
	_label(identity_panel, str(descriptions.get(model.opening.identity, team_desc if is_2v2 else "")), 20, INK).position = Vector2(230, 42)
	var mode_title := UI.text("team_2v2") if is_2v2 else (UI.text("five") if setup_seats == 5 else UI.text("eight"))
	var mode_info := ""
	if is_2v2:
		mode_info = "%s · 你操作 %d 号位（%s）\n队友位于 %d 号位（%s） · 击溃敌方 %s 号位（%s）获胜" % [
			mode_title, my_seat, my_team, teammate_seat, my_team, enemy_seats, enemy_team
		]
	elif is_landlord_mode:
		mode_info = "斗地主场 · 你操作 %d 号位 · 地主拥有三个锁定技\n跋扈：准备阶段摸一张，出杀次数+1　 飞扬：跋扈后弃两张手牌移除一张判定区牌\n强易：暗取一张再交还一张，对每名其他角色各限一次" % my_seat
	else:
		var lord_info: Dictionary = model.opening.get("lord", {})
		var lord_seat_num: int = int(lord_info.get("seat_number", 1))
		mode_info = "%s · 你操作 %d 号位\n主公位：%d 号 · 其他身份保持隐藏" % [mode_title, int(model.opening.seat_number), lord_seat_num]
	_label(identity_panel, mode_info, 16, MUTED).position = Vector2(230, 92)
	_label(identity_panel, "请选择下方武将，再确认入席。本页不会推进对局。", 15, JADE).position = Vector2(230, 161)
	_label(page_root, UI.text("candidate"), 22, GOLD).position = Vector2(left, 356)
	var compact: bool = size.y < 860
	_build_candidate_tiles(page_root, Rect2(left, 392 if compact else 406, width, 232 if compact else 252))
	_add_selected_hero_label(page_root, Vector2(left, 638 if compact else 680))
	_build_selection_commands(Vector2(left, 682 if compact else 724), false)

func _build_contract_selection() -> void:
	var width := minf(1400 if mobile_layout else 1240, size.x - 80)
	var left := (size.x - width) * 0.5
	var mode_id: StringName = model.opening.mode_id
	var mode := Modes.by_id(mode_id)
	var heading := _fixed_label(page_root, "SelectionStep", mode.display_name, Rect2(size.x - 270, 26, 230, 38), 26, GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var hero_height := clampf(size.y * 0.48 - 100, 278, 332)
	var hero_top := 116.0
	var skill_top := hero_top + hero_height + 22.0
	var skill_height := 192.0 if size.y < 860 else 206.0
	var commands_y := size.y - 96
	var scroll := ScrollContainer.new()
	scroll.name = "ContractSelectionScroll"
	scroll.position = Vector2(left - 8, 82)
	scroll.size = Vector2(width + 32, commands_y - scroll.position.y - 4)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.scroll_deadzone = 8
	page_root.add_child(scroll)
	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left", 8)
	scroll.add_child(margins)
	var body := Control.new()
	body.custom_minimum_size = Vector2(width, skill_top + skill_height + 4)
	margins.add_child(body)

	var seat := int(model.opening.seat_number)
	var role: String = model.opening.identity
	var role_name: String
	var seat_info: String
	var opposition_text: String
	if Modes.is_landlord_mode(mode_id):
		role_name = IDENTITIES[role]
		var is_landlord := role == "landlord"
		seat_info = "你在 %d 号位   ·   %s" % [seat, "地主先行动" if is_landlord else "与另一名农民联手"]
		opposition_text = "对阵  " + ("两名农民" if is_landlord else "地主 · 1 号位")
	else:
		var is_dragon := role == "team_a"
		role_name = "龙队" if is_dragon else "虎队"
		seat_info = "你在 %d 号位   ·   队友在 %d 号位" % [seat, 5 - seat]
		opposition_text = "对阵  " + ("虎队 · 2／3 号位" if is_dragon else "龙队 · 1／4 号位")
	var identity := Panel.new()
	identity.position.y = 4
	identity.size = Vector2(width, 60)
	identity.add_theme_stylebox_override("panel", _style(VisualTheme.SURFACE, VisualTheme.BORDER_SOFT, 10))
	body.add_child(identity)
	_fixed_label(identity, "Team", role_name, Rect2(20, 9, 66, 42), 26, GOLD)
	_fixed_label(identity, "SeatInfo", seat_info, Rect2(102, 14, width * 0.5, 32), 17, INK)
	var opposition := _fixed_label(identity, "Opposition", opposition_text, Rect2(width - 254, 14, 234, 32), 16, MUTED)
	opposition.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_label(body, "选择武将", 26, GOLD).position = Vector2(0, 75)
	_add_selected_hero_label(body, Vector2(128, 83))
	_build_candidate_tiles(body, Rect2(0, hero_top, width, hero_height))

	contract_panel = Panel.new()
	contract_panel.name = "ContractSkills"
	contract_panel.position = Vector2(0, skill_top)
	contract_panel.size = Vector2(width, skill_height)
	contract_panel.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.SURFACE, BORDER, false))
	body.add_child(contract_panel)
	_add_ui_ornament(contract_panel, "panel", Color("#6b6597"))
	_render_contract_choices()
	_build_selection_commands(Vector2(left + width - 466, commands_y), true)

func _build_candidate_tiles(parent: Control, area: Rect2) -> void:
	var row := HBoxContainer.new()
	row.position = area.position
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	var candidate_count: int = maxi(1, model.candidates.size())
	var card_width := (area.size.x - 18 * (candidate_count - 1)) / candidate_count
	for hero in model.candidates:
		var id: String = hero.hero_id
		var button := _hero_tile(row, hero, Vector2(card_width, area.size.y), func(): _select_hero(id))
		hero_buttons[id] = button
		if model.selected_hero == id:
			button.add_theme_stylebox_override("normal", _hero_surface(VisualTheme.GOLD_SURFACE, GOLD, true))
			button.get_node("TestBadge").text = "已选择  ✓"

func _add_selected_hero_label(parent: Control, offset: Vector2) -> void:
	var caption := UI.text("select_hint") if model.selected_hero == "" else UI.text("selected") + "：" + str(Pool.find(model.selected_hero).label)
	selected_label = _label(parent, caption, 16, JADE)
	selected_label.position = offset

func _build_selection_commands(offset: Vector2, contract: bool) -> void:
	var commands := HBoxContainer.new()
	commands.position = offset
	commands.add_theme_constant_override("separation", 16)
	page_root.add_child(commands)
	var back_text := "返回斗地主" if setup_seats == 3 else UI.text("back")
	if contract: _button(commands, back_text, _back_from_selection, Vector2(150, 48)).name = "BackFromSelection"
	confirm_hero_button = _button(commands, "确认契约，进入牌桌" if contract else UI.text("confirm_hero"), _confirm_hero, Vector2(300, 48))
	confirm_hero_button.theme_type_variation = "AccentButton"
	confirm_hero_button.disabled = not model.can_confirm_hero()
	if not contract: _button(commands, back_text, _back_from_selection, Vector2(150, 48)).name = "BackFromSelection"

func _render_contract_choices() -> void:
	_clear(contract_panel)
	var choice_width := minf(340, contract_panel.size.x * 0.37)
	_label(contract_panel, "契约技能 · 三选一", 20, GOLD).position = Vector2(18, 10)
	var choices := VBoxContainer.new()
	choices.position = Vector2(18, 40)
	choices.add_theme_constant_override("separation", 4)
	contract_panel.add_child(choices)
	var title := "技能说明"
	var description := "点击左侧技能，查看完整说明。"
	for skill in model.skill_candidates:
		var id: String = skill.skill_id
		var picked: bool = model.selected_skill == id
		var caption := "%s%s · %s" % ["✓ " if picked else "", skill.label, skill.hero_label]
		var button := _button(choices, caption, func(): _select_contract_skill(id), Vector2(choice_width, 44))
		button.name = "Skill_" + id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = str(skill.description)
		if picked:
			button.add_theme_stylebox_override("normal", _hero_surface(VisualTheme.GOLD_SURFACE, GOLD, true))
			title = "%s · %s" % [skill.label, skill.type]
			description = str(skill.description)
	var detail_left := choice_width + 54.0
	var divider := VSeparator.new()
	divider.position = Vector2(detail_left - 19, 16)
	divider.size = Vector2(1, contract_panel.size.y - 32)
	contract_panel.add_child(divider)
	_label(contract_panel, title, 20, GOLD).position = Vector2(detail_left, 10)
	var detail := RichTextLabel.new()
	detail.name = "ContractSkillDescription"
	detail.position = Vector2(detail_left, 44)
	detail.size = Vector2(contract_panel.size.x - detail_left - 20, contract_panel.size.y - 58)
	detail.add_theme_font_size_override("normal_font_size", 16)
	detail.add_theme_constant_override("line_separation", 4)
	detail.add_theme_color_override("default_color", INK)
	detail.text = description
	contract_panel.add_child(detail)

func _select_contract_skill(id: String) -> void:
	if not model.choose_skill(id): return
	_render_contract_choices()
	confirm_hero_button.disabled = not model.can_confirm_hero()

func _hero_tile(parent: Node, hero: Dictionary, dimensions: Vector2, callback: Callable) -> Button:
	var button := _button(parent, "", callback, dimensions)
	button.add_theme_stylebox_override("normal", _hero_surface(VisualTheme.RECESSED, BORDER))
	button.add_theme_stylebox_override("hover", _hero_surface(VisualTheme.HOVER, JADE, true))
	button.add_theme_stylebox_override("pressed", _hero_surface(VisualTheme.PRESSED, GOLD, true))
	_hero_art(button, dimensions, Color(str(hero.color)), dimensions.y - 105)
	var formal := hero.has("world_id")
	_hero_label(button, "TestBadge", ("原创 · 可试玩" if hero.get("playable", false) else "原创 · 构建中") if formal else "开发测试", Rect2(12, 10, dimensions.x - 24, 24), 14, MUTED)
	var emblem_size := clampi(roundi(64.0 + (dimensions.y - 252.0) * 0.32), 64, 90)
	var emblem := _fixed_label(button, "HeroEmblem", str(hero.emblem), Rect2(0, 35, dimensions.x, dimensions.y - 145), emblem_size, Color(str(hero.color)).darkened(0.28))
	emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var title := _hero_label(button, "HeroName", str(hero.label), Rect2(12, dimensions.y - 88, dimensions.x - 24, 34), 22, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note := _hero_label(button, "HeroNote", "体力 %d  ·  %s" % [int(hero.max_health), "%d个技能" % hero.skills.size() if formal else "无技能"], Rect2(12, dimensions.y - 47, dimensions.x - 24, 26), 15, JADE)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = str(hero.label) + "\n" + (str(hero.get("subtitle", "")) if formal else UI.text("test_hero"))
	for child in button.get_children(): child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach_3d_interaction(button, Color(str(hero.color)).lightened(0.35))
	return button

func _select_hero(id: String) -> void:
	if not model.choose_hero(id): return
	for key in hero_buttons:
		hero_buttons[key].add_theme_stylebox_override("normal", _hero_surface(VisualTheme.GOLD_SURFACE if id == key else VisualTheme.RECESSED, GOLD if id == key else BORDER, id == key))
		hero_buttons[key].get_node("TestBadge").text = "已选择  ✓" if id == key else "原创武将" if Pool.find(str(key)).has("world_id") else "开发测试"
		if id == key:
			var fx: Control = hero_buttons[key].get_node_or_null("Interactive3DFX")
			if fx != null and fx.has_method("trigger_glint_sweep"):
				fx.trigger_glint_sweep(3.0, 0.78)
	selected_label.text = UI.text("selected") + "：" + str(Pool.find(id).label)
	if model.opening.get("contract", false): _render_contract_choices()
	confirm_hero_button.disabled = not model.can_confirm_hero()

func _confirm_hero() -> void:
	if not model.confirm_hero(): return
	_reset_plays()
	_show_page("table")
	setup_seed = _random_seed()

func _maybe_show_result() -> void:
	if _result_presented or page != "table" or modal_root.visible: return
	if not obs.get("victory", {}).get("finished", false): return
	if not play_queue.is_empty() or display_hold > 0 or _judgment_hold > 0: return
	_result_presented = true
	_show_page("result")
	_play_sound("victory" if MatchResult.player_won(obs) else "defeat")

func _build_result() -> void:
	var result := MatchResult.new()
	result.motion_enabled = model.effects_enabled
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_root.add_child(result)
	result.table_requested.connect(func(): _show_page("table"))
	result.log_requested.connect(func(): _open_modal("log"))
	result.lobby_requested.connect(_return_lobby)
	result.rematch_requested.connect(func():
		var seats: int = obs.get("players", []).size()
		var contract := Modes.is_contract_mode(StringName(obs.get("mode_id", "")))
		_return_lobby()
		setup_seed = _random_seed()
		_begin_mode(seats if Modes.default_mode_id(seats) != &"" else setup_seats, contract))
	result.present(obs)

func _build_pool() -> void:
	_label(page_root, "武将录", 32, GOLD).position = Vector2(40, 100)
	_label(page_root, "循世界而入，随篇章识人", 15, MUTED).position = Vector2(40, 147)
	_button(page_root, UI.text("back"), _return_lobby).position = Vector2(size.x - 190, 28)
	var dynamics := CheckButton.new()
	dynamics.name = "HeroDynamicsToggle"
	dynamics.text = "开启动态特效"
	dynamics.tooltip_text = "仅玩家自己使用芳菲仙子的技能或基本牌时播放动态立绘；AI 不播放。"
	dynamics.position = Vector2(40, 28)
	dynamics.custom_minimum_size = Vector2(240, 42)
	dynamics.button_pressed = model.hero_dynamics_enabled
	dynamics.toggled.connect(func(value: bool):
		model.set_hero_dynamics_enabled(value)
		if not value: hero_dynamic_effect.clear_effect())
	page_root.add_child(dynamics)
	var library := HeroLibrary.new()
	library.position = Vector2(40, 190)
	library.size = Vector2(size.x - 80, size.y - 260)
	library.tile_requested.connect(_hero_tile)
	library_filters.test_only = model.dev_heroes_enabled
	library.state = library_filters.duplicate(true)
	library.hero_selected.connect(_open_hero_detail)
	library.filters_changed.connect(func(value: Dictionary):
		library_filters = value
		if model.dev_heroes_enabled != bool(value.test_only):
			model.set_dev_heroes_enabled(bool(value.test_only)))
	page_root.add_child(library)

func _open_hero_detail(hero: Dictionary) -> void:
	detail_hero = hero.duplicate(true)
	detail_tab = "story"
	_open_modal("hero")
	_build_hero_detail()

func _build_hero_detail() -> void:
	_clear(modal_content)
	var hero := detail_hero
	var catalog := HeroCatalog.new()
	catalog.load_default()
	var formal := hero.has("world_id")
	var personal_name := str(hero.get("personal_name", ""))
	_label(modal_content, str(hero.label) + (" · " + personal_name if formal and personal_name != "" and personal_name != str(hero.label) else ""), 28, GOLD)
	var breadcrumb := catalog.world_label(hero.get("world_id", "")) + " / " + catalog.hero_chapter_label(hero) if formal else "开发测试角色"
	_label(modal_content, breadcrumb + "  ·  基础体力 %d" % int(hero.max_health), 16, JADE)
	if formal:
		var resource: Dictionary = hero.get("initial_resource", {})
		var resource_text: String = "%s %d/%d · " % [resource.label, resource.value, resource.maximum] if not resource.is_empty() else ""
		var age := str(hero.get("age", ""))
		var faction_text: String = "势力：%s · " % str(hero.faction_label) if hero.has("faction_label") else ""
		_label(modal_content, faction_text + resource_text + (age + " · " if age != "" else "") + ("可试玩" if hero.playable else "构建中"), 15, MUTED)
	var tabs := HFlowContainer.new()
	tabs.name = "DetailTabs"
	tabs.add_theme_constant_override("h_separation", 12)
	modal_content.add_child(tabs)
	var tab_names: Array = ["story", "skills", "cards"] if formal else ["story"]
	if formal and str(hero.get("hero_id", "")) == "fangfei_xianzi":
		tab_names.append("wardrobe")
	for tab in tab_names:
		var tab_id: String = tab
		var caption: String = {"story": "角色故事", "skills": "技能", "cards": "专属牌", "wardrobe": "衣橱外观"}[tab]
		var button := _button(tabs, ("● " if detail_tab == tab else "") + caption, func(): detail_tab = tab_id; _build_hero_detail(), Vector2(150, 40))
		button.name = "Tab_" + tab_id
	var scroll := ScrollContainer.new()
	scroll.name = "DetailScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_content.add_child(scroll)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(body)
	if detail_tab == "story":
		_detail_text(body, hero.get("subtitle", "基础规则测试角色"), 22, GOLD)
		_detail_text(body, hero.get("story", "用于验证选将、将框和牌桌流程。"), 18, INK)
		if formal:
			_detail_text(body, "主公体力加成沿用当前身份模式。", 16, MUTED)
			if not hero.playable: _detail_text(body, "技能与专属牌正在接入规则结算，完成验证后开放选将。", 16, JADE)
	elif detail_tab == "skills":
		for skill in hero.skills:
			_detail_text(body, skill.label + " · " + skill.type, 22, GOLD)
			_detail_text(body, skill.description, 17, INK)
	elif detail_tab == "cards":
		for id in hero.get("exclusive_cards", hero.starting_cards):
			var card: Dictionary = catalog.exclusive_card(str(id))
			_detail_text(body, card.label + " · " + card.type, 22, GOLD)
			_detail_text(body, card.description, 17, INK)
	elif detail_tab == "wardrobe":
		_detail_text(body, "芳菲仙子 · 专属衣橱与动态外观", 22, GOLD)
		_detail_text(body, "拥有「默认原画」、「月下紫藤仙姝阅卷图 / 夜灯下的静谧书房少女」双原画轮换与「全动态外观」。", 16, MUTED)
		var btn := _button(body, "打开衣橱更换外观", func(): _open_wardrobe(-1), Vector2(220, 46))
		btn.name = "OpenWardrobeFromDetail"
	_layout_hero_detail()

func _detail_text(parent: Node, value: String, font_size: int, tint: Color) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.text = value
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_color_override("default_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.fit_content = true
	label.scroll_active = false
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _layout_hero_detail() -> void:
	dialog_box.size = Vector2(minf(860, size.x - 64), minf(720, size.y - 80))
	dialog_box.position = (size - dialog_box.size) * 0.5
	dialog_box.get_node("Close").position = Vector2(dialog_box.size.x - 102, 15)
	modal_content.size = dialog_box.size - Vector2(48, 98)

func _back_from_selection() -> void:
	if setup_seats == 3:
		model.cancel_opening()
		_show_page("landlord_modes")
	else:
		_return_lobby()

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
		if not model.events.is_empty(): _audio_floor = int(model.events[-1].seq)
		if not model.events.is_empty(): _dynamic_floor = int(model.events[-1].seq)
		_show_page("table")
		# Keep existing public-card reconstruction, without replaying past health hits.
		if not model.events.is_empty(): _feedback_floor = int(model.events[-1].seq)
	elif page != "table": _show_page(page)
	else: _refresh(true)

func _render_table() -> void:
	# Request IDs/revisions change on every pass; portraits and public zones do not.
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	var spear_targets := _vision_slash_targets()
	var key := str([own_seat, obs.get("session_id", ""), obs.get("seat_order", []), obs.get("players", []), model.identity_notes, obs.get("turn", {}), obs.get("round", 0), obs.get("victory", {}), obs.get("main_deck_count", 0), obs.get("discard_pile_count", 0), selected_target, draft.get("targets", []), draft.get("forced_slash_target_seat_id", -1), _is_collateral_selection(), spear_targets, obs.get("pending_request", {}).get("actions", []), model.autoplay, size, _public_anchor()])
	if key == _table_visual_key and table_root.get_child_count() > 0: return
	_table_visual_key = key
	seat_centers.clear()
	if obs.is_empty(): return
	var other_seat_names: Array = []
	for player in obs.players:
		var s := int(player.seat_id)
		if s != own_seat: other_seat_names.append("Seat%d" % s)
	for child in table_root.get_children():
		if str(child.name).begins_with("Seat") and not other_seat_names.has(str(child.name)):
			table_root.remove_child(child)
			child.queue_free()
	var own_seat_name := "Seat%d" % own_seat
	for child in own_root.get_children():
		if str(child.name).begins_with("Seat") and str(child.name) != own_seat_name:
			own_root.remove_child(child)
			child.queue_free()
	var seats: int = obs.players.size()
	var dimensions := _seat_dimensions()
	var centers: Array = []
	if seats == 3:
		centers = [Vector2(0.76, 0.24), Vector2(0.24, 0.24)]
	elif seats == 4:
		centers = [Vector2(0.92, 0.45), Vector2(0.50, 0.21), Vector2(0.08, 0.45)]
	elif seats == 5:
		centers = [Vector2(0.93, 0.58), Vector2(0.74, 0.21), Vector2(0.26, 0.21), Vector2(0.07, 0.58)]
	else:
		centers = [Vector2(0.93, 0.60), Vector2(0.79, 0.39), Vector2(0.65, 0.22), Vector2(0.50, 0.22), Vector2(0.35, 0.22), Vector2(0.21, 0.39), Vector2(0.07, 0.60)]
	_place_center_regions()
	if _public_anchor() != _last_public_anchor: position_recent_cards(false)
	for player in obs.players:
		var seat := int(player.seat_id)
		if seat == own_seat:
			_render_seat(own_root, player, Vector2.ZERO, own_root.size)
			seat_centers[seat] = own_root.position + own_root.size * 0.5
		else:
			var center: Vector2 = centers[_relative_seat_index(seat) - 1] * table_root.size
			center.x = clampf(center.x, dimensions.x * 0.5 + 4, table_root.size.x - dimensions.x * 0.5 - 4)
			center.y = maxf(center.y, dimensions.y * 0.5 + 4)
			_render_seat(table_root, player, center - dimensions * 0.5, dimensions, spear_targets.has(seat))
			seat_centers[seat] = table_root.position + center
	var phase_names := ["准备", "判定", "摸牌", "出牌", "弃牌", "结束"]
	var turn: Dictionary = obs.get("turn", {})
	var phase := int(turn.get("phase", -1))
	var heading := "%d 号位 · %s阶段" % [_seat_number(int(turn.get("turn_seat_id", 0))), phase_names[phase] if phase >= 0 and phase < 6 else "准备"]
	if int(turn.get("turn_number", 0)) == 0: heading = "开局准备"
	if obs.get("victory", {}).get("finished", false):
		var camps := {"camp_lord": "主公阵营获胜", "camp_rebel": "反贼阵营获胜", "camp_spy": "内奸获胜", "camp_team_a": "龙队获胜", "camp_team_b": "虎队获胜"}
		heading = str(camps.get(obs.victory.get("winning_camp", ""), "本局结束"))
		if str(obs.victory.get("winning_camp", "")).begins_with("camp_ambitious_"): heading = "野心家获胜"
	phase_title.text = heading
	phase_note.text = "第 %d 轮 · 摸牌堆 %d · 弃牌堆 %d" % [int(obs.get("round", 0)), int(obs.get("main_deck_count", 0)), int(obs.get("discard_pile_count", 0))]
	var public_label := _fixed_label(table_root, "PublicAreaLabel", UI.text("public_area") + " · " + UI.text("recent"), Rect2(_public_anchor() - table_root.position - Vector2(0, 28), Vector2(238, 24)), 12, MUTED)
	if not public_label.has_theme_stylebox_override("normal"):
		var caption_surface := VisualTheme.surface(VisualTheme.RECESSED, Color(GOLD, 0.36), 6)
		caption_surface.border_width_bottom = 2
		caption_surface.shadow_color = Color(0.22, 0.18, 0.12, 0.10)
		caption_surface.shadow_size = 3
		caption_surface.shadow_offset = Vector2(0, 1.5)
		caption_surface.content_margin_left = 6
		caption_surface.content_margin_right = 6
		caption_surface.content_margin_top = 2
		caption_surface.content_margin_bottom = 2
		public_label.add_theme_stylebox_override("normal", caption_surface)
	public_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	public_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	public_label.tooltip_text = public_label.text
	_render_skill_strip()

func _render_seat(parent: Control, player: Dictionary, pos: Vector2, dimensions: Vector2, spear_target: bool = false) -> void:
	var seat := int(player.seat_id)
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	var selected: bool = selected_target == seat or draft.get("targets", []).has(seat) or (_is_collateral_selection() and int(draft.get("forced_slash_target_seat_id", -1)) == seat)
	var active: bool = int(obs.get("turn", {}).get("turn_seat_id", -1)) == seat
	var card: Button = parent.get_node_or_null(NodePath("Seat%d" % seat))
	var key := str([obs.get("session_id", ""), player, own_seat, _seat_number(seat), model.identity_notes.get(seat, ""), pos, dimensions, selected, active, spear_target, _is_collateral_selection(), selected_target, model.fangfei_skin])
	if card != null and card.get_meta("visual_key", "") == key: return
	if card == null:
		card = _button(parent, "", func(): _seat_pressed(seat), dimensions)
		card.name = "Seat%d" % seat
	card.set_meta("visual_key", key)
	var edge: Color = VisualTheme.SEAT_SELECTED_BORDER if selected else (GOLD if active else (JADE if seat == own_seat or spear_target else BORDER))
	var fill: Color = VisualTheme.SEAT_SELECTED_SURFACE if selected else (VisualTheme.SURFACE if player.alive else VisualTheme.DISABLED)
	card.position = pos
	card.custom_minimum_size = dimensions
	card.size = dimensions
	card.set_deferred("size", dimensions)
	card.add_theme_stylebox_override("normal", _seat_surface(fill, edge, selected, active))
	card.add_theme_stylebox_override("hover", _seat_surface(VisualTheme.SEAT_SELECTED_HOVER if selected else VisualTheme.HOVER, edge if selected else JADE, selected, active))
	card.add_theme_stylebox_override("pressed", _seat_surface(VisualTheme.PRESSED, edge if selected else GOLD, true, active))
	var hero := Pool.find(str(player.hero_id))
	var emblem := str(hero.get("emblem", "将"))
	var tint := Color(str(hero.get("color", "497b73")))
	var art: Control = card.get_node_or_null("HeroArt")
	if art == null:
		art = _hero_art(card, dimensions, tint, 0)
		art.name = "HeroArt"
	art.size = dimensions
	art.tint = tint
	var column: float = 44 if dimensions.x < 160 else 48 if dimensions.x < 200 else 52
	var body_x: float = column + 8
	var body_width: float = dimensions.x - body_x - 8
	var rows := _public_card_rows(player)
	var runtime: Dictionary = player.get("hero_runtime", {})
	var skills: Array = runtime.get("skills", [])
	var show_shang := skills.has("qizong")
	var show_chunqiu_fortune: bool = player.alive and runtime.get("contract_skill_id") == "chunqiu" and runtime.has("fortune")
	var fortune_row_height := 24.0 if show_chunqiu_fortune else 0.0
	var tianming_count := int(runtime.get("tianming", 0))
	var tianming_row_height := 26.0 if player.alive and tianming_count > 0 else 0.0
	var status_row_height := fortune_row_height + tianming_row_height
	var body_height: float = dimensions.y - 65 - status_row_height
	var portrait_height: float = clampf(body_height - maxf(24, rows.size() * 25) - 8, 0, 96)
	if show_shang: portrait_height = maxf(76, portrait_height)
	if player.get("flags", []).has("CHAINED"): portrait_height = maxf(26, portrait_height)
	art.sidebar_width = column
	art.portrait_rect = Rect2(body_x, 32, body_width, portrait_height)
	var skin: Control = card.get_node_or_null("HeroSkin")
	var use_skin: bool = str(player.get("hero_id", "")) == "fangfei_xianzi" and model.fangfei_skin != ""
	card.set_meta("skin_layout", use_skin)
	if use_skin and skin == null:
		skin = HeroSkin.new()
		skin.name = "HeroSkin"
		card.add_child(skin)
		card.move_child(skin, 0)
	if skin != null:
		skin.position = Vector2(2, 2)
		skin.configure(model.fangfei_skin if use_skin else "", dimensions - Vector2(4, 4))
	art.visible = not use_skin
	if card.has_node("SkinChrome"): card.get_node("SkinChrome").visible = use_skin
	art.health = int(player.health)
	art.max_health = int(player.max_health)
	art.alive = bool(player.alive)
	art.queue_redraw()
	_hero_label(card, "SeatLabel", "%d 号 · %s" % [_seat_number(seat), "你" if seat == own_seat else "AI"], Rect2(12, 7, dimensions.x - 68, 22), 14, VisualTheme.SEAT_SELECTED_BORDER if selected else (JADE if seat == own_seat else INK))
	var count := _hero_label(card, "HandCount", "%d张" % int(player.hand_count), Rect2(dimensions.x - 54, 7, 42, 22), 14, MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var glyph_size: int = 42 if portrait_height >= 64 else 28 if portrait_height >= 40 else 16
	var glyph_rect: Rect2 = art.portrait_rect
	if show_shang: glyph_rect.size.y -= 28
	if player.get("flags", []).has("CHAINED"):
		glyph_rect.size.y = maxf(0, glyph_rect.size.y - 11)
	if show_shang: glyph_size = 42 if glyph_rect.size.y >= 64 else 28 if glyph_rect.size.y >= 40 else 16
	var glyph := _fixed_label(card, "HeroEmblem", emblem, glyph_rect, glyph_size, tint.darkened(0.28) if player.alive else MUTED)
	glyph.visible = portrait_height >= 24 and not use_skin
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var shang: Label = card.get_node_or_null("ShangMark")
	if show_shang:
		shang = _fixed_label(card, "ShangMark", "殇 %d" % int(runtime.shang_count), Rect2(art.portrait_rect.get_center().x - 30, art.portrait_rect.end.y - 28, 60, 26), 13, Color("f4d5a2") if player.alive else MUTED)
		var badge_style := _style(Color("542b31"), Color("bd856b"), 5)
		badge_style.content_margin_top = 2
		badge_style.content_margin_bottom = 2
		badge_style.content_margin_left = 4
		badge_style.content_margin_right = 4
		shang.add_theme_stylebox_override("normal", badge_style)
		shang.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shang.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		shang.tooltip_text = "殇标记：伤害+%d；达到13时阵亡" % int(runtime.shang_count)
		shang.show()
	elif shang != null: shang.hide()
	if player.get("flags", []).has("CHAINED") and not card.has_node("ChainOverlay"):
		var chains := ChainOverlay.new()
		chains.name = "ChainOverlay"
		chains.size = dimensions
		card.add_child(chains)
	if card.has_node("ChainOverlay"):
		var chains: Control = card.get_node("ChainOverlay")
		if player.get("flags", []).has("CHAINED"):
			chains.size = dimensions
			chains.portrait_rect = art.portrait_rect
			chains.queue_redraw()
		else:
			card.remove_child(chains)
			chains.queue_free()
	var vertical_name := ""
	var name_chars := str(player.label).replace("·", "").replace(" ", "")
	for index in range(name_chars.length()):
		if index > 0: vertical_name += "\n"
		vertical_name += name_chars[index]
	var name_size: int = 18 if dimensions.y < 230 else 20
	var name_height: float = dimensions.y - 110
	if name_chars.length() > 4: name_size = mini(name_size, int(name_height / name_chars.length() / 1.4))
	var name_label := _hero_label(card, "HeroName", vertical_name, Rect2(8, 76, column - 8, name_height), name_size, INK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.tooltip_text = str(player.label)
	var identity_colors := {"lord": GOLD, "loyalist": JADE, "rebel": WARN, "spy": VisualTheme.SPECIAL, "team_a": GOLD, "team_b": WARN, "landlord": GOLD, "farmer": JADE}
	var identity_label := _hero_label(card, "Identity", str(IDENTITIES.get(player.identity_id, "未知")), Rect2(8, dimensions.y - 29, column - 8, 23), 14 if column < 48 else 16, identity_colors.get(str(player.identity_id), MUTED))
	identity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_render_identity_note(card, player, Rect2(6, dimensions.y - 30, column - 4, 25), identity_colors)
	var health_label := _hero_label(card, "Health", "%d/%d" % [player.health, player.max_health], Rect2(8, 33, column - 8, 23), 14 if column < 48 else 16, WARN if int(player.health) <= 1 else JADE)
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var extras: Array = []
	for zone in ["equipment", "judgment", "treasure"]:
		for face in player.get(zone, []): extras.append(_card_name(face))
	_render_public_card_rows(card, rows, Rect2(body_x, 32 + portrait_height + (8 if portrait_height > 0 else 0), body_width, body_height - portrait_height - (8 if portrait_height > 0 else 0)))
	card.get_node("Equipment").visible = true
	var states := {"CHAINED": "横置", "FLIPPED": "翻面", "DYING": "濒死", "JIU_BOOST_READY": "酒"}
	var flags: Array = []
	for flag in player.flags:
		if states.has(str(flag)): flags.append(states[str(flag)])
	var state_text := "阵亡" if not player.alive else " · ".join(flags) if not flags.is_empty() else "已选目标" if selected else "当前回合" if active else "无技能测试将"
	if runtime.has("fortune") and player.alive and not show_chunqiu_fortune:
		state_text = "气运 %d · 岛 %d%s" % [int(runtime.fortune), int(player.get("island_count", 0)), " · 命枷" if runtime.get("mingjia_locked", false) else ""]
	if runtime.has("boqing_slash_count") and player.alive:
		state_text = "拳剑 · 本回合用杀%d／5" % (int(runtime.boqing_slash_count) if int(runtime.boqing_slash_turn) == int(obs.get("turn", {}).get("turn_number", -2)) else 0)
	if runtime.has("jueji_used") and player.alive:
		state_text = "乎 %d · 绝计%s" % [int(player.get("hu_count", 0)), "已用" if runtime.jueji_used else "未用"]
	if runtime.has("quanjian_used") and player.alive:
		state_text = "魂压%d · 拳剑%s" % [int(runtime.get("hunya_remaining", 0)), "已用" if runtime.quanjian_used else "可用"]
	if show_shang and player.alive:
		state_text = "殇%d/13" % runtime.shang_count
	if skills.has("longzu") and player.alive:
		var longzu_text := "龙祖%s" % ("已用" if runtime.get("longzu_used", false) else "可用")
		state_text = state_text + " · " + longzu_text if show_shang else longzu_text
	if runtime.has("qibing_awakened") and player.alive:
		state_text = "枭%d · %s" % [int(player.get("ren_count", 0)), "觉醒" if runtime.qibing_awakened else "隐忍"]
		if int(runtime.wuxianfeng_remaining) > 0: state_text += " · 风%d" % int(runtime.wuxianfeng_remaining)
	if int(player.get("wind_count", 0)) > 0 and player.alive: state_text = "送友风 · 枭%d" % int(player.wind_count)
	if player.alive and runtime.has("energy") and (skills.has("xianling") or skills.has("fanghua")):
		state_text = "仙气%d/%d" % [runtime.energy, runtime.energy_max]
		if skills.has("xianling"):
			state_text += " · 仙灵%d" % int(runtime.xianling_level)
	if player.alive and runtime.has("mingge_level"):
		var mingge_level := int(runtime.mingge_level)
		if mingge_level < 3:
			state_text = "命歌%d级 · 蓄力%d/%d" % [mingge_level, int(runtime.get("xunji_charge", 0)), int(runtime.get("xunji_charge_max", 3))]
		else:
			state_text = "命歌 3级 · 命运"
	if player.alive and runtime.has("daoxin"):
		state_text = "道心 %d/99 · %s" % [runtime.daoxin, "龙人" if player.faction_id == "longren" else "天庭"]
	if player.alive and int(runtime.get("nu", 0)) > 0:
		state_text = "奴 ×%d  " % runtime.nu + state_text
	if not flags.is_empty() and player.alive:
		state_text = ("【" + " · ".join(flags) + "】 ") + state_text
	if _is_collateral_selection() and selected:
		state_text = "① 出杀者" if selected_target == seat else "② 被杀者"
	elif selected and state_text.is_empty():
		state_text = "【目标】"
	elif spear_target and state_text.is_empty():
		state_text = "【可指定】"
	card.modulate = Color(0.65, 0.65, 0.65, 1.0) if player.get("flags", []).has("FLIPPED") else Color(1.0, 1.0, 1.0, 1.0)
	_fixed_label(card, "SeatState", state_text, Rect2(body_x, dimensions.y - 26, body_width, 20), 11 if dimensions.x < 160 else 12, WARN if not player.alive or not flags.is_empty() else (VisualTheme.SEAT_SELECTED_BORDER if selected else (GOLD if active else MUTED)))
	var role_name: String = "龙队" if str(player.identity_id) == "team_a" else ("虎队" if str(player.identity_id) == "team_b" else str(IDENTITIES.get(player.identity_id, "身份未知")))
	card.tooltip_text = "%s\n%s\n体力 %d/%d · 手牌 %d\n%s\n%s" % [player.label, role_name, player.health, player.max_health, player.hand_count, " · ".join(extras), state_text]
	var marker: ColorRect = card.get_node_or_null("TurnMarker")
	if active and marker == null:
		marker = ColorRect.new()
		marker.name = "TurnMarker"
		marker.color = GOLD
		card.add_child(marker)
	if marker != null:
		marker.position = Vector2(14, 0)
		marker.size = Vector2(dimensions.x - 28, 3)
		marker.visible = active
	if use_skin: _refine_skinned_seat(card, player, dimensions, rows, selected, identity_colors, status_row_height)
	var tianming: Label = card.get_node_or_null("TianmingMark")
	if tianming_row_height > 0:
		var badge_rect := Rect2(body_x, dimensions.y - 28 - status_row_height, 64, tianming_row_height - 2)
		tianming = _fixed_label(card, "TianmingMark", "天命 ×%d" % tianming_count, badge_rect, 13, Color("f7e5b9"))
		if not tianming.has_theme_stylebox_override("normal"):
			var badge := _style(Color("365950"), Color("a8bd91"), 4)
			badge.content_margin_left = 4
			badge.content_margin_right = 4
			badge.content_margin_top = 0
			badge.content_margin_bottom = 0
			tianming.add_theme_stylebox_override("normal", badge)
		tianming.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tianming.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.tooltip_text += "\n" + tianming.text
	elif tianming != null:
		tianming.hide()
	var fortune: Label = card.get_node_or_null("ChunqiuFortune")
	if show_chunqiu_fortune:
		fortune = _fixed_label(card, "ChunqiuFortune", "气运 %d" % int(runtime.fortune), Rect2(body_x, dimensions.y - 28 - fortune_row_height, 62, fortune_row_height), 13, JADE)
		if not fortune.has_theme_stylebox_override("normal"):
			var badge := VisualTheme.surface(VisualTheme.RECESSED, Color(JADE, 0.35), 4)
			badge.content_margin_left = 4
			badge.content_margin_right = 4
			badge.content_margin_top = 1
			badge.content_margin_bottom = 1
			fortune.add_theme_stylebox_override("normal", badge)
		fortune.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fortune.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	elif fortune != null:
		fortune.hide()
	for child in card.get_children():
		if child is Control and child.name not in ["Equipment", "IdentityNote"]: child.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _refine_skinned_seat(card: Button, player: Dictionary, dimensions: Vector2, rows: Array, selected: bool, identity_colors: Dictionary, status_row_height: float) -> void:
	# Keep the original full-card art size, using slim edge labels and a low
	# equipment dock so the face and torso remain unobstructed.
	var rail := 36.0
	var header := 28.0
	var footer := 28.0
	var dock_height := mini(rows.size(), 2) * 22.0 + (4 if not rows.is_empty() else 0)
	var picture_rect := Rect2(rail + 4, header, dimensions.x - rail - 12, dimensions.y - header - footer - dock_height - status_row_height - 8)
	var skin: Control = card.get_node("HeroSkin")
	skin.position = Vector2(4, 4)
	skin.configure(model.fangfei_skin, dimensions - Vector2(8, 8))
	for state_name in ["normal", "hover", "pressed"]:
		var surface: StyleBoxFlat = card.get_theme_stylebox(state_name).duplicate()
		surface.set_border_width_all(2 if selected else 1)
		surface.shadow_size = 5 if selected else 3
		surface.shadow_color.a = 0.28 if selected else 0.10
		card.add_theme_stylebox_override(state_name, surface)
	var chrome: Control = card.get_node_or_null("SkinChrome")
	if chrome == null:
		chrome = Control.new()
		chrome.name = "SkinChrome"
		chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(chrome)
	chrome.show()
	_clear(chrome)
	for rect in [Rect2(8, header - 5, dimensions.x - 16, 1), Rect2(8, dimensions.y - footer, dimensions.x - 16, 1)]:
		var rule := ColorRect.new()
		rule.color = Color(VisualTheme.BORDER_SOFT, 0.35)
		rule.position = rect.position
		rule.size = rect.size
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chrome.add_child(rule)
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	_hero_label(card, "SeatLabel", "%d号 · %s" % [_seat_number(int(player.seat_id)), "你" if int(player.seat_id) == own_seat else "AI"], Rect2(9, 4, dimensions.x - 62, 20), 12, JADE if int(player.seat_id) == own_seat else INK)
	var count := _hero_label(card, "HandCount", "%d张" % int(player.hand_count), Rect2(dimensions.x - 49, 4, 40, 20), 12, MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hp := _hero_label(card, "Health", "%d/%d" % [player.health, player.max_health], Rect2(5, header + 1, rail - 9, 20), 12, WARN if int(player.health) <= 1 else JADE)
	hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var name := _hero_label(card, "HeroName", "\n".join(str(player.label).split("")), Rect2(6, header + 29, rail - 10, dimensions.y - header - footer - 37), 16 if dimensions.y >= 240 else 14, INK)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var identity := _hero_label(card, "Identity", str(IDENTITIES.get(player.identity_id, "未知")), Rect2(6, dimensions.y - footer + 4, 34, 20), 12, identity_colors.get(str(player.identity_id), MUTED))
	identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_render_identity_note(card, player, Rect2(5, dimensions.y - footer + 4, 34, 20), identity_colors)
	var state := ""
	var runtime: Dictionary = player.get("hero_runtime", {})
	if not player.alive: state = "阵亡"
	elif selected: state = "已选目标"
	elif player.get("flags", []).has("FLIPPED"): state = "翻面"
	elif player.get("flags", []).has("CHAINED"): state = "横置"
	elif int(runtime.get("zunya_round", 0)) == int(obs.get("round", 0)) and int(obs.get("round", 0)) > 0: state = "尊雅守护"
	elif int(obs.get("round", 0)) == 1: state = "清贵光环"
	else: state = "仙气%d/%d · 仙灵%s" % [int(runtime.get("energy", 0)), int(runtime.get("energy_max", 5)), "Ⅱ" if int(runtime.get("xianling_level", 1)) >= 2 else "Ⅰ"]
	if player.alive and int(runtime.get("nu", 0)) > 0: state = "奴 ×%d  " % runtime.nu + state
	if player.get("flags", []).has("FLIPPED") and not state.begins_with("【翻面】") and state != "翻面":
		state = "【翻面】 " + state
	card.modulate = Color(0.65, 0.65, 0.65, 1.0) if player.get("flags", []).has("FLIPPED") else Color(1.0, 1.0, 1.0, 1.0)
	var status := _fixed_label(card, "SeatState", state, Rect2(44, dimensions.y - footer + 4, dimensions.x - 52, 20), 11, WARN if not player.alive else GOLD if selected else MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.tooltip_text = state
	var equipment: ScrollContainer = card.get_node("Equipment")
	equipment.visible = not rows.is_empty()
	if not rows.is_empty():
		_refine_skin_equipment(card, Rect2(picture_rect.position.x, picture_rect.end.y + 4, picture_rect.size.x, dock_height))
	if card.has_node("ChainOverlay"):
		var chains: Control = card.get_node("ChainOverlay")
		chains.portrait_rect = Rect2(picture_rect.position.x, picture_rect.end.y - 4, picture_rect.size.x, 8)
		chains.queue_redraw()

func _refine_skin_equipment(card: Button, rect: Rect2) -> void:
	var scroll: ScrollContainer = card.get_node("Equipment")
	scroll.position = rect.position
	scroll.size = rect.size
	var list: VBoxContainer = scroll.get_node("Rows")
	list.add_theme_constant_override("separation", 2)
	for panel in list.get_children():
		if not panel is PanelContainer: continue
		var surface := _style(VisualTheme.RECESSED, VisualTheme.BORDER_SOFT, 3)
		surface.content_margin_left = 5
		surface.content_margin_right = 4
		surface.content_margin_top = 0
		surface.content_margin_bottom = 0
		panel.add_theme_stylebox_override("panel", surface)
		var label: Label = panel.get_node("Name")
		label.add_theme_font_size_override("font_size", 11)
		label.custom_minimum_size.y = 20
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true

func _render_identity_note(card: Button, player: Dictionary, rect: Rect2, colors: Dictionary) -> void:
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	var seat := int(player.seat_id)
	var unknown := seat != own_seat and str(player.identity_id) == ""
	card.get_node("Identity").visible = not unknown
	var button: MenuButton = card.get_node_or_null("IdentityNote")
	if not unknown:
		if button != null:
			button.get_popup().hide()
			button.hide()
		return
	if button == null:
		button = MenuButton.new()
		button.name = "IdentityNote"
		button.flat = false
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.switch_on_hover = false
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 12)
		var popup := button.get_popup()
		popup.add_item("清除标记", 0)
		popup.add_item("暂定忠臣", 1)
		popup.add_item("暂定反贼", 2)
		popup.add_item("暂定内奸", 3)
		popup.id_pressed.connect(func(id: int):
			if id >= 0 and id < UIModel.IDENTITY_NOTES.size() and model.set_identity_note(seat, UIModel.IDENTITY_NOTES[id]):
				_refresh(true))
		card.add_child(button)
	var identity: String = model.identity_notes.get(seat, "")
	button.text = {"loyalist": "忠?", "rebel": "反?", "spy": "内?"}.get(identity, "标记")
	button.tooltip_text = "点击暂定身份：忠臣 / 反贼 / 内奸，可随时清除。" if identity == "" else "暂定身份：%s（个人判断）\n点击修改或清除标记。" % IDENTITIES.get(identity, "")
	var color: Color = colors.get(identity, MUTED)
	for state in ["normal", "hover", "pressed"]:
		var style := _style(VisualTheme.RAISED if state == "normal" else VisualTheme.HOVER, color, 4)
		style.content_margin_left = 2
		style.content_margin_right = 2
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, color)
	button.position = rect.position
	button.size = rect.size
	button.show()

func _public_card_rows(player: Dictionary) -> Array:
	var rows: Array = []
	for slot in [CardEnums.EquipSlot.WEAPON, CardEnums.EquipSlot.ARMOR, CardEnums.EquipSlot.MOUNT_PLUS, CardEnums.EquipSlot.MOUNT_MINUS]:
		for face in player.get("equipment", []):
			var definition: RefCounted = model.runner.session.catalog.definition(StringName(str(face.definition_id)))
			if definition != null and definition.equip_slot == slot:
				var categories := {CardEnums.EquipSlot.WEAPON: "武器", CardEnums.EquipSlot.ARMOR: "防具", CardEnums.EquipSlot.MOUNT_PLUS: "+1马", CardEnums.EquipSlot.MOUNT_MINUS: "−1马"}
				rows.append({"name": _card_name(face), "category": categories[slot], "color": GOLD if slot == CardEnums.EquipSlot.WEAPON else JADE, "face": face})
	for zone in ["treasure", "judgment"]:
		for face in player.get(zone, []):
			rows.append({"name": _card_name(face), "category": "宝物" if zone == "treasure" else "判定", "color": VisualTheme.SPECIAL if zone == "treasure" else WARN, "face": face})
	return rows

func _render_public_card_rows(card: Button, rows: Array, rect: Rect2) -> void:
	var scroll: ScrollContainer = card.get_node_or_null("Equipment")
	if scroll == null:
		scroll = ScrollContainer.new()
		scroll.name = "Equipment"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_child(scroll)
	var key := str([rows, card.get_meta("skin_layout", false)])
	var previous_scroll: int = scroll.scroll_vertical
	if scroll.get_meta("rows_key", "") != key or scroll.get_child_count() == 0:
		scroll.set_meta("rows_key", key)
		_clear(scroll)
		var list := VBoxContainer.new()
		list.name = "Rows"
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 3)
		scroll.add_child(list)
		if rows.is_empty():
			var empty := _label(list, "未装备", 12, MUTED)
			empty.name = "Empty"
			empty.mouse_filter = Control.MOUSE_FILTER_PASS
		else:
			for index in range(rows.size()):
				var row: Dictionary = rows[index]
				var panel := PanelContainer.new()
				panel.name = "PublicCard%d" % index
				panel.mouse_filter = Control.MOUSE_FILTER_PASS
				var surface := _style(VisualTheme.RECESSED, Color(row.color, 0.42), 4)
				surface.border_width_left = 3
				surface.content_margin_left = 5
				surface.content_margin_right = 4
				surface.content_margin_top = 1
				surface.content_margin_bottom = 1
				panel.add_theme_stylebox_override("panel", surface)
				list.add_child(panel)
				var label := _label(panel, row.name, 14, row.color)
				label.name = "Name"
				label.add_theme_font_override("font", _hero_font)
				label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
				label.mouse_filter = Control.MOUSE_FILTER_PASS
				label.tooltip_text = str(row.category) + " · " + str(row.name)
				panel.tooltip_text = label.tooltip_text
	scroll.position = rect.position
	scroll.size = rect.size
	scroll.set_deferred("scroll_vertical", previous_scroll)
	scroll.tooltip_text = "公开装备、宝物与判定牌；可滚动查看"

func _render_skill_strip() -> void:
	var request: Dictionary = obs.get("pending_request", {})
	var key := str([request.get("actions", []), request.get("candidates_visible", false), request.get("context", {}), draft, obs.get("players", []), obs.get("round", 0), model.autoplay, size])
	var strip: VBoxContainer = own_root.get_node_or_null("SkillStrip")
	if strip == null:
		strip = VBoxContainer.new()
		strip.name = "SkillStrip"
		own_root.add_child(strip)
	elif strip.get_meta("visual_key", "") == key: return
	strip.set_meta("visual_key", key)
	_clear(strip)
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	var own_player := _match_player(own_seat)
	if own_player.get("hero_id") == "honglian_mozun":
		_render_honglian_strip(strip, own_player, request)
		return
	var xianling_level := 1
	var own_runtime: Dictionary = own_player.get("hero_runtime", {})
	if own_runtime.has("daoxin"):
		_label(strip, "道心 %d/99" % own_runtime.daoxin, 15, GOLD)
		var wu := preload("res://src/rules/skills/wushuai_rules.gd")
		for threshold in wu.THRESHOLDS:
			if threshold > own_runtime.daoxin:
				_label(strip, "%d 解锁%s" % [threshold, wu.LABELS[wu.THRESHOLDS[threshold]]], 13, JADE)
				break
		if own_runtime.get("skills", []).has("longxing"):
			_label(strip, "♥ 火攻  ♦ 火杀", 13, JADE)
		if own_runtime.get("jimo_active", false): _label(strip, "赍殁 · 最后一回合", 13, WARN)
	if own_runtime.has("mingge_level"):
		var mingge_level := int(own_runtime.mingge_level)
		_label(strip, "命歌 %d级" % mingge_level, 13, JADE)
		if mingge_level < 3:
			_label(strip, "蓄力 %d/%d" % [int(own_runtime.get("xunji_charge", 0)), int(own_runtime.get("xunji_charge_max", 3))], 13, JADE)
	var own_skills: Array = own_runtime.get("skills", [])
	if own_runtime.has("energy") and (own_skills.has("xianling") or own_skills.has("fanghua")):
		xianling_level = int(own_runtime.xianling_level)
		var resources := "仙气 %d/%d" % [own_runtime.energy, own_runtime.energy_max]
		if own_skills.has("xianling"):
			resources += " · 仙灵%s级" % ("二" if xianling_level >= 2 else "一")
		_label(strip, resources, 13, JADE)
	for player in obs.get("players", []):
		if int(player.seat_id) == own_seat and player.get("hero_runtime", {}).has("qibing_awakened"):
			_label(strip, "枭 %d · 起兵%s" % [player.get("ren_count", 0), "已觉醒" if player.hero_runtime.qibing_awakened else "未觉醒"], 13, JADE)
			_label(strip, "无限风 %s" % ("剩余%d回合" % int(player.hero_runtime.wuxianfeng_remaining) if int(player.hero_runtime.wuxianfeng_remaining) > 0 else "已用" if player.hero_runtime.wuxianfeng_used else "未用"), 13, JADE)
		if int(player.seat_id) == own_seat and player.get("hero_runtime", {}).get("skills", []).has("qizong"):
			_label(strip, "殇 %d/13 · 三气归来%s" % [player.hero_runtime.shang_count, "本轮失效" if int(player.hero_runtime.sanqi_disabled_round) == int(obs.get("round", 0)) else "可用"], 13, JADE)
		if int(player.seat_id) == own_seat and player.get("hero_runtime", {}).has("jueji_used"):
			_label(strip, "乎 %d · 绝计%s" % [int(player.get("hu_count", 0)), "已用" if player.hero_runtime.jueji_used else "未用"], 13, JADE)
	var borrowed_shilian: bool = own_player.get("hero_runtime", {}).get("contract_skill_id") == "shilian"
	if borrowed_shilian:
		_label(strip, "岛 %d" % int(own_player.get("island_count", 0)), 13, JADE)
	strip.position = Vector2(-144, 44 if size.x < 1320 or size.y < 860 else 6)
	strip.size.x = 136
	# Only real legal candidates may create a usable button. No invented skill actions.
	var found := _add_vision_slash_button(strip, request, 136)
	if request.get("candidates_visible", false) and not model.autoplay:
		for action in request.get("actions", []):
			if not action.has("skill_id") or action.skill_id == "qiangyi": continue
			var value: Dictionary = action.duplicate(true)
			var skill_button := _button(strip, str(action.get("skill_label", action.skill_id)), func(): _choose_action(value), Vector2(136, 38))
			if action.skill_id in ["qihai", "huang", "jueji"]:
				skill_button.name = "Skill_" + str(action.skill_id)
				skill_button.tooltip_text = _qihai_skill_hint(str(action.skill_id))
			skill_button.add_theme_font_size_override("font_size", 14)
			if action.skill_id == "xianling":
				skill_button.custom_minimum_size.y = 48
				if xianling_level < 2:
					skill_button.tooltip_text = "一级仙灵：视为使用对应锦囊，没有结束阶段追加摸牌。芳华出现四种花色才会升级至二级。"
				elif action.name == "xianling_1":
					skill_button.tooltip_text = "二级仙灵：无中生有效果不变，没有结束阶段追加摸牌。"
				else:
					skill_button.tooltip_text = "二级仙灵：本次桃园实际回复的体力，或本次五谷实际获得的牌，都会计入你自己的结束阶段追加摸牌。"
			found = true
	if borrowed_shilian:
		var reason := str(request.get("context", {}).get("reason", ""))
		_add_shilian_button(strip, own_player, reason, 136)
		found = true
	# Keep all three active skills visible, with unavailable actions disabled.
	for player in obs.get("players", []):
		if int(player.seat_id) != own_seat or not player.get("hero_runtime", {}).has("jueji_used"): continue
		for id in ["qihai", "huang", "jueji"]:
			if strip.get_node_or_null("Skill_" + id) != null: continue
			var label: String = {"qihai": "气海", "huang": "乎昂", "jueji": "绝计 · 已用" if player.hero_runtime.jueji_used else "绝计 · 限定"}[id]
			var button := _button(strip, label, func(): pass, Vector2(136, 38))
			button.name = "Skill_" + id
			button.disabled = true
			button.tooltip_text = _qihai_skill_hint(id)
			found = true
		for id in ["qihai", "huang", "jueji"]:
			strip.move_child(strip.get_node("Skill_" + id), strip.get_child_count() - 1)
	if not found and not own_runtime.has("mingge_level") and not own_runtime.has("daoxin"):
		_label(strip, UI.text("no_skill"), 12, MUTED)

func _add_vision_slash_button(strip: VBoxContainer, request: Dictionary, width: float) -> bool:
	if not _choices_visible(): return false
	for action in request.get("actions", []):
		if action.get("name", "") != "use_vision_slash": continue
		var button := _button(strip, "丈八蛇矛", _begin_vision_slash, Vector2(width, 38))
		button.name = "VisionSlash"
		button.tooltip_text = "选择两张手牌、指定一名目标，再点「确定出杀」。"
		return true
	return false

func _render_honglian_strip(strip: VBoxContainer, player: Dictionary, request: Dictionary) -> void:
	strip.position = Vector2(-150, 8 if size.y >= 860 else 34)
	strip.size.x = 142
	hand_root.size.x = minf(size.x - 400, own_root.position.x + strip.position.x - hand_root.position.x - 12)
	strip.add_theme_constant_override("separation", 5)
	var runtime: Dictionary = player.hero_runtime
	_label(strip, "气运 %d · 岛 %d" % [int(runtime.fortune), int(player.get("island_count", 0))], 13, JADE)
	var record: Dictionary = runtime.get("huiwu_record", {})
	_label(strip, "未记录" if record.is_empty() else "记录 %d牌 / %d体力" % [int(record.hand), int(record.health)], 12, MUTED)
	_add_vision_slash_button(strip, request, 142)
	var actions: Array = request.get("actions", []) if request.get("candidates_visible", false) and not model.autoplay else []
	var contract_id: String = runtime.get("contract_skill_id", "")
	var contract_actions := actions.filter(func(action: Dictionary): return action.get("skill_id", "") == contract_id) if contract_id != "" else []
	var compact_skills := contract_actions.size() > 1 or (mobile_layout and not contract_actions.is_empty())
	var reason := str(request.get("context", {}).get("reason", ""))
	for id in ["huiwu", "shilian", "zhouli", "guangyin"]:
		if id == "shilian":
			if not compact_skills or (reason in ["honglian_shilian", "honglian_islands"] and _choices_visible()):
				_add_shilian_button(strip, player, reason, 142)
			continue
		var title: String = {"huiwu": "悔悟", "zhouli": "宙离", "guangyin": "光阴"}[id]
		var legal: Dictionary = {}
		for action in actions:
			if action.get("name", "") == id: legal = action
		if compact_skills and legal.is_empty(): continue
		if not runtime.get("skills", []).has(id): title += " · 未觉醒"
		elif id == "zhouli": title += " · 弃岛"
		elif id == "guangyin": title += " · 额外回合"
		else: title += " · 记录/恢复"
		var value := legal.duplicate(true)
		var button := _button(strip, title, func(): _choose_action(value), Vector2(142, 34))
		button.name = "Skill_" + id
		button.add_theme_font_size_override("font_size", 13)
		button.disabled = legal.is_empty() or not player.alive
		button.tooltip_text = {"huiwu": "觉醒后，仅自己的出牌阶段可记录或恢复手牌数量与体力。", "zhouli": "觉醒后弃置任意张岛，摸两倍牌，再可指定一个角色并声明牌名，影响其同阵营角色。", "guangyin": "前有古人与后有来者每段各限一次。按主公起算的固定座次判断前后。额外回合结束后返回你的出牌阶段。"}[id]
	for action in contract_actions:
		var value: Dictionary = action.duplicate(true)
		var title := str(value.get("skill_label", contract_id))
		var button := _button(strip, title.get_slice("\n", 0), func(): _choose_action(value), Vector2(142, 38))
		button.name = "Skill_" + str(value.name)
		button.add_theme_font_size_override("font_size", 13)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var hint := _qihai_skill_hint(contract_id)
		button.tooltip_text = hint if not hint.is_empty() else title

func _add_shilian_button(strip: VBoxContainer, player: Dictionary, reason: String, width: float) -> void:
	var awakened: bool = player.hero_runtime.shilian_awakened
	var choosing_islands := reason == "honglian_islands"
	var title := "石莲 · 已失效" if awakened else "石莲 · 扣岛" if choosing_islands else "石莲 · 判定"
	var button := _button(strip, title, func():
		if choosing_islands: _submit_ui({"card_ids": draft.get("card_ids", []).duplicate()})
		else: _submit_ui({"option": "开始石莲判定"}), Vector2(width, 34))
	button.name = "Skill_shilian"
	button.add_theme_font_size_override("font_size", 13)
	var can_submit: bool = not draft.get("card_ids", []).is_empty() if choosing_islands else reason == "honglian_shilian"
	button.disabled = awakened or not player.alive or not _choices_visible() or not can_submit
	button.tooltip_text = "前九轮准备阶段可连续判定，获得每张判定牌，第三张红色牌（红桃或方块）后立即停止。出牌阶段结束可扣红色手牌为岛。"

func _qihai_skill_hint(id: String) -> String:
	return {
		"qihai": "弃置等于存活人数的手牌，对所有其他角色使用无距离限制、无视防具的杀；可分别清空未受伤角色的手牌和装备。",
		"huang": "弃置与乎等量的手牌，选择一名其他角色使用无距离限制、无视防具且强制命中的杀；可再弃等量手牌增加等量伤害。乎不消耗。",
		"jueji": "限定技。弃置全部乎，对所有其他角色造成向上取整的 y/(z+1) 点伤害，然后自己强制阵亡。"
	}.get(id, "")

func _render_hand() -> void:
	var topology := str([obs.get("own_hand", []), size, hand_root.size])
	if topology == _hand_topology_key and is_instance_valid(hand_scroll):
		for button in hand_scroll.get_child(0).get_children():
			_update_hand_card(button, int(button.get_meta("card_id")))
		hand_root.get_node("HandHint").text = _hand_action_hint()
		return
	_hand_topology_key = topology
	var previous_scroll: int = hand_scroll.scroll_horizontal if is_instance_valid(hand_scroll) else 0
	_clear(hand_root)
	_add_ui_ornament(hand_root, "hand_dock", GOLD)
	_label(hand_root, "你的手牌 · %d" % obs.get("own_hand", []).size(), 17, JADE).position = Vector2(18, 9)
	var hand_hint := _hand_action_hint()
	var hint := _label(hand_root, hand_hint, 13, MUTED)
	hint.name = "HandHint"
	hint.position = Vector2(170, 13)
	hand_scroll = ScrollContainer.new()
	hand_scroll.position = Vector2(16, 43)
	hand_scroll.size = Vector2(hand_root.size.x - 32, 157)
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_root.add_child(hand_scroll)
	var row := HBoxContainer.new()
	var narrow: bool = size.x < 1320 and obs.get("own_hand", []).size() >= 6
	row.add_theme_constant_override("separation", 8 if narrow else 12)
	hand_scroll.add_child(row)
	for face in obs.get("own_hand", []):
		var card_id := int(face.card_id)
		var selected: bool = selected_card == card_id or draft.get("card_ids", []).has(card_id)
		var width: float = 104 if narrow else 112
		# Retain the card's semantic button text for keyboard/accessibility and existing control clients.
		var button := _button(row, _card_text(card_id).replace(" ", "\n\n"), func(): _card_clicked(card_id), Vector2(width, 148))
		button.set_meta("card_id", card_id)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color(0, 0, 0, 0))
		button.disabled = not _card_allowed(card_id)
		_hand_card_styles(button, button.disabled, selected)
		var ink := VisualTheme.CARD_RED if int(face.suit) in [1, 3] else VisualTheme.CARD_INK
		_add_card_ornament(button, Vector2(width, 148), face)
		var card_tint := BattleEffects.tint_for(BattleEffects.style_for(card_rules.get(str(face.get("definition_id", "")), {})))
		_attach_3d_interaction(button, card_tint)
		var suits := ["♠", "♥", "♣", "♦"]
		var ranks := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
		_fixed_label(button, "SuitRank", "专属牌" if int(face.suit) < 0 else "%s %s" % [suits[int(face.suit)], ranks[int(face.rank)]], Rect2(12, 9, width - 24, 28), 20, ink)
		var card_name := _card_name(face)
		var title := _fixed_label(button, "CardName", card_name, Rect2(10, 49, width - 20, 60), 26 if card_name.length() <= 2 else 20 if card_name.length() <= 4 else 18, ink)
		title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var note := _fixed_label(button, "CardState", _hand_card_state(card_id, button.disabled, selected), Rect2(12, 120, width - 24, 20), 13, VisualTheme.CARD_GREEN if selected else VisualTheme.CARD_MUTED)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = _hand_card_tooltip(card_id, button.disabled)
		button.set_meta("visual_state", [button.disabled, selected, note.text, button.tooltip_text])
	hand_scroll.set_deferred("scroll_horizontal", previous_scroll)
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

func _hand_action_hint() -> String:
	if obs.get("pending_request", {}).get("context", {}).get("reason", "") == "qinbaisheng_hunya": return "魂压：选任意张手牌 → 确认弃牌"
	var request: Dictionary = obs.get("pending_request", {})
	if obs.get("victory", {}).get("finished", false): return "本局结束，可返回大厅再开一局。"
	if _is_target_pick(request) and _choices_visible(): return "点击目标的一张牌，立即结算。"
	if _is_nullify(request):
		return "是 → 选择无懈可击 → 确认使用" if not _nullify_selecting(request) else "已选择 %d 张无懈可击，可确认使用。" % draft.get("card_ids", []).size()
	if _is_vision_slash_selection():
		var count: int = draft.card_ids.size()
		if count < 2: return "丈八蛇矛：选择两张手牌（%d/2）。" % count
		if selected_target < 0: return "丈八蛇矛：请选择一名目标。"
		return "丈八蛇矛：点击「确定出杀」。"
	if request.get("context", {}).get("reason", "") == "discard_phase": return _request_hint(request)
	if str(request.get("context", {}).get("reason", "")).begins_with("landlord_"): return _request_hint(request)
	if _is_chain_selection() or _is_collateral_selection(): return _request_hint(request)
	if _choices_visible() and not _result_holding() and request.get("kind_token") == "CHOOSE_ACTION":
		for face in obs.get("own_hand", []):
			var reason := _slash_unavailable_reason(int(face.card_id))
			if reason == "无攻击目标": return "杀：当前无攻击目标，请检查攻击范围、坐骑和距离技能。"
	return "选牌 → 选目标 → 确认" if _choices_visible() and not _result_holding() else UI.text("waiting")

func _slash_unavailable_reason(card_id: int) -> String:
	if _is_vision_slash_selection(): return ""
	if faces.get(card_id, {}).get("definition_id", "") not in ["sha", "huosha", "leisha"]: return ""
	var request: Dictionary = obs.get("pending_request", {})
	if not _choices_visible() or _result_holding() or request.get("kind_token") != "CHOOSE_ACTION" or _card_allowed(card_id): return ""
	var context: Dictionary = request.get("context", {})
	if not context.has("slash_limit") or not context.has("slash_used_this_turn"): return ""
	return "次数已用尽" if int(context.slash_used_this_turn) >= int(context.slash_limit) else "无攻击目标"

func _hand_card_state(card_id: int, disabled: bool, selected: bool) -> String:
	var face: Dictionary = faces.get(card_id, {})
	if face.get("longting_marked", false): return "龙庭 · 失效"
	if selected: return "✓ 已选择"
	if face.get("converted", false) and face.definition_id == "jiu": return "异志 · 不计限"
	if not disabled: return "可选择"
	var reason := _slash_unavailable_reason(card_id)
	return reason if reason != "" else "待时机"

func _hand_card_tooltip(card_id: int, disabled: bool) -> String:
	var value := _card_text(card_id) + "\n" + _card_help(faces.get(card_id, {}))
	var face: Dictionary = faces.get(card_id, {})
	if face.get("longting_marked", false): value += "\n龙庭标记，本回合使用或打出此牌会失效。"
	if face.get("converted", false) and face.definition_id == "jiu": value += "\n异志获得的梅花牌，视为酒，不计入手牌上限。"
	if not disabled: return value
	var reason := _slash_unavailable_reason(card_id)
	if reason == "无攻击目标":
		return value + "\n当前没有合法的杀目标，请检查攻击范围、对方防御马及距离技能（如气墙）。"
	if reason == "次数已用尽":
		var context: Dictionary = obs.get("pending_request", {}).get("context", {})
		return value + "\n本回合已使用%d次杀，上限为%d次。" % [int(context.slash_used_this_turn), int(context.slash_limit)]
	return value

func _update_hand_card(button: Button, card_id: int) -> void:
	var disabled := not _card_allowed(card_id)
	var selected: bool = selected_card == card_id or draft.get("card_ids", []).has(card_id)
	var note := _hand_card_state(card_id, disabled, selected)
	var tooltip := _hand_card_tooltip(card_id, disabled)
	var state := [disabled, selected, note, tooltip]
	if button.get_meta("visual_state", []) == state: return
	button.set_meta("visual_state", state)
	button.disabled = disabled
	_hand_card_styles(button, disabled, selected)
	if selected:
		var fx: Control = button.get_node_or_null("Interactive3DFX")
		if fx != null and fx.has_method("trigger_glint_sweep"):
			fx.trigger_glint_sweep(3.2, 0.80)
	button.get_node("CardState").text = note
	button.tooltip_text = tooltip
	button.get_node("CardState").add_theme_color_override("font_color", VisualTheme.CARD_GREEN if selected else VisualTheme.CARD_MUTED)

func _hand_card_styles(button: Button, disabled: bool, selected: bool) -> void:
	var paper := VisualTheme.CARD_DISABLED if disabled else VisualTheme.CARD_SELECTED if selected else VisualTheme.CARD
	for state in ["normal", "hover", "pressed", "disabled"]:
		var edge := VisualTheme.CARD_GREEN if selected else VisualTheme.CARD_DISABLED_BORDER if disabled else JADE if state == "hover" else VisualTheme.CARD_BORDER
		var surface := _hero_surface(paper, edge, selected)
		surface.set_border_width_all(4 if selected else 1)
		if selected:
			surface.shadow_color = Color(VisualTheme.JADE, 0.18)
			surface.shadow_size = 7
		button.add_theme_stylebox_override(state, surface)
	var focus := _style(Color(0, 0, 0, 0), VisualTheme.CARD_GREEN if selected else GOLD, 9)
	focus.set_border_width_all(3 if selected else 1)
	button.add_theme_stylebox_override("focus", focus)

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
	var request: Dictionary = obs.get("pending_request", {})
	var choosing_xunji: bool = request.get("context", {}).get("reason", "") == "xunji"
	var single_xunji_option: bool = choosing_xunji and request.get("options", []).size() == 1
	if single_xunji_option:
		draft["option"] = request.options[0]
	var key := str([request, draft, selected_card, selected_target, model.autoplay, _result_holding(), obs.get("victory", {}), size])
	if key == _side_visual_key and action_root.get_child_count() > 0: return
	_side_visual_key = key
	_clear(side_root)
	settings_root = null
	choices_root = VBoxContainer.new()
	choices_root.position = Vector2(12, 9)
	var content_width: float = side_root.size.x - 24
	choices_root.size = Vector2(content_width, 164)
	side_root.add_child(choices_root)
	var choosing_zhouli_name: bool = request.get("context", {}).get("reason", "") == "honglian_zhouli_name"
	var waiting: bool = _choices_visible() and not choosing_zhouli_name and not _is_target_pick(request) and not _is_baguazhen(request) and not _result_holding()
	var nullifying := _is_nullify(request)
	var choosing_action: bool = request.get("kind_token", "") == "CHOOSE_ACTION"
	side_root.visible = waiting and not nullifying and not choosing_action and request.get("context", {}).get("private_faces", []).is_empty() and not request.get("context", {}).has("private_view")
	choice_scroll = null
	if side_root.visible:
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
		if request.get("context", {}).get("reason", "") == "harvest_choose":
			_label(choices, "点击五谷丰登界面中的牌", 13, INK)
		else: _build_choices(choices, request)
		for child in choices.get_children():
			if child is Button: child.custom_minimum_size.x = content_width - 12
	var confirm_title := "确认弃牌" if request.get("context", {}).get("reason", "") == "discard_phase" else UI.text("play") if request.get("kind_token") == "CHOOSE_ACTION" else UI.text("respond")
	if request.get("kind_token", "") in ["CHOOSE_OPTION", "CONFIRM_SKILL", "JUDGMENT_CHOICE"]: confirm_title = "确认选择"
	if request.get("context", {}).get("reason", "") == "qinbaisheng_hunya": confirm_title = "确认弃牌"
	if request.get("context", {}).get("reason", "") == "qinbaisheng_quanjian": confirm_title = "发动拳剑"
	var wu_reason: String = request.get("context", {}).get("reason", "")
	if wu_reason in ["qihai_cost", "qihai_huang_cost"]: confirm_title = "确认弃牌"
	if wu_reason == "qihai_huang_target": confirm_title = "选定乎昂目标"
	if wu_reason == "qihai_huang_boost": confirm_title = "弃牌并增伤"
	if wu_reason in ["qihai_clear", "qihai_jueji"]: confirm_title = "确认选择"
	if wu_reason == "boqing_jiandun": confirm_title = "发动剑遁"
	if wu_reason == "boqing_draw_offer": confirm_title = "确认选择"
	if wu_reason == "wuyong_wuxianfeng_discard": confirm_title = "确认弃牌"
	if wu_reason == "wuyong_tiewan_forced": confirm_title = "确认替打"
	if wu_reason == "wuyong_tiewan_return": confirm_title = "确认归还"
	if wu_reason == "wuyong_yinren_cards": confirm_title = "扣置所选杀"
	if wu_reason == "wuyong_songyoufeng_cards": confirm_title = "转移所选枭"
	if wu_reason == "landlord_bahu_cost": confirm_title = "选择判定牌"
	if wu_reason == "landlord_bahu_judgment": confirm_title = "发动飞扬"
	if wu_reason == "landlord_qiangyi_target": confirm_title = "暗取手牌"
	if wu_reason == "landlord_qiangyi_return": confirm_title = "确认归还"
	if choosing_action and draft.get("action_kind", "") == "qiangyi": confirm_title = "发动强易"
	if _is_vision_slash_selection(): confirm_title = "确定出杀"
	var confirm: Button = action_root.get_node_or_null("Confirm")
	if confirm == null:
		confirm = _button(action_root, confirm_title, func(): _submit_ui(_payload()), Vector2(170, 44))
		confirm.name = "Confirm"
		confirm.add_theme_stylebox_override("normal", _hero_surface(VisualTheme.GOLD_SURFACE, GOLD))
		confirm.add_theme_color_override("font_color", VisualTheme.GOLD_EDGE)
	confirm.text = confirm_title
	confirm.disabled = not waiting or not _draft_ready() or nullifying and not _nullify_selecting(request)
	var pass_title := UI.text("end_phase") if request.get("kind_token") == "CHOOSE_ACTION" else UI.text("pass")
	if wu_reason in ["qihai_cost", "qihai_huang_target", "qihai_huang_cost", "qihai_jueji"]: pass_title = "取消发动"
	if wu_reason == "qihai_huang_boost": pass_title = "不额外增伤"
	if wu_reason == "qihai_clear": pass_title = "保留其手牌装备"
	if request.get("context", {}).get("reason", "") == "qinbaisheng_hunya": pass_title = "不发动魂压"
	if request.get("context", {}).get("reason", "") == "qinbaisheng_quanjian": pass_title = "放弃拳剑"
	if wu_reason == "boqing_jiandun": pass_title = "放弃剑遁"
	if wu_reason == "boqing_draw_offer": pass_title = "放弃摸牌"
	if wu_reason == "landlord_bahu_cost": pass_title = "放弃飞扬"
	if wu_reason == "landlord_qiangyi_target": pass_title = "取消强易"
	var pass_button: Button = action_root.get_node_or_null("Pass")
	if pass_button == null:
		pass_button = _button(action_root, pass_title, func(): _submit_ui(_pass_payload(obs.get("pending_request", {}))), Vector2(190, 44))
		pass_button.name = "Pass"
	pass_button.text = pass_title
	pass_button.disabled = not waiting or not _can_pass(request)
	pass_button.visible = wu_reason != "wuyong_tiewan_forced" and not choosing_xunji
	var cancel: Button = action_root.get_node_or_null("Cancel")
	if cancel == null:
		cancel = _button(action_root, UI.text("cancel"), func(): _clear_draft(); _refresh(true), Vector2(130, 44))
		cancel.name = "Cancel"
	cancel.disabled = draft.is_empty() and selected_card < 0 and selected_target < 0
	cancel.visible = wu_reason != "wuyong_tiewan_forced" and not single_xunji_option
	var compact: bool = size.x < 1320 or size.y < 860
	confirm.custom_minimum_size.x = 130 if compact else 170
	pass_button.custom_minimum_size.x = 140 if compact else 190
	cancel.custom_minimum_size.x = 110 if compact else 130
	var recast: Button = action_root.get_node_or_null("Recast")
	var recast_action := _selected_recast_action()
	if recast == null:
		recast = _button(action_root, "重铸", func():
			var action := _selected_recast_action()
			if not action.is_empty(): _choose_action(action), Vector2(96, 44))
		recast.name = "Recast"
		recast.tooltip_text = "弃置所选牌并摸一张牌；选择后点击确认。"
	recast.visible = waiting and not recast_action.is_empty()
	recast.disabled = not recast.visible
	var qiangyi: Button = action_root.get_node_or_null("Skill_qiangyi")
	var qiangyi_actions: Array = request.get("actions", []).filter(func(action: Dictionary) -> bool:
		return action.get("name", "") == "qiangyi")
	if qiangyi == null and not qiangyi_actions.is_empty():
		qiangyi = _button(action_root, "强易 · 锁定", func():
			for action in obs.get("pending_request", {}).get("actions", []):
				if action.get("name", "") == "qiangyi":
					_choose_action(action)
					return, Vector2(118, 44))
		qiangyi.name = "Skill_qiangyi"
		qiangyi.tooltip_text = LANDLORD_SKILLS["强易"]
	if qiangyi != null: qiangyi.visible = waiting and not qiangyi_actions.is_empty()

func _can_pass(request: Dictionary) -> bool:
	if request.get("context", {}).get("reason", "") == "landlord_qiangyi_target":
		return request.get("candidates_visible", false) and request.get("can_pass", false)
	return super._can_pass(request)

func _selected_recast_action() -> Dictionary:
	if obs.get("pending_request", {}).get("kind_token", "") != "CHOOSE_ACTION": return {}
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") == "recast" and int(action.get("card_id", -1)) == selected_card: return action
	return {}

func _draft_ready() -> bool:
	if _is_vision_slash_selection():
		return _vision_slash_targets().has(selected_target)
	var request: Dictionary = obs.get("pending_request", {})
	if request.get("kind_token", "") == "CHOOSE_TARGETS":
		var targets: Array = draft.get("targets", [])
		return targets.size() >= int(request.get("min_targets", 0)) and targets.size() <= int(request.get("max_targets", 0)) and targets.all(func(seat: int): return request.get("target_candidates", []).has(seat))
	if request.get("kind_token", "") == "CHOOSE_CARDS":
		var ids: Array = draft.get("card_ids", [])
		if ids.size() < int(request.get("min_count", 0)): return false
		if int(request.get("max_count", -1)) >= 0 and ids.size() > int(request.max_count): return false
		for id in ids:
			if not request.get("card_candidates", []).has(id): return false
		return not draft.is_empty() or int(request.get("min_count", 0)) == 0
	return not draft.is_empty()

func _is_vision_slash_selection() -> bool:
	return draft.get("action_kind", "") == "use_vision_slash"

func _vision_slash_targets() -> Array:
	var targets: Array = []
	if not _is_vision_slash_selection() or draft.card_ids.size() != 2 or not _choices_visible() or _result_holding():
		return targets
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") == "use_vision_slash":
			targets.append(int(action.targets[0]))
	return targets

func _begin_vision_slash() -> void:
	if not _choices_visible() or _result_holding() or _is_vision_slash_selection(): return
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") != "use_vision_slash": continue
		_clear_draft()
		_close_seat_menu()
		draft = {
			"action_kind": "use_vision_slash",
			"option": F2Enums.VISION_SLASH_CONFIRM_CARDS,
			"card_ids": [],
			"targets": [],
		}
		_refresh(true)
		return

func _card_clicked(card_id: int) -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if _is_vision_slash_selection():
		if not _card_allowed(card_id): return
		var cards: Array = draft.card_ids
		if cards.has(card_id):
			cards.erase(card_id)
			selected_target = -1
			draft["targets"] = []
		else:
			cards.append(card_id)
		_refresh(true)
		return
	if _is_nullify(request):
		if not _card_allowed(card_id): return
		draft["card_ids"] = [] if draft.get("card_ids", []).has(card_id) else [card_id]
		_refresh(true)
		return
	if _card_allowed(card_id) and obs.get("pending_request", {}).get("kind_token", "") == "CHOOSE_ACTION" and faces.get(card_id, {}).get("definition_id", "") == "jiedaosharen":
		selected_card = -1 if selected_card == card_id else card_id
		selected_target = -1
		draft.clear()
		_refresh(true)
		return
	if _card_allowed(card_id) and obs.get("pending_request", {}).get("kind_token", "") == "CHOOSE_ACTION" and faces.get(card_id, {}).get("definition_id", "") == "tiesuolianhuan":
		selected_card = -1 if selected_card == card_id else card_id
		selected_target = -1
		draft.clear()
		_refresh(true)
		return
	if _is_chain_selection() or _is_collateral_selection(): selected_target = -1
	super._card_clicked(card_id)
	_auto_choose_single()

func _seat_clicked(seat: int) -> void:
	if _is_vision_slash_selection():
		if not _vision_slash_targets().has(seat): return
		selected_target = -1 if selected_target == seat else seat
		draft["targets"] = [] if selected_target < 0 else [selected_target]
		_refresh(true)
		return
	if _is_collateral_selection():
		_select_collateral_target(seat)
		return
	if _is_chain_selection():
		_toggle_chain_target(seat)
		return
	if _is_variable_target_selection():
		_toggle_variable_target(seat)
		return
	super._seat_clicked(seat)
	_auto_choose_single()

func _seat_card(seat: int) -> Control:
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	var parent: Control = own_root if seat == own_seat else table_root
	return parent.get_node_or_null("Seat%d" % seat) if parent != null else null

func _match_player(seat: int) -> Dictionary:
	for player in obs.get("players", []):
		if int(player.seat_id) == seat: return player
	return {}

func _seat_pressed(seat: int) -> void:
	# A normal click still chooses a legal target; the two small buttons are
	# separate controls and never submit a decision or clear the current draft.
	_seat_clicked(seat)
	if _is_vision_slash_selection(): return
	if seat_menu.visible and _seat_menu_id == seat:
		_close_seat_menu()
		return
	var card := _seat_card(seat)
	if card == null: return
	_seat_menu_id = seat
	_clear(seat_menu)
	var button_size := Vector2(88, 44) if mobile_layout else Vector2(80, 36)
	seat_menu.size = Vector2(button_size.x * 2 + 8, button_size.y)
	var info := _button(seat_menu, "信息", func(): _open_match_hero(seat), button_size)
	info.name = "Info"
	info.position = Vector2.ZERO
	_style_seat_menu_button(info, "res://assets/icons/hero_info.svg", button_size)
	var wardrobe := _button(seat_menu, "衣橱", func(): _open_wardrobe(seat), button_size)
	wardrobe.name = "Wardrobe"
	wardrobe.position = Vector2(button_size.x + 8, 0)
	_style_seat_menu_button(wardrobe, "res://assets/icons/hero_wardrobe.svg", button_size)
	wardrobe.disabled = str(_match_player(seat).get("hero_id", "")) != "fangfei_xianzi"
	wardrobe.tooltip_text = "查看并更换芳菲仙子外观" if not wardrobe.disabled else "该武将衣橱暂未开放"
	var origin := card.global_position - global_position
	var y := origin.y - seat_menu.size.y - 10
	if y < 106: y = origin.y + card.size.y + 10
	seat_menu.position = Vector2(clampf(origin.x + (card.size.x - seat_menu.size.x) * 0.5, 8, size.x - seat_menu.size.x - 8), clampf(y, 8, size.y - seat_menu.size.y - 8))
	seat_menu.show()

func _style_seat_menu_button(button: Button, icon_path: String, dimensions: Vector2) -> void:
	button.icon = load(icon_path)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 16)
	button.add_theme_constant_override("h_separation", 6)
	button.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill: Color = {"normal": VisualTheme.SURFACE, "hover": Color("e3ece6"), "pressed": Color("d4e3d8"), "disabled": VisualTheme.RECESSED}[state]
		var edge: Color = JADE if state in ["hover", "pressed"] else VisualTheme.BORDER_SOFT
		var surface := _style(fill, edge, 8)
		surface.content_margin_left = 10
		surface.content_margin_right = 10
		surface.content_margin_top = 4
		surface.content_margin_bottom = 4
		surface.shadow_color = Color(0.10, 0.14, 0.12, 0.10 if state != "disabled" else 0.04)
		surface.shadow_size = 2
		surface.shadow_offset = Vector2(0, 1)
		button.add_theme_stylebox_override(state, surface)
		var ink: Color = VisualTheme.TEXT_DISABLED if state == "disabled" else JADE if state in ["hover", "pressed"] else INK
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
		button.add_theme_color_override("icon_normal_color" if state == "normal" else "icon_" + state + "_color", ink)
	var focus := _style(Color.TRANSPARENT, JADE, 8)
	focus.set_border_width_all(1)
	button.add_theme_stylebox_override("focus", focus)
	button.size = dimensions
	button.set_deferred("size", dimensions)

func _close_seat_menu() -> void:
	if is_instance_valid(seat_menu): seat_menu.hide()
	_seat_menu_id = -1

func _open_match_hero(seat: int) -> void:
	var player := _match_player(seat)
	if player.is_empty(): return
	_inspected_seat = seat
	_open_modal("match_hero")
	var hero := Pool.find(str(player.get("hero_id", "")))
	var scroll := ScrollContainer.new()
	scroll.name = "MatchHeroScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_content.add_child(scroll)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	_detail_text(body, str(hero.get("label", player.label)), 28, GOLD)
	_detail_text(body, "%d号位 · 体力 %d/%d · 手牌 %d · %s" % [_seat_number(seat), int(player.health), int(player.max_health), int(player.hand_count), "存活" if player.alive else "阵亡"], 17, INK)
	if player.get("hero_id") == "wushuai":
		_detail_text(body, "势力：%s · 道心 %d/99" % ["龙人" if player.faction_id == "longren" else "天庭", player.hero_runtime.daoxin], 17, MUTED)
	elif player.get("hero_id") == "fengjiuge":
		_detail_text(body, "势力：" + ("命运" if player.faction_id == "mingyun" else "天庭"), 17, MUTED)
	elif hero.has("faction_label"):
		_detail_text(body, "势力：" + str(hero.faction_label), 17, MUTED)
	_detail_text(body, "技能", 23, GOLD)
	var skills: Array = hero.get("skills", [])
	var runtime: Dictionary = player.get("hero_runtime", {})
	var current: Array = runtime.get("skills", [])
	var contract_id: String = runtime.get("contract_skill_id", "")
	var has_landlord_skills: bool = player.get("identity_id", "") == "landlord"
	if runtime.has("rumeng_skill"):
		skills = skills.duplicate()
		for inherited in Pool.find("wushuai").skills:
			if current.has(inherited.skill_id): skills.append(inherited)
	if player.get("identity_id") == "ambitious":
		_detail_text(body, "野心家 · 场上仅剩自己存活时获胜。", 17, GOLD)
	if skills.is_empty() and contract_id == "" and not has_landlord_skills: _detail_text(body, "暂无技能。", 17, MUTED)
	if has_landlord_skills:
		for title in LANDLORD_SKILLS:
			_detail_text(body, title + " · 锁定技", 20, GOLD)
			_detail_text(body, LANDLORD_SKILLS[title], 17, INK)
	for skill in skills:
		var note := " · 尚未获得" if not current.is_empty() and not current.has(str(skill.skill_id)) else ""
		_detail_text(body, str(skill.label) + " · " + str(skill.type) + note, 20, JADE)
		_detail_text(body, str(skill.description), 17, INK)
	var catalog := HeroCatalog.new()
	catalog.load_default()
	if contract_id != "":
		for skill in ContractSkills.available(catalog):
			if skill.skill_id != contract_id: continue
			var status := ""
			if not current.has(contract_id):
				status = " · 尚未获得" if contract_id == "duzun" else " · 已失去"
			_detail_text(body, "契约技能 · " + str(skill.label) + status, 20, GOLD)
			_detail_text(body, str(skill.description), 17, INK)
			break
	for zone in ["equipment", "treasure"]:
		_detail_text(body, "当前装备" if zone == "equipment" else "当前宝物", 23, GOLD)
		var faces_in_zone: Array = player.get(zone, [])
		if faces_in_zone.is_empty(): _detail_text(body, "无", 17, MUTED)
		for face in faces_in_zone:
			_detail_text(body, _card_name(face), 20, JADE)
			var definition: Dictionary = card_rules.get(str(face.definition_id), {})
			var slot_name: String = {"weapon": "武器", "armor": "防具", "mount_plus": "防御马", "mount_minus": "进攻马"}.get(str(definition.get("equip_slot", "")), "宝物")
			var attributes := slot_name
			if definition.get("attack_range") != null: attributes += " · 攻击范围 %d" % int(definition.attack_range)
			if int(face.get("durability", -1)) >= 0: attributes += " · 耐久 %d" % int(face.durability)
			_detail_text(body, attributes, 15, MUTED)
			var exclusive := catalog.exclusive_card(str(face.definition_id))
			var description: String = str(exclusive.get("description", ""))
			if description.is_empty(): description = EquipmentHelp.describe(definition)
			if not description.is_empty(): _detail_text(body, description, 17, INK)
	_layout_hero_detail()

func _open_wardrobe(seat: int = -1) -> void:
	if seat >= 0 and str(_match_player(seat).get("hero_id", "")) != "fangfei_xianzi": return
	_inspected_seat = seat
	_open_modal("wardrobe")
	_label(modal_content, "芳菲仙子", 26, GOLD)
	var note := _label(modal_content, "选择原画后每4秒轮换两幅原画；选择动态外观后在将牌内循环播放。", 15, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var choices := HBoxContainer.new()
	choices.name = "SkinChoices"
	choices.add_theme_constant_override("separation", 16)
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_content.add_child(choices)
	for value in HeroSkin.MODES:
		var skin_id: String = value
		var tile := _button(choices, "", func(): _select_fangfei_skin(skin_id), Vector2(0, 0))
		tile.name = "Skin_" + skin_id
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var preview := HeroSkin.new()
		preview.name = "Preview"
		tile.add_child(preview)
		var label := _label(tile, str(HeroSkin.NAMES[skin_id]), 18, VisualTheme.ON_PRIMARY if model.fangfei_skin == skin_id else INK)
		label.name = "SkinName"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.tooltip_text = "使用" + str(HeroSkin.NAMES[skin_id])
		if model.fangfei_skin == skin_id: tile.theme_type_variation = "AccentButton"
	_layout_wardrobe()
	choices.resized.connect(_fit_skin_choices)
	_fit_skin_choices.call_deferred()

func _layout_wardrobe() -> void:
	dialog_box.size = Vector2(minf(1120, size.x - 48), minf(740, size.y - 64))
	dialog_box.position = (size - dialog_box.size) * 0.5
	dialog_box.get_node("Close").position = Vector2(dialog_box.size.x - 102, 15)
	modal_content.size = dialog_box.size - Vector2(48, 98)
	_fit_skin_choices.call_deferred()

func _fit_skin_choices() -> void:
	if modal_kind != "wardrobe" or not is_instance_valid(modal_content): return
	var choices: HBoxContainer = modal_content.get_node_or_null("SkinChoices")
	if choices == null: return
	for tile in choices.get_children():
		var preview: Control = tile.get_node("Preview")
		preview.position = Vector2(8, 8)
		preview.configure(str(tile.name).trim_prefix("Skin_"), Vector2(maxf(1, tile.size.x - 16), maxf(1, tile.size.y - 54)), true)
		var label: Label = tile.get_node("SkinName")
		label.position = Vector2(4, tile.size.y - 40)
		label.size = Vector2(tile.size.x - 8, 32)
		label.add_theme_font_size_override("font_size", 18 if tile.size.x >= 220 else 14)

func _select_fangfei_skin(value: String) -> void:
	model.set_fangfei_skin(value)
	_table_visual_key = ""
	_close_modal()
	_refresh(true)
	for player in obs.get("players", []):
		if str(player.get("hero_id", "")) != "fangfei_xianzi": continue
		var card := _seat_card(int(player.seat_id))
		if card != null and card.has_node("HeroSkin"): card.get_node("HeroSkin").restart_selection()

func _is_variable_target_selection() -> bool:
	var actions: Array = []
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") == "use_card" and int(action.get("card_id", -1)) == selected_card: actions.append(action)
	if actions.size() <= 1: return false
	for action in actions:
		if action.get("targets", []).size() > 1: return true
	return false

func _toggle_variable_target(seat: int) -> void:
	var actions: Array = []
	var maximum := 0
	var legal: Array = []
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") != "use_card" or int(action.get("card_id", -1)) != selected_card: continue
		actions.append(action)
		maximum = maxi(maximum, action.get("targets", []).size())
		for target in action.get("targets", []):
			if not legal.has(target): legal.append(target)
	if not legal.has(seat): return
	var targets: Array = draft.get("targets", []).duplicate()
	if targets.has(seat): targets.erase(seat)
	elif targets.size() < maximum: targets.append(seat)
	else: return
	targets.sort()
	selected_target = -1
	if targets.is_empty():
		draft.clear()
		_refresh(true)
		return
	for action in actions:
		if action.get("targets", []) == targets:
			_choose_action(action)
			return

func _is_collateral_selection() -> bool:
	return _choices_visible() and obs.get("pending_request", {}).get("kind_token", "") == "CHOOSE_ACTION" and faces.get(selected_card, {}).get("definition_id", "") == "jiedaosharen"

func _collateral_actions() -> Array:
	var actions: Array = []
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") == "use_card" and int(action.get("card_id", -1)) == selected_card and action.has("forced_slash_target_seat_id"):
			actions.append(action)
	return actions

func _collateral_candidates() -> Array:
	var candidates: Array = []
	for action in _collateral_actions():
		if selected_target >= 0 and action.get("targets", []) != [selected_target]: continue
		var seat: int = int(action.forced_slash_target_seat_id) if selected_target >= 0 else int(action.targets[0])
		if not candidates.has(seat): candidates.append(seat)
	candidates.sort()
	return candidates

func _select_collateral_target(seat: int) -> void:
	if seat == selected_target:
		selected_target = -1
		draft.clear()
		_refresh(true)
		return
	if not _collateral_candidates().has(seat): return
	if selected_target < 0:
		selected_target = seat
		draft.clear()
		_refresh(true)
		return
	# Keep the first role fixed and use the rule-owned complete pair for the second.
	for action in _collateral_actions():
		if action.get("targets", []) == [selected_target] and int(action.forced_slash_target_seat_id) == seat:
			_choose_action(action)
			return

func _is_chain_selection() -> bool:
	return _choices_visible() and obs.get("pending_request", {}).get("kind_token", "") == "CHOOSE_ACTION" and faces.get(selected_card, {}).get("definition_id", "") == "tiesuolianhuan"

func _chain_actions() -> Array:
	var actions: Array = []
	for action in obs.get("pending_request", {}).get("actions", []):
		if action.get("name", "") == "use_card" and int(action.get("card_id", -1)) == selected_card:
			actions.append(action)
	return actions

func _chain_legal_targets() -> Array:
	var targets: Array = []
	for action in _chain_actions():
		for seat in action.get("targets", []):
			if not targets.has(int(seat)): targets.append(int(seat))
	targets.sort()
	return targets

func _toggle_chain_target(seat: int) -> void:
	if not _chain_legal_targets().has(seat): return
	var targets: Array = draft.get("targets", []).duplicate() if draft.get("action_kind", "") == "use_card" else []
	if targets.has(seat): targets.erase(seat)
	else:
		if targets.size() >= 2:
			model.message = "铁索连环最多选择两名角色，请先取消一个目标。"
			_refresh(true)
			return
		targets.append(seat)
	targets.sort()
	selected_target = -1
	if targets.is_empty():
		draft.clear()
		_refresh(true)
		return
	# Match a complete legal action supplied by the current request, rather than
	# assembling a target list that might bypass rule restrictions.
	for action in _chain_actions():
		if action.get("targets", []) == targets:
			_choose_action(action)
			return

func _choose_action(action: Dictionary) -> void:
	if _is_vision_slash_selection(): _clear_draft()
	var card_id := int(action.get("card_id", -1))
	if faces.get(card_id, {}).get("definition_id", "") == "jiedaosharen":
		selected_card = card_id
		selected_target = int(action.targets[0])
	if faces.get(card_id, {}).get("definition_id", "") == "tiesuolianhuan":
		selected_card = card_id
		selected_target = -1
	super._choose_action(action)

func _option_text(value: Variant) -> String:
	if obs.get("pending_request", {}).get("context", {}).get("reason", "") == "xunji" and value == "发动寻己":
		return "升级命歌"
	return super._option_text(value)


func _request_hint(request: Dictionary) -> String:
	var fairy_reason := str(request.get("context", {}).get("reason", ""))
	match fairy_reason:
		"wu_yizhi": return "异志 · 随机获得一张梅花牌当酒，不计手牌上限。"
		"wu_yaowei": return "耀威 · 酒已增伤，可获得受伤者的全部手牌和装备。"
		"wu_anxu": return "暗蓄 · 未响应，可从主牌堆与弃牌堆的全部锦囊牌中随机获得一张。"
		"wu_longting": return "龙庭 · 标记%d号位的一张手牌，本回合使用或打出时失效。" % _seat_number(int(request.context.target_seat_id))
		"wu_palace": return "龙宫 · 移除%d号位的一个奴，令整张牌失效。" % _seat_number(int(request.context.target_seat_id))
		"wu_jimo": return "赍殁 · 立即获得额外回合与如梦。回合结束必定阵亡。"
		"hudao": return "护道：可将即将受到的%d点伤害转移给凤九歌。" % int(request.context.get("damage_amount", 0))
		"xunji":
			var context: Dictionary = request.context
			var charge := "寻己 · 蓄力%d/%d" % [context.get("charges", 0), context.get("charge_max", 3)]
			var effects: Array[String] = []
			if context.has("next_level"):
				effects.append("消耗%d点升至命歌%d级" % [context.cost, context.next_level])
			if context.has("next_max"):
				effects.append("消耗全部蓄力，上限升至%d" % context.next_max)
			return "%s。%s。" % [charge, "，或".join(effects)]
		"mingge":
			var rem := int(request.context.get("remaining_budget", 0))
			var done := int(request.context.get("removed_total", 0))
			if done > 0:
				return "命歌：已移除%d个标记，还可选择一名角色继续移除至多%d个非天命标记，或放弃并结算体力流失。" % [done, rem]
			return "命歌：选择一名有非天命标记的其他角色（本次至多移除%d个标记）。" % rem
		"mingge_count":
			return "命歌：选择要从 %d 号位移除的标记数量（还可移除至多%d个）。" % [
				_seat_number(int(request.context.get("target_seat_id", -1))),
				int(request.context.get("remaining_budget", 0)),
			]
		"mingge_prepare": return "命歌：可摸等同于你体力上限的牌。"
		"weilaishen": return "未来身：弃置九张红色手牌可将命歌升至三级。已选%d／9张。" % draft.get("card_ids", []).size()
		"landlord_farmer_death_reward": return "队友阵亡，请选择摸两张牌或回复1点体力。"
		"landlord_bahu_cost": return "飞扬：选择两张手牌，再选择要移除的一张判定区牌。"
		"landlord_bahu_judgment": return "飞扬：选择一张判定区牌，一并弃置所选的两张手牌。"
		"landlord_qiangyi_target": return "强易：选择一名其他角色，随机暗取其一张手牌。"
		"landlord_qiangyi_return": return "强易：从手牌中选一张交还给 %d 号位，可交回刚取得的牌。" % _seat_number(int(request.context.target_seat_id))
	if fairy_reason == "qinbaisheng_hunya": return "魂压：弃置任意张手牌，接下来使用的等量张牌不可响应；也可放弃。"
	if fairy_reason == "qinbaisheng_quanjian": return "拳剑：选择一名其他角色，流失体力至1点并连续打出五张杀。确认后消耗限定次数。"
	if fairy_reason.begins_with("wuyong_"):
		if fairy_reason == "wuyong_tiewan_return": return "铁腕：选择任意张手牌归还%d号角色，也可不归还。" % _seat_number(int(request.context.get("target_seat_id", -1)))
		if fairy_reason == "wuyong_wuxianfeng_discard":
			var limit: int = int(request.context.get("hand_limit", -1))
			var count: int = int(request.get("min_count", 0))
			return "无限风：请弃置%d张手牌，使手牌数等于体力上限（%d）。" % [count, limit] if limit >= 0 else "无限风：请弃置%d张手牌。" % count
		if fairy_reason == "wuyong_songyoufeng_cards":
			return "送友风：选择%d张枭移给目标（其当前体力的两倍）。" % int(request.get("min_count", 0))
		return {"wuyong_tiewan_offer": "铁腕：是否收取所有其他武家角色的手牌？", "wuyong_tiewan_response": "铁腕：自行响应，或强制同阵营角色按逆时针替你响应。", "wuyong_tiewan_forced": "铁腕：你必须替武庸响应，请选择一张符合要求的牌，不能拒绝。", "wuyong_yinren": "隐忍：本回合未使用杀，是否选择手牌中的杀扣作枭？", "wuyong_yinren_cards": "隐忍：可选择任意张手牌中的杀，扣置为枭。", "wuyong_songyoufeng_target": "送友风：选择与你距离为1且枭数量足够的其他角色。"}.get(fairy_reason, "请确认武庸技能选择")
	if fairy_reason.begins_with("jiantian_"):
		if fairy_reason == "jiantian_mingbai": return "命败：消耗1点耐久，令「%s」强制命中全部原目标？" % request.get("context", {}).get("damage_card_name", "伤害牌")
		return {"jiantian_before_turn": "监天：是否观看牌堆顶的牌？", "jiantian_after_turn": "监天：是否观看%d号角色的手牌？" % _seat_number(int(request.get("context", {}).get("target_seat_id", -1))), "jiantian_mingbai": "命败：消耗1耐久，令本次伤害牌的全部原目标强制命中，穿透响应、抵消、免疫及伤害防止。", "jiantian_view": "监天：仅你可见。按确定后继续结算。"}.get(fairy_reason, "请确认监天塔主技能")
	if fairy_reason.begins_with("longgong_"):
		if fairy_reason == "longgong_sanqi_targets": return "三气归来：选择%d名不同的其他角色，或放弃获取手牌。" % int(request.get("min_targets", 3))
		return {"longgong_longjia": "龙甲：是否判定？黑色可防止本次伤害。", "longgong_longzu": "龙祖：是否发动龙人寂灭？整局限一次。", "longgong_sanqi": "准备阶段：是否发动三气归来？", "longgong_sanqi_result": "三气归来：%d种花色，确定后继续结算。" % int(request.get("context", {}).get("suit_count", 0)), "longgong_sanqi_targets": "三气归来：选择三名不同的其他角色。", "longgong_sanqi_suit": "三气归来：指定%d号角色的一种花色，获得其该花色全部手牌。" % _seat_number(int(request.get("context", {}).get("target_seat_id", -1))), "longgong_sanqi_rescue": "三气归来：可弃置某种花色的全部手牌，将体力回复到1。", "longgong_sangong": "三公：自行响应，或令一名同势力角色替你响应。", "longgong_sangong_response": "三公：是否替主公响应？"}.get(fairy_reason, "请确认龙公技能选择")
	if fairy_reason == "boqing_jiandun": return "剑遁：可弃置两张杀（含火杀、雷杀），防止本次%d点伤害；也可放弃。已选%d／2张。" % [int(request.context.get("damage_amount", 0)), draft.get("card_ids", []).size()]
	if fairy_reason == "boqing_draw_offer": return "拳剑：本次使用杀，可摸一张牌，或放弃。"
	if fairy_reason.begins_with("honglian_"):
		return {
			"honglian_mingjia": "命枷：选择一名同阵营角色，与你一起永久连环。第九轮已开始。",
			"honglian_chunqiu": "春秋：可消耗1点气运，恢复进入濒死前的体力，再摸等于剩余气运的牌。",
			"honglian_shilian": "石莲：可开始连续判定，获得每张判定牌，直到本次第三张红色牌（红桃或方块）后立即停止。",
			"honglian_islands": "石莲：出牌阶段结束，可选择任意张红色手牌扣作岛，也可放弃。",
			"honglian_huiwu": "悔悟：记录当前手牌数和体力，或恢复上次记录的数值。",
			"honglian_huiwu_discard": "悔悟：选择多出的手牌弃置，使手牌数量恢复到记录。",
			"honglian_zhouli_islands": "宙离：选择要弃置的岛，每弃一张摸两张牌。",
			"honglian_zhouli_target": "宙离：已摸牌。可指定一名角色，影响其同阵营角色；也可放弃后半段。",
			"honglian_zhouli_name": "宙离：声明一个牌名，弃置目标阵营的同名手牌，并令其下次获得该牌名时自动弃置。",
			"honglian_guangyin": "光阴：前有古人可让前位阵亡角色临时复活并行动一回合，后有来者可让后位存活角色执行额外回合。每段各限一次。",
			"honglian_guangyin_target": "光阴：选择符合前后座次条件的角色执行额外回合。"
		}.get(fairy_reason, "请选择红莲技能选项")
	if fairy_reason == "qihai_cost": return "气海：弃置%d张手牌，对所有其他角色使用杀。可取消发动。" % int(request.get("min_count", 0))
	if fairy_reason == "qihai_huang_target": return "乎昂：选择一名其他角色；接着弃置与乎等量的手牌。"
	if fairy_reason == "qihai_huang_cost": return "乎昂：弃置%d张手牌，使用无距离限制、无视防具且强制命中的杀。乎不消耗。" % int(request.get("min_count", 0))
	if fairy_reason == "qihai_huang_boost": return "乎昂：可再弃%d张手牌，使此杀伤害+%d；放弃仍正常结算此杀。" % [int(request.get("min_count", 0)), int(request.get("min_count", 0))]
	if fairy_reason == "qihai_clear": return "气海：%d号位未因本次杀受到伤害。可弃置其全部手牌和装备。" % _seat_number(int(request.context.get("target_seat_id", -1)))
	if fairy_reason == "qihai_jueji": return "绝计：弃置全部%d张乎，对所有其他角色造成⌈y/(z+1)⌉点伤害。若对局仍未结束，你强制阵亡且不能被救援。" % int(request.context.get("hu_count", 0))
	if fairy_reason in ["slash_target_response", "duel_response"] and int(request.context.get("required_responses", 1)) == 2: return "无双：需连续打出两张%s，当前第%d／2张；放弃则受到伤害。" % ["闪" if fairy_reason == "slash_target_response" else "杀", int(request.context.get("completed_responses", 0)) + 1]
	if fairy_reason == "discard_phase":
		return "弃牌：已选 %d／应弃 %d 张，选齐后确认。" % [draft.get("card_ids", []).size(), int(request.get("min_count", 0))]
	if _is_collateral_selection():
		if selected_target < 0: return "借刀杀人：① 先选择装备武器的出杀者。"
		return "借刀杀人：① %d号出杀；② 请选择其攻击范围内的被杀者。再次点击出杀者可重选。" % _seat_number(selected_target)
	if _is_chain_selection(): return "铁索连环：选择1至2名角色（含自己），再次点击取消。"
	return super._request_hint(request)

func _render_zhouli_name_picker() -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if request.get("context", {}).get("reason", "") != "honglian_zhouli_name" or not _choices_visible() or _result_holding():
		if is_instance_valid(zhouli_name_picker): zhouli_name_picker.hide()
		_zhouli_name_key = ""
		return
	var request_id := str(request.get("request_id", ""))
	var options: Array = request.get("options", [])
	var key := str([obs.get("session_id", ""), request_id, options, size])
	if not is_instance_valid(zhouli_name_picker):
		zhouli_name_picker = ColorRect.new()
		zhouli_name_picker.name = "ZhouliNamePicker"
		zhouli_name_picker.color = Color(0.08, 0.11, 0.09, 0.56)
		zhouli_name_picker.mouse_filter = Control.MOUSE_FILTER_STOP
		zhouli_name_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(zhouli_name_picker)
		move_child(modal_root, get_child_count() - 1)
	zhouli_name_picker.show()
	if _zhouli_name_key == key: return
	_zhouli_name_key = key
	_close_seat_menu()
	_clear(zhouli_name_picker)

	var panel := Panel.new()
	panel.name = "Dialog"
	panel.size = Vector2(minf(1000, size.x - 48), minf(700, size.y - 48))
	panel.position = (size - panel.size) * 0.5
	panel.add_theme_stylebox_override("panel", _style(PANEL, GOLD, 14))
	zhouli_name_picker.add_child(panel)
	var content := VBoxContainer.new()
	content.position = Vector2(24, 18)
	content.size = panel.size - Vector2(48, 36)
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	_label(content, "宙离 · 声明牌名", 25, GOLD)
	var hint := _label(content, "目标阵营弃置同名手牌。每名角色下次获得同名牌时，也会弃置该次获得的同名牌。", 15, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.name = "CardNames"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	content.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(footer)
	var confirm := _button(footer, "确认声明", func():
		var current: Dictionary = obs.get("pending_request", {})
		if str(current.get("request_id", "")) == request_id and options.has(draft.get("option")):
			_submit_ui({"option": draft["option"]}), Vector2(146, 44))
	confirm.name = "ConfirmName"
	confirm.disabled = not options.has(draft.get("option"))
	confirm.add_theme_stylebox_override("normal", _hero_surface(VisualTheme.GOLD_SURFACE, GOLD))

	var groups := {"basic": "基本牌", "trick": "锦囊牌", "equipment": "装备牌", "treasure": "宝物牌", "other": "其他牌"}
	var grouped := {}
	for definition_id: String in options:
		var kind: String = card_rules.get(definition_id, {}).get("card_class", "other")
		if not groups.has(kind): kind = "other"
		if not grouped.has(kind): grouped[kind] = []
		grouped[kind].append(definition_id)
	var group := ButtonGroup.new()
	var columns := clampi(floori((content.size.x - 20) / 114), 1, 7)
	for kind in groups:
		if not grouped.has(kind): continue
		_label(list, groups[kind], 15, JADE)
		var grid := GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		list.add_child(grid)
		for definition_id: String in grouped[kind]:
			var caption := _card_name({"definition_id": definition_id})
			var button := _button(grid, caption, func():
				draft["option"] = definition_id
				confirm.disabled = false, Vector2(106, 44))
			button.name = "Name_" + definition_id
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.toggle_mode = true
			button.button_group = group
			button.set_pressed_no_signal(draft.get("option") == definition_id)
			if button.button_pressed: button.text = "✓ " + caption
			button.toggled.connect(func(pressed: bool): button.text = "✓ " + caption if pressed else caption)
			button.add_theme_stylebox_override("pressed", _hero_surface(VisualTheme.GOLD_SURFACE, GOLD))

func _render_fairy_choice() -> void:
	var request: Dictionary = obs.get("pending_request", {})
	var faces_private: Array = request.get("context", {}).get("private_faces", [])
	var tower_view: bool = request.get("context", {}).has("private_view")
	var visible: bool = page == "table" and _choices_visible() and (tower_view or not faces_private.is_empty())
	if not visible:
		if is_instance_valid(fairy_choice_panel): fairy_choice_panel.hide()
		_fairy_choice_key = ""
		return
	var key := str([request, draft, size])
	if key == _fairy_choice_key: return
	_fairy_choice_key = key
	if not is_instance_valid(fairy_choice_panel):
		fairy_choice_panel = Panel.new()
		fairy_choice_panel.name = "FanghuaPrivateCards"
		add_child(fairy_choice_panel)
		move_child(modal_root, get_child_count() - 1)
	_clear(fairy_choice_panel)
	fairy_choice_panel.show()
	var reveal: bool = tower_view or request.get("context", {}).get("reason", "") == "fairy_fanghua_reveal"
	fairy_choice_panel.size = Vector2(minf(760, size.x - 100), 330 if reveal else 278)
	fairy_choice_panel.position = Vector2((size.x - fairy_choice_panel.size.x) * 0.5, maxf(140, size.y * 0.38 - 100))
	fairy_choice_panel.add_theme_stylebox_override("panel", _style(PANEL, VisualTheme.SPECIAL, 12))
	var title := "芳华 · 顶五张 · 仅你可见"
	var ren_pick: bool = request.get("context", {}).get("reason", "") == "wuyong_songyoufeng_cards"
	var island_pick: bool = request.get("context", {}).get("reason", "") == "honglian_zhouli_islands"
	if island_pick: title = "宙离 · 选择岛 · 仅你可见"
	if ren_pick: title = "送友风 · 选择枭 · 仅你可见"
	if tower_view: title = "监天 · %s · 仅你可见" % ("牌堆顶%d张" % faces_private.size() if request.context.private_view == "before_turn" else "%d号角色手牌（%d张）" % [_seat_number(int(request.context.target_seat_id)), faces_private.size()])
	_fixed_label(fairy_choice_panel, "Title", title, Rect2(18, 12, fairy_choice_panel.size.x - 36, 30), 20, GOLD)
	var summaries := ["没有花色", "一种花色：获得这五张，再摸五张。", "两种花色：每种选一张，再随机获得另外两种花色各一张。", "三种花色：获得这五张，回复1体力与1仙气。", "四种花色：获得这五张，再摸五张，回复1体力与1仙气，仙灵升至二级。"]
	var result_text: String = summaries[clampi(int(request.get("context", {}).get("suit_count", 0)), 0, 4)] if reveal else _request_hint(request)
	if tower_view: result_text = "没有手牌。按确定继续。" if faces_private.is_empty() else "只观看，不改变牌序。可横向滚动查看全部牌，按确定继续。"
	var result_label := _fixed_label(fairy_choice_panel, "Result", result_text, Rect2(18, 44, fairy_choice_panel.size.x - 36, 44), 15, JADE)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.name = "PrivateCards"
	row.position = Vector2(18, 94)
	row.add_theme_constant_override("separation", 10)
	fairy_choice_panel.add_child(row)
	if tower_view or ren_pick or island_pick:
		fairy_choice_panel.remove_child(row)
		var scroll := ScrollContainer.new()
		scroll.name = "PrivateScroll"
		scroll.position = Vector2(18, 94)
		scroll.size = Vector2(fairy_choice_panel.size.x - 36, 172)
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		fairy_choice_panel.add_child(scroll)
		scroll.add_child(row)
	var suits := ["♠", "♥", "♣", "♦"]
	for face in faces_private:
		var id := int(face.card_id)
		var chosen: bool = draft.get("card_ids", []).has(id)
		var mark: String = suits[int(face.suit)] + str(face.rank) if int(face.suit) in range(4) else "无花色 · 无点数"
		var caption: String = ("✓\n" if chosen else "") + _card_name(face) + "\n\n" + mark
		var button := _button(row, caption, func(): _toggle_card(id), Vector2(128 if tower_view or ren_pick or island_pick else (fairy_choice_panel.size.x - 76) / 5, 160))
		button.name = "PrivateCard%d" % id
		button.disabled = reveal or not request.card_candidates.has(id)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var surface := _hero_surface(VisualTheme.SELECTED if chosen else VisualTheme.RECESSED, VisualTheme.JADE if chosen else BORDER, chosen)
			surface.set_border_width_all(4 if chosen else 1)
			button.add_theme_stylebox_override(state, surface)
		button.add_theme_color_override("font_disabled_color", INK if reveal else MUTED)
	if reveal:
		var confirm := _button(fairy_choice_panel, "确定", func(): _submit_ui({"option": "确定"}), Vector2(150, 42))
		confirm.name = "ConfirmJiantian" if tower_view else "ConfirmFanghua"
		confirm.position = Vector2((fairy_choice_panel.size.x - 150) * 0.5, 270)
		confirm.disabled = _result_holding()

func _render_longgong_judgments() -> void:
	var faces: Array = obs.get("longgong_judgments", [])
	if page != "table" or faces.is_empty():
		if is_instance_valid(longgong_judgment_panel): longgong_judgment_panel.hide()
		return
	play_queue = play_queue.filter(func(play: Dictionary): return play.get("judgment", {}).get("reason", "") != "longgong_sanqi")
	if _judgment_result.get("reason", "") == "longgong_sanqi":
		_judgment_result = {}
		_judgment_hold = 0
		display_hold = 0
	if not is_instance_valid(longgong_judgment_panel):
		longgong_judgment_panel = Panel.new()
		longgong_judgment_panel.name = "LonggongJudgments"
		add_child(longgong_judgment_panel)
		move_child(modal_root, get_child_count() - 1)
	var request: Dictionary = obs.get("pending_request", {})
	var key := str([faces, obs.get("longgong_judgment_suit_count", 0), request, size, _result_holding()])
	longgong_judgment_panel.show()
	if longgong_judgment_panel.get_meta("visual_key", "") == key: return
	longgong_judgment_panel.set_meta("visual_key", key)
	_clear(longgong_judgment_panel)
	longgong_judgment_panel.size = Vector2(minf(600, size.x - 100), 310)
	longgong_judgment_panel.position = Vector2((size.x - longgong_judgment_panel.size.x) * 0.5, maxf(132, size.y * 0.38 - 90))
	longgong_judgment_panel.add_theme_stylebox_override("panel", _style(PANEL, GOLD, 12))
	_fixed_label(longgong_judgment_panel, "Title", "三气归来 · 三张判定牌", Rect2(18, 10, 560, 30), 20, GOLD)
	var summaries := ["无判定结果", "一种花色：本轮三气归来失效。", "两种花色：回复1点体力，摸2张牌。", "三种花色：获得其他角色指定花色的全部手牌。"]
	_fixed_label(longgong_judgment_panel, "Result", summaries[clampi(int(obs.get("longgong_judgment_suit_count", 0)), 0, 3)], Rect2(18, 44, longgong_judgment_panel.size.x - 36, 30), 15, JADE)
	var row := HBoxContainer.new()
	row.name = "Cards"
	row.position = Vector2(18, 84)
	row.add_theme_constant_override("separation", 12)
	longgong_judgment_panel.add_child(row)
	for face in faces:
		var suit := int(face.get("suit", -1))
		var rank := int(face.get("rank", -1))
		var mark: String = (["♠", "♥", "♣", "♦"][suit] if suit in range(4) else "无花色") + (str(rank) if rank > 0 else "（本次判定）")
		var button := _button(row, _card_name(face) + "\n\n" + mark, func(): pass, Vector2((longgong_judgment_panel.size.x - 60) / 3, 156))
		button.disabled = true
		button.add_theme_color_override("font_disabled_color", INK)
	if _choices_visible() and request.get("context", {}).get("reason", "") == "longgong_sanqi_result":
		var confirm := _button(longgong_judgment_panel, "确定", func(): _submit_ui({"option": "确定"}), Vector2(150, 42))
		confirm.name = "ConfirmSanqi"
		confirm.position = Vector2((longgong_judgment_panel.size.x - 150) * 0.5, 252)
		confirm.disabled = _result_holding()

func _auto_choose_single() -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if _is_chain_selection() or _is_collateral_selection(): return
	if request.get("kind_token") != "CHOOSE_ACTION" or selected_card < 0: return
	var uses: Array = []
	for action in request.get("actions", []):
		if action.get("name", "") == "use_card" and int(action.get("card_id", -1)) == selected_card: uses.append(action)
	if uses.size() == 1 and not _is_variable_target_selection():
		if not uses[0].get("targets", []).has(selected_target): selected_target = -1
		_choose_action(uses[0])
		return
	var matches: Array = []
	for action in request.get("actions", []):
		if int(action.get("card_id", -1)) != selected_card: continue
		if selected_target >= 0 and not action.get("targets", []).has(selected_target) and int(action.get("forced_slash_target_seat_id", -1)) != selected_target: continue
		matches.append(action)
	if matches.size() == 1: _choose_action(matches[0])

func _submit_ui(payload: Dictionary) -> void:
	if _result_holding(): return
	model.submit(payload)
	_refresh(true)
	_sync_plays()

func _clear_draft() -> void:
	super._clear_draft()
	_nullify_selecting_request = ""

func _is_nullify(request: Dictionary) -> bool:
	return request.get("context", {}).get("reason", "") == "nullify_window"

func _is_baguazhen(request: Dictionary) -> bool:
	return request.get("context", {}).get("reason", "") == "baguazhen_confirm"

func _baguazhen_reply(request_id: String, activate: bool) -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if page != "table" or not _choices_visible() or _result_holding() or not _is_baguazhen(request) or str(request.get("request_id", "")) != request_id: return
	_submit_ui({"option": "use_baguazhen" if activate else "decline"})

func _baguazhen_confirmation(request: Dictionary) -> Dictionary:
	if not _is_baguazhen(request): return {}
	var state := {"seat": int(request.get("seat_id", -1)), "reason": "baguazhen", "confirming": true, "trick_face": {}}
	for player in obs.get("players", []):
		if int(player.seat_id) != state.seat: continue
		for face in player.get("equipment", []):
			if face.get("definition_id", "") == "baguazhen": state.trick_face = face
	return state

func _nullify_selecting(request: Dictionary) -> bool:
	return _nullify_selecting_request != "" and _nullify_selecting_request == str(request.get("request_id", ""))

func _card_allowed(card_id: int) -> bool:
	if _result_holding(): return false
	if _is_vision_slash_selection():
		var cards: Array = draft.card_ids
		if cards.size() == 2 and not cards.has(card_id): return false
		for face in obs.get("own_hand", []):
			if face.card_id == card_id and face.get("converted", false): return false
	var request: Dictionary = obs.get("pending_request", {})
	if _is_nullify(request) and not _nullify_selecting(request): return false
	return super._card_allowed(card_id)

func _nullify_yes(request_id: String) -> void:
	if _result_holding(): return
	var request: Dictionary = obs.get("pending_request", {})
	if not _choices_visible() or not _is_nullify(request) or str(request.get("request_id", "")) != request_id or request.get("card_candidates", []).is_empty(): return
	_nullify_selecting_request = request_id
	draft.clear()
	_refresh(true)

func _nullify_reply(request_id: String, use_card: bool) -> void:
	if _result_holding(): return
	var request: Dictionary = obs.get("pending_request", {})
	if not _choices_visible() or not _is_nullify(request) or str(request.get("request_id", "")) != request_id: return
	if not use_card:
		_submit_ui({"pass": true})
		return
	var ids: Array = draft.get("card_ids", [])
	if not _nullify_selecting(request) or ids.size() != 1 or not request.get("card_candidates", []).has(ids[0]): return
	_submit_ui({"card_ids": ids.duplicate()})

func _nullify_pass_remaining(request_id: String) -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if page != "table" or _result_holding() or not _choices_visible() or not _is_nullify(request) or str(request.get("request_id", "")) != request_id: return
	model.pass_remaining_nullify(request_id)
	_refresh(true)
	_sync_plays()

func _toggle_nullify_fold() -> void:
	if page != "table" or not judgment_root.visible or _judgment_mode != "nullify": return
	_nullify_collapsed = not _nullify_collapsed
	_render_judgment()

func _clamp_nullify_position(pos: Vector2) -> Vector2:
	return _clamp_window_position(judgment_panel, pos)

func _update_nullify_hover() -> void:
	if not is_instance_valid(judgment_panel): return
	var hovered: bool = (page == "table" and _judgment_mode == "nullify"
		and judgment_panel.is_visible_in_tree() and not modal_root.visible
		and not _nullify_collapsed and not _nullify_dragging and get_window().has_focus()
		and not obs.get("nullify_window", {}).is_empty()
		and _nullify_mouse_position != Vector2.INF
		and Rect2(Vector2.ZERO, judgment_panel.size).has_point(judgment_panel.get_global_transform_with_canvas().affine_inverse() * _nullify_mouse_position))
	if hovered == _nullify_hovered: return
	_nullify_hovered = hovered
	if _nullify_hover_tween != null: _nullify_hover_tween.kill()
	# Fade only the panel surface; labels, history and response controls stay crisp.
	_nullify_hover_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_nullify_hover_tween.tween_property(judgment_panel, "self_modulate:a", NULLIFY_HOVER_ALPHA if hovered else 1.0, NULLIFY_HOVER_DURATION)

func _reset_nullify_hover() -> void:
	_nullify_hovered = false
	if _nullify_hover_tween != null:
		_nullify_hover_tween.kill()
		_nullify_hover_tween = null
	if is_instance_valid(judgment_panel): judgment_panel.self_modulate.a = 1.0

func _nullify_drag_input(event: InputEvent) -> void:
	_window_drag_input(event, "nullify")

func _stop_window_drag() -> void:
	_drag_window = ""
	_nullify_dragging = false

func _window_panel(kind: String) -> Panel:
	return harvest_panel if kind == "harvest" else judgment_panel

func _clamp_window_position(panel: Panel, pos: Vector2) -> Vector2:
	return pos.clamp(Vector2(12, 12), (size - panel.size - Vector2(12, 12)).max(Vector2(12, 12)))

func _window_drag_input(event: InputEvent, kind: String) -> void:
	var panel := _window_panel(kind)
	if page != "table" or not is_instance_valid(panel) or not panel.is_visible_in_tree() or modal_root.visible or str(panel.get_meta("drag_kind", "")) != kind:
		_stop_window_drag()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_window = kind
			_nullify_dragging = kind == "nullify"
			if _nullify_dragging: _reset_nullify_hover()
			var pointer: Vector2 = panel.get_parent().get_global_transform_with_canvas().affine_inverse() * event.global_position
			_window_drag_offset = pointer - panel.position
		else: _stop_window_drag()
		panel.accept_event()
	elif event is InputEventMouseMotion and _drag_window == kind:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_stop_window_drag()
			return
		var pointer: Vector2 = panel.get_parent().get_global_transform_with_canvas().affine_inverse() * event.global_position
		panel.position = _clamp_window_position(panel, pointer - _window_drag_offset)
		if kind == "nullify": _nullify_position = panel.position
		else: _window_positions[kind] = panel.position
		if kind in ["judgment", "baguazhen"] and obs.get("judgment_display", {}).get("choosing", false): _place_judgment_choices()
		panel.accept_event()

func _layout_window_drag(panel: Panel, kind: String, folded_control: bool = false) -> void:
	if _drag_window != "" and _drag_window == str(panel.get_meta("drag_kind", "")) and _drag_window != kind: _stop_window_drag()
	panel.set_meta("drag_kind", kind)
	var handle: Control = panel.get_node_or_null("DragHandle")
	if handle == null:
		handle = Panel.new()
		handle.name = "DragHandle"
		handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
		handle.tooltip_text = "按住标题栏拖动窗口"
		handle.gui_input.connect(func(event: InputEvent): _window_drag_input(event, str(panel.get_meta("drag_kind", ""))))
		panel.add_child(handle)
		panel.move_child(handle, 0)
		handle.add_theme_stylebox_override("panel", _style(VisualTheme.RECESSED, VisualTheme.BORDER, 7))
	handle.position = Vector2(12, 8)
	handle.size = Vector2(panel.size.x - (134 if folded_control else 24), 34)
	_fixed_label(panel, "DragGrip", "⠿", Rect2(20, 12, 24, 28), 20, MUTED)
	var heading: Label = panel.get_node_or_null("Title")
	if heading != null:
		heading.position.x = 50
		heading.size.x = panel.size.x - (172 if folded_control else 100)
		heading.set_deferred("size", Vector2(heading.size.x, heading.size.y))
	var pos: Vector2 = _nullify_position if kind == "nullify" else _window_positions.get(kind, Vector2.INF)
	if pos != Vector2.INF:
		panel.position = _clamp_window_position(panel, pos)
		if kind == "nullify": _nullify_position = panel.position
		else: _window_positions[kind] = panel.position

func _place_judgment_choices() -> void:
	# Keep the actual suit picker clear of the moved judgment panel.
	var x: float = judgment_panel.position.x - side_root.size.x - 16
	if x < 12: x = judgment_panel.position.x + judgment_panel.size.x + 16
	side_root.position = Vector2(x, judgment_panel.position.y + 60).clamp(Vector2(12, 12), (size - side_root.size - Vector2(12, 12)).max(Vector2(12, 12)))

func _layout_nullify_fold(window: Dictionary) -> void:
	var width := judgment_panel.size.x
	var toggle: Button = judgment_panel.get_node_or_null("FoldToggle")
	if toggle == null:
		toggle = _button(judgment_panel, "", _toggle_nullify_fold, Vector2(92, 28))
		toggle.name = "FoldToggle"
		toggle.add_theme_font_size_override("font_size", 14)
		toggle.add_theme_color_override("font_color", GOLD)
		for state_name in ["normal", "hover", "pressed", "focus"]:
			var surface: StyleBoxFlat = _style(VisualTheme.RECESSED, VisualTheme.BORDER, 7) if state_name == "normal" else toggle.get_theme_stylebox(state_name).duplicate()
			surface.content_margin_top = 3
			surface.content_margin_bottom = 3
			toggle.add_theme_stylebox_override(state_name, surface)
		toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.text = "▾ 展开" if _nullify_collapsed else "▴ 收起"
	toggle.tooltip_text = "展开无懈结算记录" if _nullify_collapsed else "收起详细记录，保留目标与响应操作"
	toggle.position = Vector2(width - 110, 12)
	toggle.size = Vector2(92, 28)
	# Keep the existing nodes mounted: folding preserves both history scroll and
	# the current response draft, including through other players' counterspells.
	for node_name in ["Condition", "RespondingTo", "HistoryTitle", "NullifyHistory", "ExpectedEffect"]:
		judgment_panel.get_node(NodePath(node_name)).visible = not _nullify_collapsed
	judgment_panel.size.y = 206 if _nullify_collapsed else 330
	_layout_window_drag(judgment_panel, "nullify", true)
	var intent: Label = judgment_panel.get_node("UseEffect")
	intent.position.y = 116 if _nullify_collapsed else 248
	intent.add_theme_font_size_override("font_size", 14)
	var responses: Control = judgment_panel.get_node_or_null("Responses")
	if responses != null: responses.position.y = 158 if _nullify_collapsed else 278
	if _nullify_collapsed: _reset_nullify_hover()

func _judgment_card(parent: Node, face: Dictionary, pos: Vector2, caption: String, owner: int = -1, node_name: String = "") -> void:
	var card_name := node_name if node_name != "" else "JudgmentCard" if caption == "判定牌" else "EffectCard"
	var card: Panel = parent.get_node_or_null(NodePath(card_name))
	if face.is_empty():
		if card != null: card.hide()
		return
	if card == null:
		card = Panel.new()
		card.name = card_name
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.CARD, GOLD))
		parent.add_child(card)
	card.position = pos
	card.size = Vector2(112, 156)
	card.show()
	var suit := int(face.get("suit", -1))
	var rank := int(face.get("rank", -1))
	var ink := VisualTheme.CARD_RED if suit in [1, 3] else VisualTheme.CARD_INK
	var ranks := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
	var mark: String = (["♠", "♥", "♣", "♦"][suit] if suit in range(4) else "无花色") + " " + (ranks[rank] if rank in range(1, 14) else "无点数")
	_fixed_label(card, "SuitRank", mark, Rect2(10, 8, 92, 26), 18, ink)
	var title := _fixed_label(card, "CardName", _card_name(face), Rect2(8, 44, 96, 66), 22, ink)
	title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if owner > 0:
		var owner_label := _fixed_label(card, "Owner", _settlement_player(owner), Rect2(6, 109, 100, 16), 11, ink)
		owner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		owner_label.show()
	elif card.has_node("Owner"): card.get_node("Owner").hide()
	_fixed_label(card, "Caption", caption, Rect2(8, 126, 96, 20), 13, VisualTheme.CARD_MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _judgment_note(state: Dictionary) -> String:
	if state.get("confirming", false):
		return "是否发动八卦阵？发动后翻出一张判定牌。" if _choices_visible() else "等待 %s 决定是否发动八卦阵。" % _settlement_player(int(state.seat))
	if state.get("no_result", false): return "牌堆无可用牌，本次判定无结果。"
	if state.get("choosing", false): return "判定牌已翻出，请选择本次判定的花色%s。" % ("与点数" if state.get("need_rank", false) else "")
	var face: Dictionary = state.get("face", {})
	var suit := int(face.get("suit", -1))
	var rank := int(face.get("rank", -1))
	match str(state.get("trick_face", {}).get("definition_id", "")):
		"lebusishu": return "判定结果：红桃，不跳过出牌阶段。" if suit == 1 else "判定结果：非红桃，跳过出牌阶段。"
		"bingliangcunduan": return "判定结果：梅花，不跳过摸牌阶段。" if suit == 2 else "判定结果：非梅花，跳过摸牌阶段。"
		"shandian": return "判定结果：黑桃 2–9，受到 3 点雷电伤害。" if suit == 0 and rank >= 2 and rank <= 9 else "判定结果：闪电未触发，传至下家判定区。"
	if state.get("reason", "") == "baguazhen": return "判定结果：红色，视为打出一张闪。" if suit in [1, 3] else "判定结果：黑色，请继续选择是否打出闪。"
	return "判定完成。"

func _result_holding() -> bool:
	# A completed nullify display must not delay the pool choice it unlocked.
	if _harvest_choice_pending() and _judgment_result.get("nullify_result", false): return false
	return _judgment_hold > 0 and obs.get("judgment_display", {}).is_empty()

func _settlement_player(seat: int) -> String:
	return "%d号 %s" % [_seat_number(seat), _harvest_player_name(seat)] if seat > 0 else "无来源"

func _judgment_condition(face: Dictionary, reason: String = "") -> String:
	match str(face.get("definition_id", "")):
		"lebusishu": return "判定条件：红桃不跳过出牌；其他花色跳过出牌。"
		"bingliangcunduan": return "判定条件：梅花不跳过摸牌；其他花色跳过摸牌。"
		"shandian": return "判定条件：黑桃 2–9（含边界）受 3 点雷电伤害；其他结果传至下家。"
	if reason == "baguazhen": return "判定条件：红色视为打出闪；黑色继续询问手牌闪。"
	return ""

func _suspended_note() -> String:
	var labels: Array = []
	for window in obs.get("suspended_nullify_windows", []):
		var label := "%s → %d号" % [_card_name(window.trick_face), _seat_number(int(window.target_seat_id))]
		if int(window.depth) > 0: label += "（响应%d号的无懈）" % _seat_number(int(window.source_seat_id))
		labels.append(label)
	return "外层暂停：" + "；".join(labels) + "。插入结算结束后恢复。" if not labels.is_empty() else ""

func _render_nullify_history(window: Dictionary, settled: bool, previous_scroll: int = -1) -> void:
	var width := judgment_panel.size.x
	_fixed_label(judgment_panel, "HistoryTitle", "无懈结算记录 · %d 张" % window.get("history", []).size(), Rect2(18, 154, width - 36, 18), 13, GOLD)
	var scroll: ScrollContainer = judgment_panel.get_node_or_null("NullifyHistory")
	if scroll == null:
		scroll = ScrollContainer.new()
		scroll.name = "NullifyHistory"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		judgment_panel.add_child(scroll)
		var content := VBoxContainer.new()
		content.name = "Entries"
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(content)
	scroll.position = Vector2(18, 174)
	scroll.size = Vector2(width - 36, 44)
	var list: VBoxContainer = scroll.get_node("Entries")
	var count: int = window.get("history", []).size()
	for child in list.get_children():
		if child.name == "Empty" and count > 0 or child.name != "Empty" and int(str(child.name).trim_prefix("Layer")) > count:
			list.remove_child(child)
			child.queue_free()
	if count == 0 and not list.has_node("Empty"):
		_label(list, "尚无人使用无懈。", 13, MUTED).name = "Empty"
	for index in range(window.get("history", []).size()):
		var entry: Dictionary = window.history[index]
		var against := "原锦囊" if int(entry.parent_scope_id) == int(window.root_scope_id) else "%d号的无懈" % _seat_number(int(entry.against_seat_id))
		var status := "已被抵消" if entry.nullified else "结算完成" if settled or entry.state != "OPEN" else "等待反无懈" if int(entry.scope_id) == int(window.scope_id) else "等待子层结算"
		var node_name := "Layer%d" % (index + 1)
		var value := "%d. %s → %s · %s" % [index + 1, _settlement_player(int(entry.source_seat_id)), against, status]
		var color: Color = MUTED if entry.nullified else JADE
		var label: Label = list.get_node_or_null(NodePath(node_name))
		if label == null:
			label = _label(list, value, 13, color)
			label.name = node_name
		if label.text != value: label.text = value
		if label.get_theme_color("font_color") != color: label.add_theme_color_override("font_color", color)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x = width - 56
	# Long chains remain accessible and open at their newest public use.
	if previous_scroll < 0: scroll.set_deferred("scroll_vertical", 100000)

func _nullify_context(window: Dictionary) -> String:
	var source := _settlement_player(int(window.trick_source_seat_id))
	var target := _settlement_player(int(window.target_seat_id))
	if window.trick_face.get("definition_id", "") == "jiedaosharen":
		return "%s 使用借刀杀人\n出杀者：%s → 被杀者：%s" % [source, target, _settlement_player(int(window.get("forced_slash_target_seat_id", -1)))]
	return "%s 使用 %s\n当前目标：%s（%d/%d）" % [source, _card_name(window.trick_face), target, int(window.target_index), int(window.target_count)]

func _render_judgment(_force: bool = false) -> void:
	if judgment_root == null: return
	# Once all three results are available, keep the aggregate result alone.
	# A queued single-card animation may still belong to an earlier judgment.
	if page == "table" and not obs.get("longgong_judgments", []).is_empty():
		judgment_root.hide()
		recent_root.hide()
		return
	var window: Dictionary = obs.get("nullify_window", {})
	var state: Dictionary = obs.get("judgment_display", {})
	if state.is_empty() and _judgment_hold > 0:
		state = _judgment_result
		window = {}
	if state.is_empty() and window.is_empty():
		state = _baguazhen_confirmation(obs.get("pending_request", {}))
	var settled: bool = bool(state.get("nullify_result", false))
	if settled: window = state.get("window", {})
	var suspended := _suspended_note()
	judgment_root.visible = page == "table" and (not window.is_empty() or not state.is_empty() or suspended != "")
	recent_root.visible = page == "table" and (not judgment_root.visible or window.is_empty() and state.is_empty())
	if not judgment_root.visible:
		_reset_nullify_hover()
		if _drag_window in ["nullify", "judgment", "baguazhen"]: _stop_window_drag()
		# Keep the mounted controls until the next mode needs them. Hiding a completed
		# display must not invalidate references or allocate a fresh panel next time.
		_judgment_render_key = ""
		_nullify_history_key = ""
		return
	var request: Dictionary = obs.get("pending_request", {})
	var key := str([window, state, suspended, request, draft, _nullify_selecting_request, _nullify_collapsed, model.autoplay, size])
	# All visual inputs, including size and the current request ID, are in key.
	# A table/hand refresh must not rebuild an unchanged settlement panel.
	if key == _judgment_render_key:
		# Table/layout refreshes can reset this position without changing judgment.
		if window.is_empty() and state.get("choosing", false):
			_place_judgment_choices()
		return
	_judgment_render_key = key
	var history_ids: Array = []
	for entry in window.get("history", []): history_ids.append(int(entry.scope_id))
	var history_key := str([window.get("root_scope_id", -1), history_ids])
	var history_scroll := -1
	var mode := "nullify" if not window.is_empty() else "judgment" if not state.is_empty() else "notice"
	if mode != "nullify" or settled: _reset_nullify_hover()
	if mode != "nullify": _nullify_dragging = false
	if is_instance_valid(judgment_panel) and judgment_panel.get_parent() == judgment_root:
		var previous: ScrollContainer = judgment_panel.get_node_or_null("NullifyHistory")
		if previous != null and history_key == _nullify_history_key: history_scroll = previous.scroll_vertical
		if mode != _judgment_mode: _clear(judgment_panel)
	else:
		judgment_panel = Panel.new()
		judgment_panel.name = "JudgmentPanel"
		judgment_root.add_child(judgment_panel)
		judgment_panel.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.SURFACE, GOLD, true))
	_judgment_mode = mode
	_nullify_history_key = history_key
	judgment_panel.size = Vector2(minf(640 if not window.is_empty() else 560, size.x - 48), 330 if not window.is_empty() else 318)
	judgment_panel.position = Vector2((size.x - judgment_panel.size.x) * 0.5, maxf(116, size.y - (630 if not window.is_empty() else 628)))
	if window.is_empty() and state.is_empty():
		judgment_panel.size = Vector2(minf(820, size.x - 48), 48)
		judgment_panel.position = Vector2((size.x - judgment_panel.size.x) * 0.5, 112)
		_fixed_label(judgment_panel, "SuspendedNotice", suspended, Rect2(12, 8, judgment_panel.size.x - 24, 32), 13, GOLD)
		return
	var width := judgment_panel.size.x
	var title := "判定结果"
	var note := _judgment_note(state)
	var intent := ""
	if not window.is_empty():
		var counter := int(window.depth) > 0
		title = "无懈响应 · %s" % _card_name(window.trick_face)
		note = "%s询问 · 本次只影响当前目标。" % ("反无懈" if counter else "无懈")
		_fixed_label(judgment_panel, "EffectContext", _nullify_context(window), Rect2(18, 66, width - 36, 44), 14, JADE)
		var condition := _judgment_condition(window.trick_face)
		_fixed_label(judgment_panel, "Condition", condition if condition != "" else "无懈只抵消原锦囊对当前目标的效果。", Rect2(18, 110, width - 36, 20), 12, MUTED)
		var against := "%s 的无懈可击" % _settlement_player(int(window.source_seat_id)) if counter else "%s 的 %s" % [_settlement_player(int(window.trick_source_seat_id)), _card_name(window.trick_face)]
		_fixed_label(judgment_panel, "RespondingTo", "正在响应：" + against if not settled else "本目标的无懈窗口已结束。", Rect2(18, 132, width - 36, 20), 13, GOLD)
		_render_nullify_history(window, settled, history_scroll)
		var expected := "后续无人再出无懈：原锦囊%s。" % ("生效，继续判定" if window.expected_effective and window.delayed else "生效" if window.expected_effective else "失效")
		intent = "你的无懈若生效：%s原锦囊效果。" % ("恢复" if window.use_effective else "抵消")
		if settled:
			title = "无懈结算 · " + ("锦囊已失效" if window.trick_nullified else "锦囊未被抵消")
			expected = "结算结果：原锦囊%s。" % ("失效" if window.trick_nullified else "未被抵消，继续判定" if window.delayed else "未被抵消，继续结算")
			intent = "本目标无懈链已结算；其他目标继续各自询问。"
			var next_window: Dictionary = obs.get("nullify_window", {})
			if not next_window.is_empty() and int(next_window.root_scope_id) != int(window.root_scope_id):
				intent = "接下来：%s → %s，继续无懈询问。" % [_card_name(next_window.trick_face), _settlement_player(int(next_window.target_seat_id))]
		elif window.get("resolving", false):
			expected = "响应已提交，原锦囊效果等待后续结算。"
			intent = "正在结算已提交的响应，随后继续询问。"
		elif not _choices_visible():
			intent = "等待 %s 决定是否%s。" % [_settlement_player(int(window.responding_seat_id)), "让原锦囊生效" if window.use_effective else "让原锦囊失效"]
		_fixed_label(judgment_panel, "ExpectedEffect", expected, Rect2(18, 224, width - 36, 20), 13, JADE)
		_fixed_label(judgment_panel, "UseEffect", intent, Rect2(18, 248, width - 36, 24), 14, GOLD)
		if suspended != "": judgment_panel.get_node("Condition").text = suspended
	else:
		var bagua: bool = state.get("reason", "") == "baguazhen"
		title = "%d号 · %s" % [_seat_number(int(state.get("seat", 1))), "八卦阵判定" if bagua else "判定结果"]
		var trick: Dictionary = state.get("trick_face", {})
		_judgment_card(judgment_panel, trick, Vector2(width * 0.5 - (56 if state.get("confirming", false) else 132), 76), "判定防具" if bagua else "判定锦囊")
		_judgment_card(judgment_panel, state.get("face", {}), Vector2(width * 0.5 + (20 if not trick.is_empty() else -56), 76), "判定牌")
		_fixed_label(judgment_panel, "Condition", _judgment_condition(trick, str(state.get("reason", ""))), Rect2(16, 238, width - 32, 24), 12, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if suspended != "": _fixed_label(judgment_panel, "SuspendedNotice", suspended, Rect2(16, 275, width - 32, 22), 12, GOLD)
		elif judgment_panel.has_node("SuspendedNotice"): judgment_panel.get_node("SuspendedNotice").hide()
	_fixed_label(judgment_panel, "Title", title, Rect2(18, 12, width - 36, 28), 21, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fixed_label(judgment_panel, "Prompt", note, Rect2(16, 45, width - 32, 25), 14, JADE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if window.is_empty():
		_layout_window_drag(judgment_panel, "baguazhen" if state.get("reason", "") == "baguazhen" else "judgment")
		if state.get("choosing", false): _place_judgment_choices()
	var row: HBoxContainer = judgment_panel.get_node_or_null("Responses")
	if state.get("confirming", false) and _choices_visible() and _is_baguazhen(request):
		if row == null:
			row = HBoxContainer.new()
			row.name = "Responses"
			row.position = Vector2(24, 272)
			row.add_theme_constant_override("separation", 12)
			judgment_panel.add_child(row)
		row.set_meta("request_id", str(request.get("request_id", "")))
		if not row.has_node("BaguaYes"):
			var yes := _button(row, "发动八卦阵", func(): _baguazhen_reply(str(row.get_meta("request_id", "")), true), Vector2(244, 34))
			yes.name = "BaguaYes"
			var no := _button(row, "不发动 · 自行出闪", func(): _baguazhen_reply(str(row.get_meta("request_id", "")), false), Vector2(244, 34))
			no.name = "BaguaNo"
		return
	if window.is_empty() or settled or not _choices_visible() or not _is_nullify(request):
		if row != null:
			row.set_meta("request_id", "")
			judgment_panel.remove_child(row)
			row.queue_free()
		if not window.is_empty(): _layout_nullify_fold(window)
		return
	if row == null:
		row = HBoxContainer.new()
		row.name = "Responses"
		row.position = Vector2(24, 278)
		row.add_theme_constant_override("separation", 12)
		judgment_panel.add_child(row)
	var request_id := str(request.get("request_id", ""))
	row.set_meta("request_id", request_id)
	var selecting := _nullify_selecting(request)
	var obsolete: Button = row.get_node_or_null("Yes" if selecting else "Use")
	if obsolete != null:
		row.remove_child(obsolete)
		obsolete.queue_free()
	if not _nullify_selecting(request):
		var yes: Button = row.get_node_or_null("Yes")
		if yes == null:
			yes = _button(row, "是 · 选择无懈可击", func(): _nullify_yes(str(row.get_meta("request_id", ""))), Vector2(202, 32))
			yes.name = "Yes"
			row.move_child(yes, 0)
		yes.disabled = request.get("card_candidates", []).is_empty()
		yes.text = "无可用的无懈可击" if yes.disabled else "是 · 选择无懈可击"
	else:
		var use: Button = row.get_node_or_null("Use")
		if use == null:
			use = _button(row, "使用选中的无懈可击", func(): _nullify_reply(str(row.get_meta("request_id", "")), true), Vector2(202, 32))
			use.name = "Use"
			row.move_child(use, 0)
		use.disabled = draft.get("card_ids", []).size() != 1
		judgment_panel.get_node("UseEffect").text = intent + "请选择下方手牌。"
	if not row.has_node("No"):
		var no := _button(row, "否 · 放弃响应", func(): _nullify_reply(str(row.get_meta("request_id", "")), false), Vector2(168, 32))
		no.name = "No"
		no.tooltip_text = "仅跳过你的响应，继续询问其他玩家；不代表原锦囊已经生效或失效。"
	if not row.has_node("PassRemaining"):
		var skip := _button(row, "此锦囊后续选否", func(): _nullify_pass_remaining(str(row.get_meta("request_id", ""))), Vector2(198, 32))
		skip.name = "PassRemaining"
		skip.tooltip_text = "本次选否；仅在这张锦囊的本次结算中，后续无懈及反无懈自动选否。牌效轮到自己时仍会询问；其他锦囊照常询问。"
	_layout_nullify_fold(window)

func _is_target_pick(request: Dictionary) -> bool:
	return request.get("kind_token", "") == "CHOOSE_OPTION" and request.get("context", {}).get("reason", "") in ["effect_dismantle_pick", "effect_snatch_pick", "hanbingjian_pick"]

func _render_target_pick(force: bool = false) -> void:
	if target_pick_root == null: return
	var request: Dictionary = obs.get("pending_request", {})
	target_pick_root.visible = page == "table" and _is_target_pick(request) and _choices_visible()
	if not target_pick_root.visible:
		if not _target_pick_render_key.is_empty(): _clear(target_pick_root)
		_target_pick_render_key = ""
		target_pick_buttons.clear()
		return
	var key := str([render_key, request, size])
	if not force and key == _target_pick_render_key: return
	_target_pick_render_key = key
	_clear(target_pick_root)
	target_pick_buttons.clear()
	var target := int(request.get("context", {}).get("target_seat_id", -1))
	var player: Dictionary = {}
	for row in obs.get("players", []):
		if int(row.seat_id) == target: player = row
	var request_id := str(request.get("request_id", ""))
	var options: Array = request.get("options", [])
	# Anonymous backs depend only on public hand count. They never carry a
	# hidden entity ID or face; each submits the existing blind-hand action.
	var hand_count := int(player.get("hand_count", 0)) if options.has("random_hand") else 0
	var columns := maxi(1, mini(7, int((size.x - 128) / 116)))
	var width := minf(860, size.x - 48)
	var visible_rows := mini(2, maxi(1, ceili(float(hand_count) / columns)))
	var hand_height := 28 + visible_rows * 158 if hand_count > 0 else 50
	var public_height := 0
	for zone in ["equipment", "judgment", "treasure"]:
		var count: int = player.get(zone, []).size()
		if count > 0: public_height += 36 + ceili(float(count) / columns) * 74
	var height := minf(128 + hand_height + public_height, size.y - 100)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.22, 0.24, 0.22, 0.38)
	target_pick_root.add_child(shade)
	target_pick_panel = Panel.new()
	target_pick_panel.name = "TargetPickPanel"
	target_pick_panel.size = Vector2(width, height)
	target_pick_panel.position = (size - target_pick_panel.size) * 0.5
	target_pick_panel.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.SURFACE, GOLD, true))
	target_pick_root.add_child(target_pick_panel)
	var reason: String = request.context.reason
	var effect: String = {"effect_dismantle_pick": "过河拆桥", "effect_snatch_pick": "顺手牵羊", "hanbingjian_pick": "寒冰剑"}[reason]
	var verb := "获得" if reason == "effect_snatch_pick" else "弃置"
	var hint := "选择一张牌，点击后立即%s。手牌仅显示牌背。" % verb
	if reason == "hanbingjian_pick":
		hint = "点击弃置第 %d 张牌。手牌仅显示牌背。" % int(request.context.get("pick_number", 1))
	_fixed_label(target_pick_panel, "Title", "%s · %s" % [effect, _harvest_player_name(target)], Rect2(24, 16, width - 48, 32), 24, GOLD)
	_fixed_label(target_pick_panel, "Hint", hint, Rect2(24, 55, width - 48, 24), 14, JADE)
	var scroll := ScrollContainer.new()
	scroll.name = "CardScroll"
	scroll.position = Vector2(24, 92)
	scroll.size = Vector2(width - 48, height - 116)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	target_pick_panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	# Show public choices before the unbounded list of anonymous hand backs.
	# Otherwise a large hand pushes treasures completely below the viewport.
	for zone in ["treasure", "equipment", "judgment"]:
		# Public faces remain visible even when the rules exclude them from
		# legal options (for example a tower with positive durability).
		var public_cards: Array = player.get(zone, [])
		if public_cards.is_empty(): continue
		_label(content, {"equipment": "装备区", "judgment": "判定区", "treasure": "宝物区"}[zone] + "（公开牌）", 16, GOLD)
		var grid := GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 10)
		content.add_child(grid)
		for face in public_cards:
			var id := int(face.card_id)
			var option := "card:%d" % id
			var selectable: bool = options.has(option)
			var unavailable := "不可选择" if reason == "effect_snatch_pick" else "不可弃置"
			var text := _card_text(id).replace(" · ", "\n").replace(" ", "\n")
			if not selectable: text += "\n" + unavailable
			var button := _button(grid, text, func(): _target_pick_clicked(option, request_id), Vector2(104, 64))
			button.name = "PublicCard%d" % id
			button.disabled = not selectable
			button.add_theme_color_override("font_disabled_color", MUTED)
			button.add_theme_font_size_override("font_size", 14)
			button.tooltip_text = _card_text(id) + ("\n点击%s此牌" % verb if selectable else "\n" + unavailable)
			target_pick_buttons.append(button)
	_label(content, "手牌 · %d 张（暗牌）" % hand_count, 16, GOLD)
	if hand_count == 0: _label(content, "该角色没有手牌，请选择上方的公开牌。", 14, MUTED)
	var backs := GridContainer.new()
	backs.name = "HandBacks"
	backs.columns = columns
	backs.add_theme_constant_override("h_separation", 12)
	backs.add_theme_constant_override("v_separation", 10)
	content.add_child(backs)
	for index in range(hand_count):
		var button := _button(backs, "暗手牌", func(): _target_pick_clicked("random_hand", request_id), Vector2(104, 148))
		button.name = "HandBack%d" % (index + 1)
		button.tooltip_text = "暗手牌 · 点击%s一张" % verb
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color(0, 0, 0, 0))
		button.add_theme_stylebox_override("normal", _hero_surface(VisualTheme.RAISED, VisualTheme.BORDER))
		button.add_theme_stylebox_override("hover", _hero_surface(VisualTheme.HOVER, GOLD, true))
		button.add_theme_stylebox_override("pressed", _hero_surface(VisualTheme.PRESSED, GOLD, true))
		var art := CardBack.new()
		art.name = "CardBack"
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.add_child(art)
		var title := _fixed_label(button, "BackTitle", "三\n国\n杀", Rect2(34, 32, 36, 78), 20, GOLD)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		target_pick_buttons.append(button)

func _target_pick_clicked(option: String, request_id: String) -> void:
	# Refresh the projection before validating, so detached buttons cannot act
	# on a later request, a new game, or an AI-controlled turn.
	obs = model.view()
	var request: Dictionary = obs.get("pending_request", {})
	if page != "table" or not _choices_visible() or not _is_target_pick(request): return
	if str(request.get("request_id", "")) != request_id or not request.get("options", []).has(option): return
	_submit_ui({"option": option})

func _harvest_choice_pending() -> bool:
	var context: Dictionary = obs.get("pending_request", {}).get("context", {})
	if context.get("reason", "") != "harvest_choose": return false
	for pool in obs.get("harvest_pools", []):
		if int(pool.pool_id) == int(context.get("pool_id", 0)): return true
	return false

func _update_harvest_layer() -> void:
	if harvest_root == null or judgment_root == null or target_pick_root == null: return
	# Keep active responses and inserted choices above the persistent card pool.
	# Once selection is available, an old nullify result belongs behind it.
	var other_human_choice: bool = obs.get("pending_request", {}).get("candidates_visible", false) and not _harvest_choice_pending()
	var foreground: bool = harvest_root.visible and obs.get("nullify_window", {}).is_empty() and obs.get("judgment_display", {}).is_empty() and not other_human_choice
	if foreground:
		if harvest_root.get_index() < judgment_root.get_index(): move_child(harvest_root, judgment_root.get_index())
	elif harvest_root.get_index() > target_pick_root.get_index():
		move_child(harvest_root, target_pick_root.get_index())

func _render_harvest(force: bool = false) -> void:
	if harvest_root == null: return
	var pools: Array = obs.get("harvest_pools", [])
	harvest_root.visible = page == "table" and not pools.is_empty() and not obs.get("victory", {}).get("finished", false)
	if not harvest_root.visible:
		if _drag_window == "harvest": _stop_window_drag()
		if not _harvest_render_key.is_empty(): _clear(harvest_root)
		_harvest_render_key = ""
		harvest_buttons.clear()
		return
	var pool: Dictionary = pools[-1]
	var request: Dictionary = obs.get("pending_request", {})
	var key := str([render_key, pool, request, draft, model.autoplay, size])
	if not force and key == _harvest_render_key: return
	_harvest_render_key = key
	var visible_ids: Array = []
	for face in pool.cards: visible_ids.append(int(face.card_id))
	for id in harvest_buttons.keys():
		if visible_ids.has(id): continue
		var old: Button = harvest_buttons[id]
		old.get_parent().remove_child(old)
		old.queue_free()
		harvest_buttons.erase(id)
	for face in pool.cards: faces[int(face.card_id)] = face
	var can_choose: bool = request.get("context", {}).get("reason", "") == "harvest_choose" and int(request.get("context", {}).get("pool_id", 0)) == int(pool.pool_id) and _choices_visible()
	var responding: bool = _choices_visible() and not can_choose
	var reserved: float = side_root.size.x + 24 if responding else 0.0
	var width: float = minf(112, (size.x - 140 - reserved - (pool.cards.size() - 1) * 12) / maxi(1, pool.cards.size()))
	var dimensions := Vector2(48 + pool.cards.size() * width + (pool.cards.size() - 1) * 12, 272)
	if not is_instance_valid(harvest_panel) or harvest_panel.get_parent() != harvest_root:
		harvest_panel = Panel.new()
		harvest_panel.name = "HarvestPanel"
		harvest_panel.add_theme_stylebox_override("panel", _hero_surface(VisualTheme.SURFACE, GOLD, true))
		harvest_root.add_child(harvest_panel)
	harvest_panel.size = dimensions
	harvest_panel.position = Vector2((size.x - dimensions.x - reserved) * 0.5, minf((size.y - dimensions.y) * 0.5 - 22, action_root.position.y - dimensions.y - 16))
	_fixed_label(harvest_panel, "Title", "五谷丰登", Rect2(24, 14, dimensions.x - 48, 32), 24, GOLD)
	_layout_window_drag(harvest_panel, "harvest")
	# Nullify still uses the usual response controls. Give those controls their
	# own space beside the pool, so this persistent display cannot block a reply.
	if responding:
		side_root.position = Vector2(harvest_panel.position.x + dimensions.x + 24, harvest_panel.position.y + 44)
	elif can_choose: side_root.visible = false
	var target: int = int(pool.target_seat_id)
	var status := "请选择一张牌，然后确认领取" if can_choose else "等待 %s 结算" % _harvest_player_name(target)
	_fixed_label(harvest_panel, "Progress", "%s · 已领取 %d/%d" % [status, pool.picked_by.size(), pool.cards.size()], Rect2(24, 50, dimensions.x - 48, 24), 14, JADE)
	for index in range(pool.cards.size()):
		var face: Dictionary = pool.cards[index]
		var id := int(face.card_id)
		var picked: bool = pool.picked_by.has(id)
		var selected: bool = draft.get("card_ids", []).has(id)
		var button: Button = harvest_buttons.get(id)
		if button == null:
			button = _button(harvest_panel, _card_text(id), func(): _harvest_card_clicked(id), Vector2(width, 162))
			button.name = "HarvestCard%d" % id
		button.custom_minimum_size = Vector2(width, 162)
		button.position = Vector2(24 + index * (width + 12), 88)
		button.size = Vector2(width, 162)
		button.disabled = picked or not can_choose or not request.get("card_candidates", []).has(id)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color(0, 0, 0, 0))
		var paper := VisualTheme.CARD
		button.add_theme_stylebox_override("normal", _hero_surface(paper, GOLD if selected else VisualTheme.CARD_BORDER, selected))
		button.add_theme_stylebox_override("disabled", _hero_surface(paper, VisualTheme.CARD_BORDER))
		button.add_theme_stylebox_override("hover", _hero_surface(VisualTheme.CARD_HOVER, JADE, true))
		button.add_theme_stylebox_override("pressed", _hero_surface(VisualTheme.CARD_PRESSED, GOLD, true))
		var ink := VisualTheme.CARD_RED if int(face.suit) in [1, 3] else VisualTheme.CARD_INK
		var suits := ["♠", "♥", "♣", "♦"]
		var ranks := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
		_fixed_label(button, "SuitRank", "%s %s" % [suits[int(face.suit)], ranks[int(face.rank)]], Rect2(10, 9, width - 20, 26), 20, ink)
		var title := _fixed_label(button, "CardName", _card_name(face), Rect2(8, 45, width - 16, 64), 20, ink)
		title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var shade: ColorRect = button.get_node_or_null("PickedShade")
		if picked and shade == null:
			shade = ColorRect.new()
			shade.name = "PickedShade"
			shade.color = Color(0, 0, 0, 0.60)
			shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(shade)
		if shade != null:
			shade.size = button.size
			shade.visible = picked
		var name_text := _harvest_player_name(int(pool.picked_by[id])) if picked else "已选择 · 待确认" if selected else "点击选择" if can_choose else "待领取"
		var picker := _fixed_label(button, "PickerName", name_text, Rect2(6, 116, width - 12, 36), 14, VisualTheme.ON_PRIMARY if picked else VisualTheme.CARD_MUTED)
		picker.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		picker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		picker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# The shade is added after the first render; keep reused names above it.
		button.move_child(picker, button.get_child_count() - 1)
		button.tooltip_text = _card_text(id) + ("\n由 %s 领取" % name_text if picked else "\n" + _card_help(face))
		harvest_buttons[id] = button

func _harvest_player_name(seat: int) -> String:
	for player in obs.get("players", []):
		if int(player.seat_id) == seat: return str(player.label)
	return "%d 号位" % _seat_number(seat)

func _harvest_card_clicked(card_id: int) -> void:
	var request: Dictionary = obs.get("pending_request", {})
	if not _choices_visible() or request.get("context", {}).get("reason", "") != "harvest_choose" or not request.get("card_candidates", []).has(card_id): return
	# Single-pick request: changing cards replaces the draft instead of adding an
	# invalid second card. No rule input is submitted before the confirm action.
	draft = {"card_ids": [] if draft.get("card_ids", []).has(card_id) else [card_id]}
	_refresh(true)

func _sync_plays() -> void:
	for event in model.events:
		var seq := int(event.seq)
		if seq <= play_cursor: continue
		play_cursor = seq
		var dynamic := ""
		if seq > _dynamic_floor and model.hero_dynamics_enabled and not model.autoplay:
			dynamic = HeroDynamicEffect.event_caption(event, obs, card_rules)
		if dynamic != "" and str(event.type) not in ["CARD_USED", "CARD_RESPONDED"]:
			play_queue.append({"seq": seq, "dynamic": dynamic})
		if str(event.type) == "CHARACTER_DIED" and seq > _audio_floor:
			_play_sound("death")
			continue
		if str(event.type) in ["DAMAGE_APPLIED", "HEALTH_RECOVERED"]:
			if seq > _feedback_floor and int(event.payload.get("amount", 0)) > 0:
				play_queue.append({"seq": seq, "feedback": event.payload.duplicate(true), "recovery": str(event.type) == "HEALTH_RECOVERED"})
			continue
		if str(event.type) == "PHASE_ACTION" and event.payload.get("action", "") == "trick_nullify_window_closed":
			play_queue.append({"seq": seq, "judgment": {"nullify_result": true, "window": event.payload.window.duplicate(true)}})
			continue
		if str(event.type) == "PHASE_ACTION" and event.payload.get("action", "") in ["judgment_effective", "judgment_no_result"]:
			var state: Dictionary = event.payload.duplicate(true)
			var face := {}
			for field in ["card_id", "definition_id", "suit", "rank"]:
				if state.has(field): face[field] = state[field]
			state["face"] = face
			state["seat"] = int(state.get("seat_id", 1))
			state["no_result"] = state.get("action", "") == "judgment_no_result"
			if state.no_result: state["reason"] = state.get("reason_text", state.get("reason", ""))
			play_queue.append({"seq": seq, "judgment": state})
			continue
		if str(event.type) == "PHASE_ACTION" and event.payload.get("action", "") == "huogong_reveal":
			# The publicly shown card stays in its owner's hand; no zone move is needed.
			var face: Dictionary = {}
			for key in ["card_id", "definition_id", "suit", "rank"]: face[key] = event.payload[key]
			play_queue.append({"face": face, "seat": int(event.payload.seat_id), "targets": [], "reveal": true, "seq": seq})
			continue
		if str(event.type) == "ZONE_MOVE":
			var p: Dictionary = event.payload
			var reason := str(p.get("reason", ""))
			# 只展示已进入弃牌堆且通过事件公开的牌面。
			if PUBLIC_DISCARD_CAPTIONS.has(reason) and p.get("target_zone_id", "") == "zone:discard_pile":
				for public_face in p.get("public_card_faces", []):
					var discarded_face: Dictionary = public_face
					if discarded_face.is_empty(): continue
					play_queue.append({"face": discarded_face.duplicate(true), "seat": int(p.get("source_owner", p.get("seat_id", p.get("target_seat_id", 1)))), "targets": [], "discarded": true, "reason": reason, "seq": seq})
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
		if dynamic != "": play["dynamic"] = dynamic
		if event.payload.get("skill_id", "") == "quanjian": play["quanjian_index"] = int(event.payload.get("slash_index", 0))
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
	if play.get("discarded", false):
		return "%s\n%s" % [user, PUBLIC_DISCARD_CAPTIONS[str(play.reason)]]
	if play.has("quanjian_index"):
		return "%s 拳剑 %d/5\n对 %d号" % [user, int(play.quanjian_index), _seat_number(int(play.targets[0]))]
	if play.get("reveal", false): return "%s 火攻展示" % user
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

func _dynamic_effect_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size)

func _show_play(play: Dictionary) -> void:
	if play.has("dynamic"):
		if model.hero_dynamics_enabled and not model.autoplay and int(play.seq) > _dynamic_floor:
			hero_dynamic_effect.present(str(play.dynamic), _dynamic_effect_rect())
		if not play.has("face"): return
	var audible := int(play.get("seq", 0)) > _audio_floor
	if play.has("feedback"):
		var feedback: Dictionary = play.feedback
		var seat := int(feedback.get("target_seat_id", feedback.get("seat_id", -1)))
		var style := "heal" if play.recovery else "fire" if int(feedback.get("attribute", 0)) == CardEnums.DamageAttribute.FIRE else "thunder" if int(feedback.get("attribute", 0)) == CardEnums.DamageAttribute.THUNDER else "slash"
		if seat_centers.has(seat): battle_effects.feedback(style, seat_centers[seat], int(feedback.amount), play.recovery)
		if audible: _play_sound("heal" if play.recovery else "damage")
		# Feedback keeps the user's existing pace and adds no rules-side wait.
		display_hold = minf(0.55, model.delay_ms / 1000.0) if model.effects_enabled else 0.0
		return
	if play.has("judgment"):
		_judgment_result = play.judgment.duplicate(true)
		_judgment_hold = maxf(1.8, model.delay_ms / 1000.0)
		display_hold = _judgment_hold
		_refresh(true)
		return
	_judgment_hold = 0
	if recent_cards.size() >= 3:
		var old: Dictionary = recent_cards.pop_front()
		old.node.queue_free()
	var panel := Panel.new()
	panel.size = Vector2(106, 158)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var played_style := _hero_surface(VisualTheme.CARD, GOLD, false)
	played_style.set_corner_radius_all(8)
	played_style.shadow_size = 7
	played_style.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", played_style)
	recent_root.add_child(panel)
	var face: Dictionary = play.face
	var own_seat: int = int(obs.get("observer_seat_id", 1))
	# Match the source bank's quiet AI/reveal policy and skip historical uses.
	if audible and int(play.get("seat", -1)) == own_seat and not play.get("reveal", false) and not play.get("discarded", false):
		_play_sound(BattleEffects.style_for(card_rules.get(str(face.get("definition_id", "")), face)))
	_add_card_ornament(panel, panel.size, face)
	var suits := ["♠", "♥", "♣", "♦"]
	var ranks := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
	var ink := VisualTheme.CARD_RED if int(face.suit) in [1, 3] else VisualTheme.CARD_INK
	var caption := "视为牌" if face.get("virtual", false) else "专属牌" if int(face.suit) < 0 else "%s %s" % [suits[int(face.suit)], ranks[int(face.rank)]]
	_label(panel, caption, 18, ink).position = Vector2(12, 10)
	var title := _label(panel, _card_name(face), 18, ink)
	title.position = Vector2(12, 50)
	title.size.x = 82
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var divider := ColorRect.new()
	divider.name = "UsageDivider"
	divider.position = Vector2(8, 98)
	divider.size = Vector2(90, 1)
	divider.color = Color(VisualTheme.CARD_INK, 0.18)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(divider)
	var usage := _label(panel, "", 11, VisualTheme.CARD_MUTED)
	usage.name = "UsageLabel"
	usage.position = Vector2(8, 104)
	usage.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	usage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	usage.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	usage.size = Vector2(90, 48)
	var description := _played_caption(play)
	usage.text = description.replace(" 对 ", "\n对 ").replace(" 使用", "\n使用")
	if mobile_layout:
		usage.add_theme_font_size_override("font_size", 14)
		usage.text = usage.text.replace("对 ", "对")
		usage.autowrap_mode = TextServer.AUTOWRAP_OFF
		usage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		usage.max_lines_visible = 2
		usage.clip_text = true
	usage.mouse_filter = Control.MOUSE_FILTER_PASS
	usage.tooltip_text = description
	var origin: Vector2 = hand_root.position + Vector2(hand_root.size.x * 0.5, 70) if int(play.seat) == own_seat else seat_centers.get(int(play.seat), hand_root.position)
	panel.position = origin - panel.size * 0.5
	recent_cards.append({"node": panel, "face": face, "seq": play.seq, "seat": play.seat, "reveal": play.get("reveal", false), "discarded": play.get("discarded", false)})
	position_recent_cards(true)
	var play_style := BattleEffects.style_for(card_rules.get(str(face.get("definition_id", "")), {}))
	var target_points: Array = []
	for seat in play.get("targets", []):
		if seat_centers.has(int(seat)): target_points.append(seat_centers[int(seat)])
	var landing := _public_anchor() + Vector2((recent_cards.size() - 1) * 60, 0) + panel.size * 0.5
	var deal_fx := _attach_3d_interaction(panel, BattleEffects.tint_for(play_style))
	if deal_fx != null and deal_fx.has_method("play_deal_flip"):
		deal_fx.play_deal_flip(landing.x - origin.x, 0.26)
	battle_effects.play_card(play_style, origin, landing, target_points, play.get("reveal", false))
	display_hold = model.delay_ms / 1000.0

func _add_card_ornament(parent: Control, dimensions: Vector2, face: Dictionary) -> void:
	var ornament := CardOrnament.new()
	ornament.name = "CardOrnament"
	ornament.size = dimensions
	ornament.style = BattleEffects.style_for(card_rules.get(str(face.get("definition_id", "")), {}))
	parent.add_child(ornament)

func _public_anchor() -> Vector2:
	if obs.get("players", []).size() == 5:
		var dimensions := _seat_dimensions()
		var top_bottom: float = table_root.position.y + maxf(table_root.size.y * 0.21, dimensions.y * 0.5 + 4) + dimensions.y * 0.5
		var y: float = maxf(size.y - 516, top_bottom + 34)
		var x: float = (size.x - 226) * 0.5
		if _choices_visible() and obs.get("pending_request", {}).get("kind_token", "") != "CHOOSE_ACTION" and obs.get("nullify_window", {}).is_empty() and not _is_nullify(obs.get("pending_request", {})): x = (size.x - side_root.size.x - 24 - 226) * 0.5 + side_root.size.x + 24
		elif not _selected_recast_action().is_empty() and (size.x < 1320 or size.y < 860): x = maxf(x, 546)
		return Vector2(x, y)
	var dimensions := _seat_dimensions()
	var top_bottom: float = table_root.position.y + maxf(table_root.size.y * 0.22, dimensions.y * 0.5 + 4) + dimensions.y * 0.5
	var right_seat_left: float = table_root.position.x + table_root.size.x * 0.79 - dimensions.x * 0.5
	var x: float = minf(size.x * 0.59 - 88, right_seat_left - 226 - 8)
	return Vector2(x, maxf(size.y - 476, top_bottom + 34))

func _choices_visible() -> bool:
	return obs.get("pending_request", {}).get("candidates_visible", false) and not model.autoplay and not obs.get("victory", {}).get("finished", false) and not model.auto_pass_nullify(obs)

func _place_center_regions() -> void:
	if obs.get("players", []).size() == 5:
		side_root.position = _public_anchor() - Vector2(side_root.size.x + 24, 22)
	else: side_root.position = Vector2(minf(size.x * 0.30, _public_anchor().x - side_root.size.x - 12), size.y - 498)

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
		# Stacking already conveys recency. Keep paper opaque on custom images.
		card.modulate.a = 1.0
		if animated: motion.tween_property(card, "position", target, 0.24)
		else: card.position = target

func _reset_plays() -> void:
	_close_seat_menu()
	_dynamic_floor = 0
	if is_instance_valid(hero_dynamic_effect): hero_dynamic_effect.clear_effect()
	_result_presented = false
	_audio_floor = 0
	if is_instance_valid(ui_audio): ui_audio.stop()
	_nullify_mouse_position = Vector2.INF
	_reset_nullify_hover()
	if battle_effects != null: battle_effects.clear_effects()
	_feedback_floor = 0
	_stop_window_drag()
	_window_positions.clear()
	if motion != null and motion.is_running(): motion.kill()
	play_queue.clear()
	recent_cards.clear()
	play_cursor = 0
	pending_plays.clear()
	departures.clear()
	display_hold = 0
	_judgment_result.clear()
	_judgment_hold = 0
	_nullify_selecting_request = ""
	_nullify_collapsed = false
	_nullify_position = Vector2.INF
	_nullify_dragging = false
	_judgment_render_key = ""
	_nullify_history_key = ""
	_judgment_mode = ""
	if judgment_root != null:
		_clear(judgment_root)
		judgment_root.hide()
	if recent_root != null: _clear(recent_root)
	_table_visual_key = ""
	seat_centers.clear()
	if table_root != null:
		for child in table_root.get_children():
			if str(child.name).begins_with("Seat"):
				table_root.remove_child(child)
				child.queue_free()
	if own_root != null:
		for child in own_root.get_children():
			if str(child.name).begins_with("Seat"):
				own_root.remove_child(child)
				child.queue_free()

func _open_modal(kind: String) -> void:
	_close_seat_menu()
	_stop_window_drag()
	_reset_nullify_hover()
	_clear(modal_root)
	modal_root.visible = true
	modal_kind = kind
	_counter_labels.clear()
	_counter_name_labels.clear()
	_counter_class_labels.clear()
	var shade := ColorRect.new()
	shade.color = Color(0.22, 0.24, 0.22, 0.32)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.add_child(shade)
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _close_modal())
	dialog_box = Panel.new()
	dialog_box.size = Vector2(560, 440)
	dialog_box.position = (size - dialog_box.size) * 0.5
	var dialog_style := _hero_surface(PANEL, GOLD, false)
	dialog_style.set_corner_radius_all(14)
	dialog_style.shadow_size = 16
	dialog_style.shadow_offset = Vector2(0, 8)
	dialog_style.shadow_color = Color(0.16, 0.14, 0.10, 0.24)
	dialog_box.add_theme_stylebox_override("panel", dialog_style)
	modal_root.add_child(dialog_box)
	_add_ui_ornament(dialog_box, "modal", GOLD)
	var heading: String = UI.text(kind) if kind in ["settings", "tracker", "log"] else "衣橱" if kind == "wardrobe" else "武将信息" if kind == "match_hero" else "武将资料"
	_label(dialog_box, heading, 25, GOLD).position = Vector2(24, 19)
	var close_button := _button(dialog_box, UI.text("close"), _close_modal, Vector2(78, 34))
	close_button.name = "Close"
	close_button.position = Vector2(458, 15)
	modal_content = VBoxContainer.new()
	modal_content.position = Vector2(24, 74)
	modal_content.size = Vector2(512, 340)
	modal_content.add_theme_constant_override("separation", 14)
	dialog_box.add_child(modal_content)
	if kind == "settings": _settings_content()
	elif kind == "tracker": _tracker_content()
	elif kind == "log": _log_content()
	_animate_entry(dialog_box)

func _close_modal() -> void:
	if is_instance_valid(ui_audio): ui_audio.cancel_preview()
	if background_dialog != null: background_dialog.hide()
	modal_root.visible = false
	modal_kind = ""

func _dialog_text(value: String) -> Label:
	var label := _label(modal_content, value, 14, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 500
	return label

func _settings_content() -> void:
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 8)
	modal_content.add_child(tabs)
	for tab in ["operation", "match", "background", "effects", "audio"]:
		var key: String = tab
		var caption: String = {"effects": "特效", "audio": "音效"}.get(tab, UI.text(tab))
		var button := _button(tabs, caption, func(): modal_tab = key; _open_modal("settings"), Vector2(92, 38))
		if modal_tab == key: button.theme_type_variation = "AccentButton"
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
		if mobile_layout:
			_dialog_text("手牌较多时可左右滑动；点击卡牌和目标后，再点击确认出牌。")
		else:
			_fullscreen_button = _button(modal_content, "退出全屏（F11）" if _is_fullscreen() else "全屏显示（F11）", _toggle_fullscreen, Vector2(500, 38))
			_fullscreen_button.name = "Fullscreen"
			_dialog_text("窗口放大或全屏时，卡牌、文字与按钮会一起等比例放大。")
	elif modal_tab == "audio":
		dialog_box.size.y = 570
		dialog_box.position = (size - dialog_box.size) * 0.5
		modal_content.size.y = dialog_box.size.y - 100
		modal_content.add_theme_constant_override("separation", 10)
		_label(modal_content, "选择你的交锋之声", 22, GOLD)
		var style_row := HBoxContainer.new()
		style_row.add_theme_constant_override("separation", 14)
		modal_content.add_child(style_row)
		_label(style_row, "音效风格", 16, JADE)
		var picker := OptionButton.new()
		picker.name = "SoundStyle"
		picker.custom_minimum_size = Vector2(414, 38)
		var selected_style := 0
		for index in range(AudioPalette.STYLES.size()):
			var item: Dictionary = AudioPalette.STYLES[index]
			picker.add_item(str(item.label))
			if item.id == model.sound_style: selected_style = index
		picker.select(selected_style)
		style_row.add_child(picker)
		var style_note := _dialog_text(str(AudioPalette.STYLES[selected_style].note))
		style_note.name = "SoundStyleNote"
		picker.item_selected.connect(func(index: int):
			var item: Dictionary = AudioPalette.STYLES[index]
			model.set_sound_style(str(item.id))
			ui_audio.set_style(model.sound_style)
			style_note.text = str(item.note)
			ui_audio.play("select"))
		var toggle := CheckButton.new()
		toggle.name = "SoundToggle"
		toggle.text = "启用游戏音效"
		toggle.button_pressed = model.sound_enabled
		toggle.toggled.connect(func(value: bool): model.set_sound(value, model.sound_volume); ui_audio.configure(value, model.sound_volume))
		modal_content.add_child(toggle)
		var volume_label := _label(modal_content, "音效音量  %d%%" % int(model.sound_volume * 100), 17, JADE)
		var volume := HSlider.new()
		volume.name = "SoundVolume"
		volume.min_value = 0
		volume.max_value = 100
		volume.step = 1
		volume.value = model.sound_volume * 100
		volume.custom_minimum_size = Vector2(500, 32)
		volume.value_changed.connect(func(value: float):
			model.set_sound(model.sound_enabled, value / 100)
			ui_audio.configure(model.sound_enabled, model.sound_volume)
			volume_label.text = "音效音量  %d%%" % int(value))
		modal_content.add_child(volume)
		var preview_button := _button(modal_content, "试听当前风格 · 点击 / 受伤 / 回复", func(): ui_audio.preview(), Vector2(500, 38))
		preview_button.name = "SoundPreview"
		_dialog_text("按钮、选牌与选目标即时反馈；悬停静音，战斗音效单独限频。")
	elif modal_tab == "effects":
		_label(modal_content, "云源杀 · 兵锋", 22, GOLD)
		var toggle := CheckButton.new()
		toggle.name = "BattleEffectsToggle"
		toggle.text = "出牌与结算特效"
		toggle.button_pressed = model.effects_enabled
		toggle.custom_minimum_size = Vector2(500, 42)
		toggle.toggled.connect(func(value: bool): model.set_effects_enabled(value); battle_effects.set_enabled(value))
		modal_content.add_child(toggle)
		_dialog_text("飞牌金线、兵锋刀光、火焰与雷弧，让每次出牌更有层次。")
		_dialog_text("实际受到伤害或回复体力时，武将旁显示体力变化。")
		_dialog_text("关闭后保留卡牌移动与全部操作提示。")
	elif modal_tab == "background":
		_background_content()
	else:
		var row := HBoxContainer.new()
		modal_content.add_child(row)
		_label(row, UI.text("difficulty"), 16, INK)
		level_picker = OptionButton.new()
		for value in ["普通", "困难"]: level_picker.add_item(value)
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
	dialog_box.size.y = 620
	dialog_box.position = (size - dialog_box.size) * 0.5
	modal_content.size.y = dialog_box.size.y - 100
	modal_content.add_theme_constant_override("separation", 10)
	var preview := Backdrop.new()
	preview.name = "BackgroundPreview"
	preview.custom_minimum_size = Vector2(512, 120)
	preview.set_dimming(background_preferences.dimming)
	preview.set_background(background_preferences.texture)
	modal_content.add_child(preview)
	var commands := HBoxContainer.new()
	commands.add_theme_constant_override("separation", 12)
	modal_content.add_child(commands)
	_button(commands, UI.text("upload_background"), _choose_background, Vector2(244, 38))
	_button(commands, UI.text("reset_background"), _restore_background, Vector2(244, 38))
	var dim_label := _label(modal_content, "背景压暗  %d%%" % roundi(background_preferences.dimming * 100), 16, INK)
	dim_label.name = "BackgroundDimmingLabel"
	var dim_slider := HSlider.new()
	dim_slider.name = "BackgroundDimming"
	dim_slider.min_value = 0
	dim_slider.max_value = 65
	dim_slider.step = 1
	dim_slider.value = roundi(background_preferences.dimming * 100)
	dim_slider.editable = background_preferences.texture != null
	dim_slider.custom_minimum_size = Vector2(500, 30)
	dim_slider.tooltip_text = "仅调整自定义背景：0% 保留原图亮度，数值越大越暗。"
	modal_content.add_child(dim_slider)
	_dialog_text(UI.text("background_note"))
	var status := _dialog_text(background_preferences.message if background_preferences.message != "" else
		("当前使用自定义背景。" if background_preferences.texture != null else "当前使用默认背景。"))
	status.name = "BackgroundStatus"
	dim_slider.value_changed.connect(func(value: float):
		if not background_preferences.set_dimming(value / 100):
			dim_slider.set_value_no_signal(roundi(background_preferences.dimming * 100))
		else:
			preview.set_dimming(background_preferences.dimming)
			_apply_table_background()
			dim_label.text = "背景压暗  %d%%" % roundi(background_preferences.dimming * 100)
		status.text = background_preferences.message)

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
		backdrop.table_mode = page == "table"
		backdrop.set_dimming(background_preferences.dimming)
		backdrop.set_background(background_preferences.texture if page == "table" else null)

func _update_speed_label() -> void:
	var names := ["慢", "较慢", "中等", "较快", "快"]
	speed_label.text = "%s · %s（%.2f 秒）" % [UI.text("ai_speed"), names[model.speed - 1], model.delay_ms / 1000.0]

func _tracker_content() -> void:
	_layout_tracker_dialog()
	modal_content.add_theme_constant_override("separation", 8)
	if model.runner == null:
		_dialog_text("进入牌桌后可查看本局记牌器。")
		return
	var summary := HBoxContainer.new()
	modal_content.add_child(summary)
	var caption := _label(summary, UI.text("counter_total"), 20, INK)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter_labels.append(_label(summary, "", 32, GOLD))
	_label(modal_content, UI.text("counter_suits"), 16, JADE)
	var row := HBoxContainer.new()
	row.name = "TrackerSuits"
	row.add_theme_constant_override("separation", 10)
	modal_content.add_child(row)
	for index in range(4):
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", _style(VisualTheme.RECESSED, BORDER, 8))
		row.add_child(tile)
		_counter_labels.append(_label(tile, "", 18, WARN if index in [1, 3] else INK))
	_counter_labels.append(_label(modal_content, "", 15, JADE))
	var note := _dialog_text(UI.text("counter_note"))
	note.custom_minimum_size.x = 0
	var scroll := ScrollContainer.new()
	scroll.name = "TrackerScroll"
	scroll.custom_minimum_size.y = 160
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_content.add_child(scroll)
	var groups := VBoxContainer.new()
	groups.name = "Groups"
	groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	groups.add_theme_constant_override("separation", 14)
	scroll.add_child(groups)
	var class_names := {"basic": "基本牌", "trick": "锦囊牌", "equipment": "装备牌", "treasure": "宝物牌"}
	for class_id in class_names:
		var members: Array = tracker.definitions.filter(func(definition: Dictionary): return definition.card_class == class_id)
		if members.is_empty(): continue
		var section := VBoxContainer.new()
		section.name = str(class_id)
		section.add_theme_constant_override("separation", 6)
		groups.add_child(section)
		_counter_class_labels[class_id] = _label(section, "", 18, GOLD)
		_counter_class_labels[class_id].set_meta("caption", class_names[class_id])
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 4)
		section.add_child(grid)
		for definition in members:
			var cell := PanelContainer.new()
			cell.name = str(definition.definition_id)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_stylebox_override("panel", _style(VisualTheme.RECESSED, BORDER, 6))
			grid.add_child(cell)
			var entry := HBoxContainer.new()
			cell.add_child(entry)
			var name_label := _label(entry, _card_name(definition), 16, INK)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var number := _label(entry, "", 18, JADE)
			number.name = "Count"
			number.custom_minimum_size.x = 52
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_counter_name_labels[definition.definition_id] = number
	_update_counter()

func _layout_tracker_dialog() -> void:
	dialog_box.size = Vector2(minf(760, size.x - 48), minf(660, size.y - 48))
	dialog_box.position = (size - dialog_box.size) * 0.5
	dialog_box.get_node("Close").position.x = dialog_box.size.x - 102
	modal_content.size = dialog_box.size - Vector2(48, 98)

func _update_counter() -> void:
	if _counter_labels.size() != 6: return
	var count: Dictionary = tracker.counter(model.view())
	_counter_labels[0].text = "%d 张" % count.total
	var suits := ["♠ 黑桃", "♥ 红桃", "♣ 梅花", "♦ 方块"]
	for index in range(4): _counter_labels[index + 1].text = "%s  %d" % [suits[index], count.suits[index]]
	_counter_labels[5].text = "主牌堆总数 %d 张 · 弃牌堆 %d 张" % [count.main_deck, count.discard]
	for name_id in _counter_name_labels:
		var amount := int(count.names.get(name_id, 0))
		var label: Label = _counter_name_labels[name_id]
		label.text = "%d 张" % amount
		label.add_theme_color_override("font_color", JADE if amount > 0 else MUTED)
	for class_id in _counter_class_labels:
		var label: Label = _counter_class_labels[class_id]
		label.text = "%s · 未见 %d 张" % [label.get_meta("caption"), int(count.classes.get(class_id, 0))]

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
