# DeepSeek R7 工具与资源限制自检（r7-harness）

生成时间：2026-10-19（UTC+0 记录；本机时区 America/New_York）
工作树：`C:\Users\junxu\.codex\worktrees\2b68\sgs_Project`（分支 `codex/project-development4`，HEAD `46af8197ee967371a81ce74f1ae4c0a40dfe453c`）
口径来源：`.local/DeepSeekR7_20261019/R7_CONTRACT.md`（第 0/2/3/4 节）

本文件是 r7-harness 交付的“工具与资源限制自检”材料；所有结论都指向盘上可复核的证据文件。
两轮正式 validation 的独立复核见 §10（第一轮）与 §11（第二轮/最终）。

---

## 1. 交付文件与指纹（sha256）

| 文件 | sha256 | 说明 |
| --- | --- | --- |
| `tests/data/ds_r7_experiment_plan.json` | `d533134cdf5aab1c04bb19bd63456e2ff625699cebaabc3f517a2886b2a9bf2e` | 第一轮预注册计划（schema `ds-r7-experiment-plan-1`，9 臂，dev/pilot/validation 种子，`max_ticks_per_game=12000`，analysis 10000/20261019/0.95） |
| `tests/data/ds_r8_experiment_plan.json` | `a21507d4f507da214aa58d7f9a98f2179f2ddd071fd1a75c098edffe40c90c86` | 第二轮（最终）预注册计划，沿用同一 schema/臂/口径，validation 种子 786101–786130 / 787101–787130 |
| `tests/fixtures/r7_experiment_fixture.gd` | `1ba28a5578196a6c0c71df99c8bd2f3214a93f7dce57ddbd420ef84971ee11ab` | 建局 fixture；`new_runner` 与 F6 已验收 fixture 逐字节相同（仅策略名映射不同，见 §6） |
| `tools/headless/run_r7_bot_experiment.gd` | `edc3bd2c62d702ddc245de1ab372506980cd4e3357862e42a511f2a03638a74d` | 本轮 runner（9 臂遍历、按 stage 取种子、按 shard 分组、单局 180s 保护、每行带 `arm_id`） |
| `tools/deepseek/run_r7_experiment.py` | `58af8e1221d4ffc40296f6519c2dff9ed032aeac370130cd93e8569934ea78eb` | 本轮独立调度器 + 严格合并器 |
| `src/ai/controllers/difficulty_ai_controller.gd`（第一轮运行期冻结） | `2b19cb9566fc1d18c2b38c71daecbe5110341a1cdcb83c1ec58062a3d133a4f0` | 冻结 v7（`POLICY_VERSION="7"`），已冻结为 `baseline_materials/frozen_v7_difficulty_ai_controller.gd` |
| `src/ai/controllers/difficulty_ai_controller.gd`（第二轮运行期冻结） | `f2bdb8b0e254a84b9872324db49f1b812f66c90a594a822a892c0dd0ef1ff23a` | 冻结 v8（`difficulty-visible:8`；v7 + 内奸分支回退 v6 语义） |
| `src/ai/sessions/self_play_lab.gd` | `ab43010e0087a072e6838f9fa95e4bf0096c924df365e5310b2cc0fd68f51603` | 只读，未修改 |
| `tools/headless/run_f6_bot_experiment.gd`（旧，只读） | `84742df9b27f33485649e9790f1cbb1d385d7e54d0cdb6ab6172b3304585de1f` | 等价性验证用旧 runner，未修改 |
| `tests/fixtures/f6_experiment_fixture.gd`（旧，只读） | `c274cff437069a05b733030799cbdcab1248eaf381053bc937145f966e5b18c9` | 等价性验证用旧 fixture，未修改 |
| `.local/.../harness/merge_validation/run_merge_validation.py` | `4899aedf61abdd9ea1262ade91ff22de5127053256daeecfeadb08756f4dba17` | 合并器反向自测脚本 |
| `.local/.../harness/equivalence/compare_equivalence.py` | `e3ff760e924553fee29dfa49b685c646672ba5221f989e1af132d6a89f241a82` | F6↔R7 等价性比对脚本 |
| `.local/.../harness/selfcheck/verify_execution_evidence.py` | `d76f1e43b30977ee4d3a53abb04653c08f8ea8e7494639871747b89019b314be` | 独立证据复核脚本（不信任调度器自报字段；clean run 32 项 / 含失败 run 29 项，支持 `--frozen-manifest`） |

只写了契约第 4 节划给 r7-harness 的路径（fixture/runner/scheduler/计划 + `.local/DeepSeekR7_20261019/harness/**`）；
`src/**`、`tests/**`（除 plan 与 fixture、以及 Lead 自己改的策略/注册表/测试文件）、`archive/阶段实施与测试证据/**`、旧工具均未由我修改；未做 git 提交/切分支。

---

## 2. 分片规则与本轮局数

### 2.1 规则（runner 实现位置：`tools/headless/run_r7_bot_experiment.gd` L100-127）

- 任务先按 `(seats, seed)` 组成“种子块”：块内 = 该种子全部焦点席位 × 计划 `arms` 全部 9 臂；
  **整块只会被分配到唯一一个分片**，因此同一 `(seats, seed, focal_seat)` 单元的所有臂一定在同一引擎进程内执行（结构性配对保证）。
