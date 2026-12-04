# 晴纸主题与自定义背景验证

- 依据：Godot viewport input; synthetic color fixtures; no manual mouse acceptance
- 执行命令：`run_neutral_theme_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：6（通过 6，失败 0）
- 断言数：239（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| neutral_theme_custom_backgrounds | text contrast across surfaces and control states | 62 | 通过 |
| neutral_theme_custom_backgrounds | appearance persistence legacy defaults and invalid data | 13 | 通过 |
| neutral_theme_custom_backgrounds | 5 seats backgrounds controls and state preservation | 77 | 通过 |
| neutral_theme_custom_backgrounds | 8 seats backgrounds controls and state preservation | 80 | 通过 |
| neutral_theme_custom_backgrounds | rendered custom-image overlay has no color cast | 6 | 通过 |
| neutral_theme_custom_backgrounds | clean shutdown | 1 | 通过 |
