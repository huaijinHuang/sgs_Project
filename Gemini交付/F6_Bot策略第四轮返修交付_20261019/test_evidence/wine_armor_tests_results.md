# 酒的有效收益与斩杀判断测试报告

- 依据：覆盖公开免疫反例（清贵、尊雅）、真实结算对照、保护过期重新饮酒、无防具正例、青釭剑无法绕过技能免疫及已有防具回归
- 执行命令：`run_wine_armor_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：19（通过 19，失败 0）
- 断言数：190（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| wine_armor_tests | qinggui_guanghuan counterexample (hard tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine | 13 | 通过 |
| wine_armor_tests | qinggui_guanghuan counterexample (normal tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine | 13 | 通过 |
| wine_armor_tests | zunya protection counterexample (hard tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine | 13 | 通过 |
| wine_armor_tests | zunya protection counterexample (normal tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine | 13 | 通过 |
| wine_armor_tests | settlement comparison: direct slash vs wine+slash against Zunya protection | 8 | 通过 |
| wine_armor_tests | protection expired allows wine (hard tier): round 2 after Qinggui or round 3 after Zunya allows kill | 10 | 通过 |
| wine_armor_tests | protection expired allows wine (normal tier): round 2 after Qinggui or round 3 after Zunya allows kill | 10 | 通过 |
| wine_armor_tests | positive wine kill on unarmored enemy (hard tier): drinks wine and kills 2-HP enemy | 9 | 通过 |
| wine_armor_tests | positive wine kill on unarmored enemy (normal tier): drinks wine and kills 2-HP enemy | 9 | 通过 |
| wine_armor_tests | ignore armor cannot bypass fairy protection (hard tier): Qinggang sword does NOT bypass Qinggui or Zunya | 12 | 通过 |
| wine_armor_tests | ignore armor cannot bypass fairy protection (normal tier): Qinggang sword does NOT bypass Qinggui or Zunya | 12 | 通过 |
| wine_armor_tests | baiyinshizi counterexample (hard tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine | 12 | 通过 |
| wine_armor_tests | baiyinshizi counterexample (normal tier): 1-HP AI chooses direct slash, does NOT drink wine, retains wine | 12 | 通过 |
| wine_armor_tests | settlement comparison: direct slash vs wine+slash against Baiyinshizi | 5 | 通过 |
| wine_armor_tests | positive wine kill with Qinggang sword (hard tier): ignores Baiyinshizi to deal 2 damage | 7 | 通过 |
| wine_armor_tests | positive wine kill with Qinggang sword (normal tier): ignores Baiyinshizi to deal 2 damage | 7 | 通过 |
| wine_armor_tests | regression: 1-HP with only wine and no attack passes and retains wine | 12 | 通过 |
| wine_armor_tests | regression: Renwang Shield black slash blocked vs red slash kill | 7 | 通过 |
| wine_armor_tests | regression: Tengjia normal slash blocked vs fire slash 3-damage kill | 6 | 通过 |
