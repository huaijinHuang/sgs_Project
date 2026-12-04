# 正式验证统计结果独立复核报告（validation，3510 局）

计划: `DeepSeek R8 second pre-registered validation (fresh seeds; arms keep the round-1 ids, c_v7* now denote the live v8 controller)`

生成时间（本地）: 2026-10-19 05:17:41 东部夏令时

## 0. 结论摘要

- 独立复算（从 4 个原始分片重建 3510 行）与 `analysis.json`：**14 项 block 差列表、CI、单侧/双侧 p、Holm、判定全部逐位一致（最大差 0.00e+00）**。
- 二次独立实现（pandas merge/groupby）与工具 14 项块差/点估计/配对数亦逐位一致（True）；三套路径（工具、dict+numpy、pandas）互相印证。
- 14 项判定：4 项 strong_positive（第 5、6、9、10 项）、0 项 strong_negative、6 项 mean_only、其余 no_evidence。
- 三档梯度：第 7/8 项（hard−normal）为 -0.42/-2.08 pp 且不显著，第 9/10 项 +11.67/+13.54 pp 显著为正 → **未达标**。
- 数据源校验：plan 文件 sha256 与 merge/4 分片/analysis 内嵌 plan_sha256 一致；3510 个任务唯一且等于计划推导的期望任务集；4 分片并集与 `analytics_merge.json` 逐字段一致；18 行失败明细自洽，且与分片日志 `FAILED GAME` 行、`failed_*` 转储一一对应。
- **失败局口径需澄清**：这 18 局不是“无法配对”，而是**保留并实际参与配对**（`focal_win=0` 计入；各比较 coverage 仍为完整块数/对数）。按契约 2.4“保留/不剔除”主口径成立；剔除失败配对的敏感性复算见第 8 节。
- 外部敏感性（Rule P：剔除含非完成局的配对）独立复算与 `paired_both_rules.json` 逐项一致（均值/块/符号/p/剔除配对集/身份差）；判定变化 0 项；最大点估计变化 +1.62 pp（第 2 项）。
- `report.md §8.3` 的 18 行失败明细与 `failure_attribution.json` 的 (arm, seats, seed, focal_seat) **完全对应**（且与 `analysis.json` 失败记录一致）。

复核检查总数 66，失败 0。

## 1. 输入与数据源

- 计划文件: `tests\data\ds_r8_experiment_plan.json`，sha256 `a21507d4f507da214aa58d7f9a98f2179f2ddd071fd1a75c098edffe40c90c86`
- 统计输入: `.local\DeepSeekR7_20261019\validation_run_v8\analytics_merge.json`，sha256 `84081fc8327743af6a6362013f9ba2472479d75bf68e1076d710e4ac9984bf7c`
- 原始分片: `.local\DeepSeekR7_20261019\validation_run_v8/results_shard_<0..3>.json`
- 被复核输出: `.local\DeepSeekR7_20261019\validation_analysis_v8\analysis.json`、`.local\DeepSeekR7_20261019\validation_analysis_v8\report.md`
- 工具: `tools/deepseek/analyze_r7.py`（sha256 `dffc328dd8a2c4a99fc700ddce493a4c59ef17dfbfc152eee4bf6f8175e44065`）

> 本复核脚本不 import 工具代码：直接从分片 JSON 重建任务表并独立实现块宏观差、Bootstrap、符号检验、Holm 与判定公式。

## 2. 数据源完整性校验

- 全部校验通过（见附录 A 表格与 `independent_recompute.json`）。

## 3. 独立复算方法（契约 2.3）

1. 从 4 个 `results_shard_*.json` 读取全部 `games[]`，共 3510 行；按 `(seats, seed, focal_seat, arm_id)` 建索引。
2. 每个比较：对每个种子块，取 `focal_seat=1..seats` 两臂同位置 `focal_win` 之差，按身份取均值后四身份等权平均 → 块宏观差；均值差 = 全部种子块块差的均值。
3. 95% Bootstrap：按种子块有放回重采样 10000 次，`numpy.random.default_rng(20261019 + seats + 比较项偏移)`，取 2.5%/97.5% 分位。
4. 符号检验：差 > 1e-9 记 +；单侧 `p = P(X≥pos)`，`X~Binomial(pos+neg,0.5)`；双侧 `p = min(1, 2·min(P(X≥pos), P(X≤pos)))`。
5. Holm：14 项一个族；第 1–10 项用单侧 p，第 11–14 项按契约“报告双侧”用双侧 p；按 p 升序取 `(14−rank)·p` 的累计最大值。
6. 判定：strong_positive = CI 下界>0 且 Holm<0.05；strong_negative = CI 上界<0 且 Holm<0.05；点估计>0 且未显著 = mean_only；其余 = no_evidence。

## 4. 14 项逐项对比（独立复算 vs analysis.json）

差值为 |独立 − 工具|；全部字段容差 1e-12（实测为 0）。

| # | 人数 | 比较 | max|Δblock| | Δdiff | ΔCI(lo/hi) | Δp(单侧/双侧) | ΔHolm | 逐位一致 | 独立判定 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | 5 | c_v7hard − c_v2hard | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | mean_only |
| 2 | 8 | c_v7hard − c_v2hard | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | mean_only |
| 3 | 5 | c_v7hard − c_v6hard | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | mean_only |
| 4 | 8 | c_v7hard − c_v6hard | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | no_evidence |
| 5 | 5 | c_v7vsuni − c_uniform | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | strong_positive |
| 6 | 8 | c_v7vsuni − c_uniform | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | strong_positive |
| 7 | 5 | c_v7hard − c_v7normal | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | no_evidence |
| 8 | 8 | c_v7hard − c_v7normal | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | no_evidence |
| 9 | 5 | c_v7normal − c_v7easy | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | strong_positive |
| 10 | 8 | c_v7normal − c_v7easy | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | strong_positive |
| 11 | 5 | c_v7normal − c_v6normal | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | mean_only |
| 12 | 8 | c_v7normal − c_v6normal | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | mean_only |
| 13 | 5 | c_v7easy − c_v6easy | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | no_evidence |
| 14 | 8 | c_v7easy − c_v6easy | 0.00e+00 | 0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00/0.00e+00 | 0.00e+00 | 是 | mean_only |

