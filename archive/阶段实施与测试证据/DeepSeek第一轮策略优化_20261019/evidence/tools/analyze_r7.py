#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""DeepSeek R7 策略优化轮统计工具。

用法::

    python tools/deepseek/analyze_r7.py <results.json> <output_dir>

输入：契约 3.2 的合并结果 ``results.json``（schema ``ds-r7-experiment-results-1``），
每行含 ``arm_id``（可缺省，缺省时按旧格式 ``comparison`` + ``focal_policy`` 兼容识别）。
输出：``<output_dir>/analysis.json``（机器可读）与 ``<output_dir>/report.md``（中文报告）。

统计口径严格遵循 ``.local/DeepSeekR7_20261019/R7_CONTRACT.md`` 2.3 节：
  * 配对指标：同一 ``(seats, seed, focal_seat)`` 下两臂 ``focal_win`` 之差；
  * 种子块内按身份取均值后对四身份等权平均 → 块宏观差；
  * 均值差 = 所有块宏观差的均值；95% Bootstrap 按种子块有放回重采样 10000 次，
    随机种子 = 20261019 + seats + 比较项固定偏移；
  * 单侧符号检验（差 > 1e-9 记为 +）；
  * 14 项预声明比较作为一个 Holm 族整体校正；
  * 判定：strong_positive / mean_only / no_evidence / strong_negative。

本工具只用于“固定对手池下的配对实验”，结果**不是**混桌普遍胜率。
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import math
import sys
from pathlib import Path

import numpy as np

sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")

# ---------------------------------------------------------------------------
# 契约常量（不得随意修改；14 项比较集合与方向硬编码自契约 2.3 表）
# ---------------------------------------------------------------------------

ANALYSIS_SCHEMA = "ds-r7-analysis-1"
RESULTS_SCHEMA = "ds-r7-experiment-results-1"
PLAN_SCHEMA = "ds-r7-experiment-plan-1"

ROLES = ("lord", "loyalist", "rebel", "spy")
ROLE_CN = {"lord": "主公", "loyalist": "忠臣", "rebel": "反贼", "spy": "内奸"}

SIZES = (5, 8)
BOOTSTRAP_REPETITIONS = 10000
BOOTSTRAP_BASE_SEED = 20261019
CONFIDENCE_LEVEL = 0.95
SIGN_EPS = 1e-9
HOLM_ALPHA = 0.05

# 契约 2.1 的 9 个对照臂（arm_id -> 焦点策略, 对手池, 用途）
ARM_SPECS = {
    "c_v2hard": ("v2_hard", "v2_normal", "最初 v2 旧困难基线"),
    "c_v6hard": ("v6_hard", "v2_normal", "接手时冻结 v6 困难"),
    "c_v7hard": ("v7_hard", "v2_normal", "新困难（同时用于三档梯度）"),
    "c_uniform": ("uniform", "uniform", "随机对照（随机对手池）"),
    "c_v7vsuni": ("v7_hard", "uniform", "新困难对随机"),
    "c_v7normal": ("v7_normal", "v2_normal", "新普通（三档 + 退化检查）"),
    "c_v7easy": ("v7_easy", "v2_normal", "新简单（三档 + 退化检查）"),
    "c_v6normal": ("v6_normal", "v2_normal", "v6 普通（退化对照）"),
    "c_v6easy": ("v6_easy", "v2_normal", "v6 简单（退化对照）"),
}

# 契约 2.3 的 14 项预声明比较（顺序、人数、两臂、方向、用途、bootstrap 偏移）。
# 偏移固定于本文件，仅供 bootstrap seed 使用，不影响点估计。
# 说明（第 5/6 项）：契约表格写作 `v7_hard − uniform`；为保持“同一对手池”的配对口径，
# 主分析使用 c_v7vsuni（v7_hard 焦点、uniform 对手池）对比 c_uniform（uniform 对手池），
# 即与上一轮 comp_b_uniform 完全同口径。跨对手池的 c_v7hard − c_uniform 只作敏感性参考，
# 不计入 14 项族。可用 --uniform-comparison-arm 切换主分析臂。
COMPARISONS = (
    # (index, seats, arm_a, arm_b, direction, purpose, bootstrap_offset)
    (1, 5, "c_v7hard", "c_v2hard", ">0", "对最初旧策略提升", 0),
    (2, 8, "c_v7hard", "c_v2hard", ">0", "对最初旧策略提升", 0),
    (3, 5, "c_v7hard", "c_v6hard", ">0", "对接手 v6 提升", 10),
    (4, 8, "c_v7hard", "c_v6hard", ">0", "对接手 v6 提升", 10),
    (5, 5, "__UNIFORM_ARM__", "c_uniform", ">0", "对随机优势", 100),
    (6, 8, "__UNIFORM_ARM__", "c_uniform", ">0", "对随机优势", 100),
    (7, 5, "c_v7hard", "c_v7normal", ">0", "三档相邻差（困难>普通）", 200),
    (8, 8, "c_v7hard", "c_v7normal", ">0", "三档相邻差（困难>普通）", 200),
    (9, 5, "c_v7normal", "c_v7easy", ">0", "三档相邻差（普通>简单）", 300),
    (10, 8, "c_v7normal", "c_v7easy", ">0", "三档相邻差（普通>简单）", 300),
    (11, 5, "c_v7normal", "c_v6normal", ">0", "普通档退化检查", 400),
    (12, 8, "c_v7normal", "c_v6normal", ">0", "普通档退化检查", 400),
    (13, 5, "c_v7easy", "c_v6easy", ">0", "简单档退化检查", 500),
    (14, 8, "c_v7easy", "c_v6easy", ">0", "简单档退化检查", 500),
)
COMPARISON_COUNT = len(COMPARISONS)

# 退化检查项（契约 2.3：11–14 为退化检查）
DEGRADATION_INDICES = (11, 12, 13, 14)
GRADIENT_INDICES = (7, 8, 9, 10)

# 旧格式（上一轮 F6 验收数据）行 -> 本轮 arm_id 的语义对照。
# 仅当输入行没有 arm_id 且内嵌计划表明 new=v6 / baseline=v2（与 R7 契约 0 节环境事实一致）时启用。
LEGACY_ARM_ALIAS = {
    ("comp_a_baseline", "new_hard", "baseline_normal"): "c_v6hard",
    ("comp_a_baseline", "baseline_hard", "baseline_normal"): "c_v2hard",
    ("comp_b_uniform", "uniform", "uniform"): "c_uniform",
    ("comp_c_tiers", "new_normal", "baseline_normal"): "c_v6normal",
    ("comp_c_tiers", "new_easy", "baseline_normal"): "c_v6easy",
    ("comp_b_uniform", "new_hard", "uniform"): "legacy_v6hard_vs_uniform",
}

# 旧格式回放对（用于与上一轮已验收的独立实现做回归校验）。
# (名称, A 三元组, B 三元组, 上一轮 bootstrap 偏移)
LEGACY_PAIR_SPECS = (
    ("vs_old", ("comp_a_baseline", "new_hard", "baseline_normal"),
     ("comp_a_baseline", "baseline_hard", "baseline_normal"), 0),
    ("vs_uniform", ("comp_b_uniform", "new_hard", "uniform"),
     ("comp_b_uniform", "uniform", "uniform"), 100),
    ("hard_vs_normal", ("comp_a_baseline", "new_hard", "baseline_normal"),
     ("comp_c_tiers", "new_normal", "baseline_normal"), 200),
    ("normal_vs_easy", ("comp_c_tiers", "new_normal", "baseline_normal"),
     ("comp_c_tiers", "new_easy", "baseline_normal"), 300),
)
LEGACY_BOOTSTRAP_FALLBACK_SEED = 20261020

STATUS_OK = "ok"
STATUS_PARTIAL = "partial"
STATUS_MISSING_ARM = "missing_arm"
STATUS_NO_DATA = "no_data"


class AnalysisError(RuntimeError):
    """输入数据结构性错误（无法降级处理）。"""


# ---------------------------------------------------------------------------
# 基础统计函数（口径与契约 2.3 / 上一轮独立实现一致）
# ---------------------------------------------------------------------------

def sign_test(block_differences):
    """单侧符号检验：H1 方向为正值；X ~ Binomial(n=pos+neg, 0.5)，p = P(X >= pos)。"""
    arr = np.asarray(block_differences, dtype=float)
    pos = int(np.sum(arr > SIGN_EPS))
    neg = int(np.sum(arr < -SIGN_EPS))
    ties = int(arr.size) - pos - neg
    n = pos + neg
    if n == 0:
        p_one = 1.0
    else:
        p_one = sum(math.comb(n, k) for k in range(pos, n + 1)) / float(2 ** n)
    # 双侧备用 p：2 * min(P(X>=pos), P(X<=pos))，上限 1.0
    if n == 0:
        p_two = 1.0
    else:
        p_le = sum(math.comb(n, k) for k in range(0, pos + 1)) / float(2 ** n)
        p_two = min(1.0, 2.0 * min(p_one, p_le))
    return {
        "positive": pos,
        "negative": neg,
        "ties": ties,
        "n_non_tie": n,
        "p_one_sided": p_one,
        "p_two_sided": p_two,
        "direction_tested": ">0",
        "eps": SIGN_EPS,
    }


def bootstrap_ci(block_differences, repetitions=BOOTSTRAP_REPETITIONS, seed=BOOTSTRAP_BASE_SEED):
    """按种子块有放回重采样求 95% Bootstrap 区间（返回小数比例，未乘 100）。"""
    arr = np.asarray(block_differences, dtype=float)
    if arr.size == 0:
        return None
    rng = np.random.default_rng(int(seed))
    indices = rng.integers(0, arr.size, size=(int(repetitions), arr.size))
    means = arr[indices].mean(axis=1)
    low, high = np.quantile(means, [0.025, 0.975])
    return {
        "repetitions": int(repetitions),
        "seed": int(seed),
        "confidence_level": CONFIDENCE_LEVEL,
        "ci_low": float(low),
        "ci_high": float(high),
        "resample_unit": "seed_block",
        "rng": "numpy.random.default_rng",
    }


def _comparison_sort_key(cid):
    """比较项 id 排序键：数字 id 按数值排序，其余按字符串（保证并列 p 的次序稳定）。"""
    try:
        return (0, int(cid))
    except (TypeError, ValueError):
        return (1, str(cid))


def holm_adjust(p_values_by_id):
    """Holm 逐步校正。入参 {id: raw_p}，返回 (adjusted_by_id, steps, ordered_ids)。"""
    m = len(p_values_by_id)
    ordered = sorted(p_values_by_id.items(), key=lambda kv: (kv[1], _comparison_sort_key(kv[0])))
    adjusted = {}
    steps = []
    previous = 0.0
    for rank, (cid, raw_p) in enumerate(ordered):
        factor = m - rank
        candidate = raw_p * factor
        adjusted_p = min(1.0, max(previous, candidate))
        previous = adjusted_p
        adjusted[cid] = adjusted_p
        steps.append({
            "rank": rank + 1,
            "comparison_id": cid,
            "raw_p": float(raw_p),
            "multiplier": factor,
            "raw_times_multiplier": float(candidate),
            "cumulative_previous_max": float(adjusted_p),
        })
    return adjusted, steps, [cid for cid, _ in ordered]


