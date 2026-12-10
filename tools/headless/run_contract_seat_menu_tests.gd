extends SceneTree

const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

var ctx := Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	ctx.begin_suite("移动端契约场武将菜单")
	var screen := Screen.new()
	screen.mobile_layout = true
	root.add_child(screen)
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(1144, 520)
	screen.qa_pause = true
	screen.set_process(false)
	screen.ui_audio.configure(false, 0)
	screen.model.effects_enabled = false
	screen.model.dev_heroes_enabled = false
	screen.model.slot = "res://.local/ContractSeatMenuTests/slot.json"
	await process_frame

	for own_seat in range(1, 5):
		ctx.begin_test("玩家坐 %d 号席时，所有武将牌都能打开快捷菜单" % own_seat)
		screen._return_lobby()
		var hero_id := "fangfei_xianzi" if own_seat % 2 == 0 else "qinbaisheng"
		var selected := false
		for seed_value in range(1, 65):
			if screen.model.prepare(seed_value, 4, "normal", own_seat, true) and screen.model.choose_hero(hero_id):
				selected = true
				break
		ctx.check(selected, "通过正常选将选到 %s" % hero_id)
		if not selected:
			ctx.end_test()
			continue
		ctx.check(screen.model.choose_skill(screen.model.skill_candidates[0].skill_id), "选择契约技能")
		screen._confirm_hero()
		await process_frame
		ctx.eq(int(screen.obs.get("observer_seat_id", -1)), own_seat, "真人席位正确")
		for player in screen.obs.get("players", []):
			var seat := int(player.seat_id)
			var parent: Control = screen.own_root if seat == own_seat else screen.table_root
			var card: Button = parent.get_node("Seat%d" % seat)
			await _tap(card)
			var opened: bool = screen.seat_menu.visible and screen._seat_menu_id == seat
			ctx.check(opened, "点击 %d 号席打开对应菜单" % seat)
			if not opened: continue
			var wardrobe: Button = screen.seat_menu.get_node("Wardrobe")
			var has_wardrobe: bool = player.hero_id == "fangfei_xianzi"
			ctx.eq(wardrobe.disabled, not has_wardrobe, "衣橱可用性对应武将")
			if has_wardrobe:
				await _tap(wardrobe)
				ctx.eq(screen.modal_kind, "wardrobe", "%d 号席的衣橱入口可触发" % seat)
				await _tap(screen.dialog_box.get_node("Close"))
				await _tap(card)
				ctx.check(screen.seat_menu.visible and screen._seat_menu_id == seat, "关闭衣橱后可再次打开对应菜单")
			await _tap(screen.seat_menu.get_node("Info"))
			ctx.eq(screen.modal_kind, "match_hero", "%d 号席的信息入口可触发" % seat)
			ctx.eq(screen._inspected_seat, seat, "信息属于点击的席位")
			if screen.modal_root.visible:
				await _tap(screen.dialog_box.get_node("Close"))
		ctx.end_test()

	await Cleanup.dispose_screen(self, screen)
	for line in ctx.summary_lines(): print(line)
	for line in ctx.failure_lines(): print(line)
	quit(0 if ctx.all_passed() else 1)

func _tap(control: Control) -> void:
	await process_frame
	var point := root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event)
		await process_frame