### 4.1 二次独立实现（pandas merge/groupby）交叉验证

为避免两套实现共享同一概念性错误，另用 pandas 的 merge + groupby 独立重建全部 14 项的配对集合与块宏观差，与工具输出再次比对：

| # | 人数 | 比较 | max|Δblock| | pandas 差 | 工具差 | pandas 配对数 | 工具配对数 | 一致 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | 5 | c_v7hard − c_v2hard | 0.00e+00 | +0.062500 | +0.062500 | 150 | 150 | 是 |
| 2 | 8 | c_v7hard − c_v2hard | 0.00e+00 | +0.047917 | +0.047917 | 240 | 240 | 是 |
| 3 | 5 | c_v7hard − c_v6hard | 0.00e+00 | +0.004167 | +0.004167 | 150 | 150 | 是 |
| 4 | 8 | c_v7hard − c_v6hard | 0.00e+00 | -0.012500 | -0.012500 | 240 | 240 | 是 |
| 5 | 5 | c_v7vsuni − c_uniform | 0.00e+00 | +0.325000 | +0.325000 | 150 | 150 | 是 |
| 6 | 8 | c_v7vsuni − c_uniform | 0.00e+00 | +0.266667 | +0.266667 | 240 | 240 | 是 |
| 7 | 5 | c_v7hard − c_v7normal | 0.00e+00 | -0.004167 | -0.004167 | 150 | 150 | 是 |
| 8 | 8 | c_v7hard − c_v7normal | 0.00e+00 | -0.020833 | -0.020833 | 240 | 240 | 是 |
| 9 | 5 | c_v7normal − c_v7easy | 0.00e+00 | +0.116667 | +0.116667 | 150 | 150 | 是 |
| 10 | 8 | c_v7normal − c_v7easy | 0.00e+00 | +0.135417 | +0.135417 | 240 | 240 | 是 |
| 11 | 5 | c_v7normal − c_v6normal | 0.00e+00 | +0.012500 | +0.012500 | 150 | 150 | 是 |
| 12 | 8 | c_v7normal − c_v6normal | 0.00e+00 | +0.014583 | +0.014583 | 240 | 240 | 是 |
| 13 | 5 | c_v7easy − c_v6easy | 0.00e+00 | -0.029167 | -0.029167 | 150 | 150 | 是 |
| 14 | 8 | c_v7easy − c_v6easy | 0.00e+00 | +0.016667 | +0.016667 | 240 | 240 | 是 |

## 5. 重点第 1–4 项明细

### 5.1 汇总字段（独立 vs 工具）

| # | 人数 | 比较 | 独立差 | 工具差 | 独立 95% CI | 工具 95% CI | 独立单侧 p | 工具单侧 p | 独立双侧 p | 工具双侧 p | 独立 Holm | 工具 Holm | 判定 |
| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| 1 | 5 | `c_v7hard − c_v2hard` | +0.062500 | +0.062500 | [+0.016667, +0.112500] | [+0.016667, +0.112500] | 0.0107422 | 0.0107422 | 0.0214844 | 0.0214844 | 0.107422 | 0.107422 | 均值较高（尚无充分证据） |
| 2 | 8 | `c_v7hard − c_v2hard` | +0.047917 | +0.047917 | [-0.002083, +0.100000] | [-0.002083, +0.100000] | 0.0897827 | 0.0897827 | 0.179565 | 0.179565 | 0.808044 | 0.808044 | 均值较高（尚无充分证据） |
| 3 | 5 | `c_v7hard − c_v6hard` | +0.004167 | +0.004167 | [-0.041667, +0.054167] | [-0.041667, +0.054167] | 0.746094 | 0.746094 | 1 | 1 | 1 | 1 | 均值较高（尚无充分证据） |
| 4 | 8 | `c_v7hard − c_v6hard` | -0.012500 | -0.012500 | [-0.079167, +0.047917] | [-0.079167, +0.047917] | 0.612793 | 0.612793 | 1 | 1 | 1 | 1 | 尚无充分证据 |

### 5.2 第 1、3 项（5 人）逐种子块宏观差（30 块，独立 vs 工具）

| seed | #1 独立 | #1 工具 | #3 独立 | #3 工具 |
| :---: | :---: | :---: | :---: | :---: |
| 786101 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786102 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786103 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786104 | +0.250000 | +0.250000 | +0.000000 | +0.000000 |
| 786105 | +0.000000 | +0.000000 | -0.250000 | -0.250000 |
| 786106 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786107 | +0.000000 | +0.000000 | -0.125000 | -0.125000 |
| 786108 | +0.250000 | +0.250000 | +0.250000 | +0.250000 |
| 786109 | +0.500000 | +0.500000 | +0.250000 | +0.250000 |
| 786110 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786111 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786112 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786113 | -0.250000 | -0.250000 | +0.000000 | +0.000000 |
| 786114 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786115 | +0.000000 | +0.000000 | -0.250000 | -0.250000 |
| 786116 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786117 | +0.250000 | +0.250000 | +0.000000 | +0.000000 |
| 786118 | +0.250000 | +0.250000 | +0.000000 | +0.000000 |
| 786119 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786120 | +0.125000 | +0.125000 | -0.250000 | -0.250000 |
| 786121 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786122 | +0.125000 | +0.125000 | -0.125000 | -0.125000 |
| 786123 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786124 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786125 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786126 | +0.125000 | +0.125000 | +0.250000 | +0.250000 |
| 786127 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786128 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786129 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 786130 | +0.250000 | +0.250000 | +0.375000 | +0.375000 |

### 5.3 第 2、4 项（8 人）逐种子块宏观差（30 块，独立 vs 工具）

