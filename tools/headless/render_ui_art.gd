extends "res://tools/headless/render_ui_soft_fix.gd"
## Verify readable card interiors in addition to the established outer geometry.

func _extra_checks(seats: int) -> void:
	await super._extra_checks(seats)
	screen.set_process(false)
	var original: Dictionary = screen.obs.duplicate(true)
	var before := Full.summaries(screen.model.runner.session)
	for dimensions in [Vector2i(1100, 800), Vector2i(1440, 900)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		ctx.begin_test("%d-seat card typography %dx%d" % [seats, dimensions.x, dimensions.y])
		for parent in [screen.table_root, screen.own_root]:
			for card in parent.get_children():
				if card is Button: _check_card(card)
		var hand: HBoxContainer = screen.hand_scroll.get_child(0)
		for card in hand.get_children(): _check_card(card)
		ctx.eq(Full.summaries(screen.model.runner.session), before, "reading card data leaves rules unchanged")
		ctx.end_test()
		# Override only the displayed texture, never the user's stored preference.
		screen.backdrop.set_background(null)
		await _soft_capture("art%d_default_%dx%d" % [seats, dimensions.x, dimensions.y])
		screen._apply_table_background()
		await _soft_capture("art%d_current_%dx%d" % [seats, dimensions.x, dimensions.y])
	ctx.begin_test("%d-seat public state display fixtures" % seats)
	screen.obs.players[1].health = 1
	screen.obs.players[1].flags = ["CHAINED", "DYING"]
	screen.obs.players[1].equipment = [{"definition_id": "qinglongyanyuedao"}, {"definition_id": "baguazhen"}]
	screen.obs.players[2].alive = false
	screen.obs.players[2].health = 0
	screen.selected_target = 2
	screen._render_table()
	await process_frame
	var target: Button = screen.table_root.get_node("Seat2")
	ctx.check(target.get_node("Health").text == "1/4", "low health remains numeric and visible")
	ctx.check(target.get_node("SeatState").text.contains("濒死"), "critical flags remain visible on selected target")
	ctx.check(screen.table_root.get_node("Seat3/SeatState").text == "阵亡", "dead state explicitly labeled")
	ctx.check(target.tooltip_text.contains("横置"), "full state retained in tooltip")
	for card in screen.table_root.get_children():
		if card is Button: _check_card(card)
	ctx.eq(Full.summaries(screen.model.runner.session), before, "state fixtures never mutate the session")
	await _soft_capture("art%d_state_fixture" % seats)
	ctx.end_test()
	screen.obs = original
	screen._clear_draft()
	screen._refresh(true)
	screen.set_process(true)

func _check_card(card: Control) -> void:
	var labels: Array = []
	for child in card.get_children():
		if not child is Label or not child.visible: continue
		ctx.check(_bounds(card).encloses(_bounds(child)), "card label inside frame: " + child.name)
		for previous in labels:
			ctx.check(not _bounds(previous).intersects(_bounds(child)), "card labels do not overlap: %s / %s" % [previous.name, child.name])
		labels.append(child)
		if child.name in ["HeroName", "CardName", "SuitRank", "Health", "HandCount", "SeatLabel"]:
			var font: Font = child.get_theme_font("font")
			var width := 0.0
			for line in child.text.split("\n"):
				width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, child.get_theme_font_size("font_size")).x)
			ctx.check(width <= child.size.x + 1, "essential text fits without truncation: " + child.name)
			if child.name == "HeroName": ctx.check(child.get_minimum_size().y <= child.size.y + 1, "every vertical name character fits")
