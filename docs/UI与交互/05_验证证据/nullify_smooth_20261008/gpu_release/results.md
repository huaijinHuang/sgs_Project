# 无懈窗口切换流畅度回归

- 依据：persistent controls across selection and real response transitions; no blank closing frame
- 执行命令：`run_nullify_smooth_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：4（通过 4，失败 0）
- 断言数：708（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| nullify_transition_smoothness | 5 seats persistent controls through selection and foreign responses | 342 | 通过 |
| nullify_transition_smoothness | 5 seats closure result appears in same UI frame | 12 | 通过 |
| nullify_transition_smoothness | 8 seats persistent controls through selection and foreign responses | 342 | 通过 |
| nullify_transition_smoothness | 8 seats closure result appears in same UI frame | 12 | 通过 |
