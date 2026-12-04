# 监天塔主初版验证证据

工作树：`C:\Users\junxu\.codex\worktrees\b820\sgs_Project`。引擎由 `tools/resolve_godot.ps1` 定位为Godot4.7.2，运行时显式传入此工作树的 `--path`。

- [定向规则与整局：11用例 / 2125断言](rules/results.md)
- [图形控件与截图：9用例 / 156断言](ui/results.md)
- [F1至F4-B完整回归：291用例 / 6938断言](f1_f4b.md)
- [实施、用户裁定与证据限制](../../03_GPT实施/UI-19_监天塔主初版实装与自验_2026-10-13.md)

主要截图：[技能](ui/jiantian_skills.png)、[5人开局](ui/jiantian_opening_5.png)、[8人开局](ui/jiantian_opening_8.png)、[1100×800顶牌观看](ui/jiantian_top5_1100x800.png)、[完整手牌末端](ui/jiantian_hand_end_1100x800.png)、[空手牌](ui/jiantian_empty_hand_1100x800.png)、[命败询问](ui/jiantian_mingbai_1100x800.png)、[耐久归零](ui/jiantian_exhausted_1100x800.png)。对应1440×900截图也在 `ui` 目录。

规则测试检查真实顺手牵羊结算、弃置免疫在手牌中持续、伪造弃置被拒绝、耐久归零仍扣上限并入堆、所有七种即时伤害牌的命败、免疫与伤害防止穿透、闪电排除、观看隐私、独立快照恢复后一致继续以及五人／八人混合武将整局。

控件脚本通过 `InputEventMouseButton` 点击真实按钮，采用窗口最终变换定位；观看阶段保存并载入后仍需明确确认，完整手牌滚动到末端。该证据不是人工操作，脚本置景与控件输入分别用于准备场景、验证交互。

最终图形日志仍有环境已有的着色器缓存目录警告；没有 `SCRIPT ERROR`。首轮图形采集的一次八人选将未转场现象、后续通过及未查明的边界已保留在实施记录。

复验示例，在当前工作树运行：

```powershell
$taskGodot = & ./tools/resolve_godot.ps1
& $taskGodot --headless --path (Get-Location).Path --script res://tools/headless/run_jiantian_tests.gd -- res://.local/Jiantian/recheck
& $taskGodot --headless --path (Get-Location).Path --script res://tools/headless/run_jiantian_ui_tests.gd -- res://.local/Jiantian/UIRecheck
```
