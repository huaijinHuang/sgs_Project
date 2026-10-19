# F6 Enhanced Bot Strategy Tests

- 依据：A v1.10 / rule B v1.3.5 / outer AI B v1.3.6 / f6-ai-enhanced
- 执行命令：`run_f6_ai_enhanced_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：18（通过 18，失败 0）
- 断言数：148（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f6_ai_enhanced | strict information isolation: actual hidden mutations do not affect visible decisions (5p and 8p) | 36 | 通过 |
| test_f6_ai_enhanced | renwangdun four suits evaluation: spade and club penalized, heart and diamond unpenalized | 7 | 通过 |
| test_f6_ai_enhanced | wine retention and usage: play phase vs dying rescue across tiers | 19 | 通过 |
| test_f6_ai_enhanced | tiesuolianhuan elemental combo: chains 2 enemies when holding fire slash instead of recasting | 3 | 通过 |
| test_f6_ai_enhanced | songyoufeng softlock prevention: no loop when no legal enemy targets at distance 1 | 7 | 通过 |
| test_f6_ai_enhanced | hard and normal use wuxiekeji to protect allies from harmful tricks | 6 | 通过 |
| test_f6_ai_enhanced | hard uses wuxiekeji to deny enemy beneficial trick | 3 | 通过 |
| test_f6_ai_enhanced | hard counter-nullifies when enemy tries to cancel ally trick | 3 | 通过 |
| test_f6_ai_enhanced | normal and hard do not overwrite baguazhen with inferior armor | 2 | 通过 |
| test_f6_ai_enhanced | focus fire: prioritizes finishing off 1-HP enemy | 1 | 通过 |
| test_f6_ai_enhanced | difficulty tier behavioral distinction in response to wuxie window | 2 | 通过 |
| test_f6_ai_enhanced | spy dynamic balancing across game stages | 3 | 通过 |
| test_f6_ai_enhanced | option dispatch: baguazhen activation, dismantle/snatch value pick, fire conversion | 6 | 通过 |
| test_f6_ai_enhanced | hard belief: public aggression and rescue events move relations and block neutral aggression | 8 | 通过 |
| test_f6_ai_enhanced | hard spy relation stays on the handover v6 semantics after the v7 spy plan was reverted | 4 | 通过 |
| test_f6_ai_enhanced | attack discipline: no wasted damage against tengjia/renwangdun, normal tier still attacks | 4 | 通过 |
| test_f6_ai_enhanced | card economy: tao value uses max health, wine kept without an effective bonus | 3 | 通过 |
| test_f6_ai_enhanced | snapshot policy version and restore: distinct versions and rejection of tampered state | 31 | 通过 |
