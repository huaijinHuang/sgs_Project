#!/usr/bin/env python3
"""
Parallel experiment runner for F6 Three Kingdoms Kill Bot strategy evaluation.
Spawns multiple headless Godot worker shards across CPU cores, checks consistency,
records real wall-clock timing, and merges results cleanly without mixing old files.
"""

import argparse
import datetime
import hashlib
import json
import os
import subprocess
import sys
import time
from pathlib import Path


def configure_process_limits(proc, priority_mode: str = "below_normal", max_cpus: int = 2) -> dict:
    info = {
        "pid": proc.pid,
        "requested_priority": priority_mode,
        "actual_priority": None,
        "priority_class_name": None,
        "requested_max_cpus": max_cpus,
        "requested_affinity_mask": (1 << max_cpus) - 1,
        "actual_affinity_mask": None,
        "affinity_success": False
    }
    if sys.platform != "win32":
        return info

    try:
        import ctypes
        from ctypes import wintypes
        kernel32 = ctypes.windll.kernel32
        handle = int(proc._handle)

        prio_map = {
            "idle": 0x00000040,         # IDLE_PRIORITY_CLASS
            "below_normal": 0x00004000, # BELOW_NORMAL_PRIORITY_CLASS
            "normal": 0x00000020        # NORMAL_PRIORITY_CLASS
        }
        target_prio = prio_map.get(priority_mode.lower(), 0x00004000)
        kernel32.SetPriorityClass(handle, target_prio)
        actual_prio = kernel32.GetPriorityClass(handle)
        info["actual_priority"] = actual_prio
        prio_names = {0x00000040: "IDLE", 0x00004000: "BELOW_NORMAL", 0x00000020: "NORMAL", 0x00000080: "HIGH"}
        info["priority_class_name"] = prio_names.get(actual_prio, str(actual_prio))

        mask = (1 << max_cpus) - 1
        set_ok = kernel32.SetProcessAffinityMask(handle, mask)
        info["affinity_success"] = bool(set_ok)

        proc_mask = wintypes.DWORD()
        sys_mask = wintypes.DWORD()
        if kernel32.GetProcessAffinityMask(handle, ctypes.byref(proc_mask), ctypes.byref(sys_mask)):
            info["actual_affinity_mask"] = proc_mask.value
    except Exception as e:
        info["error"] = str(e)
    return info


def _clean_results_file(output_root: Path) -> None:
    try:
        output_root = Path(output_root).resolve()
        res = output_root / "results.json"
        if res.is_file() or res.is_symlink():
            try:
                res.unlink()
            except Exception as e:
                print(f"Warning: could not delete {res}: {e}")
        for tmp in output_root.glob("results.json.tmp*"):
            try:
                tmp.unlink()
            except Exception:
                pass
    except Exception:
        pass


