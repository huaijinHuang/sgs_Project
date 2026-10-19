#!/usr/bin/env python3
"""Launch the *already accepted* F6 experiment runner on per-core-pinned real engine
processes, then hand the shard files to the *already accepted* merge function.

Only the process launching / resource control is new; the shard protocol, plan
derivation and merge validation come from tools/run_parallel_experiment.py.
"""
import argparse
import ctypes
import datetime
import hashlib
import json
import subprocess
import sys
import time
from ctypes import wintypes
from pathlib import Path

ROOT = Path(r"C:\Users\junxu\.codex\worktrees\2b68\sgs_Project")
EXE = Path(r"D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64.exe")
BELOW_NORMAL = 0x00004000
sys.path.insert(0, str(ROOT))


def limits(handle: int) -> dict:
    k = ctypes.windll.kernel32
    pm, sm = wintypes.DWORD(), wintypes.DWORD()
    ok = k.GetProcessAffinityMask(handle, ctypes.byref(pm), ctypes.byref(sm))
    return {"priority_class": int(k.GetPriorityClass(handle)),
            "affinity_mask": int(pm.value) if ok else None,
            "system_mask": int(sm.value) if ok else None}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("stage")
    ap.add_argument("plan", type=Path)
    ap.add_argument("--num-shards", "-n", type=int, default=4)
    ap.add_argument("--timeout", type=float, default=3600.0)
    a = ap.parse_args()
    out = a.out.resolve()
    plan = a.plan.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for stale in list(out.glob("results_shard_*.json")) + list(out.glob("results.json")):
        if stale.is_file():
            stale.unlink()
    plan_sha = hashlib.sha256(plan.read_bytes()).hexdigest()
    started_utc = datetime.datetime.now(datetime.timezone.utc).isoformat()
    t0 = time.monotonic()
    procs, recs = [], []
    for shard in range(a.num_shards):
        log = open(out / f"shard_{shard}.log", "w", encoding="utf-8")
        cmd = [str(EXE), "--headless", "--path", str(ROOT),
               "--log-file", str(out / f"engine_{shard}.log"),
               "--script", "res://tools/headless/run_f6_bot_experiment.gd", "--",
               str(out).replace("\\", "/"), a.stage, str(plan).replace("\\", "/"),
               str(shard), str(a.num_shards)]
        p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, cwd=str(ROOT))
        k = ctypes.windll.kernel32
        h = int(p._handle)
        time.sleep(1.2)
        k.SetPriorityClass(h, BELOW_NORMAL)
        k.SetProcessAffinityMask(h, 1 << shard)
        procs.append((shard, p, h, log))
        recs.append({"shard": shard, "pid": p.pid, "engine_pid": p.pid,
                     "requested_core": shard, "limits": limits(h)})
        print(f"[shard {shard}] engine pid={p.pid} limits={recs[-1]['limits']}", flush=True)
    failures = 0
    for shard, p, h, log in procs:
        try:
            rc = p.wait(timeout=a.timeout)
        except subprocess.TimeoutExpired:
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
            rc = "TIMEOUT"
        log.close()
        rec = next(r for r in recs if r["shard"] == shard)
        rec["exit_code"] = rc
        rec["limits_after"] = limits(h)
        if rc != 0:
            failures += 1
        print(f"[shard {shard}] exit={rc}", flush=True)
    elapsed = time.monotonic() - t0
    exec_meta = {"schema": "ds-r7-f6runner-execution-1", "stage": a.stage, "shards": a.num_shards,
                 "started_utc": started_utc,
                 "finished_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
                 "elapsed_seconds": elapsed, "engine": str(EXE), "plan_path": str(plan),
                 "plan_sha256": plan_sha, "shard_records": recs,
                 "failed_shards_count": failures}
    (out / "execution.json").write_text(json.dumps(exec_meta, indent=2), encoding="utf-8")
    if failures:
        print(f"{failures} shard(s) failed; not merging.")
        return 1
    from tools.run_parallel_experiment import merge_shards
    return merge_shards(out, a.stage, a.num_shards, elapsed, plan_sha, plan)


if __name__ == "__main__":
    sys.exit(main())
