extends "res://tools/headless/run_chain_harvest_ui_tests.gd"
const Tracker = preload("res://src/presentation/ui/public_tracker.gd")
const Zones = preload("res://src/rules/zones/zone_ids.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	capture = args.has("capture")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/slot.json"
	ctx.begin_suite("public_unseen_card_tracker")
	_test_visible_counts()
	for seats in [5, 8]:
		_start(seats)
		await _test_dialog(seats)
		_test_private_draw_and_recycle(seats)
	var file := FileAccess.open(output + "/results.md", FileAccess.WRITE)
	file.store_string(ctx.to_markdown("记牌器：未见牌分类、花色、隐藏边界与滚动布局", "用户确认：公开信息推算口径", "run_tracker_ui_tests.gd"))
	file.close()
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	screen.model.close()
	quit(0 if ctx.all_passed() else 1)

func _test_visible_counts() -> void:
	ctx.begin_test("deduplicate visible faces, separate names and suits, retain zero names")
	var tracker := Tracker.new()
	var initial: Dictionary = tracker.counter({})
	ctx.eq(initial.total, 160, "complete source deck")
	ctx.eq(initial.suits, [40, 40, 40, 40], "four independent suits")
	ctx.eq(initial.names.size(), 43, "all 43 source names")
	var observation := {"discard_pile": [tracker.cards[1], tracker.cards[43]],
		"own_hand": [tracker.cards[1]], "own_hand_card_ids": [1],
		"players": [{"equipment": [tracker.cards[5]], "judgment": [tracker.cards[17]],
			"treasure": [{"card_id": 9001, "suit": -1}]}],
		"processing": [tracker.cards[21], {"card_id": -1}],
		"harvest_pools": [{"remaining_card_ids": [21, 46], "cards": [tracker.cards[46], tracker.cards[47]], "picked_by": {47: 2}}]}
	var count: Dictionary = tracker.counter(observation)
	ctx.eq(count.total, 154, "six unique source faces excluded; virtual/test cards ignored")
	ctx.eq(count.suits, [36, 38, 40, 40], "visible suits deducted once")
	ctx.eq(count.names.shandian, initial.names.shandian - 1, "discarded named card")
	ctx.eq(count.names.sha, initial.names.sha - 1, "processing named card")
	ctx.eq(count.names.tao, initial.names.tao, "picked opponent hand remains unknown")
	ctx.eq(count.classes.basic, initial.classes.basic - 1, "basic subtotal")
	ctx.eq(count.classes.trick, initial.classes.trick - 4, "trick subtotal")
	ctx.eq(count.classes.equipment, initial.classes.equipment - 1, "equipment subtotal")
	_check_totals(count)
	var all_slash: Array = Fixture.card_ids_of(&"sha")
	observation = {"own_hand_card_ids": all_slash}
	ctx.eq(tracker.counter(observation).names.sha, 0, "exhausted name remains with zero")
	observation = {"own_hand_card_ids": [21]}
	ctx.eq(tracker.counter(observation).total, 159, "own cards deducted without needing private opponents")
	ctx.end_test()

func _check_totals(count: Dictionary) -> void:
	var suits := 0
	for amount in count.suits: suits += int(amount)
	var names := 0
	for amount in count.names.values(): names += int(amount)
	var classes := 0
	for amount in count.classes.values(): classes += int(amount)
	ctx.eq(suits, count.total, "suit sum equals unseen total")
	ctx.eq(names, count.total, "name sum equals unseen total")
	ctx.eq(classes, count.total, "class sum equals unseen total")

func _test_dialog(seats: int) -> void:
	ctx.begin_test("%d seats scroll window, fixed suits, live counts and save/load" % seats)
	var session: RefCounted = screen.model.runner.session
	ctx.check(Fixture.give(session, 1, Fixture.card_ids_of(&"sha")), "own hand holds all normal slash cards")
	screen._refresh(true)
	screen._open_modal("tracker")
	ctx.eq(screen._counter_name_labels.size(), 43, "every source name displayed")
	ctx.eq(screen._counter_class_labels.size(), 3, "three source classes displayed")
	ctx.eq(screen._counter_name_labels.sha.text, "0 张", "zero entry remains readable")
	var before := Full.summaries(session)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		await process_frame
		await process_frame
		var scroll: ScrollContainer = screen.modal_content.get_node("TrackerScroll")
		ctx.check(Rect2(Vector2.ZERO, screen.size).encloses(screen.dialog_box.get_global_rect()), "window within viewport")
		ctx.check(scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "overflow scrolls vertically")
		ctx.check(not scroll.get_h_scroll_bar().visible, "no horizontal clipping or scroll")
		for label in screen._counter_labels:
			ctx.check(screen.dialog_box.get_global_rect().encloses(label.get_global_rect()), "total and suits stay inside dialog")
			ctx.check(not scroll.get_global_rect().intersects(label.get_global_rect()), "summary stays outside scrolling area")
		for section in scroll.get_node("Groups").get_children():
			for cell in section.get_child(1).get_children():
				ctx.check(cell.get_global_rect().position.x >= scroll.global_position.x, "name cell fits left edge")
				ctx.check(cell.get_global_rect().end.x <= scroll.get_global_rect().end.x, "name cell fits right edge")
				for label in cell.get_child(0).get_children():
					ctx.check(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x + 1, "full text fits: " + label.text)
		scroll.scroll_vertical = 0
		await _capture("tracker%d_%dx%d_top" % [seats, dimensions.x, dimensions.y])
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await process_frame
		ctx.check(scroll.get_global_rect().encloses(scroll.get_node("Groups").get_child(-1).get_child(1).get_child(-1).get_global_rect()), "last equipment entry reachable")
		var position := scroll.scroll_vertical
		var number: Label = screen._counter_name_labels.sha
		screen._update_counter()
		await process_frame
		ctx.eq(scroll.scroll_vertical, position, "refresh retains scroll position")
		ctx.check(screen._counter_name_labels.sha == number, "refresh reuses labels")
		await _capture("tracker%d_%dx%d_bottom" % [seats, dimensions.x, dimensions.y])
	ctx.eq(Full.summaries(session), before, "viewing and scrolling never change rules or RNG")
	var counts_before: Dictionary = screen.tracker.counter(screen.model.view())
	ctx.check(screen.model.save().ok, "save active game")
	ctx.check(screen.model.load_saved().ok, "load active game")
	ctx.eq(screen.tracker.counter(screen.model.view()), counts_before, "load reconstructs visible counts")
	screen._close_modal()
	ctx.end_test()

func _test_private_draw_and_recycle(seats: int) -> void:
	ctx.begin_test("%d seats hidden hand independence, own draw and discard reshuffle" % seats)
	var session: RefCounted = screen.model.runner.session
	var tracker := Tracker.new()
	var count: Dictionary = tracker.counter(screen.model.view())
	var unseen := int(count.total)
	ctx.check(session.zones.draw_cards(2, 1, &"tracker_test").ok, "opponent draws hidden card")
	var after: Dictionary = tracker.counter(screen.model.view())
	ctx.eq(after.names, count.names, "opponent draw does not reveal named deck composition")
	ctx.eq(after.suits, count.suits, "opponent draw does not reveal suit")
	ctx.eq(after.total, unseen, "opponent hidden hand remains part of unseen cards")
	ctx.check(session.zones.draw_cards(1, 1, &"tracker_test").ok, "observer draws known card")
	ctx.eq(tracker.counter(screen.model.view()).total, unseen - 1, "own draw excluded")
	var deck: Array = session.zones.cards_in(Zones.MAIN_DECK)
	ctx.check(session.zones.move_cards(session.zones.make_request(Zones.MAIN_DECK, Zones.DISCARD_PILE, deck, &"tracker_test")).ok, "drain deck into public discard")
	count = tracker.counter(screen.model.view())
	ctx.check(session.zones.draw_cards(2, 1, &"tracker_test").ok, "opponent draw causes discard reshuffle")
	after = tracker.counter(screen.model.view())
	ctx.eq(after.total, count.total + count.discard, "recycled discard becomes unseen again")
	ctx.eq(after.discard, 0, "discard cleared after shuffle")
	_check_totals(after)
	ctx.end_test()