def run_experiment(output_root: Path, stage: str, plan_path: Path, num_shards: int, godot_cmd: str, force: bool = False, serial: bool = False, idle_priority: bool = False, below_normal_priority: bool = False, max_cpus: int = 2, rest_seconds: float = 10.0) -> int:
    output_root = output_root.resolve()
    plan_path = plan_path.resolve()
    
    # Check output directory cleanliness
    if output_root.exists():
        existing_shards = list(output_root.glob("results_shard_*.json"))
        existing_results = list(output_root.glob("results.json"))
        if (existing_shards or existing_results) and not force:
            print(f"Error: Output directory {output_root} already contains experiment results from a previous run.")
            print("Please specify a new output directory or pass --force to remove stale files. Mixing old files is forbidden.")
            return 1
        if force:
            for p in existing_shards + existing_results + list(output_root.glob("*.log")) + list(output_root.glob("failed_*.json")):
                try:
                    p.unlink()
                except Exception as e:
                    print(f"Warning: could not delete {p}: {e}")
    else:
        output_root.mkdir(parents=True, exist_ok=True)
        _clean_results_file(output_root)

    if not plan_path.is_file():
        print(f"Error: Plan file does not exist: {plan_path}")
        return 1

    plan_bytes = plan_path.read_bytes()
    expected_plan_sha256 = hashlib.sha256(plan_bytes).hexdigest()

    start_monotonic = time.monotonic()
    started_utc = datetime.datetime.now(datetime.timezone.utc).isoformat()
    
    print(f"=== Starting Experiment: stage={stage} shards={num_shards} serial={serial} idle={idle_priority} ===")
    print(f"Output:     {output_root}")
    print(f"Plan:       {plan_path} (sha256: {expected_plan_sha256[:12]}...)")
    print(f"Engine:     {godot_cmd}")
    print(f"Start UTC:  {started_utc}")

    processes = []
    log_files = []
    commands = []
    process_records = []
    run_start_time = time.time()
    failures = 0
    return_codes = []

    project_root = Path(__file__).resolve().parent.parent

    # Determine priority and affinity limits
    # User requirements:
    # - Default one process at a time (serial)
    # - At most two logical CPUs, BELOW_NORMAL_PRIORITY_CLASS
    # - If --idle-priority is explicitly given, honor IDLE priority and mask 1
    if idle_priority:
        prio_mode = "idle"
        target_cpus = 1
        flags = subprocess.IDLE_PRIORITY_CLASS if sys.platform == "win32" else 0
    elif below_normal_priority or serial:
        prio_mode = "below_normal"
        target_cpus = min(max_cpus, 2)
        flags = subprocess.BELOW_NORMAL_PRIORITY_CLASS if sys.platform == "win32" else 0
    else:
        prio_mode = "normal"
        target_cpus = max_cpus
        flags = 0

    if serial:
        for shard_id in range(num_shards):
            if shard_id > 0 and rest_seconds > 0:
                print(f"  [quiet_run] Resting {rest_seconds}s before next shard...")
                time.sleep(rest_seconds)
            log_path = output_root / f"shard_{shard_id}.log"
            engine_log_path = output_root / f"engine_{shard_id}.log"
            with open(log_path, "w", encoding="utf-8") as log_file:
                cmd = [
                    godot_cmd,
                    "--headless",
                    "--path", str(project_root),
                    "--log-file", str(engine_log_path),
                    "--script",
                    "res://tools/headless/run_f6_bot_experiment.gd",
                    "--",
                    str(output_root).replace("\\", "/"),
                    stage,
                    str(plan_path).replace("\\", "/"),
                    str(shard_id),
                    str(num_shards),
                ]
                commands.append(cmd)
                p = subprocess.Popen(
                    cmd,
                    stdout=log_file,
                    stderr=subprocess.STDOUT,
                    cwd=str(project_root),
                    creationflags=flags
                )
                proc_info = configure_process_limits(p, prio_mode, target_cpus)
                process_records.append(proc_info)
                print(f"  [Shard {shard_id}/{num_shards}] (serial, prio={proc_info.get('priority_class_name')}, affinity={proc_info.get('actual_affinity_mask')}, ok={proc_info.get('affinity_success')}) launched (PID {p.pid}) -> {log_path.name}")
                rc = p.wait()
                return_codes.append(rc)
                if rc != 0:
                    print(f"  [Shard {shard_id}] FAILED with returncode {rc}! Check {log_path}")
                    failures += 1
                else:
                    print(f"  [Shard {shard_id}] completed successfully.")
    else:
        for shard_id in range(num_shards):
            log_path = output_root / f"shard_{shard_id}.log"
            engine_log_path = output_root / f"engine_{shard_id}.log"
            log_file = open(log_path, "w", encoding="utf-8")
            log_files.append(log_file)

            cmd = [
                godot_cmd,
                "--headless",
                "--path", str(project_root),
                "--log-file", str(engine_log_path),
                "--script",
                "res://tools/headless/run_f6_bot_experiment.gd",
                "--",
                str(output_root).replace("\\", "/"),
                stage,
                str(plan_path).replace("\\", "/"),
                str(shard_id),
                str(num_shards),
            ]
            commands.append(cmd)

            p = subprocess.Popen(
                cmd,
                stdout=log_file,
                stderr=subprocess.STDOUT,
                cwd=str(project_root),
                creationflags=flags
            )
            proc_info = configure_process_limits(p, prio_mode, target_cpus)
            process_records.append(proc_info)
            processes.append((shard_id, p, log_path))
            print(f"  [Shard {shard_id}/{num_shards}] launched (PID {p.pid}, prio={proc_info.get('priority_class_name')}, affinity={proc_info.get('actual_affinity_mask')}, ok={proc_info.get('affinity_success')}) -> {log_path.name}")

        # Wait for all shards to complete
        for shard_id, p, log_path in processes:
            rc = p.wait()
            return_codes.append(rc)
            log_files[shard_id].close()
            if rc != 0:
                print(f"  [Shard {shard_id}] FAILED with returncode {rc}! Check {log_path}")
                failures += 1
            else:
                print(f"  [Shard {shard_id}] completed successfully.")

    finished_monotonic = time.monotonic()
    finished_utc = datetime.datetime.now(datetime.timezone.utc).isoformat()
    total_elapsed_s = finished_monotonic - start_monotonic

    print(f"All shards finished in {total_elapsed_s:.2f}s. Shards failed: {failures}")

    # Record execution metadata
    execution_meta = {
        "schema": "f6-bot-experiment-execution-1",
        "stage": stage,
        "shards": num_shards,
        "started_utc": started_utc,
        "finished_utc": finished_utc,
        "elapsed_seconds": total_elapsed_s,
        "engine": godot_cmd,
        "plan_path": str(plan_path),
        "plan_sha256": expected_plan_sha256,
        "commands": commands,
        "return_codes": return_codes,
        "failed_shards_count": failures,
        "process_records": process_records
    }
    (output_root / "execution.json").write_text(json.dumps(execution_meta, indent=2), encoding="utf-8")

    # Check for missing, duplicate, or stale shard files
    missing_shards = []
    stale_shards = []
    for s in range(num_shards):
        sp = output_root / f"results_shard_{s}.json"
        if not sp.is_file():
            missing_shards.append(s)
        else:
            mtime = sp.stat().st_mtime
            if mtime < (run_start_time - 5.0):
                stale_shards.append(s)

    if missing_shards:
        print(f"Aborting merge: missing shard results for shards {missing_shards}")
        _clean_results_file(output_root)
        return 1
    if stale_shards:
        print(f"Aborting merge: stale shard results detected for shards {stale_shards} (older than run start)")
        _clean_results_file(output_root)
        return 1

    if failures > 0:
        print(f"Subprocess failure propagation: {failures} worker shards reported non-zero exit code.")
        _clean_results_file(output_root)
        return 1

    # Merge shards
    merge_rc = merge_shards(output_root, stage, num_shards, total_elapsed_s, expected_plan_sha256, plan_path)

    return merge_rc


