# 顺手牵羊选取琉璃白玉屐

测试工作树：`C:/Users/junxu/.codex/worktrees/2b68/sgs_Project`，分支 `codex/project-development4`，Godot 4.7.2。

## 复现与修复

原选牌窗口先展示全部暗手牌，随后依次展示装备、判定牌和宝物。目标有 28 张手牌及装备、判定牌时，白玉屐控件落在滚动区域可视范围之外。1440×900 测试中，滚动区底部为 y=826，白玉屐顶部为 y=1064。规则候选仍包含 `card:10006`，滚动到该控件后可以正常取得，因此本次修复针对界面显示顺序。

公开牌现在排在暗手牌之前，顺序为宝物、装备、判定牌。白玉屐初始完整可见，无需先滚过暗手牌；空手牌提示同步改为选择上方公开牌。顺手牵羊、过河拆桥共用此窗口。

规则保持原有条件：弃牌堆没有净魂仙气时，白玉屐进入使用者手牌；有一张时，移除该净魂仙气并防止本次失去，随后第二次顺手可以取得白玉屐。

## 验证

全部为自动化验证。新增用例通过 Viewport 注入鼠标按下与抬起事件，点击顺手牵羊手牌、目标、确认按钮与白玉屐；并非人工鼠标试玩。

| 入口 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| `run_liuli_snatch_ui_tests.gd` | 12 | 300 | 通过 |
| `run_target_pick_ui_tests.gd` | 10 | 884 | 通过 |
| `run_fairy_tests.gd` | 30 | 741 | 通过 |

新增回归覆盖五人／八人局、1440×900／1100×800 窗口、宝物为唯一目标牌、有／无弃牌堆净魂仙气、拥挤手牌和公开区域、待选牌存读档。断言白玉屐在初始滚动位置完整可见，并核对点击后的实际区域及防失去次数。

三个最终运行日志扫描 `SCRIPT ERROR|Parse Error|Compile Error|Invalid call|ERROR:|WARNING:|leaked|timeout` 无匹配，`git diff --check` 通过。

复跑新增回归：

```powershell
$taskGodot = powershell -NoProfile -ExecutionPolicy Bypass -File tools/resolve_godot.ps1
& $taskGod --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --log-file 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project/.local/liuli_snatch_after.log' --script res://tools/headless/run_liuli_snatch_ui_tests.gd
```

本次未改动已有的 `project.godot`、白银狮子区域离场修复及其回归脚本，也未提交 Git。
