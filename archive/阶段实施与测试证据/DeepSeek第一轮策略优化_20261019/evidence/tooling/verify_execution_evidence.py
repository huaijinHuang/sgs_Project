#!/usr/bin/env python3
"""Independent evidence verifier for a finished R7 experiment run (Lead deliverable item (i)).

This script does NOT trust the runner/merger bookkeeping: it re-derives what it can from the plan
file, the raw per-shard result files, the engine logs, execution.json and process_samples.json,
and cross-checks them against each other.

Checks performed
  1. plan file sha256 == execution.plan_sha256 == every shard's plan_sha256 == merged results
     plan_sha256, and the embedded plan object equals the trusted plan.
  2. execution.json: shard count, per-shard real engine PID, exit code, timeout flag, priority
     readback (BELOW_NORMAL 0x4000), affinity readback (1 << shard_id), engine/stdout log paths
     exist and are non-empty, launch/finish UTC ordering, elapsed sanity.
  3. process_samples.json: every owned engine PID from execution.json is present, owned count ==
     num_shards, owned priority/affinity authorized, foreign engine processes listed separately.
  4. Raw shard files: declared total_games/failures/illegal_inputs match recomputation from the
     game rows; the union of game task keys equals exactly the expected task set derived from the
     plan + stage (no missing/duplicate/undeclared tasks).
  5. Merged results.json (when present): same totals, one row per expected task, per-arm and
     per-cell coverage.
  6. Engine/stdout log scan: the contract-0 certificate-store noise is reported separately; any
     SCRIPT ERROR / Parse Error / Compile Error / Invalid call / WARNING / leak line fails the scan.
  7. Frozen controller sha256 matches the expected value (if given).

Usage:
  python verify_execution_evidence.py --out-dir <run_dir> --plan <plan.json> --stage validation \
      --num-shards 4 [--expected-controller-sha256 <sha>] [--out-md <path>]
"""

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

BELOW_NORMAL = 0x4000
KNOWN_NOISE = ("Failed to read the root certificate store",)
FATAL_PATTERNS = {
    "script_error": re.compile(r"\bSCRIPT ERROR\b", re.IGNORECASE),
    "parse_error": re.compile(r"\bParse Error\b|\bParser Error\b", re.IGNORECASE),
    "compile_error": re.compile(r"\bCompile Error\b", re.IGNORECASE),
    "invalid_call": re.compile(
        r"\bInvalid call\b|\bInvalid get index\b|\bInvalid set index\b|\bInvalid access\b"
        r"|\bCannot call method\b|\bNonexistent function\b"
    ),
    "warning": re.compile(r"^\s*WARNING\b", re.IGNORECASE),
    "leak": re.compile(r"\bleak", re.IGNORECASE),
}
REQUIRED_ROW_FIELDS = (
    "arm_id", "comparison", "focal_policy", "opponent_policy", "focal_identity", "focal_camp",
    "focal_win", "winning_camp", "ticks", "turns", "inputs", "events", "ok", "illegal_inputs",
    "decision_us", "tick_us", "total_game_us",
)


class Report:
    def __init__(self) -> None:
        self.checks: List[Dict[str, Any]] = []

    def add(self, name: str, ok: bool, detail: str, data: Any = None) -> None:
        self.checks.append({"check": name, "ok": bool(ok), "detail": detail, "data": data})

    def ok(self) -> bool:
        return all(item["ok"] for item in self.checks)

    def failures(self) -> List[Dict[str, Any]]:
        return [item for item in self.checks if not item["ok"]]


def utc_epoch(text: str) -> Optional[float]:
    import datetime

    try:
        value = text.strip()
        if value.endswith("Z"):
            value = value[:-1] + "+00:00"
        return datetime.datetime.fromisoformat(value).timestamp()
    except Exception:
        return None


def derive_expected_tasks(plan: Dict[str, Any], stage: str) -> List[Tuple[int, int, int, str, str, str]]:
    arms = plan["arms"]
    task_list: List[Tuple[int, int, int, str, str, str]] = []
    stage_cfg = plan["stages"][stage]
    for seats in (5, 8):
        for seed in stage_cfg[str(seats)]:
            for focal in range(1, seats + 1):
                for arm in arms:
                    task_list.append(
                        (
                            seats,
                            int(seed),
                            focal,
                            str(arm["arm_id"]),
                            str(arm["focal_policy"]),
                            str(arm["opponent_policy"]),
                        )
                    )
    return task_list


