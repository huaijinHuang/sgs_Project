# UI-01 真实控件与整局自验

- 依据：A-UI / B-UI / C-UI / D-UI v1.0
- 执行命令：`run_ui_interaction_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：4（通过 4，失败 0）
- 断言数：6892（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| UI-01 actual signals, secrecy, timing and complete games | pool sampling and public counter recycle semantics | 10 | 通过 |
| UI-01 actual signals, secrecy, timing and complete games | 5 seats lobby, selection, actual controls, full game | 4144 | 通过 |
| UI-01 actual signals, secrecy, timing and complete games | 8 seats lobby, selection, actual controls, full game | 2732 | 通过 |
| UI-01 actual signals, secrecy, timing and complete games | AI nonblocking wait and changing current speed | 6 | 通过 |
