#!/usr/bin/env python3
"""
Package Round 4 rework artifacts into archive/独立审计与策略返修/F6_Bot策略第四轮返修交付_20261019.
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
DELIVERY_DIR = PROJECT_ROOT / "archive/独立审计与策略返修" / "F6_Bot策略第四轮返修交付_20261019"
LOCAL_DIR = PROJECT_ROOT / ".local/GeminiF6Round4_20261019"

def hash_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while chunk := f.read(65536):
            h.update(chunk)
    return h.hexdigest()

def copy_file(src: Path, dst: Path):
    if not src.exists():
        print(f"Warning: source file missing: {src}")
        return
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
        (PROJECT_ROOT / "tools/headless/run_f6_bot_experiment.gd", DELIVERY_DIR / "code_and_tests/tools/headless/run_f6_bot_experiment.gd"),
        (PROJECT_ROOT / "tools/headless/run_wine_armor_tests.gd", DELIVERY_DIR / "code_and_tests/tools/headless/run_wine_armor_tests.gd"),
        (PROJECT_ROOT / "tools/headless/run_f6_round4_probes.gd", DELIVERY_DIR / "code_and_tests/tools/headless/run_f6_round4_probes.gd"),
        (PROJECT_ROOT / "tools/test_merge_validation.py", DELIVERY_DIR / "code_and_tests/tools/test_merge_validation.py"),
        (PROJECT_ROOT / "tools/quiet_run.py", DELIVERY_DIR / "code_and_tests/tools/quiet_run.py"),
        (PROJECT_ROOT / "tests/unit/test_f6_ai_enhanced.gd", DELIVERY_DIR / "code_and_tests/tests/unit/test_f6_ai_enhanced.gd"),
        (PROJECT_ROOT / "tests/unit/test_official_heroes_ai.gd", DELIVERY_DIR / "code_and_tests/tests/unit/test_official_heroes_ai.gd"),
        (PROJECT_ROOT / "tests/data/f6_bot_round4_experiment_plan.json", DELIVERY_DIR / "code_and_tests/tests/data/f6_bot_round4_experiment_plan.json"),
        (PROJECT_ROOT / "tests/data/f6_bot_round4_single_shard_test_plan.json", DELIVERY_DIR / "code_and_tests/tests/data/f6_bot_round4_single_shard_test_plan.json"),
    ]
    for src, dst in code_files:
        copy_file(src, dst)

    # 2. Baseline materials
    baseline_files = [
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略优化交付_20261018/baseline_materials/baseline_difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/baseline_difficulty_ai_controller_v2.gd"),
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/difficulty_ai_controller_v3.gd"),
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略第二轮返修交付_20261018/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/difficulty_ai_controller_v4.gd"),
        (PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略第三轮返修交付_20261019/code_and_tests/src/ai/controllers/difficulty_ai_controller.gd", DELIVERY_DIR / "baseline_materials/difficulty_ai_controller_v5.gd"),
    ]
    for src, dst in baseline_files:
        copy_file(src, dst)

    # 3. Test evidence
    test_evidence = [
        (LOCAL_DIR / "wine_armor_tests.log", DELIVERY_DIR / "test_evidence/run_wine_armor_tests.log"),
        (LOCAL_DIR / "wine_armor_tests/results.md", DELIVERY_DIR / "test_evidence/wine_armor_tests_results.md"),
        (LOCAL_DIR / "f6_ai_enhanced_tests.log", DELIVERY_DIR / "test_evidence/run_f6_ai_enhanced_tests.log"),
        (LOCAL_DIR / "f6_ai_enhanced_tests.md", DELIVERY_DIR / "test_evidence/f6_ai_enhanced_tests.md"),
        (LOCAL_DIR / "official_heroes_ai_tests.log", DELIVERY_DIR / "test_evidence/run_official_heroes_ai_tests.log"),
        (LOCAL_DIR / "official_heroes_ai_tests.md", DELIVERY_DIR / "test_evidence/official_heroes_ai_tests.md"),
        (LOCAL_DIR / "round4_probes.log", DELIVERY_DIR / "test_evidence/round4_probes.log"),
        (LOCAL_DIR / "round4_probes.md", DELIVERY_DIR / "test_evidence/round4_probes.md"),
        (PROJECT_ROOT / ".local/GeminiF6Round3_20261019/merge_tests/merge_validation_summary.json", DELIVERY_DIR / "test_evidence/merge_validation_summary.json"),
        # Single-shard real engine run evidence
        (LOCAL_DIR / "test_single_shard/execution.json", DELIVERY_DIR / "test_evidence/single_shard/execution.json"),
        (LOCAL_DIR / "test_single_shard/results_shard_0.json", DELIVERY_DIR / "test_evidence/single_shard/results_shard_0.json"),
        (LOCAL_DIR / "test_single_shard/results.json", DELIVERY_DIR / "test_evidence/single_shard/results.json"),
        (LOCAL_DIR / "test_single_shard/shard_0.log", DELIVERY_DIR / "test_evidence/single_shard/shard_0.log"),
        # Multi-shard serial real engine run evidence
        (LOCAL_DIR / "test_multi_shard_serial/execution.json", DELIVERY_DIR / "test_evidence/multi_shard_serial/execution.json"),
        (LOCAL_DIR / "test_multi_shard_serial/results_shard_0.json", DELIVERY_DIR / "test_evidence/multi_shard_serial/results_shard_0.json"),
        (LOCAL_DIR / "test_multi_shard_serial/results_shard_1.json", DELIVERY_DIR / "test_evidence/multi_shard_serial/results_shard_1.json"),
        (LOCAL_DIR / "test_multi_shard_serial/results.json", DELIVERY_DIR / "test_evidence/multi_shard_serial/results.json"),
        (LOCAL_DIR / "test_multi_shard_serial/shard_0.log", DELIVERY_DIR / "test_evidence/multi_shard_serial/shard_0.log"),
        (LOCAL_DIR / "test_multi_shard_serial/shard_1.log", DELIVERY_DIR / "test_evidence/multi_shard_serial/shard_1.log"),
    ]
    for src, dst in test_evidence:
        copy_file(src, dst)

    # 4. Experiment materials (if pilot run completed)
    exp_dir = LOCAL_DIR / "pilot_experiment"
    if (exp_dir / "results.json").exists():
        exp_files = [
            (PROJECT_ROOT / "tests/data/f6_bot_round4_experiment_plan.json", DELIVERY_DIR / "experiment_materials/f6_bot_round4_experiment_plan.json"),
            (exp_dir / "results.json", DELIVERY_DIR / "experiment_materials/pilot_results.json"),
            (exp_dir / "execution.json", DELIVERY_DIR / "experiment_materials/pilot_execution.json"),
        ]
        for s in range(4):
            sp = exp_dir / f"results_shard_{s}.json"
            if sp.exists():
                exp_files.append((sp, DELIVERY_DIR / f"experiment_materials/pilot_shard_{s}.json"))
            lp = exp_dir / f"shard_{s}.log"
            if lp.exists():
                exp_files.append((lp, DELIVERY_DIR / f"experiment_materials/pilot_shard_{s}.log"))
        if (exp_dir / "analysis/analysis.json").exists():
            exp_files.append((exp_dir / "analysis/analysis.json", DELIVERY_DIR / "experiment_materials/analysis/analysis.json"))
            exp_files.append((exp_dir / "analysis/report.md", DELIVERY_DIR / "experiment_materials/analysis/report.md"))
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
        "schema": "f6-bot-rework4-manifest-1",
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "delivery_status": "Gemini 第四轮返修自检完成，待 Codex 独立审查复跑。",
        "policy_versions": {
            "current_policy_version": "6",
            "rework3_policy_version": "5",
            "rework2_policy_version": "4",
            "rework1_policy_version": "3",
            "baseline_policy_version": "2"
        },
        "files_count": len(files_map),
        "files": files_map
    }

    manifest_path = DELIVERY_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote manifest.json with {len(files_map)} files")

    sha_path = DELIVERY_DIR / "sha256sums.txt"
    sha_path.write_text("\n".join(sha_lines) + "\n", encoding="utf-8")
    print(f"Wrote sha256sums.txt")

if __name__ == "__main__":
    main()