def descriptive(values):
    arr = np.asarray([v for v in values if v is not None and np.isfinite(v)], dtype=float)
    if arr.size == 0:
        return {"count": 0, "mean": None, "p50": None, "p95": None, "max": None, "sum": None}
    p50, p95 = np.percentile(arr, [50, 95])
    return {
        "count": int(arr.size),
        "mean": float(arr.mean()),
        "p50": float(p50),
        "p95": float(p95),
        "max": float(arr.max()),
        "sum": float(arr.sum()),
    }


# ---------------------------------------------------------------------------
# 结果装载与归一化
# ---------------------------------------------------------------------------

def _as_int(value):
    if isinstance(value, bool):
        return int(value)
    return int(value)


def _num_or_none(value):
    if isinstance(value, bool):
        return float(int(value))
    if isinstance(value, (int, float)) and math.isfinite(float(value)):
        return float(value)
    return None


def load_results(path, warnings):
    if not path.is_file():
        raise AnalysisError(f"结果文件不存在: {path}")
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        raise AnalysisError(f"结果文件不是合法 JSON: {path}: {exc}") from exc
    except OSError as exc:
        raise AnalysisError(f"结果文件无法读取: {path}: {exc}") from exc
    if not isinstance(raw, dict):
        raise AnalysisError(f"结果文件顶层必须是 JSON 对象: {path}")
    games = raw.get("games")
    if games is None:
        warnings.append("结果文件没有 games 字段，按空数据降级处理。")
        games = []
    if not isinstance(games, list):
        raise AnalysisError("results.games 必须是列表。")
    return raw


def legacy_aliases_applicable(plan):
    """旧格式行是否可做本轮 arm 语义对照（F6 计划：new=v6、baseline=v2）。"""
    if not isinstance(plan, dict):
        return False
    policy_version = str(plan.get("policy_version", ""))
    baseline = str(plan.get("baseline_policy_id", ""))
    new_policy = str(plan.get("new_policy_id", ""))
    return policy_version == "6" and baseline.endswith(":2") and new_policy.endswith(":6")


def normalize_rows(raw, warnings):
    """逐行归一化，返回 (rows, aliases_enabled, stats)。"""
    plan = raw.get("plan") if isinstance(raw.get("plan"), dict) else None
    aliases_enabled = legacy_aliases_applicable(plan)
    rows = []
    skipped = 0
    missing_focal_win = 0
    duplicate_count = 0
    seen = set()
    for obj in raw.get("games", []):
        if not isinstance(obj, dict):
            skipped += 1
            continue
        try:
            seats = _as_int(obj["seats"])
            seed = _as_int(obj["seed"])
            focal_seat = _as_int(obj["focal_seat"])
        except (KeyError, TypeError, ValueError):
            skipped += 1
            continue
        identity = obj.get("focal_identity")
        identity = str(identity).strip().lower() if identity else None
        if identity == "":
            identity = None
        focal_win_raw = obj.get("focal_win")
        if focal_win_raw is None:
            missing_focal_win += 1
            focal_win = 0.0
        else:
            value = _num_or_none(focal_win_raw)
            focal_win = 0.0 if value is None else float(value)
        arm_id = obj.get("arm_id")
        triple = (
            obj.get("comparison"),
            obj.get("focal_policy"),
            obj.get("opponent_policy"),
        )
        legacy_key = None
        if arm_id:
            arm_id = str(arm_id)
        else:
            legacy_key = triple
            if aliases_enabled and triple in LEGACY_ARM_ALIAS:
                arm_id = LEGACY_ARM_ALIAS[triple]
            else:
                arm_id = "legacy:" + "|".join(str(x) for x in triple)
        key = (seats, arm_id, seed, focal_seat)
        if key in seen:
            duplicate_count += 1
            continue
        seen.add(key)
        decision_us = obj.get("decision_us")
        decision_mean = None
        if isinstance(decision_us, dict):
            decision_mean = _num_or_none(decision_us.get("mean"))
        rows.append({
            "raw": obj,
            "seats": seats,
            "seed": seed,
            "focal_seat": focal_seat,
            "arm_id": arm_id,
            "legacy_key": legacy_key,
            "focal_policy": obj.get("focal_policy"),
            "opponent_policy": obj.get("opponent_policy"),
            "focal_identity": identity,
            "focal_win": focal_win,
            "ok": obj.get("ok") is True,
            "timeout": obj.get("timeout") is True,
            "illegal_inputs": _as_int(obj.get("illegal_inputs") or 0),
            "decision_mean_us": decision_mean,
            "total_game_us": _num_or_none(obj.get("total_game_us")),
        })
    stats = {
        "rows_kept": len(rows),
        "rows_skipped": skipped,
        "duplicate_rows_dropped": duplicate_count,
        "rows_missing_focal_win": missing_focal_win,
    }
    if skipped:
        warnings.append(f"有 {skipped} 行缺少 seats/seed/focal_seat 必需字段，已跳过。")
    if duplicate_count:
        warnings.append(f"有 {duplicate_count} 行重复 (seats, arm, seed, focal_seat)，保留首行。")
    if missing_focal_win:
        warnings.append(f"有 {missing_focal_win} 行缺 focal_win，按 0 计入并保留。")

    # 身份缺失回填：同一 (seats, seed, focal_seat) 下所有臂应同一身份（完全配对）。
    seat_meta = {}
    for row in rows:
        if row["focal_identity"]:
            seat_meta.setdefault((row["seats"], row["seed"], row["focal_seat"]), row["focal_identity"])
    filled = 0
    conflict_keys = set()
    for row in rows:
        key = (row["seats"], row["seed"], row["focal_seat"])
        ident = row["focal_identity"]
        if not ident and key in seat_meta:
            row["focal_identity"] = seat_meta[key]
            filled += 1
        elif ident and key in seat_meta and seat_meta[key] != ident:
            conflict_keys.add(key)
    stats["identities_filled"] = filled
    if filled:
        warnings.append(f"有 {filled} 行 focal_identity 缺失，按同 (seats,seed,focal_seat) 其他臂回填。")
    if conflict_keys:
        warnings.append(
            f"有 {len(conflict_keys)} 个 (seats,seed,focal_seat) 在不同臂间身份不一致；"
            "配对时仅保留身份一致的配对（不一致配对计数见各比较 coverage.identity_mismatches）。"
        )

    # 未知身份
    unknown = sum(1 for row in rows if row["focal_identity"] not in ROLES)
    if unknown:
        warnings.append(f"有 {unknown} 行 focal_identity 不在 {list(ROLES)} 内，不计入身份统计。")
    stats["rows_unknown_identity"] = unknown
    return rows, aliases_enabled, stats


def build_index(rows):
    """构造索引：index[seats][arm][(seed,focal_seat)] 与 legacy_index[seats][triple][...]。"""
    index = {}
    legacy_index = {}
    arm_meta = {}
    for row in rows:
        seats = row["seats"]
        index.setdefault(seats, {}).setdefault(row["arm_id"], {})[(row["seed"], row["focal_seat"])] = row
        if row["legacy_key"] is not None:
            legacy_index.setdefault(seats, {}).setdefault(row["legacy_key"], {})[
                (row["seed"], row["focal_seat"])
            ] = row
        if row["arm_id"] not in arm_meta:
            arm_meta[row["arm_id"]] = {
                "focal_policy": row["focal_policy"],
                "opponent_policy": row["opponent_policy"],
            }
    return index, legacy_index, arm_meta


def plan_seeds(plan, stage, seats):
    """从内嵌计划取种子块列表；同时兼容 R7 的 plan['stages'][stage] 与旧版 plan[stage]。"""
    if not isinstance(plan, dict):
        return None
    block = None
    stages = plan.get("stages")
    if isinstance(stages, dict) and isinstance(stages.get(stage), dict):
        block = stages[stage]
    if block is None and isinstance(plan.get(stage), dict):
        block = plan[stage]
    if not isinstance(block, dict):
        return None
    values = block.get(str(seats))
    if values is None:
        values = block.get(seats)
    if not isinstance(values, list) or not values:
        return None
    try:
        return [int(v) for v in values]
    except (TypeError, ValueError):
        return None


# ---------------------------------------------------------------------------
# 宏观胜率与配对差值
# ---------------------------------------------------------------------------

def identity_macro(rows_by_position):
    """按身份统计胜率并对可用身份等权平均。rows 为 {(seed, focal_seat): row}。"""
    per_identity = {role: {"games": 0, "wins": 0.0} for role in ROLES}
    for row in rows_by_position.values():
        role = row["focal_identity"]
        if role not in ROLES:
            continue
        per_identity[role]["games"] += 1
        per_identity[role]["wins"] += row["focal_win"]
    details = {}
    present = []
    for role in ROLES:
        info = per_identity[role]
        rate = (info["wins"] / info["games"]) if info["games"] else None
        details[role] = {
            "games": info["games"],
            "wins": float(info["wins"]),
            "win_rate": rate,
        }
        if info["games"]:
            present.append(rate)
    macro = float(sum(present) / len(present)) if present else None
    total_games = sum(info["games"] for info in per_identity.values())
    return {
        "games": total_games,
        "identity_stats": details,
        "identity_count": len(present),
        "macro_win_rate": macro,
        "weighting": "四身份等权平均（缺失身份时对可用身份等权）",
    }


