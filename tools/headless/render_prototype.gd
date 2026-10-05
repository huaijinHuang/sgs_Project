extends SceneTree
var table: Control
func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	var seats := int(args[0]) if args.size() > 0 else 5
	var output := args[1] if args.size() > 1 else "res://.local/PrototypeQA/table%d.png" % seats
	var dimensions: PackedStringArray = args[2].split("x") if args.size() > 2 else PackedStringArray(["1440", "900"])
	root.size = Vector2i(int(dimensions[0]), int(dimensions[1]))
	root.min_size = Vector2i(1100, 800)
	var packed: PackedScene = load("res://scenes/prototype_table.tscn")
	if packed == null:
		quit(1)
		return
	table = packed.instantiate()
	root.add_child(table)
	table.qa_pause = true
	table.model.slot = "res://.local/PrototypeQA/render_slot.json"
	table.model.delay_ms = 0
	var seed_value: int = int(args[3]) if args.size() > 3 else 20261003
	table.setup_seats = seats
	table.setup_seed = seed_value
	table.seat_picker.select(1 if seats == 8 else 0)
	table.seed_input.value = seed_value
	table.model.start(seed_value, seats, "normal")
	for tick in range(3000):
		if table.model.human_waiting(): break
		table.model.step()
	table._refresh(true)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var result := img.save_png(output)
	print("SCREENSHOT seats=%d path=%s result=%d human_waiting=%s" % [seats, output, result, table.model.human_waiting()])
	table.model.close()
	quit(0 if result == OK else 1)