- 分片下标：8 人种子列表取 `i % num_shards`；5 人种子列表取 `(i + num_shards/2) % num_shards`（均衡交叉，Lead 确认）。
- validation（5 人 30 种子 + 8 人 30 种子、9 臂）期望每分片局数 = **891 / 891 / 864 / 864**（合计 3510）；
  dev（10+10 种子）= 306/306/279/279（1170 局）；pilot（3+3）= 117/72/117/45（351）。
- 每个块的任务顺序固定：seats 升序 → 种子在计划中的顺序 → 焦点席位 1..N → arms 在计划中的顺序；分片内输出行顺序由此确定。
- 两轮正式 validation 的实测每分片局数均为 **891/891/864/864**（见 §10.1、§11.1）。

### 2.2 每分片行数推导（validation）

- 5 人：30 种子 × 5 焦点席位 × 9 臂 = 1350 局；8 人：30 × 8 × 9 = 2160 局；合计 3510 局。
- 分片 0/1：8 个 5 人种子块（8×45）+ 8 个 8 人种子块（8×72）= 891 局；分片 2/3：7+7 块 = 864 局。

---

## 3. 真实引擎直启与资源控制（契约 §0 / §3.4）

### 3.1 直启方式（不用 console 包装）

调度器 `tools/deepseek/run_r7_experiment.py` 直接 `subprocess.Popen`：

```
D:/sgs_Project/.tools/godot/Godot_v4.7.2-stable_win64.exe
  --headless --path <worktree根>
  --log-file <out>/engine_<i>.log
  --script res://tools/headless/run_r7_bot_experiment.gd
  -- <out> <stage> <plan> <shard_id> <num_shards>
```

- 不使用 `Godot_v4.7.2-stable_win64_console.exe`（上一轮观察到它会再起子进程）；因此被设置/采样/回读的 PID **就是实际引擎 PID**。
- stdout/stderr 落盘为 `<out>/stdout_<i>.log`，引擎日志单独 `engine_<i>.log`（每条命令原样写入 `execution.json.shards_detail[].command`）。
- 每分片墙钟超时默认 3600s；超时 `taskkill /PID <pid> /T /F` 杀进程树、记 `timed_out=true`，该分片不参与合并成功判定。
- 同时最多 4 个引擎（硬上限 `MAX_PARALLEL_ENGINES = 4`，`--num-shards > 4` 直接拒绝；`--affinity-base` 可把独立验证 run 放到其他核）。

### 3.2 优先级/亲和性（ctypes，代码位置）

`tools/deepseek/run_r7_experiment.py`：

| 代码 | 行号 | 作用 |
| --- | --- | --- |
| `BELOW_NORMAL_PRIORITY_CLASS = 0x00004000` | L63 | 常量 |
| `configure_priority_affinity(pid, mask, handle)` | L284 | `SetPriorityClass(handle, 0x4000)` + `SetProcessAffinityMask(handle, 1 << (affinity_base + shard_id))`，并立即读回 |
| `read_priority_affinity(pid, handle)` | L245 | 启动后 ~1.5s 的 `GetPriorityClass` / `GetProcessAffinityMask` 回读 |
| `LAUNCH_SETTLE_SECONDS = 1.5` | L60 | 启动到回读的间隔（`--affinity-base` 默认 0 → mask 1/2/4/8） |
| `sample_engine_processes(engine_path)` | L385 | 运行中一次全机 Godot 进程快照（Toolhelp32 枚举 + 逐 PID 读优先级/亲和性/线程数），写 `process_samples.json` |
| `kill_process_tree(pid, handle)` | L417 | 超时杀进程树（taskkill `/T /F`，失败再 `TerminateProcess`） |

- **沙箱限制与替代**：本环境 `OpenProcess(PROCESS_SET_INFORMATION)` 返回 ACCESS_DENIED（err=5），因此设置时使用
  `subprocess.Popen` 的 CreateProcess handle（`int(proc._handle)`，仍是真实引擎 PID；`execution.json` 中
  记 `handle_source="popen"`）。回读同样走该 handle，取样对全机进程用只读权限打开。
- 回读证据格式（每分片）：`priority_readback {requested, actual_class, actual_name, ok, readback_utc}`、
  `affinity_readback {requested_mask, actual_mask, ok, system_mask}`。

### 3.3 单局保护

- runner 每局用 `Time.get_ticks_usec()` 计时（`PER_GAME_TIMEOUT_SECONDS = 180`，L19/L208）：
  超过 180s 的局写 `ok=false`，并落 `failed_<seats>_<seed>_<focal>_<arm>_<policy>.json`，**不重跑、不剔除**。
- 局限：自对局主循环在只读的 `src/ai/sessions/self_play_lab.gd` 中，无法在局中抢占；这是“完成后判定 + 记录”，
  而 `max_ticks_per_game=12000` 是硬上限（两轮实测：正常局最长 ~12s，失败局 32–41s，均 < 180s 保护线）。
