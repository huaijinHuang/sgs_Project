# UI-01 真实控件与整局自验

- 依据：A-UI / B-UI / C-UI / D-UI v1.0
- 执行命令：`run_ui_interaction_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：4（通过 1，失败 3）
- 断言数：11403（失败 4）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| UI-01 actual signals, secrecy, timing and complete games | pool sampling and public counter recycle semantics | 9 | **失败** |
| UI-01 actual signals, secrecy, timing and complete games | 5 seats lobby, selection, actual controls, full game | 9102 | **失败** |
| UI-01 actual signals, secrecy, timing and complete games | 8 seats lobby, selection, actual controls, full game | 2286 | 通过 |
| UI-01 actual signals, secrecy, timing and complete games | AI nonblocking wait and changing current speed | 6 | **失败** |

## 失败明细

- [UI-01 actual signals, secrecy, timing and complete games / pool sampling and public counter recycle semantics] main deck static suits（期望 [42, 36, 46, 36]，实际 [40, 40, 40, 40]）
- [UI-01 actual signals, secrecy, timing and complete games / 5 seats lobby, selection, actual controls, full game] own played card leaves hand
- [UI-01 actual signals, secrecy, timing and complete games / 5 seats lobby, selection, actual controls, full game] own played card leaves hand
- [UI-01 actual signals, secrecy, timing and complete games / AI nonblocking wait and changing current speed] one AI input only after delay（期望 1，实际 0）
