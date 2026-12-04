# F6 Bot 策略第二轮返修：独立复现指南 (F6_Bot策略第二轮返修复现指南.md)

交付批次：Gemini 第二轮返修交付  
交付日期：2026-10-18（America/New_York）  
当前状态：**Gemini 第二轮返修自检完成，待 Codex 独立审查复跑。**

---

## 1. 交付目标与四项核心修复概述

针对 Codex 独立审查报告（`docs/技术架构与阶段交接/F6_Bot返修独立复核_20261018.md`）指出的 4 项 P2 级问题，本轮完成全面修复、探针验证与全量测试：

1. **主动用酒与保命价值冲突**：
   - 彻底区分出牌阶段增伤酒与濒死自救酒。
   - 建立 `_effective_wine_attack_eval()` 评估后续可用杀、仁王盾/藤甲防具阻挡、敌方血量与斩杀收益。
   - 无可用杀或无合法攻击目标时，拒绝主动喝酒（返回负分，AI 自动选择 pass），手牌与血量保留，与弃牌阶段保酒价值（65.0）严格统一。
   - 拥有明确斩杀收益时（例如 1 血持有酒+杀面对 2 血敌人），主动喝酒得 50.0 分（高于杀的 37.75 分），先酒后杀斩杀。
   - 濒死自救优先用酒救己、保留更灵活的桃。
2. **快照恢复报错且部分写入**：
   - 重构 `restore()` 为全字段原子预校验模型：在修改任何控制器内部变量前，完整校验 `difficulty`、`decisions`、`event_cursor`、`cancelled_actions`（必须为 Dictionary 且键值均为 String）、`last_attempted_action`（String）、`last_attempted_state_key`（String）以及关联关系一致性。
   - 校验通过后一次性提交状态；校验失败立刻返回 `false`，控制器内部状态严格不变（`state_unchanged=true`），绝不产生任何运行时脚本报错。
3. **取消记录随事件游标失效**：
   - 状态指纹彻底剥离 `event_cursor`，改为基于局势可见特征（回合、阶段、存活各角色血量、手牌ID/数量、装备区、判定区、横置及忍标记）构建可见指纹。
   - 正常的发动、询问、取消事件推进公开事件序号时，不冲刷取消黑名单。
   - 区分根行动与插入响应（如无懈可击窗口、求桃窗口等），插入响应的 pass 不会污染根行动的取消记录。
4. **实验合并缺少计划完整性检查**：
   - `merge_shards()` 严格要求传入计划哈希（缺失报错拒绝），并自动从实验计划与阶段推导完整预期任务集合。
   - 严格核验预期种子、人数、焦点席位、比较组和策略组合；拒绝空分片、缺失任务、重复任务与未预期任务。
   - 从逐局记录中独立重算失败场数与非法输入总数，并核对分片声明值。
   - 子进程启动显式传入 `--path <project_root>` 及 `--log-file <workspace_path>`，根除日志路径冲突。

策略版本已提升为可识别的 **`POLICY_VERSION := "4"`**，并在 `src/ai/sessions/controller_registry.gd` 精准分发（v4 最新策略、v3 返修1旧策略、v2 冻结旧基线），绝不发生静默替换。

---

## 2. 环境与基线信息

- **工程目录**: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project`
- **Git 分支**: `codex/project-development4`
- **Git HEAD**: `46af8197ee967371a81ce74f1ae4c0a40dfe453c`
- **Godot 引擎**: `D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe` (v4.7.2.stable.official.ed1daf0bf)
- **Python 解释器**: `D:\Anaconda\python.exe` (Python 3.12.13)

---

## 3. 完整复现步骤

### 步骤一：应用源码与补丁

所有变更代码已完整包含在 `code_and_tests/` 目录中，可直接覆盖至工程目录；或通过增量补丁应用：

```powershell
# 方式 A：直接同步文件
Copy-Item -Recurse -Force "archive\独立审计与策略返修\F6_Bot策略第二轮返修交付_20261018\code_and_tests\*" ".\"

# 方式 B：使用 patch 文件
git apply "archive\独立审计与策略返修\F6_Bot策略第二轮返修交付_20261018\f6_round2_rework.patch"
```

### 步骤二：运行四项问题针对性探针

#### 1. 运行快照异常恢复探针（验证原子性与零脚本报错）
```powershell
& "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project" --script "res://.local/CodexF6ReworkReview_20261018/restore_invalid_probe.gd"
```
**预期输出**：
`{"restore_return":false, "state_unchanged":true}`，退出码 0，零运行时报错。

#### 2. 运行行为探针（验证主动酒与取消记录持久性）
```powershell
& "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project" --script "res://.local/CodexF6ReworkReview_20261018/behavior_probes.gd"
```
**预期输出**：
- `wine_real_rule_chain`: 1 血手里只有酒，AI 选择 `pass`，酒留在 `zone:hand:1`，`boost_uses_after: false`。
- `cancellation_with_public_event_progress`: 询问/取消推进 seq 11->12 后，重试选择 `pass`，不陷入死循环。

#### 3. 运行合并完整性探针（验证空分片与缺失任务被拒绝）
```powershell
python "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\GeminiRound2Review\merge_completeness_round2_probe.py"
```
**预期输出**：
`empty_shard_rejected: true`, `rc_empty: 1`, `missing_tasks_rejected: true`, `rc_missing: 1`, `actual_validation_accepted: true`, `rc_actual_val: 0`。

---

### 步骤三：运行全量回归测试套件

#### 1. 运行完整 32 套件 / 345 用例 F6 既有回归
```powershell
& "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project" --script "res://tools/headless/run_f6_tests.gd" -- "res://.local/GeminiRound2Review/f6_all_tests.md" "res://.local/GeminiRound2Review/games" "full"
```
**预期输出**：
`套件数：32，用例数：345，断言数：7587，通过用例：345，失败用例：0，运行期错误：0`，退出码 0。

#### 2. 运行 6 位原创武将全阵容测试（含 18 场完整对局）
```powershell
& "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project" --script "res://tools/headless/run_official_heroes_ai_tests.gd" -- "res://.local/GeminiRound2Review/official_heroes_tests.md"
```
**预期输出**：
`套件数：1，用例数：9，断言数：109，通过用例：9，失败用例：0，运行期错误：0`，退出码 0。

#### 3. 运行返修增强测试
```powershell
& "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project" --script "res://tools/headless/run_f6_ai_enhanced_tests.gd"
```
**预期输出**：
`套件数：1，用例数：13，断言数：115，通过用例：13，失败用例：0，运行期错误：0`，退出码 0。

---

### 步骤四：运行新验证集多进程实验

使用未参与调参的新验证种子（5 人：980001–980020，8 人：990001–990020，合计 1,560 局）：

```powershell
python "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\run_parallel_experiment.py" "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\GeminiRound2Review\validation_experiment" validation "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tests\data\f6_bot_round2_experiment_plan.json" --num-shards 8 --godot-cmd "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --force
```

### 步骤五：独立重算实验统计数据

```powershell
python "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\tools\analyze_f6_bot_experiment.py" "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\GeminiRound2Review\validation_experiment\results.json" "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project\.local\GeminiRound2Review\validation_experiment"
```

该命令将直接生成 `analysis.json` 与 `report.md`，可与交付目录中的文件逐字对比。
