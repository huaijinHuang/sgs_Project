extends SceneTree
## Formal paired-seed Bot strategy experiment runner.
## Runs Comparison A (New Hard vs Baseline Hard), Comparison B (New Hard vs Uniform),
## and Comparison C (3-Tier Differentiation: Hard vs Normal vs Easy).

const Fixture = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or args[1] not in ["pilot", "validation"]:
		print("Usage: <godot> --headless --script res://tools/headless/run_f6_bot_experiment.gd <output_root> <pilot|validation> <plan_json> [shard_id] [num_shards]")
		quit(1)
		return
	var root := ProjectSettings.globalize_path(str(args[0]))
	var stage := str(args[1])
	var plan_path := ProjectSettings.globalize_path(str(args[2]))
	var shard_id: int = 0
	var num_shards: int = 1
	if args.size() >= 5:
		shard_id = int(args[3])
		num_shards = int(args[4])
	
	if not FileAccess.file_exists(plan_path):
		print("Plan file not found: ", plan_path)
		quit(1)
		return
	var plan_text := FileAccess.get_file_as_string(plan_path)
	var plan: Variant = JSON.parse_string(plan_text)
	if not plan is Dictionary or plan.get("schema") != "f6-bot-experiment-plan-1" or not plan.get(stage) is Dictionary:
		print("Invalid plan schema")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		print("Failed to create output dir: ", root)
		quit(1)
		return

	# Warmup
	var warmup_runner := Fixture.new_runner(669900, 5, 1, "new_hard", "baseline_normal")
	var warmup := Lab.run(warmup_runner)
	if warmup_runner != null: warmup_runner.close()
	if not warmup.ok:
		print("Warmup failed: ", warmup)
		quit(1)
		return
	print("Warmup succeeded.")

	var started := Time.get_ticks_usec()
	var rows: Array = []
	var failures := 0
	var total_illegal := 0
	var limit := int(plan.get("max_ticks_per_game", 12000))
	var seeds_config: Dictionary = plan[stage]

	for seats in [5, 8]:
		var all_seeds: Array = seeds_config.get(str(seats), [])
		var seed_list: Array = []
		for i in range(all_seeds.size()):
			if num_shards <= 1 or (i % num_shards) == shard_id:
				seed_list.append(all_seeds[i])
		for seed_val in seed_list:
			var s_int := int(seed_val)
			for focal in range(1, seats + 1):
				# Comparison A: New Hard vs Baseline Hard (against Baseline Normal opponents)
				for pol in ["new_hard", "baseline_hard"]:
					var r := _run_single_game(root, s_int, seats, focal, pol, "baseline_normal", "comp_a_baseline", limit)
					rows.append(r)
					if not r.ok: failures += 1
					total_illegal += r.illegal_inputs

				# Comparison B: New Hard vs Uniform (against Uniform opponents)
				for pol in ["new_hard", "uniform"]:
					var r := _run_single_game(root, s_int, seats, focal, pol, "uniform", "comp_b_uniform", limit)
					rows.append(r)
					if not r.ok: failures += 1
					total_illegal += r.illegal_inputs

				# Comparison C: Hard vs Normal vs Easy (against Baseline Normal opponents)
				for pol in ["new_normal", "new_easy"]:
					# new_hard already run in comp_a with exact same seed and opponents!
					# We run new_normal and new_easy here to complete the 3-tier triad.
					var r := _run_single_game(root, s_int, seats, focal, pol, "baseline_normal", "comp_c_tiers", limit)
					rows.append(r)
					if not r.ok: failures += 1
					total_illegal += r.illegal_inputs
			print("Completed shard=%d/%d seats=%d seed=%d failures=%d" % [shard_id, num_shards, seats, s_int, failures])

	var elapsed_total := Time.get_ticks_usec() - started
	var result_data := {
		"schema": "f6-bot-experiment-results-1",
		"stage": stage,
		"shard_id": shard_id,
		"num_shards": num_shards,
		"plan_sha256": plan_text.sha256_text(),
		"plan": plan,
		"engine": Engine.get_version_info()["string"],
		"failures": failures,
		"illegal_inputs": total_illegal,
		"total_games": rows.size(),
		"elapsed_us": elapsed_total,
		"games": rows
	}

	var out_filename: String = "results.json" if num_shards <= 1 else ("results_shard_%d.json" % shard_id)
	var out_file := FileAccess.open(root + "/" + out_filename, FileAccess.WRITE)
	if out_file == null:
		print("Failed to write ", out_filename)
		quit(1)
		return
	out_file.store_string(JSON.stringify(result_data, "\t"))
	out_file.close()

	print("Experiment stage=%s shard=%d/%d total_games=%d failures=%d illegal=%d elapsed_s=%.2f" % [stage, shard_id, num_shards, rows.size(), failures, total_illegal, elapsed_total / 1e6])
	quit(0 if failures == 0 and total_illegal == 0 else 1)

func _run_single_game(root: String, seed_val: int, seats: int, focal: int, focal_policy: String, opponent_policy: String, comparison: String, limit: int) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var runner := Fixture.new_runner(seed_val, seats, focal, focal_policy, opponent_policy)
	var row := Lab.run(runner, limit)
	var illegal: int = runner.diagnostics.size() if runner != null else 0
	
	var focal_identity := ""
	var focal_camp := ""
	if row.has("participants"):
		for p in row.participants:
			if int(p.seat) == focal:
				focal_identity = str(p.identity)
				focal_camp = str(p.camp)
				break
	if focal_identity == "" and runner != null and runner.session != null and runner.session.store != null:
		var fp: RefCounted = runner.session.store.player(focal)
		if fp != null:
			focal_identity = str(fp.identity_id)
			focal_camp = str(fp.camp_id)

	var win_camp := str(row.get("victory", {}).get("winning_camp", ""))
	var focal_win := 1 if (focal_camp != "" and focal_camp == win_camp) else 0

	var record := {
		"seed": seed_val,
		"seats": seats,
		"comparison": comparison,
		"focal_seat": focal,
		"focal_policy": focal_policy,
		"opponent_policy": opponent_policy,
		"focal_identity": focal_identity,
		"focal_camp": focal_camp,
		"winning_camp": win_camp,
		"focal_win": focal_win,
		"ticks": int(row.get("ticks", 0)),
		"turns": int(row.get("turns", 0)),
		"inputs": int(row.get("inputs", 0)),
		"events": int(row.get("events", 0)),
		"ok": bool(row.get("ok", false)),
		"illegal_inputs": illegal,
		"total_game_us": Time.get_ticks_usec() - t0,
		"decision_us": row.get("decision_us", {}),
		"tick_us": row.get("tick_us", {})
	}

	if not record.ok or illegal > 0:
		print("FAILED GAME: seats=%d seed=%d focal=%d policy=%s err=%s" % [seats, seed_val, focal, focal_policy, str(row.get("error", ""))])
		if runner != null:
			Files.write_file("%s/failed_%d_%d_%d_%s.json" % [root, seats, seed_val, focal, focal_policy], runner.export_record())

	if runner != null:
		runner.close()
	return record
