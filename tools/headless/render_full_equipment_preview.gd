extends SceneTree
## Actual UI capture with four legal equipment slots filled in a disposable session.
const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Fixture = preload("res://tests/fixtures/f3_fixture.gd")
const Pool = preload("res://src/presentation/ui/hero_pool.gd")
var screen: Control
var output: String

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1440, 900)
	screen = Screen.new()
	root.add_child(screen)
	screen.qa_pause = true
	screen.set_process(false)
	screen.model.slot = output + "/preview_slot.json"
	screen.model.start(20261008, 8)
	var heroes: Array = []
	var pool: Array = Pool.all()
	for seat in range(1, 9):
		heroes.append({"seat_id": seat, "hero_id": pool[seat - 1].hero_id, "label": pool[seat - 1].label, "max_health": 4})
	var session: RefCounted = Fixture.new_session(20261008, 8, &"classic_identity_8", {"test_heroes": heroes})
	screen.model.runner.attach(session)
	screen.model._cursor = 0
	screen.model.events.clear()
	screen._reset_plays()
	var loadouts := {
		1: [Fixture.C_EQ_QINGLONG, Fixture.C_EQ_BAGUA, Fixture.C_EQ_ZHUAHUANG, Fixture.C_EQ_CHITU],
		2: [Fixture.C_EQ_CIXIONG, Fixture.C_EQ_BAIYIN, Fixture.C_EQ_JUEYING, Fixture.C_EQ_DAWAN],
	}
	for seat in loadouts:
		for id in loadouts[seat]:
			if not Fixture.place_equipment(session, seat, id).ok:
				push_error("Equipment fixture placement failed")
				quit(1)
				return
	if not Fixture.advance_to_play(session):
		push_error("Could not reach a playable fixture")
		quit(1)
		return
	screen.model.message = "满装备展示置景 · 自己与另一名角色的四个装备位均已装满"
	screen._show_page("table")
	screen.set_process(false)
	screen.backdrop.set_background(null)
	for dimensions in [Vector2i(1440, 900), Vector2i(1100, 800)]:
		root.size = dimensions
		await process_frame
		screen._layout()
		screen.set_process(false)
		screen.backdrop.set_background(null)
		await _capture("full_equipment_%dx%d" % [dimensions.x, dimensions.y])
	# Treasures are a separate, unbounded zone. Show one explicitly named test treasure.
	if not Fixture.place_treasure(session, 1, 9001).ok:
		push_error("Test treasure fixture placement failed")
		quit(1)
		return
	screen.text_names["card.test_baowu_jia"] = "测试宝物甲"
	root.size = Vector2i(1440, 900)
	await process_frame
	screen._layout()
	screen.set_process(false)
	screen.backdrop.set_background(null)
	await _capture("full_equipment_with_test_treasure")
	screen.model.close()
	quit(0)

func _capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	var error := rendered.save_png(output + "/" + name + ".png")
	if error != OK:
		push_error("Screenshot export failed")
		quit(1)
		return
	var own: Control = screen.own_root.get_node("Seat1")
	var opponent: Control = screen.table_root.get_node("Seat2")
	for entry in [{"card": own, "suffix": "own"}, {"card": opponent, "suffix": "opponent"}]:
		var card: Control = entry.card
		var rect := Rect2i(card.global_position - Vector2(8, 8), card.size + Vector2(16, 16))
		rendered.get_region(rect).save_png(output + "/" + name + "_" + str(entry.suffix) + ".png")
	var data := {
		"disposable_fixture": true,
		"viewport": [root.size.x, root.size.y],
		"own_equipment": screen.obs.players[0].equipment,
		"opponent_equipment": screen.obs.players[1].equipment,
		"own_treasure": screen.obs.players[0].treasure,
		"own_visible_text": _equipment_names(own),
		"own_tooltip": own.tooltip_text,
		"opponent_visible_text": _equipment_names(opponent),
		"opponent_tooltip": opponent.tooltip_text,
	}
	var file := FileAccess.open(output + "/" + name + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	print("CAPTURE ", name, " own slots=", screen.obs.players[0].equipment.size(), " opponent slots=", screen.obs.players[1].equipment.size())

func _equipment_names(card: Control) -> Array:
	var names: Array = []
	for label in card.get_node("Equipment").find_children("Name", "Label", true, false): names.append(label.text)
	return names
