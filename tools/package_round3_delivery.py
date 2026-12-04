#!/usr/bin/env python3
"""
Package Round 3 rework artifacts into archive/独立审计与策略返修/F6_Bot策略第三轮返修交付_20261019.
Copies all code, test scripts, baseline archives, test logs, and experiment data,
and generates manifest.json with SHA-256 digests.
"""
import datetime
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys

PROJECT_ROOT = Path("C:/Users/junxu/.codex/worktrees/2b68/sgs_Project").resolve()
DELIVERY_DIR = PROJECT_ROOT / "archive/独立审计与策略返修" / "F6_Bot策略第三轮返修交付_20261019"
LOCAL_DIR = PROJECT_ROOT / ".local/GeminiF6Round3_20261019"

def hash_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while chunk := f.read(65536):
            h.update(chunk)
    return h.hexdigest()

def copy_file(src: Path, dst: Path):
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    print(f"Copied {src.name} -> {dst.relative_to(DELIVERY_DIR)}")

def main():
    DELIVERY_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Code and tests
    code_files = [
        (PROJECT_ROOT / "src/ai/controllers/difficulty_ai_controller.gd", DELIVERY_DIR / "code_and_tests/src/ai/controllers/difficulty_ai_controller.gd"),
        (PROJECT_ROOT / "src/ai/sessions/controller_registry.gd", DELIVERY_DIR / "code_and_tests/src/ai/sessions/controller_registry.gd"),
        (PROJECT_ROOT / "tools/run_parallel_experiment.py", DELIVERY_DIR / "code_and_tests/tools/run_parallel_experiment.py"),
        (PROJECT_ROOT / "tools/headless/run_wine_armor_tests.gd", DELIVERY_DIR / "code_and_tests/tools/headless/run_wine_armor_tests.gd"),
        (PROJECT_ROOT / "tools/test_merge_validation.py", DELIVERY_DIR / "code_and_tests/tools/test_merge_validation.py"),
        (PROJECT_ROOT / "tools/quiet_run.py", DELIVERY_DIR / "code_and_tests/tools/quiet_run.py"),
        (PROJECT_ROOT / "tests/unit/test_f6_ai_enhanced.gd", DELIVERY_DIR / "code_and_tests/tests/unit/test_f6_ai_enhanced.gd"),
        (PROJECT_ROOT / "tests/data/f6_bot_round3_experiment_plan.json", DELIVERY_DIR / "code_and_tests/tests/data/f6_bot_round3_experiment_plan.json"),
    ]
    for src, dst in code_files:
        copy_file(src, dst)

    # 2. Baseline materials
    baseline_files = [
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略优化交付_20261018/baseline_materials/baseline_difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/baseline_difficulty_ai_controller_v2.gd"),
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/difficulty_ai_controller_v3.gd"),
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略第二轮返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/difficulty_ai_controller_v4.gd"),
    ]
    for src, dst in baseline_files:
        copy_file(src, dst)

    # 3. Test evidence
    test_evidence = [
        (LOCAL_DIR / "logs/run_wine_armor_tests.log", DELIVERY_DIR / "test_evidence/run_wine_armor_tests.log"),
        (LOCAL_DIR / "merge_tests/merge_validation_summary.json", DELIVERY_DIR / "test_evidence/merge_validation_summary.json"),
        (LOCAL_DIR / "logs/run_f6_ai_enhanced_tests.log", DELIVERY_DIR / "test_evidence/run_f6_ai_enhanced_tests.log"),
        (LOCAL_DIR / "logs/run_official_heroes_ai_tests.log", DELIVERY_DIR / "test_evidence/run_official_heroes_ai_tests.log"),
    ]
    for src, dst in test_evidence:
        copy_file(src, dst)

    # 4. Experiment materials
    exp_files = [
        (PROJECT_ROOT / "tests/data/f6_bot_round3_experiment_plan.json", DELIVERY_DIR / "experiment_materials/f6_bot_round3_experiment_plan.json"),
        (LOCAL_DIR / "pilot_experiment/results.json", DELIVERY_DIR / "experiment_materials/pilot_results.json"),
        (LOCAL_DIR / "pilot_experiment/shard_0.log", DELIVERY_DIR / "experiment_materials/pilot_shard_0.log"),
        (LOCAL_DIR / "pilot_experiment/shard_1.log", DELIVERY_DIR / "experiment_materials/pilot_shard_1.log"),
        (LOCAL_DIR / "pilot_experiment/analysis/analysis.json", DELIVERY_DIR / "experiment_materials/analysis/analysis.json"),
        (LOCAL_DIR / "pilot_experiment/analysis/report.md", DELIVERY_DIR / "experiment_materials/analysis/report.md"),
    ]
    for src, dst in exp_files:
        copy_file(src, dst)

    # Compute manifest
    files_map = {}
    sha_lines = []
    for p in sorted(DELIVERY_DIR.rglob("*")):
        if p.is_file() and p.name not in ["manifest.json", "sha256sums.txt"]:
            rel = p.relative_to(DELIVERY_DIR).as_posix()
            sha = hash_file(p)
            size = p.stat().st_size
            files_map[rel] = {
                "sha256": sha,
                "size_bytes": size
            }
            sha_lines.append(f"{sha}  {rel}")

    manifest = {
        "schema": "f6-bot-rework3-manifest-1",
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "delivery_status": "Gemini 第三轮返修自检完成，待 Codex 独立审查复跑。",
        "policy_versions": {
            "current_policy_version": "5",
            "rework2_policy_version": "4",
            "rework1_policy_version": "3",
            "baseline_policy_version": "2",
            "uniform_policy_version": "1"
        },
        "environment": {
            "worktree_root": str(PROJECT_ROOT),
            "branch": "codex/project-development4",
            "git_head": "46af8197ee967371a81ce74f1ae4c0a40dfe453c",
            "godot_executable": "D:\\sgs_Project\\.tools\\godot\\Godot_v4.7.2-stable_win64_console.exe",
            "godot_version": "4.7.2.stable",
            "python_version": sys.version
        },
        "total_files": len(files_map),
        "files": files_map
    }

    (DELIVERY_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    (DELIVERY_DIR / "sha256sums.txt").write_text("\n".join(sha_lines) + "\n", encoding="utf-8")
    print(f"Generated manifest.json and sha256sums.txt for {len(files_map)} files in {DELIVERY_DIR}")

if __name__ == "__main__":
    main()
