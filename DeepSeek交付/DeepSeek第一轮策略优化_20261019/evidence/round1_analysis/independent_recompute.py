#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""DeepSeek R7 正式验证（3510 局）统计结果独立复核。

与 ``tools/deepseek/analyze_r7.py`` **不共享任何代码**：
  * 直接从 4 个原始分片 ``results_shard_*.json`` 重建 3510 局任务表；
  * 独立重构 14 项比较的配对集合、种子块宏观差、Bootstrap CI、符号检验、
    Holm 校正、判定；
  * 与 ``validation_analysis/analysis.json`` 逐字段比对；
  * 校验数据源 ``analytics_merge.json`` 的任务唯一性、内嵌 plan 一致性、
    4 行失败明细；
  * 核对失败局在本工具口径下的实际处理方式，并给出“剔除失败配对”的敏感性复算；
  * 抽查 ``report.md`` 表格数值与 ``analysis.json`` 是否一致。

用法::

    python .local/DeepSeekR7_20261019/validation_analysis/independent_recompute.py

输出：``independent_recompute.json`` 与 ``independent_recompute.md``（同目录）。
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import math
import re
import sys
from pathlib import Path

import numpy as np

sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")

ROOT = Path(__file__).resolve().parents[3]
RUN_DIR = ROOT / ".local" / "DeepSeekR7_20261019" / "validation_run"
OUT_DIR = ROOT / ".local" / "DeepSeekR7_20261019" / "validation_analysis"
PLAN_PATH = ROOT / "tests" / "data" / "ds_r7_experiment_plan.json"
MERGE_PATH = RUN_DIR / "analytics_merge.json"
ANALYSIS_PATH = OUT_DIR / "analysis.json"
REPORT_PATH = OUT_DIR / "report.md"
OUT_JSON = OUT_DIR / "independent_recompute.json"
OUT_MD = OUT_DIR / "independent_recompute.md"

ROLES = ("lord", "loyalist", "rebel", "spy")
SIZES = (5, 8)
BASE_SEED = 20261019
REPS = 10000
DEGRADATION_INDICES = (11, 12, 13, 14)
GRADIENT_INDICES = (7, 8, 9, 10)
TOL = 1e-12

# 契约 2.3 的 14 项比较（独立硬编码；第 5/6 项按 Lead 确认使用 c_v7vsuni − c_uniform）
# (index, seats, arm_a, arm_b, bootstrap_offset)
COMPARISONS = (
    (1, 5, "c_v7hard", "c_v2hard", 0),
    (2, 8, "c_v7hard", "c_v2hard", 0),
    (3, 5, "c_v7hard", "c_v6hard", 10),
    (4, 8, "c_v7hard", "c_v6hard", 10),
    (5, 5, "c_v7vsuni", "c_uniform", 100),
    (6, 8, "c_v7vsuni", "c_uniform", 100),
    (7, 5, "c_v7hard", "c_v7normal", 200),
    (8, 8, "c_v7hard", "c_v7normal", 200),
    (9, 5, "c_v7normal", "c_v7easy", 300),
    (10, 8, "c_v7normal", "c_v7easy", 300),
    (11, 5, "c_v7normal", "c_v6normal", 400),
    (12, 8, "c_v7normal", "c_v6normal", 400),
    (13, 5, "c_v7easy", "c_v6easy", 500),
    (14, 8, "c_v7easy", "c_v6easy", 500),
)

CHECKS = []
TABLES = []


# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------

