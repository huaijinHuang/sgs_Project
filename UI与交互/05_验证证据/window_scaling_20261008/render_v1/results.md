# 窗口与全屏等比例缩放自验

- 依据：production canvas stretch, five/eight seats, physical mouse, drag, fullscreen restoration and rules preservation
- 执行命令：`run_window_scaling_ui_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：5（通过 1，失败 4）
- 断言数：452（失败 42）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| window_scaling_physical_mouse | default window, production stretch, lobby and settings | 7 | 通过 |
| window_scaling_physical_mouse | 5 seats scaled interaction at 1440x900 | 41 | **失败** |
| window_scaling_physical_mouse | 5 seats real fullscreen, settings toggle and restore | 44 | **失败** |
| window_scaling_physical_mouse | 8 seats scaled interaction at 1440x900 | 44 | **失败** |
| window_scaling_physical_mouse | 8 seats real fullscreen, settings toggle and restore | 48 | **失败** |

## 失败明细

- [window_scaling_physical_mouse / 5 seats scaled interaction at 1440x900] scaled use click submits exactly selected response（期望 zone:discard_pile，实际 zone:hand:1）
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] fullscreen fold works at scaled position
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] mouse control enabled
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] fullscreen hand click works（期望 [119]，实际 []）
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] settings exits fullscreen（期望 0，实际 4）
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] previous window dimensions restored（期望 (1440, 900)，实际 (2560, 1600)）
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] previous window position restored（期望 (416, 224)，实际 (0, 0)）
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] mouse control exists
- [window_scaling_physical_mouse / 5 seats real fullscreen, settings toggle and restore] selected response submits after fullscreen exit（期望 zone:discard_pile，实际 zone:hand:1）
- [window_scaling_physical_mouse / 8 seats scaled interaction at 1440x900] scaled use click submits exactly selected response（期望 zone:discard_pile，实际 zone:hand:1）
- [window_scaling_physical_mouse / 8 seats real fullscreen, settings toggle and restore] F11 enters real fullscreen（期望 4，实际 0）
- [window_scaling_physical_mouse / 8 seats real fullscreen, settings toggle and restore] key repeat does not toggle fullscreen（期望 4，实际 0）
- [window_scaling_physical_mouse / 8 seats real fullscreen, settings toggle and restore] settings button reflects fullscreen mode（期望 退出全屏（F11），实际 全屏显示（F11））
- [window_scaling_physical_mouse / 8 seats real fullscreen, settings toggle and restore] settings exits fullscreen（期望 0，实际 4）
- [window_scaling_physical_mouse / 8 seats real fullscreen, settings toggle and restore] previous window dimensions restored（期望 (1440, 900)，实际 (2560, 1600)）
- [window_scaling_physical_mouse / 8 seats real fullscreen, settings toggle and restore] selected response submits after fullscreen exit（期望 zone:discard_pile，实际 zone:hand:1）
