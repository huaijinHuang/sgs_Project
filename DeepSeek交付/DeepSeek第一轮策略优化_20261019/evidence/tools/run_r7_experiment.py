#!/usr/bin/env python3
"""DeepSeek R7 independent experiment scheduler and strict shard merger.

Contract: .local/DeepSeekR7_20261019/R7_CONTRACT.md (sections 2.2-2.4, 3.1-3.4).

This is a NEW round-specific tool. The accepted round-6 tools
(tools/run_parallel_experiment.py, tools/headless/run_f6_bot_experiment.gd, ...) are
left untouched; this file re-implements the merge/cleanup logic it needs.

Resource discipline (contract 3.4):
  * launches the real Godot engine executable directly (no console wrapper), so the PID that
    is configured and sampled is the actual engine process;
  * max 4 engine processes, shard i is bound to logical core i via affinity mask 1 << i and
    set to BELOW_NORMAL_PRIORITY_CLASS (0x4000) with ctypes;
  * ~1.5 s after launch GetPriorityClass / GetProcessAffinityMask are read back and recorded;
  * one full "all Godot processes on this machine" sample is taken during the run;
  * per-shard wall-clock timeout (default 3600 s) kills the process tree and is recorded.

Merge discipline (contract 3.3): the expected task set is derived ONLY from the trusted plan
file plus the stage name. Any validation failure deletes the stale results.json and produces
no results.json at all. In addition, a validated run with nonzero failed games or nonzero
illegal decision inputs never produces results.json either: the per-shard results_shard_*.json
files are preserved untouched so failures can be analysed verbatim.

Exit codes:
  0  every shard exited 0, no timeout, merge accepted, 0 failed games, 0 illegal inputs
  1  anything else (details printed and recorded in execution.json)
"""

import argparse
import ctypes
import datetime
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

# --------------------------------------------------------------------------------------
# Constant contract values
# --------------------------------------------------------------------------------------
PLAN_SCHEMA = "ds-r7-experiment-plan-1"
RESULTS_SCHEMA = "ds-r7-experiment-results-1"
EXECUTION_SCHEMA = "ds-r7-experiment-execution-1"
SAMPLE_SCHEMA = "ds-r7-process-samples-1"

STAGES = ("dev", "pilot", "validation")
SEAT_COUNTS = (5, 8)

PROJECT_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_ENGINE = "D:/sgs_Project/.tools/godot/Godot_v4.7.2-stable_win64.exe"
RUNNER_SCRIPT = "res://tools/headless/run_r7_bot_experiment.gd"

MAX_PARALLEL_ENGINES = 4
DEFAULT_SHARD_TIMEOUT_S = 3600.0
LAUNCH_SETTLE_SECONDS = 1.5
STALE_MTIME_TOLERANCE_S = 5.0

BELOW_NORMAL_PRIORITY_CLASS = 0x00004000
PRIORITY_CLASS_NAMES = {
    0x00000040: "IDLE",
    0x00004000: "BELOW_NORMAL",
    0x00000020: "NORMAL",
    0x00008000: "ABOVE_NORMAL",
    0x00000080: "HIGH",
    0x00000100: "REALTIME",
}

# Contract section 0: reproducible sandbox noise, explicitly NOT a script/parse/compile error.
KNOWN_NOISE_SIGNATURES = ("Failed to read the root certificate store",)

FATAL_LOG_PATTERNS: Tuple[Tuple[str, "re.Pattern[str]"], ...] = (
    ("script_error", re.compile(r"\bSCRIPT ERROR\b", re.IGNORECASE)),
    ("parse_error", re.compile(r"\bParse Error\b|\bParser Error\b", re.IGNORECASE)),
    ("compile_error", re.compile(r"\bCompile Error\b", re.IGNORECASE)),
    (
        "invalid_call",
        re.compile(
            r"\bInvalid call\b|\bInvalid get index\b|\bInvalid set index\b|\bInvalid access\b"
            r"|\bCannot call method\b|\bNonexistent function\b|\bTrying to assign\b"
        ),
    ),
)
REPORT_ONLY_LOG_PATTERNS: Tuple[Tuple[str, "re.Pattern[str]"], ...] = (
    ("warning", re.compile(r"^\s*WARNING\b", re.IGNORECASE)),
    ("leak", re.compile(r"\bleak", re.IGNORECASE)),
    ("other_error", re.compile(r"^\s*ERROR\b", re.IGNORECASE)),
)

REQUIRED_GAME_FIELDS = (
    "arm_id",
    "seed",
    "seats",
    "comparison",
    "focal_seat",
    "focal_policy",
    "opponent_policy",
    "focal_identity",
    "focal_camp",
    "winning_camp",
    "focal_win",
    "ticks",
    "turns",
    "inputs",
    "events",
    "ok",
    "illegal_inputs",
    "total_game_us",
    "decision_us",
    "tick_us",
)


# --------------------------------------------------------------------------------------
# Generic helpers
# --------------------------------------------------------------------------------------
def utc_now_iso() -> str:
    return datetime.datetime.now(datetime.timezone.utc).isoformat()


def iso_to_epoch(text: str) -> Optional[float]:
    try:
        value = text.strip()
        if value.endswith("Z"):
            value = value[:-1] + "+00:00"
        return datetime.datetime.fromisoformat(value).timestamp()
    except Exception:
        return None


def file_sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_json_atomic(path: Path, payload: Any, indent: int = 2) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp.%d" % os.getpid())
    try:
        with open(tmp, "w", encoding="utf-8", newline="\n") as handle:
            json.dump(payload, handle, indent=indent, ensure_ascii=False)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp, path)
    except Exception:
        try:
            if tmp.exists():
                tmp.unlink()
        except Exception:
            pass
        raise


def is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


# --------------------------------------------------------------------------------------
# Windows process control (real engine PID; ctypes only, no .NET PriorityClass)
# --------------------------------------------------------------------------------------
IS_WINDOWS = os.name == "nt"
TH32CS_SNAPPROCESS = 0x00000002
PROCESS_SET_INFORMATION = 0x0200
PROCESS_QUERY_INFORMATION = 0x0400
PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
INVALID_HANDLE_VALUE = 0xFFFFFFFFFFFFFFFF


class PROCESSENTRY32W(ctypes.Structure):
    _fields_ = [
        ("dwSize", ctypes.c_ulong),
        ("cntUsage", ctypes.c_ulong),
        ("th32ProcessID", ctypes.c_ulong),
        ("th32DefaultHeapID", ctypes.c_size_t),
        ("th32ModuleID", ctypes.c_ulong),
        ("cntThreads", ctypes.c_ulong),
        ("th32ParentProcessID", ctypes.c_ulong),
        ("pcPriClassBase", ctypes.c_long),
        ("dwFlags", ctypes.c_ulong),
        ("szExeFile", ctypes.c_wchar * 260),
    ]