- 契约 §3.2 的结果行字段全部存在：`arm_id`、`seed`、`seats`、`comparison`（= `arm_id`）、`focal_seat`、
  `focal_policy`、`opponent_policy`、`focal_identity`、`focal_camp`、`winning_camp`、`focal_win`、`ticks`、
  `turns`、`inputs`、`events`、`ok`、`illegal_inputs`、`total_game_us`、`decision_us`、`tick_us`。
- 分片信封：`schema/stage/shard_id/num_shards/plan_sha256/plan/engine/failures/illegal_inputs/total_games/elapsed_us/mode/games`。

---

## 4. 合并器校验清单（契约 §3.3 逐项）

实现：`tools/deepseek/run_r7_experiment.py` 的 `merge_shards`（L1154）+ `_merge_validated`（L1195）+ `derive_expected_tasks`（L477）。

| 契约要求 | 实现 | 行号 |
| --- | --- | --- |
| 从计划推导期望任务集 | `derive_expected_tasks(plan, stage)`：只从 plan 的 `arms`+`stages[stage]` 推导 `(seats, seed, focal_seat, arm_id, focal_policy, opponent_policy)`，并校验 plan schema/arms/stages/种子类型与重复 | L477 |
| 逐分片校验 schema/stage/shard_id/num_shards/plan_sha256/内嵌 plan 一致 | `_merge_validated` 逐分片 `_expect(...)` | L1195-1300 |
| 逐分片 engine 字符串一致 | 首分片为基准，其余必须相同 | 同上 |
| 逐局重算 failures/illegal_inputs 并比对声明值 | 逐分片 `recomputed_failures`/`recomputed_illegal` 与 `total_games` 声明比对 | 同上 |
| 逐行内部一致性 | `arm_id == comparison`；`focal_win` 必须等于 `focal_camp == winning_camp` 推出的值；行必需字段与类型校验 | `_validate_game_row` L1080 起 |
| 拒绝重复任务 / 未声明任务 | `seen_tasks` + `expected_tasks_set` | L1300-1330 |
| 校验任务覆盖完整 | `seen_tasks != expected_tasks_set` 报缺失/多余（例：expected 3510 executed 3509） | 同上 |
| mtime 不早于本次运行开始（防旧成功结果残留） | `mtime >= run_start_epoch - 5.0s`；`run_start_epoch` 正常批次来自调度器启动时刻，`--merge-only` 默认读取 `execution.json.started_epoch`，或 `--not-before` 显式给定 | L1215 起 |
| 合并前先删除旧 `results.json` | `_clean_results_file` 在任何校验决策之前调用（也清理 `.tmp*`） | L640 起 / L1175 |
| `.tmp` + `os.replace` 原子写 | `results.json.tmp.<pid>` → `flush+fsync` → `os.replace` | L1370 起 |
| 任一校验失败不产出 `results.json` | `MergeRejected` 统一捕获 → 删旧 results.json → rc=1 | L1170-1193 |
| failure/illegal 非零不产出 results.json（Lead 本轮口径） | 校验通过后若 `failures>0 或 illegal>0`：不写 results.json、保留 4 个分片文件、rc=1 | L1338 起 |
| `--merge-only` | 支持；无 `started_epoch`/`--not-before` 时明确拒绝 | `main` L1415 起 |

---

## 5. 合并器反向自测（12 拒绝 + 1 正向对照）

脚本：`.local/DeepSeekR7_20261019/harness/merge_validation/run_merge_validation.py`
报告：`.local/DeepSeekR7_20261019/harness/merge_validation/merge_validation.md`
汇总：`.local/DeepSeekR7_20261019/harness/merge_validation/merge_validation_summary.json`

方法：以一份真实的 4 分片成功冒烟结果（234 局）为 base，每个用例做**字节级复制后只改一处**，
用 `--merge-only` 调起合并器；每个用例还预置一个陈旧 `results.json` 以验证“失败时必删旧文件”。

- 正向对照（未篡改）：rc=0，产出 results.json，234 局 / failures 0 / illegal 0 —— **ACCEPTED**。
- 12 个拒绝用例（全部 rc=1、无 results.json、无 `.tmp` 残留、旧 results.json 被删除、拒绝信息命中预期校验点）：

| # | 用例 | 篡改 | 拒绝信息要点 |
| --- | --- | --- | --- |
| 1 | tamper_focal_win | 改一个 `focal_win` | “focal_win=1 inconsistent with focal_camp=… winning_camp=…” |
| 2 | tamper_delete_task | 删一条任务并自洽更新计数 | “incomplete plan coverage: expected 234 tasks, executed 233” |
| 3 | tamper_stale_mtime | 分片 mtime 设为 run_start-600s | “shard 2 is stale … refusing to mix old results” |
| 4 | tamper_plan_sha256 | 改一个分片 `plan_sha256` | “plan_sha256 mismatch” |
| 5 | tamper_embedded_plan | 改内嵌 plan（sha 不变） | “embedded plan does not match the trusted plan content” |
| 6 | tamper_duplicate_task | 复制一行任务 | “duplicate task … found” |
| 7 | tamper_undeclared_task | 改 `arm_id` 为未声明臂 | “undeclared task … (not derivable from plan+stage)” |
| 8 | tamper_comparison_mismatch | 改 `comparison` | “comparison … does not equal arm_id” |
| 9 | tamper_count_mismatch | `total_games` +1 | “total_games declaration mismatch” |
| 10 | tamper_engine_mismatch | 改 engine 字符串 | “engine mismatch: shard 0=… shard 2=…” |
| 11 | tamper_missing_shard | 删一个分片文件 | “missing shard file for shard 3” |
| 12 | no_execution_json | 删 `execution.json` | “cannot establish run start time …” |

