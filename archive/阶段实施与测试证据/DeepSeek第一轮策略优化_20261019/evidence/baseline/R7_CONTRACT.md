# DeepSeek R7 策略优化轮 — 工作契约（预注册，2026-10-19）

本文件是本轮所有实验、统计与交付的公共同口径。**在开始任何对照实验之前写入**；除明确标注“开发期”的内容外，
比较集合、样本规模、种子、统计方法与判定标准不得在看到结果后修改。

## 0. 环境事实（接手核实，2026-10-19）

| 项 | 值 |
| --- | --- |
| 工作树 | `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project` |
| 分支 | `codex/project-development4` |
| HEAD | `46af8197ee967371a81ce74f1ae4c0a40dfe453c` |
| 未提交修改 | 59 项（15 个已跟踪修改 + 未跟踪交付/工具/测试），见 `.local/DeepSeekR7_20261019/git_status_baseline.txt` 与 `tracked_diff_baseline.patch` |
| 全工程指纹 | `.local/DeepSeekR7_20261019/fingerprint_baseline_v6.json`（6204 个文件，tree_sha256 `c07e7bf4db4777e9e5f121364ed9b9a3fe848ec588a5859d2b265fc9c3460f5f`） |
| 接手 v6 控制器 | `src/ai/controllers/difficulty_ai_controller.gd` sha256 `3AF1F571A9EE234F01AB296D9D31560B0D6498872E8A0789E54ABF6DF8FBB81C`（policy `difficulty-visible:6`） |
| 冻结 v6 副本 | `archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/frozen_v6_difficulty_ai_controller.gd`（同 sha256） |
| 冻结 v2 副本 | `archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/baseline_materials/v2_baseline_difficulty_ai_controller.gd` sha256 `1796531257B531CE3B25A3D32A80BE9203563BC95608F987A12863DB46C259F8` |
| Godot | `D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64.exe`（直接启动真实引擎，`--headless`） |
| 真实引擎直启 | 已验证可行：stdout/`--log-file` 正常，`quit(0)` 退出码正常 |
| 资源控制 | `ctypes` `SetPriorityClass(BELOW_NORMAL)` + `SetProcessAffinityMask` 在真实引擎 PID 上成功回读（Python `PriorityClass` 属性会被拒绝，不要用） |
| 已知环境噪声 | 每次启动均有 `ERROR: Failed to read the root certificate store.`（`os_windows.cpp:2582`）。这是当前沙箱读不到系统证书库导致的环境噪声，在本轮任何一次启动中都可复现，**不属于脚本/解析/编译/非法调用错误**；日志扫描需单列并排除该固定签名。 |

### 引擎直启与入口进程

本轮**不再使用** `Godot_v4.7.2-stable_win64_console.exe` 入口（上一轮观察到它会再起引擎子进程）。
调度器直接 `subprocess.Popen` 真实引擎 `Godot_v4.7.2-stable_win64.exe`，因此被采样/设置的 PID **就是实际引擎 PID**，
并在运行中回读优先级与亲和性，另存一份“运行中 Godot 进程全表”采样作为交叉证明。

## 1. 策略版本与冻结材料

- 接手基线：`difficulty-visible:6`（冻结副本，文件见上）。**旧 v2 基线保留**，不动。
- 本轮新策略：`difficulty-visible:7`（版本号在行为变化后递增）。冻结后不得再改；如需继续调参必须先另立验证集。
- 历史 v3/v4/v5 存档保持原状，`controller_registry` 的旧存档兼容分支不得删除。
- 本轮为 v6 增加恢复分支（`ver == "6"` → 冻结副本），使旧存档仍可恢复。
- 禁止修改 `archive/独立审计与策略返修/**`、`docs/技术架构与阶段交接/**` 内既有证据与基线材料。

## 2. 实验设计（预注册）

### 2.1 对照臂（每个种子 × 每个焦点席位执行 9 局）

对手池：除 `vs_uniform` 外一律为 **v2 普通**（`v2_normal`，冻结旧普通策略），保持与上一轮可比。

| arm_id | 焦点策略 | 对手池 | 用途 |
| --- | --- | --- | --- |
| `c_v2hard` | `v2_hard` | `v2_normal` | 最初 v2 旧困难基线 |
| `c_v6hard` | `v6_hard` | `v2_normal` | 接手时冻结 v6 困难 |
| `c_v7hard` | `v7_hard` | `v2_normal` | 新困难（同时用于三档梯度） |
| `c_uniform` | `uniform` | `uniform` | 随机对照（随机对手池，与上一轮口径一致） |
| `c_v7vsuni` | `v7_hard` | `uniform` | 新困难对随机 |
| `c_v7normal` | `v7_normal` | `v2_normal` | 新普通（三档 + 对 v6 退化检查） |
| `c_v7easy` | `v7_easy` | `v2_normal` | 新简单（三档 + 对 v6 退化检查） |
| `c_v6normal` | `v6_normal` | `v2_normal` | v6 普通（退化对照） |
| `c_v6easy` | `v6_easy` | `v2_normal` | v6 简单（退化对照） |

