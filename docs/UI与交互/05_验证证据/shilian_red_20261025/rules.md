# 红莲魔尊规则验证

- 依据：同阵营命枷；九轮概率；春秋；石莲与岛；悔悟；宙离；双段光阴；独尊；快照与AI
- 执行命令：`run_honglian_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：23（通过 23，失败 0）
- 断言数：1354（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| honglian_mozun | formal catalog, exact 3/3 and fortune9, 5/8 seats, snapshot and secrecy | 41 | 通过 |
| honglian_mozun | global ninth-round opening before first turn; camp-only targets and gradual weights | 33 | 通过 |
| honglian_mozun | Chunqiu before rescue: previous positive health, post-cost fortune draws, decline and zero | 32 | 通过 |
| honglian_mozun | Shilian real judgments, acquire through third red, reset next preparation, islands and tenth-round awakening | 28 | 通过 |
| honglian_mozun | Shilian stops exactly on third red, including diamonds: [1, 3, 1]  | 69 | 通过 |
| honglian_mozun | Shilian stops exactly on third red, including diamonds: [3, 3, 3]  | 69 | 通过 |
| honglian_mozun | Shilian stops exactly on third red, including diamonds: [1, 1, 1]  | 69 | 通过 |
| honglian_mozun | Shilian stops exactly on third red, including diamonds: [0, 1, 2, 3, 1]  | 101 | 通过 |
| honglian_mozun | Shilian stops exactly on third red, including diamonds: [1, 3, 3] before_third | 73 | 通过 |
| honglian_mozun | Shilian stops exactly on third red, including diamonds: [1, 3, 3] third_result | 73 | 通过 |
| honglian_mozun | Mingjie conduction death awakens Huiwu; unrelated cause does not; persistent chain resets | 22 | 通过 |
| honglian_mozun | Huiwu records counts, restores draw/discard/health, repeated no-op and overwrite | 19 | 通过 |
| honglian_mozun | Zhouli real island cost, 2x draw, camp discard and exactly next acquisition per character | 27 | 通过 |
| honglian_mozun | Duzun all distances, normal Slash pierces armor/Qinggui/Zunya and no hand limit | 33 | 通过 |
| honglian_mozun | Duzun pierces non-damage immunity, durable tower protection, delayed immunity and future Nullify | 20 | 通过 |
| honglian_mozun | Mingjie one seeded draw, same future after independent restore, real begin hook and tenth-round cutoff | 83 | 通过 |
| honglian_mozun | play-stage activation contract, forged costs and cancellation consume nothing | 12 | 通过 |
| honglian_mozun | Guangyin nested extra turn returns original phase; earlier=false | 19 | 通过 |
| honglian_mozun | Guangyin nested extra turn returns original phase; earlier=true | 19 | 通过 |
| honglian_mozun | normal/hard AI legal skill choices and no hidden hand dependency | 10 | 通过 |
| honglian_mozun | exact previous catalog fingerprints retain old saves | 3 | 通过 |
| honglian_mozun | reject corrupt fortune, chain, name marks, frame operation and extra-turn context | 6 | 通过 |
| honglian_mozun | seeded normal/hard games with formal Honglian, bounded progress | 493 | 通过 |
