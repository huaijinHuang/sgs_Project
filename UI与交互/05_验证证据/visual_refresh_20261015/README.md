# 云庭视觉、音效与终局结算 · 2026-10-15

后续提交复核曾在 headless 战斗测试退出时复现 4 个音频对象残留；已将固定延时清理改为等待资源实际释放，并补充重复开局检查。原生窗口与 headless 均通过，详见 [音频生命周期复核](../audio_lifecycle_20261015/README.md)。下方统计保留本次原始验证记录。

本次实现与验证位于 `C:\Users\junxu\.codex\worktrees\34d4\sgs_Project`，分支 `codex/project-development3`。从该目录的 `开始试玩.cmd` 启动；启动器明确传递当前工作区的 `--path`。本次未修改规则引擎、身份胜负策略或对局随机源。

## 已实现

- 大厅：重排标题、模式入口与次要操作；五人／八人独立模式卡片；青绿山水、月轮与金色细线背景。
- 选将与武将录：步骤指引、统一卡片画面、武将山水印章、章节标题与搜索／筛选控件主题、明确的确认主操作。
- 牌桌与手牌：统一阅读底板、纸纹、选中光晕、按钮悬停／键盘焦点与禁用态；延续现有布局、公共区域与隐私边界。
- 弹窗与控件：统一设置、记录、记牌器、武将详情的按钮、输入框、滚动条、工具提示；页面与弹窗加入短时淡入。
- 战斗效果：在已有飞牌、刀光、火焰、雷弧、护盾和回复基础上增加扩散环与粒子，仍由公开事件驱动。伤害数字与伤害音只在真实体力结算后触发。
- 音效：17 种本地合成声音，覆盖悬停、点击、选将、行动提示、卡牌类别、判定、伤害、回复与胜负；8 路播放上限与同类触发限频。音量默认 55%，可静音、试听并保存偏好。没有外部声音素材或联网依赖。
- 结算：按观察玩家所属阵营显示“胜利／惜败”，展示获胜阵营、轮数、全员身份和最终状态；阵亡成员的胜负仍按阵营计算。支持查看终局牌桌、最近公开战况、同人数重新选将及返回大厅。读档保留终局，历史战斗音不重播。

## 预览

![大厅](lobby_1440x900.png)

![八人胜利结算](result8_camp_lord_1440x900.png)

[最小窗口选将](selection_1100x800.png) · [武将录](library.png) · [牌桌](table8.png) · [音效设置](audio_settings.png) · [失败结算](result8_camp_spy_1100x800.png)

[实际运行声音：胜利](victory.wav) · [实际运行声音：出杀](slash.wav)

终局截图采用测试角色和通过真实死亡结算构造的终局，未伪造生产胜负状态；它们是定向验证场景，不是手动完成整场游戏的证明。

## 验证结果

| 范围 | 用例 | 断言 | 证据 |
| --- | ---: | ---: | --- |
| 五人／八人完整对局、控件信号、存读档与保密 | 4 | 8,199 | [结果](full_game_results.md) / [引擎输出](full_game_engine.txt) |
| 牌桌／卡牌文字、长手牌、日志、缩放与 GPU 渲染 | 28 | 2,249 | [结果](layout_results.md) / [引擎输出](layout_engine.txt) |
| 战斗效果、真实伤害／回复、关闭特效与生命周期 | 9 | 164 | [结果](battle_results.md) / [引擎输出](battle_engine.txt) |
| 大厅、音频设置、三阵营 × 五人／八人结算与重新开局 | 7 | 408 | [结果](visual_result_audio_results.md) / [引擎输出](visual_engine.txt) |
| 合计 | 48 | 11,020 | 全部通过 |

最终输出均无 `SCRIPT ERROR`、`Parse Error`、`Compile Error` 或 `Invalid call`。战斗测试已增加音频停止后的退出清理，最终日志没有音频对象退出泄漏警告。`git diff --check` 通过。

新增测试直接经过生产 `_process()` 播放末次伤害反馈并自动进入结果；覆盖未结束不显示、弹窗暂缓、查看牌桌不反复弹窗、所有座次视角、阵亡队友随阵营获胜、窗口缩放、末行滚动、载入终局与读档静音、同人数再开局、音量与静音保存，以及规则与 RNG 摘要不变。新增运行输出 20 张不同页面截图，另有布局套件 38 张本地截图。

交互证据包括控件信号与 `Viewport.push_input` 合成鼠标输入，不能等同 OS 物理鼠标验收。已用 computer-use 查看原生游戏大厅窗口；进一步物理输入被桌面焦点切换打断，因此没有登记完整原生点击验收。音频验证覆盖实际生成的 PCM、播放调用、设置和生命周期，未声明完成主观听感验收。

## 复现

在本工作区 PowerShell 中使用实际 Godot 4.7.2：

```powershell
$godot = & ./tools/resolve_godot.ps1
& $godot --path . --script res://tools/headless/run_visual_refresh_tests.gd -- res://.local/visual_refresh/recheck capture
& $godot --headless --path . --script res://tools/headless/run_battle_effects_ui_tests.gd -- res://.local/visual_refresh/battle_recheck
& $godot --headless --path . --script res://tools/headless/run_ui_interaction_tests.gd -- res://.local/visual_refresh/interaction_recheck
& $godot --path . --script res://tools/headless/render_ui_art.gd -- res://.local/visual_refresh/art_recheck
```

每次使用新的输出目录。新增音效测试会恢复原设置文件，存档写入各自验证目录。本次沙箱运行将进程的 `APPDATA` 和 `LOCALAPPDATA` 指向 `.local/visual_refresh/runtime`，避免引擎尝试写入沙箱外的用户配置目录；普通双击试玩无需此调整。

主要实现：`src/presentation/ui/visual_theme.gd`、`ui_audio.gd`、`match_result.gd`，由 `game_ui.gd` 接入。动画装饰均不截获牌桌点击，音效不调用规则层随机源。
