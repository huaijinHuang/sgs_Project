# 秦百胜规则验证

- 依据：3/3 · 幽魂 · 七转篇影宗篇
- 执行命令：`run_qinbaisheng_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：22（通过 22，失败 0）
- 断言数：2856（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| qinbaisheng | formal catalog, 3/3 health and Youhun faction | 13 | 通过 |
| qinbaisheng | Hunya after judgment and draw, before first play action; skipped phase no prompt | 81 | 通过 |
| qinbaisheng | blocked Slash, Duel, AOE, nullify; later normal card responds | 289 | 通过 |
| qinbaisheng | Hunya blocks Bagua but retains Tengjia, Lion and skill immunity | 30 | 通过 |
| qinbaisheng | all delayed tricks consume Hunya once but judgment remains respondable after save/load | 96 | 通过 |
| qinbaisheng | equipment use consumes Hunya; recast does not; vision Slash counts once | 16 | 通过 |
| qinbaisheng | Hunya covers a used Nullify and prevents counter-Nullify | 42 | 通过 |
| qinbaisheng | Hunya decline and unused quota clears at play-phase end | 10 | 通过 |
| qinbaisheng | Hunya blocks each Quanjian Slash until quota expires, including restore: 1 | 107 | 通过 |
| qinbaisheng | Hunya blocks each Quanjian Slash until quota expires, including restore: 2 | 113 | 通过 |
| qinbaisheng | Hunya blocks each Quanjian Slash until quota expires, including restore: 5 | 131 | 通过 |
| qinbaisheng | Hunya blocks each Quanjian Slash until quota expires, including restore: 6 | 133 | 通过 |
| qinbaisheng | Hunya Quanjian blocks Bagua responses and retains Tengjia immunity | 46 | 通过 |
| qinbaisheng | five virtual Slashes, increasing damage only on actual hits [] | 113 | 通过 |
| qinbaisheng | five virtual Slashes, increasing damage only on actual hits [1, 3] | 97 | 通过 |
| qinbaisheng | five virtual Slashes, increasing damage only on actual hits [1, 2, 3, 4, 5] | 73 | 通过 |
| qinbaisheng | damage prevention does not count as a hit | 131 | 通过 |
| qinbaisheng | target death stops combo, later ordinary Slash has no combo bonus | 15 | 通过 |
| qinbaisheng | cancel, self target rejection and unavailable second activation | 18 | 通过 |
| qinbaisheng | death trigger, loss vs damage, flipped toggle, sourceless and protection | 35 | 通过 |
| qinbaisheng | save/load mid combo reproduces remaining Slashes and final state | 17 | 通过 |
| qinbaisheng | five and eight seat full matches with all formal heroes | 1250 | 通过 |