| seed | #2 独立 | #2 工具 | #4 独立 | #4 工具 |
| :---: | :---: | :---: | :---: | :---: |
| 787101 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787102 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787103 | +0.125000 | +0.125000 | +0.375000 | +0.375000 |
| 787104 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787105 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787106 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787107 | +0.187500 | +0.187500 | +0.000000 | +0.000000 |
| 787108 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787109 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787110 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787111 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787112 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787113 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787114 | -0.125000 | -0.125000 | -0.625000 | -0.625000 |
| 787115 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787116 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787117 | +0.062500 | +0.062500 | +0.062500 | +0.062500 |
| 787118 | +0.250000 | +0.250000 | -0.062500 | -0.062500 |
| 787119 | +0.375000 | +0.375000 | +0.125000 | +0.125000 |
| 787120 | +0.250000 | +0.250000 | +0.000000 | +0.000000 |
| 787121 | -0.062500 | -0.062500 | -0.062500 | -0.062500 |
| 787122 | +0.437500 | +0.437500 | +0.250000 | +0.250000 |
| 787123 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787124 | +0.062500 | +0.062500 | -0.187500 | -0.187500 |
| 787125 | -0.062500 | -0.062500 | -0.437500 | -0.437500 |
| 787126 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |
| 787127 | +0.062500 | +0.062500 | +0.062500 | +0.062500 |
| 787128 | -0.312500 | -0.312500 | -0.125000 | -0.125000 |
| 787129 | +0.187500 | +0.187500 | +0.250000 | +0.250000 |
| 787130 | +0.000000 | +0.000000 | +0.000000 | +0.000000 |

### 5.4 说明

- 第 1 项（5 人 `c_v7hard − c_v2hard`）：+6.25 pp，95% CI [+1.67, +11.25] pp，单侧 p=0.01074、Holm=0.1074 → 判定「均值较高（尚无充分证据）」。
  - CI 下界>0 但 Holm≥0.05：只能写“均值较高 / 尚无充分证据”，不能写成“有统计支持”。
- 第 2 项（8 人 `c_v7hard − c_v2hard`）：+4.79 pp，95% CI [-0.21, +10.00] pp，单侧 p=0.08978、Holm=0.808 → 判定「均值较高（尚无充分证据）」。
- 第 3 项（5 人 `c_v7hard − c_v6hard`）：+0.42 pp，95% CI [-4.17, +5.42] pp，单侧 p=0.7461、Holm=1 → 判定「均值较高（尚无充分证据）」。
- 第 4 项（8 人 `c_v7hard − c_v6hard`）：-1.25 pp，95% CI [-7.92, +4.79] pp，单侧 p=0.6128、Holm=1 → 判定「尚无充分证据」。

## 6. Holm 复算

| 步 | 比较 # | 族内检验 | 原始 p | 乘数 | 校正后 p |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 1 | 5 | 单侧 | 2.08616e-07 | 14 | 2.92063e-06 |
| 2 | 6 | 单侧 | 9.71556e-06 | 13 | 0.000126302 |
| 3 | 10 | 单侧 | 0.000915527 | 12 | 0.0109863 |
| 4 | 9 | 单侧 | 0.00209045 | 11 | 0.022995 |
| 5 | 1 | 单侧 | 0.0107422 | 10 | 0.107422 |
| 6 | 2 | 单侧 | 0.0897827 | 9 | 0.808044 |
| 7 | 13 | 双侧 | 0.34375 | 8 | 1 |
| 8 | 8 | 单侧 | 0.5 | 7 | 1 |
| 9 | 4 | 单侧 | 0.612793 | 6 | 1 |
| 10 | 7 | 单侧 | 0.623047 | 5 | 1 |
| 11 | 3 | 单侧 | 0.746094 | 4 | 1 |
| 12 | 12 | 双侧 | 0.774414 | 3 | 1 |
| 13 | 11 | 双侧 | 1 | 2 | 1 |
| 14 | 14 | 双侧 | 1 | 1 | 1 |

- 与 `analysis.json` 的 14 步排序、乘数、校正值逐位一致；`holm.sensitivity_all_one_sided`（全单侧口径）亦逐位一致。

## 7. 宏观胜率、身份分项、决策耗时与三档

- 9 arm × 2 人数 的身份分项胜率、等权宏观胜率与工具逐位一致；
- 14 项 × 4 身份 的配对差与配对数逐位一致；
- 9 arm × 2 人数的 `decision_us.mean` 均值/p50/p95/max 与 `total_game_us` 汇总逐位一致；
- v7/v6/v2 三档宏观胜率、v6 三档参照相邻差、跨池敏感性 `c_v7hard − c_uniform` （supplementary，不判定）均逐位一致；
- 三档梯度结论：第 7/8 项未显著、第 9/10 项显著 → 未达标，与工具/Lead 一致。

## 8. 失败局口径与敏感性（重点）

- 失败行：18 行，全部 `ok=false`、`ticks=12000=max_ticks`、`winning_camp=""`、`focal_win=0`、`turns=inputs=events=0`、`illegal_inputs=0`（TICK_LIMIT_EXCEEDED；已与分片 `stdout_*.log`/`engine_*.log` 的 `FAILED GAME` 行及 `failed_*` 现场转储逐项核对一致）。
- **实际处理方式**：工具按“保留（不剔除）”计数，且由于配对键 `(seats,seed,focal_seat)` 两侧行都存在，这些失败行**实际参与了配对**（以 `focal_win=0` 计入），因此各比较 coverage 仍为完整块数/对数。**不是“无法配对”**。
- 受影响的比较共 8 项（配对贡献 25 处）：