同一 (seats, seed) 下所有臂使用**同一武将池洗牌、同一焦点席位**，即完全配对。

### 2.2 种子（预先固定，不得替换）

| 阶段 | 5 人 | 8 人 |
| --- | --- | --- |
| `dev`（开发迭代，可反复使用） | 741001–741010 | 742001–742010 |
| `pilot`（最终策略冒烟） | 751001–751003 | 752001–752003 |
| `validation`（**冻结后一次性运行，运行前不得使用**） | 783101–783130（30 块） | 784101–784130（30 块） |

validation 每块 = 9 臂 × 席位（5 或 8）= 每种子 45 / 72 局；总计 30×(45+72) = **3510 局**。

辨别能力（开跑前声明）：按上一轮同口径的种子块标准差（5 人约 0.15、8 人约 0.10），
30 个种子块的配对宏观差 95% Bootstrap 区间半宽约为 5 人 ±5.5 个百分点、8 人 ±3.6 个百分点；
即本轮可稳定分辨约 6 个百分点以上的真实差异，更小的差异只能报告为“均值方向 + 无统计支持”。

### 2.3 比较集合与统计（多重比较校正）

配对指标：同一 (seats, seed, focal) 下两臂的 `focal_win` 之差；种子块内按身份分别取均值后再对四身份等权平均，
得到该种子块的宏观差（macro difference）。区间用按种子块重采样的 95% Bootstrap（10000 次，
`bootstrap_seed = 20261019 + seats + 偏移`）。显著性用**单侧符号检验**（对预声明方向）。

预声明比较集合（14 项，Holm 校正覆盖全部 14 项）：

| # | 人数 | 比较 | 预声明方向 | 判定用途 |
| --- | --- | --- | --- | --- |
| 1 | 5 | `v7_hard − v2_hard` | >0 | 对最初旧策略提升 |
| 2 | 8 | `v7_hard − v2_hard` | >0 | 同上 |
| 3 | 5 | `v7_hard − v6_hard` | >0 | 对接手 v6 提升 |
| 4 | 8 | `v7_hard − v6_hard` | >0 | 同上 |
| 5 | 5 | `v7_hard − uniform` | >0 | 对随机优势 |
| 6 | 8 | `v7_hard − uniform` | >0 | 同上 |
| 7 | 5 | `v7_hard − v7_normal` | >0 | 三档相邻差（困难>普通） |
| 8 | 8 | `v7_hard − v7_normal` | >0 | 同上 |
| 9 | 5 | `v7_normal − v7_easy` | >0 | 三档相邻差（普通>简单） |
| 10 | 8 | `v7_normal − v7_easy` | >0 | 同上 |
| 11 | 5 | `v7_normal − v6_normal` | >0（报告双侧） | 普通档退化检查 |
| 12 | 8 | `v7_normal − v6_normal` | >0（报告双侧） | 同上 |
| 13 | 5 | `v7_easy − v6_easy` | >0（报告双侧） | 简单档退化检查 |
| 14 | 8 | `v7_easy − v6_easy` | >0（报告双侧） | 同上 |

判定用语（严格区分）：

- **均值较高**：只报告点估计，不作结论。
- **有统计支持**：95% Bootstrap 区间下界 > 0 **且** Holm 校正后 p < 0.05。
- **尚无充分证据**：区间跨 0 或校正后 p ≥ 0.05。不得写成“策略相同”或“必然退化”。
- **实质退化**：11–14 项中，配对的宏观差 95% 区间上界 < 0 且 Holm p < 0.05（即显著下降），或点估计 ≤ −5 个百分点并显著。
- 三档梯度达标：第 7/8 项与第 9/10 项**同时**满足“有统计支持”。

同时必须报告（不参与上述 14 项判定）：四身份分项胜率、三档样本均值与相邻差值、决策耗时（`decision_us.mean` 分布）、
失败/超时/非法决策计数、日志扫描结果、真实引擎 PID/优先级/亲和性读数。

### 2.4 失败与超时处理

