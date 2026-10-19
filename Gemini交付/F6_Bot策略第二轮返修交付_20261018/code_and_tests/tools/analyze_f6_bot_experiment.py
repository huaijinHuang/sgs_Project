"""Analyze the formal Bot strategy experiment results.
Generates comprehensive statistics for Comparison A, B, and C,
including paired role win rates, bootstrap 95% confidence intervals,
sign tests, decision times, and Markdown summary tables.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path
import numpy as np

sys.stdout.reconfigure(encoding="utf-8")

def parse_args():
    parser = argparse.ArgumentParser(description="Analyze F6 Bot Experiment Results")
    parser.add_argument("results_json", type=Path, help="Path to results.json")
    parser.add_argument("output_dir", type=Path, help="Directory to store analysis.json and report.md")
    return parser.parse_args()

def run_sign_test(differences):
    values = np.array(differences)
    pos = int(np.sum(values > 1e-9))
    neg = int(np.sum(values < -1e-9))
    ties = len(values) - pos - neg
    n = pos + neg
    if n == 0:
        p = 1.0
    else:
        p = sum(math.comb(n, k) for k in range(pos, n + 1)) / (2.0 ** n)
    return {"positive": pos, "negative": neg, "ties": ties, "p_value": p}

def bootstrap_ci(differences, repetitions=10000, seed=20261018):
    if len(differences) == 0:
        return [0.0, 0.0]
    rng = np.random.default_rng(int(seed))
    arr = np.array(differences)
    indices = rng.integers(0, len(arr), size=(int(repetitions), len(arr)))
    means = arr[indices].mean(axis=1)
    low, high = np.quantile(means, [0.025, 0.975])
    return [float(low), float(high)]

def analyze_comparison_a(games, sizes, seed_blocks, plan):
    """Comparison A: New Hard vs Baseline Hard (against Baseline Normal)"""
    comp_a_games = [g for g in games if g["comparison"] == "comp_a_baseline"]
    results_by_size = {}

    for size in sizes:
        size_games = [g for g in comp_a_games if g["seats"] == size]
        by_key = {(g["seed"], g["focal_seat"], g["focal_policy"]): g for g in size_games}
        
        roles = {r: {"new_wins": 0, "base_wins": 0, "pairs": 0} for r in ["lord", "loyalist", "rebel", "spy"]}
        block_diffs = []

        for seed in seed_blocks[str(size)]:
            role_deltas = {r: [] for r in roles}
            for focal in range(1, size + 1):
                new_g = by_key.get((seed, focal, "new_hard"))
                base_g = by_key.get((seed, focal, "baseline_hard"))
                if not new_g or not base_g:
                    continue
                role = new_g.get("focal_identity") or base_g.get("focal_identity")
                if not role or role not in roles:
                    continue
                nw = new_g["focal_win"]
                bw = base_g["focal_win"]
                roles[role]["new_wins"] += nw
                roles[role]["base_wins"] += bw
                roles[role]["pairs"] += 1
                role_deltas[role].append(nw - bw)

            # Macro difference for this seed block
            valid_deltas = [sum(v) / len(v) for v in role_deltas.values() if len(v) > 0]
            macro_d = sum(valid_deltas) / len(valid_deltas) if valid_deltas else 0.0
            block_diffs.append(macro_d)

        sign = run_sign_test(block_diffs)
        ci = bootstrap_ci(block_diffs, plan["analysis"]["bootstrap_repetitions"], plan["analysis"]["bootstrap_seed"] + size)
        
        role_stats = {}
        for r, d in roles.items():
            pairs = max(1, d["pairs"])
            role_stats[r] = {
                "pairs": d["pairs"],
                "new_hard_win_rate": d["new_wins"] / pairs,
                "baseline_hard_win_rate": d["base_wins"] / pairs,
                "win_rate_diff": (d["new_wins"] - d["base_wins"]) / pairs
            }
        
        macro_new = sum(st["new_hard_win_rate"] for st in role_stats.values()) / 4.0
        macro_base = sum(st["baseline_hard_win_rate"] for st in role_stats.values()) / 4.0

        results_by_size[size] = {
            "paired_blocks": len(block_diffs),
            "macro_new_hard": macro_new,
            "macro_baseline_hard": macro_base,
            "macro_difference": float(np.mean(block_diffs)) if block_diffs else 0.0,
            "bootstrap_95_ci": ci,
            "sign_test": sign,
            "roles": role_stats
        }
    return results_by_size

def analyze_comparison_b(games, sizes, seed_blocks, plan):
    """Comparison B: New Hard vs Uniform (against Uniform)"""
    comp_b_games = [g for g in games if g["comparison"] == "comp_b_uniform"]
    results_by_size = {}

    for size in sizes:
        size_games = [g for g in comp_b_games if g["seats"] == size]
        by_key = {(g["seed"], g["focal_seat"], g["focal_policy"]): g for g in size_games}

        roles = {r: {"new_wins": 0, "uniform_wins": 0, "pairs": 0} for r in ["lord", "loyalist", "rebel", "spy"]}
        block_diffs = []

        for seed in seed_blocks[str(size)]:
            role_deltas = {r: [] for r in roles}
            for focal in range(1, size + 1):
                new_g = by_key.get((seed, focal, "new_hard"))
                uni_g = by_key.get((seed, focal, "uniform"))
                if not new_g or not uni_g:
                    continue
                role = new_g.get("focal_identity") or uni_g.get("focal_identity")
                if not role or role not in roles:
                    continue
                nw = new_g["focal_win"]
                uw = uni_g["focal_win"]
                roles[role]["new_wins"] += nw
                roles[role]["uniform_wins"] += uw
                roles[role]["pairs"] += 1
                role_deltas[role].append(nw - uw)

            valid_deltas = [sum(v) / len(v) for v in role_deltas.values() if len(v) > 0]
            macro_d = sum(valid_deltas) / len(valid_deltas) if valid_deltas else 0.0
            block_diffs.append(macro_d)

        sign = run_sign_test(block_diffs)
        ci = bootstrap_ci(block_diffs, plan["analysis"]["bootstrap_repetitions"], plan["analysis"]["bootstrap_seed"] + size + 100)

        role_stats = {}
        for r, d in roles.items():
            pairs = max(1, d["pairs"])
            role_stats[r] = {
                "pairs": d["pairs"],
                "new_hard_win_rate": d["new_wins"] / pairs,
                "uniform_win_rate": d["uniform_wins"] / pairs,
                "win_rate_diff": (d["new_wins"] - d["uniform_wins"]) / pairs
            }

        macro_new = sum(st["new_hard_win_rate"] for st in role_stats.values()) / 4.0
        macro_uni = sum(st["uniform_win_rate"] for st in role_stats.values()) / 4.0

        results_by_size[size] = {
            "paired_blocks": len(block_diffs),
            "macro_new_hard": macro_new,
            "macro_uniform": macro_uni,
            "macro_difference": float(np.mean(block_diffs)) if block_diffs else 0.0,
            "bootstrap_95_ci": ci,
            "sign_test": sign,
            "roles": role_stats
        }
    return results_by_size

def analyze_comparison_c(games, sizes, seed_blocks):
    """Comparison C: Three Tiers (Hard vs Normal vs Easy)"""
    comp_a_games = [g for g in games if g["comparison"] == "comp_a_baseline" and g["focal_policy"] == "new_hard"]
    comp_c_games = [g for g in games if g["comparison"] == "comp_c_tiers"]
    all_tier_games = comp_a_games + comp_c_games

    results_by_size = {}
    for size in sizes:
        size_games = [g for g in all_tier_games if g["seats"] == size]
        by_pol = {"new_hard": [], "new_normal": [], "new_easy": []}
        for g in size_games:
            p = g["focal_policy"]
            if p in by_pol:
                by_pol[p].append(g)

        stats = {}
        for pol, g_list in by_pol.items():
            roles = {r: {"wins": 0, "total": 0} for r in ["lord", "loyalist", "rebel", "spy"]}
            for g in g_list:
                r = g["focal_identity"]
                if r in roles:
                    roles[r]["total"] += 1
                    roles[r]["wins"] += g["focal_win"]
            role_wrs = {r: roles[r]["wins"] / max(1, roles[r]["total"]) for r in roles}
            macro = sum(role_wrs.values()) / 4.0
            
            # Decision timings
            dec_times = [g["decision_us"]["mean"] for g in g_list if "decision_us" in g and "mean" in g["decision_us"]]
            stats[pol] = {
                "total_games": len(g_list),
                "macro_win_rate": macro,
                "role_win_rates": role_wrs,
                "mean_decision_us": float(np.mean(dec_times)) if dec_times else 0.0
            }

        monotonic = stats["new_hard"]["macro_win_rate"] >= stats["new_normal"]["macro_win_rate"] >= stats["new_easy"]["macro_win_rate"]
        results_by_size[size] = {
            "monotonic_ordering": monotonic,
            "tiers": stats
        }
    return results_by_size

def generate_markdown_report(analysis):
    stage = analysis["stage"]
    lines = [
        f"# F6 Bot 策略优化胜率实验报告 ({stage.upper()})",
        "",
        f"- **实验阶段**: {stage}",
        f"- **总对局数**: {analysis['total_games']}",
        f"- **失败场数 / 超时场数**: {analysis['failures']}",
        f"- **非法决策数**: {analysis['illegal_inputs']}",
        f"- **总耗时**: {analysis['elapsed_seconds']:.2f} 秒",
        "",
        "---",
        "",
        "## 一、对比 A: 新策略 (Hard) vs 冻结旧策略基线 (Baseline Hard)",
        "",
        "在相同对手池（Baseline Normal）与完全配对种子及焦点席位下的对照结果：",
        ""
    ]

    for size, data in analysis["comparison_a"].items():
        lines.append(f"### {size} 人模式")
        lines.append("")
        lines.append(f"- **配对种子块数**: {data['paired_blocks']}")
        lines.append(f"- **宏观胜率**: 新策略 `{data['macro_new_hard']*100:.2f}%` vs 旧基线 `{data['macro_baseline_hard']*100:.2f}%`")
        lines.append(f"- **宏观提升**: `+{data['macro_difference']*100:.2f}%` (95% Bootstrap CI: `[{data['bootstrap_95_ci'][0]*100:.2f}%, {data['bootstrap_95_ci'][1]*100:.2f}%]`)")
        lines.append(f"- **符号检验 (Sign Test)**: 胜/负/平 = `{data['sign_test']['positive']}/{data['sign_test']['negative']}/{data['sign_test']['ties']}`, p-value = `{data['sign_test']['p_value']:.4f}`")
        lines.append("")
        lines.append("| 身份 | 配对样本数 | 新策略胜率 | 旧基线胜率 | 胜率差 |")
        lines.append("| :--- | :---: | :---: | :---: | :---: |")
        for role, rdata in data["roles"].items():
            lines.append(f"| {role} | {rdata['pairs']} | {rdata['new_hard_win_rate']*100:.1f}% | {rdata['baseline_hard_win_rate']*100:.1f}% | {rdata['win_rate_diff']*100:+.1f}% |")
        lines.append("")

    lines.extend([
        "---",
        "",
        "## 二、对比 B: 新策略 (Hard) vs Uniform-Visible 随机基线",
        "",
        "在 Uniform 对手池与完全配对种子下的对照结果：",
        ""
    ])

    for size, data in analysis["comparison_b"].items():
        lines.append(f"### {size} 人模式")
        lines.append("")
        lines.append(f"- **宏观胜率**: 新策略 `{data['macro_new_hard']*100:.2f}%` vs 随机基线 `{data['macro_uniform']*100:.2f}%`")
        lines.append(f"- **宏观提升**: `+{data['macro_difference']*100:.2f}%` (95% Bootstrap CI: `[{data['bootstrap_95_ci'][0]*100:.2f}%, {data['bootstrap_95_ci'][1]*100:.2f}%]`)")
        lines.append(f"- **符号检验 (Sign Test)**: p-value = `{data['sign_test']['p_value']:.4f}`")
        lines.append("")
        lines.append("| 身份 | 配对样本数 | 新策略胜率 | 随机基线胜率 | 胜率差 |")
        lines.append("| :--- | :---: | :---: | :---: | :---: |")
        for role, rdata in data["roles"].items():
            lines.append(f"| {role} | {rdata['pairs']} | {rdata['new_hard_win_rate']*100:.1f}% | {rdata['uniform_win_rate']*100:.1f}% | {rdata['win_rate_diff']*100:+.1f}% |")
        lines.append("")

    lines.extend([
        "---",
        "",
        "## 三、对比 C: 三档能力差异 (Hard vs Normal vs Easy)",
        "",
        "各难度档位在相同配置下的梯队表现与决策耗时：",
        ""
    ])

    for size, data in analysis["comparison_c"].items():
        lines.append(f"### {size} 人模式 (阶梯单调性: {'满足 Hard ≥ Normal ≥ Easy' if data['monotonic_ordering'] else '未完全单调'})")
        lines.append("")
        lines.append("| 难度档位 | 样本数 | 宏观胜率 | 主公胜率 | 忠臣胜率 | 反贼胜率 | 内奸胜率 | 平均决策耗时 (μs) |")
        lines.append("| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |")
        for tier in ["new_hard", "new_normal", "new_easy"]:
            tdata = data["tiers"][tier]
            rw = tdata["role_win_rates"]
            lines.append(f"| {tier} | {tdata['total_games']} | {tdata['macro_win_rate']*100:.1f}% | {rw['lord']*100:.1f}% | {rw['loyalist']*100:.1f}% | {rw['rebel']*100:.1f}% | {rw['spy']*100:.1f}% | {tdata['mean_decision_us']:.1f} |")
        lines.append("")

    return "\n".join(lines) + "\n"

def main():
    args = parse_args()
    raw = json.loads(args.results_json.read_text(encoding="utf-8"))
    plan = raw["plan"]
    stage = raw["stage"]
    games = raw["games"]
    sizes = [5, 8]
    seed_blocks = plan[stage]

    # Build identity and camp fallback for any games where timeouts truncated participants
    seat_meta = {}
    for g in games:
        key = (g["seed"], g["focal_seat"])
        if g.get("focal_identity") and key not in seat_meta:
            seat_meta[key] = (g["focal_identity"], g.get("focal_camp", ""))
    for g in games:
        if not g.get("focal_identity"):
            key = (g["seed"], g["focal_seat"])
            if key in seat_meta:
                g["focal_identity"], g["focal_camp"] = seat_meta[key]

    comp_a = analyze_comparison_a(games, sizes, seed_blocks, plan)
    comp_b = analyze_comparison_b(games, sizes, seed_blocks, plan)
    comp_c = analyze_comparison_c(games, sizes, seed_blocks)

    analysis = {
        "schema": "f6-bot-experiment-analysis-1",
        "stage": stage,
        "results_sha256": hashlib.sha256(args.results_json.read_bytes()).hexdigest(),
        "total_games": len(games),
        "failures": raw["failures"],
        "illegal_inputs": raw["illegal_inputs"],
        "elapsed_seconds": raw["elapsed_us"] / 1e6,
        "comparison_a": comp_a,
        "comparison_b": comp_b,
        "comparison_c": comp_c
    }

    args.output_dir.mkdir(parents=True, exist_ok=True)
    out_json = args.output_dir / "analysis.json"
    out_json.write_text(json.dumps(analysis, ensure_ascii=False, indent=2), encoding="utf-8")

    out_md = args.output_dir / "report.md"
    md_content = generate_markdown_report(analysis)
    out_md.write_text(md_content, encoding="utf-8")

    print(f"Analysis saved to {out_json}")
    print(f"Report saved to {out_md}")
    print("\n--- Summary Report ---")
    print(md_content)

if __name__ == "__main__":
    main()
