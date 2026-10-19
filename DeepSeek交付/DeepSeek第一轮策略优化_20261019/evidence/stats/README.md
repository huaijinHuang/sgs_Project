# R7 统计工具（analyze_r7.py）使用说明与口径决定

## 工具与用法

```powershell
# 依赖：C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe
python tools\deepseek\analyze_r7.py <results.json> <output_dir>
# 可选：第 5/6 项改臂（默认 c_v7vsuni，见下）
python tools\deepseek\analyze_r7.py <results.json> <output_dir> --uniform-comparison-arm c_v7hard
```

输出：

- `<output_dir>/analysis.json`：机器可读，含 14 项比较的全部原始差、种子块宏观差、
  95% Bootstrap CI、单/双侧符号检验、Holm 逐步校正、判定、四身份分项、三档、决策耗时、
  失败/非法计数、边界警告；旧格式输入另含 `legacy_regression`。
- `<output_dir>/report.md`：中文报告（严格使用契约 2.3 措辞：均值较高 / 有统计支持 /
  尚无充分证据 / 实质退化；并明确声明“固定对手池配对实验，不是混桌普遍胜率”）。
  章节：0 数据与口径 / 1 14 项比较（含种子块、配对局数、判定条件表）/ 2 Holm 逐步校正 /
  3 四身份分项胜率与宏观 / 4 四身份分项配对差 + 内奸专项说明 / 5 三档梯度 /
  6 退化检查 / 7 决策耗时 / 8 数据缺失与失败记录（模板）/ 9 旧格式回归（旧数据时）。

自测：`python .local\DeepSeekR7_20261019\stats\selftest.py` → 生成 `selftest.md`（87 项）。

## Lead 已确认（2026-10-19）
1. 第 5/6 项主分析用 `c_v7vsuni − c_uniform`；跨池 `c_v7hard − c_uniform` 仅作
   `supplementary` 敏感性参考，不判定、不进 Holm 族。
2. Holm 族：1–10 项单侧 p、11–14 项双侧 p；全单侧口径仅作敏感性对照。
3. 报告须单独列出四身份分项配对差与配对数、内奸专项说明（8 人内奸基线 0/20 重点观察），
   并标注每组比较的局数/种子块数与四种判定措辞的条件；“数据缺失/失败记录”章节做成模板。


## 关键口径决定（Lead 已确认）

1. **第 5/6 项的两臂选择**：契约 2.3 表格写作 `v7_hard − uniform`，未写 arm_id。
   本工具主分析用 `c_v7vsuni − c_uniform`（两者对手池都是 `uniform`，与上一轮
   comp_b_uniform 完全同口径；`c_v7vsuni` 臂在契约 2.1 中的用途即“新困难对随机”）。
   跨对手池的 `c_v7hard − c_uniform` 作为 `supplementary` 敏感性参考列出（不判定）。
   如 Lead 认为主分析应改用 `c_v7hard`，加 `--uniform-comparison-arm c_v7hard` 即可，
   点估计/CI/符号检验会按新臂组合重算，14 项集合不变。

2. **Holm 族的 p 选择**：第 1–10 项用对预声明方向（>0）的单侧符号检验 p；
   第 11–14 项按契约表格标注的“>0（报告双侧）”使用双侧 p 进入 Holm 族。
   原因：若 14 项全部使用单侧 `p=P(X≥pos)`，则负向差异的 p 恒为 1，
   契约 2.3 的“实质退化 = CI 上界<0 且 Holm p<0.05”永远不可达，与契约自相矛盾。
   `analysis.json` 的 `holm.sensitivity_all_one_sided` 同时给出全单侧口径的 Holm 结果，
   便于核对；判定使用上述混合口径。

3. **bootstrap seed**：`20261019 + seats + 固定偏移`，偏移按比较族写死在
   `COMPARISONS` 常量中：v7−v2 0、v7−v6 10、v7−uniform 100、三档相邻 200/300、
   退化检查 400/500。

4. **旧格式回放**：无 `arm_id` 的旧行按 `comparison` + `focal_policy` + `opponent_policy`
   识别；若内嵌旧计划显示 `policy_version=6`、`baseline_policy_id` 以 `:2` 结尾、
   `new_policy_id` 以 `:6` 结尾，则做语义对照
   （`comp_a_baseline/new_hard→c_v6hard`、`baseline_hard→c_v2hard`、
   `comp_c_tiers/new_normal→c_v6normal`、`new_easy→c_v6easy`、`comp_b_uniform/uniform→c_uniform`）。
   旧数据回放沿用旧计划的 bootstrap seed（20261020）与旧偏移，以便与已验收独立实现
   逐位对齐；`legacy_regression.*.bootstrap_95_ci_r7_seed` 给出本轮规则 seed 下的对照。

5. **失败局**：按契约 2.4 保留并计入（不剔除），失败/非法计数单列在 `totals`。
