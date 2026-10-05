# 五谷丰登选牌顺序定向回归

- 依据：A v1.10 + P-010 v1.0 / B v1.3.12
- 执行命令：`run_harvest_order_tests.gd`
- 结果：存在失败
- 套件数：5
- 用例数：66（通过 64，失败 2）
- 断言数：1801（失败 202）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f4a_harvest_pool | 5 人使用者内部席位 1：本人先选，随后逆时针且逐人等待 | 24 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 2：本人先选，随后逆时针且逐人等待 | 28 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待 | 27 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 4：本人先选，随后逆时针且逐人等待 | 26 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 5：本人先选，随后逆时针且逐人等待 | 25 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡） | 103 | **失败** |
| test_f4a_harvest_pool | 8 人使用者内部席位 1：本人先选，随后逆时针且逐人等待 | 24 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 2：本人先选，随后逆时针且逐人等待 | 31 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待 | 30 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 4：本人先选，随后逆时针且逐人等待 | 29 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 5：本人先选，随后逆时针且逐人等待 | 28 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 6：本人先选，随后逆时针且逐人等待 | 27 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 7：本人先选，随后逆时针且逐人等待 | 26 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 8：本人先选，随后逆时针且逐人等待 | 25 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡） | 103 | **失败** |
| test_f4a_harvest_pool | T49-A：专属池唯一、标签一致，当前目标可选非最小 ID 并被执行 | 28 | 通过 |
| test_f4a_harvest_pool | T49-B：外来处理区牌与已取得的牌被拒绝且零副作用 | 14 | 通过 |
| test_f4a_harvest_pool | T50-A：被有效抵消的目标不询问选牌 | 17 | 通过 |
| test_f4a_harvest_pool | T49-C：剩余亮出牌清理恰好一次并清除标签 | 16 | 通过 |
| test_f4a_harvest_pool | T50-B：等待选牌时保存并在新规则对象中恢复，续跑结果与未中断一致 | 34 | 通过 |
| test_f4a_harvest_pool | T50-C：池成员／标签／区域冲突的快照必须被拒绝且不返回半载入对象 | 12 | 通过 |
| test_f6_harvest_short_deck | partial main deck then reshuffle extends one pool atomically and survives snapshot | 15 | 通过 |
| test_f6_harvest_short_deck | partial main with empty discard reveals fewer cards without duplicate or forced empty choice | 10 | 通过 |
| test_f6_harvest_short_deck | both decks empty creates no pool and no empty mandatory request | 7 | 通过 |
| test_f6_harvest_short_deck | extension rejects foreign owner and extension after taking with no partial mutation | 11 | 通过 |
| test_f3_tricks | T31/T34：南蛮逐目标无懈窗口从使用者起逆时针，且逐目标完整结算（A 2.6） | 16 | 通过 |
| test_f3_tricks | T33：有效抵消只跳过当前目标的响应与牌效，下一目标独立开窗（A 2.6） | 14 | 通过 |
| test_f3_tricks | T31：非目标角色用无懈保护当前目标，只抵消该目标（A 2.6 / B 14.1） | 18 | 通过 |
| test_f3_tricks | T32/T35：反无懈抵消后原窗口续问且目标仍被询问出闪（A 2.6 / 3.3） | 12 | 通过 |
| test_f3_tricks | T35：顺序错误与非法／过期答复被拒绝且无副作用（A 2.6 / B 6、10） | 19 | 通过 |
| test_f3_tricks | T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5） | 22 | 通过 |
| test_f3_tricks | 规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5） | 9 | 通过 |
| test_f3_tricks | 铁索连环：正常横置两个目标；一张无懈只抵消其中一个（A 2.11 / B 14.1） | 15 | 通过 |
| test_f3_tricks | T36：主公在首个目标结算中阵亡后，后续 AOE 目标无新牌效（A 2.3 / B 14.4） | 27 | 通过 |
| test_f3_tricks | 正常：无中生有摸 2；顺手牵羊获得；过河拆桥弃置（A 3.3） | 22 | 通过 |
| test_f3_tricks | 正常：桃园结义全体回复；决斗轮流出杀且未打出者受伤（A 3.3） | 25 | 通过 |
| test_f3_tricks | 火攻展示与同花色弃置；五谷丰登逐目标窗口（A 3.3 / B 14.1） | 29 | 通过 |
| test_f3_tricks | 规范：五谷丰登亮出存活数张牌且每名角色各获得一张（A 3.3） | 8 | 通过 |
| test_f3_tricks | 规范：kind=self 的牌只能指定自己（A 3.1 / 3.9 第 2 条） | 4 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: duel | 29 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: dismantle | 29 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: snatch | 29 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: fire_attack | 29 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: fire_discard | 31 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: harvest | 31 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: nullify | 27 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: dying | 19 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: pin_dian | 21 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: delayed_judgment | 19 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: delayed_trick | 29 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: borrowed_sword | 29 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: chain | 19 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: dual_sword | 19 | 通过 |
| test_f4b_snapshot | F4-R01 completed child result remains available after stack pop and handler sharing retained | 39 | 通过 |
| test_f4b_snapshot | F4-R01 real victory CLEANUP and FINISHED restoration, no repeated game effects/events | 18 | 通过 |
| test_f4b_snapshot | F4-R01 budget yields and empty-stack next-turn handoff preserve deterministic continuation | 28 | 通过 |
| test_f4b_snapshot | F4-R01 malformed schema, graph, counters, pending dependencies and content rejected atomically | 42 | 通过 |
| test_f4b_snapshot | F4-R01 typed JSON file, full session replacement and clear I/O failures | 9 | 通过 |
| test_f4b_snapshot | F4-L01 twenty create/load/close cycles return objects and report memory trend | 21 | 通过 |
| test_seat_numbering | 5 人实际回合事件从一号位开始按座次递增并绕回 | 11 | 通过 |
| test_seat_numbering | 5 人多种子开局：主公固定一号位，真人身份仍随机且无隐私泄漏 | 117 | 通过 |
| test_seat_numbering | 5 人死亡跳位、濒死轮询与存档恢复保持座次 | 7 | 通过 |
| test_seat_numbering | 8 人实际回合事件从一号位开始按座次递增并绕回 | 17 | 通过 |
| test_seat_numbering | 8 人多种子开局：主公固定一号位，真人身份仍随机且无隐私泄漏 | 163 | 通过 |
| test_seat_numbering | 8 人死亡跳位、濒死轮询与存档恢复保持座次 | 7 | 通过 |
| test_seat_numbering | 无主公的非法开局不能任意选一个角色作为一号位 | 2 | 通过 |

## 失败明细

- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 使用者通过真实回合进入出牌阶段
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 正常结束前置回合
- [test_f4a_harvest_pool / 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡）] 使用者通过真实回合进入出牌阶段
