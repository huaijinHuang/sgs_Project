# 监天塔主规则验证

- 依据：初版：耐久归零强制入堆并扣上限；命败穿透防止
- 执行命令：`run_jiantian_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：20（通过 20，失败 0）
- 断言数：3528（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| jiantian | formal chapter, 4/4, discard immunity before Siming and real Snatch | 27 | 通过 |
| jiantian | foreign hand retains immunity, discard limit terminates, treasure reuse and Dismantle | 28 | 通过 |
| jiantian | private deck and entire hand, no reorder, empty hand and snapshot continuation | 27 | 通过 |
| jiantian | six damage definitions without conditional costs, original targets only, no response/nullify and no repeat | 94 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: paid | 29 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: pass | 28 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: no_match | 27 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: empty | 13 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: exhausted | 30 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: fairy | 29 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: zunya | 29 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: tengjia | 31 | 通过 |
| jiantian | Mingbai fire requires reveal and matching discard, save both choices: self | 29 | 通过 |
| jiantian | penetrate Tengjia, Bagua, Renwang, Longjia and fairy protection with explicit log | 38 | 通过 |
| jiantian | zero durability beats Siming, pays cap, and max0 has ordinary death settlement | 27 | 通过 |
| jiantian | real turn before-start and after-end timing; declined skill and own turn exclusion | 10 | 通过 |
| jiantian | declining preserves normal dodge; Lightning is explicitly excluded | 10 | 通过 |
| jiantian | force penetrates excess-damage prevention and preserves fire vulnerability | 12 | 通过 |
| jiantian | complete seeded mixed match 5 | 1146 | 通过 |
| jiantian | complete seeded mixed match 8 | 1864 | 通过 |
