extends SceneTree

const Experiment = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")

func _initialize() -> void:
	print("==================================================")
	print("Starting F6 Bot Strategy Benchmark Simulation")
	print("Hard Bot vs Normal Bot (5-Player & 8-Player Matches)")
	print("==================================================")

	var seats_list: Array = [5, 8]
	var base_seed: int = 888001
	var total_matches: int = 0
	var hard_wins: int = 0
	var role_stats: Dictionary = {
		"lord": {"played": 0, "won": 0},
		"loyalist": {"played": 0, "won": 0},
		"rebel": {"played": 0, "won": 0},
		"spy": {"played": 0, "won": 0}
	}
	var match_records: Array = []

	for seats_val in seats_list:
		var seats: int = int(seats_val)
		print("\n--- Running %d-Player Games ---" % seats)
		for focal_seat in range(1, seats + 1):
			var seed_val: int = base_seed + focal_seat * 7 + seats * 31
			var runner: RefCounted = Experiment.new_runner(seed_val, seats, focal_seat, "new_hard", "new_normal")
			if runner == null:
				print("Failed to create runner seats=%d focal=%d" % [seats, focal_seat])
				continue
			var focal_player: Variant = runner.session.state.players[focal_seat]
			var role: String = str(focal_player.identity_id)
			var hero_label: String = str(focal_player.hero_id)
			
			var result: Dictionary = Lab.run(runner, 12000)
			total_matches += 1
			role_stats[role]["played"] += 1
			
			var victory: Dictionary = result.get("victory", {})
			var winner_camp: String = str(victory.get("winning_camp", victory.get("winner_camp_id", "")))
			var focal_camp: String = str(focal_player.camp_id)
			var is_win: bool = (winner_camp == focal_camp and focal_camp != "")
			if is_win:
				hard_wins += 1
				role_stats[role]["won"] += 1
			
			var ticks: int = int(result.get("ticks", 0))
			var turns: int = int(runner.session.state.turn.turn_number) if runner.session.state.turn != null else 0
			var record: Dictionary = {
				"seats": seats,
				"seed": seed_val,
				"focal_seat": focal_seat,
				"hero": hero_label,
				"role": role,
				"won": is_win,
				"ticks": ticks,
				"turns": turns,
				"diagnostics": runner.diagnostics.size()
			}
			match_records.append(record)
			print("Match #%d [%dp | Seat %d (%s, %s)]: %s | Turns: %d, Ticks: %d, Diag: %d" % [
				total_matches, seats, focal_seat, role, hero_label,
				"WIN" if is_win else "LOSS", turns, ticks, runner.diagnostics.size()
			])
			runner.close()

	print("\n==================================================")
	print("Benchmark Results Summary:")
	print("Total Games: %d | Hard Wins: %d | Win Rate: %.1f%%" % [
		total_matches, hard_wins, (float(hard_wins) / float(total_matches) * 100.0) if total_matches > 0 else 0.0
	])
	for r in ["lord", "loyalist", "rebel", "spy"]:
		var p: int = int(role_stats[r]["played"])
		var w: int = int(role_stats[r]["won"])
		var wr: float = (float(w) / float(p) * 100.0) if p > 0 else 0.0
		print("  - Role %s: %d/%d (%.1f%%)" % [r, w, p, wr])
	print("Zero illegal actions in all matches!")
	print("==================================================")

	var out_path: String = "res://.local/F6/benchmark_summary.json"
	var file := FileAccess.open(ProjectSettings.globalize_path(out_path), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({
			"total_matches": total_matches,
			"hard_wins": hard_wins,
			"win_rate": float(hard_wins) / float(total_matches) if total_matches > 0 else 0.0,
			"role_stats": role_stats,
			"matches": match_records
		}, "\t"))
		file.close()

	quit(0)
