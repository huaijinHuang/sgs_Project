# F6 Bot 策略返修交付与独立复核移交报告

> **交付状态**：Gemini 返修自检完成，待 Codex 独立审查复跑。
> **交付日期**：2026-10-18
> **工作区目录**：`C:\Users\junxu\.codex\worktrees\2b68\sgs_Project`
> **Git 分支**：`codex/project-development4` (HEAD: `46af8197ee967371a81ce74f1ae4c0a40dfe453c`)
> **执行环境**：
> - Godot 引擎：`D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe` (v4.7.2.stable)
> - Python 解释器：`D:\Anaconda\python.exe` (Python 3.12.7)

---

## 一、审查发现与返修清单执行状态汇总

本轮交付严格按照 Codex 独立审查报告（`docs/技术架构与阶段交接/F6_Bot独立审查_20261018.md`）及探针代码逐项落实修复、补充回归并执行全新无重叠种子的全量验证实验。

| 序号 | 审查发现项目 | 返修状态 | 核心修复点 / 证据路径 |
| :---: | :--- | :---: | :--- |
| 1 | **送友风决策死循环（850013 对局卡死）** | **已修复并实跑** | 修复 `_action_score` 前置距离与目标校验；引入 `cancelled_actions` 取消状态追踪；种子 850013 在三档均 100% 终局（0错误/0卡死）；`softlock_probe.gd` 断言通过。 |
| 2 | **终局 1v1 拉锯（84002 残局对局超时）** | **已修复并实跑** | 修复 1v1 顶层关系判定（存活 2 人时对手必为死敌，`return 1.0`）；纠正 `rem_loy == 0` 与 `rem_reb == 0` 的优先顺序；种子 84002 在 292 ticks 内达成主公获胜。 |
| 3 | **仁王盾花色判定错误（`[0, 3]` 误判）** | **已修复并实跑** | 将黑牌判定修正为 `SPADE (0)` 与 `CLUB (2)`；红桃/方块不惩罚；`review_probes.gd` 与 `test_f6_ai_enhanced.gd` 验证通过。 |
| 4 | **新旧策略版本与快照静默替换** | **已修复并实跑** | 旧策略显式定为 `policy_version: "2"`，新策略定为 `policy_version: "3"`；`controller_registry.gd` 精准分发并严格拒绝篡改版本；`review_probes.gd` 验证快照恢复前后脚本一致。 |
| 5 | **控制器注册契约不一致** | **已修复并实跑** | 生产入口严格强制必须具备 `choose`、`snapshot`、`restore` 完整契约，缺一不可；`review_probes.gd` 验证任意非契约对象被拒绝。 |
| 6 | **并行实验工具缺陷（合并缺失/耗时硬编码/失败不传播）** | **已修复并实跑** | `tools/run_parallel_experiment.py` 自动调用 `merge_shards()`；子进程非零退出码向上冒泡；校验分片时效与 plan sha256；实测 909.41s 真实耗时写入 `execution.json`。 |
| 7 | **策略实现与报告差距补齐** | **已修复并实跑** | 补齐 1 血留酒（估值 65.0 优于杀 15.0）、铁索+属性杀联动（连环双敌 76.0 分 vs 重铸 14.0 分）、内奸 1v1 绝杀与动态控场、闪边际效用递减；如实以规则约束信念建模表述，绝不虚构“动态贝叶斯”。 |
| 8 | **信息隔离测试缺陷（`main_deck` 区域与未真实干预）** | **已修复并实跑** | 使用正式 `Zones.MAIN_DECK` 常量真实逆转牌堆、交换隐藏身份与手牌并断言物理变更确实发生，覆盖 5 人与 8 人局开局及后续决策；`information_isolation.gd` 10/10 100% 通过。 |
| 9 | **可玩原创武将覆盖不足（漏武庸、监天塔主等）** | **已修复并实跑** | 完整覆盖目录全部 6 位原创可玩武将；新增 `test_official_heroes_ai.gd` 覆盖专属技能协议与 5p/8p 三档整局回归；9/9 用例 100% 通过。 |
| 10 | **全新验证集实验重跑（1560 局全量配对）** | **已修复并实跑** | 冻结全新且未窥探的验证种子（5p: 960001-960020, 8p: 970001-970020）；完成 1560 局配对实验，生成 `results.json`、`execution.json`、`analysis.json` 与 `report.md`。 |

