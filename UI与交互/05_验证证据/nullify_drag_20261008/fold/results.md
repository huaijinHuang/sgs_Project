# 无懈窗口收起与展开交互回归

- 依据：real mouse, response draft, handoff, counter, scroll, resize and lifecycle
- 执行命令：`run_nullify_fold_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：8（通过 8，失败 0）
- 断言数：1159（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| nullify_fold_mouse_and_lifecycle | 5 seats fold/select/counter at 1440x900 | 200 | 通过 |
| nullify_fold_mouse_and_lifecycle | 5 seats fold/select/counter at 1100x800 | 200 | 通过 |
| nullify_fold_mouse_and_lifecycle | 5 seats fold preserves long history and survives resize | 90 | 通过 |
| nullify_fold_mouse_and_lifecycle | 5 seats compact result, ordinary judgment, load and lobby | 82 | 通过 |
| nullify_fold_mouse_and_lifecycle | 8 seats fold/select/counter at 1440x900 | 206 | 通过 |
| nullify_fold_mouse_and_lifecycle | 8 seats fold/select/counter at 1100x800 | 206 | 通过 |
| nullify_fold_mouse_and_lifecycle | 8 seats fold preserves long history and survives resize | 90 | 通过 |
| nullify_fold_mouse_and_lifecycle | 8 seats compact result, ordinary judgment, load and lobby | 85 | 通过 |