| # | 人数 | 比较 | 失败行所在配对（seed/focal/臂） |
| :---: | :---: | :--- | :--- |
| 2 | 8 | `c_v7hard − c_v2hard` | seed=787117/focal=1/c_v7hard; seed=787117/focal=2/c_v2hard; seed=787118/focal=1/c_v2hard; seed=787118/focal=2/c_v2hard; seed=787118/focal=6/c_v2hard; seed=787122/focal=4/c_v2hard |
| 4 | 8 | `c_v7hard − c_v6hard` | seed=787103/focal=5/c_v6hard; seed=787103/focal=8/c_v6hard; seed=787117/focal=1/c_v7hard |
| 8 | 8 | `c_v7hard − c_v7normal` | seed=787103/focal=8/c_v7normal; seed=787117/focal=1/c_v7hard/c_v7normal |
| 9 | 5 | `c_v7normal − c_v7easy` | seed=786130/focal=2/c_v7easy |
| 10 | 8 | `c_v7normal − c_v7easy` | seed=787103/focal=8/c_v7normal; seed=787117/focal=1/c_v7normal; seed=787117/focal=6/c_v7easy; seed=787117/focal=7/c_v7easy; seed=787118/focal=7/c_v7easy; seed=787118/focal=8/c_v7easy |
| 12 | 8 | `c_v7normal − c_v6normal` | seed=787103/focal=8/c_v7normal/c_v6normal; seed=787117/focal=1/c_v7normal |
| 13 | 5 | `c_v7easy − c_v6easy` | seed=786130/focal=2/c_v7easy |
| 14 | 8 | `c_v7easy − c_v6easy` | seed=787117/focal=6/c_v7easy/c_v6easy; seed=787117/focal=7/c_v7easy/c_v6easy; seed=787118/focal=7/c_v7easy; seed=787118/focal=8/c_v7easy |

- **敏感性复算（剔除两侧任一失败的配对，14 项与 Holm 全部重算）**：判定变化 0 项。


剔除后受影响比较明细：

| # | 人数 | 比较 | 主口径差 | 剔除后差 | 主 Holm | 剔除后 Holm | 主判定 | 剔除后判定 | 块数 | 跳过配对 |
| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :--- | :--- | :---: | :---: |
| 2 | 8 | c_v7hard − c_v2hard | +4.79 pp | +3.17 pp | 0.808 | 1 | mean_only | mean_only | 30 | 6 |
| 4 | 8 | c_v7hard − c_v6hard | -1.25 pp | -1.46 pp | 1 | 1 | no_evidence | no_evidence | 30 | 3 |
| 8 | 8 | c_v7hard − c_v7normal | -2.08 pp | -1.94 pp | 1 | 1 | no_evidence | no_evidence | 30 | 2 |
| 9 | 5 | c_v7normal − c_v7easy | +11.67 pp | +11.67 pp | 0.02299 | 0.02299 | strong_positive | strong_positive | 30 | 1 |
| 10 | 8 | c_v7normal − c_v7easy | +13.54 pp | +14.95 pp | 0.01099 | 0.01099 | strong_positive | strong_positive | 30 | 6 |
| 12 | 8 | c_v7normal − c_v6normal | +1.46 pp | +1.67 pp | 1 | 1 | mean_only | mean_only | 30 | 2 |
| 13 | 5 | c_v7easy − c_v6easy | -2.92 pp | -2.92 pp | 1 | 1 | no_evidence | no_evidence | 30 | 1 |
| 14 | 8 | c_v7easy − c_v6easy | +1.67 pp | +2.08 pp | 1 | 1 | mean_only | mean_only | 30 | 4 |

- 口径意见：按契约 2.4（“保留记录，不补种子、不剔除”），正式报告（工具默认口径 T）**保留**失败局是合规的；但应在报告/结论中明确“失败局以 `focal_win=0` 参与配对”，避免被误读为“无法配对/已剔除”。如更保守，可将“剔除失败配对”（Rule P）作为敏感性口径并列报告（本复核已验证其判定不变）。
- 另注：`analytics_merge.json` 的 `failed_task_keys[].error` 为空字符串，而分片日志显示 `TICK_LIMIT_EXCEEDED`；`merge.engine` 也是空字符串——两者都只是元数据缺口，不影响统计。

### 8.6 外部敏感性规则核对（`paired_both_rules.json`，Rule P：剔除含非完成局的配对）

- 文件：`.local\DeepSeekR7_20261019\validation_run_v8\paired_both_rules.json`（schema `ds-r8-paired-both-rules-1`；其标注 primary=`drop pairs with a non-completed game (pre-registered)`，sensitivity=`non-completed row counts as focal loss (analysis tool default)`）。
- 本复核用独立实现重算 Rule P（块宏观差/符号检验/配对数/剔除配对集/身份配对差）与文件 `pre_registered` 逐项对比：全部一致；文件 `tool_default` 与本复核主口径（T）也逐项一致。
- **Rule P 下 14 项判定与主口径相比变化 0 项**；点估计最大变化 **+1.62 pp（第 2 项）**。
- 口径命名说明：`paired_both.py` 把 Rule P 标为“pre-registered”、把工具默认 T 标为“sensitivity”；但契约 2.4 原文是“保留记录，不补种子、不剔除”，正式报告采用 T 更贴合字面口径。两种口径判定完全一致，本复核建议正式结论只采用一个口径并在脚注说明另一个。

