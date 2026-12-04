#!/usr/bin/env python3
"""
Targeted test suite for Round 5 rework: verifying that stale successful results.json
is never retained upon merge validation failures across CLI --merge-only, direct
merge_shards(), and normal run_experiment() execution paths.

Covers all 9 required scenarios:
1. CLI merge-only: missing 1 game
2. CLI merge-only: missing shard file
3. CLI merge-only: SHA mismatch
4. Direct merge_shards(): missing 1 game
5. Normal execution path failure handling (worker failure & merge failure)
6. Successful single shard merge (30 games)
7. Successful two non-empty shards merge (30 + 30 = 60 games)
8. Successful CLI merge-only (overwrites stale file cleanly with verified results)
9. Regression checks for existing protections (duplicate, extra, shrunk plan, etc.)
"""

import contextlib
import copy
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

PROJECT_ROOT = Path(__file__).resolve().parents[1]
TOOL_PATH = PROJECT_ROOT / "tools/run_parallel_experiment.py"
PLAN_VAL_PATH = PROJECT_ROOT / "tests/data/f6_bot_round2_experiment_plan.json"
PLAN_SINGLE_PATH = PROJECT_ROOT / "tests/data/f6_bot_round4_single_shard_test_plan.json"
PLAN_TWO_PATH = PROJECT_ROOT / "tests/data/f6_bot_round5_two_shard_test_plan.json"

RAW_1560_PATH = PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略第二轮返修交付_20261018/experiment_data/results.json"
SINGLE_SHARD_PATH = PROJECT_ROOT / ".local/CodexF6Round4Review_20261018/single_shard/results_shard_0.json"
TWO_SHARD_0_PATH = PROJECT_ROOT / ".local/CodexF6Round4Review_20261018/two_shards/results_shard_0.json"
TWO_SHARD_1_PATH = PROJECT_ROOT / ".local/CodexF6Round4Review_20261018/two_shards/results_shard_1.json"

TEST_ROOT = PROJECT_ROOT / ".local/GeminiF6Round5_20261019/targeted_tests"

# Load the parallel experiment driver module directly
spec = importlib.util.spec_from_file_location("driver", TOOL_PATH)
driver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(driver)


def setup_case_dir(name: str) -> Path:
    case_dir = TEST_ROOT / name
    if case_dir.exists():
        shutil.rmtree(case_dir)
    case_dir.mkdir(parents=True, exist_ok=True)
    return case_dir


def place_stale_results(case_dir: Path, raw_data: dict) -> tuple[Path, str]:
    stale_file = case_dir / "results.json"
    content = json.dumps(raw_data, indent=2, ensure_ascii=False)
    stale_file.write_text(content, encoding="utf-8")
    before_sha = hashlib.sha256(stale_file.read_bytes()).hexdigest()
    return stale_file, before_sha


def run_cli_merge_only(case_dir: Path, stage: str, plan_path: Path, num_shards: int) -> tuple[int, str]:
    cmd = [
        sys.executable,
        str(TOOL_PATH),
        str(case_dir),
        stage,
        str(plan_path),
        "--num-shards", str(num_shards),
        "--merge-only"
    ]
    p = subprocess.run(cmd, cwd=str(PROJECT_ROOT), capture_output=True, text=True, encoding="utf-8")
    log_text = f"=== COMMAND ===\n{' '.join(cmd)}\n\n=== STDOUT ===\n{p.stdout}\n\n=== STDERR ===\n{p.stderr}\n=== RETURN CODE ===\n{p.returncode}\n"
    (case_dir / "process.log").write_text(log_text, encoding="utf-8")
    return p.returncode, p.stdout + p.stderr


def run_direct_merge(case_dir: Path, stage: str, num_shards: int, plan_path: Path, expected_sha: str = "") -> tuple[int, str]:
    output = io.StringIO()
    if not expected_sha and plan_path and Path(plan_path).is_file():
        expected_sha = hashlib.sha256(Path(plan_path).read_bytes()).hexdigest()
    with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
        rc = driver.merge_shards(case_dir, stage, num_shards, 1.0, expected_sha, plan_path)
    log_text = f"=== DIRECT CALL ===\nmerge_shards(case_dir={case_dir}, stage={stage}, num_shards={num_shards}, plan={plan_path})\n\n=== OUTPUT ===\n{output.getvalue()}\n=== RETURN CODE ===\n{rc}\n"
    (case_dir / "process.log").write_text(log_text, encoding="utf-8")
    return rc, output.getvalue()


