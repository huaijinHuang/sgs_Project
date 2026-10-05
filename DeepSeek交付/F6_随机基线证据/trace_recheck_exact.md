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

- [test_f6_random_experiment_traces / pilot 5:670000:hard] exact RNG state/count match（期望 { "seed": 670000.0, "calls": 692.0, "state_decimal": "9194704078146353095" }，实际 { "seed": 670000, "calls": 692, "state_decimal": "9194704078146353095" }）
- [test_f6_random_experiment_traces / pilot 5:670000:uniform] exact RNG state/count match（期望 { "seed": 670000.0, "calls": 357.0, "state_decimal": "9003935899496286655" }，实际 { "seed": 670000, "calls": 357, "state_decimal": "9003935899496286655" }）
- [test_f6_random_experiment_traces / pilot 5:670001:hard] exact RNG state/count match（期望 { "seed": 670001.0, "calls": 590.0, "state_decimal": "-7195784028175212178" }，实际 { "seed": 670001, "calls": 590, "state_decimal": "-7195784028175212178" }）
- [test_f6_random_experiment_traces / pilot 5:670001:uniform] exact RNG state/count match（期望 { "seed": 670001.0, "calls": 594.0, "state_decimal": "-3696581590842251663" }，实际 { "seed": 670001, "calls": 594, "state_decimal": "-3696581590842251663" }）
- [test_f6_random_experiment_traces / pilot 8:970000:hard] exact RNG state/count match（期望 { "seed": 970000.0, "calls": 1288.0, "state_decimal": "-4111944400666173319" }，实际 { "seed": 970000, "calls": 1288, "state_decimal": "-4111944400666173319" }）
- [test_f6_random_experiment_traces / pilot 8:970000:uniform] exact RNG state/count match（期望 { "seed": 970000.0, "calls": 1348.0, "state_decimal": "-711425451497465297" }，实际 { "seed": 970000, "calls": 1348, "state_decimal": "-711425451497465297" }）
- [test_f6_random_experiment_traces / pilot 8:970001:hard] exact RNG state/count match（期望 { "seed": 970001.0, "calls": 703.0, "state_decimal": "-1887282373801258565" }，实际 { "seed": 970001, "calls": 703, "state_decimal": "-1887282373801258565" }）
- [test_f6_random_experiment_traces / pilot 8:970001:uniform] exact RNG state/count match（期望 { "seed": 970001.0, "calls": 816.0, "state_decimal": "-3121819275737186081" }，实际 { "seed": 970001, "calls": 816, "state_decimal": "-3121819275737186081" }）
- [test_f6_random_experiment_traces / validation 5:671000:hard] exact RNG state/count match（期望 { "seed": 671000.0, "calls": 444.0, "state_decimal": "4236063399951795509" }，实际 { "seed": 671000, "calls": 444, "state_decimal": "4236063399951795509" }）
- [test_f6_random_experiment_traces / validation 5:671000:uniform] exact RNG state/count match（期望 { "seed": 671000.0, "calls": 627.0, "state_decimal": "-2407132592450371589" }，实际 { "seed": 671000, "calls": 627, "state_decimal": "-2407132592450371589" }）
- [test_f6_random_experiment_traces / validation 5:671001:hard] exact RNG state/count match（期望 { "seed": 671001.0, "calls": 742.0, "state_decimal": "9124608496548193680" }，实际 { "seed": 671001, "calls": 742, "state_decimal": "9124608496548193680" }）
- [test_f6_random_experiment_traces / validation 5:671001:uniform] exact RNG state/count match（期望 { "seed": 671001.0, "calls": 860.0, "state_decimal": "1469777721130192294" }，实际 { "seed": 671001, "calls": 860, "state_decimal": "1469777721130192294" }）
- [test_f6_random_experiment_traces / validation 5:671002:hard] exact RNG state/count match（期望 { "seed": 671002.0, "calls": 466.0, "state_decimal": "2538599730063580674" }，实际 { "seed": 671002, "calls": 466, "state_decimal": "2538599730063580674" }）
- [test_f6_random_experiment_traces / validation 5:671002:uniform] exact RNG state/count match（期望 { "seed": 671002.0, "calls": 600.0, "state_decimal": "730712718241166366" }，实际 { "seed": 671002, "calls": 600, "state_decimal": "730712718241166366" }）
- [test_f6_random_experiment_traces / validation 5:671003:hard] exact RNG state/count match（期望 { "seed": 671003.0, "calls": 1223.0, "state_decimal": "-7311046587372145699" }，实际 { "seed": 671003, "calls": 1223, "state_decimal": "-7311046587372145699" }）
- [test_f6_random_experiment_traces / validation 5:671003:uniform] exact RNG state/count match（期望 { "seed": 671003.0, "calls": 511.0, "state_decimal": "267682124302421387" }，实际 { "seed": 671003, "calls": 511, "state_decimal": "267682124302421387" }）
- [test_f6_random_experiment_traces / validation 5:671004:hard] exact RNG state/count match（期望 { "seed": 671004.0, "calls": 304.0, "state_decimal": "72065864927884192" }，实际 { "seed": 671004, "calls": 304, "state_decimal": "72065864927884192" }）
- [test_f6_random_experiment_traces / validation 5:671004:uniform] exact RNG state/count match（期望 { "seed": 671004.0, "calls": 840.0, "state_decimal": "-2679993617186935883" }，实际 { "seed": 671004, "calls": 840, "state_decimal": "-2679993617186935883" }）
- [test_f6_random_experiment_traces / validation 5:671005:hard] exact RNG state/count match（期望 { "seed": 671005.0, "calls": 402.0, "state_decimal": "-7644561693553067621" }，实际 { "seed": 671005, "calls": 402, "state_decimal": "-7644561693553067621" }）
- [test_f6_random_experiment_traces / validation 5:671005:uniform] exact RNG state/count match（期望 { "seed": 671005.0, "calls": 486.0, "state_decimal": "-6123140580952703023" }，实际 { "seed": 671005, "calls": 486, "state_decimal": "-6123140580952703023" }）
- [test_f6_random_experiment_traces / validation 5:671006:hard] exact RNG state/count match（期望 { "seed": 671006.0, "calls": 474.0, "state_decimal": "8334234556149239719" }，实际 { "seed": 671006, "calls": 474, "state_decimal": "8334234556149239719" }）
- [test_f6_random_experiment_traces / validation 5:671006:uniform] exact RNG state/count match（期望 { "seed": 671006.0, "calls": 465.0, "state_decimal": "-6439020114829557595" }，实际 { "seed": 671006, "calls": 465, "state_decimal": "-6439020114829557595" }）
- [test_f6_random_experiment_traces / validation 5:671007:hard] exact RNG state/count match（期望 { "seed": 671007.0, "calls": 334.0, "state_decimal": "-1048081515245642379" }，实际 { "seed": 671007, "calls": 334, "state_decimal": "-1048081515245642379" }）
- [test_f6_random_experiment_traces / validation 5:671007:uniform] exact RNG state/count match（期望 { "seed": 671007.0, "calls": 693.0, "state_decimal": "3818471077629450829" }，实际 { "seed": 671007, "calls": 693, "state_decimal": "3818471077629450829" }）
- [test_f6_random_experiment_traces / validation 8:971000:hard] exact RNG state/count match（期望 { "seed": 971000.0, "calls": 1077.0, "state_decimal": "-7493296977640089476" }，实际 { "seed": 971000, "calls": 1077, "state_decimal": "-7493296977640089476" }）
- [test_f6_random_experiment_traces / validation 8:971000:uniform] exact RNG state/count match（期望 { "seed": 971000.0, "calls": 1139.0, "state_decimal": "-6176504514959035153" }，实际 { "seed": 971000, "calls": 1139, "state_decimal": "-6176504514959035153" }）
- [test_f6_random_experiment_traces / validation 8:971001:hard] exact RNG state/count match（期望 { "seed": 971001.0, "calls": 612.0, "state_decimal": "8904917755235874206" }，实际 { "seed": 971001, "calls": 612, "state_decimal": "8904917755235874206" }）
- [test_f6_random_experiment_traces / validation 8:971001:uniform] exact RNG state/count match（期望 { "seed": 971001.0, "calls": 666.0, "state_decimal": "491218690075382148" }，实际 { "seed": 971001, "calls": 666, "state_decimal": "491218690075382148" }）
- [test_f6_random_experiment_traces / validation 8:971002:hard] exact RNG state/count match（期望 { "seed": 971002.0, "calls": 1083.0, "state_decimal": "7171261372349904156" }，实际 { "seed": 971002, "calls": 1083, "state_decimal": "7171261372349904156" }）
- [test_f6_random_experiment_traces / validation 8:971002:uniform] exact RNG state/count match（期望 { "seed": 971002.0, "calls": 1215.0, "state_decimal": "-5494991117827745857" }，实际 { "seed": 971002, "calls": 1215, "state_decimal": "-5494991117827745857" }）
- [test_f6_random_experiment_traces / validation 8:971003:hard] exact RNG state/count match（期望 { "seed": 971003.0, "calls": 833.0, "state_decimal": "8339747639665517980" }，实际 { "seed": 971003, "calls": 833, "state_decimal": "8339747639665517980" }）
- [test_f6_random_experiment_traces / validation 8:971003:uniform] exact RNG state/count match（期望 { "seed": 971003.0, "calls": 639.0, "state_decimal": "-1322577468689556110" }，实际 { "seed": 971003, "calls": 639, "state_decimal": "-1322577468689556110" }）
- [test_f6_random_experiment_traces / validation 8:971004:hard] exact RNG state/count match（期望 { "seed": 971004.0, "calls": 1194.0, "state_decimal": "-6404951138692724757" }，实际 { "seed": 971004, "calls": 1194, "state_decimal": "-6404951138692724757" }）
- [test_f6_random_experiment_traces / validation 8:971004:uniform] exact RNG state/count match（期望 { "seed": 971004.0, "calls": 1241.0, "state_decimal": "1720420841275006750" }，实际 { "seed": 971004, "calls": 1241, "state_decimal": "1720420841275006750" }）
- [test_f6_random_experiment_traces / validation 8:971005:hard] exact RNG state/count match（期望 { "seed": 971005.0, "calls": 1403.0, "state_decimal": "-7054796941407550379" }，实际 { "seed": 971005, "calls": 1403, "state_decimal": "-7054796941407550379" }）
- [test_f6_random_experiment_traces / validation 8:971005:uniform] exact RNG state/count match（期望 { "seed": 971005.0, "calls": 850.0, "state_decimal": "-614746977261870044" }，实际 { "seed": 971005, "calls": 850, "state_decimal": "-614746977261870044" }）
- [test_f6_random_experiment_traces / validation 8:971006:hard] exact RNG state/count match（期望 { "seed": 971006.0, "calls": 1176.0, "state_decimal": "9002451950897088270" }，实际 { "seed": 971006, "calls": 1176, "state_decimal": "9002451950897088270" }）
- [test_f6_random_experiment_traces / validation 8:971006:uniform] exact RNG state/count match（期望 { "seed": 971006.0, "calls": 1222.0, "state_decimal": "5957081433189716334" }，实际 { "seed": 971006, "calls": 1222, "state_decimal": "5957081433189716334" }）
- [test_f6_random_experiment_traces / validation 8:971007:hard] exact RNG state/count match（期望 { "seed": 971007.0, "calls": 552.0, "state_decimal": "-6262899423468344861" }，实际 { "seed": 971007, "calls": 552, "state_decimal": "-6262899423468344861" }）
- [test_f6_random_experiment_traces / validation 8:971007:uniform] exact RNG state/count match（期望 { "seed": 971007.0, "calls": 1031.0, "state_decimal": "-6706717157332186259" }，实际 { "seed": 971007, "calls": 1031, "state_decimal": "-6706717157332186259" }）