| # | 人数 | 比较 | T 均值 | P 均值 | Δ(T−P) | P 剔除配对数 | T 判定 | P 判定 | 与文件一致 |
| :---: | :---: | :--- | :---: | :---: | :---: | :---: | :--- | :--- | :---: |
| 1 | 5 | c_v7hard − c_v2hard | +6.25 pp | +6.25 pp | +0.00 pp | 0 | mean_only | mean_only | 是 |
| 2 | 8 | c_v7hard − c_v2hard | +4.79 pp | +3.17 pp | +1.62 pp | 6 | mean_only | mean_only | 是 |
| 3 | 5 | c_v7hard − c_v6hard | +0.42 pp | +0.42 pp | +0.00 pp | 0 | mean_only | mean_only | 是 |
| 4 | 8 | c_v7hard − c_v6hard | -1.25 pp | -1.46 pp | +0.21 pp | 3 | no_evidence | no_evidence | 是 |
| 5 | 5 | c_v7vsuni − c_uniform | +32.50 pp | +32.50 pp | +0.00 pp | 0 | strong_positive | strong_positive | 是 |
| 6 | 8 | c_v7vsuni − c_uniform | +26.67 pp | +26.67 pp | +0.00 pp | 0 | strong_positive | strong_positive | 是 |
| 7 | 5 | c_v7hard − c_v7normal | -0.42 pp | -0.42 pp | +0.00 pp | 0 | no_evidence | no_evidence | 是 |
| 8 | 8 | c_v7hard − c_v7normal | -2.08 pp | -1.94 pp | -0.14 pp | 2 | no_evidence | no_evidence | 是 |
| 9 | 5 | c_v7normal − c_v7easy | +11.67 pp | +11.67 pp | +0.00 pp | 1 | strong_positive | strong_positive | 是 |
| 10 | 8 | c_v7normal − c_v7easy | +13.54 pp | +14.95 pp | -1.41 pp | 6 | strong_positive | strong_positive | 是 |
| 11 | 5 | c_v7normal − c_v6normal | +1.25 pp | +1.25 pp | +0.00 pp | 0 | mean_only | mean_only | 是 |
| 12 | 8 | c_v7normal − c_v6normal | +1.46 pp | +1.67 pp | -0.21 pp | 2 | mean_only | mean_only | 是 |
| 13 | 5 | c_v7easy − c_v6easy | -2.92 pp | -2.92 pp | +0.00 pp | 1 | no_evidence | no_evidence | 是 |
| 14 | 8 | c_v7easy − c_v6easy | +1.67 pp | +2.08 pp | -0.42 pp | 4 | mean_only | mean_only | 是 |

### 8.7 `report.md §8.3` 失败明细与 `failure_attribution.json` 对应

- `failure_attribution.json`：`.local\DeepSeekR7_20261019\validation_run_v8\failure_attribution.json`，schema `ds-r8-failure-attribution-1`，failed_games=18，stalled_policy_version_counts={'2': 18}；本复核按 `record` 文件名解析出 (arm, seats, seed, focal_seat) 后与 `report.md §8.3`、`analysis.json` 失败记录三方比对。
- 结论：§8.3 的 18 行与归属文件完全对应；与 `analysis.json` 失败记录一致；与 `failed_*.json` 现场转储一致。

| arm | 人数 | seed | 焦点席位 | 焦点策略 | total_inputs | stalled_policy_version | stalled_seat |
| :--- | :---: | :---: | :---: | :--- | :---: | :---: | :---: |
| `c_v7easy` | 5 | 786130 | 2 | v7_easy | 12000 | 2 | 3 |
| `c_v6hard` | 8 | 787103 | 5 | v6_hard | 12000 | 2 | 1 |
| `c_v6hard` | 8 | 787103 | 8 | v6_hard | 12000 | 2 | 1 |
| `c_v6normal` | 8 | 787103 | 8 | v6_normal | 12000 | 2 | 1 |
| `c_v7normal` | 8 | 787103 | 8 | v7_normal | 12000 | 2 | 1 |
| `c_v7hard` | 8 | 787117 | 1 | v7_hard | 12000 | 2 | 2 |
| `c_v7normal` | 8 | 787117 | 1 | v7_normal | 12000 | 2 | 2 |
| `c_v2hard` | 8 | 787117 | 2 | v2_hard | 12000 | 2 | 2 |
| `c_v6easy` | 8 | 787117 | 6 | v6_easy | 12000 | 2 | 2 |
| `c_v7easy` | 8 | 787117 | 6 | v7_easy | 12000 | 2 | 2 |
| `c_v6easy` | 8 | 787117 | 7 | v6_easy | 12000 | 2 | 2 |
| `c_v7easy` | 8 | 787117 | 7 | v7_easy | 12000 | 2 | 2 |
| `c_v2hard` | 8 | 787118 | 1 | v2_hard | 12000 | 2 | 1 |
| `c_v2hard` | 8 | 787118 | 2 | v2_hard | 12000 | 2 | 1 |
| `c_v2hard` | 8 | 787118 | 6 | v2_hard | 12000 | 2 | 1 |
| `c_v7easy` | 8 | 787118 | 7 | v7_easy | 12000 | 2 | 1 |
| `c_v7easy` | 8 | 787118 | 8 | v7_easy | 12000 | 2 | 1 |
| `c_v2hard` | 8 | 787122 | 4 | v2_hard | 12000 | 2 | 6 |

## 9. report.md 与 analysis.json 一致性抽查

- 第 1 节 14 行表格：独立解析并与 `analysis.json` 比对，问题 0 行；
- 第 4 节四身份配对差表：问题 0 项；
- 第 8.3 节失败明细：18 行；第 8.2 节缺失声明、报告头总数/失败数均一致；
- 报告结论“三档梯度未达标、退化检查 0 项”与 `analysis.json` 一致。

## 10. 附录 A：数据源校验明细

