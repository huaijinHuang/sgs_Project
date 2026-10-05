"""Analyze the predeclared seed-block experiment; no gameplay or seed selection."""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import numpy as np

sys.stdout.reconfigure(encoding="utf-8")
parser = argparse.ArgumentParser()
parser.add_argument("results", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--frequencies", type=Path)
args = parser.parse_args()
source = json.loads(args.results.read_text(encoding="utf-8"))
plan = source["plan"]
stage = source["stage"]
rows = source["games"]
expected = {(size, seed, focal, policy) for size in [5, 8] for seed in plan[stage][str(size)] for focal in range(1, size + 1) for policy in ["hard", "uniform"]}
by_key = {(r["seats"], r["seed"], r["focal_seat"], r["focal_policy"]): r for r in rows}
complete = len(rows) == len(expected) == len(by_key) and set(by_key) == expected
valid = complete and source["failures"] == 0 and source["illegal_inputs"] == 0 and all(r["ok"] and r["victory"]["finished"] for r in rows)
analysis = {"schema": "f6-random-block-analysis-1", "stage": stage, "source_sha256": hashlib.sha256(args.results.read_bytes()).hexdigest(), "plan_sha256": source["plan_sha256"], "complete": complete, "valid": valid, "games": len(rows), "failures": source["failures"], "illegal_inputs": source["illegal_inputs"], "objects_delta": source["objects_delta"], "elapsed_seconds": source["elapsed_us"] / 1e6, "acceptance": "No automatic S3 acceptance; small sample, bootstrap approximate, sign test targets typical block gain", "sizes": []}

def focal_info(row):
    return next(p for p in row["participants"] if p["seat"] == row["focal_seat"])

if valid:
    for size in [5, 8]:
        blocks = []
        roles = {role: {"hard_wins": 0, "uniform_wins": 0, "pairs": 0} for role in ["lord", "loyalist", "rebel", "spy"]}
        paired = dict(hard_only=0, uniform_only=0, both_win=0, both_lose=0)
        for seed in plan[stage][str(size)]:
            role_diffs = {role: [] for role in roles}
            pairs = []
            for focal in range(1, size + 1):
                hard = by_key[(size, seed, focal, "hard")]
                uniform = by_key[(size, seed, focal, "uniform")]
                h_info, u_info = focal_info(hard), focal_info(uniform)
                assert h_info["identity"] == u_info["identity"] and h_info["camp"] == u_info["camp"]
                hw = int(h_info["camp"] == hard["victory"]["winning_camp"])
                uw = int(u_info["camp"] == uniform["victory"]["winning_camp"])
                role = h_info["identity"]
                roles[role]["hard_wins"] += hw
                roles[role]["uniform_wins"] += uw
                roles[role]["pairs"] += 1
                role_diffs[role].append(hw - uw)
                paired["both_win" if hw and uw else "hard_only" if hw else "uniform_only" if uw else "both_lose"] += 1
                pairs.append({"focal_seat": focal, "identity": role, "hard_win": hw, "uniform_win": uw})
            macro = sum(sum(v) / len(v) for v in role_diffs.values()) / 4
            blocks.append({"seed": seed, "macro_difference": macro, "role_differences": {k: sum(v) / len(v) for k, v in role_diffs.items()}, "pairs": pairs})
        values = np.array([b["macro_difference"] for b in blocks])
        positive = int(np.sum(values > 1e-12))
        negative = int(np.sum(values < -1e-12))
        ties = len(values) - positive - negative
        n = positive + negative
        p = sum(math.comb(n, k) for k in range(positive, n + 1)) / 2**n if n else 1.0
        rng = np.random.default_rng(int(plan["analysis"]["bootstrap_seed"]) + size)
        boot = values[rng.integers(0, len(values), size=(int(plan["analysis"]["bootstrap_repetitions"]), len(values)))].mean(axis=1)
        low, high = np.quantile(boot, [0.025, 0.975])
        selected = [r for r in rows if r["seats"] == size]
        analysis["sizes"].append({"seats": size, "seed_blocks": len(blocks), "paired_focal_comparisons": sum(r["pairs"] for r in roles.values()), "macro_difference": float(values.mean()), "approximate_bootstrap_95_ci": [float(low), float(high)], "positive_blocks": positive, "negative_blocks": negative, "zero_blocks": ties, "sign_test_one_sided_p": p, "roles": roles, "paired_outcomes": paired, "blocks": blocks, "total_seconds": sum(r["total_game_us"] for r in selected) / 1e6, "controller_mean_us": sum(r["decision_us"]["mean"] * r["decision_us"]["count"] for r in selected) / sum(r["decision_us"]["count"] for r in selected), "controller_max_us": max(r["decision_us"]["max"] for r in selected), "maximum_game_controller_p95_us": max(r["decision_us"]["p95"] for r in selected), "maximum_tick_us": max(r["tick_us"]["max"] for r in selected), "maximum_game_tick_p95_us": max(r["tick_us"]["p95"] for r in selected)})
    ordered = sorted(analysis["sizes"], key=lambda r: r["sign_test_one_sided_p"])
    running = 0.0
    for i, row in enumerate(ordered):
        running = max(running, min(1.0, (len(ordered) - i) * row["sign_test_one_sided_p"]))
        row["holm_p"] = running
        row["small_batch_supports_advantage"] = stage == "validation" and row["macro_difference"] > 0 and row["approximate_bootstrap_95_ci"][0] > 0 and row["holm_p"] < 0.05
    analysis["supports_advantage_both_sizes"] = all(r["small_batch_supports_advantage"] for r in analysis["sizes"])

if args.frequencies:
    freq = json.loads(args.frequencies.read_text(encoding="utf-8"))
    checks = []
    for row in freq:
        expected_n = row["n"] / row["candidate_count"]
        chi = sum((v - expected_n)**2 / expected_n for v in row["frequencies"])
        x = chi / 2
        degrees = row["candidate_count"] - 1
        tail = math.erfc(math.sqrt(x)) if degrees == 1 else math.exp(-x) if degrees == 2 else math.exp(-x) * (1 + x + x*x/2) if degrees == 6 else None
        checks.append({"request_kind": row.get("request_kind", "RNG range only"), "candidate_count": row["candidate_count"], "n": row["n"], "frequencies": row["frequencies"], "expected_per_candidate": expected_n, "chi_square": chi, "df": degrees, "p": tail})
    order = sorted(checks, key=lambda r: r["p"])
    running = 0.0
    for i, row in enumerate(order):
        running = max(running, min(1.0, (len(order) - i) * row["p"]))
        row["holm_p"] = running
    analysis["frequency_checks"] = checks
    analysis["frequency_limit"] = "Fixed-seed frequency evidence supplements exact algorithm enumeration; non-rejection does not prove all-context uniformity"

if args.output.exists():
    parser.error("Choose a new output path; analysis evidence is immutable")
args.output.parent.mkdir(parents=True, exist_ok=True)
args.output.write_text(json.dumps(analysis, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({k:v for k,v in analysis.items() if k != 'sizes'}, ensure_ascii=False))
for row in analysis["sizes"]:
    print(json.dumps({k:v for k,v in row.items() if k not in ['blocks']}, ensure_ascii=False))