- `max_ticks_per_game = 12000`；达到上限计为失败，保留记录，不补种子、不剔除。
- 单个分片超时上限 3600 秒（墙钟），超时则杀进程树、记 `timeout=true`，该分片结果不得参与合并成功判定。
- 任何失败必须原样保留并单列；不得用“重跑覆盖”的方式抹掉。

## 3. 工具契约（本轮新增，不动已验收的旧工具）

已验收的旧工具（`tools/run_parallel_experiment.py`、`tools/headless/run_f6_bot_experiment.gd`、
`tools/analyze_f6_bot_experiment.py`、`tools/test_merge_validation.py` 等）**保持原样**，
本轮新增独立脚本，不重写其合并/残留清理逻辑。

### 3.1 计划文件 schema `ds-r7-experiment-plan-1`

```json
{
  "schema": "ds-r7-experiment-plan-1",
  "name": "...",
  "declared_utc": "...",
  "max_ticks_per_game": 12000,
  "analysis": {"bootstrap_repetitions": 10000, "bootstrap_seed": 20261019, "confidence_level": 0.95},
  "arms": [{"arm_id": "c_v2hard", "focal_policy": "v2_hard", "opponent_policy": "v2_normal"}, ...],
  "stages": {"dev": {"5": [...], "8": [...]}, "pilot": {...}, "validation": {...}}
}
```

期望任务集由“计划 + 阶段名”唯一推导：
`{(seats, seed, focal_seat, arm_id, focal_policy, opponent_policy)}`，其中 `seats ∈ {5,8}`、
`seed ∈ stages[stage][seats]`、`focal_seat ∈ 1..seats`、`arm ∈ arms`。

### 3.2 分片结果 `results_shard_<i>.json`

```json
{"schema": "ds-r7-experiment-results-1", "stage": "...", "shard_id": 0, "num_shards": 4,
 "plan_sha256": "<plan 文件字节 sha256>", "plan": {...原文...}, "engine": "<version string>",
 "failures": 0, "illegal_inputs": 0, "total_games": 390, "elapsed_us": 0,
 "mode": "engine|unit", "games": [ ... ]}
```

`games[]` 每行：
`{"arm_id","seed","seats","comparison","focal_seat","focal_policy","opponent_policy",
  "focal_identity","focal_camp","winning_camp","focal_win","ticks","turns","inputs","events",
  "ok","illegal_inputs","total_game_us","decision_us":{...},"tick_us":{...}}`
（`comparison` 与 `arm_id` 相同，保持兼容旧分析脚本字段名。）

### 3.3 合并校验（与已验收口径一致）

合并器必须：从计划推导期望任务集；逐分片校验 schema/stage/shard_id/num_shards/plan_sha256/内嵌 plan 一致；
校验 `total_games`、`failures`、`illegal_inputs` 与逐局重算一致；拒绝重复或未声明的任务；校验任务覆盖完全；
检查分片文件 mtime 不早于本次运行开始（防旧成功结果残留）；合并前先删除旧 `results.json`；
以 `.tmp` + `os.replace` 原子写入；任一校验失败一律不产出 `results.json`。

### 3.4 资源限制

- 同时最多 4 个真实引擎进程；每个分片固定绑定一个不同逻辑核（mask `1<<shard`），`BELOW_NORMAL`。
- 启动后 ~1.5 秒回读真实引擎 PID 的 `GetPriorityClass` / `GetProcessAffinityMask`，记入 `execution.json`。
- 运行中采样一次全部 Godot 进程（PID/优先级/亲和性/线程数）写入 `process_samples.json`，
  证明“确实只有 ≤4 个引擎进程、每个只在授权核上”。
- 每个分片独立 `--log-file engine_<i>.log`；stdout/stderr 也落盘。

## 4. 目录归属（写入区间，避免互相覆盖）

| 路径 | 归属 |
| --- | --- |
| `src/ai/controllers/difficulty_ai_controller.gd`、`src/ai/sessions/controller_registry.gd`、`tests/unit/test_f6_ai_enhanced.gd` | Lead |
| `tests/fixtures/r7_experiment_fixture.gd`、`tools/headless/run_r7_bot_experiment.gd`、`tools/deepseek/run_r7_experiment.py` | r7-harness |
| `tools/deepseek/analyze_r7.py` | r7-stats |
| `tools/headless/ds_r7_probe*.gd`、`.local/DeepSeekR7_20261019/analysis/**` | r7-analyst |
| `.local/DeepSeekR7_20261019/<其他子目录>` | 各自独占子目录 |
| `archive/阶段实施与测试证据/DeepSeek第一轮策略优化_20261019/**` | Lead |