def compute_pair(index, arm_a, arm_b, seats, seeds_expected, warnings, label):
    """计算一个配对比较的核心统计（不涉及 Holm / 判定）。

    返回 dict：blocks、coverage、macro_a、macro_b、difference、bootstrap、sign_test、roles。
    """
    rows_a = index.get(seats, {}).get(arm_a, {})
    rows_b = index.get(seats, {}).get(arm_b, {})
    missing_arms = []
    if not rows_a:
        missing_arms.append(arm_a)
    if not rows_b:
        missing_arms.append(arm_b)
    if seeds_expected:
        seeds = list(seeds_expected)
        seeds_source = "plan"
    else:
        observed = {key[0] for key in rows_a} | {key[0] for key in rows_b}
        seeds = sorted(observed)
        seeds_source = "observed"
        if seeds:
            warnings.append(f"{label}: 内嵌计划缺少 {seats} 人种子块，改用数据中出现的 {len(seeds)} 个种子。")

    role_acc = {role: {"pairs": 0, "wins_a": 0.0, "wins_b": 0.0, "diffs": []} for role in ROLES}
    block_diffs = []
    block_records = []
    missing_seeds = []
    incomplete_blocks = []
    identity_mismatches = 0
    unknown_identity_pairs = 0
    total_pairs = 0
    expected_pairs_per_block = seats

    for seed in seeds:
        per_role = {role: [] for role in ROLES}
        pairs = 0
        for focal in range(1, seats + 1):
            row_a = rows_a.get((seed, focal))
            row_b = rows_b.get((seed, focal))
            if row_a is None or row_b is None:
                continue
            identity_a = row_a["focal_identity"]
            identity_b = row_b["focal_identity"]
            if identity_a and identity_b and identity_a != identity_b:
                identity_mismatches += 1
                continue
            identity = identity_a or identity_b
            if identity not in ROLES:
                unknown_identity_pairs += 1
                continue
            delta = row_a["focal_win"] - row_b["focal_win"]
            per_role[identity].append(delta)
            pairs += 1
            acc = role_acc[identity]
            acc["pairs"] += 1
            acc["wins_a"] += row_a["focal_win"]
            acc["wins_b"] += row_b["focal_win"]
            acc["diffs"].append(delta)
        total_pairs += pairs
        role_means = [sum(v) / len(v) for v in per_role.values() if v]
        if not role_means:
            missing_seeds.append(seed)
            continue
        block = float(sum(role_means) / len(role_means))
        block_diffs.append(block)
        block_records.append({
            "seed": seed,
            "macro_difference": block,
            "pairs": pairs,
            "expected_pairs": expected_pairs_per_block,
            "identity_count": len(role_means),
            "identities": sorted(role for role, v in per_role.items() if v),
            "complete": pairs == expected_pairs_per_block,
        })
        if pairs < expected_pairs_per_block:
            incomplete_blocks.append(seed)

    blocks_expected = len(seeds)
    if missing_arms:
        status = STATUS_MISSING_ARM
    elif not block_diffs:
        status = STATUS_NO_DATA
    elif missing_seeds or incomplete_blocks or identity_mismatches or unknown_identity_pairs:
        status = STATUS_PARTIAL
    else:
        status = STATUS_OK

    if identity_mismatches:
        warnings.append(f"{label}: {identity_mismatches} 个配对的身份在两臂间不一致，已跳过该配对。")
    if unknown_identity_pairs:
        warnings.append(f"{label}: {unknown_identity_pairs} 个配对身份未知，已跳过。")
    if not missing_arms:
        if missing_seeds:
            warnings.append(f"{label}: {len(missing_seeds)} 个种子块无任何有效配对（{missing_seeds[:8]}…）。")
        if incomplete_blocks:
            warnings.append(f"{label}: {len(incomplete_blocks)} 个种子块配对不完整（{incomplete_blocks[:8]}…）。")

    roles = {}
    for role in ROLES:
        acc = role_acc[role]
        pairs = acc["pairs"]
        roles[role] = {
            "pairs": pairs,
            "wins_a": float(acc["wins_a"]),
            "wins_b": float(acc["wins_b"]),
            "win_rate_a": (acc["wins_a"] / pairs) if pairs else None,
            "win_rate_b": (acc["wins_b"] / pairs) if pairs else None,
            "mean_difference": (float(np.mean(acc["diffs"])) if acc["diffs"] else None),
            "nominal_macro_weight": 0.25,
        }

    pooled_macro_a = identity_macro(rows_a)
    pooled_macro_b = identity_macro(rows_b)
    paired_macro_a = None
    paired_macro_b = None
    if total_pairs:
        sums_a = [roles[r]["win_rate_a"] for r in ROLES if roles[r]["pairs"]]
        sums_b = [roles[r]["win_rate_b"] for r in ROLES if roles[r]["pairs"]]
        if sums_a:
            paired_macro_a = float(sum(sums_a) / len(sums_a))
        if sums_b:
            paired_macro_b = float(sum(sums_b) / len(sums_b))

    return {
        "status": status,
        "arm_a": arm_a,
        "arm_b": arm_b,
        "seats": seats,
        "seeds_source": seeds_source,
        "coverage": {
            "seeds_expected": blocks_expected,
            "paired_blocks": len(block_diffs),
            "expected_pairs_per_block": expected_pairs_per_block,
            "total_pairs": total_pairs,
            "missing_blocks": missing_seeds,
            "incomplete_blocks": incomplete_blocks,
            "identity_mismatches": identity_mismatches,
            "unknown_identity_pairs": unknown_identity_pairs,
        },
        "missing_arms": missing_arms,
        "macro_a_pooled": pooled_macro_a["macro_win_rate"],
        "macro_b_pooled": pooled_macro_b["macro_win_rate"],
        "macro_a_pooled_detail": pooled_macro_a,
        "macro_b_pooled_detail": pooled_macro_b,
        "macro_a": paired_macro_a,
        "macro_b": paired_macro_b,
        "difference": float(np.mean(block_diffs)) if block_diffs else None,
        "seed_block_differences": [float(x) for x in block_diffs],
        "block_records": block_records,
        "roles": roles,
    }


def finalize_pair_evidence(pair, seats, bootstrap_seed):
    pair["bootstrap"] = bootstrap_ci(pair["seed_block_differences"], BOOTSTRAP_REPETITIONS, bootstrap_seed)
    pair["sign_test"] = sign_test(pair["seed_block_differences"])
    return pair


def judge(comparison_entry):
    """按契约 2.3 定义给出判定与措辞。"""
    index = comparison_entry["index"]
    ci = comparison_entry.get("bootstrap") or {}
    ci_low = ci.get("ci_low")
    ci_high = ci.get("ci_high")
    holm_p = (comparison_entry.get("holm") or {}).get("adjusted_p")
    mean_diff = comparison_entry.get("difference")
    paired_blocks = (comparison_entry.get("coverage") or {}).get("paired_blocks", 0)
    status = comparison_entry.get("status")
    notes = []

    if status == STATUS_MISSING_ARM:
        missing = comparison_entry.get("missing_arms") or []
        notes.append("缺臂: " + ", ".join(missing))
        return "no_evidence", "尚无充分证据（缺臂，无法比较）", notes, False
    if status == STATUS_NO_DATA or mean_diff is None or paired_blocks == 0:
        notes.append("无有效配对种子块")
        return "no_evidence", "尚无充分证据（无有效配对数据）", notes, False

    degenerate = paired_blocks < 2
    if degenerate:
        notes.append(f"仅有 {paired_blocks} 个种子块，Bootstrap 区间退化，判定从严记作无充分证据。")

    strong_positive = (
        not degenerate
        and ci_low is not None and ci_low > 0.0
        and holm_p is not None and holm_p < HOLM_ALPHA
    )
    strong_negative = (
        not degenerate
        and ci_high is not None and ci_high < 0.0
        and holm_p is not None and holm_p < HOLM_ALPHA
    )
    # 退化检查项按契约 2.3 的“实质退化”口径（CI 上界<0 且 Holm p<0.05）
    substantive_degradation = bool(
        strong_negative and index in DEGRADATION_INDICES
    )

    if strong_positive:
        verdict = "strong_positive"
        text = "有统计支持"
    elif strong_negative:
        verdict = "strong_negative"
        if index in DEGRADATION_INDICES:
            text = "实质退化（显著下降）"
            notes.append("契约 2.3：11–14 项 CI 上界<0 且 Holm p<0.05，记为实质退化。")
        else:
            text = "显著负向（与预声明方向相反）"
    elif mean_diff > 0.0:
        verdict = "mean_only"
        text = "均值较高（尚无充分证据）"
    else:
        verdict = "no_evidence"
        text = "尚无充分证据"

    if verdict not in ("strong_positive", "strong_negative") and not degenerate:
        if ci_low is not None and ci_high is not None and ci_low <= 0.0 <= ci_high:
            notes.append("95% CI 跨 0；按契约不得写成“策略相同”或“必然退化”。")
        if holm_p is not None and holm_p >= HOLM_ALPHA:
            notes.append(f"Holm 校正后 p={holm_p:.4f} ≥ 0.05。")
    return verdict, text, notes, substantive_degradation


# ---------------------------------------------------------------------------
# 主分析流程
# ---------------------------------------------------------------------------