def _load_kernel32() -> Any:
    kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel32.OpenProcess.argtypes = [ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong]
    kernel32.OpenProcess.restype = ctypes.c_void_p
    kernel32.CloseHandle.argtypes = [ctypes.c_void_p]
    kernel32.CloseHandle.restype = ctypes.c_int
    kernel32.SetPriorityClass.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
    kernel32.SetPriorityClass.restype = ctypes.c_int
    kernel32.GetPriorityClass.argtypes = [ctypes.c_void_p]
    kernel32.GetPriorityClass.restype = ctypes.c_ulong
    kernel32.SetProcessAffinityMask.argtypes = [ctypes.c_void_p, ctypes.c_size_t]
    kernel32.SetProcessAffinityMask.restype = ctypes.c_int
    kernel32.GetProcessAffinityMask.argtypes = [
        ctypes.c_void_p,
        ctypes.POINTER(ctypes.c_size_t),
        ctypes.POINTER(ctypes.c_size_t),
    ]
    kernel32.GetProcessAffinityMask.restype = ctypes.c_int
    kernel32.QueryFullProcessImageNameW.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.c_wchar_p,
        ctypes.POINTER(ctypes.c_ulong),
    ]
    kernel32.QueryFullProcessImageNameW.restype = ctypes.c_int
    kernel32.CreateToolhelp32Snapshot.argtypes = [ctypes.c_ulong, ctypes.c_ulong]
    kernel32.CreateToolhelp32Snapshot.restype = ctypes.c_void_p
    kernel32.Process32FirstW.argtypes = [ctypes.c_void_p, ctypes.POINTER(PROCESSENTRY32W)]
    kernel32.Process32FirstW.restype = ctypes.c_int
    kernel32.Process32NextW.argtypes = [ctypes.c_void_p, ctypes.POINTER(PROCESSENTRY32W)]
    kernel32.Process32NextW.restype = ctypes.c_int
    kernel32.TerminateProcess.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    kernel32.TerminateProcess.restype = ctypes.c_int
    return kernel32


_KERNEL32 = _load_kernel32() if IS_WINDOWS else None


def open_process(pid: int, access: int) -> Optional[int]:
    handle = _KERNEL32.OpenProcess(access, 0, int(pid))
    if not handle or handle == INVALID_HANDLE_VALUE:
        return None
    return int(handle)


def close_handle(handle: Optional[int]) -> None:
    if handle:
        _KERNEL32.CloseHandle(ctypes.c_void_p(handle))


def priority_class_name(value: Optional[int]) -> Optional[str]:
    if value is None:
        return None
    return PRIORITY_CLASS_NAMES.get(int(value), "0x%08X" % int(value))


def read_priority_affinity(pid: int, handle: Optional[int] = None) -> Dict[str, Any]:
    info: Dict[str, Any] = {
        "pid": int(pid),
        "readable": False,
        "actual_priority_class": None,
        "actual_priority_class_name": None,
        "actual_affinity_mask": None,
        "system_affinity_mask": None,
        "error": None,
        "handle_source": "popen" if handle else "openprocess",
    }
    if not IS_WINDOWS:
        info["error"] = "not-windows"
        return info
    own_handle = handle is None
    if own_handle:
        handle = open_process(pid, PROCESS_QUERY_INFORMATION | PROCESS_QUERY_LIMITED_INFORMATION)
        if not handle:
            info["error"] = "OpenProcess failed: %s" % ctypes.get_last_error()
            return info
    try:
        info["actual_priority_class"] = int(_KERNEL32.GetPriorityClass(ctypes.c_void_p(int(handle))))
        info["actual_priority_class_name"] = priority_class_name(info["actual_priority_class"])
        proc_mask = ctypes.c_size_t(0)
        sys_mask = ctypes.c_size_t(0)
        if _KERNEL32.GetProcessAffinityMask(
            ctypes.c_void_p(int(handle)), ctypes.byref(proc_mask), ctypes.byref(sys_mask)
        ):
            info["actual_affinity_mask"] = int(proc_mask.value)
            info["system_affinity_mask"] = int(sys_mask.value)
            info["readable"] = True
        else:
            info["error"] = "GetProcessAffinityMask failed: %s" % ctypes.get_last_error()
    finally:
        if own_handle:
            close_handle(handle)
    return info


def configure_priority_affinity(pid: int, mask: int, handle: Optional[int] = None) -> Dict[str, Any]:
    info: Dict[str, Any] = {
        "pid": int(pid),
        "requested_priority": "BELOW_NORMAL",
        "requested_priority_class": BELOW_NORMAL_PRIORITY_CLASS,
        "requested_affinity_mask": int(mask),
        "priority_set_ok": False,
        "affinity_set_ok": False,
        "actual_priority_class": None,
        "actual_priority_class_name": None,
        "actual_affinity_mask": None,
        "system_affinity_mask": None,
        "configured_utc": utc_now_iso(),
        "error": None,
        "handle_source": "popen" if handle else "openprocess",
    }
    if not IS_WINDOWS:
        info["error"] = "not-windows"
        return info
    own_handle = handle is None
    if own_handle:
        # Note: this sandbox denies OpenProcess with PROCESS_SET_INFORMATION, so the reliable
        # path is the CreateProcess handle owned by subprocess.Popen (still the real engine PID).
        handle = open_process(
            pid,
            PROCESS_SET_INFORMATION | PROCESS_QUERY_INFORMATION | PROCESS_QUERY_LIMITED_INFORMATION,
        )
        if not handle:
            info["error"] = "OpenProcess failed: %s" % ctypes.get_last_error()
            return info
    try:
        info["priority_set_ok"] = bool(
            _KERNEL32.SetPriorityClass(ctypes.c_void_p(int(handle)), BELOW_NORMAL_PRIORITY_CLASS)
        )
        info["affinity_set_ok"] = bool(
            _KERNEL32.SetProcessAffinityMask(
                ctypes.c_void_p(int(handle)), ctypes.c_size_t(int(mask))
            )
        )
        info["actual_priority_class"] = int(_KERNEL32.GetPriorityClass(ctypes.c_void_p(int(handle))))
        info["actual_priority_class_name"] = priority_class_name(info["actual_priority_class"])
        proc_mask = ctypes.c_size_t(0)
        sys_mask = ctypes.c_size_t(0)
        if _KERNEL32.GetProcessAffinityMask(
            ctypes.c_void_p(int(handle)), ctypes.byref(proc_mask), ctypes.byref(sys_mask)
        ):
            info["actual_affinity_mask"] = int(proc_mask.value)
            info["system_affinity_mask"] = int(sys_mask.value)
        if not info["priority_set_ok"] or not info["affinity_set_ok"]:
            info["error"] = "set failed: %s" % ctypes.get_last_error()
    finally:
        if own_handle:
            close_handle(handle)
    return info


def enumerate_processes() -> List[Dict[str, Any]]:
    """All processes: PID, image name, parent PID, thread count (Toolhelp snapshot)."""
    if not IS_WINDOWS:
        return []
    entries: List[Dict[str, Any]] = []
    snapshot = _KERNEL32.CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0)
    if not snapshot or snapshot == INVALID_HANDLE_VALUE:
        return entries
    try:
        entry = PROCESSENTRY32W()
        entry.dwSize = ctypes.sizeof(PROCESSENTRY32W)
        more = _KERNEL32.Process32FirstW(ctypes.c_void_p(snapshot), ctypes.byref(entry))
        while more:
            entries.append(
                {
                    "pid": int(entry.th32ProcessID),
                    "parent_pid": int(entry.th32ParentProcessID),
                    "thread_count": int(entry.cntThreads),
                    "exe_name": str(entry.szExeFile),
                }
            )
            more = _KERNEL32.Process32NextW(ctypes.c_void_p(snapshot), ctypes.byref(entry))
    finally:
        close_handle(snapshot)
    return entries


