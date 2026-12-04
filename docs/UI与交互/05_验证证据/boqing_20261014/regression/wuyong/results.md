# 武庸规则验证

- 依据：铁腕强制响应；双势力；无限风即时平衡、自己十回合
- 执行命令：`run_wuyong_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：21（通过 21，失败 0）
- 断言数：1354（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| wuyong | formal catalog, separate chapters, dual factions and living faction count | 14 | 通过 |
| wuyong | borrow all Wu hands regardless of camp, choose arbitrary cards to return | 17 | 通过 |
| wuyong | no-used-Slash condition, facedown Ren, prepare awakening and save | 16 | 通过 |
| wuyong | distance one only, chosen Ren persists and drains on recipient turns | 15 | 通过 |
| wuyong | forced counterclockwise same-camp responders and impossible pass/cancel | 19 | 通过 |
| wuyong | self response restored when declined | 7 | 通过 |
| wuyong | self response restored when no matching ally cards | 7 | 通过 |
| wuyong | Tiewan responds to juedou | 15 | 通过 |
| wuyong | Tiewan responds to nanmanruqin | 14 | 通过 |
| wuyong | Tiewan responds to wanjianqifa | 14 | 通过 |
| wuyong | Tiewan nullify supplied | 16 | 通过 |
| wuyong | Tiewan nullify fallback | 16 | 通过 |
| wuyong | Tiewan forced peach rescues Wu during other's turn | 7 | 通过 |
| wuyong | Tiewan supplied Slash follows commanded collateral target | 14 | 通过 |
| wuyong | limited skill spends all Ren, immediately draws to exactly five | 12 | 通过 |
| wuyong | draw surplus suspends other settlement for mandatory chosen discard; discard phase no loop | 13 | 通过 |
| wuyong | other turns never decrement, expires after exactly ten own endings | 39 | 通过 |
| wuyong | Tiewan under Wind consumes ally card without artificial own gain or discard | 10 | 通过 |
| wuyong | skill frames reject answers after close | 2 | 通过 |
| wuyong | AI completes actual Wu match 5 | 312 | 通过 |
| wuyong | AI completes actual Wu match 8 | 775 | 通过 |
