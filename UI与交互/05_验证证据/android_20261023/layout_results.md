# Android layout foundation

- 依据：Actual Godot controls; geometry and state checks. Device input is verified separately with ADB.
- 执行命令：`run_mobile_layout_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：12（通过 12，失败 0）
- 断言数：187（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| Android profile and desktop layout | mobile=false (1440, 900) 5 seats | 17 | 通过 |
| Android profile and desktop layout | mobile=false (1440, 900) 8 seats | 20 | 通过 |
| Android profile and desktop layout | mobile=false (1100, 800) 5 seats | 17 | 通过 |
| Android profile and desktop layout | mobile=false (1100, 800) 8 seats | 20 | 通过 |
| Android profile and desktop layout | audio and model cleanup | 1 | 通过 |
| Android profile and desktop layout | mobile=true (1280, 720) 5 seats | 17 | 通过 |
| Android profile and desktop layout | mobile=true (1280, 720) 8 seats | 20 | 通过 |
| Android profile and desktop layout | mobile=true (1200, 540) 5 seats | 17 | 通过 |
| Android profile and desktop layout | mobile=true (1200, 540) 8 seats | 20 | 通过 |
| Android profile and desktop layout | mobile=true (1200, 900) 5 seats | 17 | 通过 |
| Android profile and desktop layout | mobile=true (1200, 900) 8 seats | 20 | 通过 |
| Android profile and desktop layout | audio and model cleanup | 1 | 通过 |