- 追加用例（Lead 本轮口径）：单分片内把 1 局改成 `ok=false` 并自洽更新计数 → rc=1、**不产出 results.json**、
  4 个分片文件全部保留（见证据 `.local/DeepSeekR7_20261019/harness/merge_validation/cases/failures_nonzero_no_results/`）。
- 该自测在合并口径改为“失败/非法非零不产出 results.json”之后重新完整跑过：**12/12 拒绝 + 正向对照通过**。
- 说明：反向自测的 base 数据来自早期 4 分片冒烟（round-robin 分片）；合并器校验与分片方式无关，
  两轮正式 validation 的合并使用同一套代码路径。

---

## 6. R7 与 F6 已验收工具的等价性（65/65）

报告：`.local/DeepSeekR7_20261019/harness/equivalence_f6_vs_r7.md`
运行元数据：`.local/DeepSeekR7_20261019/harness/equivalence/equivalence_meta.json`
原始数据：`.local/DeepSeekR7_20261019/harness/equivalence/f6_out/`（旧 runner，2 分片）、
`.local/DeepSeekR7_20261019/harness/equivalence/r7_out/`（新 runner，2 分片）。

- 种子：5 人 `741001` + 8 人 `742001`（各 1 个）；R7 使用与 F6 六局一一对应的 6 个臂
  （`c_v7hard/c_v2hard/c_v7normal/c_v7easy/c_uniform/c_v7vsuni`）。
- 运行：R7 2 分片（mask 1/2）78 局 86.4s；F6 旧 runner 2 分片（mask 4/8）78 局 93.0s；均 0 失败 0 非法；
  前后冻结控制器 sha256 恒为 `2B19CB95…`（v7 frozen）。
- 比对字段：`focal_identity / focal_camp / focal_win / winning_camp / ticks / turns`；
  对应臂 **65/65 行全部一致，不一致 0**；额外对照 `comp_b new_hard ↔ c_v7vsuni` 13/13 行也一致。
- fixture 结构性证据：`r7_experiment_fixture.gd` 的 `new_runner` 与 F6 已验收 fixture **逐字节相同**
  （唯一差异是策略名→控制器的映射与注释；`Pool.shuffled(seed, true)`、`create_default_test_f2_session(...)`、
  uniform→RandomWriter 其余→Compact 的选择逻辑完全一致）。
- 分片方式说明：本次等价性验证发生在改为“均衡交叉分片”之前（F6 一致规则）；随后按 Lead 要求把 validation
  分片改为均衡交叉（8 人 `i%N`、5 人 `(i+N/2)%N`），并用**改后的最终 runner**（sha `edc3bd2c…`）重跑了上述
  等价性验证，结论仍为 65/65、0 不一致。分片分配不影响逐局结果与 `(seats,seed,focal,arm)` 配对。

---

## 7. 本轮进程纪律与观测

时间均为 UTC（本机 2026-10-19，America/New_York）。

| 阶段 | 我启动的引擎 | 结果 |
| --- | --- | --- |
| 冒烟（4 分片，dev 2 种子，234 局） | 06:20:04 启动 4 个真实引擎（PID 59812/5676/36016/3928，BELOW_NORMAL，mask 1/2/4/8） | 06:24:07 全部退出；rc 全 0；234 局 0 失败 0 非法；合并成功 |
| 确定性双跑（第 1 次，被 Lead 资源冻结中止） | 06:30:40 启动 2 个单进程 run（PID 58336/59428，mask 1） | 06:38 收到 Lead 冻结指令后**立即 `Stop-Process`**；已清除残留目录，无遗留进程 |
| 等价性验证（第 1 次） | 约 07:16 前后 4 个引擎（R7 2 分片 mask 1/2，F6 2 分片 mask 4/8）；该轮原始目录随后被最终重跑覆盖 | 全部 rc 0；R7 78 局 / F6 78 局；结束后全部退出 |
| 等价性验证（最终版，改均衡分片后重跑） | 07:21 前后 4 个引擎（同上） | 全部 rc 0；R7 78 局 / F6 78 局；结束后全部退出 |
| 确定性双跑（第 2 次） | —（Lead 决定跳过，理由：等价性已用两个独立进程逐行对上 65 行） | 未运行 |
| 第一轮正式 validation（Lead 执行，我侧只读复核） | — | 4 个引擎，总 elapsed 3219.9s；我 0 引擎、只读复核 |
| 第二轮正式 validation（Lead 执行，我侧只读复核） | — | 4 个引擎，总 elapsed 3246.08s；我 0 引擎、只读复核 |

