# F6 uniform-visible:1 managed RNG and real file four paths

- 依据：A v1.10 / B v1.3.8
- 执行命令：`run_f6_random_tests.gd`
- 结果：存在失败
- 套件数：1
- 用例数：7（通过 6，失败 1）
- 断言数：90（失败 2）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f6_uniform_ai | exact uniform actions and stable visible candidates, no identity heuristic | 7 | 通过 |
| test_f6_uniform_ai | exact subset uniformity and independent pass/count branches | 8 | 通过 |
| test_f6_uniform_ai | options confirmations judgment ranges and vision cost | 18 | 通过 |
| test_f6_uniform_ai | reject invisible unknown empty ranges bad tickets and versions | 7 | 通过 |
| test_f6_uniform_ai | 32 fixed seed frequency evidence for candidate lengths 2 3 7 | 13 | 通过 |
| test_f6_uniform_ai | 5 seats uniform repeat real pending save continuation replay and tamper | 7 | **失败** |
| test_f6_uniform_ai | 8 seats uniform repeat real pending save continuation replay and tamper | 30 | 通过 |

## 失败明细

- [test_f6_uniform_ai / 5 seats uniform repeat real pending save continuation replay and tamper] complete game { "ok": false, "error": "RULE_REJECTED", "message": "选项不在合法候选内：pass" }
- [test_f6_uniform_ai / 5 seats uniform repeat real pending save continuation replay and tamper] no illegal input（期望 []，实际 [{ "seat_id": 4, "error": "RULE_REJECTED", "message": "选项不在合法候选内：pass" }]）
