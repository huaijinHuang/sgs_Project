# F6 random pilot and validation real file trace recheck

- 依据：B v1.3.8 / f6-random-record-1 / uniform-visible:1
- 执行命令：`run_f6_random_trace_recheck.gd`
- 结果：存在失败
- 套件数：1
- 用例数：40（通过 0，失败 40）
- 断言数：160（失败 40）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f6_random_experiment_traces | pilot 5:670000:hard | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 5:670000:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 5:670001:hard | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 5:670001:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 8:970000:hard | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 8:970000:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 8:970001:hard | 4 | **失败** |
| test_f6_random_experiment_traces | pilot 8:970001:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671000:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671000:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671001:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671001:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671002:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671002:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671003:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671003:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671004:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671004:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671005:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671005:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671006:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671006:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671007:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 5:671007:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971000:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971000:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971001:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971001:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971002:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971002:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971003:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971003:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971004:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971004:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971005:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971005:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971006:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971006:uniform | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971007:hard | 4 | **失败** |
| test_f6_random_experiment_traces | validation 8:971007:uniform | 4 | **失败** |

## 失败明细

- [test_f6_random_experiment_traces / pilot 5:670000:hard] RNG state/count match（期望 { "calls": 692.0, "seed": 670000.0, "state": 9194704078146353152.0 }，实际 { "seed": 670000, "state": 9194704078146353095, "calls": 692 }）
- [test_f6_random_experiment_traces / pilot 5:670000:uniform] RNG state/count match（期望 { "calls": 357.0, "seed": 670000.0, "state": 9003935899496286208.0 }，实际 { "seed": 670000, "state": 9003935899496286655, "calls": 357 }）
- [test_f6_random_experiment_traces / pilot 5:670001:hard] RNG state/count match（期望 { "calls": 590.0, "seed": 670001.0, "state": -7195784028175212544.0 }，实际 { "seed": 670001, "state": -7195784028175212178, "calls": 590 }）
- [test_f6_random_experiment_traces / pilot 5:670001:uniform] RNG state/count match（期望 { "calls": 594.0, "seed": 670001.0, "state": -3696581590842251264.0 }，实际 { "seed": 670001, "state": -3696581590842251663, "calls": 594 }）
- [test_f6_random_experiment_traces / pilot 8:970000:hard] RNG state/count match（期望 { "calls": 1288.0, "seed": 970000.0, "state": -4111944400666173440.0 }，实际 { "seed": 970000, "state": -4111944400666173319, "calls": 1288 }）
- [test_f6_random_experiment_traces / pilot 8:970000:uniform] RNG state/count match（期望 { "calls": 1348.0, "seed": 970000.0, "state": -711425451497465344.0 }，实际 { "seed": 970000, "state": -711425451497465297, "calls": 1348 }）
- [test_f6_random_experiment_traces / pilot 8:970001:hard] RNG state/count match（期望 { "calls": 703.0, "seed": 970001.0, "state": -1887282373801258496.0 }，实际 { "seed": 970001, "state": -1887282373801258565, "calls": 703 }）
- [test_f6_random_experiment_traces / pilot 8:970001:uniform] RNG state/count match（期望 { "calls": 816.0, "seed": 970001.0, "state": -3121819275737185792.0 }，实际 { "seed": 970001, "state": -3121819275737186081, "calls": 816 }）
- [test_f6_random_experiment_traces / validation 5:671000:hard] RNG state/count match（期望 { "calls": 444.0, "seed": 671000.0, "state": 4236063399951795200.0 }，实际 { "seed": 671000, "state": 4236063399951795509, "calls": 444 }）
- [test_f6_random_experiment_traces / validation 5:671000:uniform] RNG state/count match（期望 { "calls": 627.0, "seed": 671000.0, "state": -2407132592450371584.0 }，实际 { "seed": 671000, "state": -2407132592450371589, "calls": 627 }）
- [test_f6_random_experiment_traces / validation 5:671001:hard] RNG state/count match（期望 { "calls": 742.0, "seed": 671001.0, "state": 9124608496548193280.0 }，实际 { "seed": 671001, "state": 9124608496548193680, "calls": 742 }）
- [test_f6_random_experiment_traces / validation 5:671001:uniform] RNG state/count match（期望 { "calls": 860.0, "seed": 671001.0, "state": 1469777721130192384.0 }，实际 { "seed": 671001, "state": 1469777721130192294, "calls": 860 }）
- [test_f6_random_experiment_traces / validation 5:671002:hard] RNG state/count match（期望 { "calls": 466.0, "seed": 671002.0, "state": 2538599730063580672.0 }，实际 { "seed": 671002, "state": 2538599730063580674, "calls": 466 }）
- [test_f6_random_experiment_traces / validation 5:671002:uniform] RNG state/count match（期望 { "calls": 600.0, "seed": 671002.0, "state": 730712718241166336.0 }，实际 { "seed": 671002, "state": 730712718241166366, "calls": 600 }）
- [test_f6_random_experiment_traces / validation 5:671003:hard] RNG state/count match（期望 { "calls": 1223.0, "seed": 671003.0, "state": -7311046587372145664.0 }，实际 { "seed": 671003, "state": -7311046587372145699, "calls": 1223 }）
- [test_f6_random_experiment_traces / validation 5:671003:uniform] RNG state/count match（期望 { "calls": 511.0, "seed": 671003.0, "state": 267682124302421376.0 }，实际 { "seed": 671003, "state": 267682124302421387, "calls": 511 }）
- [test_f6_random_experiment_traces / validation 5:671004:hard] RNG state/count match（期望 { "calls": 304.0, "seed": 671004.0, "state": 72065864927884192.0 }，实际 { "seed": 671004, "state": 72065864927884192, "calls": 304 }）
- [test_f6_random_experiment_traces / validation 5:671004:uniform] RNG state/count match（期望 { "calls": 840.0, "seed": 671004.0, "state": -2679993617186935808.0 }，实际 { "seed": 671004, "state": -2679993617186935883, "calls": 840 }）
- [test_f6_random_experiment_traces / validation 5:671005:hard] RNG state/count match（期望 { "calls": 402.0, "seed": 671005.0, "state": -7644561693553068032.0 }，实际 { "seed": 671005, "state": -7644561693553067621, "calls": 402 }）
- [test_f6_random_experiment_traces / validation 5:671005:uniform] RNG state/count match（期望 { "calls": 486.0, "seed": 671005.0, "state": -6123140580952702976.0 }，实际 { "seed": 671005, "state": -6123140580952703023, "calls": 486 }）
- [test_f6_random_experiment_traces / validation 5:671006:hard] RNG state/count match（期望 { "calls": 474.0, "seed": 671006.0, "state": 8334234556149239808.0 }，实际 { "seed": 671006, "state": 8334234556149239719, "calls": 474 }）
- [test_f6_random_experiment_traces / validation 5:671006:uniform] RNG state/count match（期望 { "calls": 465.0, "seed": 671006.0, "state": -6439020114829557760.0 }，实际 { "seed": 671006, "state": -6439020114829557595, "calls": 465 }）
- [test_f6_random_experiment_traces / validation 5:671007:hard] RNG state/count match（期望 { "calls": 334.0, "seed": 671007.0, "state": -1048081515245642368.0 }，实际 { "seed": 671007, "state": -1048081515245642379, "calls": 334 }）
- [test_f6_random_experiment_traces / validation 5:671007:uniform] RNG state/count match（期望 { "calls": 693.0, "seed": 671007.0, "state": 3818471077629450752.0 }，实际 { "seed": 671007, "state": 3818471077629450829, "calls": 693 }）
- [test_f6_random_experiment_traces / validation 8:971000:hard] RNG state/count match（期望 { "calls": 1077.0, "seed": 971000.0, "state": -7493296977640089600.0 }，实际 { "seed": 971000, "state": -7493296977640089476, "calls": 1077 }）
- [test_f6_random_experiment_traces / validation 8:971000:uniform] RNG state/count match（期望 { "calls": 1139.0, "seed": 971000.0, "state": -6176504514959034368.0 }，实际 { "seed": 971000, "state": -6176504514959035153, "calls": 1139 }）
- [test_f6_random_experiment_traces / validation 8:971001:hard] RNG state/count match（期望 { "calls": 612.0, "seed": 971001.0, "state": 8904917755235874816.0 }，实际 { "seed": 971001, "state": 8904917755235874206, "calls": 612 }）
- [test_f6_random_experiment_traces / validation 8:971001:uniform] RNG state/count match（期望 { "calls": 666.0, "seed": 971001.0, "state": 491218690075382144.0 }，实际 { "seed": 971001, "state": 491218690075382148, "calls": 666 }）
- [test_f6_random_experiment_traces / validation 8:971002:hard] RNG state/count match（期望 { "calls": 1083.0, "seed": 971002.0, "state": 7171261372349904896.0 }，实际 { "seed": 971002, "state": 7171261372349904156, "calls": 1083 }）
- [test_f6_random_experiment_traces / validation 8:971002:uniform] RNG state/count match（期望 { "calls": 1215.0, "seed": 971002.0, "state": -5494991117827745792.0 }，实际 { "seed": 971002, "state": -5494991117827745857, "calls": 1215 }）
- [test_f6_random_experiment_traces / validation 8:971003:hard] RNG state/count match（期望 { "calls": 833.0, "seed": 971003.0, "state": 8339747639665518592.0 }，实际 { "seed": 971003, "state": 8339747639665517980, "calls": 833 }）
- [test_f6_random_experiment_traces / validation 8:971003:uniform] RNG state/count match（期望 { "calls": 639.0, "seed": 971003.0, "state": -1322577468689556224.0 }，实际 { "seed": 971003, "state": -1322577468689556110, "calls": 639 }）
- [test_f6_random_experiment_traces / validation 8:971004:hard] RNG state/count match（期望 { "calls": 1194.0, "seed": 971004.0, "state": -6404951138692724736.0 }，实际 { "seed": 971004, "state": -6404951138692724757, "calls": 1194 }）
- [test_f6_random_experiment_traces / validation 8:971004:uniform] RNG state/count match（期望 { "calls": 1241.0, "seed": 971004.0, "state": 1720420841275006720.0 }，实际 { "seed": 971004, "state": 1720420841275006750, "calls": 1241 }）
- [test_f6_random_experiment_traces / validation 8:971005:hard] RNG state/count match（期望 { "calls": 1403.0, "seed": 971005.0, "state": -7054796941407550464.0 }，实际 { "seed": 971005, "state": -7054796941407550379, "calls": 1403 }）
- [test_f6_random_experiment_traces / validation 8:971005:uniform] RNG state/count match（期望 { "calls": 850.0, "seed": 971005.0, "state": -614746977261870080.0 }，实际 { "seed": 971005, "state": -614746977261870044, "calls": 850 }）
- [test_f6_random_experiment_traces / validation 8:971006:hard] RNG state/count match（期望 { "calls": 1176.0, "seed": 971006.0, "state": 9002451950897088512.0 }，实际 { "seed": 971006, "state": 9002451950897088270, "calls": 1176 }）
- [test_f6_random_experiment_traces / validation 8:971006:uniform] RNG state/count match（期望 { "calls": 1222.0, "seed": 971006.0, "state": 5957081433189715968.0 }，实际 { "seed": 971006, "state": 5957081433189716334, "calls": 1222 }）
- [test_f6_random_experiment_traces / validation 8:971007:hard] RNG state/count match（期望 { "calls": 552.0, "seed": 971007.0, "state": -6262899423468344320.0 }，实际 { "seed": 971007, "state": -6262899423468344861, "calls": 552 }）
- [test_f6_random_experiment_traces / validation 8:971007:uniform] RNG state/count match（期望 { "calls": 1031.0, "seed": 971007.0, "state": -6706717157332187136.0 }，实际 { "seed": 971007, "state": -6706717157332186259, "calls": 1031 }）
