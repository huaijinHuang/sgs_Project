# 云庭兵锋：真实出牌、公开结算与美术预览

- 依据：UI art and event-driven effects
- 执行命令：`run_battle_effects_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：10（通过 10，失败 0）
- 断言数：165（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| battle_effects_public_events | 5 seats real mouse slash, dodge=false | 18 | 通过 |
| battle_effects_public_events | 5 seats real mouse slash, dodge=true | 18 | 通过 |
| battle_effects_public_events | 5 seats actual fire, thunder and recovery events | 19 | 通过 |
| battle_effects_public_events | 5 seats art gallery and small viewport | 21 | 通过 |
| battle_effects_public_events | 8 seats real mouse slash, dodge=false | 18 | 通过 |
| battle_effects_public_events | 8 seats real mouse slash, dodge=true | 18 | 通过 |
| battle_effects_public_events | 8 seats actual fire, thunder and recovery events | 19 | 通过 |
| battle_effects_public_events | 8 seats art gallery and small viewport | 21 | 通过 |
| battle_effects_public_events | settings persistence, pause, reset and reduced effects | 12 | 通过 |
| battle_effects_public_events | audio buffers released before engine shutdown | 1 | 通过 |
