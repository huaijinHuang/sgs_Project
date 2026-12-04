# 晴纸：浅纸暖灰主题

2026-10-22，根据“墨石太暗，看着不舒服，换个风格”的反馈，当前主题改为晴纸。前一版墨石的截图和报告保留在相邻历史目录；本目录代表当前效果。

## 视觉变化

- 暖纸白面板、深墨文字、低饱和棕金强调，默认背景为淡色山水。
- 武将印章改为深色字，山水画层改为淡彩；阴影由 25% 黑色减为 12% 灰绿色，悬停提亮减弱。
- 主操作按钮使用棕色底和浅色字；普通按钮使用浅底深字，选中、禁用、悬停和焦点状态分别处理。
- 弹窗遮罩从黑色 65%/78% 改为低饱和灰色 32%/38%，避免打开设置或选牌时整屏骤暗。
- 自定义背景初始压暗为 12%，可在设置 → 背景中调节。已保存的用户明暗偏好继续生效，不强制覆盖。
- 五谷丰登已经领取的牌仍用深遮罩明确标记，其领取人文字单独保留浅色，避免随全局文字变深而失去对比。

## 验证

当前工作树：`C:/Users/junxu/.codex/worktrees/2b68/sgs_Project`，分支 `codex/project-development4`。

Godot 4.7.2 由 `tools/resolve_godot.ps1` 解析，运行时显式传入当前工作树 `--path`。本机 OpenGL Compatibility 实际渲染，viewport 合成鼠标/键盘输入；不是人工游玩验收。

| 检查 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| 色板可读性、6 类背景、5/8 人桌、保存恢复、背景设置输入和像素无偏色 | 6 | 239 | 通过 |
| 大厅、选将、武将库、音效设置和终局页面 | 9 | 684 | 通过 |
| 铁索状态、五谷丰登选牌/已领取、无懈与缩放 | 6 | 339 | 通过 |
| 合计 | 21 | 1262 | 全部通过 |

辅助 headless 检查另通过 5 例 / 209 项断言，不计入上述合计。

文字与实色面板、卡牌纸面、主按钮正常/悬停/按下状态的对比度检查均通过 4.5:1。此结果不代表所有装饰、禁用状态和动画的全应用无障碍认证。

已实际查看默认牌桌、粉紫背景、背景设置、选将、大厅、结算和已领取卡牌截图。GPU 日志仍有环境的 `Can't create shader cache folder ... user://` 提示；没有脚本解析/编译错误、无效调用或对象泄漏。渲染及截图完成。

`git diff --check` 通过。本轮未更改现有规则文件和 `project.godot`，前后 SHA-256 相同。未提交 Git。

## 预览

![大厅](lobby_1440x900.png)

![默认八人牌桌](table8_default.png)

![粉紫背景](table8_pink.png)

![选将](selection_1100x800.png)

![设置](settings8_1100x800.png)

![结算](result8_camp_lord_1440x900.png)

## 复现

从当前工作树运行，每次使用新的输出目录：

```powershell
$engine = & ./tools/resolve_godot.ps1
& $engine --path (Get-Location).Path --rendering-method gl_compatibility --log-file "$PWD/.local/paper-check.log" --script res://tools/headless/run_neutral_theme_tests.gd -- res://.local/paper-check capture
```

其他两个入口为 `tools/headless/run_visual_refresh_tests.gd` 和 `tools/headless/run_chain_harvest_ui_tests.gd`，同样支持末尾的 `capture` 参数。
