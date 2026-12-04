"""
Unit test suite verifying run_parallel_experiment.py merger validation.
Covers all required failure injections and positive merge cases:
1. Empty results (0 games) -> rejected (rc=1, no results.json)
2. One missing game -> rejected (rc=1, no results.json)
3. Duplicate task -> rejected (rc=1, no results.json)
4. Extra task -> rejected (rc=1, no results.json)
5. Shrunken embedded plan with full plan declared SHA -> rejected (rc=1, no results.json)
6. Mismatched embedded plans across shards -> rejected (rc=1, no results.json)
7. CLI --merge-only invocation consistency -> rejected on invalid, accepted on valid
8. Complete legal data -> accepted (rc=0, results.json written and total_games=1560)
"""
import copy
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

PROJECT_ROOT = Path(__file__).resolve().parents[1]
PLAN_PATH = PROJECT_ROOT / "tests/data/f6_bot_round2_experiment_plan.json"
MERGE_TOOL = PROJECT_ROOT / "tools/run_parallel_experiment.py"
RAW_RESULTS = PROJECT_ROOT / "archive/独立审计与策略返修/F6_Bot策略第二轮返修交付_20261018/experiment_data/results.json"
TEST_DIR = PROJECT_ROOT / ".local/GeminiF6Round3_20261019/merge_tests"

# Load driver module directly
import importlib.util
spec = importlib.util.spec_from_file_location("exp_driver", MERGE_TOOL)
driver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(driver)

def setup_base():
    if TEST_DIR.exists():
        shutil.rmtree(TEST_DIR)
    TEST_DIR.mkdir(parents=True, exist_ok=True)
    raw = json.loads(RAW_RESULTS.read_text(encoding="utf-8"))
    raw["shard_id"] = 0
    raw["num_shards"] = 1
    return raw

def run_driver_merge(case_name, shard_data, trusted_plan_path, num_shards=1, expected_sha=None):
    case_path = TEST_DIR / case_name
    case_path.mkdir(parents=True, exist_ok=True)
    
    # Update totals in shard envelope
    shard_data["total_games"] = len(shard_data["games"])
    shard_data["failures"] = sum(not g.get("ok", False) for g in shard_data["games"])
    shard_data["illegal_inputs"] = sum(int(g.get("illegal_inputs", 0)) for g in shard_data["games"])
    
    (case_path / "results_shard_0.json").write_text(json.dumps(shard_data), encoding="utf-8")
    
    if expected_sha is None and trusted_plan_path and trusted_plan_path.is_file():
        expected_sha = hashlib.sha256(trusted_plan_path.read_bytes()).hexdigest()
        
    rc = driver.merge_shards(case_path, "validation", num_shards, 1.0, expected_sha or "", trusted_plan_path)
    results_file = case_path / "results.json"
    written = results_file.exists()
    merged_count = json.loads(results_file.read_text(encoding="utf-8"))["total_games"] if written else 0
    return {"case": case_name, "rc": rc, "written": written, "merged_count": merged_count}