def analyze(raw, results_path, args, warnings):
    plan = raw.get("plan") if isinstance(raw.get("plan"), dict) else None
    stage = raw.get("stage")
    rows, aliases_enabled, row_stats = normalize_rows(raw, warnings)
    index, legacy_index, arm_meta = build_index(rows)

    observed_seats = sorted({row["seats"] for row in rows})
    seats_list = list(SIZES)
    for seats in observed_seats:
        if seats not in seats_list:
            seats_list.append(seats)
            warnings.append(f"数据中出现契约未定义的 {seats} 人模式，单独列出。")
    if not rows:
        warnings.append("games 为空：所有比较均降级为“无数据”，输出仍完整生成。")

    # ---- 14 项预声明比较 -------------------------------------------------
    comparisons = []
    uniform_primary_arm = args.uniform_comparison_arm
    for (cid, seats, arm_a, arm_b, direction, purpose, offset) in COMPARISONS:
        resolved_a = uniform_primary_arm if arm_a == "__UNIFORM_ARM__" else arm_a
        contract_label = "v7_hard − uniform" if arm_a == "__UNIFORM_ARM__" else f"{arm_a} − {arm_b}"
        bootstrap_seed = BOOTSTRAP_BASE_SEED + seats + offset
        pair = compute_pair(
            index, resolved_a, arm_b, seats,
            plan_seeds(plan, stage, seats), warnings,
            label=f"比较#{cid}({seats}人 {resolved_a}−{arm_b})",
        )
        entry = {
            "index": cid,
            "contract_label": contract_label,
            "seats": seats,
            "arm_a": resolved_a,
            "arm_b": arm_b,
            "direction": direction,
            "purpose": purpose,
            "bootstrap_offset": offset,
            "bootstrap_seed": bootstrap_seed,
        }
        entry.update(pair)
        finalize_pair_evidence(entry, seats, bootstrap_seed)
        comparisons.append(entry)

    # 契约 2.3：显著性用单侧符号检验（对预声明方向）。第 11–14 项的判定用途是退化检查，
    # 且契约表格标注“>0（报告双侧）”，因此这 4 项的符号检验双侧 p 计入 Holm 族；
    # 第 1–10 项用对预声明方向（>0）的单侧 p。14 项仍共用一个 Holm 族。
    raw_p = {}
    family_test = {}
    for entry in comparisons:
        sign = entry["sign_test"] or {}
        if entry["index"] in DEGRADATION_INDICES:
            raw_p[entry["index"]] = float(sign.get("p_two_sided", 1.0))
            family_test[entry["index"]] = "two_sided"
        else:
            raw_p[entry["index"]] = float(sign.get("p_one_sided", 1.0))
            family_test[entry["index"]] = "one_sided"
    adjusted_p, holm_steps, ordered_ids = holm_adjust(raw_p)
    rank_by_id = {int(step["comparison_id"]): step["rank"] for step in holm_steps}
    for step in holm_steps:
        step["test_statistic"] = family_test[int(step["comparison_id"])]
    # 透明度用敏感性：全部 14 项都用单侧 p 的 Holm（不参与判定，仅解释族内 p 选择的影响）
    one_sided_p = {
        entry["index"]: float((entry["sign_test"] or {}).get("p_one_sided", 1.0))
        for entry in comparisons
    }
    adjusted_one_sided, steps_one_sided, _ = holm_adjust(one_sided_p)
    for entry in comparisons:
        if entry.get("sign_test"):
            entry["sign_test"]["p_used_in_holm"] = float(raw_p[entry["index"]])
            entry["sign_test"]["holm_test"] = family_test[entry["index"]]
        entry["holm"] = {
            "family": "predeclared_14",
            "family_size": COMPARISON_COUNT,
            "rank": rank_by_id[entry["index"]],
            "test_statistic": family_test[entry["index"]],
            "raw_p": float(raw_p[entry["index"]]),
            "adjusted_p": float(adjusted_p[entry["index"]]),
            "significant_at_0.05": bool(adjusted_p[entry["index"]] < HOLM_ALPHA),
        }
        verdict, text, notes, substantive = judge(entry)
        entry["judgment"] = verdict
        entry["judgment_text"] = text
        entry["judgment_notes"] = notes
        entry["substantive_degradation"] = bool(substantive)
        entry["review_direction"] = (
            "predeclared_positive" if entry["index"] not in DEGRADATION_INDICES else "degradation_check"
        )

    # ---- 宏观胜率 / 身份分项 --------------------------------------------
    identities = {}
    macro = {}
    for seats in seats_list:
        identities[str(seats)] = {}
        macro[str(seats)] = {}
        for arm_id in sorted(index.get(seats, {})):
            rows_by_position = index[seats][arm_id]
            detail = identity_macro(rows_by_position)
            macro[str(seats)][arm_id] = detail
            identities[str(seats)][arm_id] = {
                "games": detail["games"],
                "macro_win_rate": detail["macro_win_rate"],
                "identity_count": detail["identity_count"],
                "identities": detail["identity_stats"],
            }

    # ---- 三档梯度 --------------------------------------------------------
    comparison_by_index = {entry["index"]: entry for entry in comparisons}
    tiers = {"v7": {}, "v6": {}, "v2_hard": {}}
    tier_specs = {
        "v7": {"hard": "c_v7hard", "normal": "c_v7normal", "easy": "c_v7easy"},
        "v6": {"hard": "c_v6hard", "normal": "c_v6normal", "easy": "c_v6easy"},
        "v2_hard": {"hard": "c_v2hard"},
    }
    for tier_name, spec in tier_specs.items():
        for level, arm_id in spec.items():
            per_seats = {}
            for seats in seats_list:
                detail = macro.get(str(seats), {}).get(arm_id)
                if detail is None:
                    per_seats[str(seats)] = {
                        "status": STATUS_MISSING_ARM,
                        "arm_id": arm_id,
                        "macro_win_rate": None,
                        "games": 0,
                        "identity_stats": None,
                    }
                else:
                    per_seats[str(seats)] = {
                        "status": STATUS_OK,
                        "arm_id": arm_id,
                        "macro_win_rate": detail["macro_win_rate"],
                        "games": detail["games"],
                        "identity_count": detail["identity_count"],
                        "identity_stats": detail["identity_stats"],
                    }
            tiers[tier_name][level] = {"arm_id": arm_id, "seats": per_seats}

    # v6 三档相邻配对差（参照，不参与 14 项判定）
    v6_adjacent = {}
    for name, arm_a, arm_b, offset in (
        ("hard_minus_normal", "c_v6hard", "c_v6normal", 600),
        ("normal_minus_easy", "c_v6normal", "c_v6easy", 700),
    ):
        per_seats = {}
        for seats in SIZES:
            seed_value = BOOTSTRAP_BASE_SEED + seats + offset
            pair = compute_pair(
                index, arm_a, arm_b, seats, plan_seeds(plan, stage, seats), warnings,
                label=f"v6参照({seats}人 {arm_a}−{arm_b})",
            )
            finalize_pair_evidence(pair, seats, seed_value)
            pair["bootstrap_seed"] = seed_value
            pair["note"] = "v6 三档参照，不参与 14 项预声明判定。"
            per_seats[str(seats)] = pair
        v6_adjacent[name] = {"arm_a": arm_a, "arm_b": arm_b, "seats": per_seats}

    gradient_evaluable = all(
        comparison_by_index[i]["coverage"]["paired_blocks"] > 0 for i in GRADIENT_INDICES
    )
    gradient_passed = bool(
        gradient_evaluable and all(
            comparison_by_index[i]["judgment"] == "strong_positive" for i in GRADIENT_INDICES
        )
    )
    gradient = {
        "definition": "契约 2.3：第 7/8 项与第 9/10 项同时满足“有统计支持”（CI 下界>0 且 Holm p<0.05）。",
        "comparison_indices": list(GRADIENT_INDICES),
        "evaluable": bool(gradient_evaluable),
        "passed": gradient_passed,
        "per_comparison": {
            str(i): {
                "judgment": comparison_by_index[i]["judgment"],
                "difference": comparison_by_index[i]["difference"],
                "holm_p": comparison_by_index[i]["holm"]["adjusted_p"],
            }
            for i in GRADIENT_INDICES
        },
        "v6_reference_adjacent": v6_adjacent,
    }

    # ---- 敏感性参考（不计入 14 项族）------------------------------------
    supplementary = {}
    alt_uniform_arm = "c_v7hard" if uniform_primary_arm == "c_v7vsuni" else "c_v7vsuni"
    alt_per_seats = {}
    for seats in SIZES:
        seed_value = BOOTSTRAP_BASE_SEED + seats + 900
        pair = compute_pair(
            index, alt_uniform_arm, "c_uniform", seats, plan_seeds(plan, stage, seats), warnings,
            label=f"敏感性({seats}人 {alt_uniform_arm}−c_uniform)",
        )
        finalize_pair_evidence(pair, seats, seed_value)
        pair["bootstrap_seed"] = seed_value
        alt_per_seats[str(seats)] = pair
    supplementary["cross_pool_v7hard_vs_uniform"] = {
        "note": "跨对手池敏感性参考（v7_hard 在 v2_normal 池 vs uniform 在 uniform 池），"
                "不计入 14 项预声明家庭，也不做判定。",
        "arm_a": alt_uniform_arm,
        "arm_b": "c_uniform",
        "seats": alt_per_seats,
    }

    # ---- 决策耗时 --------------------------------------------------------
    decision_by_arm_seats = {}
    for seats in seats_list:
        decision_by_arm_seats[str(seats)] = {}
        for arm_id, rows_by_position in sorted(index.get(seats, {}).items()):
            rows_list = list(rows_by_position.values())
            decision_means = [row["decision_mean_us"] for row in rows_list
                              if row["decision_mean_us"] is not None]
            total_game = [row["total_game_us"] for row in rows_list
                          if row["total_game_us"] is not None]
            dec = descriptive(decision_means)
            total = descriptive(total_game)
            decision_by_arm_seats[str(seats)][arm_id] = {
                "games": len(rows_list),
                "games_with_decision_us": dec["count"],
                "decision_us_mean_of_means": dec["mean"],
                "decision_us_p50": dec["p50"],
                "decision_us_p95": dec["p95"],
                "decision_us_max": dec["max"],
                "total_game_us_count": total["count"],
                "total_game_us_sum": total["sum"],
                "total_game_us_mean": total["mean"],
                "total_game_us_p50": total["p50"],
                "total_game_us_p95": total["p95"],
                "total_game_us_max": total["max"],
            }

    decision_by_policy = {}
    for row in rows:
        policy = row["focal_policy"] or row["arm_id"]
        decision_by_policy.setdefault(policy, []).append(row)
    decision_by_policy_stats = {}
    for policy, rows_list in sorted(decision_by_policy.items()):
        dec = descriptive([r["decision_mean_us"] for r in rows_list if r["decision_mean_us"] is not None])
        total = descriptive([r["total_game_us"] for r in rows_list if r["total_game_us"] is not None])
        decision_by_policy_stats[policy] = {
            "games": len(rows_list),
            "decision_us_mean_of_means": dec["mean"],
            "decision_us_p50": dec["p50"],
            "decision_us_p95": dec["p95"],
            "decision_us_max": dec["max"],
            "total_game_us_sum": total["sum"],
            "total_game_us_mean": total["mean"],
            "total_game_us_p50": total["p50"],
            "total_game_us_p95": total["p95"],
            "total_game_us_max": total["max"],
            "note": "按焦点策略汇总（同一策略可能对应多个对手池臂），仅作耗时参考。",
        }

    # ---- 失败 / 非法决策 / 超时计数 ------------------------------------
    failures = [row for row in rows if not row["ok"]]
    failures_by_arm_seats = {}
    for row in failures:
        key = f"{row['seats']}|{row['arm_id']}"
        failures_by_arm_seats[key] = failures_by_arm_seats.get(key, 0) + 1
    illegal_sum = int(sum(row["illegal_inputs"] for row in rows))
    illegal_by_arm_seats = {}
    for row in rows:
        if row["illegal_inputs"]:
            key = f"{row['seats']}|{row['arm_id']}"
            illegal_by_arm_seats[key] = illegal_by_arm_seats.get(key, 0) + row["illegal_inputs"]
    timeouts = [row for row in rows if row["timeout"]]
    timeouts_by_arm_seats = {}
    for row in timeouts:
        key = f"{row['seats']}|{row['arm_id']}"
        timeouts_by_arm_seats[key] = timeouts_by_arm_seats.get(key, 0) + 1
    max_records = 100

    def _record(row):
        return {
            "arm_id": row["arm_id"],
            "seats": row["seats"],
            "seed": row["seed"],
            "focal_seat": row["focal_seat"],
            "focal_policy": row["focal_policy"],
            "opponent_policy": row["opponent_policy"],
            "ok": row["ok"],
            "timeout": row["timeout"],
            "illegal_inputs": row["illegal_inputs"],
        }

    failed_records = [_record(row) for row in failures[:max_records]]
    timeout_records = [_record(row) for row in timeouts[:max_records]]

    # ---- 数据完整性（期望任务集 vs 实际，用于“数据缺失/失败记录”章节）----
    plan_declared_arms = False
    plan_arms = list(ARM_SPECS)
    if isinstance(plan, dict) and isinstance(plan.get("arms"), list) and plan["arms"]:
        declared = []
        for arm in plan["arms"]:
            if isinstance(arm, dict) and arm.get("arm_id"):
                declared.append(str(arm["arm_id"]))
        if declared:
            plan_arms = declared
            plan_declared_arms = True
    if not plan_declared_arms and any(row["legacy_key"] is not None for row in rows):
        # 旧格式计划没有 arms 声明：期望任务集按实际观察到的臂计算，避免虚构缺失
        plan_arms = sorted(arm_meta)
    integrity_by_seats = {}
    for seats in seats_list:
        seeds = plan_seeds(plan, stage, seats)
        observed_seats_arms = index.get(seats, {})
        games_observed = sum(len(v) for v in observed_seats_arms.values())
        seeds_expected = len(seeds) if seeds else None
        games_expected = (len(plan_arms) * seats * seeds_expected) if seeds_expected else None
        integrity_by_seats[str(seats)] = {
            "arms_expected": len(plan_arms),
            "arms_with_data": len(observed_seats_arms),
            "seeds_expected": seeds_expected,
            "games_expected": games_expected,
            "games_observed": games_observed,
            "missing_expected_games": (games_expected - games_observed) if games_expected is not None else None,
            "arms_without_data": [arm for arm in plan_arms if arm not in observed_seats_arms],
        }
    missing_arm_comparisons = {str(e["index"]): e["missing_arms"] for e in comparisons if e["missing_arms"]}
    partial_comparisons = [
        {
            "index": e["index"],
            "seats": e["seats"],
            "blocks_missing": e["coverage"]["missing_blocks"],
            "blocks_incomplete": e["coverage"]["incomplete_blocks"],
            "identity_mismatches": e["coverage"]["identity_mismatches"],
            "unknown_identity_pairs": e["coverage"]["unknown_identity_pairs"],
        }
        for e in comparisons
        if e["status"] == STATUS_PARTIAL
    ]
    data_integrity = {
        "plan_arms_expected": plan_arms,
        "plan_arms_declared_in_plan": plan_declared_arms,
        "by_seats": integrity_by_seats,
        "missing_arm_comparisons": missing_arm_comparisons,
        "partial_comparisons": partial_comparisons,
        "blocks_missing_total": sum(len(e["coverage"]["missing_blocks"]) for e in comparisons),
        "blocks_incomplete_total": sum(len(e["coverage"]["incomplete_blocks"]) for e in comparisons),
        "identity_mismatches_total": sum(e["coverage"]["identity_mismatches"] for e in comparisons),
        "unknown_identity_pairs_total": sum(e["coverage"]["unknown_identity_pairs"] for e in comparisons),
        "rows_skipped": row_stats["rows_skipped"],
        "duplicates_dropped": row_stats["duplicate_rows_dropped"],
        "rows_missing_focal_win": row_stats["rows_missing_focal_win"],
        "identities_filled": row_stats["identities_filled"],
        "rows_unknown_identity": row_stats["rows_unknown_identity"],
    }

    # ---- 旧格式回归回放 ------------------------------------------------
    legacy_mode = any(row["legacy_key"] is not None for row in rows)
    legacy_regression = None
    if legacy_mode:
        legacy_regression = build_legacy_regression(
            rows, index, plan, stage, warnings,
            seats_list=seats_list,
        )

    # ---- 汇总 ------------------------------------------------------------
    analysis = {
        "schema": ANALYSIS_SCHEMA,
        "generated_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "source": {
            "path": str(results_path),
            "sha256": hashlib.sha256(results_path.read_bytes()).hexdigest(),
            "results_schema": raw.get("schema"),
            "stage": stage,
            "plan_present": plan is not None,
            "plan_sha256": raw.get("plan_sha256"),
            "mode": "legacy_replay" if legacy_mode else "r7",
            "legacy_arm_alias_applied": bool(legacy_mode and aliases_enabled),
        },
        "config": {
            "seats": seats_list,
            "roles": list(ROLES),
            "bootstrap_repetitions": BOOTSTRAP_REPETITIONS,
            "bootstrap_base_seed": BOOTSTRAP_BASE_SEED,
            "bootstrap_seed_rule": "20261019 + seats + 比较项固定偏移（偏移见 comparisons[*].bootstrap_offset）",
            "confidence_level": CONFIDENCE_LEVEL,
            "sign_test": "单侧符号检验, 差>1e-9 记为 +, p=P(X>=pos), X~Binomial(pos+neg,0.5)",
            "holm_family": "predeclared_14（全部 14 项一个族）",
            "holm_family_p_rule": (
                "第 1–10 项用对预声明方向（>0）的单侧符号检验 p；"
                "第 11–14 项按契约表格标注的“报告双侧”使用双侧 p（否则“显著退化”不可达）。"
                "14 项共用一个 Holm 族；analysis.json 同时给出全部用单侧 p 的敏感性 Holm。"
            ),
            "uniform_comparison_arm": uniform_primary_arm,
            "uniform_comparison_note": (
                "契约 2.3 第 5/6 项写作 `v7_hard − uniform`；主分析按同一对手池配对口径使用 "
                f"{uniform_primary_arm} 对比 c_uniform；另一臂组合作为敏感性参考列出。"
            ),
        },
        "totals": {
            "games": len(rows),
            "rows_skipped": row_stats["rows_skipped"],
            "duplicates_dropped": row_stats["duplicate_rows_dropped"],
            "games_ok": len(rows) - len(failures),
            "failures": len(failures),
            "timeouts": len(timeouts),
            "illegal_inputs": illegal_sum,
            "failures_by_arm_seats": failures_by_arm_seats,
            "timeouts_by_arm_seats": timeouts_by_arm_seats,
            "illegal_inputs_by_arm_seats": illegal_by_arm_seats,
            "failed_game_records": failed_records,
            "failed_game_records_truncated": len(failures) > max_records,
            "timeout_records": timeout_records,
            "timeout_records_truncated": len(timeouts) > max_records,
            "arms_observed": sorted(arm_meta),
            "arms_expected_by_contract": list(ARM_SPECS),
        },
        "arm_specs": {
            arm_id: {
                "focal_policy": spec[0],
                "opponent_policy": spec[1],
                "purpose": spec[2],
                "observed": arm_id in arm_meta,
                "observed_focal_policy": (arm_meta.get(arm_id) or {}).get("focal_policy"),
                "observed_opponent_policy": (arm_meta.get(arm_id) or {}).get("opponent_policy"),
            }
            for arm_id, spec in ARM_SPECS.items()
        },
        "identities": identities,
        "macro": macro,
        "data_integrity": data_integrity,
        "comparisons": comparisons,
        "holm": {
            "family": "predeclared_14",
            "family_size": COMPARISON_COUNT,
            "alpha": HOLM_ALPHA,
            "method": "Holm step-down（按原始 p 升序，逐步取 (m-rank)*p 的累计最大值）",
            "p_rule": (
                "第 1–10 项：单侧符号检验 p（对预声明方向 >0）；"
                "第 11–14 项：双侧符号检验 p（契约标注“报告双侧”，用于退化检查）。"
            ),
            "steps": holm_steps,
            "ordered_comparison_ids": [int(x) for x in ordered_ids],
            "rejected_at_0.05": [int(cid) for cid, p in adjusted_p.items() if p < HOLM_ALPHA],
            "sensitivity_all_one_sided": {
                "note": "敏感性参考：若 14 项全部用单侧 p 做 Holm（该口径下“显著退化”不可达），"
                        "仅用于说明族内 p 选择的影响，不参与判定。",
                "family_size": COMPARISON_COUNT,
                "steps": steps_one_sided,
                "adjusted_p_by_id": {str(int(k)): float(v) for k, v in adjusted_one_sided.items()},
                "rejected_at_0.05": [int(cid) for cid, p in adjusted_one_sided.items() if p < HOLM_ALPHA],
            },
        },
        "tiers": tiers,
        "gradient": gradient,
        "decision_time": {
            "by_arm_seats": decision_by_arm_seats,
            "by_policy": decision_by_policy_stats,
            "definition": "对每局 decision_us.mean 跨局汇总（均值/p50/p95/max）；total_game_us 跨局汇总。",
        },
        "supplementary": supplementary,
        "legacy_regression": legacy_regression,
        "warnings": warnings,
    }
    return analysis


