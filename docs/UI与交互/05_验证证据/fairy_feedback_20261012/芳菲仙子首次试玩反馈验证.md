# 芳菲仙子首次试玩反馈验证

日期：2026-10-12。Godot 4.7.2 stable，b820 工作区。

| 验证 | 报告 | 结果 |
|---|---|---|
| 原创武将规则 | [rules_results.md](rules_results.md) | 20 用例／314 断言通过 |
| 本次 GPU 控件 | [results.md](results.md) | 7 用例／164 断言通过 |
| 原武将录与技能 UI | [initial_ui_results.md](initial_ui_results.md) | 3 用例／52 断言通过 |
| F1～F4-B | [f4b_results.md](f4b_results.md) | 291 用例／6932 断言通过 |
| 既有界面整局 | [ui_regression_results.md](ui_regression_results.md) | 4 用例／5118 断言通过 |

GPU 测试通过物理鼠标事件点击实际控件，使用明确的规则状态夹具覆盖芳华四个分支以及大量手牌弃牌；选择与结算均提交到实际内核，并检查文件保存／读取。未复现用户报告的偶发弃牌卡住，因此这些结果只证明所列交互场景通过。

截图：

- [一种花色](fanghua_1_suits_reveal.png)、[两种花色](fanghua_2_suits_reveal.png)、[三种花色](fanghua_3_suits_reveal.png)、[四种花色](fanghua_4_suits_reveal.png)
- [弃牌选中 1440×900](discard_selected_1440x900.png)、[1100×800](discard_selected_1100x800.png)
- [五人开局](fairy_opening_5.png)、[八人开局](fairy_opening_8.png)

日志：`rules_engine.log`／`rules_stdout.log`、`engine.log`／`stdout.log`／`stderr.log`、`initial_ui_engine.log`／`initial_ui_stdout.log`、`f4b_engine.log`／`f4b_stdout.log`、`ui_regression_engine.log`／`ui_regression_stdout.log`。复制留存通过的最终运行日志，均检查无 `SCRIPT ERROR`。

复现规则与界面（PowerShell，本工作区）：

```powershell
$engine = & ./tools/resolve_godot.ps1
& $engine --headless --path $PWD --log-file (Join-Path $PWD '.local/fairy_followup_rules_engine.log') --script res://tools/headless/run_fairy_tests.gd -- res://.local/FairyFollowup/Rules
& $engine --headless --path $PWD --log-file (Join-Path $PWD '.local/fairy_followup_ui_engine.log') --script res://tools/headless/run_fairy_followup_ui_tests.gd -- res://.local/FairyFollowup/UI
```

GPU 截图用同一界面入口去掉 `--headless`、增加 `--rendering-method gl_compatibility` 和末尾 `capture` 参数；APPDATA 暂时指向工作区可写缓存目录，方法同首次实装证据索引。图像来自实际渲染，不代表独立审查或完整自然试玩验收。