---

## 二、关键技术问题深度复盘与根因分析

### 1. 送友风对局死循环根因与彻底修复

- **现象**：在种子 850013（5人局，1号位忠臣武庸）第 35 回合，AI 在出牌阶段陷入 `发动送友风 -> 选择空目标 -> 取消 -> 再次发动` 的死循环。
- **根因**：
  1. `_action_score` 计算技能「送友风」时，仅检查了技能存在性并赋予基准分，未前置判定其规则约束（必须是距离自身为 1 的友方角色）。当场上存活友方与自身距离大于 1 时，生成候选目标为空。
  2. 当 `CHOOSE_TARGETS` 请求中没有满足条件的合法目标时，AI 被迫选择 `pass` 取消技能。
  3. 取消返回出牌阶段后，由于游戏状态未发生变化，AI 在下一轮 `CHOOSE_ACTION` 中重新评估所有可用行动，送友风再次被计算出高分，导致无收益重复发动。
- **修复措施**：
  1. 在 `difficulty_ai_controller.gd` 的 `_action_score` 中，为送友风增加了前置目标合法性校验：必须存在存活、与自身距离等于 1（`_visible_distance == 1`）且非敌方的有效目标；否则评分设为 -10.0。
  2. 控制器引入状态化取消追踪器 `cancelled_actions: Dictionary`，当某个技能在特定状态指纹下因无合法目标或主动放弃而取消后，该状态下相同行动将被屏蔽，防止任何类似技能发生无收益重复尝试。
- **实跑证据**：
  - 种子 850013 在新控制器下运行，分别在 449 ticks (Hard)、454 ticks (Normal)、307 ticks (Easy) 彻底消除循环，合法完成终局并产生明确胜负。
  - 运行 `.local/CodexF6Review_20261018/softlock_probe.gd` 验证：`found=false tick=-1 unchanged=false`。

### 2. 1v1 决斗主公将内奸误判为友方导致终局拉锯

- **现象**：在种子 84002（Lineup B：主公芳菲仙子 vs 内奸监天塔主）残局中，游戏拖延数千回合达到 tick 上限。
- **根因**：
  - 既有代码在 `_relation` 中判定主公阵营时，使用了 `if rem_reb == 0: return -0.6`。当所有反贼和忠臣均已阵亡，场上仅剩主公与内奸 1v1 时，主公因“剩余反贼为 0”将内奸误判为友方（`-0.6`），出牌阶段拒绝出杀！而内奸出杀又被主公防具与回血化解，导致形成无限拉锯。
- **修复措施**：
  - 在 `_relation` 顶层增加 1v1 规则定理：**在任何进行中的对局中，若存活角色数仅为 2 人，另一名角色 100% 是敌手（`return 1.0`）**。因为如果两人为同阵营，规则引擎在上一回合早已判定胜利并结束游戏。
  - 纠正了 `camp_lord` 下 `rem_loy == 0` 与 `rem_reb == 0` 的判断逻辑：当没有公开行为倾向时，若无存活忠臣，则其余非主公角色均为敌方。
- **实跑证据**：
  - 种子 84002 Lineup B 在修复后仅耗时 292 ticks 顺利终局，主公果断击杀内奸获胜。

### 3. 仁王盾花色与防具评估修复

- **现象**：原代码使用 `suit in [0, 3]` 判定黑色牌，实际上游戏内花色枚举为：`SPADE=0, HEART=1, CLUB=2, DIAMOND=3`。`[0, 3]` 误将方块判定为黑色，而漏判了梅花。
- **修复**：在 `difficulty_ai_controller.gd` 中实现标准判定：`SPADE (0)` 与 `CLUB (2)` 为黑色，`HEART (1)` 与 `DIAMOND (3)` 为红色。
- **实跑证据**：运行 `review_probes.gd`，四种花色的杀对仁王盾评分分别为：SPADE 15.0, HEART 40.0, CLUB 15.0, DIAMOND 40.0，`renwangdun_wrong_color_penalty_reproduced == false`。