def merge_shards(output_root: Path, stage: str, num_shards: int, total_elapsed_s: float = 0.0, expected_plan_sha256: str = "", plan_path: Path = None) -> int:
    output_root = Path(output_root).resolve()
    # At the merge boundary, immediately clean any pre-existing results.json in output_root.
    # This guarantees that stale successful results cannot be mistakenly consumed if merge fails at any point.
    _clean_results_file(output_root)

    missing_shards = [s for s in range(num_shards) if not (output_root / f"results_shard_{s}.json").exists()]
    if missing_shards:
        print(f"Aborting merge: missing shard results for shards {missing_shards}")
        _clean_results_file(output_root)
        return 1

    # Require and verify trusted plan file
    if not plan_path or not Path(plan_path).is_file():
        print(f"Error: Trusted plan file missing or not found: {plan_path}")
        _clean_results_file(output_root)
        return 1

    plan_path = Path(plan_path).resolve()
    trusted_plan_bytes = plan_path.read_bytes()
    actual_plan_sha256 = hashlib.sha256(trusted_plan_bytes).hexdigest()

    if expected_plan_sha256 and expected_plan_sha256 != actual_plan_sha256:
        print(f"Error: Expected plan hash mismatch! Expected {expected_plan_sha256}, actual file sha256 is {actual_plan_sha256}")
        _clean_results_file(output_root)
        return 1
    expected_plan_sha256 = actual_plan_sha256

    try:
        plan = json.loads(trusted_plan_bytes.decode("utf-8"))
    except Exception as e:
        print(f"Error: Failed to parse trusted plan file {plan_path}: {e}")
        _clean_results_file(output_root)
        return 1

    if not isinstance(plan, dict) or plan.get("schema") != "f6-bot-experiment-plan-1":
        print(f"Error: Invalid schema or missing plan structure in trusted plan file.")
        _clean_results_file(output_root)
        return 1

    # Derive expected tasks solely from trusted plan and stage
    expected_tasks = set()
    seeds_config = plan.get(stage, {})
    if not isinstance(seeds_config, dict):
        print(f"Error: Stage '{stage}' not found in trusted plan!")
        _clean_results_file(output_root)
        return 1

    for seats in [5, 8]:
        seeds_for_seats = seeds_config.get(str(seats), [])
        for s in seeds_for_seats:
            s_int = int(s)
            for focal in range(1, seats + 1):
                # Comp A: new_hard vs baseline_hard
                expected_tasks.add((seats, s_int, focal, "comp_a_baseline", "new_hard", "baseline_normal"))
                expected_tasks.add((seats, s_int, focal, "comp_a_baseline", "baseline_hard", "baseline_normal"))
                # Comp B: new_hard vs uniform
                expected_tasks.add((seats, s_int, focal, "comp_b_uniform", "new_hard", "uniform"))
                expected_tasks.add((seats, s_int, focal, "comp_b_uniform", "uniform", "uniform"))
                # Comp C: 3 tiers
                expected_tasks.add((seats, s_int, focal, "comp_c_tiers", "new_normal", "baseline_normal"))
                expected_tasks.add((seats, s_int, focal, "comp_c_tiers", "new_easy", "baseline_normal"))

    if len(expected_tasks) == 0:
        print(f"Error: Trusted plan defines 0 tasks for stage={stage}!")
        _clean_results_file(output_root)
        return 1

    # Load and validate first shard for base metadata
    shard0_path = output_root / "results_shard_0.json"
    try:
        with open(shard0_path, "r", encoding="utf-8") as f:
            base_data = json.load(f)
    except Exception as e:
        print(f"Error: Failed to read/parse shard 0 from {shard0_path}: {e}")
        _clean_results_file(output_root)
        return 1

    expected_engine = base_data.get("engine", "")
    all_games = []
    seen_tasks = set()

    for shard_id in range(num_shards):
        shard_json_path = output_root / f"results_shard_{shard_id}.json"
        try:
            with open(shard_json_path, "r", encoding="utf-8") as f:
                data = json.load(f)
        except Exception as e:
            print(f"Error: Failed to read/parse shard {shard_id} from {shard_json_path}: {e}")
            _clean_results_file(output_root)
            return 1

        # Validate shard envelope
        if data.get("schema") != "f6-bot-experiment-results-1":
            print(f"Error: Shard {shard_id} schema mismatch: {data.get('schema')}")
            _clean_results_file(output_root)
            return 1
        if data.get("stage") != stage:
            print(f"Error: Shard {shard_id} stage mismatch: expected {stage}, got {data.get('stage')}")
            _clean_results_file(output_root)
            return 1
        if data.get("shard_id") != shard_id:
            print(f"Error: Shard {shard_id} declared shard_id {data.get('shard_id')} mismatch with {shard_id}!")
            _clean_results_file(output_root)
            return 1
        if data.get("num_shards") != num_shards:
            print(f"Error: Shard {shard_id} declared num_shards {data.get('num_shards')} mismatch with {num_shards}")
            _clean_results_file(output_root)
            return 1

        shard_plan_sha = data.get("plan_sha256", "")
        if shard_plan_sha != expected_plan_sha256:
            print(f"Error: Shard {shard_id} plan_sha256 mismatch! Expected {expected_plan_sha256}, got {shard_plan_sha}")
            _clean_results_file(output_root)
            return 1

        # Shard embedded plan MUST match trusted plan content
        shard_embedded_plan = data.get("plan")
        if not isinstance(shard_embedded_plan, dict):
            print(f"Error: Shard {shard_id} missing embedded plan dictionary!")
            _clean_results_file(output_root)
            return 1
        if shard_embedded_plan != plan:
            print(f"Error: Shard {shard_id} embedded plan does not match trusted plan content!")
            _clean_results_file(output_root)
            return 1

        shard_engine = data.get("engine", "")
        if not shard_engine:
            print(f"Error: Shard {shard_id} missing engine string!")
            _clean_results_file(output_root)
            return 1
        if shard_engine != expected_engine:
            print(f"Error: Engine mismatch between shard 0 ({expected_engine}) and shard {shard_id} ({shard_engine})")
            _clean_results_file(output_root)
            return 1

        games = data.get("games", [])
        if not isinstance(games, list):
            print(f"Error: Shard {shard_id} games is not a list!")
            _clean_results_file(output_root)
            return 1
        if len(games) != data.get("total_games", -1):
            print(f"Error: Shard {shard_id} total_games declaration mismatch: games={len(games)}, total_games={data.get('total_games')}")
            _clean_results_file(output_root)
            return 1

        recomputed_shard_failures = sum(1 for g in games if not g.get("ok", False))
        if recomputed_shard_failures != data.get("failures", -1):
            print(f"Error: Shard {shard_id} failures declaration mismatch: actual={recomputed_shard_failures}, declared={data.get('failures')}")
            _clean_results_file(output_root)
            return 1

        recomputed_shard_illegals = sum(int(g.get("illegal_inputs", 0)) for g in games)
        if recomputed_shard_illegals != data.get("illegal_inputs", -1):
            print(f"Error: Shard {shard_id} illegal_inputs declaration mismatch: actual={recomputed_shard_illegals}, declared={data.get('illegal_inputs')}")
            _clean_results_file(output_root)
            return 1

        for g in games:
            task_key = (
                int(g.get("seats", 0)),
                int(g.get("seed", 0)),
                int(g.get("focal_seat", 0)),
                str(g.get("comparison", "")),
                str(g.get("focal_policy", "")),
                str(g.get("opponent_policy", ""))
            )
            if task_key not in expected_tasks:
                print(f"Error: Shard {shard_id} contains unexpected or invalid game task: {task_key}")
                _clean_results_file(output_root)
                return 1
            if task_key in seen_tasks:
                print(f"Error: Duplicate game task found across shards: {task_key}")
                _clean_results_file(output_root)
                return 1
            seen_tasks.add(task_key)
            all_games.append(g)

    # Validate complete task coverage
    if seen_tasks != expected_tasks:
        missing = expected_tasks - seen_tasks
        extra = seen_tasks - expected_tasks
        print("Error: Incomplete experiment plan execution!")
        print(f"  Expected tasks: {len(expected_tasks)}")
        print(f"  Executed tasks: {len(seen_tasks)}")
        if missing:
            print(f"  Missing tasks ({len(missing)}): {list(missing)[:5]}...")
        if extra:
            print(f"  Extra tasks ({len(extra)}): {list(extra)[:5]}...")
        _clean_results_file(output_root)
        return 1

    # Recompute totals from verified games
    total_failures = sum(1 for g in all_games if not g.get("ok", False))
    total_illegal = sum(int(g.get("illegal_inputs", 0)) for g in all_games)

    # Sort games deterministically
    all_games.sort(key=lambda g: (
        int(g.get("seats", 0)),
        int(g.get("seed", 0)),
        int(g.get("focal_seat", 0)),
        str(g.get("comparison", "")),
        str(g.get("focal_policy", ""))
    ))

    if total_elapsed_s <= 0.0 and (output_root / "execution.json").is_file():
        try:
            exec_data = json.loads((output_root / "execution.json").read_text(encoding="utf-8"))
            total_elapsed_s = float(exec_data.get("elapsed_seconds", 0.0))
        except Exception:
            pass

    merged_results = {
        "schema": "f6-bot-experiment-results-1",
        "stage": stage,
        "shards": num_shards,
        "plan_sha256": expected_plan_sha256,
        "plan": plan,
        "engine": expected_engine,
        "failures": total_failures,
        "illegal_inputs": total_illegal,
        "total_games": len(all_games),
        "elapsed_us": int(total_elapsed_s * 1e6),
        "games": all_games,
    }

    merged_path = output_root / "results.json"
    tmp_path = output_root / f"results.json.tmp.{os.getpid()}"
    try:
        with open(tmp_path, "w", encoding="utf-8") as f:
            json.dump(merged_results, f, indent=2, ensure_ascii=False)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, merged_path)
    except Exception as e:
        print(f"Error: Failed to write merged results to {merged_path}: {e}")
        _clean_results_file(output_root)
        return 1

    print(f"=== Merged {len(all_games)} games successfully into {merged_path} ===")
    print(f"Total failures: {total_failures}, Total illegal inputs: {total_illegal}, Elapsed: {total_elapsed_s:.2f}s")

    if total_failures != 0 or total_illegal != 0:
        print(f"Notice: experiment completed with {total_failures} failures and {total_illegal} illegal inputs.")
        return 1
    return 0



