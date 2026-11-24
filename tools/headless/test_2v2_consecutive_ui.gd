extends SceneTree

const Screen = preload("res://src/presentation/ui/game_ui.gd")
const Context = preload("res://tests/framework/test_context.gd")
const Cleanup = preload("res://tools/headless/ui_audio_test_cleanup.gd")

var ctx: RefCounted = Context.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	ctx.begin_suite("2v2 Consecutive Games UI Seat Integrity")
	
	for is_mobile in [false, true]:
		ctx.begin_test("30 consecutive 2v2 games on same screen (mobile=%s)" % is_mobile)
		root.content_scale_size = Vector2i.ZERO
		root.size = Vector2i(1200, 540) if is_mobile else Vector2i(1440, 900)
		
		var screen: Control = Screen.new()
		screen.mobile_layout = is_mobile
		root.add_child(screen)
		screen.qa_pause = true
		screen.set_process(false)
		screen.ui_audio.configure(false, 0)
		
		var seat_positions_seen := {}
		
		for game_idx in range(30):
			screen._return_lobby()
			await process_frame
			
			screen.setup_seed = 20261100 + game_idx * 17
			screen._begin_mode(4)
			await process_frame
			
			ctx.check(screen.model.candidates.size() > 0, "Game %d: candidates available" % game_idx)
			var hero_id: String = screen.model.candidates[0].hero_id
			screen._select_hero(hero_id)
			screen._confirm_hero()
			await process_frame
			await process_frame
			screen._layout()
			await process_frame
			
			var own_seat: int = int(screen.obs.get("observer_seat_id", 1))
			seat_positions_seen[own_seat] = true
			
			# 1. Check own_root seat nodes
			var own_seats: Array = []
			for child in screen.own_root.get_children():
				if str(child.name).begins_with("Seat"):
					own_seats.append(str(child.name))
			ctx.eq(own_seats.size(), 1, "Game %d: own_root must have exactly 1 seat button" % game_idx)
			ctx.check(own_seats.has("Seat%d" % own_seat), "Game %d: own_root seat must be Seat%d" % [game_idx, own_seat])
			
			# 2. Check table_root seat nodes
			var table_seats: Array = []
			for child in screen.table_root.get_children():
				if str(child.name).begins_with("Seat"):
					table_seats.append(str(child.name))
			ctx.eq(table_seats.size(), 3, "Game %d: table_root must have exactly 3 seat buttons, got: %s" % [game_idx, str(table_seats)])
			ctx.check(not table_seats.has("Seat%d" % own_seat), "Game %d: table_root must NOT contain human Seat%d" % [game_idx, own_seat])
			
			# 3. Check seat numbers from SeatLabel on all 4 seats
			var all_seat_buttons: Array = []
			var own_node = screen.own_root.get_node_or_null("Seat%d" % own_seat)
			if own_node != null:
				all_seat_buttons.append(own_node)
			for sname in table_seats:
				var tnode = screen.table_root.get_node_or_null(sname)
				if tnode != null:
					all_seat_buttons.append(tnode)
			
			var seat_orders: Array = []
			var hero_emblems: Array = []
			for btn in all_seat_buttons:
				var label_node: Label = btn.get_node_or_null("SeatLabel")
				if label_node != null:
					var text := label_node.text
					# text format is "%d 号 · %s" or "%d号 · %s"
					var num_str := text.split("号")[0].strip_edges()
					seat_orders.append(int(num_str))
				var art_node = btn.get_node_or_null("HeroArt")
				if art_node != null:
					var emblem_node: Label = btn.get_node_or_null("HeroEmblem")
					if emblem_node != null:
						hero_emblems.append(emblem_node.text)
			
			seat_orders.sort()
			ctx.eq(seat_orders, [1, 2, 3, 4], "Game %d: seat orders must be exactly [1, 2, 3, 4] with no duplicates, got: %s" % [game_idx, str(seat_orders)])
			
			# 4. Check heroes on players
			var heroes_in_obs: Array = []
			for player in screen.obs.players:
				heroes_in_obs.append(player.hero_id)
			var unique_heroes := {}
			for hid in heroes_in_obs:
				unique_heroes[hid] = true
			ctx.eq(unique_heroes.size(), 4, "Game %d: all 4 players must have unique heroes" % game_idx)
		
		# Ensure human got assigned to different seats across 30 games
		ctx.check(seat_positions_seen.size() >= 2, "Human player experienced multiple seat positions: %s" % str(seat_positions_seen.keys()))
		
		ctx.check(await Cleanup.dispose_screen(self, screen), "Cleaned up screen")
		ctx.end_test()
	
	for line in ctx.summary_lines():
		print(line)
	for line in ctx.failure_lines():
		print(line)
	
	quit(0 if ctx.failure_lines().is_empty() else 1)
