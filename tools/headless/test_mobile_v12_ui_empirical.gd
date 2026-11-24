extends SceneTree

const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

var ctx: RefCounted = Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _check_rect_collision(r1: Rect2, r2: Rect2) -> bool:
	return r1.intersects(r2)

func _run() -> void:
	ctx.begin_suite("Empirical Mobile 1.2 UI Adaptation Verification")
	
	var viewports := [
		Vector2i(960, 520),
		Vector2i(1200, 540),
		Vector2i(1280, 720)
	]
	
	for vp in viewports:
		ctx.begin_test("Mobile Layout on %dx%d" % [vp.x, vp.y])
		root.content_scale_size = Vector2i.ZERO
		root.size = vp
		
		var screen: Control = Screen.new()
		screen.mobile_layout = true
		root.add_child(screen)
		screen.qa_pause = true
		screen.set_process(false)
		screen.ui_audio.configure(false, 0)
		
		# 1. Test Lobby Page
		screen._show_page("lobby")
		await process_frame
		screen._layout()
		await process_frame
		
		var safe: Rect2 = screen._safe_rect()
		ctx.check(safe.size.x > 0 and safe.size.y > 0, "Safe rect valid: %s" % str(safe))
		
		var lobby_wardrobe: Button = screen.find_child("LobbyWardrobeButton", true, false)
		ctx.check(lobby_wardrobe != null, "LobbyWardrobeButton exists")
		if lobby_wardrobe != null:
			ctx.check(lobby_wardrobe.visible, "LobbyWardrobeButton visible")
			ctx.check(lobby_wardrobe.global_position.x >= safe.position.x - 1, "Wardrobe button inside safe X")
		
		# 2. Test Hero Pool Page Header Layout & Collisions
		screen._show_page("pool")
		await process_frame
		screen._layout()
		await process_frame
		
		var dynamics_btn: Control = screen.find_child("HeroDynamicsToggle", true, false)
		var pool_wardrobe_btn: Control = screen.find_child("PoolWardrobeButton", true, false)
		ctx.check(dynamics_btn != null, "Pool Dynamics Toggle exists")
		ctx.check(pool_wardrobe_btn != null, "Pool Wardrobe Button exists")
		
		# Find pool title label
		var pool_title: Label = null
		for c in screen.page_root.get_children():
			if c is Label and c.text.begins_with("武将录"):
				pool_title = c
				break
		ctx.check(pool_title != null, "Pool title exists")
		
		if dynamics_btn != null and pool_wardrobe_btn != null and pool_title != null:
			var r_dyn := Rect2(dynamics_btn.position, dynamics_btn.size)
			var r_ward := Rect2(pool_wardrobe_btn.position, pool_wardrobe_btn.size)
			var r_title := Rect2(pool_title.position, pool_title.size)
			
			ctx.check(not _check_rect_collision(r_dyn, r_ward), "Dynamics and Wardrobe do not collide: dyn=%s, ward=%s" % [str(r_dyn), str(r_ward)])
			ctx.check(not _check_rect_collision(r_ward, r_title), "Wardrobe and Title do not collide: ward=%s, title=%s" % [str(r_ward), str(r_title)])
		
		# 3. Test Selection Page for 2v2 (4 seats), 5 seats, 8 seats
		for seats in [4, 5, 8]:
			screen._return_lobby()
			await process_frame
			screen.setup_seed = 20261105 + seats
			screen._begin_mode(seats)
			await process_frame
			screen._layout()
			await process_frame
			
			ctx.check(screen.page == "select", "Mode %d entered select page" % seats)
			var identity_panel: Panel = null
			for c in screen.page_root.get_children():
				if c is Panel and c.size.y == 76:
					identity_panel = c
					break
			ctx.check(identity_panel != null, "Mode %d: identity panel exists" % seats)
			
			if identity_panel != null:
				var labels: Array = []
				for c in identity_panel.get_children():
					if c is Label:
						labels.append(c.text)
				if seats == 4:
					# 2v2 identity check
					var has_team := false
					for l in labels:
						if "龙队" in l or "虎队" in l:
							has_team = true
							break
					ctx.check(has_team, "Mode 4 (2v2) displays team name (龙队/虎队), got: %s" % str(labels))
				else:
					# Standard identity check
					var has_id := false
					for l in labels:
						if l in ["主公", "忠臣", "反贼", "内奸"]:
							has_id = true
							break
					ctx.check(has_id, "Mode %d displays identity name, got: %s" % [seats, str(labels)])
			
			# Check selection commands and selected_label collision
			var commands_box: Container = null
			var selected_lbl: Label = null
			for c in screen.page_root.get_children():
				if c is Container and c.has_node("ConfirmHeroButton"):
					commands_box = c
				elif c is Label and c.name == "SelectedHeroLabel":
					selected_lbl = c
				elif c is Label and ("已选：" in c.text or "请选择" in c.text):
					selected_lbl = c
			
			if commands_box != null and selected_lbl != null:
				var r_cmd := Rect2(commands_box.position, commands_box.size)
				var r_sel := Rect2(selected_lbl.position, selected_lbl.size)
				ctx.check(not _check_rect_collision(r_cmd, r_sel), "Selection commands and selected label do not collide: cmd=%s, sel=%s" % [str(r_cmd), str(r_sel)])
		
		# 4. Test Table UI in 2v2 (4 seats)
		screen._return_lobby()
		await process_frame
		screen.setup_seed = 9999
		screen._begin_mode(4)
		await process_frame
		var hero_id: String = screen.model.candidates[0].hero_id
		screen._select_hero(hero_id)
		screen._confirm_hero()
		await process_frame
		await process_frame
		screen._layout()
		await process_frame
		
		ctx.check(screen.page == "table", "Entered table page")
		var own_seat: int = int(screen.obs.get("observer_seat_id", 1))
		
		# Check all seat cards
		var all_seats := []
		for c in screen.own_root.get_children():
			if str(c.name).begins_with("Seat"): all_seats.append(c)
		for c in screen.table_root.get_children():
			if str(c.name).begins_with("Seat"): all_seats.append(c)
		
		ctx.eq(all_seats.size(), 4, "Total 4 seats on table in 2v2")
		for seat_btn in all_seats:
			var id_lbl: Label = seat_btn.get_node_or_null("Identity")
			ctx.check(id_lbl != null, "Seat %s has Identity label" % seat_btn.name)
			if id_lbl != null:
				ctx.check(id_lbl.text in ["龙", "虎"], "Seat %s identity text is '龙' or '虎', got: '%s'" % [seat_btn.name, id_lbl.text])
				ctx.check(id_lbl.visible, "Seat %s identity label is visible in 2v2" % seat_btn.name)
			var note_btn = seat_btn.get_node_or_null("IdentityNote")
			if note_btn != null:
				ctx.check(not note_btn.visible, "Seat %s IdentityNote guessing menu is hidden in 2v2" % seat_btn.name)
		
		# 5. Test 2v2 Victory Announcement
		var victory_obs = screen.obs.duplicate(true)
		victory_obs.victory = { "finished": true, "winning_camp": "camp_team_a" }
		screen.obs = victory_obs
		screen._render_table()
		await process_frame
		
		ctx.check(screen.phase_title != null, "Phase title exists")
		if screen.phase_title != null:
			ctx.check("龙队获胜" in screen.phase_title.text, "2v2 team_a victory text is '龙队获胜', got: '%s'" % screen.phase_title.text)
		
		victory_obs.victory = { "finished": true, "winning_camp": "camp_team_b" }
		screen.obs = victory_obs
		screen._render_table()
		await process_frame
		if screen.phase_title != null:
			ctx.check("虎队获胜" in screen.phase_title.text, "2v2 team_b victory text is '虎队获胜', got: '%s'" % screen.phase_title.text)
		
		ctx.check(await Cleanup.dispose_screen(self, screen), "Cleaned up screen on %dx%d" % [vp.x, vp.y])
		ctx.end_test()
	
	for line in ctx.summary_lines():
		print(line)
	for line in ctx.failure_lines():
		print(line)
	
	quit(0 if ctx.failure_lines().is_empty() else 1)
