# UI-01 真实控件与整局自验

- 依据：A-UI / B-UI / C-UI / D-UI v1.0
- 执行命令：`run_ui_interaction_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：4（通过 2，失败 2）
- 断言数：1573（失败 5）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| UI-01 actual signals, secrecy, timing and complete games | pool sampling and public counter recycle semantics | 10 | 通过 |
| UI-01 actual signals, secrecy, timing and complete games | 5 seats lobby, selection, actual controls, full game | 1477 | **失败** |
| UI-01 actual signals, secrecy, timing and complete games | 8 seats lobby, selection, actual controls, full game | 80 | **失败** |
| UI-01 actual signals, secrecy, timing and complete games | AI nonblocking wait and changing current speed | 6 | 通过 |

## 失败明细

- [UI-01 actual signals, secrecy, timing and complete games / 5 seats lobby, selection, actual controls, full game] hand-above command signal: 确认选择 / boqing_jiandun / { "kind": "CHOOSE_CARDS", "card_ids": [13, 26] }
- [UI-01 actual signals, secrecy, timing and complete games / 5 seats lobby, selection, actual controls, full game] complete real GUI game with card effects
- [UI-01 actual signals, secrecy, timing and complete games / 8 seats lobby, selection, actual controls, full game] hand-above command signal: 确认选择 / qinbaisheng_hunya / { "kind": "CHOOSE_CARDS", "card_ids": [38] }
- [UI-01 actual signals, secrecy, timing and complete games / 8 seats lobby, selection, actual controls, full game] complete real GUI game with card effects
- [UI-01 actual signals, secrecy, timing and complete games / 8 seats lobby, selection, actual controls, full game] last three persist（期望 3，实际 0）