def main():
    print(f"=== Starting Round 5 Targeted Merge Stale-Handling Regression Suite ===")
    print(f"Project root: {PROJECT_ROOT}")
    print(f"Tool:         {TOOL_PATH}")
    print(f"Test root:    {TEST_ROOT}")

    if TEST_ROOT.exists():
        shutil.rmtree(TEST_ROOT)
    TEST_ROOT.mkdir(parents=True, exist_ok=True)

    raw_1560 = json.loads(RAW_1560_PATH.read_text(encoding="utf-8"))
    val_plan_digest = hashlib.sha256(PLAN_VAL_PATH.read_bytes()).hexdigest()
    single_plan_digest = hashlib.sha256(PLAN_SINGLE_PATH.read_bytes()).hexdigest()
    two_plan_digest = hashlib.sha256(PLAN_TWO_PATH.read_bytes()).hexdigest()

    test_results = []

    # -------------------------------------------------------------------------
    # 1. CLI merge-only: 缺一局 (missing 1 game)
    # -------------------------------------------------------------------------
    case1_dir = setup_case_dir("1_cli_missing_game")
    stale1, sha1_before = place_stale_results(case1_dir, raw_1560)
    # Write a shard with 1 game omitted
    shard1 = copy.deepcopy(raw_1560)
    shard1.update(shard_id=0, num_shards=1)
    shard1["games"] = shard1["games"][:-1]
    shard1["total_games"] = len(shard1["games"])
    (case1_dir / "results_shard_0.json").write_text(json.dumps(shard1), encoding="utf-8")
    (case1_dir / "shard_0.log").write_text("Dummy shard log 1", encoding="utf-8")

    rc1, out1 = run_cli_merge_only(case1_dir, "validation", PLAN_VAL_PATH, 1)
    stale1_remains = stale1.exists()
    rem1 = json.loads(stale1.read_text("utf-8")) if stale1_remains else None

    assert rc1 == 1, f"Case 1 returncode must be 1, got {rc1}"
    assert not stale1_remains, f"Case 1 stale results.json must not remain!"
    assert (case1_dir / "results_shard_0.json").exists(), "Case 1 shard file must not be deleted!"
    assert (case1_dir / "shard_0.log").exists(), "Case 1 shard log must not be deleted!"

    test_results.append({
        "case_id": 1,
        "name": "cli_merge_only_missing_game",
        "rc": rc1,
        "expected_rc": 1,
        "stale_results_remain": stale1_remains,
        "remaining_games": rem1.get("total_games") if rem1 else None,
        "raw_shard_preserved": (case1_dir / "results_shard_0.json").exists(),
        "log_preserved": (case1_dir / "shard_0.log").exists(),
        "passed": rc1 == 1 and not stale1_remains
    })
    print("[PASS] Case 1: CLI merge-only missing 1 game -> rejected (rc=1), old results.json eliminated")

    # -------------------------------------------------------------------------
    # 2. CLI merge-only: 缺分片文件 (missing shard file)
    # -------------------------------------------------------------------------
    case2_dir = setup_case_dir("2_cli_missing_shard")
    stale2, sha2_before = place_stale_results(case2_dir, raw_1560)
    shard2 = copy.deepcopy(raw_1560)
    shard2.update(shard_id=0, num_shards=2)
    shard2["games"] = shard2["games"][:len(shard2["games"]) // 2]
    shard2["total_games"] = len(shard2["games"])
    (case2_dir / "results_shard_0.json").write_text(json.dumps(shard2), encoding="utf-8")
    # Deliberately do NOT write results_shard_1.json
    (case2_dir / "shard_0.log").write_text("Dummy shard log 2", encoding="utf-8")

    rc2, out2 = run_cli_merge_only(case2_dir, "validation", PLAN_VAL_PATH, 2)
    stale2_remains = stale2.exists()
    rem2 = json.loads(stale2.read_text("utf-8")) if stale2_remains else None

    assert rc2 == 1, f"Case 2 returncode must be 1, got {rc2}"
    assert not stale2_remains, "Case 2 stale results.json must not remain!"
    assert (case2_dir / "results_shard_0.json").exists(), "Case 2 shard 0 must be preserved!"
    assert (case2_dir / "shard_0.log").exists(), "Case 2 log must be preserved!"

    test_results.append({
        "case_id": 2,
        "name": "cli_merge_only_missing_shard",
        "rc": rc2,
        "expected_rc": 1,
        "stale_results_remain": stale2_remains,
        "remaining_games": rem2.get("total_games") if rem2 else None,
        "raw_shard_preserved": (case2_dir / "results_shard_0.json").exists(),
        "log_preserved": (case2_dir / "shard_0.log").exists(),
        "passed": rc2 == 1 and not stale2_remains
    })
    print("[PASS] Case 2: CLI merge-only missing shard file -> rejected (rc=1), old results.json eliminated")

    # -------------------------------------------------------------------------
    # 3. CLI merge-only: SHA 不符 (SHA mismatch)
    # -------------------------------------------------------------------------
    case3_dir = setup_case_dir("3_cli_wrong_sha")
    stale3, sha3_before = place_stale_results(case3_dir, raw_1560)
    shard3 = copy.deepcopy(raw_1560)
    shard3.update(shard_id=0, num_shards=1)
    shard3["plan_sha256"] = "0" * 64
    (case3_dir / "results_shard_0.json").write_text(json.dumps(shard3), encoding="utf-8")
    (case3_dir / "shard_0.log").write_text("Dummy shard log 3", encoding="utf-8")

    rc3, out3 = run_cli_merge_only(case3_dir, "validation", PLAN_VAL_PATH, 1)
    stale3_remains = stale3.exists()
    rem3 = json.loads(stale3.read_text("utf-8")) if stale3_remains else None

    assert rc3 == 1, f"Case 3 returncode must be 1, got {rc3}"
    assert not stale3_remains, "Case 3 stale results.json must not remain!"
    assert (case3_dir / "results_shard_0.json").exists(), "Case 3 shard 0 must be preserved!"

    test_results.append({
        "case_id": 3,
        "name": "cli_merge_only_wrong_sha",
        "rc": rc3,
        "expected_rc": 1,
        "stale_results_remain": stale3_remains,
        "remaining_games": rem3.get("total_games") if rem3 else None,
        "raw_shard_preserved": (case3_dir / "results_shard_0.json").exists(),
        "log_preserved": (case3_dir / "shard_0.log").exists(),
        "passed": rc3 == 1 and not stale3_remains
    })
    print("[PASS] Case 3: CLI merge-only wrong SHA -> rejected (rc=1), old results.json eliminated")

    # -------------------------------------------------------------------------
    # 4. 直接调用 merge_shards(): 缺一局
    # -------------------------------------------------------------------------
    case4_dir = setup_case_dir("4_direct_missing_game")
    stale4, sha4_before = place_stale_results(case4_dir, raw_1560)
    shard4 = copy.deepcopy(raw_1560)
    shard4.update(shard_id=0, num_shards=1)
    shard4["games"] = shard4["games"][:-1]
    shard4["total_games"] = len(shard4["games"])
    (case4_dir / "results_shard_0.json").write_text(json.dumps(shard4), encoding="utf-8")
    (case4_dir / "shard_0.log").write_text("Dummy shard log 4", encoding="utf-8")

    rc4, out4 = run_direct_merge(case4_dir, "validation", 1, PLAN_VAL_PATH, val_plan_digest)
    stale4_remains = stale4.exists()
    rem4 = json.loads(stale4.read_text("utf-8")) if stale4_remains else None

    assert rc4 == 1, f"Case 4 returncode must be 1, got {rc4}"
    assert not stale4_remains, "Case 4 stale results.json must not remain!"
    assert (case4_dir / "results_shard_0.json").exists(), "Case 4 shard 0 must be preserved!"

    test_results.append({
        "case_id": 4,
        "name": "direct_merge_shards_missing_game",
        "rc": rc4,
        "expected_rc": 1,
        "stale_results_remain": stale4_remains,
        "remaining_games": rem4.get("total_games") if rem4 else None,
        "raw_shard_preserved": (case4_dir / "results_shard_0.json").exists(),
        "log_preserved": (case4_dir / "shard_0.log").exists(),
        "passed": rc4 == 1 and not stale4_remains
    })
    print("[PASS] Case 4: direct merge_shards missing 1 game -> rejected (rc=1), old results.json eliminated")

    # -------------------------------------------------------------------------
    # 5. 正常执行路径的失败产物处理 (normal run_experiment failure handling)
    #    5a: Shard worker exits with failure (rc!=0)
    #    5b: Shard worker finishes but merge fails on corrupted shard data
    # -------------------------------------------------------------------------
    # 5a: Worker shard exit failure
    case5a_dir = setup_case_dir("5a_normal_execution_worker_failure")
    stale5a, sha5a_before = place_stale_results(case5a_dir, raw_1560)
    # Create failing command wrapper (.cmd)
    fail_cmd_file = case5a_dir / "fail_worker.cmd"
    fail_cmd_file.write_text("@exit /b 42\n", encoding="utf-8")
    rc5a = driver.run_experiment(
        case5a_dir, "validation", PLAN_VAL_PATH, 1,
        godot_cmd=str(fail_cmd_file), force=True, serial=True
    )
    stale5a_remains = stale5a.exists()
    assert rc5a == 1, f"Case 5a returncode must be 1, got {rc5a}"
    assert not stale5a_remains, "Case 5a stale results.json must not remain after worker failure!"
    assert (case5a_dir / "execution.json").exists(), "Case 5a execution.json must be preserved!"
    exec5a_data = json.loads((case5a_dir / "execution.json").read_text(encoding="utf-8"))
    assert exec5a_data.get("failed_shards_count") == 1, "Case 5a failed_shards_count must be 1"

    test_results.append({
        "case_id": "5a",
        "name": "normal_execution_worker_failure",
        "rc": rc5a,
        "expected_rc": 1,
        "stale_results_remain": stale5a_remains,
        "remaining_games": None,
        "raw_shard_preserved": True,
        "log_preserved": (case5a_dir / "execution.json").exists(),
        "passed": rc5a == 1 and not stale5a_remains
    })
    print("[PASS] Case 5a: normal execution worker failure -> rejected (rc=1), results.json eliminated, execution.json preserved")

    # 5b: Normal execution path where merge fails
    case5b_dir = setup_case_dir("5b_normal_execution_merge_failure")
    stale5b, sha5b_before = place_stale_results(case5b_dir, raw_1560)
    # Simulate a Godot worker that outputs a shard missing 1 game
    # Create mock godot script and wrapper
    mock_script = case5b_dir / "mock_worker.py"
    bad_shard_data = copy.deepcopy(raw_1560)
    bad_shard_data.update(shard_id=0, num_shards=1)
    bad_shard_data["games"] = bad_shard_data["games"][:-1]
    bad_shard_data["total_games"] = len(bad_shard_data["games"])
    mock_code = f"""
import json, sys
from pathlib import Path
out_dir = Path(sys.argv[sys.argv.index('--') + 1])
shard_file = out_dir / 'results_shard_0.json'
shard_file.write_text({repr(json.dumps(bad_shard_data))}, encoding='utf-8')
sys.exit(0)
"""
    mock_script.write_text(mock_code, encoding="utf-8")
    mock_cmd_wrapper = case5b_dir / "mock_worker.cmd"
    mock_cmd_wrapper.write_text(f'@"{sys.executable}" "{mock_script}" %*\n', encoding="utf-8")

    rc5b = driver.run_experiment(
        case5b_dir, "validation", PLAN_VAL_PATH, 1,
        godot_cmd=str(mock_cmd_wrapper), force=True, serial=True
    )

    stale5b_remains = stale5b.exists()
    assert rc5b == 1, f"Case 5b returncode must be 1, got {rc5b}"
    assert not stale5b_remains, "Case 5b stale results.json must not remain after merge failure in run_experiment!"
    assert (case5b_dir / "results_shard_0.json").exists(), "Case 5b shard 0 must be preserved!"
    assert (case5b_dir / "execution.json").exists(), "Case 5b execution.json must be preserved!"

    test_results.append({
        "case_id": "5b",
        "name": "normal_execution_merge_failure",
        "rc": rc5b,
        "expected_rc": 1,
        "stale_results_remain": stale5b_remains,
        "remaining_games": None,
        "raw_shard_preserved": (case5b_dir / "results_shard_0.json").exists(),
        "log_preserved": (case5b_dir / "execution.json").exists(),
        "passed": rc5b == 1 and not stale5b_remains
    })
    print("[PASS] Case 5b: normal execution merge failure -> rejected (rc=1), results.json eliminated, shard and execution.json preserved")

    # -------------------------------------------------------------------------
    # 6. 成功单分片合并 (successful single shard merge: 30 games)
    # -------------------------------------------------------------------------
    case6_dir = setup_case_dir("6_successful_single_shard")
    shard6 = json.loads(SINGLE_SHARD_PATH.read_text(encoding="utf-8"))
    (case6_dir / "results_shard_0.json").write_text(json.dumps(shard6), encoding="utf-8")

    rc6, out6 = run_direct_merge(case6_dir, "pilot", 1, PLAN_SINGLE_PATH, single_plan_digest)
    res6_file = case6_dir / "results.json"
    assert rc6 == 0, f"Case 6 returncode must be 0, got {rc6}"
    assert res6_file.exists(), "Case 6 results.json must exist!"
    res6_data = json.loads(res6_file.read_text(encoding="utf-8"))
    assert res6_data.get("total_games") == 30, f"Case 6 total_games must be 30, got {res6_data.get('total_games')}"
    assert res6_data.get("failures") == 0, "Case 6 failures must be 0"
    assert res6_data.get("illegal_inputs") == 0, "Case 6 illegal_inputs must be 0"
    assert (case6_dir / "results_shard_0.json").exists(), "Case 6 shard 0 must be preserved!"

    test_results.append({
        "case_id": 6,
        "name": "successful_single_shard_merge",
        "rc": rc6,
        "expected_rc": 0,
        "stale_results_remain": False,
        "remaining_games": res6_data.get("total_games"),
        "raw_shard_preserved": True,
        "log_preserved": True,
        "passed": rc6 == 0 and res6_data.get("total_games") == 30
    })
    print(f"[PASS] Case 6: successful single shard merge -> accepted (rc=0), {res6_data.get('total_games')} games written")

    # -------------------------------------------------------------------------
    # 7. 成功的两个非空分片合并 (successful two non-empty shards merge: 30 + 30 = 60 games)
    # -------------------------------------------------------------------------
    case7_dir = setup_case_dir("7_successful_two_nonempty_shards")
    shard7_0 = json.loads(TWO_SHARD_0_PATH.read_text(encoding="utf-8"))
    shard7_1 = json.loads(TWO_SHARD_1_PATH.read_text(encoding="utf-8"))
    (case7_dir / "results_shard_0.json").write_text(json.dumps(shard7_0), encoding="utf-8")
    (case7_dir / "results_shard_1.json").write_text(json.dumps(shard7_1), encoding="utf-8")

    rc7, out7 = run_direct_merge(case7_dir, "pilot", 2, PLAN_TWO_PATH, two_plan_digest)
    res7_file = case7_dir / "results.json"
    assert rc7 == 0, f"Case 7 returncode must be 0, got {rc7}"
    assert res7_file.exists(), "Case 7 results.json must exist!"
    res7_data = json.loads(res7_file.read_text(encoding="utf-8"))
    assert res7_data.get("total_games") == 60, f"Case 7 total_games must be 60, got {res7_data.get('total_games')}"
    assert res7_data.get("failures") == 0, "Case 7 failures must be 0"
    assert res7_data.get("illegal_inputs") == 0, "Case 7 illegal_inputs must be 0"
    assert (case7_dir / "results_shard_0.json").exists() and (case7_dir / "results_shard_1.json").exists(), "Both shards must be preserved!"

    test_results.append({
        "case_id": 7,
        "name": "successful_two_nonempty_shards_merge",
        "rc": rc7,
        "expected_rc": 0,
        "stale_results_remain": False,
        "remaining_games": res7_data.get("total_games"),
        "raw_shard_preserved": True,
        "log_preserved": True,
        "passed": rc7 == 0 and res7_data.get("total_games") == 60
    })
    print(f"[PASS] Case 7: successful two non-empty shards merge -> accepted (rc=0), {res7_data.get('total_games')} games written")

    # -------------------------------------------------------------------------
    # 8. 成功 merge-only (successful CLI merge-only with pre-existing stale file)
    # -------------------------------------------------------------------------
    case8_dir = setup_case_dir("8_successful_cli_merge_only")
    # Put a dummy stale results.json beforehand to verify it gets replaced cleanly with new valid data
    stale8, sha8_before = place_stale_results(case8_dir, {"schema": "stale", "total_games": 99999, "failures": 999})
    shard8 = copy.deepcopy(raw_1560)
    shard8.update(shard_id=0, num_shards=1)
    (case8_dir / "results_shard_0.json").write_text(json.dumps(shard8), encoding="utf-8")

    rc8, out8 = run_cli_merge_only(case8_dir, "validation", PLAN_VAL_PATH, 1)
    res8_file = case8_dir / "results.json"
    assert rc8 == 0, f"Case 8 returncode must be 0, got {rc8}"
    assert res8_file.exists(), "Case 8 results.json must exist!"
    res8_data = json.loads(res8_file.read_text(encoding="utf-8"))
    sha8_after = hashlib.sha256(res8_file.read_bytes()).hexdigest()
    assert sha8_after != sha8_before, "Case 8 stale results.json must be replaced with new validated data!"
    assert res8_data.get("total_games") == 1560, f"Case 8 total_games must be 1560, got {res8_data.get('total_games')}"
    assert res8_data.get("failures") == 0, "Case 8 failures must be 0"

    test_results.append({
        "case_id": 8,
        "name": "successful_cli_merge_only",
        "rc": rc8,
        "expected_rc": 0,
        "stale_results_remain": False,
        "remaining_games": res8_data.get("total_games"),
        "raw_shard_preserved": True,
        "log_preserved": True,
        "passed": rc8 == 0 and res8_data.get("total_games") == 1560 and sha8_after != sha8_before
    })
    print(f"[PASS] Case 8: successful CLI merge-only -> accepted (rc=0), {res8_data.get('total_games')} games written atomically replacing stale file")

    # -------------------------------------------------------------------------
    # 9. 重复任务、多余任务、缩水内嵌计划等原有防护回归
    #    (All with pre-existing stale results.json to ensure failure cleanup)
    # -------------------------------------------------------------------------
    regressions = [
        ("9a_duplicate_task", lambda d: d["games"].append(copy.deepcopy(d["games"][0]))),
        ("9b_extra_task", lambda d: d["games"][0].update(seed=99999991)),
        ("9c_shrunken_embedded_plan_full_sha", lambda d: (
            d["plan"]["validation"].update({"8": []}),
            d.update(games=[g for g in d["games"] if g["seats"] == 5])
        )),
        ("9d_wrong_stage", lambda d: d.update(stage="pilot")),
        ("9e_wrong_shard_number", lambda d: d.update(shard_id=1)),
        ("9f_wrong_shard_count", lambda d: d.update(num_shards=2)),
        ("9g_wrong_declared_sha", lambda d: d.update(plan_sha256="0" * 64)),
    ]

    for reg_name, mutate_fn in regressions:
        case_dir = setup_case_dir(reg_name)
        stale_f, sha_before = place_stale_results(case_dir, raw_1560)
        shard_data = copy.deepcopy(raw_1560)
        shard_data.update(shard_id=0, num_shards=1)
        mutate_fn(shard_data)
        shard_data["total_games"] = len(shard_data["games"])
        (case_dir / "results_shard_0.json").write_text(json.dumps(shard_data), encoding="utf-8")

        rc_reg, out_reg = run_direct_merge(case_dir, "validation", 1, PLAN_VAL_PATH, val_plan_digest)
        stale_rem = stale_f.exists()

        assert rc_reg == 1, f"Regression {reg_name} rc must be 1, got {rc_reg}"
        assert not stale_rem, f"Regression {reg_name} stale results.json must not remain!"
        assert (case_dir / "results_shard_0.json").exists(), f"Regression {reg_name} shard file must be preserved!"

        test_results.append({
            "case_id": reg_name,
            "name": reg_name,
            "rc": rc_reg,
            "expected_rc": 1,
            "stale_results_remain": stale_rem,
            "remaining_games": None,
            "raw_shard_preserved": True,
            "log_preserved": True,
            "passed": rc_reg == 1 and not stale_rem
        })
        print(f"[PASS] Regression {reg_name}: correctly rejected (rc=1), stale results.json eliminated")

    # Mismatched embedded plan across shards (2 shards)
    case_mismatch = setup_case_dir("9h_mismatched_embedded_plans_2shards")
    stale_m, _ = place_stale_results(case_mismatch, raw_1560)
    s0 = copy.deepcopy(raw_1560)
    s0.update(shard_id=0, num_shards=2, games=raw_1560["games"][:len(raw_1560["games"]) // 2])
    s0["total_games"] = len(s0["games"])
    s1 = copy.deepcopy(raw_1560)
    s1.update(shard_id=1, num_shards=2, games=raw_1560["games"][len(raw_1560["games"]) // 2:])
    s1["total_games"] = len(s1["games"])
    s1["plan"]["validation"]["8"] = [] # tamper shard 1 embedded plan
    (case_mismatch / "results_shard_0.json").write_text(json.dumps(s0), encoding="utf-8")
    (case_mismatch / "results_shard_1.json").write_text(json.dumps(s1), encoding="utf-8")
    rc_m, _ = run_direct_merge(case_mismatch, "validation", 2, PLAN_VAL_PATH, val_plan_digest)
    assert rc_m == 1 and not stale_m.exists()
    test_results.append({
        "case_id": "9h",
        "name": "mismatched_embedded_plans_2shards",
        "rc": rc_m,
        "expected_rc": 1,
        "stale_results_remain": stale_m.exists(),
        "remaining_games": None,
        "raw_shard_preserved": True,
        "log_preserved": True,
        "passed": rc_m == 1 and not stale_m.exists()
    })
    print("[PASS] Regression 9h_mismatched_embedded_plans_2shards: correctly rejected (rc=1), stale results.json eliminated")

    # Missing trusted plan file
    case_noplan = setup_case_dir("9i_missing_trusted_plan")
    stale_np, _ = place_stale_results(case_noplan, raw_1560)
    s_np = copy.deepcopy(raw_1560)
    s_np.update(shard_id=0, num_shards=1)
    (case_noplan / "results_shard_0.json").write_text(json.dumps(s_np), encoding="utf-8")
    rc_np, _ = run_direct_merge(case_noplan, "validation", 1, case_noplan / "nonexistent_plan.json", val_plan_digest)
    assert rc_np == 1 and not stale_np.exists()
    test_results.append({
        "case_id": "9i",
        "name": "missing_trusted_plan",
        "rc": rc_np,
        "expected_rc": 1,
        "stale_results_remain": stale_np.exists(),
        "remaining_games": None,
        "raw_shard_preserved": True,
        "log_preserved": True,
        "passed": rc_np == 1 and not stale_np.exists()
    })
    print("[PASS] Regression 9i_missing_trusted_plan: correctly rejected (rc=1), stale results.json eliminated")

    # Summary export
    summary_path = TEST_ROOT / "targeted_test_summary.json"
    summary_path.write_text(json.dumps(test_results, indent=2), encoding="utf-8")

    all_passed = all(r["passed"] for r in test_results)
    print(f"\n========================================================")
    print(f"TARGETED TEST RESULTS: {len(test_results)} cases checked, all_passed = {all_passed}")
    print(f"Summary written to: {summary_path}")
    print(f"========================================================")

    if not all_passed:
        sys.exit(1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