| 检查项 | 结果 | 说明 |
| :--- | :---: | :--- |
| 计划文件 sha256 == merge/shards/analysis 内嵌 plan_sha256 | PASS | a21507d4f507da21… |
| 内嵌 plan 与计划文件逐字段一致（merge + 4 shards） | PASS |  |
| 计划 validation 5/8 人各 30 个连续种子块 | PASS | 5人 30 块 / 8人 30 块；5人首末 786101–786130，8人首末 787101–787130 |
| 计划 9 个 arm_id 与契约 2.1 一致 | PASS |  |
| merge schema/stage | PASS | ds-r7-experiment-results-1 / validation |
| merge 总行数 == 计划期望任务数（3510） | PASS | 3510 |
| merge failures/completed/timeouts/illegal 自洽 | PASS | failures=18 completed=3492 |
| merge 声明 4 个分片 | PASS | 4 |
| merge 注记说明未产出 results.json 的原因（预注册 failures>0 协议） | PASS | Lead-side analytics merge of the kept shard files. The scheduler intentionally d |
| 任务键唯一 | PASS | unique=3510 |
| 任务集合 == 计划推导的期望任务集 | PASS | 期望 3510 / 实际 3510，差集 0 |
| 分片 0 元数据/逐局计数自洽 | PASS |  |
| 分片 1 元数据/逐局计数自洽 | PASS |  |
| 分片 2 元数据/逐局计数自洽 | PASS |  |
| 分片 3 元数据/逐局计数自洽 | PASS |  |
| 分片游戏键互不重叠 | PASS |  |
| 分片游戏行与 merge 逐字段一致（4 分片并集 == analytics_merge） | PASS | 按 (seats,seed,focal_seat,arm_id) 对齐全部字段 |
| merge.shard_rows 与 4 个分片逐项一致 | PASS |  |
| 行内不变量（comparison==arm_id / 身份合法 / 策略匹配 / 完全配对身份一致） | PASS | 异常行 0，身份不一致 0 |
| 完成局 focal_win == (winning_camp == focal_camp) 且 ticks 合法 | PASS | 3492 局 |
| 18 行失败明细：TICK_LIMIT（ticks=12000，无 winner，focal_win=0） | PASS | 18 行 |
| merge.failed_task_keys 与失败行一一对应 | PASS | [(5, 786130, 2, 'c_v7easy'), (8, 787103, 5, 'c_v6hard'), (8, 787103, 8, 'c_v6hard'), (8, 787103, 8, 'c_v6normal'), (8, 787103, 8, 'c_v7normal'), (8, 787117, 1, 'c_v7hard'), (8, 787117, 1, 'c_v7normal'), (8, 787117, 2, 'c_v2hard'), (8, 787117, 6, 'c_v6easy'), (8, 787117, 6, 'c_v7easy'), (8, 787117, 7, 'c_v6easy'), (8, 787117, 7, 'c_v7easy'), (8, 787118, 1, 'c_v2hard'), (8, 787118, 2, 'c_v2hard'), (8, 787118, 6, 'c_v2hard'), (8, 787118, 7, 'c_v7easy'), (8, 787118, 8, 'c_v7easy'), (8, 787122, 4, 'c_v2hard')] |
| execution.json：4 分片均完成、无超时、期望 3510 任务 | PASS |  |
| 分片返回码与失败数一致（有失败→rc!=0，失败分片数仍为 0） | PASS | return_codes=[1, 1, 1, 1] failures_per_shard=[7, 6, 4, 1] |
| execution.json 记录 merge 被拒（failures>0 → 不产出 results.json） | PASS | {'attempted': True, 'return_code': 1, 'results_file': None} |
| merge.engine 字段为空（非阻塞元数据缺口，分片 engine 均为 '4.7.2-stable (official)'） | PASS | 仅记录，不影响统计 |
| 分片日志 FAILED GAME 行与失败明细一一对应（err=TICK_LIMIT_EXCEEDED） | PASS | 日志中 18 行 / 明细 18 行 |
| 每个失败任务都有 failed_* 现场转储文件 | PASS | 18 个转储；缺 [] |
| 独立重建 3510 行且与 merge 逐字段一致 | PASS |  |
| 失败行参与配对（非“无法配对”）：相关比较的配对局数仍为完整（块数×人数） | PASS | 含失败行的配对贡献 25 处 |
| 工具 coverage.paired_blocks 全部 块数/块数、total_pairs 全部 块数×人数（失败局未被剔除） | PASS |  |
| report.md §8.3 失败局明细表列出全部失败行 | PASS | 表内 18 行 / 期望 18 行 |

### 4 个分片与 merge 元数据

| 分片 | 局数 | 失败 | 非法 | elapsed_s | plan_sha 一致 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 0 | 891 | 7 | 0 | 3241.02 | 是 |
| 1 | 891 | 6 | 0 | 2815.14 | 是 |
| 2 | 864 | 4 | 0 | 3015.76 | 是 |
| 3 | 864 | 1 | 0 | 2915.08 | 是 |

### 4 行失败明细

| arm | 人数 | seed | 焦点席位 | 身份 | ticks | focal_win | winning_camp |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| c_v7hard | 8 | 787117 | 1 | rebel | 12000 | 0 | （空） |
| c_v7normal | 8 | 787117 | 1 | rebel | 12000 | 0 | （空） |
| c_v2hard | 8 | 787117 | 2 | loyalist | 12000 | 0 | （空） |
| c_v7easy | 8 | 787117 | 6 | loyalist | 12000 | 0 | （空） |
| c_v6easy | 8 | 787117 | 6 | loyalist | 12000 | 0 | （空） |
| c_v7easy | 8 | 787117 | 7 | spy | 12000 | 0 | （空） |
| c_v6easy | 8 | 787117 | 7 | spy | 12000 | 0 | （空） |
| c_v2hard | 8 | 787118 | 1 | loyalist | 12000 | 0 | （空） |
| c_v2hard | 8 | 787118 | 2 | rebel | 12000 | 0 | （空） |
| c_v2hard | 8 | 787118 | 6 | lord | 12000 | 0 | （空） |
| c_v7easy | 8 | 787118 | 7 | rebel | 12000 | 0 | （空） |
| c_v7easy | 8 | 787118 | 8 | loyalist | 12000 | 0 | （空） |
| c_v2hard | 8 | 787122 | 4 | rebel | 12000 | 0 | （空） |
| c_v6hard | 8 | 787103 | 5 | lord | 12000 | 0 | （空） |
| c_v6hard | 8 | 787103 | 8 | spy | 12000 | 0 | （空） |
| c_v7normal | 8 | 787103 | 8 | spy | 12000 | 0 | （空） |
| c_v6normal | 8 | 787103 | 8 | spy | 12000 | 0 | （空） |
| c_v7easy | 5 | 786130 | 2 | rebel | 12000 | 0 | （空） |

### 剔除失败配对的敏感性对照（仅列受影响比较）

