extends SceneTree
## R7 formal paired-seed multi-arm experiment runner.
## Structurally equivalent to the accepted tools/headless/run_f6_bot_experiment.gd:
## same fixture/board construction, same single-game measurement, same per-shard JSON file.
## Differences: arms are driven by the pre-registered plan's "arms" array, seeds come from
## plan["stages"][stage], sharding is round-robin over the fully ordered task list, and every
## row carries its arm_id (comparison == arm_id for compatibility with the old analysis field).

const Fixture = preload("res://tests/fixtures/r7_experiment_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const Files = preload("res://src/rules/records/snapshot_codec.gd")

const PLAN_SCHEMA := "ds-r7-experiment-plan-1"
const RESULTS_SCHEMA := "ds-r7-experiment-results-1"
const STAGES := ["dev", "pilot", "validation"]
const WARMUP_SEED := 669900
## Per-game wall-clock guard (Lead requirement): a game exceeding this is recorded as a failure
## (ok=false) with a failed_*.json snapshot; it is never dropped or re-run.
const PER_GAME_TIMEOUT_SECONDS := 180

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or not (str(args[1]) in STAGES):
		print("Usage: <godot> --headless --script res://tools/headless/run_r7_bot_experiment.gd <output_root> <dev|pilot|validation> <plan_json> <shard_id> <num_shards>")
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
	if num_shards < 1 or shard_id < 0 or shard_id >= num_shards:
		print("Invalid shard request: shard_id=%d num_shards=%d" % [shard_id, num_shards])
		quit(1)
		return

	if not FileAccess.file_exists(plan_path):
		print("Plan file not found: ", plan_path)
		quit(1)
		return
	var plan_text := FileAccess.get_file_as_string(plan_path)
	var plan: Variant = JSON.parse_string(plan_text)
	if not plan is Dictionary or plan.get("schema") != PLAN_SCHEMA:
		print("Invalid plan schema (expected %s)" % PLAN_SCHEMA)
		quit(1)
		return
	var stages: Variant = plan.get("stages")
	if not stages is Dictionary or not stages.get(stage) is Dictionary:
		print("Invalid plan: stage '%s' not defined" % stage)
		quit(1)
		return
	var arms: Variant = plan.get("arms")
	if not arms is Array or (arms as Array).is_empty():
		print("Invalid plan: arms array missing or empty")
		quit(1)
		return
	var seen_arm_ids: Dictionary = {}
	for arm in arms:
		if not arm is Dictionary:
			print("Invalid plan: arm entry is not an object")
			quit(1)
			return
		var arm_id := str(arm.get("arm_id", ""))
		var focal_policy := str(arm.get("focal_policy", ""))
		var opponent_policy := str(arm.get("opponent_policy", ""))
		if arm_id == "" or focal_policy == "" or opponent_policy == "":
			print("Invalid plan: arm missing arm_id/focal_policy/opponent_policy: ", arm)
			quit(1)
			return
		if seen_arm_ids.has(arm_id):
			print("Invalid plan: duplicate arm_id ", arm_id)
			quit(1)
			return
		seen_arm_ids[arm_id] = true
		if not Fixture.is_supported_policy(focal_policy) or not Fixture.is_supported_policy(opponent_policy):
			print("Invalid plan: unsupported policy in arm %s (%s vs %s)" % [arm_id, focal_policy, opponent_policy])
			quit(1)
			return

	if DirAccess.make_dir_recursive_absolute(root) != OK:
		print("Failed to create output dir: ", root)
		quit(1)
		return

	# Warmup: proves the fixture, the v7 controller file and the session bootstrap all load.
	var warmup_runner := Fixture.new_runner(WARMUP_SEED, 5, 1, "v7_hard", "v2_normal")
	var warmup := Lab.run(warmup_runner)
	if warmup_runner != null: warmup_runner.close()
	if not warmup.get("ok", false):
		print("Warmup failed: ", warmup)
		quit(1)
		return
	print("Warmup succeeded.")

	var started := Time.get_ticks_usec()
	var limit := int(plan.get("max_ticks_per_game", 12000))
	var stage_config: Dictionary = stages[stage]

	# Sharding: every (seats, seed) group (all focal seats x all arms) stays inside ONE engine
	# process, so the paired cells are always comparable. Within each seat-count list the seed
	# index is taken modulo num_shards; the 5-seat list is shifted by num_shards/2 so the
	# 7/8 vs 8/7 seed-count surplus of the two seat lists crosses over. For the 30+30 validation
	# seeds this gives 891 / 891 / 864 / 864 games per shard (Lead-approved balanced cross rule).
	var mine: Array = []
	var seed_shift: int = 0 if num_shards <= 1 else (num_shards >> 1)
	for seats in [5, 8]:
		var all_seeds: Variant = stage_config.get(str(seats), [])
		if not all_seeds is Array:
			print("Invalid plan: seed list for seats=%d is not an array" % seats)
			quit(1)
			return
		var shard_shift: int = 0 if int(seats) == 8 else seed_shift
		for seed_index in range((all_seeds as Array).size()):
			if num_shards > 1 and ((seed_index + shard_shift) % num_shards) != shard_id:
				continue
			var seed_val: int = int(all_seeds[seed_index])
			for focal in range(1, int(seats) + 1):
				for arm in arms:
					mine.append({
						"seats": int(seats),
						"seed": seed_val,
						"focal": focal,
						"arm_id": str(arm["arm_id"]),
						"focal_policy": str(arm["focal_policy"]),
						"opponent_policy": str(arm["opponent_policy"])
					})
	if mine.is_empty():
		# Same semantics as the accepted F6 runner: a shard that owns no seeds writes an empty
		# shard file and exits successfully (coverage is validated by the merger).
		print("Shard plan: mine=0 tasks (this shard owns no seeds for stage '%s')" % stage)
	else:
		print("Shard plan: mine=%d tasks (grouped seed sharding, 8-seat i%%N / 5-seat (i+N/2)%%N)" % mine.size())

	var rows: Array = []
	var failures := 0
	var total_illegal := 0
	var index := 0
	while index < mine.size():
		var cur: Dictionary = mine[index]
		var group: Array = []
		while index < mine.size() and int(mine[index]["seats"]) == int(cur["seats"]) and int(mine[index]["seed"]) == int(cur["seed"]):
			group.append(mine[index])
			index += 1
		for task in group:
			var r := _run_single_game(root, int(task["seed"]), int(task["seats"]), int(task["focal"]), str(task["focal_policy"]), str(task["opponent_policy"]), str(task["arm_id"]), limit)
			rows.append(r)
			if not r["ok"]: failures += 1
			total_illegal += int(r["illegal_inputs"])
		print("Completed shard=%d/%d seats=%d seed=%d games_done=%d failures=%d illegal=%d" % [shard_id, num_shards, int(cur["seats"]), int(cur["seed"]), rows.size(), failures, total_illegal])

	var elapsed_total := Time.get_ticks_usec() - started
	var result_data := {
		"schema": RESULTS_SCHEMA,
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
		"mode": "engine",
		"games": rows
	}

	var out_filename: String = "results_shard_%d.json" % shard_id
	var out_file := FileAccess.open(root + "/" + out_filename, FileAccess.WRITE)
	if out_file == null:
		print("Failed to write ", out_filename)
		quit(1)
		return
	out_file.store_string(JSON.stringify(result_data, "\t"))
	out_file.close()

	print("Experiment stage=%s shard=%d/%d total_games=%d failures=%d illegal=%d elapsed_s=%.2f" % [stage, shard_id, num_shards, rows.size(), failures, total_illegal, elapsed_total / 1e6])
	quit(0 if failures == 0 and total_illegal == 0 else 1)

func _run_single_game(root: String, seed_val: int, seats: int, focal: int, focal_policy: String, opponent_policy: String, arm_id: String, limit: int) -> Dictionary:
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
	var total_game_us := Time.get_ticks_usec() - t0
	# Per-game wall-clock guard: t0 is per game (no warmup/close time included). A game that
	# exceeds PER_GAME_TIMEOUT_SECONDS is preserved as a failure, not silently re-run/dropped.
	var game_timeout := total_game_us > PER_GAME_TIMEOUT_SECONDS * 1000000
	var game_ok := bool(row.get("ok", false)) and not game_timeout
	var fail_reason := str(row.get("error", ""))
	if game_timeout:
		fail_reason = "GAME_TIMEOUT_%dS" % PER_GAME_TIMEOUT_SECONDS

	var record := {
		"arm_id": arm_id,
		"seed": seed_val,
		"seats": seats,
		"comparison": arm_id,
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
		"ok": game_ok,
		"illegal_inputs": illegal,
		"total_game_us": total_game_us,
		"decision_us": row.get("decision_us", {}),
		"tick_us": row.get("tick_us", {})
	}

	if not game_ok or illegal > 0:
		print("FAILED GAME: seats=%d seed=%d focal=%d arm=%s policy=%s err=%s" % [seats, seed_val, focal, arm_id, focal_policy, fail_reason])
		if runner != null:
			Files.write_file("%s/failed_%d_%d_%d_%s_%s.json" % [root, seats, seed_val, focal, arm_id, focal_policy], runner.export_record())

	if runner != null:
		runner.close()
	return record
