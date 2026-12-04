# UI-01 两项硬性布局定向复验

- 依据：B-UI v1.0 / C-UI v1.1 / D-UI v1.0
- 执行命令：`render_ui_layout_fix.gd`
- 结果：存在失败
- 套件数：1
- 用例数：14（通过 10，失败 4）
- 断言数：763（失败 6）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| UI-01 HF-01/HF-02 actual rendered geometry | table5_min_empty | 22 | **失败** |
| UI-01 HF-01/HF-02 actual rendered geometry | table5_min_one | 34 | **失败** |
| UI-01 HF-01/HF-02 actual rendered geometry | table5_1100x800_three | 58 | **失败** |
| UI-01 HF-01/HF-02 actual rendered geometry | table5_1200x800_three | 58 | **失败** |
| UI-01 HF-01/HF-02 actual rendered geometry | table5_1440x800_three | 58 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table5_1100x900_three | 58 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table5_1440x900_three | 58 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_min_empty | 25 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_min_one | 38 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_1100x800_three | 70 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_1200x800_three | 70 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_1440x800_three | 70 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_1100x900_three | 70 | 通过 |
| UI-01 HF-01/HF-02 actual rendered geometry | table8_1440x900_three | 70 | 通过 |

## 失败明细

- [UI-01 HF-01/HF-02 actual rendered geometry / table5_min_empty] public caption clear of seats and interactive regions
- [UI-01 HF-01/HF-02 actual rendered geometry / table5_min_one] public caption clear of seats and interactive regions
- [UI-01 HF-01/HF-02 actual rendered geometry / table5_1100x800_three] public caption clear of seats and interactive regions
- [UI-01 HF-01/HF-02 actual rendered geometry / table5_1100x800_three] public cards clear of seats and interactive regions
- [UI-01 HF-01/HF-02 actual rendered geometry / table5_1200x800_three] public caption clear of seats and interactive regions
- [UI-01 HF-01/HF-02 actual rendered geometry / table5_1200x800_three] public cards clear of seats and interactive regions
