"""Validate the complete fixed v9 task grid and report paired seed-block effects.

Usage: python tools/analyze_ai_v9_experiment.py RUN_DIRECTORY PLAN_JSON
Failed games remain in the grid and count as zero. Comparisons share frozen v6
normal opponents; these estimates are not general mixed-table win rates.
"""
import hashlib
import json
import math
import random
import statistics
import sys
from pathlib import Path

ROLES = ("lord", "loyalist", "rebel", "spy")


def analyze(root, plan_path):
    plan_bytes = plan_path.read_bytes()
    plan = json.loads(plan_bytes)
    expected = {(int(n), seed, seat, arm["arm_id"])
                for n, seeds in plan["stages"]["validation"].items()
                for seed in seeds for seat in range(1, int(n) + 1)
                for arm in plan["arms"]}
    rows = {}
    arms = {a["arm_id"]: a for a in plan["arms"]}
    for path in sorted(root.glob("results_shard_*.json")):
        shard = json.loads(path.read_text(encoding="utf-8"))
        assert shard["plan_sha256"] == hashlib.sha256(plan_bytes).hexdigest()
        for row in shard["games"]:
            key = (row["seats"], row["seed"], row["focal_seat"], row["arm_id"])
            assert key in expected and key not in rows, key
            assert row["focal_policy"] == arms[key[3]]["focal_policy"]
            assert row["opponent_policy"] == arms[key[3]]["opponent_policy"]
            assert row["focal_identity"] in ROLES
            rows[key] = row
    assert rows.keys() == expected, (len(rows), len(expected))
    for n, seed, seat, _ in expected:
        assert len({rows[n, seed, seat, arm]["focal_identity"] for arm in arms}) == 1

    def block(n, seed, arm, role=None):
        selected = [rows[n, seed, seat, arm] for seat in range(1, n + 1)]
        means = [statistics.mean(r["focal_win"] if r["ok"] else 0 for r in selected if r["focal_identity"] == identity)
                 for identity in ([role] if role else ROLES)]
        return statistics.mean(means)

    summary = {"total_games": len(rows), "failed_games": sum(not r["ok"] for r in rows.values()),
               "illegal_inputs": sum(r["illegal_inputs"] for r in rows.values()), "arms": {}, "comparisons": []}
    for n in (5, 8):
        seeds = plan["stages"]["validation"][str(n)]
        summary["arms"][str(n)] = {arm: {
            "macro_win_rate": statistics.mean(block(n, s, arm) for s in seeds),
            "roles": {role: statistics.mean(block(n, s, arm, role) for s in seeds) for role in ROLES},
        } for arm in arms}
        for other in ("v9_normal", "v8_hard", "v6_hard"):
            diffs = [block(n, s, "v9_hard") - block(n, s, other) for s in seeds]
            rng = random.Random(20261019 + n * 100 + len(summary["comparisons"]))
            boot = sorted(statistics.mean(rng.choices(diffs, k=len(diffs))) for _ in range(10000))
            positive, negative = sum(d > 1e-9 for d in diffs), sum(d < -1e-9 for d in diffs)
            nonzero = positive + negative
            p = sum(math.comb(nonzero, k) for k in range(positive, nonzero + 1)) / (2 ** nonzero) if nonzero else 1.0
            summary["comparisons"].append({"seats": n, "comparison": "v9_hard - " + other,
                "mean": statistics.mean(diffs), "ci95": [boot[249], boot[9749]], "p_one_sided": p,
                "positive_blocks": positive, "negative_blocks": negative, "zero_blocks": len(diffs) - nonzero,
                "seed_block_differences": dict(zip(seeds, diffs))})
    adjusted = 0.0
    tests = sorted(summary["comparisons"], key=lambda x: x["p_one_sided"])
    for i, row in enumerate(tests):
        adjusted = min(1.0, max(adjusted, (len(tests) - i) * row["p_one_sided"]))
        row["p_holm"] = adjusted
        row["supported_positive"] = adjusted < 0.05 and row["ci95"][0] > 0
    summary["plan_sha256"] = hashlib.sha256(plan_bytes).hexdigest()
    (root / "analysis_v9.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    lines = ["# v9 fixed paired experiment", "",
             f"Games: {len(rows)}; failed: {summary['failed_games']}; illegal: {summary['illegal_inputs']}", "",
             "Each arm uses frozen v6 normal opponents. Four identities have equal weight within each seed.",
             "95% intervals resample seed blocks (10,000 draws); one-sided sign tests use Holm correction across six comparisons.", "",
             "| Seats | Comparison | Difference (pp) | 95% CI (pp) | Holm p | Supported |", "|---|---|---:|---|---:|---|"]
    for r in summary["comparisons"]:
        lines.append(f"| {r['seats']} | {r['comparison']} | {100*r['mean']:.3f} | [{100*r['ci95'][0]:.3f}, {100*r['ci95'][1]:.3f}] | {r['p_holm']:.4f} | {r['supported_positive']} |")
    (root / "analysis_v9.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


if __name__ == "__main__":
    analyze(Path(sys.argv[1]), Path(sys.argv[2]))
