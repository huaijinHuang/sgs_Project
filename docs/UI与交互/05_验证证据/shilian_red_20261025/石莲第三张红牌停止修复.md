# 石莲第三张红色牌立即停止

2026-10-25，工作树 `C:/Users/junxu/.codex/worktrees/2b68/sgs_Project`，分支 `codex/project-development4`。未提交，保留已有改动及此前魂压与拳剑修复。

## 原因与修复

石莲原来仅在判定花色为红桃时累计次数，方块虽然也是红色牌，却未计数。因此三张红牌中只要有方块，就可能继续判定第四张乃至更多牌。新增回归在修复前复现5个失败用例、40条失败断言。

现按红桃或方块累计，每次判定牌正常生效并获得后检查累计数，第三张红色牌后立即结束石莲，不再建立下一张判定帧。黑桃、梅花不增加红色牌次数，但仍按原规则获得；每次发动重新计数。保留既有持久化计数键和公开事件结构，避免仅为字段改名改变存档格式。技能资料、技能按钮提示、选择提示和公开战况同步使用红色牌表述。

## 最终验证

| 范围 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| 红莲规则专项 | 23 | 1354 | 全通过 |
| 红莲真实控件自动化 | 16 | 366 | 全通过 |
| 普通/困难、五人/八人完整对局 | 4 | 2670 | 全通过 |
| 合计 | 43 | 4390 | 全通过 |

新增规则场景覆盖红桃/方块混合、全方块、全红桃、夹杂黑桃及梅花，分别断言获得牌数量、第三张红牌入手、下一张牌仍在牌堆顶，以及没有额外的翻判定牌事件。每种场景重复两次，检查计数重置。另在累计两张红牌后、第三张红牌结果已产生但尚未计数的两个边界独立恢复存档，继续执行并验证同样停止条件；公开投影及战况最终显示3张红色牌。

控件测试在1440×900、1100×800和1280×720移动布局下，以合成鼠标输入点击真实石莲按钮，固定判定顺序为红桃、方块、方块，验证只获得这三张牌且第四张牌未动。检查按钮与请求提示均说明第三张红色牌停止。此为自动化控件验证，未执行人工游玩或Android APK运行验收。

四场完整对局均独立恢复中途存档并继续至终局。最终日志无脚本错误、解析/编译错误、无效调用或对象泄漏。日志均保留Windows引擎环境信息 `Failed to read the root certificate store`，修复前也存在；本次离线规则及控件测试均通过。

报告与日志分别为 `rules.md`、`ui.md`、`matches.md`、`rules.log`、`ui.log`、`matches.log`。修复前原始失败记录保留在工作树 `.local/shilian_red_20261025/before` 与 `before.log`。

## 复现

```powershell
$godot = & ./tools/resolve_godot.ps1
& $godot --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --script res://tools/headless/run_honglian_tests.gd -- res://.local/shilian_red_20261025/rules
& $godot --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --script res://tools/headless/run_honglian_ui_tests.gd -- res://.local/shilian_red_20261025/ui
& $godot --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --script res://tools/headless/run_honglian_match_tests.gd -- res://.local/shilian_red_20261025/matches
```
