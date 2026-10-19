# F6 Bot 策略返修复现与自测操作指南

本文档提供由 Codex 或复核人员在本地工作树直接复现本轮全部修复与实验验证的命令与操作指南。

---

## 一、环境要求

- **操作系统**：Windows 11
- **项目工作树根目录**：`C:\Users\junxu\.codex\worktrees\2b68\sgs_Project`
- **Godot 引擎可执行文件**：`D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe`
- **Python 解释器**：`D:\Anaconda\python.exe` (含 `numpy`)

在 PowerShell 终端中，所有命令执行前请首先确保工作目录在当前工作树：
```powershell
Set-Location 'C:\Users\junxu\.codex\worktrees\2b68\sgs_Project'
```

---

## 二、单元测试与专项探针复现命令

### 1. 运行增强型单元测试套件（含真实状态修改的信息隔离测试）
```powershell
& 'D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'C:\Users\junxu\.codex\worktrees\2b68\sgs_Project' --script res://tools/headless/run_f6_ai_enhanced_tests.gd
```
- **预期结果**：用例数 13，断言数 79，通过 13，失败 0，运行期错误 0，退出码 0。

### 2. 运行原创可玩武将技能与整局测试套件
```powershell
& 'D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'C:\Users\junxu\.codex\worktrees\2b68\sgs_Project' --script res://tools/headless/run_official_heroes_ai_tests.gd
```
- **预期结果**：用例数 9，断言数 109，通过 9，失败 0，运行期错误 0，退出码 0。覆盖武庸、监天塔主、龙公、芳菲仙子、秦百胜、薄青全部 6 位武将。

### 3. 运行 Codex 独立审查探针脚本
```powershell
& 'D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'C:\Users\junxu\.codex\worktrees\2b68\sgs_Project' --script res://.local/CodexF6Review_20261018/review_probes.gd
```
- **预期结果**：
  - `renwangdun_wrong_color_penalty_reproduced`: `false`
  - `baseline_snapshot_restore`: 恢复前后 script 严格一致 (`before_script == after_script`)，版本为 `"2"`
  - `registry_accepts_controller_without_snapshot_or_restore`: `false`
  - `one_hp_wine_retention`: `wine_value: 65.0 > slash_value: 15.0`，弃牌决策选择弃杀保留酒
  - `elemental_combo_with_two_enemies`: `chain_score: 76.0 > recast_score: 14.0`，选择对两名敌人使用铁索连环

### 4. 运行 Codex 信息隔离探针
```powershell
& 'D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'C:\Users\junxu\.codex\worktrees\2b68\sgs_Project' --script res://.local/CodexF6Review_20261018/information_isolation.gd
```
- **预期结果**：用例数 10，断言数 70，通过 10，失败 0，退出码 0。

### 5. 运行 F6 相关聚焦回归
```powershell
& 'D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'C:\Users\junxu\.codex\worktrees\2b68\sgs_Project' --script res://tools/headless/run_f6_tests.gd -- dummy res://.local/F6/games focused
```
- **预期结果**：用例数 49，断言数 609，通过 49，失败 0，退出码 0。

---

## 三、全量验证实验（1560 局）复跑命令

如需从头完整重跑验证实验（耗时约 15 分钟），执行以下命令：

```powershell
# 1. 执行 8 分片并行实验
& 'D:\Anaconda\python.exe' tools/run_parallel_experiment.py .local/F6ExperimentRework/validation validation tests/data/f6_bot_rework_experiment_plan.json --num-shards 8 --godot-cmd "D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe" --force

# 2. 对实验结果进行统计与 Bootstrap 分析
& 'D:\Anaconda\python.exe' tools/analyze_f6_bot_experiment.py .local/F6ExperimentRework/validation/results.json .local/F6ExperimentRework/validation
```

- **预期输出**：
  - 自动合并 8 个分片生成 `.local/F6ExperimentRework/validation/results.json`（共 1560 局对局记录）。
  - 生成 `.local/F6ExperimentRework/validation/execution.json`（记录真实执行秒数、进程命令与状态）。
  - 生成 `.local/F6ExperimentRework/validation/analysis.json` 与 `.local/F6ExperimentRework/validation/report.md`。
  - 非法决策数：0。
