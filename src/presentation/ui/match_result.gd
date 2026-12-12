extends Control
## Receives a detached terminal observation only. Never reads authoritative hands.
signal table_requested
signal log_requested
signal rematch_requested
signal lobby_requested
const Visuals = preload("res://src/presentation/ui/visual_theme.gd")
const Modes = preload("res://src/data/mode_repository.gd")
const ROLES := {"ambitious": "野心家", "lord": "主公", "loyalist": "忠臣", "rebel": "反贼", "spy": "内奸", "team_a": "龙队", "team_b": "虎队", "landlord": "地主", "farmer": "农民"}
const CAMPS := {"camp_lord": "主公阵营", "camp_rebel": "反贼阵营", "camp_spy": "内奸阵营", "camp_team_a": "龙队", "camp_team_b": "虎队", "camp_landlord": "地主", "camp_farmer": "农民"}
var observation: Dictionary = {}
var won: bool = false
var motion_enabled: bool = true
var celebration_age: float = 0.0

static func player_won(view: Dictionary) -> bool:
	var victory: Dictionary = view.get("victory", {})
	if not victory.get("finished", false): return false
	var own := int(view.get("observer_seat_id", 1))
	for row in victory.get("revealed_identities", []):
		if int(row.seat_id) == own: return str(row.camp_id) == str(victory.get("winning_camp", ""))
	return false

func present(view: Dictionary) -> void:
	observation = view.duplicate(true)
	won = player_won(observation)
	_build()

func _ready() -> void:
	name = "MatchResult"
	resized.connect(_build)
	set_process(motion_enabled)

func _process(delta: float) -> void:
	celebration_age += delta
	queue_redraw()
	if celebration_age >= 2.4: set_process(false)

func _draw() -> void:
	var center := Vector2(size.x * 0.5, 135)
	var color := Visuals.GOLD if won else Visuals.JADE
	for side in [-1, 1]:
		var x: float = center.x + side * 140
		draw_line(Vector2(x, center.y), Vector2(x + side * 150, center.y), Color(color, 0.26), 1.0, true)
		var point := Vector2(x, center.y)
		draw_colored_polygon(PackedVector2Array([point + Vector2(-4, 0), point + Vector2(0, -4), point + Vector2(4, 0), point + Vector2(0, 4)]), Color(color, 0.72))
	if not motion_enabled or celebration_age >= 2.4: return
	var t := celebration_age / 2.4
	for index in range(28):
		var angle := index * TAU / 28.0
		var direction := Vector2.from_angle(angle)
		var point := center + direction * Vector2(170 + t * 200, 52 + t * 72)
		draw_circle(point, 1.3 + index % 3 * 0.5, Color(color, sin(t * PI) * 0.55))

