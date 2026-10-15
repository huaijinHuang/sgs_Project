# 芳菲仙子初版验证证据

日期：2026-10-12。工作区：b820，分支：`codex/project-development`。Godot 4.7.2 stable；GPU：OpenGL Compatibility / NVIDIA GeForce RTX 5060 Laptop GPU。

## 报告与日志

| 范围 | 报告 | 日志 |
|---|---|---|
| 原创武将规则 | [19 用例／224 断言](fairy_rules_results.md) | [标准输出](rules_stdout.log)、[引擎日志](rules_engine.log) |
| 武将录与技能界面 | [3 用例／63 断言](results.md) | [标准输出](stdout.log)、[错误输出](stderr.log)、[引擎日志](engine.log) |
| F1～F4-B | [291 用例／6932 断言](f4b_results.md) | [标准输出](f4b_stdout.log)、[引擎日志](f4b_engine.log) |
| F6 AI | [19 用例／81 断言](f6_results.md) | [标准输出](f6_stdout.log)、[引擎日志](f6_engine.log) |
| 既有界面整局回归 | [4 用例／5103 断言](ui_regression_results.md) | [标准输出](ui_regression_stdout.log)、[引擎日志](ui_regression_engine.log) |

所有上述报告通过，日志无 `SCRIPT ERROR`。规则日志包含五人／八人含首位原创武将的完整 AI 对局终局记录。既有界面回归保持原十二测试角色采样，防止新增内容改变旧测试的随机输入。

## 图像

12 张 PNG 来自真实 Godot GPU 视口。目录与详情记录两种窗口尺寸，五人／八人记录选将后的实际开局。技能选择截图使用规则状态夹具后点击实际控件。

- [武将录 1440×900](library_1440x900.png)、[1100×800](library_1100x800.png)
- [技能详情 1440×900](skills_1440x900.png)、[1100×800](skills_1100x800.png)
- [技能详情滚动到底 1440×900](skills_bottom_1440x900.png)、[1100×800](skills_bottom_1100x800.png)
- [专属牌详情 1440×900](exclusive_cards_1440x900.png)、[1100×800](exclusive_cards_1100x800.png)
- [五人开局](fairy_opening_5.png)、[八人开局](fairy_opening_8.png)
- [芳华私有顶牌选择](fanghua_private_pick.png)、[仙灵操作按钮](xianling_action.png)

## 复现

在本工作区 PowerShell 执行。日志必须使用本机绝对路径；报告参数使用项目资源路径。GPU 截图运行会写入此证据目录。既有界面回归入口要求新的输出目录，下面的 `UIRegressionRecheck` 如已存在报告，需更换为另一个尚未使用的目录。

```powershell
$engine = & ./tools/resolve_godot.ps1
& $engine --headless --path $PWD --log-file (Join-Path $PWD '.local/FairyHero/engine.log') --script res://tools/headless/run_fairy_tests.gd -- res://.local/FairyHero
& $engine --headless --path $PWD --log-file (Join-Path $PWD '.local/FairyHero/f4b_engine.log') --script res://tools/headless/run_f4b_tests.gd -- res://.local/FairyHero/f4b_results.md
& $engine --headless --path $PWD --log-file (Join-Path $PWD '.local/FairyHero/f6_engine.log') --script res://tools/headless/run_f6_unit_tests.gd -- res://.local/FairyHero/f6_results.md
& $engine --headless --path $PWD --log-file (Join-Path $PWD '.local/FairyHero/ui_regression_engine.log') --script res://tools/headless/run_ui_interaction_tests.gd -- res://.local/FairyHero/UIRegressionRecheck
```

GPU 截图复现需将本次进程 APPDATA 指向可写的本工作区目录，以保存着色器缓存；结束后恢复环境变量：

```powershell
$savedAppData = $env:APPDATA
$taskAppData = Join-Path $PWD '.local/FairyHero/appdata'
New-Item -ItemType Directory -Path $taskAppData -Force | Out-Null
try {
    $env:APPDATA = $taskAppData
    & $engine --path $PWD --rendering-method gl_compatibility --log-file (Join-Path $PWD 'UI与交互/05_验证证据/first_hero_20261012/engine.log') --script res://tools/headless/run_fairy_ui_tests.gd -- res://UI与交互/05_验证证据/first_hero_20261012 capture
} finally {
    $env:APPDATA = $savedAppData
}
```

这是实施自验档案；尚未登记独立审查与需求方最终体验验收。截图中的将徽沿用项目已有视觉，未包含新人物立绘。
