#!/usr/bin/env python3
"""Lead-side analytics merge (parameterised) for an R7/R8 validation run.

The pre-registered protocol refuses to emit results.json when failures>0. This script
only concatenates the kept shard files into a clearly labelled analytics file, after
re-verifying the shard envelope, plan hash, task uniqueness and full coverage.

Usage: merge_validation_shards_v8.py <run_dir> <plan_path>
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(r"C:\Users\junxu\.codex\worktrees\2b68\sgs_Project")


def main() -> int:
    run = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".local/DeepSeekR7_20261019/validation_run_v8"
    plan_path = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "tests/data/ds_r8_experiment_plan.json"
    plan_bytes = plan_path.read_bytes()
    plan = json.loads(plan_bytes)
    plan_sha = hashlib.sha256(plan_bytes).hexdigest()
    n_shards = len(list(run.glob("results_shard_*.json")))
    assert n_shards > 0, f"no shard files in {run}"
    games, tasks = [], set()
    failures = illegal = timeout_count = 0
    shard_rows = []
    for i in range(n_shards):
        data = json.loads((run / f"results_shard_{i}.json").read_text(encoding="utf-8"))
        assert data["schema"] == "ds-r7-experiment-results-1", data["schema"]
        assert data["shard_id"] == i, (data["shard_id"], i)
        assert data["num_shards"] == n_shards
        assert data["plan_sha256"] == plan_sha, "plan sha mismatch"
        assert data["plan"] == plan, "embedded plan mismatch"
        rows = data["games"]
        assert len(rows) == data["total_games"]
        assert sum(1 for g in rows if not g.get("ok", False)) == data["failures"]
        assert sum(int(g.get("illegal_inputs", 0)) for g in rows) == data["illegal_inputs"]
        for g in rows:
            key = (g["seats"], g["seed"], g["focal_seat"], g["arm_id"])
            assert key not in tasks, f"duplicate task {key}"
            tasks.add(key)
            games.append(g)
        failures += data["failures"]
        illegal += data["illegal_inputs"]
        timeout_count += sum(1 for g in rows if g.get("timeout"))
        shard_rows.append({"shard": i, "games": len(rows), "failures": data["failures"],
                           "illegal": data["illegal_inputs"], "elapsed_us": data.get("elapsed_us")})
    stage = "validation"
    expected = set()
    for seats in (5, 8):
        for seed in plan["stages"][stage][str(seats)]:
            for focal in range(1, seats + 1):
                for arm in plan["arms"]:
                    expected.add((seats, seed, focal, arm["arm_id"]))
    if tasks != expected:
        print(f"task set mismatch: missing={len(expected - tasks)} extra={len(tasks - expected)}")
        return 1
    failed = [g for g in games if not g.get("ok", True)]
    merged = {
        "schema": "ds-r7-experiment-results-1",
        "stage": stage,
        "shards": n_shards,
        "plan_sha256": plan_sha,
        "plan": plan,
        "engine": games[0].get("engine", ""),
        "failures": failures,
        "illegal_inputs": illegal,
        "timeouts": timeout_count,
        "total_games": len(games),
        "completed_games": len(games) - len(failed),
        "analytics_merge_note": (
            "Lead-side analytics merge of the kept shard files. The scheduler intentionally "
            "did not emit results.json because failures>0 (pre-registered protocol). Every "
            "non-completed row is kept verbatim in games[] with ok=false."),
        "shard_rows": shard_rows,
        "failed_task_keys": [{"seats": g["seats"], "seed": g["seed"], "focal_seat": g["focal_seat"],
                              "arm_id": g["arm_id"], "focal_policy": g["focal_policy"]} for g in failed],
        "games": games,
    }
    out = run / "analytics_merge.json"
    out.write_text(json.dumps(merged, indent=1, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({"shards": shard_rows, "total": len(games), "failures": failures,
                      "illegal": illegal, "timeouts": timeout_count,
                      "failed_tasks": merged["failed_task_keys"]}, indent=2, ensure_ascii=False))
    print("wrote", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