func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if observation.is_empty() or not observation.get("victory", {}).get("finished", false): return
	var accent := Visuals.GOLD if won else Visuals.JADE
	var width := minf(1000, size.x - 80)
	var left := (size.x - width) * 0.5
	var compact := size.y < 860
	var banner := Label.new()
	banner.name = "Outcome"
	banner.text = "胜  利" if won else "惜  败"
	banner.add_theme_font_size_override("font_size", 62 if compact else 76)
	banner.add_theme_color_override("font_color", accent)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(left, 78)
	banner.size = Vector2(width, 100)
	add_child(banner)
	var victory: Dictionary = observation.victory
	var camp := str(victory.get("winning_camp", ""))
	var caption := Label.new()
	var mode_id := StringName(observation.get("mode_id", ""))
	var mode_name := "%d 人身份局" % observation.players.size()
	if Modes.is_team_mode(mode_id):
		mode_name = "契约场" if Modes.is_contract_mode(mode_id) else "2v2 对抗"
	elif Modes.is_landlord_mode(mode_id):
		mode_name = Modes.by_id(mode_id).display_name
	caption.text = "%s获胜   /   %s   /   第 %d 轮" % ["野心家" if camp.begins_with("camp_ambitious_") else CAMPS.get(camp, camp), mode_name, int(observation.get("round", 0))]
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_color_override("font_color", Visuals.PAPER)
	caption.position = Vector2(left, 178 if compact else 190)
	caption.size = Vector2(width, 30)
	add_child(caption)
	var reason := Label.new()
	reason.name = "Reason"
	reason.text = str(victory.get("reason_text", "对局已结束"))
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason.add_theme_color_override("font_color", Visuals.MUTED)
	reason.position = Vector2(left + 30, 217 if compact else 232)
	reason.size = Vector2(width - 60, 52)
	add_child(reason)
	var panel := PanelContainer.new()
	panel.name = "Standings"
	panel.position = Vector2(left, 282 if compact else 300)
	panel.size = Vector2(width, minf(size.y - panel.position.y - 152, 74 + observation.players.size() * 50))
	var panel_box := Visuals.surface(Visuals.RECESSED, Visuals.BORDER, 12)
	panel_box.shadow_color = Color(0.20, 0.18, 0.13, 0.14)
	panel_box.shadow_size = 8
	panel_box.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", panel_box)
	add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var heading := Label.new()
	heading.text = "终局战况    /    全员身份已揭晓"
	heading.add_theme_color_override("font_color", accent)
	layout.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.name = "PlayersScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	var identities := {}
	for entry in victory.get("revealed_identities", []): identities[int(entry.seat_id)] = entry
	var players: Array = observation.players.duplicate(true)
	players.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.seat_number) < int(b.seat_number))
	for player in players:
		var identity: Dictionary = identities.get(int(player.seat_id), {})
		var winner := str(identity.get("camp_id", "")) == camp
		var own := int(player.seat_id) == int(observation.get("observer_seat_id", 1))
		var row := PanelContainer.new()
		row.name = "Player%d" % int(player.seat_id)
		row.custom_minimum_size.y = 43
		var row_box := Visuals.surface(Visuals.GOLD_SURFACE if own else Visuals.SURFACE, accent if own else Visuals.BORDER_SOFT, 6)
		if own or winner:
			row_box.border_width_left = 3
		row.add_theme_stylebox_override("panel", row_box)
		rows.add_child(row)
		var columns := HBoxContainer.new()
		columns.add_theme_constant_override("separation", 12)
		row.add_child(columns)
		_cell(columns, "%d 号" % int(player.seat_number), 60, Visuals.MUTED)
		var hero := _cell(columns, str(player.label) + (" · 你" if own else ""), 190, Visuals.PAPER)
		hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cell(columns, str(ROLES.get(identity.get("identity_id", ""), "未知")), 65, accent)
		_cell(columns, "%d / %d 体力" % [int(player.health), int(player.max_health)] if player.alive else "已阵亡", 120, Visuals.MUTED)
		_cell(columns, "获胜" if winner else "落败", 60, Visuals.GOLD if winner else Visuals.MUTED)
	var commands := HBoxContainer.new()
	commands.name = "Commands"
	commands.add_theme_constant_override("separation", 14)
	commands.position = Vector2(left, panel.position.y + panel.size.y + 24)
	add_child(commands)
	_action(commands, "再来一局", "Rematch", func(): rematch_requested.emit(), true)
	_action(commands, "查看牌桌", "ReviewTable", func(): table_requested.emit())
	_action(commands, "战况记录", "ReviewLog", func(): log_requested.emit())
	_action(commands, "返回大厅", "ReturnLobby", func(): lobby_requested.emit())

func _cell(parent: Node, value: String, width: float, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.tooltip_text = value
	label.custom_minimum_size.x = width
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _action(parent: Node, value: String, node_name: String, callback: Callable, primary: bool = false) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = value
	button.custom_minimum_size = Vector2(170, 48)
	if primary: button.theme_type_variation = "AccentButton"
	button.pressed.connect(callback)
	parent.add_child(button)