def build_legacy_regression(rows, index, plan, stage, warnings, seats_list):
    """旧格式数据回放：复算上一轮 comp_a/comp_b 口径的 4 组（×2 人数）指标。

    使用旧计划的 bootstrap seed 与旧偏移，便于与上一轮已验收的独立实现逐位对齐；
    同时给出 R7 seed 下的 CI 作为对照，解释“bootstrap seed 不同导致 CI 略有差异”。
    """
    legacy_seed_base = LEGACY_BOOTSTRAP_FALLBACK_SEED
    if isinstance(plan, dict):
        analysis_cfg = plan.get("analysis")
        if isinstance(analysis_cfg, dict) and isinstance(analysis_cfg.get("bootstrap_seed"), int):
            legacy_seed_base = int(analysis_cfg["bootstrap_seed"])
        else:
            warnings.append(f"旧计划缺少 analysis.bootstrap_seed，回放使用默认 {LEGACY_BOOTSTRAP_FALLBACK_SEED}。")
    legacy_index = {}
    for row in rows:
        if row["legacy_key"] is None:
            continue
        legacy_index.setdefault(row["seats"], {}).setdefault(row["legacy_key"], {})[
            (row["seed"], row["focal_seat"])
        ] = row

    metrics = {}
    for name, triple_a, triple_b, legacy_offset in LEGACY_PAIR_SPECS:
        for seats in seats_list:
            rows_a = legacy_index.get(seats, {}).get(triple_a, {})
            rows_b = legacy_index.get(seats, {}).get(triple_b, {})
            label = f"{seats}_{name}"
            if not rows_a or not rows_b:
                metrics[label] = {
                    "seats": seats,
                    "comparison": name,
                    "status": STATUS_MISSING_ARM,
                    "missing_arms": [str(t) for t, rr in ((triple_a, rows_a), (triple_b, rows_b)) if not rr],
                }
                continue
            seeds = plan_seeds(plan, stage, seats)
            if seeds is None:
                seeds = sorted({key[0] for key in rows_a} | {key[0] for key in rows_b})
                warnings.append(f"旧格式回放 {label}: 计划缺少种子块，改用数据中出现的种子。")
            role_acc = {role: {"pairs": 0, "wins_a": 0.0, "wins_b": 0.0} for role in ROLES}
            blocks = []
            missing_blocks = []
            mismatches = 0
            for seed in seeds:
                per_role = {role: [] for role in ROLES}
                for focal in range(1, seats + 1):
                    row_a = rows_a.get((seed, focal))
                    row_b = rows_b.get((seed, focal))
                    if row_a is None or row_b is None:
                        continue
                    identity_a = row_a["focal_identity"]
                    identity_b = row_b["focal_identity"]
                    if identity_a and identity_b and identity_a != identity_b:
                        mismatches += 1
                        continue
                    identity = identity_a or identity_b
                    if identity not in ROLES:
                        continue
                    per_role[identity].append(row_a["focal_win"] - row_b["focal_win"])
                    acc = role_acc[identity]
                    acc["pairs"] += 1
                    acc["wins_a"] += row_a["focal_win"]
                    acc["wins_b"] += row_b["focal_win"]
                role_means = [sum(v) / len(v) for v in per_role.values() if v]
                if not role_means:
                    missing_blocks.append(seed)
                    continue
                blocks.append(float(sum(role_means) / len(role_means)))
            roles = {}
            for role in ROLES:
                acc = role_acc[role]
                pairs = acc["pairs"]
                roles[role] = {
                    "pairs": pairs,
                    "wins_a": float(acc["wins_a"]),
                    "wins_b": float(acc["wins_b"]),
                    "rate_a": (acc["wins_a"] / pairs) if pairs else None,
                    "rate_b": (acc["wins_b"] / pairs) if pairs else None,
                }
            macro_a_detail = identity_macro(rows_a)
            macro_b_detail = identity_macro(rows_b)
            old_seed = legacy_seed_base + seats + legacy_offset
            r7_seed = BOOTSTRAP_BASE_SEED + seats + legacy_offset
            metrics[label] = {
                "seats": seats,
                "comparison": name,
                "status": STATUS_OK if blocks and not missing_blocks else (STATUS_NO_DATA if not blocks else STATUS_PARTIAL),
                "arm_a": list(triple_a),
                "arm_b": list(triple_b),
                "seeds": len(seeds),
                "paired_blocks": len(blocks),
                "missing_blocks": missing_blocks,
                "identity_mismatches": mismatches,
                "macro_a": macro_a_detail["macro_win_rate"],
                "macro_b": macro_b_detail["macro_win_rate"],
                "macro_a_detail": macro_a_detail,
                "macro_b_detail": macro_b_detail,
                "difference": float(np.mean(blocks)) if blocks else None,
                "bootstrap_95_ci": _legacy_ci(blocks, old_seed),
                "bootstrap_95_ci_r7_seed": _legacy_ci(blocks, r7_seed),
                "bootstrap": {
                    "legacy_replay_seed": old_seed,
                    "r7_rule_seed": r7_seed,
                    "repetitions": BOOTSTRAP_REPETITIONS,
                    "note": "旧格式回放沿用上一轮计划 bootstrap seed 与偏移以逐位对齐独立实现；"
                            "r7_rule_seed 为按本轮规则重算的对照区间。",
                },
                "sign_test": sign_test(blocks),
                "sign_positive": sign_test(blocks)["positive"],
                "sign_negative": sign_test(blocks)["negative"],
                "sign_ties": sign_test(blocks)["ties"],
                "sign_p_one_sided": sign_test(blocks)["p_one_sided"],
                "sign_p_two_sided": sign_test(blocks)["p_two_sided"],
                "seed_block_differences": blocks,
                "roles": roles,
            }
    # 旧口径 Holm（8 项一族）—— 仅用于回归比对，不参与本轮 14 项族
    old_p = {k: v["sign_test"]["p_one_sided"] for k, v in metrics.items() if v.get("sign_test")}
    if old_p:
        adjusted, steps, _ = holm_adjust(old_p)
        for key, value in adjusted.items():
            metrics[key]["holm_p_legacy_family_8"] = float(value)
        steps_out = steps
    else:
        steps_out = []
    return {
        "note": "旧格式（无 arm_id）回放：复算上一轮 comp_a/comp_b/comp_c 口径，用于与已验收独立实现回归校验。"
                "本节的 Holm 族为旧口径 8 项，不参与本轮 14 项预声明判定。",
        "legacy_bootstrap_seed_base": legacy_seed_base,
        "r7_bootstrap_seed_base": BOOTSTRAP_BASE_SEED,
        "metrics": metrics,
        "holm_legacy_family_8": {"family_size": len(old_p), "steps": steps_out},
    }