def main():
    base = setup_base()
    plan_digest = hashlib.sha256(PLAN_PATH.read_bytes()).hexdigest()
    summary = []
    
    # 1. Empty results
    c_empty = copy.deepcopy(base)
    c_empty["games"] = []
    res1 = run_driver_merge("1_empty_results", c_empty, PLAN_PATH)
    assert res1["rc"] != 0 and not res1["written"], f"Case 1 failed: {res1}"
    summary.append({"case": "empty_results", "status": "PASS", "rc": res1["rc"]})
    print("[PASS] 1_empty_results: correctly rejected")

    # 2. Missing one game
    c_missing = copy.deepcopy(base)
    c_missing["games"] = c_missing["games"][:-1]
    res2 = run_driver_merge("2_missing_one_game", c_missing, PLAN_PATH)
    assert res2["rc"] != 0 and not res2["written"], f"Case 2 failed: {res2}"
    summary.append({"case": "missing_one_game", "status": "PASS", "rc": res2["rc"]})
    print("[PASS] 2_missing_one_game: correctly rejected")

    # 3. Duplicate task
    c_dup = copy.deepcopy(base)
    c_dup["games"].append(copy.deepcopy(c_dup["games"][0]))
    res3 = run_driver_merge("3_duplicate_task", c_dup, PLAN_PATH)
    assert res3["rc"] != 0 and not res3["written"], f"Case 3 failed: {res3}"
    summary.append({"case": "duplicate_task", "status": "PASS", "rc": res3["rc"]})
    print("[PASS] 3_duplicate_task: correctly rejected")

    # 4. Extra task
    c_extra = copy.deepcopy(base)
    extra_game = copy.deepcopy(c_extra["games"][0])
    extra_game["seed"] = 99999999 # seed not in plan
    c_extra["games"].append(extra_game)
    res4 = run_driver_merge("4_extra_task", c_extra, PLAN_PATH)
    assert res4["rc"] != 0 and not res4["written"], f"Case 4 failed: {res4}"
    summary.append({"case": "extra_task", "status": "PASS", "rc": res4["rc"]})
    print("[PASS] 4_extra_task: correctly rejected")

    # 5. Shrunken embedded plan with full plan declared SHA
    c_shrunk = copy.deepcopy(base)
    seed = c_shrunk["plan"]["validation"]["5"][0]
    c_shrunk["plan"]["validation"] = {"5": [seed], "8": []}
    c_shrunk["games"] = [g for g in c_shrunk["games"] if g["seats"] == 5 and g["seed"] == seed]
    res5 = run_driver_merge("5_shrunken_embedded_plan_full_sha", c_shrunk, PLAN_PATH)
    assert res5["rc"] != 0 and not res5["written"], f"Case 5 failed: {res5}"
    summary.append({"case": "shrunken_embedded_plan_full_sha", "status": "PASS", "rc": res5["rc"]})
    print("[PASS] 5_shrunken_embedded_plan_full_sha: correctly rejected")

    # 6. Mismatched embedded plans across shards (2 shards)
    case6_path = TEST_DIR / "6_mismatched_embedded_plans"
    case6_path.mkdir(parents=True, exist_ok=True)
    shard0 = copy.deepcopy(base)
    shard0["shard_id"] = 0
    shard0["num_shards"] = 2
    shard0["games"] = base["games"][:len(base["games"])//2]
    shard0["total_games"] = len(shard0["games"])
    shard0["failures"] = 0
    shard0["illegal_inputs"] = 0
    
    shard1 = copy.deepcopy(base)
    shard1["shard_id"] = 1
    shard1["num_shards"] = 2
    shard1["games"] = base["games"][len(base["games"])//2:]
    shard1["total_games"] = len(shard1["games"])
    shard1["failures"] = 0
    shard1["illegal_inputs"] = 0
    # tamper shard 1 embedded plan
    shard1["plan"]["validation"]["8"] = []
    
    (case6_path / "results_shard_0.json").write_text(json.dumps(shard0), encoding="utf-8")
    (case6_path / "results_shard_1.json").write_text(json.dumps(shard1), encoding="utf-8")
    rc6 = driver.merge_shards(case6_path, "validation", 2, 1.0, plan_digest, PLAN_PATH)
    assert rc6 != 0 and not (case6_path / "results.json").exists(), f"Case 6 failed: rc={rc6}"
    summary.append({"case": "mismatched_embedded_plans", "status": "PASS", "rc": rc6})
    print("[PASS] 6_mismatched_embedded_plans: correctly rejected")

    # 7. CLI --merge-only invocation consistency
    # 7a: CLI on shrunken plan -> reject
    cli_case5_path = TEST_DIR / "5_shrunken_embedded_plan_full_sha"
    cmd_reject = [
        sys.executable, str(MERGE_TOOL),
        str(cli_case5_path), "validation", str(PLAN_PATH),
        "--num-shards", "1", "--merge-only"
    ]
    proc_reject = subprocess.run(cmd_reject, capture_output=True, text=True)
    assert proc_reject.returncode != 0, f"CLI reject failed: rc={proc_reject.returncode}"
    print("[PASS] 7a_cli_merge_only_reject: correctly rejected via CLI")

    # 8. Complete legal data -> accepted
    c_complete = copy.deepcopy(base)
    res8 = run_driver_merge("8_complete_legal_data", c_complete, PLAN_PATH)
    assert res8["rc"] == 0 and res8["written"] and res8["merged_count"] == 1560, f"Case 8 failed: {res8}"
    summary.append({"case": "complete_legal_data", "status": "PASS", "rc": res8["rc"], "games": res8["merged_count"]})
    print(f"[PASS] 8_complete_legal_data: accepted {res8['merged_count']} games")

    # 7b: CLI on complete legal data -> accept
    cli_case8_path = TEST_DIR / "8_complete_legal_data"
    # Remove results.json before CLI run
    (cli_case8_path / "results.json").unlink()
    cmd_accept = [
        sys.executable, str(MERGE_TOOL),
        str(cli_case8_path), "validation", str(PLAN_PATH),
        "--num-shards", "1", "--merge-only"
    ]
    proc_accept = subprocess.run(cmd_accept, capture_output=True, text=True)
    assert proc_accept.returncode == 0 and (cli_case8_path / "results.json").exists(), f"CLI accept failed: rc={proc_accept.returncode}"
    print("[PASS] 7b_cli_merge_only_accept: correctly accepted via CLI")

    # 9. Missing shard file in multi-shard setup
    case9_path = TEST_DIR / "9_missing_shard_file"
    case9_path.mkdir(parents=True, exist_ok=True)
    shard0 = copy.deepcopy(base)
    shard0["shard_id"] = 0
    shard0["num_shards"] = 2
    (case9_path / "results_shard_0.json").write_text(json.dumps(shard0), encoding="utf-8")
    # Shard 1 is deliberately missing!
    rc9 = driver.merge_shards(case9_path, "validation", 2, 1.0, plan_digest, PLAN_PATH)
    assert rc9 != 0 and not (case9_path / "results.json").exists(), f"Case 9 failed: rc={rc9}"
    summary.append({"case": "missing_shard_file", "status": "PASS", "rc": rc9})
    print("[PASS] 9_missing_shard_file: correctly rejected when shard 1 is missing")

    # 10. Plan SHA mismatch
    case10_path = TEST_DIR / "10_plan_sha_mismatch"
    case10_path.mkdir(parents=True, exist_ok=True)
    shard0_bad_sha = copy.deepcopy(base)
    shard0_bad_sha["plan_sha256"] = "0000000000000000000000000000000000000000000000000000000000000000"
    (case10_path / "results_shard_0.json").write_text(json.dumps(shard0_bad_sha), encoding="utf-8")
    rc10 = driver.merge_shards(case10_path, "validation", 1, 1.0, plan_digest, PLAN_PATH)
    assert rc10 != 0 and not (case10_path / "results.json").exists(), f"Case 10 failed: rc={rc10}"
    summary.append({"case": "plan_sha_mismatch", "status": "PASS", "rc": rc10})
    print("[PASS] 10_plan_sha_mismatch: correctly rejected on SHA mismatch")

    # 11. Stale results.json elimination on merge failure (real call chain)
    case11_path = TEST_DIR / "11_stale_results_cleanup"
    case11_path.mkdir(parents=True, exist_ok=True)
    stale_results = case11_path / "results.json"
    stale_results.write_text(json.dumps(base), encoding="utf-8")
    c11_missing = copy.deepcopy(base)
    c11_missing["games"] = c11_missing["games"][:-1]
    c11_missing["total_games"] = len(c11_missing["games"])
    (case11_path / "results_shard_0.json").write_text(json.dumps(c11_missing), encoding="utf-8")
    rc11 = driver.merge_shards(case11_path, "validation", 1, 1.0, plan_digest, PLAN_PATH)
    assert rc11 != 0, f"Case 11 failed: rc must be non-zero, got {rc11}"
    assert not stale_results.exists(), "Case 11 failed: stale results.json was not eliminated via merge_shards failure chain"
    summary.append({"case": "stale_results_cleanup", "status": "PASS", "rc": rc11})
    print("[PASS] 11_stale_results_cleanup: correctly eliminated stale results.json via merge failure call chain")


    out_file = TEST_DIR / "merge_validation_summary.json"
    out_file.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"\nALL MERGE ADVERSARIAL VALIDATION TESTS PASSED ({len(summary)} cases). Summary written to {out_file}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
