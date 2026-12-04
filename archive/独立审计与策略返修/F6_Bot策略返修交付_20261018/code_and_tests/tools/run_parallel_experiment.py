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


def run_experiment(output_root: Path, stage: str, plan_path: Path, num_shards: int, godot_cmd: str, force: bool = False) -> int:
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

    if not plan_path.is_file():
        print(f"Error: Plan file does not exist: {plan_path}")
        return 1

    plan_bytes = plan_path.read_bytes()
    expected_plan_sha256 = hashlib.sha256(plan_bytes).hexdigest()

    start_monotonic = time.monotonic()
    started_utc = datetime.datetime.now(datetime.timezone.utc).isoformat()
    
    print(f"=== Starting Parallel Experiment: stage={stage} shards={num_shards} ===")
    print(f"Output:     {output_root}")
    print(f"Plan:       {plan_path} (sha256: {expected_plan_sha256[:12]}...)")
    print(f"Engine:     {godot_cmd}")
    print(f"Start UTC:  {started_utc}")

    processes = []
    log_files = []
    commands = []
    run_start_time = time.time()

    for shard_id in range(num_shards):
        log_path = output_root / f"shard_{shard_id}.log"
        log_file = open(log_path, "w", encoding="utf-8")
        log_files.append(log_file)

        cmd = [
            godot_cmd,
            "--headless",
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
            cwd=str(Path(__file__).resolve().parent.parent),
        )
        processes.append((shard_id, p, log_path))
        print(f"  [Shard {shard_id}/{num_shards}] launched (PID {p.pid}) -> {log_path.name}")

    # Wait for all shards to complete
    failures = 0
    return_codes = []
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
        return 1
    if stale_shards:
        print(f"Aborting merge: stale shard results detected for shards {stale_shards} (older than run start)")
        return 1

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
        "failed_shards_count": failures
    }
    (output_root / "execution.json").write_text(json.dumps(execution_meta, indent=2), encoding="utf-8")

    # Merge shards
    merge_rc = merge_shards(output_root, stage, num_shards, total_elapsed_s, expected_plan_sha256)
    if failures > 0:
        print(f"Subprocess failure propagation: {failures} worker shards reported non-zero exit code.")
        return 1
    return merge_rc


def merge_shards(output_root: Path, stage: str, num_shards: int, total_elapsed_s: float = 0.0, expected_plan_sha256: str = "") -> int:
    missing_shards = [s for s in range(num_shards) if not (output_root / f"results_shard_{s}.json").exists()]
    if missing_shards:
        print(f"Aborting merge: missing shard results for shards {missing_shards}")
        return 1

    all_games = []
    total_failures = 0
    total_illegal = 0
    base_data = None
    seen_keys = set()

    for shard_id in range(num_shards):
        shard_json_path = output_root / f"results_shard_{shard_id}.json"
        with open(shard_json_path, "r", encoding="utf-8") as f:
            data = json.load(f)
        
        # Verify shard consistency
        shard_plan_sha = data.get("plan_sha256", "")
        if expected_plan_sha256 and shard_plan_sha and shard_plan_sha != expected_plan_sha256:
            print(f"Error: Shard {shard_id} plan_sha256 mismatch! Expected {expected_plan_sha256}, got {shard_plan_sha}")
            return 1

        if base_data is None:
            base_data = data
        
        for g in data.get("games", []):
            gkey = (g.get("seats", 0), g.get("seed", 0), g.get("focal_seat", 0), g.get("comparison", ""), g.get("focal_policy", ""))
            if gkey in seen_keys:
                print(f"Error: Duplicate game found across shards: {gkey}")
                return 1
            seen_keys.add(gkey)
            all_games.append(g)

        total_failures += data.get("failures", 0)
        total_illegal += data.get("illegal_inputs", 0)

    # Sort games deterministically
    all_games.sort(key=lambda g: (g.get("seats", 0), g.get("seed", 0), g.get("focal_seat", 0), g.get("comparison", ""), g.get("focal_policy", "")))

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
        "plan_sha256": base_data.get("plan_sha256", "") if base_data else expected_plan_sha256,
        "plan": base_data.get("plan", {}) if base_data else {},
        "engine": base_data.get("engine", "") if base_data else "",
        "failures": total_failures,
        "illegal_inputs": total_illegal,
        "total_games": len(all_games),
        "elapsed_us": int(total_elapsed_s * 1e6),
        "games": all_games,
    }

    merged_path = output_root / "results.json"
    with open(merged_path, "w", encoding="utf-8") as f:
        json.dump(merged_results, f, indent=2, ensure_ascii=False)
    print(f"=== Merged {len(all_games)} games successfully into {merged_path} ===")
    print(f"Total failures: {total_failures}, Total illegal inputs: {total_illegal}, Elapsed: {total_elapsed_s:.2f}s")
    return 0 if (total_failures == 0 and total_illegal == 0) else 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Run parallel F6 Bot experiments.")
    parser.add_argument("output_root", type=Path, help="Output directory for results")
    parser.add_argument("stage", choices=["pilot", "validation"], help="Experiment stage")
    parser.add_argument("plan_path", type=Path, help="Path to f6_bot_experiment_plan.json")
    parser.add_argument("--num-shards", "-n", type=int, default=8, help="Number of parallel shards (default 8)")
    parser.add_argument("--godot-cmd", type=str, default=str(Path(__file__).resolve().parent / "godot.cmd"), help="Path to godot.cmd wrapper")
    parser.add_argument("--merge-only", action="store_true", help="Only merge existing shard JSON files")
    parser.add_argument("--force", action="store_true", help="Clean existing output directory before starting")

    args = parser.parse_args()
    if args.merge_only:
        return merge_shards(args.output_root, args.stage, args.num_shards)
    return run_experiment(args.output_root, args.stage, args.plan_path, args.num_shards, args.godot_cmd, args.force)


if __name__ == "__main__":
    sys.exit(main())
