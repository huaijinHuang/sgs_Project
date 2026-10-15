# 音频退出清理与重复开局检查 · 2026-10-15

工作树：`C:\Users\junxu\.codex\worktrees\34d4\sgs_Project`，分支：`codex/project-development3`，检查基于提交 `d97b76d`。

## 结论与修正

原战斗测试 9 个用例、164 条断言通过，但退出时可复现 4 个残留对象：2 个 `AudioStreamWAV` 与 2 个 `AudioStreamPlaybackWAV`。见 [修正前详细日志](before_battle_verbose.txt)。

播放器停止并不表示音频后台已释放播放实例。原测试固定等待 60 毫秒后退出，存在时序竞争；对照运行中播放器均已无播放实例，后台仍可持有 WAV。延长等待后可消除警告，但修正采用实际释放条件，不依赖固定延时。Godot 的 [AudioServer 源码](https://github.com/godotengine/godot/blob/master/servers/audio/audio_server.cpp) 中，停止播放先标记淡出删除，再由混音及后续清理回收；此源码仅辅助解释，结论以本机 4.7.2 复现和断言为准。

两个测试入口现在先禁止新的音效、停止播放、释放界面，然后通过弱引用等待全部合成 WAV 消失。最多等待 2 秒，超时会产生失败断言、失败报告与非零退出码。弱引用采集在同步函数内完成，避免观察代码自身的循环临时变量持有 WAV。未修改生产音效或规则代码。

新增 12 次交替五人／八人开局、播放全部 8 路音效、返回大厅的检查：每次停止的播放实例均释放；始终复用原来的 8 个播放节点与 17 个音效数据对象，没有发现这条路径的音频对象累积。该检查通过程序调用生产流程，不是手工鼠标验收，也不能代替无限时长内存分析。

另在原生 OpenGL 窗口与 WASAPI 音频下，于胜利音播放 100 毫秒后向界面发送关闭通知，经过生产关闭处理器退出，未发现泄漏警告。见 [原生关闭日志](native_close_verbose.txt)；这是程序发送通知，不是物理点击窗口关闭按钮。

## 本机验证

| 模式 | 测试 | 用例 / 断言 | 结果与引擎日志 |
| --- | --- | ---: | --- |
| Headless | 战斗特效与退出释放 | 10 / 165 | [结果](verified_battle_effects_ui_results.md) · [日志](verified_battle_effects_ui.txt) |
| Headless | 视觉、终局、12 次开局与退出释放 | 9 / 673 | [结果](verified_visual_refresh_results.md) · [日志](verified_visual_refresh.txt) |
| 原生 OpenGL + WASAPI | 战斗特效与退出释放 | 10 / 165 | [结果](gpu_battle_effects_ui_results.md) · [日志](gpu_battle_effects_ui.txt) |
| 原生 OpenGL + WASAPI | 视觉、终局、12 次开局与退出释放 | 9 / 673 | [结果](gpu_visual_refresh_results.md) · [日志](gpu_visual_refresh.txt) |

4 次运行合计 38 个用例、1,676 条断言全部通过，退出码均为 0。最终日志均无脚本错误、引擎错误、WARNING、泄漏实例或未认领 StringName。原生窗口测试未开启截图捕获，未声明主观音效听感验收。

## 复现

在该工作树 PowerShell 中，使用实际 Godot 与新的输出目录：

```powershell
$godot = & ./tools/resolve_godot.ps1
& $godot --headless --verbose --path . --script res://tools/headless/run_battle_effects_ui_tests.gd -- res://.local/audio_lifecycle/recheck_battle
& $godot --headless --verbose --path . --script res://tools/headless/run_visual_refresh_tests.gd -- res://.local/audio_lifecycle/recheck_visual
```

删除 `--headless` 即可使用原生窗口与系统音频运行相同测试。本次沙箱验证将进程的 `APPDATA`、`LOCALAPPDATA` 指向 `.local/leak_diagnosis_20261015/runtime`，存档写入各测试输出目录；视觉套件恢复原设置文件。