def _legacy_ci(blocks, seed):
    info = bootstrap_ci(blocks, BOOTSTRAP_REPETITIONS, seed)
    if info is None:
        return None
    return [info["ci_low"], info["ci_high"]]


# ---------------------------------------------------------------------------
# 报告生成
# ---------------------------------------------------------------------------

def _pp(value, digits=2):
    if value is None:
        return "—"
    return f"{value * 100.0:+.{digits}f} pp"


def _rate(value, digits=2):
    if value is None:
        return "—"
    return f"{value * 100.0:.{digits}f}%"


def _ci_text(ci):
    if not ci:
        return "—"
    return f"[{ci['ci_low'] * 100.0:+.2f}, {ci['ci_high'] * 100.0:+.2f}] pp"


def _cell(value):
    return "—" if value is None else value


def generate_report(analysis):
    src = analysis["source"]
    totals = analysis["totals"]
    lines = []
    lines.append("# DeepSeek R7 策略优化轮 — 配对实验统计分析报告")
    lines.append("")
    lines.append("## 0. 数据与口径")
    lines.append("")
    lines.append(f"- 数据源: `{src['path']}`")
    lines.append(f"- 结果 sha256: `{src['sha256']}`")
    lines.append(f"- 结果 schema: `{src['results_schema']}`；阶段 stage: `{src['stage']}`；模式: `{src['mode']}`")
    lines.append(f"- 内嵌计划: {'存在' if src['plan_present'] else '缺失'}；plan_sha256: `{_cell(src['plan_sha256'])}`")
    lines.append(f"- 总对局数: {totals['games']}；ok 失败: {totals['failures']}；非法决策: {totals['illegal_inputs']}")
    lines.append(f"- 观察到的 arm: {', '.join(totals['arms_observed']) if totals['arms_observed'] else '（无）'}")
    lines.append("")
    lines.append("> **重要口径说明**：本报告是**固定对手池下的完全配对实验**（对手池为 `v2_normal`，"
                 "对随机比较为 `uniform`），同一 (seats, seed) 下各臂共享同一武将池洗牌与焦点席位。"
                 "**这不是混桌普遍胜率，不能外推到任意对局环境。**")
    lines.append("")
    lines.append("统计口径（契约 2.3）：配对指标为同一 (seats, seed, focal_seat) 下两臂 `focal_win` 之差；"
                 "种子块内按身份取均值后四身份等权平均得到块宏观差；"
                 f"均值差 = 块宏观差均值；95% CI 为按种子块有放回 Bootstrap {BOOTSTRAP_REPETITIONS} 次；"
                 "单侧符号检验（差 > 1e-9 记为 +）；14 项原始 p 一起做 Holm 校正。"
                 "第 1–10 项用对预声明方向的单侧 p 进入 Holm 族；第 11–14 项按契约标注的“报告双侧”"
                 "使用双侧 p（否则“显著退化”不可达），14 项仍为一个族。")
    lines.append("")

    # ---- 14 项比较 ----
    lines.append("## 1. 14 项预声明比较（Holm 校正覆盖全部 14 项）")
    lines.append("")
    lines.append("| # | 人数 | 契约比较 | 预声明方向 | 种子块 | 配对局数 | 宏观差 | 95% Bootstrap CI | 符号 +/-/= | 单侧 p | 双侧 p | 族内 p（检验） | Holm p | 判定 |")
    lines.append("| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |")
    for entry in analysis["comparisons"]:
        sign = entry.get("sign_test") or {}
        ci = entry.get("bootstrap")
        coverage = entry.get("coverage") or {}
        family_test = (entry.get("holm") or {}).get("test_statistic", "—")
        family_p = (entry.get("holm") or {}).get("raw_p")
        family_test_cn = {"one_sided": "单侧", "two_sided": "双侧"}.get(family_test, "—")
        lines.append(
            f"| {entry['index']} | {entry['seats']} | `{entry['contract_label']}` | {entry['direction']} "
            f"| {coverage.get('paired_blocks', 0)}/{coverage.get('seeds_expected', 0)} "
            f"| {coverage.get('total_pairs', 0)} "
            f"| {_pp(entry['difference'])} | {_ci_text(ci)} "
            f"| {sign.get('positive', 0)}/{sign.get('negative', 0)}/{sign.get('ties', 0)} "
            f"| {sign.get('p_one_sided', 1.0):.4g} | {sign.get('p_two_sided', 1.0):.4g} "
            f"| {family_p:.4g} ({family_test_cn}) "
            f"| {entry['holm']['adjusted_p']:.4g} | {entry['judgment_text']} |"
        )
    lines.append("")
    lines.append("列说明：**种子块** = 有效配对块数/计划种子块数（每块 = 该人数下全部焦点席位各 1 局/臂）；"
                 "**配对局数** = 该比较实际参与配对计算的 (seed, focal_seat) 对数。")
    lines.append("")
    lines.append("### 判定条件（契约 2.3，四种措辞严格区分）")
    lines.append("")
    lines.append("| 措辞 | 判定条件 | 本报告的判定字段 |")
    lines.append("| :--- | :--- | :--- |")
    lines.append("| **均值较高** | 只报告点估计，不作结论；点估计 > 0 但未达到“有统计支持” | `mean_only` |")
    lines.append("| **有统计支持** | 95% Bootstrap CI 下界 > 0 **且** Holm 校正后 p < 0.05 | `strong_positive` |")
    lines.append("| **尚无充分证据** | 区间跨 0 **或** Holm 校正后 p ≥ 0.05；不得写成“策略相同”或“必然退化” | `no_evidence` |")
    lines.append("| **实质退化** | 仅第 11–14 项：CI 上界 < 0 **且** Holm p < 0.05（或点估计 ≤ −5 pp 且显著） | `strong_negative` + `substantive_degradation=true` |")
    lines.append("")
    lines.append("补充：第 1–10 项族内检验用对预声明方向（>0）的单侧符号检验 p；第 11–14 项按契约“报告双侧”"
                 "用双侧 p 进族（否则“显著退化”不可达）；全单侧口径见 `analysis.json` 的 "
                 "`holm.sensitivity_all_one_sided`。缺臂或仅 1 个种子块时判定从严记作“尚无充分证据”。")
    lines.append("")
    lines.append(f"实际使用的第 5/6 项两臂组合：`{analysis['config']['uniform_comparison_arm']} − c_uniform`"
                 f"（{analysis['config']['uniform_comparison_note']}）")
    lines.append("")

    # ---- Holm 细节 ----
    lines.append("## 2. Holm 逐步校正细节")
    lines.append("")
    lines.append("| 步 | 比较 # | 族内检验 | 原始 p | 乘数 (14−rank) | 校正后 p |")
    lines.append("| :---: | :---: | :---: | :---: | :---: | :---: |")
    for step in analysis["holm"]["steps"]:
        test_cn = {"one_sided": "单侧", "two_sided": "双侧"}.get(step.get("test_statistic"), "—")
        lines.append(
            f"| {step['rank']} | {step['comparison_id']} | {test_cn} | {step['raw_p']:.6g} "
            f"| {step['multiplier']} | {step['cumulative_previous_max']:.6g} |"
        )
    lines.append("")

    # ---- 身份分项 ----
    lines.append("## 3. 四身份分项胜率与宏观胜率（按 arm）")
    lines.append("")
    lines.append("宏观胜率 = 四种身份胜率等权平均（缺失身份时对可用身份等权）。括号内为该身份样本数。")
    lines.append("")
    lines.append("| 人数 | arm | 主公 | 忠臣 | 反贼 | 内奸 | 宏观（等权） | 总局数 |")
    lines.append("| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: |")
    for seats in analysis["config"]["seats"]:
        table = analysis["identities"].get(str(seats), {})
        for arm_id, info in table.items():
            ident = info["identities"]
            cells = []
            for role in ROLES:
                stat = ident[role]
                if stat["games"]:
                    cells.append(f"{_rate(stat['win_rate'])} ({stat['games']})")
                else:
                    cells.append("— (0)")
            lines.append(
                f"| {seats} | `{arm_id}` | {cells[0]} | {cells[1]} | {cells[2]} | {cells[3]} "
                f"| {_rate(info['macro_win_rate'])} | {info['games']} |"
            )
    lines.append("")

    # ---- 四身份分项配对差（v7 − 对照）----
    lines.append("## 4. 四身份分项配对差（A − B，按身份）与配对数")
    lines.append("")
    lines.append("下表为每个比较在四个身份上的配对差（A − B，单位 pp）与配对局数 n；"
                 "宏观差（第 1 节）是这四列在种子块内等权平均后的块均值，二者口径不同，不可混用。"
                 "缺臂或无配对时显示“—”。")
    lines.append("")
    for seats in SIZES:
        lines.append(f"### {seats} 人模式")
        lines.append("")
        lines.append("| # | 比较（A − B） | 配对局数 | 主公 | 忠臣 | 反贼 | 内奸 |")
        lines.append("| :---: | :--- | :---: | :---: | :---: | :---: | :---: |")
        for entry in analysis["comparisons"]:
            if entry["seats"] != seats:
                continue
            roles = entry.get("roles") or {}
            cells = []
            for role in ROLES:
                info = roles.get(role) or {}
                if info.get("pairs"):
                    cells.append(f"{_pp(info['mean_difference'])} (n={info['pairs']})")
                else:
                    cells.append("— (n=0)")
            pairs = entry["coverage"]["total_pairs"] if entry.get("coverage") else 0
            lines.append(
                f"| {entry['index']} | `{entry['arm_a']} − {entry['arm_b']}` | {pairs} "
                f"| {cells[0]} | {cells[1]} | {cells[2]} | {cells[3]} |"
            )
        lines.append("")
    lines.append("### 内奸（spy）专项说明")
    lines.append("")
    lines.append("- 5 人/8 人模式下，每个种子块只有 **1 个内奸焦点席位**；"
                 "即每个比较的内奸配对数 = 有效种子块数（validation 30 块 → 30 局内奸样本），"
                 "单身份分辨率约 1/30 ≈ 3.33 pp，读内奸分项差时必须注意这一点。")
    lines.append("- 上一轮 F6 验收数据中，8 人模式内奸对照组多个臂为 **0/20（0 胜）**，"
                 "因此本轮 8 人内奸分项属**重点观察项**：若对照臂内奸胜率仍为 0，"
                 "内奸配对差只反映焦点臂是否拿到内奸胜局，不能单独作为策略优劣结论；"
                 "本报告的所有判定仍以种子块宏观差为准，不以单身份差判定。")
    lines.append("- 内奸分项表（A/B 内奸胜率为该臂全部局的身份胜率，即 pooled 口径；"
                 "配对差为 A − B 的逐局均值）：")
    lines.append("")
    lines.append("| # | 人数 | 比较（A − B） | A 内奸胜率 | B 内奸胜率 | 内奸配对差 | 内奸配对数 |")
    lines.append("| :---: | :---: | :--- | :---: | :---: | :---: | :---: |")
    for entry in analysis["comparisons"]:
        roles = entry.get("roles") or {}
        spy = roles.get("spy") or {}
        detail_a = entry.get("macro_a_pooled_detail") or {}
        detail_b = entry.get("macro_b_pooled_detail") or {}
        spy_a = ((detail_a.get("identity_stats") or {}).get("spy") or {}).get("win_rate")
        spy_b = ((detail_b.get("identity_stats") or {}).get("spy") or {}).get("win_rate")
        lines.append(
            f"| {entry['index']} | {entry['seats']} | `{entry['arm_a']} − {entry['arm_b']}` "
            f"| {_rate(spy_a)} | {_rate(spy_b)} | {_pp(spy.get('mean_difference'))} "
            f"| {spy.get('pairs', 0)} |"
        )
    lines.append("")

    # ---- 三档梯度 ----
    lines.append("## 5. 三档梯度（v7 三档、相邻配对差即第 7–10 项）")
    lines.append("")
    lines.append("| 档位 | arm | 5 人宏观胜率（局数） | 8 人宏观胜率（局数） |")
    lines.append("| :--- | :--- | :---: | :---: |")
    for tier_name, label in (("v7", "v7 三档"), ("v6", "v6 三档（参照）"), ("v2_hard", "v2 困难（参照）")):
        for level, data in analysis["tiers"][tier_name].items():
            cells = []
            for seats in SIZES:
                cell = data["seats"].get(str(seats))
                if cell is None or cell["macro_win_rate"] is None:
                    cells.append("—")
                else:
                    cells.append(f"{_rate(cell['macro_win_rate'])} ({cell['games']})")
            lines.append(f"| {label} / {level} | `{data['arm_id']}` | {cells[0]} | {cells[1]} |")
    lines.append("")
    lines.append("相邻档位配对差（第 7–10 项，直接复用第 1 节结果）：")
    lines.append("")
    lines.append("| # | 人数 | 比较 | 宏观差 | 95% CI | 符号 +/-/= | Holm p | 判定 |")
    lines.append("| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :--- |")
    comparison_by_index = {entry["index"]: entry for entry in analysis["comparisons"]}
    for index in GRADIENT_INDICES:
        entry = comparison_by_index[index]
        sign = entry["sign_test"]
        lines.append(
            f"| {index} | {entry['seats']} | `{entry['arm_a']} − {entry['arm_b']}` "
            f"| {_pp(entry['difference'])} | {_ci_text(entry['bootstrap'])} "
            f"| {sign['positive']}/{sign['negative']}/{sign['ties']} "
            f"| {entry['holm']['adjusted_p']:.4g} | {entry['judgment_text']} |"
        )
    lines.append("")
    gradient = analysis["gradient"]
    lines.append(f"**v7 三档梯度是否达标：{'是' if gradient['passed'] else '否'}**"
                 f"（可评估: {'是' if gradient['evaluable'] else '否'}；"
                 f"{gradient['definition']}）")
    lines.append("")
    lines.append("v6 三档相邻配对差（参照，不参与本轮判定）：")
    lines.append("")
    lines.append("| 相邻对 | 人数 | 宏观差 | 95% CI | 符号 +/-/= | 单侧 p |")
    lines.append("| :--- | :---: | :---: | :---: | :---: | :---: |")
    for name, data in analysis["gradient"]["v6_reference_adjacent"].items():
        for seats in SIZES:
            pair = data["seats"][str(seats)]
            if pair.get("status") == STATUS_MISSING_ARM:
                lines.append(f"| `{data['arm_a']} − {data['arm_b']}` | {seats} | — | — | — | — |")
                continue
            sign = pair["sign_test"]
            lines.append(
                f"| `{data['arm_a']} − {data['arm_b']}` | {seats} | {_pp(pair['difference'])} "
                f"| {_ci_text(pair['bootstrap'])} | {sign['positive']}/{sign['negative']}/{sign['ties']} "
                f"| {sign['p_one_sided']:.4g} |"
            )
    lines.append("")

    # ---- 退化检查 ----
    lines.append("## 6. 退化检查（第 11–14 项）")
    lines.append("")
    lines.append("| # | 人数 | 比较 | 宏观差 | 95% CI | Holm p | 是否实质退化 | 判定 |")
    lines.append("| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :--- |")
    any_degradation = False
    for index in DEGRADATION_INDICES:
        entry = comparison_by_index[index]
        if entry["substantive_degradation"]:
            any_degradation = True
        lines.append(
            f"| {index} | {entry['seats']} | `{entry['arm_a']} − {entry['arm_b']}` "
            f"| {_pp(entry['difference'])} | {_ci_text(entry['bootstrap'])} "
            f"| {entry['holm']['adjusted_p']:.4g} "
            f"| {'是（显著下降）' if entry['substantive_degradation'] else '否'} | {entry['judgment_text']} |"
        )
    lines.append("")
    lines.append("契约 2.3 判定：11–14 项中 CI 上界 < 0 且 Holm p < 0.05 记为**实质退化**；"
                 "未满足时只能写**尚无充分证据**，不得写成“策略相同”或“必然退化”。"
                 "第 11–14 项的族内检验按契约“报告双侧”使用双侧符号检验 p，因此“显著退化”可判定。")
    lines.append(f"结论：第 11–14 项中{'存在' if any_degradation else '未发现'}实质退化。")
    lines.append("")

    # ---- 决策耗时 ----
    lines.append("## 7. 决策耗时（`decision_us.mean` 跨局汇总）")
    lines.append("")
    lines.append("| arm | 人数 | 局数 | 每局 decision_us.mean 均值 (μs) | p50 | p95 | max | total_game_us 合计 (s) | 均值 (ms) |")
    lines.append("| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |")
    for seats in analysis["config"]["seats"]:
        for arm_id, stats in analysis["decision_time"]["by_arm_seats"].get(str(seats), {}).items():
            total_sum = stats["total_game_us_sum"]
            total_mean = stats["total_game_us_mean"]
            lines.append(
                f"| `{arm_id}` | {seats} | {stats['games']} "
                f"| {stats['decision_us_mean_of_means'] if stats['decision_us_mean_of_means'] is not None else '—'} "
                f"| {stats['decision_us_p50'] if stats['decision_us_p50'] is not None else '—'} "
                f"| {stats['decision_us_p95'] if stats['decision_us_p95'] is not None else '—'} "
                f"| {stats['decision_us_max'] if stats['decision_us_max'] is not None else '—'} "
                f"| {f'{total_sum / 1e6:.2f}' if total_sum is not None else '—'} "
                f"| {f'{total_mean / 1000.0:.2f}' if total_mean is not None else '—'} |"
            )
    lines.append("")

    # ---- 数据缺失 / 失败记录（模板化章节）----
    integrity = analysis.get("data_integrity") or {}
    lines.append("## 8. 数据缺失与失败记录")
    lines.append("")
    lines.append("> 本章节为固定模板：有缺失/失败时逐项列出，无缺失/失败时明确写“无”。"
                 "失败局按契约 2.4 保留并计入统计（不剔除、不补种子）。")
    lines.append("")
    lines.append("### 8.1 汇总计数")
    lines.append("")
    lines.append("| 项 | 数值 | 按 arm/人数 分解 |")
    lines.append("| :--- | :---: | :--- |")
    lines.append(f"| 纳入统计的总对局数 | {totals['games']} | — |")
    lines.append(f"| ok 失败局数（ok != true） | {totals['failures']} | {totals.get('failures_by_arm_seats') or '（无）'} |")
    lines.append(f"| 超时局数（结果中带 timeout=true 时单列） | {totals.get('timeouts', 0)} | {totals.get('timeouts_by_arm_seats') or '（无）'} |")
    lines.append(f"| 非法决策输入数 | {totals['illegal_inputs']} | {totals.get('illegal_inputs_by_arm_seats') or '（无）'} |")
    lines.append(f"| 被跳过的坏行（缺 seats/seed/focal_seat） | {totals['rows_skipped']} | — |")
    lines.append(f"| 重复行（同 arm/seed/focal_seat，保留首行） | {totals['duplicates_dropped']} | — |")
    lines.append(f"| 缺 focal_win 的行（按 0 计入） | {integrity.get('rows_missing_focal_win', 0)} | — |")
    lines.append(f"| focal_identity 回填行数 | {integrity.get('identities_filled', 0)} | — |")
    lines.append(f"| 身份未知行数 | {integrity.get('rows_unknown_identity', 0)} | — |")
    lines.append("")
    lines.append("### 8.2 期望任务集与实际覆盖（缺失臂/缺失局）")
    lines.append("")
    lines.append("| 人数 | 计划 arm 数 | 有数据的 arm 数 | 计划种子块 | 期望局数 | 实际局数 | 缺局数 | 无数据的 arm |")
    lines.append("| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |")
    for seats in analysis["config"]["seats"]:
        info = (integrity.get("by_seats") or {}).get(str(seats)) or {}
        expected = info.get("games_expected")
        observed = info.get("games_observed", 0)
        missing = info.get("missing_expected_games")
        no_data_arms = info.get("arms_without_data") or []
        lines.append(
            f"| {seats} | {info.get('arms_expected', '—')} | {info.get('arms_with_data', '—')} "
            f"| {_cell(info.get('seeds_expected'))} | {_cell(expected)} | {observed} "
            f"| {_cell(missing)} | {', '.join(f'`{a}`' for a in no_data_arms) if no_data_arms else '无'} |"
        )
    lines.append("")
    if not integrity.get("plan_arms_declared_in_plan", True):
        lines.append("注：内嵌计划未声明 arms 列表（旧格式计划），期望局数按实际观察到的臂计算。")
        lines.append("")
    missing_arm_comparisons = integrity.get("missing_arm_comparisons") or {}
    partial_comparisons = integrity.get("partial_comparisons") or []
    if missing_arm_comparisons:
        lines.append("缺臂比较（无法评估）：")
        lines.append("")
        lines.append("| # | 人数 | 缺失臂 |")
        lines.append("| :---: | :---: | :--- |")
        for index_str, arms in sorted(missing_arm_comparisons.items(), key=lambda kv: int(kv[0])):
            entry = next(e for e in analysis["comparisons"] if str(e["index"]) == index_str)
            lines.append(f"| {index_str} | {entry['seats']} | {', '.join(f'`{a}`' for a in arms)} |")
        lines.append("")
    else:
        lines.append("- 缺臂比较：无（14 项比较涉及的两臂均有数据）。")
        lines.append("")
    if partial_comparisons:
        lines.append("不完整比较（缺种子块 / 坏块 / 身份不一致）：")
        lines.append("")
        lines.append("| # | 人数 | 缺失种子块 | 不完整种子块 | 身份不一致配对数 | 身份未知配对数 |")
        lines.append("| :---: | :---: | :--- | :--- | :---: | :---: |")
        for item in partial_comparisons:
            lines.append(
                f"| {item['index']} | {item['seats']} "
                f"| {item['blocks_missing'] or '（无）'} "
                f"| {item['blocks_incomplete'] or '（无）'} "
                f"| {item['identity_mismatches']} | {item['unknown_identity_pairs']} |"
            )
        lines.append("")
    else:
        lines.append("- 不完整比较：无（所有比较的种子块与配对均完整）。")
        lines.append("")
    lines.append("### 8.3 失败局明细（最多列 100 条，按结果文件顺序）")
    lines.append("")
    failed_records = totals.get("failed_game_records") or []
    if failed_records:
        lines.append("| arm | 人数 | seed | focal_seat | 焦点策略 | 对手池 | timeout | 非法决策 |")
        lines.append("| :--- | :---: | :---: | :---: | :--- | :--- | :---: | :---: |")
        for record in failed_records:
            lines.append(
                f"| `{record['arm_id']}` | {record['seats']} | {record['seed']} "
                f"| {record['focal_seat']} | {_cell(record['focal_policy'])} "
                f"| {_cell(record['opponent_policy'])} "
                f"| {'是' if record['timeout'] else '否'} | {record['illegal_inputs']} |"
            )
        if totals.get("failed_game_records_truncated"):
            lines.append("")
            lines.append(f"> 失败局超过 100 条，仅列出前 100 条；完整记录见 `analysis.json` 的 "
                         f"`totals.failed_game_records`。")
    else:
        lines.append("无失败局。")
    lines.append("")
    lines.append("### 8.4 超时记录")
    lines.append("")
    timeout_records = totals.get("timeout_records") or []
    if timeout_records:
        lines.append("| arm | 人数 | seed | focal_seat | timeout | ok |")
        lines.append("| :--- | :---: | :---: | :---: | :---: | :---: |")
        for record in timeout_records:
            lines.append(
                f"| `{record['arm_id']}` | {record['seats']} | {record['seed']} "
                f"| {record['focal_seat']} | 是 | {'是' if record['ok'] else '否'} |"
            )
        if totals.get("timeout_records_truncated"):
            lines.append("")
            lines.append("> 超时记录超过 100 条，仅列出前 100 条；完整记录见 `analysis.json`。")
    else:
        lines.append("无超时标记局（merged `results.json` 未提供 per-game `timeout` 字段时，"
                     "分片级超时应在合并阶段单列，本工具不推断）。")
    lines.append("")
    lines.append("### 8.5 其它边界警告")
    lines.append("")
    if analysis["warnings"]:
        for item in analysis["warnings"]:
            lines.append(f"- {item}")
    else:
        lines.append("- 无边界警告。")
    lines.append("")

    # ---- 旧格式回归 ----
    legacy = analysis.get("legacy_regression")
    if legacy:
        lines.append("## 9. 旧格式数据回归复算（与上一轮已验收独立实现同口径校验）")
        lines.append("")
        lines.append(f"旧计划 bootstrap seed 基准: {legacy['legacy_bootstrap_seed_base']}；"
                 f"本轮规则基准: {legacy['r7_bootstrap_seed_base']}。")
        lines.append("")
        lines.append("| 指标 | 人数 | 配对块 | macro_a | macro_b | 差值 | 旧 seed 下 95% CI | R7 seed 下 95% CI | 符号 +/-/= | 单侧 p | 旧口径 Holm p (8 项) |")
        lines.append("| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |")
        for key, metric in legacy["metrics"].items():
            if metric.get("status") == STATUS_MISSING_ARM:
                lines.append(f"| `{key}` | {metric['seats']} | — | — | — | — | 缺臂: {metric['missing_arms']} | — | — | — | — |")
                continue
            sign = metric["sign_test"]
            old_ci = metric["bootstrap_95_ci"]
            r7_ci = metric["bootstrap_95_ci_r7_seed"]
            old_ci_text = f"[{old_ci[0] * 100:+.2f}, {old_ci[1] * 100:+.2f}]" if old_ci else "—"
            r7_ci_text = f"[{r7_ci[0] * 100:+.2f}, {r7_ci[1] * 100:+.2f}]" if r7_ci else "—"
            lines.append(
                f"| `{key}` | {metric['seats']} | {metric['paired_blocks']}/{metric['seeds']} "
                f"| {_rate(metric['macro_a'])} | {_rate(metric['macro_b'])} | {_pp(metric['difference'])} "
                f"| {old_ci_text} | {r7_ci_text} "
                f"| {sign['positive']}/{sign['negative']}/{sign['ties']} | {sign['p_one_sided']:.6g} "
                f"| {metric.get('holm_p_legacy_family_8', '—')} |"
            )
        lines.append("")
        lines.append("旧格式数据下 14 项预声明比较的臂可用性：")
        lines.append("")
        lines.append("| # | 人数 | 两个臂 | 缺失臂 | 状态 |")
        lines.append("| :---: | :---: | :--- | :--- | :--- |")
        for entry in analysis["comparisons"]:
            lines.append(
                f"| {entry['index']} | {entry['seats']} | `{entry['arm_a']} − {entry['arm_b']}` "
                f"| {', '.join(entry['missing_arms']) if entry['missing_arms'] else '无'} | {entry['status']} |"
            )
        lines.append("")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# 入口
