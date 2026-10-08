# 多人无懈、插入结算与判定条件 UI 回归

- 依据：actual mouse, public scope history, exact outcomes and all lightning suit/rank combinations
- 执行命令：`run_nullify_chain_ui_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：158（通过 136，失败 22）
- 断言数：4861（失败 70）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| nullify_chain_conditions_and_insertions | 5 seats 1 foreign layers, human use=false | 43 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 1 foreign layers, human use=true | 66 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 2 foreign layers, human use=false | 67 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 2 foreign layers, human use=true | 91 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 3 foreign layers, human use=false | 91 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 3 foreign layers, human use=true | 116 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 4 foreign layers, human use=false | 173 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats 4 foreign layers, human use=true | 141 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats inserted trick owns independent nullify chain and restores outer response | 78 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats dying insertion shows paused trick and reasks exact response | 13 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats AOE cancels only current target, then resets next target | 36 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats all 7 nullifies remain readable and scrollable | 33 | **失败** |
| nullify_chain_conditions_and_insertions | 5 seats judgment 17 / suit 0 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 17 / suit 1 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 17 / suit 2 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 17 / suit 3 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 31 / suit 0 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 31 / suit 1 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 31 / suit 2 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 31 / suit 3 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 1 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 2 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 3 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 4 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 5 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 6 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 8 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 9 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 10 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 11 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 12 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 0 rank 13 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 1 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 2 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 3 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 4 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 5 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 6 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 8 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 9 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 10 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 11 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 12 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 1 rank 13 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 1 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 2 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 3 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 4 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 5 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 6 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 8 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 9 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 10 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 11 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 12 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 2 rank 13 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 1 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 2 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 3 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 4 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 5 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 6 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 7 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 8 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 9 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 10 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 11 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 12 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats judgment 1 / suit 3 rank 13 | 19 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 17 choice heart 7 | 21 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 17 choice spade 7 | 21 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 31 choice club 7 | 21 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 1 choice spade 2 | 23 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 1 choice spade 9 | 23 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 1 choice spade 10 | 23 | 通过 |
| nullify_chain_conditions_and_insertions | 5 seats treasure judgment 1 choice heart 7 | 23 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats 1 foreign layers, human use=false | 46 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 1 foreign layers, human use=true | 69 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 2 foreign layers, human use=false | 70 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 2 foreign layers, human use=true | 94 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 3 foreign layers, human use=false | 94 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 3 foreign layers, human use=true | 119 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 4 foreign layers, human use=false | 176 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats 4 foreign layers, human use=true | 144 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats inserted trick owns independent nullify chain and restores outer response | 84 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats dying insertion shows paused trick and reasks exact response | 13 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats AOE cancels only current target, then resets next target | 36 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats all 7 nullifies remain readable and scrollable | 33 | **失败** |
| nullify_chain_conditions_and_insertions | 8 seats judgment 17 / suit 0 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 17 / suit 1 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 17 / suit 2 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 17 / suit 3 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 31 / suit 0 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 31 / suit 1 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 31 / suit 2 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 31 / suit 3 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 1 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 2 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 3 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 4 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 5 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 6 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 8 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 9 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 10 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 11 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 12 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 0 rank 13 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 1 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 2 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 3 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 4 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 5 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 6 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 8 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 9 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 10 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 11 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 12 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 1 rank 13 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 1 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 2 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 3 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 4 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 5 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 6 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 8 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 9 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 10 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 11 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 12 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 2 rank 13 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 1 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 2 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 3 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 4 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 5 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 6 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 7 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 8 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 9 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 10 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 11 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 12 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats judgment 1 / suit 3 rank 13 | 22 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 17 choice heart 7 | 24 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 17 choice spade 7 | 24 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 31 choice club 7 | 24 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 1 choice spade 2 | 26 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 1 choice spade 9 | 26 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 1 choice spade 10 | 26 | 通过 |
| nullify_chain_conditions_and_insertions | 8 seats treasure judgment 1 choice heart 7 | 26 | 通过 |

## 失败明细

- [nullify_chain_conditions_and_insertions / 5 seats 1 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 1 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 2 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 2 foreign layers, human use=false] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 2 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 2 foreign layers, human use=true] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 3 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 3 foreign layers, human use=false] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 3 foreign layers, human use=false] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 3 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 3 foreign layers, human use=true] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 3 foreign layers, human use=true] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=false] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=false] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=false] one row for each physical card（期望 4，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=true] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=true] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats 4 foreign layers, human use=true] one row for each physical card（期望 4，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] current response card owner（期望 2，实际 1）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] original trick retained（期望 17，实际 60）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] current affected target retained（期望 1，实际 3）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] full owner name in responding prompt
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] owner printed on responding card（期望 5号 测试席位2，实际 1号 测试席位1）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] exact outer scope restored（期望 2，实际 4）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] insertion completed（期望 0，实际 1）
- [nullify_chain_conditions_and_insertions / 5 seats inserted trick owns independent nullify chain and restores outer response] insertion final result exists
- [nullify_chain_conditions_and_insertions / 5 seats dying insertion shows paused trick and reasks exact response] rescue owns the current request（期望 RESPOND_DYING，实际 CHOOSE_CARDS）
- [nullify_chain_conditions_and_insertions / 5 seats all 7 nullifies remain readable and scrollable] all uses retained（期望 7，实际 0）
- [nullify_chain_conditions_and_insertions / 5 seats all 7 nullifies remain readable and scrollable] long history scrolls instead of clipping
- [nullify_chain_conditions_and_insertions / 5 seats all 7 nullifies remain readable and scrollable] latest layer visible by default
- [nullify_chain_conditions_and_insertions / 8 seats 1 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 1 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 2 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 2 foreign layers, human use=false] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 2 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 2 foreign layers, human use=true] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 3 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 3 foreign layers, human use=false] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 3 foreign layers, human use=false] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 3 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 3 foreign layers, human use=true] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 3 foreign layers, human use=true] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=false] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=false] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=false] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=false] one row for each physical card（期望 4，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=true] one row for each physical card（期望 1，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=true] one row for each physical card（期望 2，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=true] one row for each physical card（期望 3，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats 4 foreign layers, human use=true] one row for each physical card（期望 4，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] current response card owner（期望 2，实际 1）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] original trick retained（期望 17，实际 60）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] current affected target retained（期望 1，实际 3）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] full owner name in responding prompt
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] owner printed on responding card（期望 8号 测试席位2，实际 1号 测试席位1）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] exact outer scope restored（期望 2，实际 4）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] insertion completed（期望 0，实际 1）
- [nullify_chain_conditions_and_insertions / 8 seats inserted trick owns independent nullify chain and restores outer response] insertion final result exists
- [nullify_chain_conditions_and_insertions / 8 seats dying insertion shows paused trick and reasks exact response] rescue owns the current request（期望 RESPOND_DYING，实际 CHOOSE_CARDS）
- [nullify_chain_conditions_and_insertions / 8 seats all 7 nullifies remain readable and scrollable] all uses retained（期望 7，实际 0）
- [nullify_chain_conditions_and_insertions / 8 seats all 7 nullifies remain readable and scrollable] long history scrolls instead of clipping
- [nullify_chain_conditions_and_insertions / 8 seats all 7 nullifies remain readable and scrollable] latest layer visible by default
