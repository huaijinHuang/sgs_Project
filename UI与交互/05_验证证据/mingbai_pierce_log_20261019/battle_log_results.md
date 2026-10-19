# 详细战况：真实出牌、结算、暗牌与存档回归

- 依据：5/8 players
- 执行命令：`run_battle_log_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：11（通过 11，失败 0）
- 断言数：261（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| detailed_public_battle_log | 5 seats actual mouse play, damage, recovery, save/load and long log | 30 | 通过 |
| detailed_public_battle_log | 5 seats actual Wuzhong draw quantity and duplicate suppression | 16 | 通过 |
| detailed_public_battle_log | 5 seats snatched hidden card stays secret even after later public discard | 26 | 通过 |
| detailed_public_battle_log | 5 seats dodge and nullify records reflect actual cancelled effects | 35 | 通过 |
| detailed_public_battle_log | 8 seats actual mouse play, damage, recovery, save/load and long log | 30 | 通过 |
| detailed_public_battle_log | 8 seats actual Wuzhong draw quantity and duplicate suppression | 19 | 通过 |
| detailed_public_battle_log | 8 seats snatched hidden card stays secret even after later public discard | 32 | 通过 |
| detailed_public_battle_log | 8 seats dodge and nullify records reflect actual cancelled effects | 41 | 通过 |
| detailed_public_battle_log | real skill effects identify owners, resources, and private viewing without faces | 17 | 通过 |
| detailed_public_battle_log | real Mingbai pierce against Qinggui appears in the battle log | 8 | 通过 |
| detailed_public_battle_log | empty draw, virtual skills and old event compatibility | 7 | 通过 |