- 我自己同时运行的引擎峰值 = **4**（从未超过契约 §3.4 的 4 个上限）；每次运行结束都确认进程退出后才进行下一步。
- 期间观测到的机器级并发峰值包含其他 teammate/Lead 的引擎（例如冒烟运行中 `process_samples.json` 记到全机 6 个
  Godot，其中 4 个本 run、2 个外部；更早时刻 Lead 告警时机器上 9 个、其中 2 个是我的确定性 run，已按要求停止）。
- 当前空闲状态：0 个由 r7-harness 启动的 Godot 进程。

---

## 8. 已知偏差/局限（明确列出，避免误读）

1. **沙箱拒绝 `OpenProcess(PROCESS_SET_INFORMATION)`**：改用 `Popen` 的 CreateProcess handle 设置/回读
   （仍是真实引擎 PID）；`execution.json` 每分片记 `handle_source="popen"`。因此“每 PID 的优先级/亲和性回读”
   不是通过新 OpenProcess 句柄完成的，而是通过同一个 CreateProcess 句柄 + 只读方式交叉核对
   （`process_samples.json` 对全机进程用只读权限枚举）。
2. **单局 180s 超时是“完成后判定”**，不是中途抢占（只读依赖原因见 §3.3）；`max_ticks_per_game=12000` 是真正的硬上限。
3. **失败/非法非零不产出 results.json** 是本轮 Lead 明确口径（F6 旧工具是“写 results.json 再 rc=1”）；分片文件保留。
4. **`--merge-only` 需要运行开始时间基准**：优先 `execution.json.started_epoch`，否则必须显式 `--not-before`；
   两者都没有时合并器明确拒绝（这是 mtime 非陈旧校验的前提）。
5. **分片规则**：validation 采用 Lead 确认的均衡交叉（891/891/864/864），非 F6 的“同一 seed 下标严格同 shard”；
   但“每个 (seats,seed) 的 9 臂同进程”这一配对保证保持不变。
6. `--check-only`/正常运行启动时会打印 `ERROR: Failed to read the root certificate store.`（契约 §0 的固定沙箱噪声）；
   正常 `--log-file` 的 engine 日志正文也各含 1 条该噪声，日志扫描单独计数、不计为脚本错误。
7. 冒烟运行的分片为早期 round-robin 方案（用于验证 9 臂/合并），其后已改为种子块分组；两轮正式 validation 使用最终版 runner。
8. 第二轮计划 `ds_r8_experiment_plan.json` 沿用 schema `ds-r7-experiment-plan-1` 与同一 runner/调度器/合并器
   （臂名 `c_v7*` 在计划中注明指 live v8），因此工具链两轮完全一致；冻结侧车逐文件 sha 见 §11.1。

---

## 9. 证据文件索引

- 预注册计划：`tests/data/ds_r7_experiment_plan.json`、`tests/data/ds_r8_experiment_plan.json`
- 冒烟运行：`.local/DeepSeekR7_20261019/harness/smoke_run/`（`execution.json`、`process_samples.json`、
  `results.json`、4 个 `results_shard_*.json`、8 个日志）
- 合并反向自测：`.local/DeepSeekR7_20261019/harness/merge_validation/`（`merge_validation.md`、`merge_validation_summary.json`、`cases/**`）
- 等价性：`.local/DeepSeekR7_20261019/harness/equivalence_f6_vs_r7.md` 与 `.local/.../harness/equivalence/`
  （`equivalence_meta.json`、`f6_out/`、`r7_out/`、`equivalence_*plan*.json`）
- 自检脚本与自测：`.local/DeepSeekR7_20261019/harness/selfcheck/verify_execution_evidence.py`
  （自测报告 `verifier_selftest_equivalence.md` 干净 run **32/32 PASS**、
  `verifier_selftest_failure.md` 含 1 个已声明失败局的 run **29/29 PASS**）
- 第一轮 validation 复核：`.local/.../harness/selfcheck/verification_round1_validation.md`、
  `.local/DeepSeekR7_20261019/validation_run/independent_verification.json`
- 第二轮 validation 复核：`.local/.../harness/selfcheck/verification_round2_validation_v8.md`、
  `.local/DeepSeekR7_20261019/validation_run_v8/independent_verification.json`、
  `.local/DeepSeekR7_20261019/validation_run_v8/independent_failure_attribution.json`、
  冻结侧车 `.local/DeepSeekR7_20261019/validation_run_v8/frozen_strategy.json`

---

## 10. 第一轮正式 validation 独立复核（r7-harness，2026-10-19）

复核脚本：`.local/DeepSeekR7_20261019/harness/selfcheck/verify_execution_evidence.py`
（sha256 `d76f1e43b30977ee4d3a53abb04653c08f8ea8e7494639871747b89019b314be`）
复核报告：`.local/DeepSeekR7_20261019/harness/selfcheck/verification_round1_validation.md`
机器可读结果：`.local/DeepSeekR7_20261019/validation_run/independent_verification.json`

复核命令：