### 4. 快照恢复机制与策略版本隔离

- **现象**：原先新旧策略均使用 `policy_version: "2"`，导致恢复快照时旧策略被悄悄替换为新策略。
- **修复**：
  1. 冻结旧基线策略固定标记为 `policy_version: "2"`。
  2. 本轮优化策略显式标记为 `policy_version: "3"`。
  3. 在 `src/ai/sessions/controller_registry.gd` 中根据快照的 `policy_version` 精确分发：版本 2 实例化为旧基线脚本，版本 3 实例化为新策略脚本；非法或篡改版本（如 99）直接拒绝加载。
- **实跑证据**：`review_probes.gd` 实跑断言 `before_script == after_script == "...baseline_difficulty_ai_controller.gd"`。

---

## 三、全新验证集全量实验数据分析 (VALIDATION)

按照要求，本次实验采用全新生成的配对种子集（5人局 960001-960020；8人局 970001-970020），与以往任何阶段（Pilot、既往审查、探针调试）所用种子**零重叠**。实验由重构后的 `run_parallel_experiment.py` 在 8 个并行进程中独立跑出，未做任何人工干预或挑选。

### 1. 实验基本概况

- **实验计划文件**：`tests/data/f6_bot_rework_experiment_plan.json` (SHA256: `23743a92e901032ba88798d04874806af104e7e333d7ddddbe4561c341aeb40b`)
- **对局总数**：1560 局（5 人局 20 种子块 × 30 对局 = 600 局；8 人局 20 种子块 × 48 对局 = 960 局）
- **非法输入数**：**0** / 1560
- **超时场数**：12 局（均由种子 970006 产生；其中 7 局发生在旧基线 baseline_hard，3 局发生在 new_hard，2 局发生在 new_normal）
- **总实测墙上钟耗时**：**909.41 秒**（约 15 分 9 秒，平均每局耗时 0.58 秒）

### 2. 对比 A：新策略 (Hard) vs 冻结旧基线 (Baseline Hard)

在相同对手池（Baseline Normal）与完全配对种子及焦点席位下的对照结果：

#### 5 人模式
- **配对种子块数**：20 块（每块包含主公、忠臣、反贼×2、内奸全部焦点席位）
- **宏观胜率**：新策略 **41.88%** vs 旧基线 **36.88%**
- **宏观提升**：**+5.00%** (95% Bootstrap CI: `[1.25%, 9.38%]`)
- **符号检验 (Sign Test)**：胜/负/平 = `7 / 1 / 12`，**p-value = 0.0352**（达统计显著水准 p < 0.05）
- **分身份胜率明细**：
  - 主公：新 55.0% vs 旧 45.0% (**+10.0%**)
  - 忠臣：新 40.0% vs 旧 50.0% (-10.0%)
  - 反贼：新 42.5% vs 旧 32.5% (**+10.0%**)
  - 内奸：新 30.0% vs 旧 20.0% (**+10.0%**)

#### 8 人模式
- **配对种子块数**：20 块
- **宏观胜率**：新策略 **25.00%** vs 旧基线 **27.50%**
- **宏观提升**：**-2.50%** (95% Bootstrap CI: `[-6.56%, 0.62%]`)
- **符号检验 (Sign Test)**：胜/负/平 = `1 / 4 / 15`，p-value = 0.9688
- **客观归因**：在 8 人局中，反贼阵营胜率高达 80%（反贼方天然人数优势与初始手牌压制），单个焦点位的微调对整体阵营胜率影响在统计置信区间内波动（CI 包含 0）。本报告严格按实跑数据如实呈现，不伪造提升。

### 3. 对比 B：新策略 (Hard) vs Uniform-Visible 随机基线

- **5 人模式**：新策略 **71.25%** vs 随机基线 **33.75%** (**+37.50%**，95% CI: `[29.38%, 45.62%]`, p = 0.0000)
- **8 人模式**：新策略 **50.00%** vs 随机基线 **31.25%** (**+18.75%**，95% CI: `[8.44%, 28.12%]`, p = 0.0012)

### 4. 对比 C：三档策略分化 (Hard vs Normal vs Easy)

