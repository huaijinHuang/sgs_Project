# 无懈窗口拖拽交互回归

- 依据：real mouse capture, folded/expanded position, response draft, edges, resize, history, focus, insertion and load
- 执行命令：`run_nullify_drag_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：10（通过 10，失败 0）
- 断言数：541（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| nullify_drag_mouse_and_lifecycle | 5 seats title drag at 1440x900 through selection and counters | 66 | 通过 |
| nullify_drag_mouse_and_lifecycle | 5 seats title drag at 1100x800 through selection and counters | 66 | 通过 |
| nullify_drag_mouse_and_lifecycle | 5 seats screen edges, expand, resize, right button and focus | 45 | 通过 |
| nullify_drag_mouse_and_lifecycle | 5 seats drag retains history, modal cancels, load and lobby reset | 52 | 通过 |
| nullify_drag_mouse_and_lifecycle | 5 seats moved outer window retains location through insertion and closing result | 34 | 通过 |
| nullify_drag_mouse_and_lifecycle | 8 seats title drag at 1440x900 through selection and counters | 72 | 通过 |
| nullify_drag_mouse_and_lifecycle | 8 seats title drag at 1100x800 through selection and counters | 72 | 通过 |
| nullify_drag_mouse_and_lifecycle | 8 seats screen edges, expand, resize, right button and focus | 45 | 通过 |
| nullify_drag_mouse_and_lifecycle | 8 seats drag retains history, modal cancels, load and lobby reset | 52 | 通过 |
| nullify_drag_mouse_and_lifecycle | 8 seats moved outer window retains location through insertion and closing result | 37 | 通过 |
