extends "res://tools/headless/render_ui_layout_fix.gd"

func _extra_checks(seats: int) -> void:
	screen.set_process(false)
	var before := Full.summaries(screen.model.runner.session)
	var original: Dictionary = screen.obs.duplicate(true)
	root.size = Vector2i(1100, 800)
	await process_frame
	screen._layout()
	screen.set_process(false)
	var source: Array = screen.obs.get("own_hand", []).duplicate(true)
	ctx.check(not source.is_empty(), "own public hand available for display fixture")
	for count in [6, 12]:
		var fixture: Array = []
		for index in range(count):
			var face: Dictionary = source[index % source.size()].duplicate(true)
			face.card_id = -100 - index
			fixture.append(face)
			screen.faces[int(face.card_id)] = face
		screen.obs.own_hand = fixture
		screen._render_hand()
		await process_frame
		await process_frame
		screen.hand_scroll.scroll_horizontal = 0
		await process_frame
		ctx.begin_test("%d-seat %d-card hand fixture" % [seats, count])
		var row: HBoxContainer = screen.hand_scroll.get_child(0)
		ctx.eq(row.get_child_count(), count, "every projected card rendered")
		if count == 6:
			for card in row.get_children():
				ctx.check(_bounds(screen.hand_scroll).encloses(_bounds(card)), "all six cards fully visible")
			ctx.check(not screen.hand_next.visible, "no overflow indicator when six cards fit")
			await _soft_capture("hand%d_six_min" % seats)
		else:
			ctx.check(screen.hand_next.visible and not screen.hand_next.disabled, "overflow has usable next button")
			ctx.check(not _bounds(screen.hand_next).intersects(_bounds(screen.hand_scroll)), "scroll control clear of card viewport")
			ctx.check(screen.hand_previous.disabled, "left edge indicated")
			await _soft_capture("hand%d_twelve_left_min" % seats)
			for index in range(3): screen.hand_next.pressed.emit()
			await process_frame
			ctx.check(screen.hand_scroll.scroll_horizontal > 0, "actual button signal scrolls hand")
			ctx.check(_bounds(screen.hand_scroll).encloses(_bounds(row.get_child(count - 1))), "last card fully visible at right end")
			ctx.check(screen.hand_next.disabled and not screen.hand_previous.disabled, "right edge indicated")
			var position: int = screen.hand_scroll.scroll_horizontal
			screen._render_hand()
			await process_frame
			await process_frame
			ctx.eq(screen.hand_scroll.scroll_horizontal, position, "hand refresh preserves scroll")
			await _soft_capture("hand%d_twelve_right_min" % seats)
			screen.hand_previous.pressed.emit()
			await process_frame
			ctx.check(screen.hand_scroll.scroll_horizontal < position, "previous button scrolls back")
		ctx.eq(Full.summaries(screen.model.runner.session), before, "display fixture and scroll do not mutate rules")
		ctx.end_test()
	screen.obs = original.duplicate(true)
	screen._render_hand()
	if seats == 5:
		for dimensions in [Vector2i(1100, 800), Vector2i(1440, 900)]:
			root.size = dimensions
			await process_frame
			screen._layout()
			screen.obs.pending_request.candidates_visible = false
			screen._render_table()
			screen._render_side()
			screen.position_recent_cards(false)
			ctx.begin_test("five-seat centered public plays %dx%d" % [dimensions.x, dimensions.y])
			ctx.check(not screen.side_root.visible, "AI/no-candidate display has no empty side panel")
			ctx.check(absf(screen._public_anchor().x + 113 - screen.size.x * 0.5) < 1, "public three-card group horizontally centered")
			if dimensions.y == 900: ctx.check(screen._public_anchor().y < screen.size.y - 476, "five-seat cards moved up into open central area")
			for play in screen.recent_cards:
				for child in screen.table_root.get_children():
					if child is Button: ctx.check(not _bounds(play.node).intersects(_bounds(child)), "centered public plays clear of opponents")
			await _soft_capture("table5_centered_%dx%d" % [dimensions.x, dimensions.y])
			ctx.eq(Full.summaries(screen.model.runner.session), before, "centering does not mutate rules")
			ctx.end_test()
			screen.obs = original.duplicate(true)
	root.size = Vector2i(1100, 800)
	await process_frame
	screen._layout()
	screen._open_modal("log")
	var log: RichTextLabel = screen.modal_content.get_node("PublicLogInset/PublicLog")
	var lines := PackedStringArray()
	for index in range(120):
		lines.append("%d号位使用决斗" % (index % seats + 1) if index % 7 != 0 else "%d号位使用无懈可击，响应公共锦囊；长战况文字换行后仍需完整显示，顶部和底部均保留阅读间距。" % (index % seats + 1))
	log.text = "\n".join(lines)
	for index in range(5): await process_frame
	var bar := log.get_v_scroll_bar()
	ctx.begin_test("%d-seat long wrapped log fixture" % seats)
	ctx.check(log.get_line_count() > 120, "long event lines really wrap")
	for state in ["latest", "middle", "start"]:
		if state == "middle": bar.value = bar.max_value * 0.45 + 3
		elif state == "start": bar.value = 0
		await process_frame
		var pitch: float = log.get_line_offset(1) - log.get_line_offset(0)
		ctx.check(absf(bar.value / pitch - roundf(bar.value / pitch)) < 0.01, "scroll starts on a full line: " + state)
		ctx.check(log.global_position.y - log.get_parent().global_position.y >= 12, "external top reading inset retained")
		ctx.eq(log.get_visible_line_count(), int(floorf(log.size.y / pitch)), "viewport contains only complete text rows: " + state)
		if state == "latest":
			var bottom: float = log.get_line_offset(log.get_line_count() - 1) + log.get_line_height(log.get_line_count() - 1) - bar.value
			ctx.check(bottom <= log.size.y + 1, "latest complete line remains visible")
		await _soft_capture("log%d_%s_min" % [seats, state])
	ctx.eq(Full.summaries(screen.model.runner.session), before, "opening and scrolling log preserve rules")
	ctx.end_test()
	screen._close_modal()
	screen._refresh(true)
	screen.set_process(true)

func _soft_capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(output + "/" + name + ".png")
	ctx.eq(result, OK, "soft-fix actual GPU screenshot saved")
	var data := {"viewport": [root.size.x, root.size.y], "public_anchor": [screen._public_anchor().x, screen._public_anchor().y], "fixture": true}
	if screen.modal_kind == "log":
		var log: RichTextLabel = screen.modal_content.get_node("PublicLogInset/PublicLog")
		var bar := log.get_v_scroll_bar()
		data.log = {"size": [log.size.x, log.size.y], "line_count": log.get_line_count(), "row_height": log.get_line_height(0), "pitch": log.get_line_offset(1) - log.get_line_offset(0), "scroll": bar.value, "max": bar.max_value, "page": bar.page, "step": bar.step}
	else: data.hand_scroll = screen.hand_scroll.scroll_horizontal
	layout[name] = data
	print("CAPTURE %s result=%d" % [name, result])
