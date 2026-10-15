extends RefCounted
## Shared presentation tokens. No rules state or texture dependencies.
const GOLD := Color("dfbf80")
const JADE := Color("91cbb9")
const PAPER := Color("f3eddf")
const MUTED := Color("a4b8b9")

static func surface(fill: Color, edge: Color, radius: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box

static func apply(skin: Theme) -> void:
	skin.default_font_size = 16
	for type in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			var fills := {"normal": Color("192f35"), "hover": Color("29464a"), "pressed": Color("36534c"), "disabled": Color("18262d")}
			var edges := {"normal": Color("4a6567"), "hover": JADE, "pressed": GOLD, "disabled": Color("34474e")}
			skin.set_stylebox(state, type, surface(fills[state], edges[state]))
		var focus := surface(Color.TRANSPARENT, GOLD)
		focus.set_border_width_all(2)
		skin.set_stylebox("focus", type, focus)
		skin.set_color("font_color", type, PAPER)
		skin.set_color("font_hover_color", type, Color.WHITE)
		skin.set_color("font_pressed_color", type, PAPER)
		skin.set_color("font_disabled_color", type, Color("84969d"))
	skin.set_type_variation("AccentButton", "Button")
	for state in ["normal", "hover", "pressed"]:
		skin.set_stylebox(state, "AccentButton", surface(GOLD.lightened(0.12) if state == "hover" else GOLD.darkened(0.12) if state == "pressed" else GOLD, Color("f1dca8")))
		skin.set_color("font_" + ("color" if state == "normal" else state + "_color"), "AccentButton", Color("15282d"))
	skin.set_stylebox("panel", "Panel", surface(Color("142830"), Color("486368"), 12))
	skin.set_stylebox("panel", "PanelContainer", surface(Color("142830"), Color("486368"), 12))
	skin.set_stylebox("panel", "PopupMenu", surface(Color("142830"), GOLD))
	skin.set_stylebox("hover", "PopupMenu", surface(Color("29464a"), Color.TRANSPARENT, 6))
	skin.set_color("font_color", "PopupMenu", PAPER)
	skin.set_color("font_hover_color", "PopupMenu", GOLD)
	skin.set_stylebox("panel", "TooltipPanel", surface(Color("0e2028"), GOLD, 8))
	skin.set_color("font_color", "TooltipLabel", PAPER)
	skin.set_font_size("font_size", "TooltipLabel", 15)
	for type in ["LineEdit", "TextEdit"]:
		skin.set_stylebox("normal", type, surface(Color("10232b"), Color("486368"), 8))
		skin.set_stylebox("focus", type, surface(Color("142c32"), JADE, 8))
		skin.set_color("font_color", type, PAPER)
		skin.set_color("caret_color", type, GOLD)
		skin.set_color("selection_color", type, Color("36594f"))
	for type in ["HScrollBar", "VScrollBar"]:
		var track := surface(Color("12252c"), Color.TRANSPARENT, 4)
		track.content_margin_left = 4
		track.content_margin_right = 4
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		skin.set_stylebox("scroll", type, track)
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var thumb := track.duplicate()
			thumb.bg_color = JADE if state != "grabber" else Color("52716f")
			skin.set_stylebox(state, type, thumb)
	var track := surface(Color("10232b"), Color("486368"), 4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	skin.set_stylebox("slider", "HSlider", track)
	skin.set_stylebox("grabber_area", "HSlider", surface(Color("739e91"), Color.TRANSPARENT, 4))
	skin.set_stylebox("grabber_area_highlight", "HSlider", surface(GOLD, Color.TRANSPARENT, 4))
