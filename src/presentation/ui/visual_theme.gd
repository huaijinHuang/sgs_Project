extends RefCounted
## 晴纸 · Warm paper tabletop surfaces, ink text and restrained bronze accents.
## Shared by the prototype, full UI, custom drawing and terminal view.
const BACKGROUND := Color("e7e4dc")
const RECESSED := Color("f1eee5")
const SURFACE := Color("f8f5ed")
const RAISED := Color("ede8dc")
const HOVER := Color("e7e1d5")
const PRESSED := Color("ded6c7")
const DISABLED := Color("e1ded6")
const BORDER := Color("aba394")
const BORDER_SOFT := Color("d0cabe")
const GOLD := Color("695132")
const GOLD_EDGE := Color("6d5230")
const GOLD_SURFACE := Color("e9ddc5")
const PRIMARY := Color("756146")
const PRIMARY_HOVER := Color("66533d")
const PRIMARY_PRESSED := Color("574633")
const ON_PRIMARY := Color("fffaf0")
const TEXT := Color("323735")
# Legacy name used by the presentation layer for body text, not a surface.
const PAPER := TEXT
const MUTED := Color("545a56")
const TEXT_DISABLED := Color("797b73")
const JADE := Color("315c50")
const DANGER := Color("8a3f37")
const SPECIAL := Color("615079")
const SELECTED := Color("dbe8df")
const SEAT_SELECTED_BORDER := Color("cda037")
const SEAT_SELECTED_SURFACE := Color("fbf6e9")
const SEAT_SELECTED_HOVER := Color("f5ecd3")
const CARD := Color("faf7ef")
const CARD_HOVER := Color("fffdf6")
const CARD_PRESSED := Color("e7dece")
const CARD_DISABLED := Color("d8d8d0")
const CARD_SELECTED := Color("e2eee5")
const CARD_BORDER := Color("b7ad99")
const CARD_INK := Color("303034")
const CARD_MUTED := Color("595953")
const CARD_RED := Color("a13e37")
const CARD_GREEN := Color("245f48")
const CARD_DISABLED_BORDER := Color("7c7c80")
const HEALTH_EMPTY := Color("c8cdc2")
const LANDSCAPE_FAR := Color("ddded4")
const LANDSCAPE_NEAR := Color("c7cdc3")
const DEFAULT_DIMMING := 0.12

static func surface(fill: Color, edge: Color, radius: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.anti_aliasing_size = 1.0
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box

static func _tactile_button(fill: Color, edge: Color, state: String, radius: int = 8) -> StyleBoxFlat:
	var box := surface(fill, edge, radius)
	if state in ["normal", "hover"]:
		box.border_width_bottom = 2
		box.shadow_color = Color(0.22, 0.19, 0.13, 0.11 if state == "normal" else 0.17)
		box.shadow_size = 3 if state == "normal" else 5
		box.shadow_offset = Vector2(0, 1.5 if state == "normal" else 2.5)
	elif state in ["pressed", "hover_pressed"]:
		box.border_width_top = 2
		box.border_width_bottom = 1
		box.shadow_size = 0
	return box

static func apply(skin: Theme) -> void:
	skin.default_font_size = 16
	skin.set_color("font_color", "Label", PAPER)
	skin.set_color("default_color", "RichTextLabel", PAPER)
	for type in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var fills := {"normal": RAISED, "hover": HOVER, "pressed": PRESSED, "hover_pressed": PRESSED, "disabled": DISABLED}
			var edges := {"normal": BORDER, "hover": GOLD, "pressed": GOLD, "hover_pressed": GOLD_EDGE, "disabled": BORDER_SOFT}
			skin.set_stylebox(state, type, _tactile_button(fills[state], edges[state], state))
		var focus := surface(Color.TRANSPARENT, GOLD_EDGE)
		focus.set_border_width_all(2)
		skin.set_stylebox("focus", type, focus)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			skin.set_color(state, type, PAPER)
		skin.set_color("font_disabled_color", type, TEXT_DISABLED)
		skin.set_color("icon_normal_color", type, MUTED)
		skin.set_color("icon_hover_color", type, GOLD_EDGE)
		skin.set_color("icon_pressed_color", type, GOLD)
		skin.set_color("icon_disabled_color", type, TEXT_DISABLED)
	skin.set_type_variation("AccentButton", "Button")
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var fill := PRIMARY_HOVER if state == "hover" else PRIMARY_PRESSED if state in ["pressed", "hover_pressed"] else PRIMARY
		var accent_box := _tactile_button(fill, GOLD_EDGE, state, 8)
		accent_box.shadow_color = Color(0.20, 0.15, 0.08, 0.22)
		skin.set_stylebox(state, "AccentButton", accent_box)
		var property: String = "font_color" if state == "normal" else "font_" + state + "_color"
		skin.set_color(property, "AccentButton", ON_PRIMARY)
	skin.set_color("font_focus_color", "AccentButton", ON_PRIMARY)
	for type in ["Panel", "PanelContainer", "PopupMenu"]:
		var panel_box := surface(SURFACE, BORDER, 10)
		panel_box.shadow_color = Color(0.22, 0.19, 0.14, 0.13)
		panel_box.shadow_size = 7 if type == "PopupMenu" else 5
		panel_box.shadow_offset = Vector2(0, 3)
		skin.set_stylebox("panel", type, panel_box)
	skin.set_stylebox("hover", "PopupMenu", surface(HOVER, Color(GOLD, 0.40), 6))
	skin.set_color("font_color", "PopupMenu", PAPER)
	skin.set_color("font_hover_color", "PopupMenu", GOLD_EDGE)
	skin.set_color("font_disabled_color", "PopupMenu", TEXT_DISABLED)
	var tooltip_box := surface(RECESSED, BORDER, 8)
	tooltip_box.shadow_color = Color(0.18, 0.16, 0.12, 0.18)
	tooltip_box.shadow_size = 7
	tooltip_box.shadow_offset = Vector2(0, 3)
	skin.set_stylebox("panel", "TooltipPanel", tooltip_box)
	skin.set_color("font_color", "TooltipLabel", PAPER)
	skin.set_font_size("font_size", "TooltipLabel", 15)
	for type in ["LineEdit", "TextEdit"]:
		skin.set_stylebox("normal", type, surface(RECESSED, BORDER, 6))
		skin.set_stylebox("focus", type, surface(SURFACE, GOLD, 6))
		skin.set_stylebox("read_only", type, surface(DISABLED, BORDER_SOFT, 6))
		skin.set_color("font_color", type, PAPER)
		skin.set_color("font_placeholder_color", type, MUTED)
		skin.set_color("caret_color", type, GOLD)
		skin.set_color("selection_color", type, Color("cbdcd1"))
	for type in ["HScrollBar", "VScrollBar"]:
		var track := surface(RECESSED, Color.TRANSPARENT, 4)
		track.content_margin_left = 4
		track.content_margin_right = 4
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		skin.set_stylebox("scroll", type, track)
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var thumb := track.duplicate()
			thumb.bg_color = GOLD if state != "grabber" else Color("979889")
			skin.set_stylebox(state, type, thumb)
	var track := surface(RECESSED, BORDER, 4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	skin.set_stylebox("slider", "HSlider", track)
	skin.set_stylebox("grabber_area", "HSlider", surface(GOLD, Color.TRANSPARENT, 4))
	skin.set_stylebox("grabber_area_highlight", "HSlider", surface(GOLD_EDGE, Color.TRANSPARENT, 4))