| # | 人数 | 比较 | 主口径差 | 剔除后差 | 主 Holm | 剔除后 Holm | 主判定 | 剔除后判定 | 块数 | 跳过配对数 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 2 | 8 | c_v7hard − c_v2hard | +4.79 pp | +3.17 pp | 0.808 | 1 | mean_only | mean_only | 30 | 6 |
| 4 | 8 | c_v7hard − c_v6hard | -1.25 pp | -1.46 pp | 1 | 1 | no_evidence | no_evidence | 30 | 3 |
| 8 | 8 | c_v7hard − c_v7normal | -2.08 pp | -1.94 pp | 1 | 1 | no_evidence | no_evidence | 30 | 2 |
| 9 | 5 | c_v7normal − c_v7easy | +11.67 pp | +11.67 pp | 0.02299 | 0.02299 | strong_positive | strong_positive | 30 | 1 |
| 10 | 8 | c_v7normal − c_v7easy | +13.54 pp | +14.95 pp | 0.01099 | 0.01099 | strong_positive | strong_positive | 30 | 6 |
| 12 | 8 | c_v7normal − c_v6normal | +1.46 pp | +1.67 pp | 1 | 1 | mean_only | mean_only | 30 | 2 |
| 13 | 5 | c_v7easy − c_v6easy | -2.92 pp | -2.92 pp | 1 | 1 | no_evidence | no_evidence | 30 | 1 |
| 14 | 8 | c_v7easy − c_v6easy | +1.67 pp | +2.08 pp | 1 | 1 | mean_only | mean_only | 30 | 4 |

## 11. 附录 B：全部检查结果

