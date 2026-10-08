# 判定与无懈真实鼠标交互回归

- 依据：yes/no, exact hand cost, nested counter, public judgment and load
- 执行命令：`run_judgment_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：20（通过 20，失败 0）
- 断言数：688（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| judgment_nullify_mouse | 5 seats delayed nullify / counter=false | 73 | 通过 |
| judgment_nullify_mouse | 5 seats delayed nullify / counter=true | 84 | 通过 |
| judgment_nullify_mouse | 5 seats no response card, no and autoplay | 18 | 通过 |
| judgment_nullify_mouse | 5 seats judgment result card 17 | 23 | 通过 |
| judgment_nullify_mouse | 5 seats judgment result card 31 | 23 | 通过 |
| judgment_nullify_mouse | 5 seats judgment result card 1 | 23 | 通过 |
| judgment_nullify_mouse | 5 seats live treasure judgment and load | 20 | 通过 |
| judgment_nullify_mouse | 5 seats ordinary trick uses same response picker | 18 | 通过 |
| judgment_nullify_mouse | 5 seats successive judgments keep result readable before next window | 27 | 通过 |
| judgment_nullify_mouse | 5 seats exhausted deck has honest no-result display | 17 | 通过 |
| judgment_nullify_mouse | 8 seats delayed nullify / counter=false | 76 | 通过 |
| judgment_nullify_mouse | 8 seats delayed nullify / counter=true | 90 | 通过 |
| judgment_nullify_mouse | 8 seats no response card, no and autoplay | 21 | 通过 |
| judgment_nullify_mouse | 8 seats judgment result card 17 | 26 | 通过 |
| judgment_nullify_mouse | 8 seats judgment result card 31 | 26 | 通过 |
| judgment_nullify_mouse | 8 seats judgment result card 1 | 26 | 通过 |
| judgment_nullify_mouse | 8 seats live treasure judgment and load | 23 | 通过 |
| judgment_nullify_mouse | 8 seats ordinary trick uses same response picker | 21 | 通过 |
| judgment_nullify_mouse | 8 seats successive judgments keep result readable before next window | 33 | 通过 |
| judgment_nullify_mouse | 8 seats exhausted deck has honest no-result display | 20 | 通过 |