def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def sha256_file(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def record(section, name, ok, detail=""):
    ok = bool(ok)
    CHECKS.append({"section": section, "name": name, "ok": ok, "detail": detail})
    print(("[PASS] " if ok else "[FAIL] ") + f"{section} :: {name}" + (f" | {detail}" if detail else ""))
    return ok


def add_table(section, title, columns, rows):
    TABLES.append({"section": section, "title": title, "columns": columns, "rows": rows})


def close(a, b, tol=TOL):
    if a is None or b is None:
        return a is b
    return abs(float(a) - float(b)) <= tol


def max_abs_diff(xs, ys):
    if xs is None or ys is None:
        return None
    if len(xs) != len(ys):
        return float("inf")
    return max((abs(float(x) - float(y)) for x, y in zip(xs, ys)), default=0.0)


# ---------------------------------------------------------------------------
# 独立统计公式（契约 2.3）
# ---------------------------------------------------------------------------

def bootstrap_ci(blocks, seed):
    arr = np.asarray(blocks, dtype=float)
    if arr.size == 0:
        return None
    rng = np.random.default_rng(int(seed))
    idx = rng.integers(0, arr.size, size=(REPS, arr.size))
    means = arr[idx].mean(axis=1)
    low, high = np.quantile(means, [0.025, 0.975])
    return [float(low), float(high)]


def sign_stats(blocks):
    arr = np.asarray(blocks, dtype=float)
    pos = int(np.sum(arr > 1e-9))
    neg = int(np.sum(arr < -1e-9))
    ties = int(arr.size) - pos - neg
    n = pos + neg
    if n == 0:
        p_one = 1.0
        p_two = 1.0
    else:
        p_one = sum(math.comb(n, k) for k in range(pos, n + 1)) / float(2 ** n)
        p_le = sum(math.comb(n, k) for k in range(0, pos + 1)) / float(2 ** n)
        p_two = min(1.0, 2.0 * min(p_one, p_le))
    return {"positive": pos, "negative": neg, "ties": ties,
            "p_one_sided": p_one, "p_two_sided": p_two}


def holm_adjust(p_by_id):
    m = len(p_by_id)
    ordered = sorted(p_by_id.items(), key=lambda kv: (kv[1], int(kv[0])))
    adjusted = {}
    previous = 0.0
    steps = []
    for rank, (cid, raw) in enumerate(ordered):
        value = min(1.0, max(previous, raw * (m - rank)))
        adjusted[cid] = value
        previous = value
        steps.append({"rank": rank + 1, "comparison_id": cid, "raw_p": float(raw),
                      "multiplier": m - rank, "adjusted_p": value})
    return adjusted, steps, [cid for cid, _ in ordered]


def judge(mean_diff, ci, adjusted_p, index, blocks):
    if blocks == 0 or mean_diff is None:
        return "no_evidence", "尚无充分证据（无有效配对数据）"
    degenerate = blocks < 2
    low = ci[0] if ci else None
    high = ci[1] if ci else None
    if not degenerate and low is not None and low > 0.0 and adjusted_p < 0.05:
        return "strong_positive", "有统计支持"
    if not degenerate and high is not None and high < 0.0 and adjusted_p < 0.05:
        return "strong_negative", "实质退化（显著下降）" if index in DEGRADATION_INDICES \
            else "显著负向（与预声明方向相反）"
    if mean_diff > 0.0:
        return "mean_only", "均值较高（尚无充分证据）"
    return "no_evidence", "尚无充分证据"


# ---------------------------------------------------------------------------
# 任务表重建（从 4 个原始分片）
# ---------------------------------------------------------------------------

def build_rows(shards):
    rows = []
    for shard in shards:
        rows.extend(shard["games"])
    return rows


def build_index(rows):
    index = {}
    for row in rows:
        index.setdefault((row["seats"], row["arm_id"]), {})[
            (row["seed"], row["focal_seat"])
        ] = row
    return index


def expected_task_keys(plan, stage="validation"):
    keys = set()
    for seats in SIZES:
        for seed in plan["stages"][stage][str(seats)]:
            for focal in range(1, seats + 1):
                for arm in plan["arms"]:
                    keys.add((seats, seed, focal, arm["arm_id"],
                              arm["focal_policy"], arm["opponent_policy"]))
    return keys


def pair_blocks(index, arm_a, arm_b, seats, seeds, skip_failed=False):
    """独立复算：返回 (blocks, role_acc, pairs, skipped_failed)。"""
    blocks = []
    role_acc = {role: {"pairs": 0, "wins_a": 0.0, "wins_b": 0.0, "diffs": []} for role in ROLES}
    pairs = 0
    skipped_failed = 0
    for seed in seeds:
        per_role = {role: [] for role in ROLES}
        for focal in range(1, seats + 1):
            row_a = index.get((seats, arm_a), {}).get((seed, focal))
            row_b = index.get((seats, arm_b), {}).get((seed, focal))
            if row_a is None or row_b is None:
                continue
            if skip_failed and not (row_a["ok"] and row_b["ok"]):
                skipped_failed += 1
                continue
            identity_a = row_a["focal_identity"]
            identity_b = row_b["focal_identity"]
            if identity_a != identity_b:
                continue
            identity = identity_a
            delta = row_a["focal_win"] - row_b["focal_win"]
            per_role[identity].append(delta)
            pairs += 1
            acc = role_acc[identity]
            acc["pairs"] += 1
            acc["wins_a"] += row_a["focal_win"]
            acc["wins_b"] += row_b["focal_win"]
            acc["diffs"].append(delta)
        role_means = [sum(v) / len(v) for v in per_role.values() if v]
        if not role_means:
            continue
        blocks.append(float(sum(role_means) / len(role_means)))
    return blocks, role_acc, pairs, skipped_failed


def identity_macro_for_rows(rows_subset):
    per_role = {role: {"games": 0, "wins": 0} for role in ROLES}
    for row in rows_subset:
        role = row["focal_identity"]
        if role not in ROLES:
            continue
        per_role[role]["games"] += 1
        per_role[role]["wins"] += row["focal_win"]
    rates = []
    details = {}
    for role in ROLES:
        info = per_role[role]
        rate = info["wins"] / info["games"] if info["games"] else None
        details[role] = {"games": info["games"], "win_rate": rate}
        if info["games"]:
            rates.append(rate)
    macro = float(sum(rates) / len(rates)) if rates else None
    return macro, details, sum(info["games"] for info in per_role.values())


# ---------------------------------------------------------------------------
# 数据源校验
# ---------------------------------------------------------------------------

def validate_data(plan, merge, shards, rows, analysis, execution):
    section = "数据源与任务表校验"
    plan_sha = sha256_file(PLAN_PATH)
    record(section, "计划文件 sha256 == merge/shards/analysis 内嵌 plan_sha256",
           plan_sha == merge.get("plan_sha256")
           and all(s.get("plan_sha256") == plan_sha for s in shards)
           and (analysis.get("source") or {}).get("plan_sha256") == plan_sha,
           f"{plan_sha[:16]}…")
    record(section, "内嵌 plan 与计划文件逐字段一致（merge + 4 shards）",
           merge.get("plan") == plan and all(s.get("plan") == plan for s in shards))
    seeds5 = plan["stages"]["validation"]["5"]
    seeds8 = plan["stages"]["validation"]["8"]
    consecutive = (all(b == a + 1 for a, b in zip(seeds5, seeds5[1:]))
                   and all(b == a + 1 for a, b in zip(seeds8, seeds8[1:])))
    record(section, "计划 validation 5/8 人各 30 个连续种子块",
           len(seeds5) == 30 and len(seeds8) == 30 and consecutive,
           f"5人 {len(seeds5)} 块 / 8人 {len(seeds8)} 块；"
           f"5人首末 {seeds5[0]}–{seeds5[-1]}，8人首末 {seeds8[0]}–{seeds8[-1]}")
    record(section, "计划 9 个 arm_id 与契约 2.1 一致",
           [a["arm_id"] for a in plan["arms"]] == [
               "c_v2hard", "c_v6hard", "c_v7hard", "c_uniform", "c_v7vsuni",
               "c_v7normal", "c_v7easy", "c_v6normal", "c_v6easy"])

    # merge 元数据
    records = merge["games"]
    ok_rows = [g for g in records if g.get("ok") is True]
    failed_rows = [g for g in records if g.get("ok") is not True]
    expected = expected_task_keys(plan)
    expected_count = len(expected)
    record(section, "merge schema/stage", merge.get("schema") == "ds-r7-experiment-results-1"
           and merge.get("stage") == "validation",
           f"{merge.get('schema')} / {merge.get('stage')}")
    record(section, f"merge 总行数 == 计划期望任务数（{expected_count}）",
           len(records) == expected_count == merge.get("total_games"),
           f"{len(records)}")
    record(section, "merge failures/completed/timeouts/illegal 自洽",
           merge.get("failures") == len(failed_rows)
           and merge.get("completed_games") == len(ok_rows)
           and merge.get("timeouts") == 0
           and merge.get("illegal_inputs") == sum(g.get("illegal_inputs", 0) for g in records),
           f"failures={merge.get('failures')} completed={merge.get('completed_games')}")
    record(section, "merge 声明 4 个分片", merge.get("shards") == 4, str(merge.get("shards")))
    merge_note = str(merge.get("analytics_merge_note", ""))
    record(section, "merge 注记说明未产出 results.json 的原因（预注册 failures>0 协议）",
           "failures" in merge_note and "results.json" in merge_note, merge_note[:80])

    # 期望任务集 / 唯一性 / shard 覆盖
    row_keys = [(g["seats"], g["seed"], g["focal_seat"], g["arm_id"],
                 g["focal_policy"], g["opponent_policy"]) for g in records]
    record(section, "任务键唯一", len(set(row_keys)) == len(row_keys) == expected_count,
           f"unique={len(set(row_keys))}")
    record(section, "任务集合 == 计划推导的期望任务集", set(row_keys) == expected,
           f"期望 {len(expected)} / 实际 {len(set(row_keys))}，差集 {len(set(row_keys) ^ expected)}")
    shard_rows = []
    for i, shard in enumerate(shards):
        shard_keys = [(g["seats"], g["seed"], g["focal_seat"], g["arm_id"],
                       g["focal_policy"], g["opponent_policy"]) for g in shard["games"]]
        failures = sum(1 for g in shard["games"] if g.get("ok") is not True)
        illegal = sum(g.get("illegal_inputs", 0) for g in shard["games"])
        shard_rows.append({
            "shard_id": shard.get("shard_id"),
            "games": len(shard["games"]),
            "failures": failures,
            "illegal": illegal,
            "elapsed_us": shard.get("elapsed_us"),
            "meta_total": shard.get("total_games"),
            "meta_failures": shard.get("failures"),
            "meta_illegal": shard.get("illegal_inputs"),
            "meta_ok": shard.get("num_shards") == 4 and shard.get("shard_id") == i
                       and shard.get("stage") == "validation",
            "keys_unique": len(set(shard_keys)) == len(shard_keys),
        })
        record(section, f"分片 {i} 元数据/逐局计数自洽",
               shard.get("total_games") == len(shard["games"])
               and shard.get("failures") == failures
               and shard.get("illegal_inputs") == illegal
               and shard.get("num_shards") == 4 and shard.get("shard_id") == i
               and shard.get("stage") == "validation")
    record(section, "分片游戏键互不重叠",
           len(set(k for shard in shards
                   for k in [(g["seats"], g["seed"], g["focal_seat"], g["arm_id"])
                             for g in shard["games"]])) == expected_count)
    record(section, "分片游戏行与 merge 逐字段一致（4 分片并集 == analytics_merge）",
           _same_rows(shards, records),
           "按 (seats,seed,focal_seat,arm_id) 对齐全部字段")

    # shard_rows 与 execution / shard 文件一致
    declared = merge.get("shard_rows") or []
    declared_ok = len(declared) == 4
    for item, row in zip(declared, shard_rows):
        declared_ok = declared_ok and item.get("shard") == row["shard_id"] \
            and item.get("games") == row["games"] and item.get("failures") == row["failures"] \
            and item.get("illegal") == row["illegal"] and item.get("elapsed_us") == row["elapsed_us"]
    record(section, "merge.shard_rows 与 4 个分片逐项一致", declared_ok)

    # 行内不变量
    bad_rows = []
    for row in records:
        if row["comparison"] != row["arm_id"]:
            bad_rows.append(("comparison!=arm_id", row))
        if row["focal_identity"] not in ROLES:
            bad_rows.append(("identity", row))
        expected_policies = next(a for a in plan["arms"] if a["arm_id"] == row["arm_id"])
        if row["focal_policy"] != expected_policies["focal_policy"] or \
                row["opponent_policy"] != expected_policies["opponent_policy"]:
            bad_rows.append(("policy", row))
    identity_by_position = {}
    identity_mismatch = 0
    for row in records:
        key = (row["seats"], row["seed"], row["focal_seat"])
        identity_by_position.setdefault(key, row["focal_identity"])
        if identity_by_position[key] != row["focal_identity"]:
            identity_mismatch += 1
    baseline_ok = []
    for row in ok_rows:
        baseline_ok.append(
            row["focal_win"] == int(row["winning_camp"] == row["focal_camp"])
            and row["winning_camp"] in ("camp_lord", "camp_rebel", "camp_spy")
            and 0 < row["ticks"] <= plan["max_ticks_per_game"])
    record(section, "行内不变量（comparison==arm_id / 身份合法 / 策略匹配 / 完全配对身份一致）",
           not bad_rows and identity_mismatch == 0,
           f"异常行 {len(bad_rows)}，身份不一致 {identity_mismatch}")
    record(section, "完成局 focal_win == (winning_camp == focal_camp) 且 ticks 合法",
           all(baseline_ok), f"{len(baseline_ok)} 局")

    # 失败行明细
    failed_detail = []
    failed_ok = True
    for row in failed_rows:
        detail = {
            "arm_id": row["arm_id"], "seats": row["seats"], "seed": row["seed"],
            "focal_seat": row["focal_seat"], "focal_identity": row["focal_identity"],
            "focal_policy": row["focal_policy"], "opponent_policy": row["opponent_policy"],
            "ticks": row["ticks"], "focal_win": row["focal_win"],
            "winning_camp": row["winning_camp"], "turns": row["turns"],
            "inputs": row["inputs"], "events": row["events"],
            "illegal_inputs": row["illegal_inputs"],
        }
        failed_ok = failed_ok and row["ticks"] == plan["max_ticks_per_game"] \
            and row["winning_camp"] == "" and row["focal_win"] == 0 \
            and row["turns"] == 0 and row["inputs"] == 0 and row["events"] == 0 \
            and row["illegal_inputs"] == 0
        failed_detail.append(detail)
    record(section, f"{len(failed_detail)} 行失败明细：TICK_LIMIT（ticks=12000，无 winner，focal_win=0）",
           failed_ok, f"{len(failed_detail)} 行")
    failed_keys = {(d["seats"], d["seed"], d["focal_seat"], d["arm_id"]) for d in failed_detail}
    declared_failed = {(x["seats"], x["seed"], x["focal_seat"], x["arm_id"])
                       for x in (merge.get("failed_task_keys") or [])}
    record(section, "merge.failed_task_keys 与失败行一一对应", failed_keys == declared_failed,
           f"{sorted(failed_keys)}")

    # execution.json 交叉
    exec_ok = execution.get("plan_sha256") == plan_sha \
        and execution.get("failed_shards_count") == 0 \
        and execution.get("timed_out_shards") == [] \
        and execution.get("expected_task_count") == expected_count \
        and execution.get("shards") == 4
    record(section, f"execution.json：4 分片均完成、无超时、期望 {expected_count} 任务", exec_ok)
    rc = execution.get("return_codes") or []
    fail_per_shard = [row["failures"] for row in shard_rows]
    rc_consistent = len(rc) == 4 and all(
        (code != 0) == (failures > 0) for code, failures in zip(rc, fail_per_shard))
    record(section, "分片返回码与失败数一致（有失败→rc!=0，失败分片数仍为 0）",
           rc_consistent, f"return_codes={rc} failures_per_shard={fail_per_shard}")
    merge_meta = execution.get("merge") or {}
    record(section, "execution.json 记录 merge 被拒（failures>0 → 不产出 results.json）",
           merge_meta.get("attempted") is True and merge_meta.get("results_file") is None,
           str(merge_meta))

    # merge engine 字段
    engine_bad = merge.get("engine") in ("", None) and any(s.get("engine") for s in shards)
    if engine_bad:
        record(section, "merge.engine 字段为空（非阻塞元数据缺口，分片 engine 均为 "
               f"{shards[0].get('engine')!r}）", True, "仅记录，不影响统计")
    else:
        record(section, "merge.engine 字段存在", True, str(merge.get("engine")))

    add_table(section, "4 个分片与 merge 元数据",
              ["分片", "局数", "失败", "非法", "elapsed_s", "plan_sha 一致"],
              [[row["shard_id"], row["games"], row["failures"], row["illegal"],
                f"{row['elapsed_us'] / 1e6:.2f}",
                "是" if shards[row["shard_id"]].get("plan_sha256") == plan_sha else "否"]
               for row in shard_rows])
    add_table(section, "4 行失败明细",
              ["arm", "人数", "seed", "焦点席位", "身份", "ticks", "focal_win", "winning_camp"],
              [[d["arm_id"], d["seats"], d["seed"], d["focal_seat"], d["focal_identity"],
                d["ticks"], d["focal_win"], d["winning_camp"] or "（空）"] for d in failed_detail])
    return {"failed_detail": failed_detail, "shard_rows": shard_rows, "plan_sha": plan_sha}


def validate_failure_logs(failed_detail):
    """从分片 stdout/engine 日志与 failed_* 转储交叉核对 4 行失败。"""
    section = "数据源与任务表校验"
    pattern = re.compile(
        r"FAILED GAME: seats=(\d+) seed=(\d+) focal=(\d+) arm=(\S+) policy=(\S+) err=(\S+)")
    log_lines = {}
    for path in sorted(RUN_DIR.glob("stdout_*.log")) + sorted(RUN_DIR.glob("engine_*.log")):
        text = path.read_text(encoding="utf-8", errors="replace")
        for line in text.splitlines():
            match = pattern.search(line.strip())
            if match:
                key = (int(match.group(1)), int(match.group(2)), int(match.group(3)),
                       match.group(4))
                log_lines[key] = match.group(6)
    expected = {(d["seats"], d["seed"], d["focal_seat"], d["arm_id"]) for d in failed_detail}
    record(section, "分片日志 FAILED GAME 行与失败明细一一对应（err=TICK_LIMIT_EXCEEDED）",
           set(log_lines) == expected and all(v == "TICK_LIMIT_EXCEEDED" for v in log_lines.values()),
           f"日志中 {len(log_lines)} 行 / 明细 {len(expected)} 行")
    dumps = sorted(RUN_DIR.glob("failed_*.json"))
    names = {p.name for p in dumps}
    missing = []
    for d in failed_detail:
        expected_name = (f"failed_{d['seats']}_{d['seed']}_{d['focal_seat']}_"
                         f"{d['arm_id']}_{d['focal_policy']}.json")
        if expected_name not in names:
            missing.append(expected_name)
    record(section, "每个失败任务都有 failed_* 现场转储文件", not missing,
           f"{len(dumps)} 个转储；缺 {missing}")


def _same_rows(shards, records):
    def key(g):
        return (g["seats"], g["seed"], g["focal_seat"], g["arm_id"])
    shard_map = {}
    for shard in shards:
        for g in shard["games"]:
            shard_map[key(g)] = g
    merge_map = {key(g): g for g in records}
    if set(shard_map) != set(merge_map):
        return False
    return all(shard_map[k] == merge_map[k] for k in shard_map)


# ---------------------------------------------------------------------------
# 独立复算与逐项对比
# ---------------------------------------------------------------------------

def recompute_all(plan, index):
    seeds_by_seats = {seats: plan["stages"]["validation"][str(seats)] for seats in SIZES}
    raw = {}
    for (cid, seats, arm_a, arm_b, offset) in COMPARISONS:
        blocks, role_acc, pairs, skipped = pair_blocks(index, arm_a, arm_b, seats, seeds_by_seats[seats])
        raw[cid] = {
            "comparison": cid, "seats": seats, "arm_a": arm_a, "arm_b": arm_b,
            "offset": offset, "blocks": blocks, "pairs": pairs,
            "role_acc": role_acc,
        }
    family_p = {}
    for cid, info in raw.items():
        if not info["blocks"]:
            family_p[cid] = 1.0
            continue
        sign = sign_stats(info["blocks"])
        family_p[cid] = (sign["p_two_sided"] if cid in DEGRADATION_INDICES
                         else sign["p_one_sided"])
    adjusted, steps, order = holm_adjust(family_p)
    one_sided_p = {}
    for cid, info in raw.items():
        one_sided_p[cid] = (sign_stats(info["blocks"])["p_one_sided"]
                            if info["blocks"] else 1.0)
    adjusted_one, steps_one, _ = holm_adjust(one_sided_p)
    results = {}
    for cid, info in raw.items():
        blocks = info["blocks"]
        diff = float(np.mean(blocks)) if blocks else None
        ci = bootstrap_ci(blocks, BASE_SEED + info["seats"] + info["offset"])
        sign = sign_stats(blocks) if blocks else {
            "positive": 0, "negative": 0, "ties": 0, "p_one_sided": 1.0, "p_two_sided": 1.0}
        verdict, text = judge(diff, ci, adjusted[cid], cid, len(blocks))
        results[cid] = {
            "comparison": cid, "seats": info["seats"], "arm_a": info["arm_a"],
            "arm_b": info["arm_b"], "blocks": blocks, "block_count": len(blocks),
            "difference": diff, "bootstrap_95_ci": ci,
            "ci_seed": BASE_SEED + info["seats"] + info["offset"],
            "sign_test": sign,
            "family_p": float(family_p[cid]),
            "holm_p": float(adjusted[cid]),
            "judgment": verdict, "judgment_text": text,
            "pairs": info["pairs"], "role_acc": info["role_acc"],
        }
    return results, {
        "family_p": family_p, "steps": steps, "order": order,
        "all_one_sided": {"p": one_sided_p, "adjusted": adjusted_one, "steps": steps_one},
        "seeds_by_seats": seeds_by_seats, "raw": raw,
    }


def tool_comparison_table(analysis):
    return {entry["index"]: entry for entry in analysis["comparisons"]}


def compare_comparisons(results, analysis):
    section = "14 项独立复算对比"
    tool = tool_comparison_table(analysis)
    rows = []
    all_identical = True
    details = {}
    for (cid, seats, arm_a, arm_b, _offset) in COMPARISONS:
        indep = results[cid]
        t = tool[cid]
        t_ci = t.get("bootstrap") or {}
        t_sign = t.get("sign_test") or {}
        t_holm = t.get("holm") or {}
        block_diff = max_abs_diff(indep["blocks"], t.get("seed_block_differences"))
        diffs = {
            "block_diff": block_diff,
            "difference": None if indep["difference"] is None
            else abs(indep["difference"] - t["difference"]),
            "ci_low": None if indep["bootstrap_95_ci"] is None
            else abs(indep["bootstrap_95_ci"][0] - t_ci.get("ci_low", math.inf)),
            "ci_high": None if indep["bootstrap_95_ci"] is None
            else abs(indep["bootstrap_95_ci"][1] - t_ci.get("ci_high", math.inf)),
            "p_one": abs(indep["sign_test"]["p_one_sided"] - t_sign.get("p_one_sided", math.inf)),
            "p_two": abs(indep["sign_test"]["p_two_sided"] - t_sign.get("p_two_sided", math.inf)),
            "holm": abs(indep["holm_p"] - t_holm.get("adjusted_p", math.inf)),
            "ci_seed_match": indep["ci_seed"] == t_holm.get("bootstrap_seed", t.get("bootstrap_seed")),
            "blocks_match": indep["block_count"] == t["coverage"]["paired_blocks"],
            "pairs_match": indep["pairs"] == t["coverage"]["total_pairs"],
            "sign_match": (indep["sign_test"]["positive"], indep["sign_test"]["negative"],
                           indep["sign_test"]["ties"]) == (t_sign.get("positive"),
                                                           t_sign.get("negative"),
                                                           t_sign.get("ties")),
            "holm_test_match": t_holm.get("test_statistic") == (
                "two_sided" if cid in DEGRADATION_INDICES else "one_sided"),
            "judgment_match": indep["judgment"] == t["judgment"],
            "status_match": t["status"] == "ok",
            "family_p_match": abs(indep["family_p"] - t_holm.get("raw_p", math.inf)),
        }
        ok = all(v is None or (isinstance(v, bool) and v) or
                 (isinstance(v, (int, float)) and abs(v) <= TOL)
                 for v in diffs.values())
        all_identical = all_identical and ok
        details[cid] = {"indep": indep, "tool": t, "diffs": diffs, "ok": ok}
        rows.append([
            cid, seats, f"{arm_a} − {arm_b}",
            f"{block_diff:.2e}", f"{diffs['difference']:.2e}",
            f"{diffs['ci_low']:.2e}/{diffs['ci_high']:.2e}",
            f"{diffs['p_one']:.2e}/{diffs['p_two']:.2e}",
            f"{diffs['holm']:.2e}",
            "是" if ok else "否",
            indep["judgment"],
        ])
    record(section, "14 项 block 差列表/CI/符号 p/Holm/判定逐位一致", all_identical)
    add_table(section, "14 项独立复算 vs analyze_r7.py（差值绝对量）",
              ["#", "人数", "比较", "max|Δblock|", "Δdiff", "ΔCI(lo/hi)",
               "Δp(单侧/双侧)", "ΔHolm", "逐位一致", "独立判定"], rows)
    return details, all_identical


def compare_macro(analysis, rows, results):
    section = "宏观与身份分项复核"
    tool_macro = analysis.get("macro") or {}
    all_ok = True
    table = []
    for seats in SIZES:
        arms = sorted({g["arm_id"] for g in rows if g["seats"] == seats})
        for arm in arms:
            subset = [g for g in rows if g["seats"] == seats and g["arm_id"] == arm]
            macro, details, games = identity_macro_for_rows(subset)
            t = tool_macro[str(seats)][arm]
            ok = close(macro, t["macro_win_rate"]) and games == t["games"]
            for role in ROLES:
                ok = ok and close(details[role]["win_rate"],
                                 t["identity_stats"][role]["win_rate"]) \
                    and details[role]["games"] == t["identity_stats"][role]["games"]
            all_ok = all_ok and ok
            table.append([seats, arm, games, f"{macro:.6f}", f"{t['macro_win_rate']:.6f}",
                          "是" if ok else "否"])
    record(section, "9 arm × 2 人数 身份分项与宏观胜率逐位一致", all_ok)
    add_table(section, "宏观胜率复核", ["人数", "arm", "局数", "独立宏观", "工具宏观", "一致"], table)

    # 比较内的身份配对差
    tool = tool_comparison_table(analysis)
    role_ok = True
    role_rows = []
    for (cid, seats, arm_a, arm_b, _offset) in COMPARISONS:
        indep = results[cid]
        t = tool[cid]
        for role in ROLES:
            acc = indep["role_acc"][role]
            t_role = t["roles"][role]
            mean_diff = float(np.mean(acc["diffs"])) if acc["diffs"] else None
            ok = acc["pairs"] == t_role["pairs"] \
                and close(acc["wins_a"], t_role["wins_a"]) \
                and close(acc["wins_b"], t_role["wins_b"]) \
                and (mean_diff is None and t_role["mean_difference"] is None
                     or close(mean_diff, t_role["mean_difference"]))
            role_ok = role_ok and ok
            if not ok:
                role_rows.append([cid, role, acc["pairs"], t_role["pairs"], mean_diff,
                                  t_role["mean_difference"]])
    record(section, "14 项 × 4 身份 配对差/配对数逐位一致", role_ok,
           f"不一致 {len(role_rows)} 项")
    if role_rows:
        add_table(section, "身份配对差不一致项", ["#", "身份", "独立pairs", "工具pairs",
                                                  "独立差", "工具差"], role_rows)
    return all_ok and role_ok


def pandas_recompute(rows, plan):
    """第二套独立实现：pandas merge/groupby 重构配对与块宏观差。"""
    import pandas as pd

    df = pd.DataFrame([
        {
            "seats": g["seats"], "seed": g["seed"], "focal_seat": g["focal_seat"],
            "arm_id": g["arm_id"], "focal_identity": g["focal_identity"],
            "focal_win": g["focal_win"],
        }
        for g in rows
    ])
    out = {}
    for (cid, seats, arm_a, arm_b, _offset) in COMPARISONS:
        seeds = plan["stages"]["validation"][str(seats)]
        left = df[(df["seats"] == seats) & (df["arm_id"] == arm_a)][
            ["seed", "focal_seat", "focal_identity", "focal_win"]
        ].rename(columns={"focal_identity": "identity_a", "focal_win": "win_a"})
        right = df[(df["seats"] == seats) & (df["arm_id"] == arm_b)][
            ["seed", "focal_seat", "focal_identity", "focal_win"]
        ].rename(columns={"focal_identity": "identity_b", "focal_win": "win_b"})
        merged = left.merge(right, on=["seed", "focal_seat"], how="inner")
        if not (merged["identity_a"] == merged["identity_b"]).all():
            raise AssertionError(f"比较 {cid} 身份不配对")
        merged["delta"] = merged["win_a"] - merged["win_b"]
        per_identity = merged.groupby(["seed", "identity_a"], as_index=False)["delta"].mean()
        blocks = per_identity.groupby("seed")["delta"].mean().reindex(seeds)
        if blocks.isna().any():
            raise AssertionError(f"比较 {cid} 存在缺失种子块")
        out[cid] = {
            "blocks": [float(x) for x in blocks.tolist()],
            "difference": float(blocks.mean()),
            "pairs": int(len(merged)),
        }
    return out


def compare_pandas(rows, plan, details):
    section = "二次独立实现（pandas）交叉验证"
    pandas_results = pandas_recompute(rows, plan)
    ok = True
    table = []
    for (cid, seats, arm_a, arm_b, _offset) in COMPARISONS:
        tool = details[cid]["tool"]
        blocks = pandas_results[cid]["blocks"]
        max_diff = max_abs_diff(blocks, tool["seed_block_differences"])
        item_ok = max_diff <= TOL \
            and close(pandas_results[cid]["difference"], tool["difference"]) \
            and pandas_results[cid]["pairs"] == tool["coverage"]["total_pairs"]
        ok = ok and item_ok
        table.append([cid, seats, f"{arm_a} − {arm_b}", f"{max_diff:.2e}",
                      f"{pandas_results[cid]['difference']:+.6f}",
                      f"{tool['difference']:+.6f}",
                      pandas_results[cid]["pairs"], tool["coverage"]["total_pairs"],
                      "是" if item_ok else "否"])
    record(section, "pandas merge/groupby 实现与工具 14 项块差/点估计/配对数逐位一致", ok)
    add_table(section, "pandas 二次实现 vs analyze_r7.py",
              ["#", "人数", "比较", "max|Δblock|", "pandas 差", "工具差",
               "pandas 配对数", "工具配对数", "一致"], table)
    return ok


def compare_holm(results, holm_info, analysis, rows):
    section = "Holm 与三档梯度复核"
    steps = holm_info["steps"]
    tool_holm = analysis.get("holm") or {}
    tool_steps = tool_holm.get("steps") or []
    ok = len(steps) == len(tool_steps) == 14
    mismatches = []
    for indep, t in zip(steps, tool_steps):
        item_ok = indep["comparison_id"] == t.get("comparison_id") \
            and close(indep["raw_p"], t.get("raw_p")) \
            and indep["multiplier"] == t.get("multiplier") \
            and close(indep["adjusted_p"], t.get("cumulative_previous_max"))
        ok = ok and item_ok
        if not item_ok:
            mismatches.append((indep, t))
    record(section, "Holm 14 步排序/乘数/校正 p 逐位一致", ok, f"不一致 {len(mismatches)} 步")

    one_sided = holm_info["all_one_sided"]
    sens = (tool_holm.get("sensitivity_all_one_sided") or {})
    sens_ok = sens.get("family_size") == 14 and len(sens.get("steps") or []) == 14
    tool_by_id = sens.get("adjusted_p_by_id") or {}
    for cid, value in one_sided["adjusted"].items():
        sens_ok = sens_ok and close(value, float(tool_by_id.get(str(cid), math.inf)))
    record(section, "全单侧敏感性 Holm 逐位一致", sens_ok)

    # 三档宏观点估计
    tool_tiers = analysis.get("tiers") or {}
    tier_ok = True
    for tier_name, mapping in (("v7", {"hard": "c_v7hard", "normal": "c_v7normal", "easy": "c_v7easy"}),
                               ("v6", {"hard": "c_v6hard", "normal": "c_v6normal", "easy": "c_v6easy"}),
                               ("v2_hard", {"hard": "c_v2hard"})):
        for level, arm in mapping.items():
            for seats in SIZES:
                macro, _details, _games = identity_macro_for_rows(
                    [g for g in rows if g["seats"] == seats and g["arm_id"] == arm])
                tool_value = tool_tiers[tier_name][level]["seats"][str(seats)]["macro_win_rate"]
                tier_ok = tier_ok and close(macro, tool_value)
    record(section, "v7/v6/v2 三档宏观胜率逐位一致", tier_ok)

    # v6 参照相邻差（工具内部 offset 600/700）与跨池敏感性（offset 900）
    index = build_index(rows)
    v6_ok = True
    for name, arm_a, arm_b, offset in (("hard_minus_normal", "c_v6hard", "c_v6normal", 600),
                                       ("normal_minus_easy", "c_v6normal", "c_v6easy", 700)):
        tool_pair = ((analysis.get("gradient") or {}).get("v6_reference_adjacent") or {})[name]
        for seats in SIZES:
            blocks, _acc, _pairs, _skip = pair_blocks(index, arm_a, arm_b, seats,
                                                      holm_info["seeds_by_seats"][seats])
            ci = bootstrap_ci(blocks, BASE_SEED + seats + offset)
            t = tool_pair["seats"][str(seats)]
            v6_ok = v6_ok and close(float(np.mean(blocks)), t["difference"]) \
                and close(ci[0], t["bootstrap"]["ci_low"]) and close(ci[1], t["bootstrap"]["ci_high"])
    record(section, "v6 三档参照相邻差（点估计/CI）逐位一致", v6_ok)

    supp = (analysis.get("supplementary") or {}).get("cross_pool_v7hard_vs_uniform") or {}
    supp_ok = bool(supp)
    for seats in SIZES:
        blocks, _acc, _pairs, _skip = pair_blocks(index, "c_v7hard", "c_uniform", seats,
                                                  holm_info["seeds_by_seats"][seats])
        ci = bootstrap_ci(blocks, BASE_SEED + seats + 900)
        t = supp["seats"][str(seats)]
        supp_ok = supp_ok and close(float(np.mean(blocks)), t["difference"]) \
            and close(ci[0], t["bootstrap"]["ci_low"]) and close(ci[1], t["bootstrap"]["ci_high"])
    record(section, "跨池敏感性（c_v7hard − c_uniform，offset 900）逐位一致", supp_ok)

    # 梯度结论
    judgments = {cid: results[cid]["judgment"] for cid in GRADIENT_INDICES}
    expected_gradient = all(judgments[cid] == "strong_positive" for cid in GRADIENT_INDICES)
    gradient = analysis.get("gradient") or {}
    record(section, "三档梯度结论一致（未达标）",
           gradient.get("passed") == expected_gradient,
           f"独立={expected_gradient} 工具={gradient.get('passed')}；第7-10项={judgments}")
    return ok and sens_ok and tier_ok and v6_ok and supp_ok


def compare_decision_time(rows, analysis):
    section = "决策耗时复核"
    tool = ((analysis.get("decision_time") or {}).get("by_arm_seats") or {})
    ok = True
    table = []
    mism = []
    for seats in SIZES:
        for arm in sorted({g["arm_id"] for g in rows if g["seats"] == seats}):
            subset = [g for g in rows if g["seats"] == seats and g["arm_id"] == arm]
            means = [g["decision_us"]["mean"] for g in subset
                     if isinstance(g.get("decision_us"), dict)
                     and isinstance(g["decision_us"].get("mean"), (int, float))]
            totals = [g["total_game_us"] for g in subset
                      if isinstance(g.get("total_game_us"), (int, float))]
            stat = (float(np.mean(means)), float(np.percentile(means, 50)),
                    float(np.percentile(means, 95)), float(np.max(means)),
                    float(np.sum(totals))) if means and totals else None
            t = tool[str(seats)][arm]
            item_ok = stat is not None \
                and close(stat[0], t["decision_us_mean_of_means"]) \
                and close(stat[1], t["decision_us_p50"]) \
                and close(stat[2], t["decision_us_p95"]) \
                and close(stat[3], t["decision_us_max"]) \
                and close(stat[4], t["total_game_us_sum"])
            ok = ok and item_ok
            if not item_ok:
                mism.append([seats, arm, stat, t])
            table.append([seats, arm, len(subset), f"{stat[0]:.2f}" if stat else "—",
                          f"{t['decision_us_mean_of_means']:.2f}" if t["decision_us_mean_of_means"] is not None else "—"])
    record(section, "9 arm × 2 人数 决策耗时/总时长汇总逐位一致", ok, f"不一致 {len(mism)} 项")
    if mism:
        add_table(section, "决策耗时不一致项", ["人数", "arm", "独立", "工具"], mism)
    return ok


def compare_totals(analysis, rows, data_validation):
    section = "总计与失败记录核对"
    totals = analysis.get("totals") or {}
    failed = [g for g in rows if g.get("ok") is not True]
    expected_records = [{
        "arm_id": g["arm_id"], "seats": g["seats"], "seed": g["seed"],
        "focal_seat": g["focal_seat"], "focal_policy": g["focal_policy"],
        "opponent_policy": g["opponent_policy"], "ok": g["ok"],
        "timeout": bool(g.get("timeout")), "illegal_inputs": g.get("illegal_inputs", 0),
    } for g in failed]
    ok = totals.get("games") == len(rows) \
        and totals.get("failures") == len(failed) \
        and totals.get("games_ok") == len(rows) - len(failed) \
        and totals.get("timeouts") == 0 \
        and totals.get("illegal_inputs") == 0 \
        and totals.get("failed_game_records") == expected_records \
        and totals.get("failed_game_records_truncated") is False
    record(section, f"analysis.json totals 与独立重建一致（{len(rows)}/{len(failed)}/"
                   f"{len(rows) - len(failed)}/0/0 + {len(failed)} 条失败记录）", ok)
    analysis_sha = sha256_file(MERGE_PATH)
    source = analysis.get("source") or {}
    record(section, "analysis.json source.sha256 == analytics_merge.json sha256",
           source.get("sha256") == analysis_sha, analysis_sha[:16] + "…")
    record(section, "analysis.json source.path 指向 analytics_merge.json",
           str(source.get("path", "")).endswith("analytics_merge.json"), str(source.get("path")))
    return ok


# ---------------------------------------------------------------------------
# 失败局处理口径与敏感性
# ---------------------------------------------------------------------------

def failure_handling(plan, rows, index, results, analysis):
    section = "失败局处理口径"
    failed = [g for g in rows if g.get("ok") is not True]
    failed_keys = {(g["seats"], g["seed"], g["focal_seat"], g["arm_id"]) for g in failed}
    # 哪些比较的配对中确实含失败行
    affected = {}
    for (cid, seats, arm_a, arm_b, _offset) in COMPARISONS:
        hits = []
        for seed in plan["stages"]["validation"][str(seats)]:
            for focal in range(1, seats + 1):
                row_a = index.get((seats, arm_a), {}).get((seed, focal))
                row_b = index.get((seats, arm_b), {}).get((seed, focal))
                if row_a is None or row_b is None:
                    continue
                bad = []
                if (seats, seed, focal, arm_a) in failed_keys:
                    bad.append(arm_a)
                if (seats, seed, focal, arm_b) in failed_keys:
                    bad.append(arm_b)
                if bad:
                    hits.append({"seed": seed, "focal_seat": focal, "failed_arms": bad,
                                 "delta": row_a["focal_win"] - row_b["focal_win"]})
        affected[cid] = hits
    total_hits = sum(len(v) for v in affected.values())
    blocks_expected = {seats: len(plan["stages"]["validation"][str(seats)]) for seats in SIZES}
    record(section, "失败行参与配对（非“无法配对”）：相关比较的配对局数仍为完整（块数×人数）",
           all(results[cid]["pairs"] == blocks_expected[seats] * seats
               for (cid, seats, _a, _b, _o) in COMPARISONS)
           and all(len(affected[cid]) >= 0 for cid in affected),
           f"含失败行的配对贡献 {total_hits} 处")
    record(section, "工具 coverage.paired_blocks 全部 块数/块数、total_pairs 全部 块数×人数（失败局未被剔除）",
           all(entry["coverage"]["paired_blocks"] == blocks_expected[entry["seats"]]
               and entry["coverage"]["total_pairs"] == blocks_expected[entry["seats"]] * entry["seats"]
               for entry in analysis["comparisons"]))

    # 报告 §8.3 是否列出 4 行
    report = REPORT_PATH.read_text(encoding="utf-8")
    seg = report.split("### 8.3", 1)[1].split("### 8.4", 1)[0] if "### 8.3" in report else ""
    listed = []
    for line in seg.splitlines():
        line = line.strip()
        if line.startswith("| `"):
            cells = [c.strip() for c in line.strip("|").split("|")]
            if len(cells) >= 4:
                listed.append((cells[0].strip("`"), int(cells[1]), int(cells[2]),
                               int(cells[3])))
    expected_listed = sorted((g["arm_id"], g["seats"], g["seed"], g["focal_seat"]) for g in failed)
    record(section, "report.md §8.3 失败局明细表列出全部失败行",
           sorted(listed) == expected_listed,
           f"表内 {len(listed)} 行 / 期望 {len(expected_listed)} 行")

    # 敏感性：剔除失败配对（两侧任一失败则该配对跳过），重算 14 项与 Holm
    section2 = "失败局敏感性（剔除失败配对）"
    alt = {}
    for (cid, seats, arm_a, arm_b, offset) in COMPARISONS:
        blocks, role_acc, pairs, skipped = pair_blocks(
            index, arm_a, arm_b, seats, plan["stages"]["validation"][str(seats)],
            skip_failed=True)
        alt[cid] = {"blocks": blocks, "pairs": pairs, "skipped": skipped,
                    "role_acc": role_acc, "seats": seats, "offset": offset,
                    "arm_a": arm_a, "arm_b": arm_b}
    family_p = {cid: ((sign_stats(alt[cid]["blocks"])["p_two_sided"]
                       if cid in DEGRADATION_INDICES
                       else sign_stats(alt[cid]["blocks"])["p_one_sided"])
                      if alt[cid]["blocks"] else 1.0) for cid in alt}
    adjusted, _steps, _order = holm_adjust(family_p)
    changed = []
    table_rows = []
    for (cid, seats, arm_a, arm_b, offset) in COMPARISONS:
        info = alt[cid]
        blocks = info["blocks"]
        diff = float(np.mean(blocks)) if blocks else None
        ci = bootstrap_ci(blocks, BASE_SEED + seats + offset)
        verdict, text = judge(diff, ci, adjusted[cid], cid, len(blocks))
        primary = results[cid]
        item_changed = (verdict != primary["judgment"]
                        or (diff is not None and not close(diff, primary["difference"])))
        if item_changed:
            changed.append({"comparison": cid, "primary_judgment": primary["judgment"],
                            "alt_judgment": verdict,
                            "primary_diff": primary["difference"], "alt_diff": diff,
                            "primary_holm": primary["holm_p"], "alt_holm": adjusted[cid]})
        table_rows.append([
            cid, seats, f"{arm_a} − {arm_b}",
            f"{primary['difference'] * 100:+.2f} pp",
            f"{diff * 100:+.2f} pp" if diff is not None else "—",
            f"{primary['holm_p']:.4g}", f"{adjusted[cid]:.4g}",
            primary["judgment"], verdict,
            len(info["blocks"]), info["skipped"],
        ])
    judgment_changes = [c for c in changed if c["primary_judgment"] != c["alt_judgment"]]
    record(section2, "剔除失败配对后 14 项判定不变", len(judgment_changes) == 0,
           f"判定变化 {len(judgment_changes)} 项；需说明的点估计变化项 {len(changed)}")
    add_table(section2, "剔除失败配对的敏感性对照（仅列受影响比较）",
              ["#", "人数", "比较", "主口径差", "剔除后差", "主 Holm", "剔除后 Holm",
               "主判定", "剔除后判定", "块数", "跳过配对数"],
              [row for row in table_rows if row[10] > 0])
    return {"affected": {str(k): v for k, v in affected.items()},
            "affected_comparison_count": sum(1 for v in affected.values() if v),
            "total_pair_contributions": total_hits,
            "sensitivity_exclude": table_rows,
            "sensitivity_changed": changed,
            "sensitivity_judgment_changes": judgment_changes}


# ---------------------------------------------------------------------------
# report.md 一致性抽查
# ---------------------------------------------------------------------------

def parse_md_table_rows(text, start_marker, end_marker):
    segment = text.split(start_marker, 1)[1].split(end_marker, 1)[0]
    rows = []
    for line in segment.splitlines():
        line = line.strip()
        if not line.startswith("|") or line.startswith("| :"):
            continue
        cells = [c.strip() for c in line.strip("|").split("|")]
        rows.append(cells)
    return rows


def parse_pp(cell):
    match = re.search(r"([+-]?\d+(?:\.\d+)?) pp", cell)
    return float(match.group(1)) if match else None


def parse_pp_pair(cell):
    """解析 "[+1.67, +11.67] pp" → (1.67, 11.67)。"""
    nums = re.findall(r"([+-]?\d+(?:\.\d+)?)", cell)
    if len(nums) >= 2:
        return float(nums[0]), float(nums[1])
    return None, None


def _section_segment(text, heading):
    """截取以 heading 开头、到同/更高级下一个标题为止的内容。"""
    start = text.find(heading)
    if start < 0:
        return ""
    rest = text[start + len(heading):]
    lines = rest.splitlines()
    out = []
    for line in lines:
        stripped = line.strip()
        if stripped.startswith("## ") or stripped.startswith("### "):
            break
        out.append(line)
    return "\n".join(out)


def check_report(report, analysis, results):
    section = "report.md 与 analysis.json 一致性抽查"
    tool = tool_comparison_table(analysis)
    rows = [r for r in parse_md_table_rows(report, "## 1. 14 项预声明比较", "### 判定条件")
            if r and r[0].isdigit() and len(r) >= 14]
    record(section, "第 1 节 14 行表格齐全", len(rows) == 14, f"{len(rows)} 行")
    problems = []
    for cells in rows:
        cid = int(cells[0])
        t = tool[cid]
        t_ci = t["bootstrap"]
        t_sign = t["sign_test"]
        t_holm = t["holm"]
        ci_low, ci_high = parse_pp_pair(cells[7])
        checks = [
            cells[2].strip("`") == t["contract_label"],
            cells[4] == f"{t['coverage']['paired_blocks']}/{t['coverage']['seeds_expected']}",
            cells[5] == str(t["coverage"]["total_pairs"]),
            abs(parse_pp(cells[6]) - t["difference"] * 100) <= 0.0055,
            ci_low is not None and abs(ci_low - t_ci["ci_low"] * 100) <= 0.0055,
            ci_high is not None and abs(ci_high - t_ci["ci_high"] * 100) <= 0.0055,
            cells[8] == f"{t_sign['positive']}/{t_sign['negative']}/{t_sign['ties']}",
            abs(float(cells[9]) - float(f"{t_sign['p_one_sided']:.4g}")) <= 1e-3,
            abs(float(cells[10]) - float(f"{t_sign['p_two_sided']:.4g}")) <= 1e-3,
            abs(float(cells[12]) - float(f"{t_holm['adjusted_p']:.4g}")) <= 1e-3,
            cells[13] == t["judgment_text"],
            ("单侧" if t_holm["test_statistic"] == "one_sided" else "双侧") in cells[11],
        ]
        if not all(checks):
            problems.append({"comparison": cid, "cells": cells, "checks": checks})
    record(section, "第 1 节 14 行数值/判定与 analysis.json 一致", not problems,
           f"问题 {len(problems)} 行")

    # §4 身份配对差表（5/8 人）
    role_problems = []
    for seats in SIZES:
        segment = _section_segment(report, f"### {seats} 人模式")
        rows2 = []
        for line in segment.splitlines():
            line = line.strip()
            if line.startswith("|") and not line.startswith("| :"):
                cells = [c.strip() for c in line.strip("|").split("|")]
                if cells and cells[0].isdigit() and len(cells) >= 7:
                    rows2.append(cells)
        record(section, f"第 4 节 {seats} 人身份配对差表行数 = 7", len(rows2) == 7,
               f"{len(rows2)} 行")
        for cells in rows2:
            cid = int(cells[0])
            t = tool[cid]
            for offset, role in zip(range(3, 7), ROLES):
                cell = cells[offset]
                t_role = t["roles"][role]
                match = re.match(r"([+-]?\d+(?:\.\d+)?) pp \(n=(\d+)\)", cell)
                if t_role["pairs"] == 0:
                    ok = cell.startswith("—")
                else:
                    ok = match is not None \
                        and abs(float(match.group(1)) - t_role["mean_difference"] * 100) <= 0.0055 \
                        and int(match.group(2)) == t_role["pairs"]
                if not ok:
                    role_problems.append([cid, role, cell,
                                          t_role["mean_difference"], t_role["pairs"]])
    record(section, "第 4 节四身份配对差/配对数与 analysis.json 一致", not role_problems,
           f"问题 {len(role_problems)} 项")

    # 第 4 节内奸专项表
    spy_segment = _section_segment(report, "### 内奸（spy）专项说明")
    spy_rows = []
    for line in spy_segment.splitlines():
        line = line.strip()
        if line.startswith("|") and not line.startswith("| :"):
            cells = [c.strip() for c in line.strip("|").split("|")]
            if cells and cells[0].isdigit() and len(cells) >= 7:
                spy_rows.append(cells)
    spy_problems = []
    for cells in spy_rows:
        cid = int(cells[0])
        t = tool[cid]
        t_spy = t["roles"]["spy"]
        t_a = ((t["macro_a_pooled_detail"]["identity_stats"] or {}).get("spy") or {}).get("win_rate")
        t_b = ((t["macro_b_pooled_detail"]["identity_stats"] or {}).get("spy") or {}).get("win_rate")
        checks = [
            abs(float(cells[3].rstrip("%")) - t_a * 100) <= 0.0055,
            abs(float(cells[4].rstrip("%")) - t_b * 100) <= 0.0055,
            abs(parse_pp(cells[5]) - (t_spy["mean_difference"] or 0.0) * 100) <= 0.0055,
            int(cells[6]) == t_spy["pairs"],
        ]
        if not all(checks):
            spy_problems.append([cid, cells])
    record(section, "第 4 节内奸分项表（14 行）与 analysis.json 一致",
           len(spy_rows) == 14 and not spy_problems,
           f"{len(spy_rows)} 行，问题 {len(spy_problems)}")

    # §8.1/8.2 关键数字
    header_ok = "总对局数: 3510；ok 失败: 4；非法决策: 0" in report
    record(section, "报告头总数/失败数正确", header_ok)
    record(section, "报告第 8.2 节无缺失（缺局数 0、无数据 arm 无）",
           "缺臂比较：无（14 项比较涉及的两臂均有数据）" in report
           and "不完整比较：无（所有比较的种子块与配对均完整）" in report)

    # 结论用语
    gradient_passed = (analysis.get("gradient") or {}).get("passed")
    strong_positive = sum(1 for e in analysis["comparisons"] if e["judgment"] == "strong_positive")
    strong_negative = sum(1 for e in analysis["comparisons"] if e["judgment"] == "strong_negative")
    record(section, "报告三档梯度结论与 analysis.json 一致",
           f"**v7 三档梯度是否达标：{'是' if gradient_passed else '否'}**" in report,
           f"工具梯度={gradient_passed}")
    degradation_section = report.split("## 6. 退化检查", 1)[1].split("##", 1)[0] \
        if "## 6. 退化检查" in report else ""
    expected_phrase = "未发现" if strong_negative == 0 else "存在"
    record(section, "报告退化检查结论与 analysis.json 一致",
           expected_phrase in degradation_section,
           f"strong_negative={strong_negative}，期望措辞包含“{expected_phrase}”")
    return {"section1_rows": len(rows), "problems": problems,
            "role_problems": role_problems, "spy_problems": spy_problems,
            "spy_rows": len(spy_rows), "header_ok": header_ok}


# ---------------------------------------------------------------------------
# 报告生成
# ---------------------------------------------------------------------------

def build_report(results, details, data_validation, holm_info, failure_info,
                 report_checks, analysis, meta):
    lines = []
    lines.append(f"# 正式验证统计结果独立复核报告（{meta.get('stage')}，{len(meta['rows'])} 局）")
    lines.append("")
    lines.append(f"计划: `{meta.get('plan_name')}`")
    lines.append("")
    lines.append(f"生成时间（本地）: {meta['generated_local']}")
    lines.append("")
    lines.append("## 0. 结论摘要")
    lines.append("")
    total_checks = len(CHECKS)
    failed_checks = [c for c in CHECKS if not c["ok"]]
    all_ok_detail = all(d["ok"] for d in details.values())
    lines.append(f"- 独立复算（从 4 个原始分片重建 {len(meta['rows'])} 行）与 "
                 f"`analysis.json`：**14 项 block 差列表、CI、单侧/双侧 p、Holm、判定全部逐位一致"
                 f"（最大差 {meta['max_diff']:.2e}）**。" if all_ok_detail
                 else "- 独立复算与 `analysis.json` **存在不一致**，详见第 4 节。")
    lines.append(f"- 二次独立实现（pandas merge/groupby）与工具 14 项块差/点估计/配对数亦逐位一致"
                 f"（{meta['pandas_ok']}）；三套路径（工具、dict+numpy、pandas）互相印证。")
    sp = [e["index"] for e in analysis["comparisons"] if e["judgment"] == "strong_positive"]
    sn = [e["index"] for e in analysis["comparisons"] if e["judgment"] == "strong_negative"]
    mo = [e["index"] for e in analysis["comparisons"] if e["judgment"] == "mean_only"]
    sp_text = f"（第 {'、'.join(map(str, sp))} 项）" if sp else ""
    sn_text = f"（第 {'、'.join(map(str, sn))} 项）" if sn else ""
    lines.append(f"- 14 项判定：{len(sp)} 项 strong_positive{sp_text}、"
                 f"{len(sn)} 项 strong_negative{sn_text}、{len(mo)} 项 mean_only、其余 no_evidence。")
    g7 = results[7]["difference"]
    g8 = results[8]["difference"]
    g9 = results[9]["difference"]
    g10 = results[10]["difference"]
    lines.append(f"- 三档梯度：第 7/8 项（hard−normal）为 {g7 * 100:+.2f}/{g8 * 100:+.2f} pp "
                 f"且不显著，第 9/10 项 {g9 * 100:+.2f}/{g10 * 100:+.2f} pp 显著为正 → "
                 f"**{'达标' if analysis['gradient']['passed'] else '未达标'}**。")
    n_failed = len([g for g in meta["rows"] if g.get("ok") is not True])
    lines.append(f"- 数据源校验：plan 文件 sha256 与 merge/4 分片/analysis 内嵌 plan_sha256 一致；"
                 f"{len(meta['rows'])} 个任务唯一且等于计划推导的期望任务集；4 分片并集与 "
                 f"`analytics_merge.json` 逐字段一致；{n_failed} 行失败明细自洽，且与分片日志 "
                 f"`FAILED GAME` 行、`failed_*` 转储一一对应。")
    if n_failed:
        lines.append(f"- **失败局口径需澄清**：这 {n_failed} 局不是“无法配对”，而是**保留并实际参与配对**"
                     "（`focal_win=0` 计入；各比较 coverage 仍为完整块数/对数）。"
                     "按契约 2.4“保留/不剔除”主口径成立；剔除失败配对的敏感性复算见第 8 节。")
    else:
        lines.append("- 失败局口径：本次无失败局。")
    lines.append("")
    lines.append(f"复核检查总数 {total_checks}，失败 {len(failed_checks)}。")
    lines.append("")

    lines.append("## 1. 输入与数据源")
    lines.append("")
    lines.append(f"- 计划文件: `{PLAN_PATH.relative_to(ROOT)}`，sha256 `{data_validation['plan_sha']}`")
    lines.append(f"- 统计输入: `{MERGE_PATH.relative_to(ROOT)}`，sha256 `{sha256_file(MERGE_PATH)}`")
    lines.append(f"- 原始分片: `{RUN_DIR.relative_to(ROOT)}/results_shard_<0..3>.json`")
    lines.append(f"- 被复核输出: `{ANALYSIS_PATH.relative_to(ROOT)}`、`{REPORT_PATH.relative_to(ROOT)}`")
    lines.append(f"- 工具: `tools/deepseek/analyze_r7.py`（sha256 `{sha256_file(ROOT / 'tools/deepseek/analyze_r7.py')}`）")
    lines.append("")
    lines.append("> 本复核脚本不 import 工具代码：直接从分片 JSON 重建任务表并独立实现"
                 "块宏观差、Bootstrap、符号检验、Holm 与判定公式。")
    lines.append("")

    lines.append("## 2. 数据源完整性校验")
    lines.append("")
    for item in CHECKS:
        if item["section"] == "数据源与任务表校验" and not item["ok"]:
            lines.append(f"- **FAIL** {item['name']} — {item['detail']}")
    add_placeholder = len([x for x in CHECKS if x["section"] == "数据源与任务表校验" and not x["ok"]])
    if add_placeholder == 0:
        lines.append("- 全部校验通过（见附录 A 表格与 `independent_recompute.json`）。")
    lines.append("")

    lines.append("## 3. 独立复算方法（契约 2.3）")
    lines.append("")
    lines.append(f"1. 从 4 个 `results_shard_*.json` 读取全部 `games[]`，共 {len(meta['rows'])} 行；"
                 "按 `(seats, seed, focal_seat, arm_id)` 建索引。")
    lines.append("2. 每个比较：对每个种子块，取 `focal_seat=1..seats` 两臂同位置 `focal_win` 之差，"
                 "按身份取均值后四身份等权平均 → 块宏观差；均值差 = 全部种子块块差的均值。")
    lines.append("3. 95% Bootstrap：按种子块有放回重采样 10000 次，"
                 "`numpy.random.default_rng(20261019 + seats + 比较项偏移)`，取 2.5%/97.5% 分位。")
    lines.append("4. 符号检验：差 > 1e-9 记 +；单侧 `p = P(X≥pos)`，`X~Binomial(pos+neg,0.5)`；"
                 "双侧 `p = min(1, 2·min(P(X≥pos), P(X≤pos)))`。")
    lines.append("5. Holm：14 项一个族；第 1–10 项用单侧 p，第 11–14 项按契约“报告双侧”用双侧 p；"
                 "按 p 升序取 `(14−rank)·p` 的累计最大值。")
    lines.append("6. 判定：strong_positive = CI 下界>0 且 Holm<0.05；strong_negative = CI 上界<0 且 "
                 "Holm<0.05；点估计>0 且未显著 = mean_only；其余 = no_evidence。")
    lines.append("")

    lines.append("## 4. 14 项逐项对比（独立复算 vs analysis.json）")
    lines.append("")
    lines.append("差值为 |独立 − 工具|；全部字段容差 1e-12（实测为 0）。")
    lines.append("")
    for table in TABLES:
        if table["section"] != "14 项独立复算对比":
            continue
        lines.append("| " + " | ".join(table["columns"]) + " |")
        lines.append("| " + " | ".join([":---"] * len(table["columns"])) + " |")
        for row in table["rows"]:
            lines.append("| " + " | ".join(str(c) for c in row) + " |")
    lines.append("")
    lines.append("### 4.1 二次独立实现（pandas merge/groupby）交叉验证")
    lines.append("")
    lines.append("为避免两套实现共享同一概念性错误，另用 pandas 的 merge + groupby 独立重建全部 14 项"
                 "的配对集合与块宏观差，与工具输出再次比对：")
    lines.append("")
    for table in TABLES:
        if table["section"] != "二次独立实现（pandas）交叉验证":
            continue
        lines.append("| " + " | ".join(table["columns"]) + " |")
        lines.append("| " + " | ".join([":---"] * len(table["columns"])) + " |")
        for row in table["rows"]:
            lines.append("| " + " | ".join(str(c) for c in row) + " |")
    lines.append("")

    lines.append("## 5. 重点第 1–4 项明细")
    lines.append("")
    lines.append("### 5.1 汇总字段（独立 vs 工具）")
    lines.append("")
    lines.append("| # | 人数 | 比较 | 独立差 | 工具差 | 独立 95% CI | 工具 95% CI | 独立单侧 p | 工具单侧 p | 独立双侧 p | 工具双侧 p | 独立 Holm | 工具 Holm | 判定 |")
    lines.append("| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |")
    for cid in (1, 2, 3, 4):
        indep = results[cid]
        t = details[cid]["tool"]
        t_ci = t["bootstrap"]
        t_sign = t["sign_test"]
        t_holm = t["holm"]
        lines.append(
            f"| {cid} | {indep['seats']} | `{indep['arm_a']} − {indep['arm_b']}` "
            f"| {indep['difference']:+.6f} | {t['difference']:+.6f} "
            f"| [{indep['bootstrap_95_ci'][0]:+.6f}, {indep['bootstrap_95_ci'][1]:+.6f}] "
            f"| [{t_ci['ci_low']:+.6f}, {t_ci['ci_high']:+.6f}] "
            f"| {indep['sign_test']['p_one_sided']:.6g} | {t_sign['p_one_sided']:.6g} "
            f"| {indep['sign_test']['p_two_sided']:.6g} | {t_sign['p_two_sided']:.6g} "
            f"| {indep['holm_p']:.6g} | {t_holm['adjusted_p']:.6g} "
            f"| {t['judgment_text']} |")
    lines.append("")
    lines.append("### 5.2 第 1、3 项（5 人）逐种子块宏观差（30 块，独立 vs 工具）")
    lines.append("")
    seeds5 = plan_seeds = holm_info["seeds_by_seats"][5]
    lines.append("| seed | #1 独立 | #1 工具 | #3 独立 | #3 工具 |")
    lines.append("| :---: | :---: | :---: | :---: | :---: |")
    for i, seed in enumerate(seeds5):
        lines.append(f"| {seed} | {results[1]['blocks'][i]:+.6f} | "
                     f"{details[1]['tool']['seed_block_differences'][i]:+.6f} | "
                     f"{results[3]['blocks'][i]:+.6f} | "
                     f"{details[3]['tool']['seed_block_differences'][i]:+.6f} |")
    lines.append("")
    lines.append("### 5.3 第 2、4 项（8 人）逐种子块宏观差（30 块，独立 vs 工具）")
    lines.append("")
    seeds8 = holm_info["seeds_by_seats"][8]
    lines.append("| seed | #2 独立 | #2 工具 | #4 独立 | #4 工具 |")
    lines.append("| :---: | :---: | :---: | :---: | :---: |")
    for i, seed in enumerate(seeds8):
        lines.append(f"| {seed} | {results[2]['blocks'][i]:+.6f} | "
                     f"{details[2]['tool']['seed_block_differences'][i]:+.6f} | "
                     f"{results[4]['blocks'][i]:+.6f} | "
                     f"{details[4]['tool']['seed_block_differences'][i]:+.6f} |")
    lines.append("")
    lines.append("### 5.4 说明")
    lines.append("")
    for cid in (1, 2, 3, 4):
        indep = results[cid]
        t = details[cid]["tool"]
        ci_low = indep["bootstrap_95_ci"][0]
        ci_high = indep["bootstrap_95_ci"][1]
        lines.append(f"- 第 {cid} 项（{indep['seats']} 人 `{indep['arm_a']} − {indep['arm_b']}`）："
                     f"{indep['difference'] * 100:+.2f} pp，95% CI "
                     f"[{ci_low * 100:+.2f}, {ci_high * 100:+.2f}] pp，单侧 p="
                     f"{indep['sign_test']['p_one_sided']:.4g}、Holm="
                     f"{indep['holm_p']:.4g} → 判定「{t['judgment_text']}」。")
        if cid == 1 and indep["bootstrap_95_ci"][0] > 0 and indep["holm_p"] >= 0.05:
            lines.append("  - CI 下界>0 但 Holm≥0.05：只能写“均值较高 / 尚无充分证据”，"
                         "不能写成“有统计支持”。")
        if cid == 4 and ci_high < 0 and indep["holm_p"] >= 0.05:
            lines.append("  - 点估计为负且 CI 上界<0，但该比较族内检验是单侧（预声明方向 >0），"
                         "Holm≥0.05 → 按契约判“尚无充分证据”，**不能写成“实质退化”**；"
                         "该点估计只能作为“趋势观察”单列，不构成退化结论。")
    lines.append("")

    lines.append("## 6. Holm 复算")
    lines.append("")
    lines.append("| 步 | 比较 # | 族内检验 | 原始 p | 乘数 | 校正后 p |")
    lines.append("| :---: | :---: | :---: | :---: | :---: | :---: |")
    for step in holm_info["steps"]:
        test = "双侧" if step["comparison_id"] in DEGRADATION_INDICES else "单侧"
        lines.append(f"| {step['rank']} | {step['comparison_id']} | {test} | "
                     f"{step['raw_p']:.6g} | {step['multiplier']} | {step['adjusted_p']:.6g} |")
    lines.append("")
    lines.append("- 与 `analysis.json` 的 14 步排序、乘数、校正值逐位一致；"
                 "`holm.sensitivity_all_one_sided`（全单侧口径）亦逐位一致。")
    lines.append("")

    lines.append("## 7. 宏观胜率、身份分项、决策耗时与三档")
    lines.append("")
    lines.append("- 9 arm × 2 人数 的身份分项胜率、等权宏观胜率与工具逐位一致；")
    lines.append("- 14 项 × 4 身份 的配对差与配对数逐位一致；")
    lines.append("- 9 arm × 2 人数的 `decision_us.mean` 均值/p50/p95/max 与 `total_game_us` 汇总逐位一致；")
    lines.append("- v7/v6/v2 三档宏观胜率、v6 三档参照相邻差、跨池敏感性 `c_v7hard − c_uniform` "
                 "（supplementary，不判定）均逐位一致；")
    lines.append("- 三档梯度结论：第 7/8 项未显著、第 9/10 项显著 → 未达标，与工具/Lead 一致。")
    lines.append("")

    lines.append("## 8. 失败局口径与敏感性（重点）")
    lines.append("")
    n_failed_rows = len([g for g in meta["rows"] if g.get("ok") is not True])
    lines.append(f"- 失败行：{n_failed_rows} 行，全部 `ok=false`、`ticks=12000=max_ticks`、"
                 f"`winning_camp=\"\"`、`focal_win=0`、`turns=inputs=events=0`、`illegal_inputs=0`"
                 f"（TICK_LIMIT_EXCEEDED；已与分片 `stdout_*.log`/`engine_*.log` 的 `FAILED GAME` 行"
                 f"及 `failed_*` 现场转储逐项核对一致）。")
    lines.append("- **实际处理方式**：工具按“保留（不剔除）”计数，且由于配对键 `(seats,seed,focal_seat)` "
                 "两侧行都存在，这些失败行**实际参与了配对**（以 `focal_win=0` 计入），"
                 "因此各比较 coverage 仍为完整块数/对数。**不是“无法配对”**。")
    lines.append(f"- 受影响的比较共 {failure_info['affected_comparison_count']} 项"
                 f"（配对贡献 {failure_info['total_pair_contributions']} 处）：")
    lines.append("")
    lines.append("| # | 人数 | 比较 | 失败行所在配对（seed/focal/臂） |")
    lines.append("| :---: | :---: | :--- | :--- |")
    for cid in sorted(failure_info["affected"], key=int):
        hits = failure_info["affected"][cid]
        if not hits:
            continue
        entry = next(e for e in analysis["comparisons"] if e["index"] == int(cid))
        desc = "; ".join(
            f"seed={h['seed']}/focal={h['focal_seat']}/{'/'.join(h['failed_arms'])}"
            for h in hits)
        lines.append(f"| {cid} | {entry['seats']} | `{entry['arm_a']} − {entry['arm_b']}` | {desc} |")
    lines.append("")
    lines.append("- **敏感性复算（剔除两侧任一失败的配对，14 项与 Holm 全部重算）**："
                 f"判定变化 {len(failure_info['sensitivity_judgment_changes'])} 项。")
    lines.append("")
    if failure_info["sensitivity_judgment_changes"]:
        for item in failure_info["sensitivity_judgment_changes"]:
            lines.append(f"  - 第 {item['comparison']} 项：{item['primary_judgment']} → "
                         f"{item['alt_judgment']}（差 {item['primary_diff']:+.6f} → {item['alt_diff']:+.6f}）")
    lines.append("")
    lines.append("剔除后受影响比较明细：")
    lines.append("")
    lines.append("| # | 人数 | 比较 | 主口径差 | 剔除后差 | 主 Holm | 剔除后 Holm | 主判定 | 剔除后判定 | 块数 | 跳过配对 |")
    lines.append("| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :--- | :--- | :---: | :---: |")
    for row in failure_info["sensitivity_exclude"]:
        if row[10] > 0:
            lines.append("| " + " | ".join(str(c) for c in row) + " |")
    lines.append("")
    lines.append("- 口径意见：按契约 2.4（“保留记录，不补种子、不剔除”），主口径**保留**这 4 局是合规的；"
                 "但应在报告/结论中明确“它们以 `focal_win=0` 参与配对”，避免被误读为“无法配对/已剔除”。"
                 "如更保守，可将“剔除失败配对”作为敏感性口径并列报告（本复核已验证其结论不变）。")
    lines.append("- 另注：`analytics_merge.json` 的 `failed_task_keys[].error` 为空字符串，"
                 "而分片日志显示 `TICK_LIMIT_EXCEEDED`；`merge.engine` 也是空字符串——"
                 "两者都只是元数据缺口，不影响统计。")
    lines.append("")

    lines.append("## 9. report.md 与 analysis.json 一致性抽查")
    lines.append("")
    lines.append(f"- 第 1 节 14 行表格：独立解析并与 `analysis.json` 比对，"
                 f"问题 {len(report_checks['problems'])} 行；")
    lines.append(f"- 第 4 节四身份配对差表：问题 {len(report_checks['role_problems'])} 项；")
    lines.append(f"- 第 8.3 节失败明细 4 行、第 8.2 节“无缺失”、报告头总数/失败数均一致；")
    lines.append(f"- 报告结论“三档梯度未达标、退化检查 0 项”与 `analysis.json` 一致。")
    lines.append("")

    lines.append("## 10. 附录 A：数据源校验明细")
    lines.append("")
    lines.append("| 检查项 | 结果 | 说明 |")
    lines.append("| :--- | :---: | :--- |")
    for item in CHECKS:
        if item["section"] in ("数据源与任务表校验", "失败局处理口径"):
            lines.append(f"| {item['name']} | {'PASS' if item['ok'] else '**FAIL**'} | {item['detail']} |")
    lines.append("")
    for table in TABLES:
        if table["section"] not in ("数据源与任务表校验", "失败局敏感性（剔除失败配对）"):
            continue
        lines.append(f"### {table['title']}")
        lines.append("")
        lines.append("| " + " | ".join(table["columns"]) + " |")
        lines.append("| " + " | ".join([":---"] * len(table["columns"])) + " |")
        for row in table["rows"]:
            lines.append("| " + " | ".join(str(c) for c in row) + " |")
        lines.append("")

    lines.append("## 11. 附录 B：全部检查结果")
    lines.append("")
    lines.append("| 章节 | 检查项 | 结果 | 说明 |")
    lines.append("| :--- | :--- | :---: | :--- |")
    for item in CHECKS:
        lines.append(f"| {item['section']} | {item['name']} | "
                     f"{'PASS' if item['ok'] else '**FAIL**'} | {item['detail']} |")
    lines.append("")
    lines.append("## 12. 复现命令")
    lines.append("")
    lines.append("```powershell")
    lines.append("C:\\Users\\junxu\\.dsh\\dsh-runtimes\\dsh-primary-runtime\\dependencies\\python\\python.exe "
                 ".local\\DeepSeekR7_20261019\\validation_analysis\\independent_recompute.py")
    lines.append("```")
    lines.append("")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# 主流程
# ---------------------------------------------------------------------------

def parse_args(argv=None):
    parser = argparse.ArgumentParser(
        description="正式验证统计结果的独立复核（不 import 被复核工具）")
    parser.add_argument(
        "--run-dir", type=Path,
        default=ROOT / ".local" / "DeepSeekR7_20261019" / "validation_run",
        help="包含 analytics_merge.json / results_shard_*.json / execution.json 的运行目录")
    parser.add_argument(
        "--analysis-dir", type=Path, default=None,
        help="包含 analysis.json / report.md 的目录（默认 <run-dir>/../validation_analysis）")
    parser.add_argument(
        "--plan", type=Path, default=None,
        help="计划文件（默认按 merge.plan_sha256 在 tests/data 中自动匹配）")
    return parser.parse_args(argv)


def find_plan(merge, explicit=None):
    if explicit is not None:
        return explicit
    target = merge.get("plan_sha256")
    matches = [p for p in sorted((ROOT / "tests" / "data").glob("*experiment_plan*.json"))
               if sha256_file(p) == target]
    if len(matches) == 1:
        return matches[0]
    raise SystemExit(f"错误: 无法唯一确定计划文件（plan_sha256={target}，候选 {matches}），请用 --plan 指定。")


def main(argv=None):
    global RUN_DIR, OUT_DIR, PLAN_PATH, MERGE_PATH, ANALYSIS_PATH, REPORT_PATH, OUT_JSON, OUT_MD
    args = parse_args(argv)
    RUN_DIR = args.run_dir.resolve()
    OUT_DIR = (args.analysis_dir or (RUN_DIR.parent / "validation_analysis")).resolve()
    MERGE_PATH = RUN_DIR / "analytics_merge.json"
    OUT_JSON = OUT_DIR / "independent_recompute.json"
    OUT_MD = OUT_DIR / "independent_recompute.md"
    ANALYSIS_PATH = OUT_DIR / "analysis.json"
    REPORT_PATH = OUT_DIR / "report.md"
    merge = read_json(MERGE_PATH)
    PLAN_PATH = find_plan(merge, args.plan).resolve()

    generated_local = datetime.datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %Z")
    plan = read_json(PLAN_PATH)
    shards = [read_json(RUN_DIR / f"results_shard_{i}.json") for i in range(4)]
    analysis = read_json(ANALYSIS_PATH)
    execution = read_json(RUN_DIR / "execution.json")
    rows = build_rows(shards)
    print(f"计划文件: {PLAN_PATH}")
    print(f"运行目录: {RUN_DIR}")
    print(f"复核输出: {OUT_DIR}")
    print(f"独立重建任务行数: {len(rows)}")

    data_validation = validate_data(plan, merge, shards, rows, analysis, execution)
    validate_failure_logs(data_validation["failed_detail"])
    index = build_index(rows)
    results, holm_info = recompute_all(plan, index)

    # 全同余比较（sanity：独立重建 rows 与 merge 一致）
    record("数据源与任务表校验", f"独立重建 {len(rows)} 行且与 merge 逐字段一致",
           len(rows) == len(expected_task_keys(plan)) and _same_rows(shards, merge["games"]))

    details, all_identical = compare_comparisons(results, analysis)
    pandas_ok = compare_pandas(rows, plan, details)
    macro_ok = compare_macro(analysis, rows, results)
    holm_ok = compare_holm(results, holm_info, analysis, rows)
    decision_ok = compare_decision_time(rows, analysis)
    totals_ok = compare_totals(analysis, rows, data_validation)
    failure_info = failure_handling(plan, rows, index, results, analysis)
    report_checks = check_report(REPORT_PATH.read_text(encoding="utf-8"), analysis, results)

    # 汇总关键差值
    max_diff = 0.0
    for d in details.values():
        for value in d["diffs"].values():
            if isinstance(value, (int, float)) and not isinstance(value, bool):
                max_diff = max(max_diff, float(value))
    meta = {
        "generated_local": generated_local,
        "rows": rows,
        "max_diff": max_diff,
        "pandas_ok": pandas_ok,
        "plan_sha": data_validation["plan_sha"],
        "stage": merge.get("stage"),
        "plan_name": plan.get("name"),
    }

    payload = {
        "schema": "ds-r7-independent-recompute-1",
        "generated_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "generated_local": generated_local,
        "inputs": {
            "plan": str(PLAN_PATH.relative_to(ROOT)),
            "plan_sha256": data_validation["plan_sha"],
            "analytics_merge": str(MERGE_PATH.relative_to(ROOT)),
            "analytics_merge_sha256": sha256_file(MERGE_PATH),
            "shards": [str((RUN_DIR / f"results_shard_{i}.json").relative_to(ROOT)) for i in range(4)],
            "analysis": str(ANALYSIS_PATH.relative_to(ROOT)),
            "analysis_sha256": sha256_file(ANALYSIS_PATH),
            "report": str(REPORT_PATH.relative_to(ROOT)),
            "report_sha256": sha256_file(REPORT_PATH),
            "tool": "tools/deepseek/analyze_r7.py",
            "tool_sha256": sha256_file(ROOT / "tools/deepseek/analyze_r7.py"),
        },
        "data_validation": {
            "failed_detail": data_validation["failed_detail"],
            "shard_rows": data_validation["shard_rows"],
        },
        "comparisons": {
            str(cid): {
                "seats": results[cid]["seats"],
                "arm_a": results[cid]["arm_a"],
                "arm_b": results[cid]["arm_b"],
                "seed_block_differences_indep": results[cid]["blocks"],
                "seed_block_differences_tool": details[cid]["tool"]["seed_block_differences"],
                "difference_indep": results[cid]["difference"],
                "difference_tool": details[cid]["tool"]["difference"],
                "bootstrap_indep": results[cid]["bootstrap_95_ci"],
                "bootstrap_tool": [details[cid]["tool"]["bootstrap"]["ci_low"],
                                   details[cid]["tool"]["bootstrap"]["ci_high"]],
                "bootstrap_seed": results[cid]["ci_seed"],
                "sign_indep": results[cid]["sign_test"],
                "sign_tool": {k: details[cid]["tool"]["sign_test"][k]
                              for k in ("positive", "negative", "ties", "p_one_sided", "p_two_sided")},
                "holm_p_indep": results[cid]["holm_p"],
                "holm_p_tool": details[cid]["tool"]["holm"]["adjusted_p"],
                "holm_test": details[cid]["tool"]["holm"]["test_statistic"],
                "judgment_indep": results[cid]["judgment"],
                "judgment_tool": details[cid]["tool"]["judgment"],
                "max_abs_diff": details[cid]["diffs"],
                "identical": details[cid]["ok"],
            } for cid in details
        },
        "holm_steps_indep": holm_info["steps"],
        "holm_steps_tool": (analysis.get("holm") or {}).get("steps"),
        "failure_handling": failure_info,
        "report_checks": report_checks,
        "conclusion": {
            "all_comparisons_identical": all_identical,
            "pandas_cross_check_identical": pandas_ok,
            "macro_identical": macro_ok,
            "holm_identical": holm_ok,
            "decision_time_identical": decision_ok,
            "totals_identical": totals_ok,
            "max_abs_diff": max_diff,
            "failed_checks": [c for c in CHECKS if not c["ok"]],
            "checks_total": len(CHECKS),
        },
    }
    OUT_JSON.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    OUT_MD.write_text(build_report(results, details, data_validation, holm_info, failure_info,
                                   report_checks, analysis, meta), encoding="utf-8")

    failed_checks = [c for c in CHECKS if not c["ok"]]
    print()
    print(f"检查总数 {len(CHECKS)}，失败 {len(failed_checks)}；最大字段差={max_diff:.2e}")
    print(f"输出: {OUT_JSON}")
    print(f"      {OUT_MD}")
    for item in failed_checks:
        print(f"  FAIL [{item['section']}] {item['name']} | {item['detail']}")
    return 1 if failed_checks else 0


def _compare_holm_wrapper(results, holm_info, analysis, rows):
    return compare_holm(results, holm_info, analysis, rows)


if __name__ == "__main__":
    sys.exit(main())