```powershell
python .local\DeepSeekR7_20261019\harness\selfcheck\verify_execution_evidence.py `
  --out-dir .local\DeepSeekR7_20261019\validation_run `
  --plan tests\data\ds_r7_experiment_plan.json --stage validation --num-shards 4 `
  --expected-controller-sha256 2b19cb9566fc1d18c2b38c71daecbe5110341a1cdcb83c1ec58062a3d133a4f0 `
  --controller-path "archive\阶段实施与测试证据\DeepSeek第一轮策略优化_20261019\baseline_materials\frozen_v7_difficulty_ai_controller.gd" `
  --out-md .local\DeepSeekR7_20261019\harness\selfcheck\verification_round1_validation.md
```

**结论：29/29 项独立检查 PASS**（脚本不把调度器自报字段当唯一来源：期望任务集、分片行、
覆盖/重复/未声明任务、失败重算、日志、各 PID 优先级/亲和性均从原始文件/逐行数据重新推导）。

### 10.1 关键证据（逐项读自 `execution.json` / `process_samples.json` / `results_shard_*.json`）

| 项 | 实测值 |
| --- | --- |
| 分片文件 | `results_shard_0..3.json` 4 个都在；局数 **891 / 891 / 864 / 864**（合计 3510） |
| 每分片 failures / illegal | `1 / 3 / 0 / 0` 与 `0 / 0 / 0 / 0` |
| `plan_sha256` | 4 个分片都 = `d533134cdf5aab1c04bb19bd63456e2ff625699cebaabc3f517a2886b2a9bf2e`，与 `tests/data/ds_r7_experiment_plan.json` 字节 sha256 一致 |
| 真实引擎 PID / 优先级 / 亲和性 | `65768 → 16384 (BELOW_NORMAL), mask 1`；`57920 → 16384, mask 2`；`45968 → 16384, mask 4`；`21844 → 16384, mask 8`（启动 ~1.5s 回读，`readable=true`） |
| 全机 Godot 采样 | 采样时全机 4 个引擎、**4 个全部属于本 run、0 个外部**；`owned_all_present=true`，`owned_priority_all_below_normal=true`，`owned_affinity_all_authorized=true` |
| 退出码 | `[1, 1, 0, 0]`，与“分片 0/1 存在失败局 → runner 按契约 rc=1，分片 2/3 无失败 → rc=0”**完全一致**（独立复核重算） |
| 超时 | `timed_out_shards=[]`，每分片 elapsed 均 < 3600s；总 elapsed `3219.9s` |
| 覆盖 | 期望任务 3510，实际覆盖 3510，缺失 0 / 多余 0 / 重复 0；每臂 390 局、每 `(seats,seed,focal)` 单元 9 臂齐全 |
| 合并结果 | 合并校验 PASSED 但 `merge.return_code=1`、`merge.results_file=null`：按本轮预注册口径（失败/非法非零不产出）**未产出 `results.json`**；4 个分片文件原样保留 |
| 日志扫描 | `known_noise`（契约 §0 证书库噪声）8 条 = 4 engine + 4 stdout 各 1；SCRIPT ERROR / Parse / Compile / Invalid call / WARNING / leak 全部 **0** |
| 冻结策略指纹 | 按 `frozen_v7_difficulty_ai_controller.gd` 核对 = `2b19cb95…`（= 运行期 live v7 的 sha）；第二轮开始后 live 文件已递增为 v8（`f2bdb8b0…`），故本项显式指向冻结副本核对 |
| 单局墙钟保护 | 4 个失败局 `total_game_us` = 32.7s / 32.9s / 32.9s / 41.4s，均 < 180s；正常局均 < 180s |

### 10.2 4 个非完成局（合同 §2.4 口径：原样保留、不重跑、不剔除）

失败签名来自 engine 日志 `TICK_LIMIT_EXCEEDED`（`max_ticks_per_game=12000`），4 局 `ticks=12000`、`illegal_inputs=0`；
每局都有对应的 15MB 完整快照（`f5-record-1`）：

| # | 记录文件（`.local/DeepSeekR7_20261019/validation_run/`） | 任务 | 焦点席位决策数 | 卡死席位（policy_version）与决策数 |
| --- | --- | --- | --- | --- |
| 1 | `failed_5_783120_4_c_v6hard_v6_hard.json` | 5 人 seed 783120 focal 4，`c_v6hard`（v6_hard vs v2_normal） | 44 | **seat 2，policy_version=2**，5934 |
| 2 | `failed_5_783120_4_c_v6normal_v6_normal.json` | 5 人 seed 783120 focal 4，`c_v6normal`（v6_normal vs v2_normal） | 44 | **seat 2，policy_version=2**，5934 |
| 3 | `failed_5_783120_4_c_v7normal_v7_normal.json` | 5 人 seed 783120 focal 4，`c_v7normal`（v7_normal vs v2_normal） | 44 | **seat 2，policy_version=2**，5935 |
| 4 | `failed_8_784101_2_c_v7easy_v7_easy.json` | 8 人 seed 784101 focal 2，`c_v7easy`（v7_easy vs v2_normal） | 137 | **seat 4，policy_version=2**，10879 |

归因事实（供 Codex 复核 F-1）：

- 4 局快照的 `controllers` 里，**唯一出现万次级决策的席位其 `policy_id=difficulty-visible, policy_version="2"`**
  （冻结 v2 对手）；其余 v2 对手决策数都在 30–330 量级，v6/v7 焦点席位只有 44/44/44/137 次决策。
- `initial.rule.pending_request` 为空、`turn_skip_marks` 为空、`kernel.pending_next_turn_from_seat = -1`，
  `operations` 长度 24000 / `inputs` 12000（即 12000 ticks 均被推进），说明**不是等待某个 AI 答复，而是规则层自循环**
  （与 Lead 定位的 F-1 `songyoufeng` 死循环一致；跳过的/空转的席位均为 `policy_version=2`）。
- 三个 5 人失败局是同一 (seats=5, seed=783120, focal=4) 单元的不同焦点臂（焦点策略不同但对手池同为 v2_normal），
  说明卡死由该种子单元的 v2 对手侧触发，与 v6/v7 焦点策略无关——这也解释了为什么它们集中在同一种子单元。
- 按合同 §2.4：4 局原样保留、未补种子、未剔除；合并器因 failures≠0 按本轮口径不产出 `results.json`，
  但 4 个分片文件、4 个失败快照与全部日志都在盘上（本节即基于这些原始文件复核）。

### 10.3 结论

- 第一轮正式 validation 的**工具链证据、资源限制证据、任务覆盖与失败记录全部自洽**：独立复核 29/29 PASS。
- 4 局非完成是**策略/规则层数据事件（F-1，v2 对手侧 songyoufeng 自循环）**，不是 runner/调度器/合并器工具错误：
  日志无任何脚本/解析/编译/非法调用告警，失败被原样记录且合并器按预注册口径拒绝产出 `results.json`。
- 本目录中 `analytics_merge.json`、`log_scan.json` 是 Lead / r7-stats 侧产物；`independent_verification.json`
  与 `independent_verification.md` 是本节独立复核脚本的输出。

---

## 11. 第二轮（最终）validation_v8 独立复核（r7-harness，2026-10-19）

**说明**：第二轮计划 `tests/data/ds_r8_experiment_plan.json`（sha `a21507d4…`）沿用同一 schema
`ds-r7-experiment-plan-1` 与同一套 runner/调度器，臂名 `c_v7*` 在计划中已注明指 live v8；
v8 为 `difficulty-visible:8`（sha `f2bdb8b0…`），冻结侧车为
`.local/DeepSeekR7_20261019/validation_run_v8/frozen_strategy.json`（`ds-r8-frozen-1`）。

复核脚本：同 §10 的 `verify_execution_evidence.py`（sha256
`d76f1e43b30977ee4d3a53abb04653c08f8ea8e7494639871747b89019b314be`），本轮额外用
`--frozen-manifest` 对**整个冻结依赖集**逐一重算 sha（不再只核对控制器）。

复核报告：`.local/DeepSeekR7_20261019/harness/selfcheck/verification_round2_validation_v8.md`
机器可读：`.local/DeepSeekR7_20261019/validation_run_v8/independent_verification.json`
失败归因独立重算：`.local/DeepSeekR7_20261019/validation_run_v8/independent_failure_attribution.json`

复核命令：

```powershell
python .local\DeepSeekR7_20261019\harness\selfcheck\verify_execution_evidence.py `
  --out-dir .local\DeepSeekR7_20261019\validation_run_v8 `
  --plan tests\data\ds_r8_experiment_plan.json --stage validation --num-shards 4 `
  --frozen-manifest .local\DeepSeekR7_20261019\validation_run_v8\frozen_strategy.json `
  --out-md .local\DeepSeekR7_20261019\harness\selfcheck\verification_round2_validation_v8.md