def main() -> int:
    parser = argparse.ArgumentParser(description="Run parallel F6 Bot experiments.")
    parser.add_argument("output_root", type=Path, help="Output directory for results")
    parser.add_argument("stage", choices=["pilot", "validation"], help="Experiment stage")
    parser.add_argument("plan_path", type=Path, help="Path to f6_bot_experiment_plan.json")
    parser.add_argument("--num-shards", "-n", type=int, default=8, help="Number of parallel shards (default 8)")
    default_godot = "D:/sgs_Project/.tools/godot/Godot_v4.7.2-stable_win64_console.exe"
    if not Path(default_godot).is_file():
        default_godot = str(Path(__file__).resolve().parent / "godot.cmd")
    parser.add_argument("--godot-cmd", type=str, default=default_godot, help="Path to Godot console executable or godot.cmd wrapper")
    parser.add_argument("--merge-only", action="store_true", help="Only merge existing shard JSON files")
    parser.add_argument("--force", action="store_true", help="Clean existing output directory before starting")
    parser.add_argument("--serial", action="store_true", help="Run shards sequentially (one at a time)")
    parser.add_argument("--idle-priority", action="store_true", help="Run processes with IDLE priority class and CPU affinity mask 1")
    parser.add_argument("--below-normal-priority", action="store_true", default=False, help="Run processes with BELOW_NORMAL priority class and CPU affinity mask up to max-cpus")
    parser.add_argument("--max-cpus", type=int, default=2, help="Maximum logical CPUs to bind via affinity mask (default 2)")
    parser.add_argument("--rest-seconds", type=float, default=10.0, help="Rest seconds between sequential shards")

    args = parser.parse_args()
    if args.merge_only:
        expected_sha = ""
        if args.plan_path and args.plan_path.is_file():
            expected_sha = hashlib.sha256(args.plan_path.read_bytes()).hexdigest()
        return merge_shards(args.output_root, args.stage, args.num_shards, 0.0, expected_sha, args.plan_path)
    return run_experiment(
        args.output_root,
        args.stage,
        args.plan_path,
        args.num_shards,
        args.godot_cmd,
        args.force,
        serial=args.serial,
        idle_priority=args.idle_priority,
        below_normal_priority=args.below_normal_priority,
        max_cpus=args.max_cpus,
        rest_seconds=args.rest_seconds
    )


if __name__ == "__main__":
    sys.exit(main())
