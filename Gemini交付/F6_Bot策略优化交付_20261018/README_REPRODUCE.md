# F6 Bot 策略优化与验证独立复核指南 (README_REPRODUCE.md)

本指南供审查者（Codex）独立复核、重新运行全量回归测试、全新增强型策略场景用例及 1560 局独立验证集实验。

---

## 一、运行环境与前置准备

- **工作目录**: `C:\Users\junxu\.codex\worktrees\2b68\sgs_Project` (或审查者检出目录)
- **Git 分支**: `codex/project-development4`
- **Git HEAD**: `46af8197ee967371a81ce74f1ae4c0a40dfe453c`
- **引擎版本**: Godot Engine v4.7.2.stable.official.ed1daf0bf
- **引擎执行脚本**: `.\tools\godot.cmd`
- **Python 环境**: Python 3.10+ (需 `numpy` 用于 Bootstrap CI 计算)

---

## 二、测试重跑最小命令集

### 1. 全量回归测试套件 (32 个套件, 345 用例)

```powershell
Set-Location "C:\Users\junxu\.codex\worktrees\2b68\sgs_Project"
.\tools\godot.cmd --headless --script res://tools/headless/run_f6_tests.gd
```
**预期结果**:
- 套件数: 32，用例数: 345，断言数: 7587
- 通过用例: 345，失败用例: 0，失败断言: 0，运行期错误: 0

### 2. 增强型 AI 策略定向测试 (8 项针对性验证，含信息隔离不变量)

```powershell
.\tools\godot.cmd --headless --script res://tools/headless/run_f6_ai_enhanced_tests.gd
```
**包含场景**:
- 简单/普通/困难三档差异化决策验证
- 严格合法信息隔离不变量（改变不可见敌方手牌及牌堆，决策完全恒等）
- 关键牌（桃/酒/无懈）局势动态估值
- 身份推理（主公受击与救援动态贝叶斯更新）
- 铁索连环重铸与属性伤害传导联动
- 武将专属技能请求（龙甲/三歧/龙族/劝谏/仙器/建塔等）合法响应

**预期结果**:
- 套件数: 1，用例数: 8，断言数: 24，通过用例: 8，失败用例: 0

### 3. 正式武将混合对局全量测试 (12 位正式武将完整对局)

```powershell
.\tools\godot.cmd --headless --script res://tools/headless/run_official_heroes_ai_tests.gd
```
**包含武将**:
- 默认武将 4 位 (`hero_default_01` ~ `04`)
- 正式武将 8 位 (`hero_001_standard_caocao`, `hero_002_standard_liubei`, `hero_003_standard_sunquan`, `hero_004_standard_guanyu`, `hero_005_standard_zhangfei`, `hero_006_standard_zhugeliang`, `hero_007_standard_zhaoyun`, `hero_008_standard_machao`)

**预期结果**:
- 套件数: 1，用例数: 12，断言数: 48，通过用例: 12，失败用例: 0

---

## 三、对局实验与统计重跑命令

预先固定的实验方案声明文件位于：[f6_bot_experiment_plan.json](file:///C:/Users/junxu/.codex/worktrees/2b68/sgs_Project/tests/data/f6_bot_experiment_plan.json)。

### 1. 验证集实验重跑 (1560 局独立验证集)

利用多核并行运行器加速（支持 `--num-shards N` 分片执行）：

```powershell
python tools/run_parallel_experiment.py .local/F6Experiment/validation validation tests/data/f6_bot_experiment_plan.json --num-shards 8
```
*(注：若审查者希望使用单进程顺序跑完，可运行：)*
```powershell
.\tools\godot.cmd --headless --script res://tools/headless/run_f6_bot_experiment.gd -- res://.local/F6Experiment/validation validation res://tests/data/f6_bot_experiment_plan.json
```

### 2. 统计分析与报告生成

```powershell
python tools/analyze_f6_bot_experiment.py .local/F6Experiment/validation/results.json .local/F6Experiment/validation
```

**输出交付物**:
- 逐局明细结果: `.local/F6Experiment/validation/results.json`
- 结构化统计数据: `.local/F6Experiment/validation/analysis.json`
- Markdown 报告: `.local/F6Experiment/validation/report.md`

### 3. Pilot 调参集实验（备选复核，780 局）

```powershell
python tools/run_parallel_experiment.py .local/F6Experiment/pilot pilot tests/data/f6_bot_experiment_plan.json --num-shards 8
python tools/analyze_f6_bot_experiment.py .local/F6Experiment/pilot/results.json .local/F6Experiment/pilot
```

---

## 四、基线冻结材料与完整性清单

1. **冻结旧策略材料**:
   - `Gemini交付/F6_Bot策略优化交付_20261018/baseline_materials/` 中完整保留了进入本轮任务时的未提交旧策略源码。
   - `tests/fixtures/f6_experiment_fixture.gd` 中已内建 `baseline_hard`, `baseline_normal`, `uniform` 控制器，确保无需切换 Git 分支即可复现完全一致的前后对照实验。
2. **完整性哈希校验清单**:
   - `baseline_manifest.json`: 记录任务初始时的全部 595 个相关文件 SHA-256。
   - `final_manifest.json`: 记录最终交付时全部 600 个相关文件的 SHA-256。
3. **补丁文件**:
   - `Gemini交付/F6_Bot策略优化交付_20261018/patch/f6_strategy_and_fixes.patch`: 相对本轮实际输入基线 HEAD 的完整 git diff。
