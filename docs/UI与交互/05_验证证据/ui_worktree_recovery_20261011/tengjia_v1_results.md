# 藤甲普通杀与属性杀牌桌回归

- 依据：5/8 seats, human/opponent targets, real UI response controls, fire/thunder, Qinggang and Zhuque
- 执行命令：`run_tengjia_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：24（通过 24，失败 0）
- 断言数：504（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| tengjia_slash_ui | 5 seats target=1 card=21 weapon=-1 convert=false dodge=false | 20 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=140 weapon=-1 convert=false dodge=false | 20 | 通过 |
| tengjia_slash_ui | 5 seats target=2 card=21 weapon=-1 convert=false dodge=false | 16 | 通过 |
| tengjia_slash_ui | 5 seats target=2 card=140 weapon=-1 convert=false dodge=false | 16 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=52 weapon=-1 convert=false dodge=false | 19 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=52 weapon=-1 convert=false dodge=true | 19 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=13 weapon=-1 convert=false dodge=false | 19 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=13 weapon=-1 convert=false dodge=true | 19 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=21 weapon=18 convert=false dodge=false | 20 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=21 weapon=18 convert=false dodge=true | 20 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=21 weapon=123 convert=true dodge=false | 24 | 通过 |
| tengjia_slash_ui | 5 seats target=1 card=21 weapon=123 convert=false dodge=false | 25 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=21 weapon=-1 convert=false dodge=false | 23 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=140 weapon=-1 convert=false dodge=false | 23 | 通过 |
| tengjia_slash_ui | 8 seats target=2 card=21 weapon=-1 convert=false dodge=false | 16 | 通过 |
| tengjia_slash_ui | 8 seats target=2 card=140 weapon=-1 convert=false dodge=false | 16 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=52 weapon=-1 convert=false dodge=false | 22 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=52 weapon=-1 convert=false dodge=true | 22 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=13 weapon=-1 convert=false dodge=false | 22 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=13 weapon=-1 convert=false dodge=true | 22 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=21 weapon=18 convert=false dodge=false | 23 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=21 weapon=18 convert=false dodge=true | 23 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=21 weapon=123 convert=true dodge=false | 27 | 通过 |
| tengjia_slash_ui | 8 seats target=1 card=21 weapon=123 convert=false dodge=false | 28 | 通过 |
