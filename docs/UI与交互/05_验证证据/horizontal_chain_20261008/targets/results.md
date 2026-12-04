# 铁索连环一至两目标实际鼠标回归

- 依据：UI target selection
- 执行命令：`run_chain_target_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：4（通过 4，失败 0）
- 断言数：3504（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| chain_target_mouse_controls | 5 seats, human lord=true: every single/pair through mouse input | 536 | 通过 |
| chain_target_mouse_controls | 5 seats, human lord=false: every single/pair through mouse input | 538 | 通过 |
| chain_target_mouse_controls | 8 seats, human lord=true: every single/pair through mouse input | 1214 | 通过 |
| chain_target_mouse_controls | 8 seats, human lord=false: every single/pair through mouse input | 1216 | 通过 |
