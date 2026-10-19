"""Recompute the 14 pre-registered comparisons under BOTH failure-handling rules.

Rule P (pre-registered, primary): a pair is usable only when both arm games completed
(ok == true). Non-completed games are reported separately and never scored.

Rule T (analysis-tool default, sensitivity): non-completed rows stay in the row set and
their focal_win (0) counts as a loss. This is conservative for the arm whose game failed.

Usage: paired_both.py <run_dir> <plan_path> [<out.json>]
"""
import json
import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(r"C:\Users\junxu\.codex\worktrees\2b68\sgs_Project")
ROLES = ["lord", "loyalist", "rebel", "spy"]
COMPARISONS = [
    (1, 5, "c_v7hard", "c_v2hard", 1), (2, 8, "c_v7hard", "c_v2hard", 1),
    (3, 5, "c_v7hard", "c_v6hard", 1), (4, 8, "c_v7hard", "c_v6hard", 1),
    (5, 5, "c_v7vsuni", "c_uniform", 1), (6, 8, "c_v7vsuni", "c_uniform", 1),
    (7, 5, "c_v7hard", "c_v7normal", 1), (8, 8, "c_v7hard", "c_v7normal", 1),
    (9, 5, "c_v7normal", "c_v7easy", 1), (10, 8, "c_v7normal", "c_v7easy", 1),
    (11, 5, "c_v7normal", "c_v6normal", 2), (12, 8, "c_v7normal", "c_v6normal", 2),
    (13, 5, "c_v7easy", "c_v6easy", 2), (14, 8, "c_v7easy", "c_v6easy", 2),
]


def sign(p, n):
    if n == 0:
        return 1.0
    return sum(math.comb(n, k) for k in range(p, n + 1)) / 2.0 ** n


def compute(key, plan, seats, a_arm, b_arm, drop_failed):
    blocks, role_delta, pairs, dropped = [], {r: [] for r in ROLES}, 0, []
    for seed in plan["stages"]["validation"][str(seats)]:
        per = {r: [] for r in ROLES}
        for focal in range(1, seats + 1):
            a = key.get((seats, seed, focal, a_arm))
            b = key.get((seats, seed, focal, b_arm))
            if not a or not b:
                continue
            if drop_failed and (not a.get("ok", True) or not b.get("ok", True)):
                dropped.append({"seed": seed, "focal_seat": focal})
                continue
            pairs += 1
            d = a["focal_win"] - b["focal_win"]
            per[a["focal_identity"]].append(d)
            role_delta[a["focal_identity"]].append(d)
        vals = [sum(v) / len(v) for v in per.values() if v]
        if vals:
            blocks.append(sum(vals) / len(vals))
    blocks = np.asarray(blocks, dtype=float)
    pos = int(np.sum(blocks > 1e-9)); neg = int(np.sum(blocks < -1e-9)); n = pos + neg
    return {"mean": float(blocks.mean()), "blocks": [round(float(x), 6) for x in blocks],
            "sign": [pos, neg, len(blocks) - n], "p_one": sign(pos, n), "pairs": pairs,
            "dropped_pairs": dropped,
            "role_delta": {r: (float(np.mean(role_delta[r])) if role_delta[r] else None,
                               len(role_delta[r])) for r in ROLES}}


def main() -> int:
    run = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".local/DeepSeekR7_20261019/validation_run_v8"
    plan_path = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "tests/data/ds_r8_experiment_plan.json"
    out_path = Path(sys.argv[3]) if len(sys.argv) > 3 else run / "paired_both_rules.json"
    merged = json.loads((run / "analytics_merge.json").read_text(encoding="utf-8"))
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    key = {(g["seats"], g["seed"], g["focal_seat"], g["arm_id"]): g for g in merged["games"]}
    rows = []
    print(f"{'#':>3} {'seats':>5} {'comparison':28s} {'P mean':>9} {'P sign':>10} {'P p1':>9} "
          f"{'T mean':>9} {'delta(T-P)':>11}")
    for idx, seats, a_arm, b_arm, sided in COMPARISONS:
        p = compute(key, plan, seats, a_arm, b_arm, True)
        t = compute(key, plan, seats, a_arm, b_arm, False)
        rows.append({"index": idx, "seats": seats, "arm_a": a_arm, "arm_b": b_arm,
                     "sided_in_holm": sided, "pre_registered": p, "tool_default": t})
        print(f"{idx:>3} {seats:>5} {a_arm+' - '+b_arm:28s} {p['mean']*100:>8.2f}pp "
              f"{str(p['sign']):>10} {p['p_one']:>9.4f} {t['mean']*100:>8.2f}pp "
              f"{(t['mean']-p['mean'])*100:>+10.2f}pp")
    out_path.write_text(json.dumps({"schema": "ds-r8-paired-both-rules-1",
                                    "primary_rule": "drop pairs with a non-completed game (pre-registered)",
                                    "sensitivity_rule": "non-completed row counts as focal loss (analysis tool default)",
                                    "rows": rows}, indent=2, ensure_ascii=False), encoding="utf-8")
    print("wrote", out_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