```

**结论：29/29 项独立检查 PASS**（含冻结侧车 7/7 文件 sha 全部匹配）。

### 11.1 关键证据（逐项从原始文件重算）

| 项 | 实测值 |
| --- | --- |
| 分片文件局数 | **891 / 891 / 864 / 864**（合计 3510） |
| 每分片 failures / illegal | **7 / 6 / 4 / 1**（合计 18）与 `0 / 0 / 0 / 0` |
| `plan_sha256` | 4 分片与 execution 均为 `a21507d4f507da214aa58d7f9a98f2179f2ddd071fd1a75c098edffe40c90c86`，与 `tests/data/ds_r8_experiment_plan.json` 字节 sha 一致 |
| 真实引擎 PID / 优先级 / 亲和性 | `10952 → 16384 (BELOW_NORMAL), mask 1`；`20528 → 16384, mask 2`；`28148 → 16384, mask 4`；`33400 → 16384, mask 8`（启动 ~1.5s 回读 `readable=true`） |
| 全机 Godot 采样 | 采样时全机 4 个引擎、**4 个全属本 run、0 个外部**；owned priority/affinity 全部合规 |
| 退出码 | `[1, 1, 1, 1]`，与逐分片失败数 `7/6/4/1` 独立重算后的期望值**完全一致**（每个分片都有失败局 → 按 runner 契约 rc=1） |
| 超时 | `timed_out_shards=[]`；总 elapsed **3246.08s**（08:19:48.6 → 09:13:54.7 UTC），各分片均 < 3600s |
| 冻结依赖集 | 侧车 7/7 文件 sha 匹配：live v8 控制器 `f2bdb8b0…`、`controller_registry` `641fc1a0…`、策略测试、`ds_r8_experiment_plan` `a21507d4…`、`frozen_v6` `3af1f571…`、`frozen_v7` `2b19cb95…`、`v2_baseline` `1796531257…` |
| 覆盖 | 期望任务 3510、实际覆盖 3510、缺失 0 / 多余 0 / 重复 0；每臂 390 局、390 个 `(seats,seed,focal)` 单元各 9 臂 |
| 失败快照 | `failed_*.json` **18 个** = 重算失败数 18；无 `*.json.tmp` 残留 |
| 合并结果 | 合并校验 PASSED、`merge.return_code=1`、`results_file=null`：按预注册口径未产出 `results.json`，4 分片与 18 个失败快照原样保留 |
| 日志扫描 | 契约 §0 噪声 8 条；SCRIPT ERROR / Parse / Compile / Invalid call / WARNING / leak **全 0**（`log_scan.clean=true`） |
| 单局墙钟保护 | 全部失败局 `total_game_us` 32–41s（<180s 保护线）；正常局亦全部 <180s |

### 11.2 18 个非完成局的独立归因（与 Lead `failure_attribution.json` 对账）

对 18 个 `failed_*.json` 全部独立解码（`f5-record-1`，每个 15MB），从 `controllers` 的
`decisions/policy_version/difficulty` 与 `inputs[].raw.seat_id/kind/action_kind` 重新推导：

- **stalled seat → policy_version 计数 = `{"2": 18}`，与 Lead 的 `stalled_policy_version_counts={"2":18}` 一致。**
- 与 Lead 的 `failure_attribution.json` 逐行比对 `stalled_seat`、`stalled_policy_version`、
  `total_inputs`、`all_seats[*].policy_version/decisions`：**0 处不一致**。
- 指标口径已对账清楚：Lead 的 `stalled_decisions` = **发往该席位的决定请求数**（11127–11592），
  我的 `controllers[seat].decisions` 计数约为其一半（5660–5847），因为卡死循环每次迭代由
  `CHOOSE_TARGETS` + `CHOOSE_ACTION` 两个请求组成；两者均可由原始 `inputs` 复算，
  Lead 的 `stalled_decisions` 与我的“per-seat request count” **18/18 完全相等**。
- 失败分组：`(5,786130):1`、`(8,787103):4`、`(8,787117):7`、`(8,787118):5`、`(8,787122):1`（合计 18）。
- 焦点席位（按文件名解析）与策略版本：v8 8 局 / v6 5 局 / v2 5 局；焦点控制器决策数 58–5779；
  其中 2 局“stalled seat 就是焦点 seat”，均为 `c_v2hard`（`failed_8_787117_2_c_v2hard_v2_hard.json`、
  `failed_8_787118_1_c_v2hard_v2_hard.json`）——即 v2 焦点策略自身触发该循环，其余 16 局卡在 v2 对手席位。
- 最后一帧请求：12 局为 `CHOOSE_ACTION`（`action_kind=songyoufeng`），6 局为 `CHOOSE_TARGETS`；
  **18/18 的最后请求 seat 都等于 stalled seat**，与 F-1 `songyoufeng` 自循环一致；`illegal_inputs=0`。

抽查 5 条（含 8 人 `787117`、`787118` 两组）：

| 记录 | inputs | stalled seat | stalled policy_version | stalled 请求数 | focal seat | focal policy_version | focal 决策数 | 末帧请求 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| failed_5_786130_2_c_v7easy_v7_easy.json | 12000 | 3 | 2 | 11592 | 2 | 8 | 103 | CHOOSE_ACTION |
| failed_8_787117_1_c_v7hard_v7_hard.json | 12000 | 2 | 2 | 11466 | 1 | 8 | 94 | CHOOSE_ACTION |
| failed_8_787117_6_c_v6easy_v6_easy.json | 12000 | 2 | 2 | 11461 | 6 | 6 | 84 | CHOOSE_TARGETS |
| failed_8_787118_1_c_v2hard_v2_hard.json | 12000 | 1 | 2 | 11432 | 1 | 2 | 5779 | CHOOSE_ACTION |
| failed_8_787118_7_c_v7easy_v7_easy.json | 12000 | 1 | 2 | 11363 | 7 | 8 | 86 | CHOOSE_TARGETS |

### 11.3 结论

- 第二轮 validation_v8 的**工具链、资源限制、冻结依赖、任务覆盖与失败记录全部自洽：独立复核 29/29 PASS**。
- 18 个非完成局全部为 **`policy_version=2` 席位侧的 `songyoufeng` 自循环（F-1）**，与 Lead 的逐局归因
  **0 处不一致**；这些失败被原样保留（18 个快照 + 分片文件），未重跑/剔除，`illegal_inputs=0`，无超时；
  合并器按预注册口径拒绝产出 `results.json`。
- 两轮证据合起来说明：runner/调度器/合并器在两轮共 7020 局（含 22 个非完成局）上没有出现工具错误；
  所有非完成均由冻结 v2 策略行为触发，且均可由 15MB 原始快照独立复算。
