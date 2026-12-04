#!/usr/bin/env python3
"""
Package Round 5 rework artifacts into archive/独立审计与策略返修/F6_Bot策略第五轮返修交付_20261019.
Copies all code, test scripts, test logs, execution metadata, and test summaries,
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
DELIVERY_DIR = PROJECT_ROOT / "archive/独立审计与策略返修" / "F6_Bot策略第五轮返修交付_20261019"
LOCAL_TESTS_DIR = PROJECT_ROOT / ".local/GeminiF6Round5_20261019"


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


def copy_dir(src: Path, dst: Path):
    if not src.exists():
        print(f"Warning: source dir missing: {src}")
        return
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists():
        shutil.rmtree(dst)
    shutil.copytree(src, dst)
    print(f"Copied dir {src.name} -> {dst.relative_to(DELIVERY_DIR)}")


def main():
    DELIVERY_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Code and tests
    code_files = [
        (PROJECT_ROOT / "tools/run_parallel_experiment.py", DELIVERY_DIR / "code_and_tests/tools/run_parallel_experiment.py"),
        (PROJECT_ROOT / "tools/test_round5_merge_stale_handling.py", DELIVERY_DIR / "code_and_tests/tools/test_round5_merge_stale_handling.py"),
        (PROJECT_ROOT / "tools/test_merge_validation.py", DELIVERY_DIR / "code_and_tests/tools/test_merge_validation.py"),
        (PROJECT_ROOT / "tests/data/f6_bot_round5_two_shard_test_plan.json", DELIVERY_DIR / "code_and_tests/tests/data/f6_bot_round5_two_shard_test_plan.json"),
        (PROJECT_ROOT / "tests/data/f6_bot_round4_single_shard_test_plan.json", DELIVERY_DIR / "code_and_tests/tests/data/f6_bot_round4_single_shard_test_plan.json"),
        (PROJECT_ROOT / "tests/data/f6_bot_round2_experiment_plan.json", DELIVERY_DIR / "code_and_tests/tests/data/f6_bot_round2_experiment_plan.json"),
    ]
    for src, dst in code_files:
        copy_file(src, dst)

    # 2. Test Evidence: Targeted tests
    targeted_tests_dir = LOCAL_TESTS_DIR / "targeted_tests"
    if targeted_tests_dir.exists():
        copy_dir(targeted_tests_dir, DELIVERY_DIR / "test_evidence/targeted_tests")

    # 3. Test Evidence: Real engine single shard run
    engine_dir = LOCAL_TESTS_DIR / "engine_single_shard"
    if engine_dir.exists():
        copy_dir(engine_dir, DELIVERY_DIR / "test_evidence/engine_single_shard")

    # 4. Test Evidence: test_merge_validation summary
    merge_val_summary = PROJECT_ROOT / ".local/GeminiF6Round3_20261019/merge_tests/merge_validation_summary.json"
    if merge_val_summary.exists():
        copy_file(merge_val_summary, DELIVERY_DIR / "test_evidence/merge_validation_summary.json")

    # 5. Compute manifest and sha256sums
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
        "schema": "f6-bot-rework5-manifest-1",
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "delivery_status": "Gemini 第五轮工具返修自检完成，待 Codex 独立审查复跑。",
        "policy_versions": {
            "current_policy_version": "6",
            "baseline_policy_version": "2"
        },
        "rework_round": 5,
        "rework_scope": "实验工具 run_parallel_experiment.py 合并边界旧结果残留问题修复",
        "files_count": len(files_map),
        "files": files_map
    }

    manifest_path = DELIVERY_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote manifest.json with {len(files_map)} files")

    sha_path = DELIVERY_DIR / "sha256sums.txt"
    sha_path.write_text("\n".join(sha_lines) + "\n", encoding="utf-8")
    print(f"Wrote sha256sums.txt with {len(sha_lines)} entries")


if __name__ == "__main__":
    main()

