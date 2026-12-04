# 墨石：通用 UI 主题

2026-10-22，当前工作树 `2b68/sgs_Project`，分支 `codex/project-development4`，基线 HEAD `08ef219274e6bba5b8afe6e3712d622cd19b46b5`。

## 设计与使用

- 中性墨灰阅读面板、柔白正文、浅金主要操作，覆盖大厅、随机五选一、武将库、牌桌、设置、判定/选牌弹窗和终局结算。
- 纸面卡牌采用统一的纸白、黑红花色和绿色选中边框；选中保留“✓ 已选择”，体力、濒死、身份与技能含义仍有文字提示。
- 武将各自的插画色调和战斗效果含义保留；大面积界面底色不再偏蓝绿。
- 牌桌顶部采用实色承载文字，底部为 96% 不透明墨灰；公共出牌区标题有独立实色底板，减少复杂背景对文字的影响。
- 公共出牌区保留叠放顺序，旧牌不再整张变透明，避免背景透进纸面影响花色、点数和使用者说明。
- 设置 → 背景 → 背景压暗：0–65%，默认 28%。0% 保留图片亮度，数值越大越暗。纯黑遮罩不会给图片附加绿/蓝色调。
- 自定义图片与压暗程度自动保存。未上传图片时滑块不可编辑；恢复默认背景保留压暗偏好，供下次上传使用。

## 维护入口

`src/presentation/ui/visual_theme.gd` 集中定义阅读面板、按钮状态、文字、边框和纸面卡牌色板。`prototype_table.gd` 的继承常量和完整 UI 的局部覆盖共同引用它，避免仅通用按钮换色而弹窗保留旧色。

`table_background.gd` 将明暗偏好存入背景路径旁的 `.cfg` 文件，旧版本没有配置时使用默认值。保存通过临时文件替换；失败不修改当前值，界面会反馈错误。该设置不进入对局状态或 RNG。

快速重建页面时的按钮声音绑定改为延迟传递实例 ID，在回调执行时确认按钮仍然有效，解决已销毁对象作为强类型参数传入的引擎错误。

## 验证

Godot 4.7.2，通过 `tools/resolve_godot.ps1` 解析真实引擎，所有命令显式使用当前工作树 `--path`。渲染检查使用本机 NVIDIA OpenGL Compatibility；输入为 Godot viewport 合成鼠标/键盘事件，不是人工鼠标游玩。

| 检查 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| 新主题、6 类自定义背景、保存恢复、滑块输入、无偏色像素检查 | 6 | 238 | 通过 |
| 大厅、选将、武将库、音效设置与各阵营终局 | 9 | 684 | 通过 |
| 多窗口尺寸、卡牌文字、手牌滚动和战况布局 | 28 | 2040 | 通过 |
| 原有背景导入、异常图片、恢复默认及持久化 | 4 | 82 | 通过 |
| 琉璃与顺手牵羊界面回归 | 12 | 300 | 通过 |
| 合计 | 59 | 3344 | 全部通过 |

新色板检查普通正文、辅助文字、语义文字与各实色面板/纸面之间的对比度至少为 4.5:1；这不是对所有插画、禁用控件和半透明动画做出的整应用无障碍认证。

检查覆盖 5/8 人牌桌、1440×900 与 1100×800，以及原布局套件的其他窗口尺寸。背景样本包含浅色、暖橙、冷蓝、粉紫、深色和高反差棋盘；这些色块为压力测试素材，不是新内置背景。另查看了当前保存背景的真实渲染截图。

最终日志无脚本解析/编译错误、无效调用、延迟按钮回调错误或对象泄漏。需要区分的日志如下：

- 原背景套件主动加载 `invalid.jpg`，产生一次预期的图片解码错误，验证失败上传不会覆盖旧背景。
- 三个 GPU 套件仍报告 `Can't create shader cache folder ... user://`。这是本验证环境的缓存目录写入问题，GPU 渲染和截图已实际完成；没有据此宣称整个引擎日志零错误。
- 初次导入与早期试验日志保留在 `.local/neutral_theme_validation`，最终交付结果以本目录命名的报告和日志为准。

本轮开始时已有的 `project.godot`、`card_use_frame.gd`、`zone_service.gd` 修改通过前后 SHA-256 比对保持一致。`game_ui.gd` 已有的公开牌优先选择逻辑保留，仅调整对应配色；相关 12 例回归通过。没有提交 Git。

## 截图

大厅：

![大厅](lobby_1440x900.png)

默认八人牌桌：

![默认八人牌桌](table8_default.png)

浅色 / 粉紫背景：

![浅色背景](table8_light.png)

![粉紫背景](table8_pink.png)

小窗口背景设置与选牌状态：

![背景设置](settings8_1100x800.png)

![选中手牌](table5_selected_small.png)

选将与结算：

![选将](selection_1100x800.png)

![结算](result8_camp_lord_1440x900.png)

## 复现

从当前工作树运行，每次选择一个新的输出目录：

```powershell
$engine = & ./tools/resolve_godot.ps1
& $engine --path (Get-Location).Path --rendering-method gl_compatibility --log-file "$PWD/.local/theme-check.log" --script res://tools/headless/run_neutral_theme_tests.gd -- res://.local/theme-check capture
```

其他套件入口：`run_visual_refresh_tests.gd`（末尾加 `capture`）、`render_ui_art.gd`（默认截图）、`run_background_tests.gd`（headless）、`run_liuli_snatch_ui_tests.gd`（headless），均位于 `tools/headless/`。
