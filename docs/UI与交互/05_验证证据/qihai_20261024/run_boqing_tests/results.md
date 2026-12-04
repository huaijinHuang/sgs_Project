# 薄青规则验证

- 依据：4/4 · 幽魂 · 五技能、双响应续接、固定五杀、伤害防止
- 执行命令：`run_boqing_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：17（通过 17，失败 0）
- 断言数：3289（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| boqing | formal hero and four independent chapters; Qinbaisheng skill remains separate | 13 | 通过 |
| boqing | Huijian blocks placement and existing judgment card, other delay still applies | 11 | 通过 |
| boqing | Jianmei ignores all four armors including fire boost and damage cap | 46 | 通过 |
| boqing | Wushuang physical dodges count=0; save after first | 9 | 通过 |
| boqing | Wushuang physical dodges count=1; save after first | 16 | 通过 |
| boqing | Wushuang physical dodges count=2; save after first | 18 | 通过 |
| boqing | Wushuang resets progress per target; first full dodge, second partial dodge | 18 | 通过 |
| boqing | Wushuang duel scope initiated=false | 26 | 通过 |
| boqing | Wushuang duel scope initiated=true | 19 | 通过 |
| boqing | targeted duel opponent loses after only one of required two Slashes | 16 | 通过 |
| boqing | fixed five uses with and without crossbow; optional per-use draw; sixth illegal | 66 | 通过 |
| boqing | Zhangba virtual use counts and offers draw | 13 | 通过 |
| boqing | actual turn end draws 5-x including zero uses and stale prior-turn count | 20 | 通过 |
| boqing | Jiandun exact two actual Slashes, cancel/activate, mid-choice restore, no private leak | 36 | 通过 |
| boqing | Jiandun no prompt with one Slash, no HP loss trigger, Mingbai bypass | 13 | 通过 |
| boqing | Jiandun prevents sourceless elemental chain damage, leaves other chain settlement intact | 9 | 通过 |
| boqing | 5 and 8 seat AI full match including all six formal heroes | 2940 | 通过 |