| 章节 | 检查项 | 结果 | 说明 |
| :--- | :--- | :---: | :--- |
| 数据源与任务表校验 | 计划文件 sha256 == merge/shards/analysis 内嵌 plan_sha256 | PASS | a21507d4f507da21… |
| 数据源与任务表校验 | 内嵌 plan 与计划文件逐字段一致（merge + 4 shards） | PASS |  |
| 数据源与任务表校验 | 计划 validation 5/8 人各 30 个连续种子块 | PASS | 5人 30 块 / 8人 30 块；5人首末 786101–786130，8人首末 787101–787130 |
| 数据源与任务表校验 | 计划 9 个 arm_id 与契约 2.1 一致 | PASS |  |
| 数据源与任务表校验 | merge schema/stage | PASS | ds-r7-experiment-results-1 / validation |
| 数据源与任务表校验 | merge 总行数 == 计划期望任务数（3510） | PASS | 3510 |
| 数据源与任务表校验 | merge failures/completed/timeouts/illegal 自洽 | PASS | failures=18 completed=3492 |
| 数据源与任务表校验 | merge 声明 4 个分片 | PASS | 4 |
| 数据源与任务表校验 | merge 注记说明未产出 results.json 的原因（预注册 failures>0 协议） | PASS | Lead-side analytics merge of the kept shard files. The scheduler intentionally d |
| 数据源与任务表校验 | 任务键唯一 | PASS | unique=3510 |
| 数据源与任务表校验 | 任务集合 == 计划推导的期望任务集 | PASS | 期望 3510 / 实际 3510，差集 0 |
| 数据源与任务表校验 | 分片 0 元数据/逐局计数自洽 | PASS |  |
| 数据源与任务表校验 | 分片 1 元数据/逐局计数自洽 | PASS |  |
| 数据源与任务表校验 | 分片 2 元数据/逐局计数自洽 | PASS |  |
| 数据源与任务表校验 | 分片 3 元数据/逐局计数自洽 | PASS |  |
| 数据源与任务表校验 | 分片游戏键互不重叠 | PASS |  |
| 数据源与任务表校验 | 分片游戏行与 merge 逐字段一致（4 分片并集 == analytics_merge） | PASS | 按 (seats,seed,focal_seat,arm_id) 对齐全部字段 |
| 数据源与任务表校验 | merge.shard_rows 与 4 个分片逐项一致 | PASS |  |
| 数据源与任务表校验 | 行内不变量（comparison==arm_id / 身份合法 / 策略匹配 / 完全配对身份一致） | PASS | 异常行 0，身份不一致 0 |
| 数据源与任务表校验 | 完成局 focal_win == (winning_camp == focal_camp) 且 ticks 合法 | PASS | 3492 局 |
| 数据源与任务表校验 | 18 行失败明细：TICK_LIMIT（ticks=12000，无 winner，focal_win=0） | PASS | 18 行 |
| 数据源与任务表校验 | merge.failed_task_keys 与失败行一一对应 | PASS | [(5, 786130, 2, 'c_v7easy'), (8, 787103, 5, 'c_v6hard'), (8, 787103, 8, 'c_v6hard'), (8, 787103, 8, 'c_v6normal'), (8, 787103, 8, 'c_v7normal'), (8, 787117, 1, 'c_v7hard'), (8, 787117, 1, 'c_v7normal'), (8, 787117, 2, 'c_v2hard'), (8, 787117, 6, 'c_v6easy'), (8, 787117, 6, 'c_v7easy'), (8, 787117, 7, 'c_v6easy'), (8, 787117, 7, 'c_v7easy'), (8, 787118, 1, 'c_v2hard'), (8, 787118, 2, 'c_v2hard'), (8, 787118, 6, 'c_v2hard'), (8, 787118, 7, 'c_v7easy'), (8, 787118, 8, 'c_v7easy'), (8, 787122, 4, 'c_v2hard')] |
| 数据源与任务表校验 | execution.json：4 分片均完成、无超时、期望 3510 任务 | PASS |  |
| 数据源与任务表校验 | 分片返回码与失败数一致（有失败→rc!=0，失败分片数仍为 0） | PASS | return_codes=[1, 1, 1, 1] failures_per_shard=[7, 6, 4, 1] |
| 数据源与任务表校验 | execution.json 记录 merge 被拒（failures>0 → 不产出 results.json） | PASS | {'attempted': True, 'return_code': 1, 'results_file': None} |
| 数据源与任务表校验 | merge.engine 字段为空（非阻塞元数据缺口，分片 engine 均为 '4.7.2-stable (official)'） | PASS | 仅记录，不影响统计 |
| 数据源与任务表校验 | 分片日志 FAILED GAME 行与失败明细一一对应（err=TICK_LIMIT_EXCEEDED） | PASS | 日志中 18 行 / 明细 18 行 |
| 数据源与任务表校验 | 每个失败任务都有 failed_* 现场转储文件 | PASS | 18 个转储；缺 [] |
| 数据源与任务表校验 | 独立重建 3510 行且与 merge 逐字段一致 | PASS |  |
| 14 项独立复算对比 | 14 项 block 差列表/CI/符号 p/Holm/判定逐位一致 | PASS |  |
| 二次独立实现（pandas）交叉验证 | pandas merge/groupby 实现与工具 14 项块差/点估计/配对数逐位一致 | PASS |  |
| 宏观与身份分项复核 | 9 arm × 2 人数 身份分项与宏观胜率逐位一致 | PASS |  |
| 宏观与身份分项复核 | 14 项 × 4 身份 配对差/配对数逐位一致 | PASS | 不一致 0 项 |
| Holm 与三档梯度复核 | Holm 14 步排序/乘数/校正 p 逐位一致 | PASS | 不一致 0 步 |
| Holm 与三档梯度复核 | 全单侧敏感性 Holm 逐位一致 | PASS |  |
| Holm 与三档梯度复核 | v7/v6/v2 三档宏观胜率逐位一致 | PASS |  |
| Holm 与三档梯度复核 | v6 三档参照相邻差（点估计/CI）逐位一致 | PASS |  |
| Holm 与三档梯度复核 | 跨池敏感性（c_v7hard − c_uniform，offset 900）逐位一致 | PASS |  |
| Holm 与三档梯度复核 | 三档梯度结论一致（未达标） | PASS | 独立=False 工具=False；第7-10项={7: 'no_evidence', 8: 'no_evidence', 9: 'strong_positive', 10: 'strong_positive'} |
| 决策耗时复核 | 9 arm × 2 人数 决策耗时/总时长汇总逐位一致 | PASS | 不一致 0 项 |
| 总计与失败记录核对 | analysis.json totals 与独立重建一致（3510/18/3492/0/0 + 18 条失败记录） | PASS |  |
| 总计与失败记录核对 | analysis.json source.sha256 == analytics_merge.json sha256 | PASS | 84081fc8327743af… |
| 总计与失败记录核对 | analysis.json source.path 指向 analytics_merge.json | PASS | .local\DeepSeekR7_20261019\validation_run_v8\analytics_merge.json |
| 失败局处理口径 | 失败行参与配对（非“无法配对”）：相关比较的配对局数仍为完整（块数×人数） | PASS | 含失败行的配对贡献 25 处 |
| 失败局处理口径 | 工具 coverage.paired_blocks 全部 块数/块数、total_pairs 全部 块数×人数（失败局未被剔除） | PASS |  |
| 失败局处理口径 | report.md §8.3 失败局明细表列出全部失败行 | PASS | 表内 18 行 / 期望 18 行 |
| 失败局敏感性（剔除失败配对） | 剔除失败配对后 14 项判定不变 | PASS | 判定变化 0 项；需说明的点估计变化项 6 |
| 外部敏感性规则核对（paired_both_rules） | 文件可解析：schema/14 行 | PASS | ds-r8-paired-both-rules-1 / 14 行 |
| 外部敏感性规则核对（paired_both_rules） | Rule P 复算与文件 pre_registered 逐项一致（均值/块/符号/p/配对数/剔除集/身份差） | PASS | 不一致 0 项 |
| 外部敏感性规则核对（paired_both_rules） | Rule P 下 14 项判定与主口径相比变化 0 项 | PASS | 变化项 [] |
| 外部敏感性规则核对（paired_both_rules） | Rule P 最大点估计变化 = +1.62 pp 且位于第 2 项 | PASS | 最大 |Δ|=1.62 pp @ 第 2 项（Δ=+1.62 pp） |
| §8.3 失败明细与 failure_attribution 对应 | failure_attribution 18 行、record 可解析、stalled_policy_version 全为 2 且 total_inputs=12000 | PASS | 18 行，解析失败 0 |
| §8.3 失败明细与 failure_attribution 对应 | failure_attribution 的 (arm,seats,seed,focal_seat) == analysis.json 失败记录 | PASS | 归属 18 / 工具 18 |
| §8.3 失败明细与 failure_attribution 对应 | report.md §8.3 的 18 行 == failure_attribution（完全对应） | PASS | 报告 18 行 / 归属 18 行 |
| §8.3 失败明细与 failure_attribution 对应 | report.md §8.3 == analysis.json 失败记录 | PASS | 18 行 |
| §8.3 失败明细与 failure_attribution 对应 | failure_attribution.record 文件名集合 == 现场转储 failed_*.json | PASS | 18 个转储 |
| report.md 与 analysis.json 一致性抽查 | 第 1 节 14 行表格齐全 | PASS | 14 行 |
| report.md 与 analysis.json 一致性抽查 | 第 1 节 14 行数值/判定与 analysis.json 一致 | PASS | 问题 0 行 |
| report.md 与 analysis.json 一致性抽查 | 第 4 节 5 人身份配对差表行数 = 7 | PASS | 7 行 |
| report.md 与 analysis.json 一致性抽查 | 第 4 节 8 人身份配对差表行数 = 7 | PASS | 7 行 |
| report.md 与 analysis.json 一致性抽查 | 第 4 节四身份配对差/配对数与 analysis.json 一致 | PASS | 问题 0 项 |
| report.md 与 analysis.json 一致性抽查 | 第 4 节内奸分项表（14 行）与 analysis.json 一致 | PASS | 14 行，问题 0 |
| report.md 与 analysis.json 一致性抽查 | 报告头总数/失败数正确 | PASS | 总对局数: 3510；ok 失败: 18；非法决策: 0 |
| report.md 与 analysis.json 一致性抽查 | 报告第 8.2 节缺失信息与数据状态一致 | PASS | 无缺失声明 |
| report.md 与 analysis.json 一致性抽查 | 报告三档梯度结论与 analysis.json 一致 | PASS | 工具梯度=False |
| report.md 与 analysis.json 一致性抽查 | 报告退化检查结论与 analysis.json 一致 | PASS | strong_negative=0，期望措辞包含“未发现” |

## 12. 复现命令

```powershell
C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe .local\DeepSeekR7_20261019\validation_analysis\independent_recompute.py
```