def process_image_path(pid: int) -> Optional[str]:
    if not IS_WINDOWS:
        return None
    handle = open_process(pid, PROCESS_QUERY_LIMITED_INFORMATION)
    if not handle:
        return None
    try:
        buffer = ctypes.create_unicode_buffer(1024)
        size = ctypes.c_ulong(len(buffer))
        if _KERNEL32.QueryFullProcessImageNameW(
            ctypes.c_void_p(handle), 0, buffer, ctypes.byref(size)
        ):
            return buffer.value
        return None
    finally:
        close_handle(handle)


def sample_engine_processes(engine_path: str) -> Dict[str, Any]:
    engine_basename = Path(engine_path).name.lower()
    matches: List[Dict[str, Any]] = []
    all_entries = enumerate_processes()
    for entry in all_entries:
        if entry["exe_name"].lower() != engine_basename:
            continue
        access = read_priority_affinity(entry["pid"])
        matches.append(
            {
                "pid": entry["pid"],
                "parent_pid": entry["parent_pid"],
                "thread_count": entry["thread_count"],
                "exe_name": entry["exe_name"],
                "image_path": process_image_path(entry["pid"]),
                "priority_class": access["actual_priority_class"],
                "priority_class_name": access["actual_priority_class_name"],
                "affinity_mask": access["actual_affinity_mask"],
                "readable": access["readable"],
                "error": access["error"],
            }
        )
    return {
        "schema": SAMPLE_SCHEMA,
        "sampled_utc": utc_now_iso(),
        "engine_basename": Path(engine_path).name,
        "process_count_total": len(all_entries),
        "engine_process_count": len(matches),
        "engine_processes": matches,
    }


