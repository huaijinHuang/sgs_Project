## R7 failure-analysis probe: replay one exact (seats, seed, focal_seat, focal_policy) game
## with the focal seat replaced by an instrumented controller, then dump the decision stream.
##
## Usage:
##   godot --headless --path <root> --script res://tools/headless/ds_r7_probe.gd -- <jobs_json> <out_dir>
##
## jobs_json = {"jobs": [{"seats": 8, "seed": 995003, "focal_seat": 6, "arm": "new",
##                        "opponent_policy": "baseline_normal", "tag": "spy8"}, ...]}
## arm = "new" -> current v6 hard strategy, "v2" -> frozen v2 hard baseline.
##
## The game is created by tests/fixtures/f6_experiment_fixture.gd (identical hero pool,
## session seed and RNG stream as the frozen validation rows); only the focal seat
## controller class is swapped for a logging subclass after attach, which does not
## change any rule state or RNG use.
extends SceneTree

const Fixture = preload("res://tests/fixtures/f6_experiment_fixture.gd")
const Lab = preload("res://src/ai/sessions/self_play_lab.gd")
const NewRecorder = preload("res://tools/headless/ds_r7_probe_ai.gd")
const V2Recorder = preload("res://tools/headless/ds_r7_probe_ai_v2.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: <jobs_json> <out_dir>")
		quit(1)
		return
	var jobs_path := ProjectSettings.globalize_path(str(args[0]))
	var out_dir := ProjectSettings.globalize_path(str(args[1]))
	if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		print("cannot create out dir: ", out_dir)
		quit(1)
		return
	if not FileAccess.file_exists(jobs_path):
		print("jobs file missing: ", jobs_path)
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jobs_path))
	if not parsed is Dictionary or not parsed.get("jobs") is Array:
		print("invalid jobs json")
		quit(1)
		return
	var jobs: Array = parsed.jobs
	var failures := 0
	for job in jobs:
		if not job is Dictionary:
			continue
		var summary := _run_one(job, out_dir)
		print("GAME ", JSON.stringify(summary))
		if not bool(summary.get("ok", false)):
			failures += 1
	print("PROBE_DONE games=%d failures=%d" % [jobs.size(), failures])
	quit(0 if failures == 0 else 2)

func _run_one(job: Dictionary, out_dir: String) -> Dictionary:
	var seats := int(job.get("seats", 5))
	var seed_value := int(job.get("seed", 0))
	var focal := int(job.get("focal_seat", 1))
	var arm := str(job.get("arm", "new"))
	var opp := str(job.get("opponent_policy", "baseline_normal"))
	var max_ticks := int(job.get("max_ticks", 12000))
	var focal_pol := "new_hard" if arm == "new" else "baseline_hard"
	var runner: RefCounted = Fixture.new_runner(seed_value, seats, focal, focal_pol, opp)
	if runner == null:
		return {"ok": false, "error": "RUNNER_CREATE_FAILED", "seats": seats, "seed": seed_value, "focal": focal, "arm": arm}
	var rec: RefCounted = null
	if arm == "new":
		rec = NewRecorder.new()
	else:
		rec = V2Recorder.new()
	rec.configure("hard")
	runner.registry.register(focal, rec)
	var result: Dictionary = Lab.run(runner, max_ticks)
	var participants: Array = []
	for p in result.get("participants", []):
		participants.append({"seat": int(p.get("seat", -1)), "ident": str(p.get("identity", "")), "camp": str(p.get("camp", ""))})
	var finals: Array = []
	var victory: Dictionary = result.get("victory", {})
	if runner != null and runner.session != null:
		var kernel: RefCounted = runner.session.kernel
		for seat in runner.session.state.seat_id_list():
			var player: RefCounted = runner.session.store.player(int(seat))
			if player == null:
				continue
			var hand_count := -1
			if kernel != null:
				hand_count = int(kernel.hand_count(int(seat)))
			finals.append({"seat": int(seat), "hp": int(player.health), "max": int(player.max_health),
				"alive": bool(player.alive), "hand": hand_count})
	var out := {
		"job": job,
		"seats": seats,
		"seed": seed_value,
		"focal_seat": focal,
		"arm": arm,
		"focal_policy": focal_pol,
		"opponent_policy": opp,
		"ok": bool(result.get("ok", false)),
		"error": str(result.get("error", "")),
		"ticks": int(result.get("ticks", 0)),
		"turns": int(result.get("turns", 0)),
		"inputs": int(result.get("inputs", 0)),
		"events": int(result.get("events", 0)),
		"winning_camp": str(victory.get("winning_camp", "")),
		"participants": participants,
		"final_players": finals,
		"n_decisions": rec.records.size() if rec != null else 0,
		"decisions": rec.records if rec != null else [],
	}
	var filename := "%d_%d_%d_%s.json" % [seats, seed_value, focal, arm]
	var f := FileAccess.open(out_dir + "/" + filename, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "\t"))
		f.close()
	var summary := {
		"ok": bool(out.ok), "error": str(out.error), "seats": seats, "seed": seed_value,
		"focal": focal, "arm": arm, "tag": str(job.get("tag", "")),
		"ticks": int(out.ticks), "turns": int(out.turns), "win": str(out.winning_camp),
		"decisions": int(out.n_decisions), "file": filename,
	}
	if runner != null:
		runner.close()
	return summary