# ---------------------------------------------------------------------------

def parse_args(argv=None):
    parser = argparse.ArgumentParser(
        description="DeepSeek R7 配对实验统计分析工具（契约 2.3 口径）",
    )
    parser.add_argument("results_json", type=Path, help="契约 3.2 的合并结果 results.json")
    parser.add_argument("output_dir", type=Path, help="输出 analysis.json 与 report.md 的目录")
    parser.add_argument(
        "--uniform-comparison-arm",
        choices=("c_v7vsuni", "c_v7hard"),
        default="c_v7vsuni",
        help="第 5/6 项（v7_hard − uniform）主分析使用的 v7 臂；默认 c_v7vsuni（同一 uniform 对手池）。",
    )
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    warnings = []
    try:
        raw = load_results(args.results_json, warnings)
        analysis = analyze(raw, args.results_json, args, warnings)
    except AnalysisError as exc:
        print(f"错误: {exc}", file=sys.stderr)
        return 2
    args.output_dir.mkdir(parents=True, exist_ok=True)
    analysis_json = args.output_dir / "analysis.json"
    report_md = args.output_dir / "report.md"
    analysis_json.write_text(
        json.dumps(analysis, ensure_ascii=False, indent=2, default=_json_default),
        encoding="utf-8",
    )
    report_md.write_text(generate_report(analysis), encoding="utf-8")
    print(f"analysis.json -> {analysis_json}")
    print(f"report.md     -> {report_md}")
    passed = sum(1 for e in analysis["comparisons"] if e["judgment"] == "strong_positive")
    failed = sum(1 for e in analysis["comparisons"] if e["judgment"] == "strong_negative")
    print(f"14 项比较: strong_positive={passed}, strong_negative={failed}, "
          f"gradient_passed={analysis['gradient']['passed']}")
    return 0


def _json_default(obj):
    if isinstance(obj, (np.integer,)):
        return int(obj)
    if isinstance(obj, (np.floating,)):
        return float(obj)
    if isinstance(obj, np.ndarray):
        return obj.tolist()
    raise TypeError(f"无法序列化的类型: {type(obj)!r}")


if __name__ == "__main__":
    sys.exit(main())
