# 窗口与全屏等比例缩放自验

- 依据：production canvas stretch, five/eight seats, physical mouse, drag, fullscreen restoration and rules preservation
- 执行命令：`run_window_scaling_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：16（通过 16，失败 0）
- 断言数：632（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| window_scaling_physical_mouse | default window, production stretch, lobby and settings | 7 | 通过 |
| window_scaling_physical_mouse | 5 seats lobby to hero selection to scaled table | 12 | 通过 |
| window_scaling_physical_mouse | 5 seats scaled interaction at 1100x800 | 46 | 通过 |
| window_scaling_physical_mouse | 5 seats scaled interaction at 1440x900 | 46 | 通过 |
| window_scaling_physical_mouse | 5 seats scaled interaction at 1728x1080 | 46 | 通过 |
| window_scaling_physical_mouse | 5 seats scaled interaction at 1920x1080 | 46 | 通过 |
| window_scaling_physical_mouse | 5 seats scaled interaction at 2560x1440 | 46 | 通过 |
| window_scaling_physical_mouse | 5 seats real fullscreen, settings toggle and restore | 50 | 通过 |
| window_scaling_physical_mouse | 8 seats lobby to hero selection to scaled table | 12 | 通过 |
| window_scaling_physical_mouse | 8 seats scaled interaction at 1100x800 | 52 | 通过 |
| window_scaling_physical_mouse | 8 seats scaled interaction at 1440x900 | 52 | 通过 |
| window_scaling_physical_mouse | 8 seats scaled interaction at 1728x1080 | 52 | 通过 |
| window_scaling_physical_mouse | 8 seats scaled interaction at 1920x1080 | 52 | 通过 |
| window_scaling_physical_mouse | 8 seats scaled interaction at 2560x1440 | 52 | 通过 |
| window_scaling_physical_mouse | 8 seats real fullscreen, settings toggle and restore | 56 | 通过 |
| window_scaling_physical_mouse | maximized window remains maximized after fullscreen | 5 | 通过 |