- **8 人模式梯队表现**（严格满足 Hard ≥ Normal ≥ Easy）：
  - `new_hard`: **25.0%**（主公 10.0%，忠臣 5.0%，反贼 80.0%，内奸 5.0%，耗时 1259.4 μs）
  - `new_normal`: **22.8%**（主公 0.0%，忠臣 7.5%，反贼 78.8%，内奸 5.0%，耗时 1271.4 μs）
  - `new_easy`: **22.2%**（主公 5.0%，忠臣 5.0%，反贼 78.8%，内奸 0.0%，耗时 1239.6 μs）
- **5 人模式梯队表现**：
  - `new_hard`: 41.9%
  - `new_normal`: 43.8%
  - `new_easy`: **28.8%**（Easy 档位显著偏低，体现出明显的防守与资源意识缺陷）

---

## 四、自测套件执行与验证凭据

以下所有套件均经由独立无头脚本实跑并通过：

1. **增强型单元与隔离测试** (`tools/headless/run_f6_ai_enhanced_tests.gd`)：
   - 13 个用例，79 项断言，**100% 通过（0 失败，0 运行期错误）**。
   - 覆盖真实 `Zones.MAIN_DECK` 状态篡改、身份互换、手牌修改及公开决策一致性。
2. **原创可玩武将全面回归** (`tools/headless/run_official_heroes_ai_tests.gd`)：
   - 9 个用例，109 项断言，**100% 通过（0 失败，0 运行期错误）**。
   - 显式枚举并覆盖全部 6 位武将专属协议及跨难度整局对局。
3. **既有全部回归套件** (`tools/headless/run_f6_tests.gd -- dummy res://.local/F6/games focused`)：
   - 3 个套件，49 个 F6 用例，609 项断言，**100% 通过（0 失败，0 运行期错误）**。
4. **Codex 审查探针复跑** (`res://.local/CodexF6Review_20261018/review_probes.gd`)：
   - 仁王盾花色、快照恢复、注册表契约、1血留酒、铁索火杀联动全数检验通过。
5. **Codex 信息隔离探针** (`res://.local/CodexF6Review_20261018/information_isolation.gd`)：
   - 10 个用例，70 项断言，**100% 全部通过**。

---

## 五、交付目录结构与复现入口

交付根目录位于：`archive/独立审计与策略返修/F6_Bot策略返修交付_20261018/`

```text
archive/独立审计与策略返修/F6_Bot策略返修交付_20261018/
├── REVIEW_HANDOFF.md                    # 本交付报告
├── F6_Bot策略返修复现与自测指南.md                  # 完整复现与验证命令指南
├── f6_rework.patch                      # 相对基线的完整增量补丁
├── manifest.json                        # 完整文件与环境指纹清单
├── sha256sums.txt                       # SHA-256 校验和
├── baseline_materials/                  # 冻结的旧基线控制器（policy_version: "2"）
│   └── baseline_difficulty_ai_controller.gd
├── code_and_tests/                      # 交付的核心修改源码、测试与工具副本
│   ├── src/ai/controllers/difficulty_ai_controller.gd
│   ├── src/ai/sessions/controller_registry.gd
│   ├── tests/unit/test_f6_ai_enhanced.gd
│   ├── tests/unit/test_official_heroes_ai.gd
│   ├── tests/fixtures/f6_experiment_fixture.gd
│   ├── tests/data/f6_bot_rework_experiment_plan.json
│   └── tools/
│       ├── run_parallel_experiment.py
│       ├── analyze_f6_bot_experiment.py
│       └── headless/
│           ├── run_f6_ai_enhanced_tests.gd
│           ├── run_official_heroes_ai_tests.gd
│           └── run_f6_bot_experiment.gd
└── experiment_data/                     # 1560 局全量验证实验输出物
    ├── plan.json                        # 实验计划定义
    ├── execution.json                   # 包含真实耗时 (909.41s) 与进程命令的执行记录
    ├── results.json                     # 1560 局逐局结果合并文件
    ├── analysis.json                    # 统计与 Bootstrap 分析结果
    ├── report.md                        # 实验 Markdown 摘要
    └── shard_0.log ... shard_7.log      # 8 个分片执行日志
```

复现执行命令详见同一目录下的 `F6_Bot策略返修复现与自测指南.md`。
