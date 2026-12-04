# 监天塔主规则验证

- 依据：初版：耐久归零强制入堆并扣上限；命败穿透防止
- 执行命令：`run_jiantian_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：11（通过 11，失败 0）
- 断言数：2061（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| jiantian | formal chapter, 4/4, discard immunity before Siming and real Snatch | 27 | 通过 |
| jiantian | foreign hand retains immunity, discard limit terminates, treasure reuse and Dismantle | 28 | 通过 |
| jiantian | private deck and entire hand, no reorder, empty hand and snapshot continuation | 27 | 通过 |
| jiantian | all seven damage definitions, original targets only, no response/nullify and no repeat | 110 | 通过 |
| jiantian | penetrate Tengjia, Bagua, Renwang, Longjia and fairy protection | 28 | 通过 |
| jiantian | zero durability beats Siming, pays cap, and max0 has ordinary death settlement | 27 | 通过 |
| jiantian | real turn before-start and after-end timing; declined skill and own turn exclusion | 10 | 通过 |
| jiantian | declining preserves normal dodge; Lightning is explicitly excluded | 10 | 通过 |
| jiantian | force penetrates excess-damage prevention and preserves fire vulnerability | 12 | 通过 |
| jiantian | complete seeded mixed match 5 | 752 | 通过 |
| jiantian | complete seeded mixed match 8 | 1030 | 通过 |
