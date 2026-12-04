#!/usr/bin/env python3
"""Launch one real Godot engine process with BELOW_NORMAL priority and a core mask,
capture stdout/stderr/--log-file, and record the readback of the *engine* PID.

Usage:
  python run_engine.py --out DIR --script res://tools/headless/x.gd [--args a b c] [--core 0] [--timeout 900]
"""
import argparse
import ctypes
import datetime
import json
import subprocess
import sys
import time
from ctypes import wintypes
from pathlib import Path

ROOT = Path(r"C:\Users\junxu\.codex\worktrees\2b68\sgs_Project")
EXE = Path(r"D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64.exe")
BELOW_NORMAL = 0x00004000


def read_limits(handle: int) -> dict:
    k = ctypes.windll.kernel32
    pm = wintypes.DWORD()
    sm = wintypes.DWORD()
    ok = k.GetProcessAffinityMask(handle, ctypes.byref(pm), ctypes.byref(sm))
    return {
        "priority_class": int(k.GetPriorityClass(handle)),
        "affinity_mask": int(pm.value) if ok else None,
        "system_mask": int(sm.value) if ok else None,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--script", required=True)
    ap.add_argument("--args", nargs="*", default=[])
    ap.add_argument("--core", type=int, default=0)
    ap.add_argument("--timeout", type=float, default=900.0)
    ap.add_argument("--nice", default="below_normal")
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    cmd = [str(EXE), "--headless", "--path", str(ROOT),
           "--log-file", str(out / "engine.log"), "--script", a.script]
    if a.args:
        cmd += ["--"] + list(a.args)
    started = time.monotonic()
    t0 = datetime.datetime.now(datetime.timezone.utc).isoformat()
    with open(out / "stdout.txt", "w", encoding="utf-8") as so, open(out / "stderr.txt", "w", encoding="utf-8") as se:
        p = subprocess.Popen(cmd, stdout=so, stderr=se, cwd=str(ROOT))
        k = ctypes.windll.kernel32
        h = int(p._handle)
        time.sleep(1.5)
        k.SetPriorityClass(h, BELOW_NORMAL)
        k.SetProcessAffinityMask(h, 1 << a.core)
        before = read_limits(h)
        timed_out = False
        try:
            rc = p.wait(timeout=a.timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            rc = None
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
            p.wait()
    after = read_limits(h)
    rec = {
        "pid": p.pid, "engine_pid": p.pid, "is_real_engine": True,
        "started_utc": t0, "finished_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "elapsed_seconds": round(time.monotonic() - started, 3),
        "exit_code": rc, "timed_out": timed_out, "command": cmd,
        "requested_core": a.core, "requested_priority": a.nice,
        "readback_during_run": before, "readback_after_run": after,
    }
    (out / "execution.json").write_text(json.dumps(rec, indent=2), encoding="utf-8")
    print(json.dumps(rec, indent=2))
    return 0 if rc == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
