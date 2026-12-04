# 顺手牵羊选取琉璃白玉屐回归

- 依据：实际鼠标事件点击手牌、目标与宝物；有无净魂仙气及待选牌存读档
- 执行命令：`run_liuli_snatch_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：13（通过 13，失败 0）
- 断言数：301（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| liuli_snatch_actual_controls | 5 seats qi=0 crowded=false 1440x900 | 16 | 通过 |
| liuli_snatch_actual_controls | 5 seats qi=1 crowded=false 1440x900 | 33 | 通过 |
| liuli_snatch_actual_controls | 5 seats qi=0 crowded=true 1440x900 | 20 | 通过 |
| liuli_snatch_actual_controls | 8 seats qi=0 crowded=false 1440x900 | 19 | 通过 |
| liuli_snatch_actual_controls | 8 seats qi=1 crowded=false 1440x900 | 39 | 通过 |
| liuli_snatch_actual_controls | 8 seats qi=0 crowded=true 1440x900 | 23 | 通过 |
| liuli_snatch_actual_controls | 5 seats qi=0 crowded=false 1100x800 | 16 | 通过 |
| liuli_snatch_actual_controls | 5 seats qi=1 crowded=false 1100x800 | 33 | 通过 |
| liuli_snatch_actual_controls | 5 seats qi=0 crowded=true 1100x800 | 20 | 通过 |
| liuli_snatch_actual_controls | 8 seats qi=0 crowded=false 1100x800 | 19 | 通过 |
| liuli_snatch_actual_controls | 8 seats qi=1 crowded=false 1100x800 | 39 | 通过 |
| liuli_snatch_actual_controls | 8 seats qi=0 crowded=true 1100x800 | 23 | 通过 |
| liuli_snatch_actual_controls | release UI and audio before engine shutdown | 1 | 通过 |
