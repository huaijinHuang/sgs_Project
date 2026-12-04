# 新增 project-development2 音效风格

目标分支 `codex/project-development4`，实施起点 `f80a8f4`。来源为 `codex/project-development2` 的提交 `7ba208a3dbbb30f10addd90aabe79561ec903641`。

设置 → 音效 → 音效风格新增第六项「墨韵交锋」，沿用已有的选择、音量、静音、试听及持久化功能。原有五种风格和默认选项保持不变。

八个 `assets/audio/*.wav` 从源提交原样提取，逐文件 Git blob hash 与来源一致。新适配器沿用源 `sfx_manager.gd` 的直接读取 PCM 方式，无须导入缓存即可使用；不重新合成或归一化来源波形。播放使用现有的独立声道、节流和生命周期管理。

| 当前音效事件 | 源文件 |
|---|---|
| 点击、选择 | `ui_click.wav` |
| 普通出牌、连环、装备、锦囊 | `card_play.wav` |
| 火、雷 | `fire_thunder.wav` |
| 闪与无懈 | `dodge_nullify.wav` |
| 回复 | `heal_peach.wav` |
| 伤害 | `slash_hit.wav` |
| 胜利 | `victory_fanfare.wav` |
| 失败 | `defeat_ink.wav` |

源音效没有阵亡专用音，因此此风格保持该事件静音。8 个文件适配为 13 个事件键，复用同一个源片段，不混入其他风格波形。

## 验证

引擎为本机 Godot 4.7.2，始终显式指定目标工作树 `C:/Users/junxu/.codex/worktrees/2b68/sgs_Project` 的 `--path`。源分支和源工作树未执行写操作。

| 入口 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| `run_audio_style_tests.gd` | 9 | 432 | 通过 |
| `run_visual_refresh_tests.gd`，GPU 渲染 | 9 | 684 | 通过 |
| 合计 | 18 | 1116 | 全部通过 |

验证包含六种风格切换与缓存、8 个源文件的 PCM 头和完整波形一致性、源采样率、静音与试听取消、设置重载、五人／八人各阵营结算、12 次反复开局以及全部音频缓存释放。界面操作通过合成视口鼠标与键盘输入完成，保存并检查了 `audio_settings.png`。

资源导入成功；本目录三份引擎日志无脚本错误、引擎错误、警告或泄漏提示。测试结果见 `audio_results.md`、`render_results.md`。上述检查不代表操作系统鼠标实玩或人工试听验收。
