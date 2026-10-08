# 判定与无懈真实鼠标交互回归

- 依据：yes/no, exact hand cost, nested counter, public judgment and load
- 执行命令：`run_judgment_ui_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：14（通过 12，失败 2）
- 断言数：454（失败 10）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| judgment_nullify_mouse | 5 seats delayed nullify / counter=false | 73 | **失败** |
| judgment_nullify_mouse | 5 seats no response card, no and autoplay | 18 | 通过 |
| judgment_nullify_mouse | 5 seats judgment result card 17 | 23 | 通过 |
| judgment_nullify_mouse | 5 seats judgment result card 31 | 23 | 通过 |
| judgment_nullify_mouse | 5 seats judgment result card 1 | 23 | 通过 |
| judgment_nullify_mouse | 5 seats live treasure judgment and load | 20 | 通过 |
| judgment_nullify_mouse | 5 seats ordinary trick uses same response picker | 18 | 通过 |
| judgment_nullify_mouse | 8 seats delayed nullify / counter=false | 76 | **失败** |
| judgment_nullify_mouse | 8 seats no response card, no and autoplay | 21 | 通过 |
| judgment_nullify_mouse | 8 seats judgment result card 17 | 26 | 通过 |
| judgment_nullify_mouse | 8 seats judgment result card 31 | 26 | 通过 |
| judgment_nullify_mouse | 8 seats judgment result card 1 | 26 | 通过 |
| judgment_nullify_mouse | 8 seats live treasure judgment and load | 23 | 通过 |
| judgment_nullify_mouse | 8 seats ordinary trick uses same response picker | 21 | 通过 |

## 失败明细

- [judgment_nullify_mouse / 5 seats delayed nullify / counter=false] selected hand cost used
- [judgment_nullify_mouse / 5 seats delayed nullify / counter=false] used nullify discarded after chain closes（期望 zone:discard_pile，实际 zone:processing）
- [judgment_nullify_mouse / 8 seats delayed nullify / counter=false] selected hand cost used
- [judgment_nullify_mouse / 8 seats delayed nullify / counter=false] used nullify discarded after chain closes（期望 zone:discard_pile，实际 zone:processing）