def kill_process_tree(pid: int, handle: Optional[int] = None) -> Dict[str, Any]:
    """Kill the whole process tree (contract 2.4). Returns what was attempted."""
    result: Dict[str, Any] = {"pid": int(pid), "taskkill_returncode": None, "terminate_fallback": False}
    if not IS_WINDOWS:
        try:
            os.kill(pid, 9)
            result["taskkill_returncode"] = 0
        except Exception as exc:  # pragma: no cover - non-Windows
            result["error"] = str(exc)
        return result
    try:
        result["taskkill_returncode"] = subprocess.call(
            ["taskkill", "/PID", str(int(pid)), "/T", "/F"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except Exception as exc:
        result["error"] = str(exc)
    if result["taskkill_returncode"] not in (0, 128):
        PROCESS_TERMINATE = 0x0001
        fallback_handle = handle
        own_handle = fallback_handle is None
        if own_handle:
            fallback_handle = open_process(pid, PROCESS_TERMINATE)
        if fallback_handle:
            try:
                result["terminate_fallback"] = bool(
                    _KERNEL32.TerminateProcess(ctypes.c_void_p(int(fallback_handle)), 1)
                )
            finally:
                if own_handle:
                    close_handle(fallback_handle)
    return result


# --------------------------------------------------------------------------------------
# Plan loading / expected task derivation (contract 3.1)
# --------------------------------------------------------------------------------------
class MergeRejected(Exception):
    """Raised whenever a merger validation fails; results.json must not be produced."""


def load_trusted_plan(plan_path: Path) -> Tuple[Dict[str, Any], str, bytes]:
    if not plan_path.is_file():
        raise MergeRejected("trusted plan file not found: %s" % plan_path)
    raw = plan_path.read_bytes()
    sha = hashlib.sha256(raw).hexdigest()
    try:
        plan = json.loads(raw.decode("utf-8"))
    except Exception as exc:
        raise MergeRejected("trusted plan file is not valid UTF-8 JSON: %s" % exc)
    if not isinstance(plan, dict):
        raise MergeRejected("trusted plan root is not a JSON object")
    if plan.get("schema") != PLAN_SCHEMA:
        raise MergeRejected(
            "trusted plan schema mismatch: expected %r, got %r" % (PLAN_SCHEMA, plan.get("schema"))
        )
    return plan, sha, raw


def derive_expected_tasks(plan: Dict[str, Any], stage: str) -> List[Tuple[int, int, int, str, str, str]]:
    """Expected task set derived ONLY from the trusted plan plus the stage name (contract 3.1)."""
    if stage not in STAGES:
        raise MergeRejected("unsupported stage %r (allowed: %s)" % (stage, list(STAGES)))
    max_ticks = plan.get("max_ticks_per_game")
    if not is_int(max_ticks) or max_ticks <= 0:
        raise MergeRejected("plan max_ticks_per_game must be a positive integer")
    analysis = plan.get("analysis")
    if not isinstance(analysis, dict) or not all(
        key in analysis for key in ("bootstrap_repetitions", "bootstrap_seed", "confidence_level")
    ):
        raise MergeRejected("plan analysis block is missing required keys")

    arms = plan.get("arms")
    if not isinstance(arms, list) or not arms:
        raise MergeRejected("plan arms must be a non-empty list")
    arm_rows: List[Tuple[str, str, str]] = []
    seen_ids = set()
    for arm in arms:
        if not isinstance(arm, dict):
            raise MergeRejected("plan arm entry is not an object: %r" % (arm,))
        arm_id = arm.get("arm_id")
        focal_policy = arm.get("focal_policy")
        opponent_policy = arm.get("opponent_policy")
        if not isinstance(arm_id, str) or not arm_id:
            raise MergeRejected("plan arm missing arm_id: %r" % (arm,))
        if not isinstance(focal_policy, str) or not focal_policy:
            raise MergeRejected("plan arm %s missing focal_policy" % arm_id)
        if not isinstance(opponent_policy, str) or not opponent_policy:
            raise MergeRejected("plan arm %s missing opponent_policy" % arm_id)
        if arm_id in seen_ids:
            raise MergeRejected("plan declares duplicate arm_id %r" % arm_id)
        seen_ids.add(arm_id)
        arm_rows.append((arm_id, focal_policy, opponent_policy))

    stages = plan.get("stages")
    if not isinstance(stages, dict):
        raise MergeRejected("plan stages must be an object")
    stage_config = stages.get(stage)
    if not isinstance(stage_config, dict):
        raise MergeRejected("plan does not define stage %r" % stage)

    tasks: List[Tuple[int, int, int, str, str, str]] = []
    seen_tasks = set()
    for seats in SEAT_COUNTS:
        seeds = stage_config.get(str(seats))
        if not isinstance(seeds, list) or not seeds:
            raise MergeRejected("plan stage %r has no seed list for seats=%d" % (stage, seats))
        local_seen = set()
        for seed in seeds:
            if not is_int(seed):
                raise MergeRejected("plan seed %r for seats=%d is not an integer" % (seed, seats))
            if seed in local_seen:
                raise MergeRejected("plan declares duplicate seed %d for seats=%d" % (seed, seats))
            local_seen.add(seed)
            for focal_seat in range(1, seats + 1):
                for arm_id, focal_policy, opponent_policy in arm_rows:
                    key = (seats, int(seed), focal_seat, arm_id, focal_policy, opponent_policy)
                    if key in seen_tasks:
                        raise MergeRejected("plan derives duplicate expected task: %r" % (key,))
                    seen_tasks.add(key)
                    tasks.append(key)
    if not tasks:
        raise MergeRejected("plan derives 0 expected tasks for stage %r" % stage)
    return tasks


# --------------------------------------------------------------------------------------
# Log scanning (contract section 0 noise signature must be reported separately)
# --------------------------------------------------------------------------------------
def scan_logs(output_root: Path) -> Dict[str, Any]:
    files = sorted(
        list(output_root.glob("engine_*.log")) + list(output_root.glob("stdout_*.log")),
        key=lambda p: p.name,
    )
    scan: Dict[str, Any] = {
        "files_scanned": [p.name for p in files],
        "known_noise": {
            "signatures": list(KNOWN_NOISE_SIGNATURES),
            "count": 0,
            "locations": [],
        },
        "fatal": {},
        "report_only": {},
        "samples": {},
    }
    for name, _pattern in FATAL_LOG_PATTERNS:
        scan["fatal"][name] = 0
    for name, _pattern in REPORT_ONLY_LOG_PATTERNS:
        scan["report_only"][name] = 0
    for name in [n for n, _ in FATAL_LOG_PATTERNS] + [n for n, _ in REPORT_ONLY_LOG_PATTERNS]:
        scan["samples"][name] = []

    for path in files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except Exception as exc:
            scan["report_only"]["other_error"] = scan["report_only"].get("other_error", 0) + 1
            scan["samples"].setdefault("other_error", []).append(
                {"file": path.name, "line": 0, "text": "could not read log: %s" % exc}
            )
            continue
        for lineno, line in enumerate(text.splitlines(), start=1):
            stripped = line.strip()
            if not stripped:
                continue
            if any(signature in line for signature in KNOWN_NOISE_SIGNATURES):
                scan["known_noise"]["count"] += 1
                if len(scan["known_noise"]["locations"]) < 16:
                    scan["known_noise"]["locations"].append({"file": path.name, "line": lineno})
                continue
            matched_fatal = False
            for name, pattern in FATAL_LOG_PATTERNS:
                if pattern.search(line):
                    scan["fatal"][name] += 1
                    if len(scan["samples"][name]) < 20:
                        scan["samples"][name].append(
                            {"file": path.name, "line": lineno, "text": stripped[:400]}
                        )
                    matched_fatal = True
                    break
            if matched_fatal:
                continue
            for name, pattern in REPORT_ONLY_LOG_PATTERNS:
                if pattern.search(line):
                    scan["report_only"][name] += 1
                    if len(scan["samples"][name]) < 20:
                        scan["samples"][name].append(
                            {"file": path.name, "line": lineno, "text": stripped[:400]}
                        )
                    break
    scan["fatal_total"] = sum(scan["fatal"].values())
    scan["report_only_total"] = sum(scan["report_only"].values())
    scan["clean"] = (
        scan["fatal_total"] == 0
        and scan["report_only"].get("warning", 0) == 0
        and scan["report_only"].get("leak", 0) == 0
        and scan["report_only"].get("other_error", 0) == 0
    )
    return scan


# --------------------------------------------------------------------------------------
# Shard launching
# --------------------------------------------------------------------------------------
def build_engine_command(
    engine: str,
    project_root: Path,
    output_root: Path,
    stage: str,
    plan_path: Path,
    shard_id: int,
    num_shards: int,
) -> List[str]:
    return [
        engine,
        "--headless",
        "--path",
        str(project_root),
        "--log-file",
        str(output_root / ("engine_%d.log" % shard_id)),
        "--script",
        RUNNER_SCRIPT,
        "--",
        output_root.as_posix(),
        stage,
        plan_path.as_posix(),
        str(shard_id),
        str(num_shards),
    ]


def _clean_results_file(output_root: Path) -> None:
    """Delete stale results.json and its temporaries (contract 3.3)."""
    for candidate in [output_root / "results.json"]:
        try:
            if candidate.is_file() or candidate.is_symlink():
                candidate.unlink()
        except Exception as exc:
            print("Warning: could not delete %s: %s" % (candidate, exc))
    for tmp in output_root.glob("results.json.tmp*"):
        try:
            tmp.unlink()
        except Exception:
            pass


def _prepare_output_root(output_root: Path, force: bool) -> Optional[str]:
    run_artifacts: List[Path] = []
    if output_root.exists():
        run_artifacts = (
            list(output_root.glob("results_shard_*.json"))
            + list(output_root.glob("results.json*"))
            + list(output_root.glob("engine_*.log"))
            + list(output_root.glob("stdout_*.log"))
            + [output_root / "execution.json", output_root / "process_samples.json"]
        )
        run_artifacts = [p for p in run_artifacts if p.exists()]
        if run_artifacts and not force:
            return (
                "output directory %s already contains experiment artifacts (%d files); "
                "use a fresh directory or pass --force to clean them"
                % (output_root, len(run_artifacts))
            )
        if force:
            for artifact in run_artifacts:
                try:
                    artifact.unlink()
                except Exception as exc:
                    print("Warning: could not delete %s: %s" % (artifact, exc))
    else:
        output_root.mkdir(parents=True, exist_ok=True)
    _clean_results_file(output_root)
    return None


def run_experiment(args: argparse.Namespace) -> int:
    output_root: Path = args.output_root.resolve()
    project_root: Path = (args.project_root or PROJECT_ROOT).resolve()
    plan_path: Path = args.plan_path.resolve()
    stage: str = args.stage
    num_shards: int = args.num_shards
    engine: str = args.engine
    shard_timeout: float = float(args.shard_timeout)
    affinity_base: int = int(args.affinity_base)

    if num_shards < 1:
        print("Error: --num-shards must be >= 1")
        return 1
    if affinity_base < 0 or affinity_base + num_shards > 32:
        print("Error: --affinity-base must be >= 0 and base + num-shards <= 32")
        return 1
    if num_shards > MAX_PARALLEL_ENGINES:
        print(
            "Error: contract 3.4 allows at most %d concurrent real engines, requested %d"
            % (MAX_PARALLEL_ENGINES, num_shards)
        )
        return 1
    if not Path(engine).is_file():
        print("Error: engine executable not found: %s" % engine)
        return 1

    prepare_error = _prepare_output_root(output_root, bool(args.force))
    if prepare_error:
        print("Error: " + prepare_error)
        return 1

    # Fail fast on a bad plan, before spending engine time.
    try:
        plan, plan_sha, _plan_raw = load_trusted_plan(plan_path)
        expected_tasks = derive_expected_tasks(plan, stage)
    except MergeRejected as exc:
        print("Error: invalid plan: %s" % exc)
        return 1

    print("=== R7 experiment: stage=%s shards=%d ===" % (stage, num_shards))
    print("Output:     %s" % output_root)
    print("Plan:       %s (sha256: %s...)" % (plan_path, plan_sha[:16]))
    print("Engine:     %s" % engine)
    print(
        "Expected:   %d tasks = %d arms x (%s)"
        % (
            len(expected_tasks),
            len(plan["arms"]),
            ", ".join(
                "%s=%d seeds x %d seats" % (s, len(plan["stages"][stage][str(s)]), s) for s in SEAT_COUNTS
            ),
        )
    )
    preflight = sample_engine_processes(engine)
    print(
        "Preflight:  %d engine process(es) already running on this machine"
        % preflight["engine_process_count"]
    )

    started_monotonic = time.monotonic()
    started_utc = utc_now_iso()
    started_epoch = time.time()

    shards: List[Dict[str, Any]] = []
    for shard_id in range(num_shards):
        command = build_engine_command(
            engine, project_root, output_root, stage, plan_path, shard_id, num_shards
        )
        engine_log = output_root / ("engine_%d.log" % shard_id)
        stdout_log = output_root / ("stdout_%d.log" % shard_id)
        stdout_handle = open(stdout_log, "w", encoding="utf-8", errors="replace")
        launch_monotonic = time.monotonic()
        process = subprocess.Popen(
            command,
            stdout=stdout_handle,
            stderr=subprocess.STDOUT,
            cwd=str(project_root),
            creationflags=0x00000200,  # CREATE_NEW_PROCESS_GROUP
        )
        process_handle: Optional[int] = None
        try:
            # CreateProcess handle for the real engine PID. Using it is required here because
            # this sandbox denies OpenProcess(PROCESS_SET_INFORMATION) on child PIDs.
            process_handle = int(process._handle)  # type: ignore[attr-defined]
        except Exception:
            process_handle = None
        mask = 1 << (affinity_base + shard_id)
        shard: Dict[str, Any] = {
            "shard_id": shard_id,
            "command": command,
            "pid": process.pid,
            "process_handle": process_handle,
            "launch_utc": utc_now_iso(),
            "launch_epoch": time.time(),
            "launch_monotonic": launch_monotonic,
            "engine_log": str(engine_log),
            "stdout_log": str(stdout_log),
            "configure": configure_priority_affinity(process.pid, mask, process_handle),
            "expected_affinity_mask": mask,
            "exit_code": None,
            "timed_out": False,
            "finished_utc": None,
            "elapsed_seconds": None,
            "kill": None,
            "process": process,
            "stdout_handle": stdout_handle,
        }
        shards.append(shard)
        print(
            "  [shard %d/%d] launched PID %d (requested BELOW_NORMAL + affinity mask %d)"
            % (shard_id, num_shards, process.pid, mask)
        )

    # Contract 3.4: read back the real engine PID ~1.5 s after launch.
    settle_until = shards[-1]["launch_monotonic"] + LAUNCH_SETTLE_SECONDS
    now = time.monotonic()
    if settle_until > now:
        time.sleep(settle_until - now)
    for shard in shards:
        readback = read_priority_affinity(shard["pid"], shard.get("process_handle"))
        readback["readback_utc"] = utc_now_iso()
        shard["readback"] = readback
        print(
            "  [shard %d] readback pid=%d priority=%s(0x%X) affinity=%s readable=%s"
            % (
                shard["shard_id"],
                shard["pid"],
                readback["actual_priority_class_name"],
                readback["actual_priority_class"] or 0,
                readback["actual_affinity_mask"],
                readback["readable"],
            )
        )

    # One full Godot process sample while the shards are running.
    sample = sample_engine_processes(engine)
    expected_pid_to_shard = {shard["pid"]: shard["shard_id"] for shard in shards}
    expected_pid_to_mask = {shard["pid"]: shard["expected_affinity_mask"] for shard in shards}
    pid_to_handle = {
        shard["pid"]: shard.get("process_handle") for shard in shards if shard.get("process_handle")
    }
    for entry in sample["engine_processes"]:
        owner = expected_pid_to_shard.get(entry["pid"])
        if owner is not None:
            # Authoritative read for our own engines through the CreateProcess handle.
            access = read_priority_affinity(entry["pid"], pid_to_handle.get(entry["pid"]))
            entry["priority_class"] = access["actual_priority_class"]
            entry["priority_class_name"] = access["actual_priority_class_name"]
            entry["affinity_mask"] = access["actual_affinity_mask"]
            entry["readable"] = access["readable"]
            entry["error"] = access["error"]
            entry["handle_source"] = access["handle_source"]
        entry["owned_by_this_run"] = owner is not None
        entry["expected_shard_id"] = owner
        entry["expected_affinity_mask"] = expected_pid_to_mask.get(entry["pid"])
        entry["affinity_authorized"] = (
            owner is not None and entry["affinity_mask"] == expected_pid_to_mask.get(entry["pid"])
        )
    owned = [e for e in sample["engine_processes"] if e["owned_by_this_run"]]
    sample["verification"] = {
        "expected_engine_pids": {str(k): v for k, v in expected_pid_to_shard.items()},
        "owned_engine_processes_found": [e["pid"] for e in owned],
        "owned_engine_process_count": len(owned),
        "owned_all_present": len(owned) == len(shards),
        "owned_priority_all_below_normal": all(
            e["priority_class"] == BELOW_NORMAL_PRIORITY_CLASS for e in owned
        ),
        "owned_affinity_all_authorized": all(e["affinity_authorized"] for e in owned),
        "owned_engine_process_count_at_or_below_cap": len(owned) <= MAX_PARALLEL_ENGINES,
        "foreign_engine_process_count": sample["engine_process_count"] - len(owned),
        "foreign_engine_processes": [
            {"pid": e["pid"], "priority_class_name": e["priority_class_name"], "affinity_mask": e["affinity_mask"]}
            for e in sample["engine_processes"]
            if not e["owned_by_this_run"]
        ],
        "machine_engine_process_count": sample["engine_process_count"],
    }
    write_json_atomic(output_root / "process_samples.json", sample)
    print(
        "Process sample: %d engine process(es) total, %d owned by this run (expected %d), "
        "priority-below-normal=%s, affinity-authorized=%s"
        % (
            sample["engine_process_count"],
            len(owned),
            len(shards),
            sample["verification"]["owned_priority_all_below_normal"],
            sample["verification"]["owned_affinity_all_authorized"],
        )
    )

    # Wait with a per-shard wall-clock timeout; kill the process tree on timeout.
    alive = list(shards)
    while alive:
        now_monotonic = time.monotonic()
        for shard in list(alive):
            if shard["process"].poll() is None:
                if now_monotonic - shard["launch_monotonic"] >= shard_timeout:
                    shard["timed_out"] = True
                    shard["kill"] = kill_process_tree(
                        shard["pid"], shard.get("process_handle")
                    )
                    print(
                        "  [shard %d] TIMEOUT after %.1fs, process tree kill requested (PID %d)"
                        % (shard["shard_id"], now_monotonic - shard["launch_monotonic"], shard["pid"])
                    )
        for shard in list(alive):
            exit_code = shard["process"].poll()
            if exit_code is not None:
                shard["exit_code"] = int(exit_code)
                shard["finished_utc"] = utc_now_iso()
                shard["elapsed_seconds"] = time.monotonic() - shard["launch_monotonic"]
                shard["stdout_handle"].close()
                alive.remove(shard)
        if not alive:
            break
        shard = alive[0]
        remaining = shard_timeout - (time.monotonic() - shard["launch_monotonic"])
        try:
            shard["process"].wait(timeout=max(0.02, min(2.0, remaining)))
        except subprocess.TimeoutExpired:
            pass

    # Reap any shard whose timeout kill landed after the last poll.
    for shard in shards:
        if shard["exit_code"] is None:
            try:
                shard["process"].wait(timeout=10.0)
            except subprocess.TimeoutExpired:
                shard["kill_after_timeout"] = kill_process_tree(
                    shard["pid"], shard.get("process_handle")
                )
                try:
                    shard["process"].wait(timeout=10.0)
                except subprocess.TimeoutExpired:
                    pass
            shard["exit_code"] = shard["process"].poll()
            shard["finished_utc"] = utc_now_iso()
            shard["elapsed_seconds"] = time.monotonic() - shard["launch_monotonic"]
            try:
                shard["stdout_handle"].close()
            except Exception:
                pass

    finished_utc = utc_now_iso()
    total_elapsed_s = time.monotonic() - started_monotonic
    print("All shards finished in %.2fs" % total_elapsed_s)

    log_scan = scan_logs(output_root)
    timed_out_shards = [s["shard_id"] for s in shards if s["timed_out"]]
    nonzero_shards = [s["shard_id"] for s in shards if s["exit_code"] not in (0, 1)]

    execution: Dict[str, Any] = {
        "schema": EXECUTION_SCHEMA,
        "stage": stage,
        "shards": num_shards,
        "output_dir": str(output_root),
        "project_root": str(project_root),
        "engine": engine,
        "plan_path": str(plan_path),
        "plan_sha256": plan_sha,
        "expected_task_count": len(expected_tasks),
        "started_utc": started_utc,
        "started_epoch": started_epoch,
        "finished_utc": finished_utc,
        "elapsed_seconds": total_elapsed_s,
        "shard_timeout_seconds": shard_timeout,
        "resource_limits": {
            "max_parallel_engines": MAX_PARALLEL_ENGINES,
            "priority_class": "BELOW_NORMAL(0x4000)",
            "affinity_policy": "1 << (affinity_base + shard_id)",
            "affinity_base": affinity_base,
            "launch_settle_seconds": LAUNCH_SETTLE_SECONDS,
            "per_game_timeout_seconds": 180,
        },
        "preflight_engine_sample": preflight,
        "process_sample_file": str(output_root / "process_samples.json"),
        "process_sample_verification": sample["verification"],
        "shards_detail": [],
        "return_codes": [s["exit_code"] for s in shards],
        "timed_out_shards": timed_out_shards,
        "failed_shards_count": len(nonzero_shards),
        "log_scan": log_scan,
        "merge": {"attempted": False, "return_code": None, "results_file": None},
    }
    for shard in shards:
        readback = shard.get("readback") or {}
        configure = shard["configure"]
        priority_readback = {
            "requested": "BELOW_NORMAL",
            "requested_class": BELOW_NORMAL_PRIORITY_CLASS,
            "actual_class": readback.get("actual_priority_class"),
            "actual_name": readback.get("actual_priority_class_name"),
            "ok": readback.get("actual_priority_class") == BELOW_NORMAL_PRIORITY_CLASS,
            "readback_utc": readback.get("readback_utc"),
        }
        affinity_readback = {
            "requested_mask": shard["expected_affinity_mask"],
            "actual_mask": readback.get("actual_affinity_mask"),
            "ok": readback.get("actual_affinity_mask") == shard["expected_affinity_mask"],
            "system_mask": readback.get("system_affinity_mask"),
        }
        execution["shards_detail"].append(
            {
                "shard_id": shard["shard_id"],
                "pid": shard["pid"],
                "command": shard["command"],
                "launch_utc": shard["launch_utc"],
                "launch_epoch": shard["launch_epoch"],
                "engine_log": shard["engine_log"],
                "stdout_log": shard["stdout_log"],
                "priority_configure": configure,
                "priority_readback": priority_readback,
                "affinity_readback": affinity_readback,
                "exit_code": shard["exit_code"],
                "timed_out": shard["timed_out"],
                "kill": shard["kill"],
                "finished_utc": shard["finished_utc"],
                "elapsed_seconds": shard["elapsed_seconds"],
            }
        )

    def _persist_execution() -> None:
        write_json_atomic(output_root / "execution.json", execution)

    if timed_out_shards:
        _persist_execution()
        print("Error: shard timeout for shards %s; no merge attempted (contract 2.4)" % timed_out_shards)
        return 1
    if nonzero_shards:
        _persist_execution()
        print(
            "Error: shard(s) %s returned unexpected exit codes %s; no merge attempted"
            % (nonzero_shards, [s["exit_code"] for s in shards if s["shard_id"] in nonzero_shards])
        )
        return 1
    missing_readbacks = [
        s["shard_id"]
        for s in shards
        if not (s.get("readback") or {}).get("readable")
    ]
    if missing_readbacks:
        _persist_execution()
        print("Error: could not read back priority/affinity for shards %s" % missing_readbacks)
        return 1
    bad_priority = [d["shard_id"] for d in execution["shards_detail"] if not d["priority_readback"]["ok"]]
    bad_affinity = [d["shard_id"] for d in execution["shards_detail"] if not d["affinity_readback"]["ok"]]
    if bad_priority or bad_affinity:
        _persist_execution()
        print(
            "Error: resource limit readback mismatch (priority shards=%s, affinity shards=%s)"
            % (bad_priority, bad_affinity)
        )
        return 1
    if log_scan["fatal_total"] > 0:
        _persist_execution()
        print(
            "Error: engine logs contain %d fatal script/parse/compile/invalid-call lines; "
            "no merge attempted (see execution.json log_scan)" % log_scan["fatal_total"]
        )
        return 1

    # Merge boundary: run-start epoch is the freshness floor for shard file mtimes.
    merge_rc = merge_shards(
        output_root=output_root,
        stage=stage,
        plan_path=plan_path,
        num_shards=num_shards,
        expected_plan_sha256=plan_sha,
        run_start_epoch=started_epoch,
        total_elapsed_s=total_elapsed_s,
    )
    execution["merge"] = {
        "attempted": True,
        "return_code": merge_rc,
        "results_file": str(output_root / "results.json") if merge_rc == 0 else None,
    }
    _persist_execution()
    return merge_rc


# --------------------------------------------------------------------------------------
# Strict merger (contract 3.3)
# --------------------------------------------------------------------------------------
def _expect(condition: bool, message: str) -> None:
    if not condition:
        raise MergeRejected(message)


def _task_sort_key(game: Dict[str, Any]) -> Tuple[int, int, int, str, str, str, str]:
    return (
        int(game.get("seats", 0)),
        int(game.get("seed", 0)),
        int(game.get("focal_seat", 0)),
        str(game.get("arm_id", "")),
        str(game.get("comparison", "")),
        str(game.get("focal_policy", "")),
        str(game.get("opponent_policy", "")),
    )


def _validate_game_row(shard_id: int, game: Any) -> Tuple[int, int, int, str, str, str]:
    _expect(isinstance(game, dict), "shard %d contains a non-object game row: %r" % (shard_id, game))
    for field in REQUIRED_GAME_FIELDS:
        _expect(field in game, "shard %d game row missing required field %r" % (shard_id, field))

    arm_id = game["arm_id"]
    comparison = game["comparison"]
    _expect(isinstance(arm_id, str) and arm_id, "shard %d game arm_id is not a non-empty string" % shard_id)
    _expect(
        isinstance(comparison, str) and comparison == arm_id,
        "shard %d game comparison %r does not equal arm_id %r (arm_id/comparison consistency)"
        % (shard_id, comparison, arm_id),
    )
    _expect(is_int(game["seed"]), "shard %d game seed is not an integer" % shard_id)
    _expect(is_int(game["seats"]), "shard %d game seats is not an integer" % shard_id)
    seats = int(game["seats"])
    _expect(seats in SEAT_COUNTS, "shard %d game has undeclared seats value %r" % (shard_id, seats))
    _expect(is_int(game["focal_seat"]), "shard %d game focal_seat is not an integer" % shard_id)
    focal_seat = int(game["focal_seat"])
    _expect(
        1 <= focal_seat <= seats,
        "shard %d game focal_seat %d outside 1..%d" % (shard_id, focal_seat, seats),
    )
    for field in ("focal_policy", "opponent_policy", "focal_identity", "focal_camp", "winning_camp"):
        _expect(isinstance(game[field], str), "shard %d game field %r is not a string" % (shard_id, field))
    _expect(game["focal_policy"], "shard %d game focal_policy is empty" % shard_id)
    _expect(game["opponent_policy"], "shard %d game opponent_policy is empty" % shard_id)
    _expect(isinstance(game["ok"], bool), "shard %d game ok is not a boolean" % shard_id)
    _expect(
        is_int(game["illegal_inputs"]) and int(game["illegal_inputs"]) >= 0,
        "shard %d game illegal_inputs is not a non-negative integer" % shard_id,
    )
    for field in ("ticks", "turns", "inputs", "events", "total_game_us"):
        _expect(
            is_int(game[field]) and int(game[field]) >= 0,
            "shard %d game field %r is not a non-negative integer" % (shard_id, field),
        )
    _expect(isinstance(game["decision_us"], dict), "shard %d game decision_us is not an object" % shard_id)
    _expect(isinstance(game["tick_us"], dict), "shard %d game tick_us is not an object" % shard_id)

    # Per-game internal consistency: focal_win must follow from the recorded camps.
    _expect(is_int(game["focal_win"]), "shard %d game focal_win is not an integer" % shard_id)
    focal_camp = str(game["focal_camp"])
    winning_camp = str(game["winning_camp"])
    expected_focal_win = 1 if (focal_camp != "" and focal_camp == winning_camp) else 0
    _expect(
        int(game["focal_win"]) == expected_focal_win,
        "shard %d game focal_win=%r inconsistent with focal_camp=%r winning_camp=%r (expected %d)"
        % (shard_id, game["focal_win"], focal_camp, winning_camp, expected_focal_win),
    )

    return (
        seats,
        int(game["seed"]),
        focal_seat,
        arm_id,
        str(game["focal_policy"]),
        str(game["opponent_policy"]),
    )


def merge_shards(
    output_root: Path,
    stage: str,
    plan_path: Path,
    num_shards: int,
    expected_plan_sha256: Optional[str] = None,
    run_start_epoch: Optional[float] = None,
    total_elapsed_s: float = 0.0,
) -> int:
    """Validate and merge results_shard_<i>.json into results.json (contract 3.3).

    Any validation failure: old/stale results.json is deleted and no new results.json is written.
    """
    output_root = Path(output_root).resolve()
    plan_path = Path(plan_path).resolve()

    # Contract 3.3: delete a pre-existing results.json before any validation decision.
    _clean_results_file(output_root)

    try:
        return _merge_validated(
            output_root=output_root,
            stage=stage,
            plan_path=plan_path,
            num_shards=num_shards,
            expected_plan_sha256=expected_plan_sha256,
            run_start_epoch=run_start_epoch,
            total_elapsed_s=total_elapsed_s,
        )
    except MergeRejected as exc:
        _clean_results_file(output_root)
        print("MERGE REJECTED: %s" % exc)
        print("No results.json was produced.")
        return 1
    except Exception as exc:  # fail closed on unexpected errors
        _clean_results_file(output_root)
        print("MERGE REJECTED: unexpected error: %s: %s" % (type(exc).__name__, exc))
        print("No results.json was produced.")
        return 1


def _merge_validated(
    output_root: Path,
    stage: str,
    plan_path: Path,
    num_shards: int,
    expected_plan_sha256: Optional[str],
    run_start_epoch: Optional[float],
    total_elapsed_s: float,
) -> int:
    _expect(output_root.is_dir(), "output directory does not exist: %s" % output_root)
    _expect(num_shards >= 1, "num_shards must be >= 1")
    _expect(run_start_epoch is not None, "cannot establish run start time for the mtime freshness check")

    plan, plan_sha, _plan_raw = load_trusted_plan(plan_path)
    if expected_plan_sha256:
        _expect(
            expected_plan_sha256 == plan_sha,
            "plan file sha256 mismatch: expected %s, actual %s"
            % (expected_plan_sha256, plan_sha),
        )
    expected_tasks = derive_expected_tasks(plan, stage)
    _expect(len(expected_tasks) > 0, "plan derives 0 expected tasks for stage %r" % stage)

    expected_tasks_set = set(expected_tasks)
    mtime_floor = float(run_start_epoch) - STALE_MTIME_TOLERANCE_S

    all_games: List[Dict[str, Any]] = []
    seen_tasks: set = set()
    expected_engine: Optional[str] = None

    for shard_id in range(num_shards):
        shard_path = output_root / ("results_shard_%d.json" % shard_id)
        _expect(shard_path.is_file(), "missing shard file for shard %d: %s" % (shard_id, shard_path))
        mtime = shard_path.stat().st_mtime
        _expect(
            mtime >= mtime_floor,
            "shard %d is stale: mtime %.3f is older than run start %.3f (tolerance %.1fs); "
            "refusing to mix old results" % (shard_id, mtime, float(run_start_epoch), STALE_MTIME_TOLERANCE_S),
        )
        try:
            data = json.loads(shard_path.read_text(encoding="utf-8"))
        except Exception as exc:
            raise MergeRejected("shard %d is not valid UTF-8 JSON: %s" % (shard_id, exc))
        _expect(isinstance(data, dict), "shard %d root is not a JSON object" % shard_id)
        _expect(
            data.get("schema") == RESULTS_SCHEMA,
            "shard %d schema mismatch: expected %r, got %r"
            % (shard_id, RESULTS_SCHEMA, data.get("schema")),
        )
        _expect(
            data.get("stage") == stage,
            "shard %d stage mismatch: expected %r, got %r" % (shard_id, stage, data.get("stage")),
        )
        _expect(
            data.get("shard_id") == shard_id,
            "shard %d declares shard_id %r, expected %d" % (shard_id, data.get("shard_id"), shard_id),
        )
        _expect(
            data.get("num_shards") == num_shards,
            "shard %d declares num_shards %r, expected %d"
            % (shard_id, data.get("num_shards"), num_shards),
        )
        _expect(
            data.get("plan_sha256") == plan_sha,
            "shard %d plan_sha256 mismatch: expected %s, got %r"
            % (shard_id, plan_sha, data.get("plan_sha256")),
        )
        embedded_plan = data.get("plan")
        _expect(
            isinstance(embedded_plan, dict),
            "shard %d is missing the embedded plan object" % shard_id,
        )
        _expect(
            embedded_plan == plan,
            "shard %d embedded plan does not match the trusted plan content" % shard_id,
        )
        shard_engine = data.get("engine")
        _expect(
            isinstance(shard_engine, str) and shard_engine,
            "shard %d is missing the engine version string" % shard_id,
        )
        if expected_engine is None:
            expected_engine = shard_engine
        else:
            _expect(
                shard_engine == expected_engine,
                "shard %d engine mismatch: shard 0=%r, shard %d=%r"
                % (shard_id, expected_engine, shard_id, shard_engine),
            )
        _expect(
            data.get("mode") in ("engine", "unit"),
            "shard %d declares invalid mode %r" % (shard_id, data.get("mode")),
        )
        elapsed_us = data.get("elapsed_us")
        _expect(
            is_int(elapsed_us) and elapsed_us >= 0,
            "shard %d elapsed_us is not a non-negative integer" % shard_id,
        )

        games = data.get("games")
        _expect(isinstance(games, list), "shard %d games is not a list" % shard_id)
        declared_total = data.get("total_games")
        _expect(
            is_int(declared_total) and declared_total == len(games),
            "shard %d total_games declaration mismatch: games=%d, declared=%r"
            % (shard_id, len(games), declared_total),
        )
        recomputed_failures = sum(1 for game in games if not game.get("ok", False))
        declared_failures = data.get("failures")
        _expect(
            is_int(declared_failures) and recomputed_failures == declared_failures,
            "shard %d failures declaration mismatch: recomputed=%d, declared=%r"
            % (shard_id, recomputed_failures, declared_failures),
        )
        recomputed_illegal = sum(int(game.get("illegal_inputs", 0)) for game in games)
        declared_illegal = data.get("illegal_inputs")
        _expect(
            is_int(declared_illegal) and recomputed_illegal == declared_illegal,
            "shard %d illegal_inputs declaration mismatch: recomputed=%d, declared=%r"
            % (shard_id, recomputed_illegal, declared_illegal),
        )

        for game in games:
            task_key = _validate_game_row(shard_id, game)
            _expect(
                task_key in expected_tasks_set,
                "shard %d contains an undeclared task %r (not derivable from plan+stage)"
                % (shard_id, task_key),
            )
            _expect(
                task_key not in seen_tasks,
                "duplicate task %r found (shard %d)" % (task_key, shard_id),
            )
            seen_tasks.add(task_key)
            all_games.append(game)

    _expect(expected_engine is not None, "no shard provided an engine version string")

    if seen_tasks != expected_tasks_set:
        missing = expected_tasks_set - seen_tasks
        extra = seen_tasks - expected_tasks_set
        message = (
            "incomplete plan coverage: expected %d tasks, executed %d (missing=%d, unexpected=%d)"
            % (len(expected_tasks_set), len(seen_tasks), len(missing), len(extra))
        )
        if missing:
            message += "; first missing=%r" % (sorted(missing)[:5],)
        if extra:
            message += "; first unexpected=%r" % (sorted(extra)[:5],)
        raise MergeRejected(message)

    total_failures = sum(1 for game in all_games if not game["ok"])
    total_illegal = sum(int(game["illegal_inputs"]) for game in all_games)

    # Accepted policy: nonzero failures or illegal decision inputs never produce results.json.
    # Shard files stay on disk untouched so the failures can still be analysed verbatim.
    if total_failures != 0 or total_illegal != 0:
        print(
            "=== Merge validation PASSED but the run is incomplete: failures=%d illegal=%d ==="
            % (total_failures, total_illegal)
        )
        print(
            "results.json NOT produced (any nonzero failures/illegal inputs forbids it). "
            "Per-shard results are preserved in %s (results_shard_*.json)." % output_root
        )
        return 1

    all_games.sort(key=_task_sort_key)

    if total_elapsed_s <= 0.0:
        execution_path = output_root / "execution.json"
        if execution_path.is_file():
            try:
                execution = json.loads(execution_path.read_text(encoding="utf-8"))
                total_elapsed_s = float(execution.get("elapsed_seconds", 0.0))
            except Exception:
                pass

    merged = {
        "schema": RESULTS_SCHEMA,
        "stage": stage,
        "shards": num_shards,
        "plan_sha256": plan_sha,
        "plan": plan,
        "engine": expected_engine,
        "failures": total_failures,
        "illegal_inputs": total_illegal,
        "total_games": len(all_games),
        "elapsed_us": int(total_elapsed_s * 1e6),
        "mode": "engine",
        "games": all_games,
    }

    merged_path = output_root / "results.json"
    tmp_path = output_root / ("results.json.tmp.%d" % os.getpid())
    try:
        with open(tmp_path, "w", encoding="utf-8", newline="\n") as handle:
            json.dump(merged, handle, indent=2, ensure_ascii=False)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_path, merged_path)
    except Exception as exc:
        try:
            if tmp_path.exists():
                tmp_path.unlink()
        except Exception:
            pass
        raise MergeRejected("failed to atomically write %s: %s" % (merged_path, exc))

    print(
        "=== Merged %d games into %s (failures=0 illegal=0 elapsed=%.2fs) ==="
        % (len(all_games), merged_path, total_elapsed_s)
    )
    return 0


# --------------------------------------------------------------------------------------
# CLI
# --------------------------------------------------------------------------------------
def resolve_run_start_epoch(output_root: Path, explicit: Optional[float]) -> Optional[float]:
    if explicit is not None:
        return float(explicit)
    execution_path = output_root / "execution.json"
    if execution_path.is_file():
        try:
            execution = json.loads(execution_path.read_text(encoding="utf-8"))
            started_epoch = execution.get("started_epoch")
            if isinstance(started_epoch, (int, float)) and not isinstance(started_epoch, bool):
                return float(started_epoch)
            started_utc = execution.get("started_utc")
            if isinstance(started_utc, str):
                parsed = iso_to_epoch(started_utc)
                if parsed is not None:
                    return parsed
        except Exception:
            pass
    return None


def main(argv: Optional[List[str]] = None) -> int:
    try:
        sys.stdout.reconfigure(line_buffering=True)  # type: ignore[attr-defined]
    except Exception:
        pass
    parser = argparse.ArgumentParser(
        description="DeepSeek R7 independent experiment scheduler + strict merger."
    )
    parser.add_argument("output_root", type=Path, help="Output directory for shard results")
    parser.add_argument("stage", choices=list(STAGES), help="Experiment stage name")
    parser.add_argument("plan_path", type=Path, help="Pre-registered ds-r7-experiment-plan-1 JSON")
    parser.add_argument(
        "--num-shards", "-n", type=int, default=MAX_PARALLEL_ENGINES,
        help="Number of parallel engine shards (contract 3.4 maximum: 4, default: 4)",
    )
    parser.add_argument(
        "--engine", type=str, default=DEFAULT_ENGINE,
        help="Real Godot engine executable (default: %(default)s)",
    )
    parser.add_argument(
        "--project-root", type=Path, default=None, help="Godot project root (default: repo root)"
    )
    parser.add_argument(
        "--shard-timeout", type=float, default=DEFAULT_SHARD_TIMEOUT_S,
        help="Per-shard wall-clock timeout in seconds (default: 3600)",
    )
    parser.add_argument(
        "--affinity-base", type=int, default=0,
        help="Logical CPU index added to shard_id for the affinity mask: 1 << (base + shard_id). "
             "Default 0 (shard i -> core i). Used to spread independent verification runs.",
    )
    parser.add_argument("--merge-only", action="store_true", help="Only validate and merge existing shards")
    parser.add_argument(
        "--not-before", type=float, default=None,
        help="Unix epoch lower bound for shard file mtime (merge-only; default: execution.json started_epoch)",
    )
    parser.add_argument(
        "--force", action="store_true", help="Clean existing run artifacts in the output directory first"
    )
    args = parser.parse_args(argv)

    if args.merge_only:
        output_root = args.output_root.resolve()
        run_start_epoch = resolve_run_start_epoch(output_root, args.not_before)
        if run_start_epoch is None:
            print(
                "MERGE REJECTED: cannot establish run start time (no execution.json started_epoch "
                "and no --not-before given)"
            )
            _clean_results_file(output_root)
            print("No results.json was produced.")
            return 1
        return merge_shards(
            output_root=output_root,
            stage=args.stage,
            plan_path=args.plan_path,
            num_shards=args.num_shards,
            expected_plan_sha256=None,
            run_start_epoch=run_start_epoch,
        )
    return run_experiment(args)


if __name__ == "__main__":
    sys.exit(main())