def scan_log(path: Path) -> Dict[str, Any]:
    result = {
        "file": path.name,
        "exists": path.is_file(),
        "bytes": path.stat().st_size if path.is_file() else 0,
        "known_noise": 0,
        "fatal": {},
    }
    for name in FATAL_PATTERNS:
        result["fatal"][name] = 0
    if not path.is_file():
        return result
    text = path.read_text(encoding="utf-8", errors="replace")
    for line in text.splitlines():
        if not line.strip():
            continue
        if any(signature in line for signature in KNOWN_NOISE):
            result["known_noise"] += 1
            continue
        for name, pattern in FATAL_PATTERNS.items():
            if pattern.search(line):
                result["fatal"][name] += 1
                break
    result["fatal_total"] = sum(result["fatal"].values())
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description="Independent R7 execution evidence verifier")
    parser.add_argument("--out-dir", type=Path, required=True)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--stage", required=True)
    parser.add_argument("--num-shards", type=int, required=True)
    parser.add_argument("--expected-controller-sha256", default=None)
    parser.add_argument(
        "--controller-path", default="src/ai/controllers/difficulty_ai_controller.gd",
        help="Controller file to fingerprint; point it at a frozen copy to verify a historical run "
             "after the live controller version moved on.",
    )
    parser.add_argument(
        "--frozen-manifest", type=Path, default=None,
        help="Optional frozen-strategy sidecar JSON (schema ds-r8-frozen-1): every listed file is "
             "re-hashed and compared, so the whole frozen dependency set is verified, not just the "
             "controller.",
    )
    parser.add_argument("--out-md", type=Path, default=None)
    args = parser.parse_args()

    out_dir = args.out_dir.resolve()
    plan_path = args.plan.resolve()
    report = Report()
    details: Dict[str, Any] = {}

    plan_bytes = plan_path.read_bytes()
    plan_sha = hashlib.sha256(plan_bytes).hexdigest()
    plan = json.loads(plan_bytes.decode("utf-8"))
    expected_tasks = derive_expected_tasks(plan, args.stage)
    expected_set = set(expected_tasks)
    details["plan_sha256"] = plan_sha
    details["expected_task_count"] = len(expected_tasks)

    # ---------------------------------------------------------------- execution.json
    execution = json.loads((out_dir / "execution.json").read_text(encoding="utf-8"))
    details["execution_schema"] = execution.get("schema")
    report.add("execution.schema", execution.get("schema") == "ds-r7-experiment-execution-1",
               "schema=%r" % execution.get("schema"))
    report.add("execution.stage", execution.get("stage") == args.stage,
               "execution.stage=%r expected=%r" % (execution.get("stage"), args.stage))
    report.add("execution.shards", execution.get("shards") == args.num_shards,
               "execution.shards=%r expected=%r" % (execution.get("shards"), args.num_shards))
    report.add("execution.plan_sha256", execution.get("plan_sha256") == plan_sha,
               "execution.plan_sha256=%r actual_plan_sha=%r" % (execution.get("plan_sha256"), plan_sha))
    started_epoch = execution.get("started_epoch")
    report.add("execution.started_epoch", isinstance(started_epoch, (int, float)),
               "started_epoch=%r" % (started_epoch,))
    started_utc = execution.get("started_utc", "")
    finished_utc = execution.get("finished_utc", "")
    started_ts = utc_epoch(started_utc) if isinstance(started_utc, str) else None
    finished_ts = utc_epoch(finished_utc) if isinstance(finished_utc, str) else None
    report.add("execution.utc_window",
               started_ts is not None and finished_ts is not None and finished_ts >= started_ts,
               "started_utc=%r finished_utc=%r" % (started_utc, finished_utc))
    elapsed = execution.get("elapsed_seconds")
    report.add("execution.elapsed_positive", isinstance(elapsed, (int, float)) and elapsed > 0,
               "elapsed_seconds=%r" % (elapsed,))
    report.add("execution.shard_timeout",
               execution.get("shard_timeout_seconds") == 3600,
               "shard_timeout_seconds=%r" % (execution.get("shard_timeout_seconds"),))

    shard_details = execution.get("shards_detail") or []
    report.add("execution.shards_detail_count", len(shard_details) == args.num_shards,
               "shards_detail=%d expected=%d" % (len(shard_details), args.num_shards))
    shard_pids: Dict[int, int] = {}
    expected_masks: Dict[int, int] = {}
    detail_ok = True
    detail_notes: List[str] = []
    for item in sorted(shard_details, key=lambda d: int(d.get("shard_id", -1))):
        shard_id = int(item["shard_id"])
        shard_pids[shard_id] = int(item["pid"])
        expected_mask = 1 << shard_id
        expected_masks[shard_id] = expected_mask
        priority = item.get("priority_readback") or {}
        affinity = item.get("affinity_readback") or {}
        checks = [
            item.get("exit_code") in (0, 1),  # exact 0/1-vs-declared-failures consistency checked later
            item.get("timed_out") is False,
            priority.get("actual_class") == BELOW_NORMAL,
            affinity.get("actual_mask") == expected_mask,
            Path(item.get("engine_log", "")).is_file() and Path(item.get("engine_log", "")).stat().st_size > 0,
            Path(item.get("stdout_log", "")).is_file(),
            utc_epoch(str(item.get("launch_utc", ""))) is not None,
            utc_epoch(str(item.get("finished_utc", ""))) is not None,
        ]
        if not all(checks):
            detail_ok = False
            detail_notes.append(
                "shard %d: exit=%r timed_out=%r priority=%r affinity=%r engine_log=%r stdout_log=%r"
                % (shard_id, item.get("exit_code"), item.get("timed_out"),
                   priority.get("actual_class"), affinity.get("actual_mask"),
                   item.get("engine_log"), item.get("stdout_log"))
            )
    report.add("execution.shards_detail_fields", detail_ok,
               "per-shard pid/exit/timeout/priority/affinity/logs/utc all verified" if detail_ok
               else "; ".join(detail_notes))
    report.add("execution.no_timeouts", execution.get("timed_out_shards") == [],
               "timed_out_shards=%r" % (execution.get("timed_out_shards"),))
    return_codes = execution.get("return_codes") or []
    report.add("execution.return_codes_are_success_or_declared_failure",
               len(return_codes) == args.num_shards
               and all(code in (0, 1) for code in return_codes),
               "return_codes=%r (0 = clean shard, 1 = shard with failed/illegal games; "
               "anything else would mean a crash)" % (return_codes,))
    details["shard_pids"] = shard_pids
    details["expected_masks"] = expected_masks

    # ---------------------------------------------------------------- process_samples.json
    samples_path = out_dir / "process_samples.json"
    report.add("samples.file_exists", samples_path.is_file(), "process_samples.json exists")
    if samples_path.is_file():
        samples = json.loads(samples_path.read_text(encoding="utf-8"))
        verification = samples.get("verification") or {}
        found_pids = {int(pid) for pid in verification.get("owned_engine_processes_found", [])}
        report.add("samples.owned_all_present",
                   found_pids == set(shard_pids.values()),
                   "owned found=%r expected=%r" % (sorted(found_pids), sorted(shard_pids.values())))
        report.add("samples.owned_count", verification.get("owned_engine_process_count") == args.num_shards,
                   "owned_engine_process_count=%r expected=%d"
                   % (verification.get("owned_engine_process_count"), args.num_shards))
        report.add("samples.owned_priority_below_normal",
                   verification.get("owned_priority_all_below_normal") is True,
                   "owned_priority_all_below_normal=%r"
                   % (verification.get("owned_priority_all_below_normal"),))
        report.add("samples.owned_affinity_authorized",
                   verification.get("owned_affinity_all_authorized") is True,
                   "owned_affinity_all_authorized=%r" % (verification.get("owned_affinity_all_authorized"),))
        owned_entries = {}
        for entry in samples.get("engine_processes", []):
            if entry.get("owned_by_this_run"):
                owner = int(entry["expected_shard_id"])
                owned_entries[owner] = entry
        mask_ok = all(
            owned_entries.get(shard_id, {}).get("affinity_mask") == expected_masks[shard_id]
            for shard_id in shard_pids
        ) and len(owned_entries) == args.num_shards
        report.add("samples.owned_affinity_per_shard", mask_ok,
                   "owned per-shard affinity masks: %r"
                   % ({sid: owned_entries.get(sid, {}).get("affinity_mask") for sid in sorted(shard_pids)},))
        details["process_sample"] = {
            "engine_process_count": samples.get("engine_process_count"),
            "owned_engine_process_count": verification.get("owned_engine_process_count"),
            "foreign_engine_process_count": verification.get("foreign_engine_process_count"),
            "foreign_engine_processes": verification.get("foreign_engine_processes", []),
        }

    # ---------------------------------------------------------------- raw shard files
    seen: Dict[Tuple[int, int, int, str, str, str], int] = {}
    total_games = 0
    total_failures = 0
    total_illegal = 0
    max_total_game_us = 0
    shard_game_counts: Dict[int, int] = {}
    shard_failures: Dict[int, int] = {}
    shard_illegal: Dict[int, int] = {}
    raw_ok = True
    raw_notes: List[str] = []
    for shard_id in range(args.num_shards):
        path = out_dir / ("results_shard_%d.json" % shard_id)
        if not path.is_file():
            raw_ok = False
            raw_notes.append("missing %s" % path.name)
            continue
        shard = json.loads(path.read_text(encoding="utf-8"))
        games = shard.get("games", [])
        shard_game_counts[shard_id] = len(games)
        shard_failures[shard_id] = sum(1 for g in games if not g.get("ok", False))
        shard_illegal[shard_id] = sum(int(g.get("illegal_inputs", 0)) for g in games)
        checks = [
            shard.get("schema") == "ds-r7-experiment-results-1",
            shard.get("stage") == args.stage,
            shard.get("shard_id") == shard_id,
            shard.get("num_shards") == args.num_shards,
            shard.get("plan_sha256") == plan_sha,
            shard.get("plan") == plan,
            shard.get("total_games") == len(games),
            shard.get("failures") == sum(1 for g in games if not g.get("ok", False)),
            shard.get("illegal_inputs") == sum(int(g.get("illegal_inputs", 0)) for g in games),
        ]
        if not all(checks):
            raw_ok = False
            raw_notes.append("shard %d envelope mismatch: %r" % (shard_id, checks))
        for index, game in enumerate(games):
            missing = [field for field in REQUIRED_ROW_FIELDS if field not in game]
            if missing:
                raw_ok = False
                raw_notes.append("shard %d row %d missing %r" % (shard_id, index, missing))
                continue
            key = (
                int(game["seats"]), int(game["seed"]), int(game["focal_seat"]),
                str(game["arm_id"]), str(game["focal_policy"]), str(game["opponent_policy"]),
            )
            if game.get("comparison") != game.get("arm_id"):
                raw_ok = False
                raw_notes.append("shard %d row %d comparison != arm_id" % (shard_id, index))
            if key not in expected_set:
                raw_ok = False
                raw_notes.append("shard %d row %d undeclared task %r" % (shard_id, index, key))
            if key in seen:
                raw_ok = False
                raw_notes.append("duplicate task %r (shards %d and %d)" % (key, seen[key], shard_id))
            seen[key] = shard_id
            total_games += 1
            total_failures += 0 if game["ok"] else 1
            total_illegal += int(game["illegal_inputs"])
            max_total_game_us = max(max_total_game_us, int(game["total_game_us"]))
    report.add("shards.envelope_and_rows", raw_ok,
               "all shard envelopes, required row fields and task declarations verified"
               if raw_ok else "; ".join(raw_notes[:20]))
    report.add("shards.task_coverage", set(seen.keys()) == expected_set,
               "covered=%d expected=%d missing=%d unexpected=%d"
               % (len(seen), len(expected_set), len(expected_set - set(seen.keys())),
                  len(set(seen.keys()) - expected_set)))
    # Per-arm / per-cell coverage re-derived from the raw rows (e.g. validation: 390 per arm, 390 cells).
    arm_counts: Dict[str, int] = {}
    for key in seen:
        arm_counts[key[3]] = arm_counts.get(key[3], 0) + 1
    cell_keys = {(key[0], key[1], key[2]) for key in seen}
    expected_per_arm = sum(len(plan["stages"][args.stage][str(seats)]) * seats for seats in (5, 8))
    report.add("tasks.per_arm_and_cell_coverage",
               len(cell_keys) == expected_per_arm
               and all(arm_counts.get(str(arm["arm_id"]), 0) == expected_per_arm for arm in plan["arms"]),
               "cells=%d expected_cells_per_arm=%d; per-arm counts=%r"
               % (len(cell_keys), expected_per_arm, {k: arm_counts.get(k) for k in sorted(arm_counts)}))
    report.add("rows.per_game_timeout_bound", max_total_game_us < 180_000_000,
               "max total_game_us=%.3fs (per-game guard is 180s)" % (max_total_game_us / 1e6))
    # Shard exit code must be exactly the runner contract: 0 iff the shard has no failed/illegal games.
    expected_rc = [
        0 if (shard_failures.get(sid, 0) == 0 and shard_illegal.get(sid, 0) == 0) else 1
        for sid in range(args.num_shards)
    ]
    report.add("execution.return_codes_match_declared_failures",
               return_codes == expected_rc,
               "return_codes=%r expected_from_shards=%r" % (return_codes, expected_rc))
    failed_snapshots = sorted(out_dir.glob("failed_*.json"))
    report.add("run.failed_game_snapshots",
               len(failed_snapshots) == total_failures,
               "failed_*.json snapshots=%d, recomputed failed games=%d "
               "(contract 2.4: failures preserved verbatim, never re-run or dropped)"
               % (len(failed_snapshots), total_failures))
    details["shard_failures"] = shard_failures
    details["shard_illegal"] = shard_illegal
    details["failed_game_snapshots"] = [p.name for p in failed_snapshots]
    details["max_total_game_us"] = max_total_game_us
    details["cells"] = len(cell_keys)
    details["shard_game_counts"] = shard_game_counts
    details["raw_total_games"] = total_games
    details["raw_failures"] = total_failures
    details["raw_illegal"] = total_illegal

    # ---------------------------------------------------------------- merged results.json
    merged_path = out_dir / "results.json"
    if merged_path.is_file():
        merged = json.loads(merged_path.read_text(encoding="utf-8"))
        merged_keys = {
            (int(g["seats"]), int(g["seed"]), int(g["focal_seat"]), str(g["arm_id"]),
             str(g["focal_policy"]), str(g["opponent_policy"]))
            for g in merged.get("games", [])
        }
        report.add("merged.schema", merged.get("schema") == "ds-r7-experiment-results-1",
                   "schema=%r" % (merged.get("schema"),))
        report.add("merged.plan_sha256", merged.get("plan_sha256") == plan_sha,
                   "merged.plan_sha256=%r plan=%r" % (merged.get("plan_sha256"), plan_sha))
        report.add("merged.totals",
                   merged.get("total_games") == total_games
                   and merged.get("failures") == total_failures
                   and merged.get("illegal_inputs") == total_illegal,
                   "merged total=%r failures=%r illegal=%r vs raw total=%d failures=%d illegal=%d"
                   % (merged.get("total_games"), merged.get("failures"), merged.get("illegal_inputs"),
                      total_games, total_failures, total_illegal))
        report.add("merged.task_coverage", merged_keys == expected_set,
                   "merged rows=%d expected=%d" % (len(merged_keys), len(expected_set)))
        if total_failures != 0 or total_illegal != 0:
            report.add("merged.withheld_on_failures", False,
                       "results.json exists although raw failures=%d illegal=%d"
                       % (total_failures, total_illegal))
        details["merged_total_games"] = merged.get("total_games")
    else:
        report.add("merged.results_absent_ok", total_failures != 0 or total_illegal != 0,
                   "results.json absent (raw failures=%d illegal=%d)" % (total_failures, total_illegal))

    # ---------------------------------------------------------------- log scan
    log_files = sorted(out_dir.glob("engine_*.log")) + sorted(out_dir.glob("stdout_*.log"))
    log_results = [scan_log(path) for path in log_files]
    noise_total = sum(item["known_noise"] for item in log_results)
    fatal_total = sum(item.get("fatal_total", 0) for item in log_results)
    engine_logs = [item for item in log_results if item["file"].startswith("engine_")]
    report.add("logs.engine_log_count", len(engine_logs) == args.num_shards,
               "engine logs=%d expected=%d" % (len(engine_logs), args.num_shards))
    report.add("logs.contract0_noise_present", noise_total >= len(engine_logs),
               "certificate-store noise lines=%d across %d logs" % (noise_total, len(log_results)))
    report.add("logs.no_script_parse_compile_invalid_warning_leak", fatal_total == 0,
               "fatal/warning/leak lines (excluding contract-0 noise)=%d" % fatal_total)
    details["log_scan"] = {
        "files": len(log_files),
        "known_noise_lines": noise_total,
        "fatal_total": fatal_total,
        "per_file": log_results,
    }

    # ---------------------------------------------------------------- controller freeze sha
    controller_path = Path(args.controller_path)
    if args.expected_controller_sha256 and controller_path.is_file():
        actual = hashlib.sha256(controller_path.read_bytes()).hexdigest()
        report.add("controller.frozen_sha256", actual == args.expected_controller_sha256.lower(),
                   "controller path=%s sha256=%s expected=%s"
                   % (controller_path, actual, args.expected_controller_sha256.lower()))
        details["controller_sha256"] = actual
        details["controller_path"] = str(controller_path)
    elif controller_path.is_file():
        details["controller_sha256"] = hashlib.sha256(controller_path.read_bytes()).hexdigest()
        details["controller_path"] = str(controller_path)

    if args.frozen_manifest is not None:
        manifest_path = args.frozen_manifest
        if not manifest_path.is_file():
            report.add("frozen.manifest_present", False, "frozen manifest not found: %s" % manifest_path)
        else:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            files = manifest.get("files") or {}
            mismatches = []
            missing = []
            for relative, expected_sha in files.items():
                target = Path(relative)
                if not target.is_file():
                    missing.append(relative)
                    continue
                actual_sha = hashlib.sha256(target.read_bytes()).hexdigest()
                if actual_sha.lower() != str(expected_sha).lower():
                    mismatches.append({"file": relative, "expected": expected_sha, "actual": actual_sha})
            report.add(
                "frozen.manifest_all_files_match",
                not missing and not mismatches and bool(files),
                "%d frozen files hashed; missing=%r mismatches=%r"
                % (len(files), missing, [{m["file"]: (m["expected"][:8], m["actual"][:8])} for m in mismatches]),
            )
            details["frozen_manifest"] = {
                "path": str(manifest_path),
                "schema": manifest.get("schema"),
                "written_utc": manifest.get("written_utc"),
                "files": len(files),
                "missing": missing,
                "mismatches": mismatches,
            }

    # ---------------------------------------------------------------- report
    ok = report.ok()
    lines = ["# R7 execution evidence independent verification", ""]
    lines.append("Run directory: `%s`" % out_dir)
    lines.append("")
    lines.append("Plan: `%s` (sha256 `%s`), stage `%s`, %d shards, expected %d tasks"
                 % (plan_path, plan_sha, args.stage, args.num_shards, len(expected_tasks)))
    lines.append("")
    lines.append("## Checks")
    lines.append("")
    lines.append("| # | check | result | detail |")
    lines.append("| --- | --- | --- | --- |")
    for index, item in enumerate(report.checks, start=1):
        line = "| %d | %s | **%s** | %s |" % (
            index, item["check"], "PASS" if item["ok"] else "FAIL",
            str(item["detail"]).replace("|", "\\|")[:600],
        )
        lines.append(line)
    lines.append("")
    lines.append("## Summary data")
    lines.append("")
    lines.append("```json")
    lines.append(json.dumps(details, indent=2, ensure_ascii=False)[:6000])
    lines.append("```")
    lines.append("")
    lines.append("## Verdict")
    lines.append("")
    if ok:
        lines.append("**PASS**: all %d independent checks passed." % len(report.checks))
    else:
        lines.append(
            "**FAIL**: %d of %d checks failed: %s"
            % (len(report.failures()), len(report.checks),
               ", ".join(item["check"] for item in report.failures()))
        )
    lines.append("")
    out_md = args.out_md or (out_dir / "independent_verification.md")
    out_md.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    result_json = {
        "schema": "ds-r7-independent-verification-1",
        "out_dir": str(out_dir),
        "plan": str(plan_path),
        "stage": args.stage,
        "num_shards": args.num_shards,
        "passed": ok,
        "checks": report.checks,
        "details": details,
    }
    (out_dir / "independent_verification.json").write_text(
        json.dumps(result_json, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    print("passed=%s checks=%d failed=%d" % (ok, len(report.checks), len(report.failures())))
    for item in report.failures():
        print("FAIL:", item["check"], "::", str(item["detail"])[:300])
    print("report:", out_md)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
