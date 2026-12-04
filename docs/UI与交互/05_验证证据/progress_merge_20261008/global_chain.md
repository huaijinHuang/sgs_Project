# 跨铁索牌的全场传导回归

- 依据：global chained state
- 执行命令：`run_global_chain_tests.gd`
- 结果：全部通过
- 套件数：5
- 用例数：78（通过 78，失败 0）
- 断言数：2887（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_chain_across_card_uses | 5 seats huosha on 2 conducts across separate chain cards | 86 | 通过 |
| test_chain_across_card_uses | 5 seats huosha on 5 conducts across separate chain cards | 86 | 通过 |
| test_chain_across_card_uses | 5 seats leisha on 2 conducts across separate chain cards | 86 | 通过 |
| test_chain_across_card_uses | 5 seats leisha on 5 conducts across separate chain cards | 86 | 通过 |
| test_chain_across_card_uses | 8 seats huosha on 2 conducts across separate chain cards | 167 | 通过 |
| test_chain_across_card_uses | 8 seats huosha on 5 conducts across separate chain cards | 167 | 通过 |
| test_chain_across_card_uses | 8 seats leisha on 2 conducts across separate chain cards | 167 | 通过 |
| test_chain_across_card_uses | 8 seats leisha on 5 conducts across separate chain cards | 167 | 通过 |
| test_f4a_chain_conduction | T46：新座次下固定基数、独立修正与真实事件先后（anchor=1 → [1,5,4,3,2]） | 51 | 通过 |
| test_f4a_chain_conduction | T47-A：真实属性伤害被完全防止时不启动传导也不重置（含未防止对照） | 30 | 通过 |
| test_f4a_chain_conduction | T47-A'：普通伤害（藤甲免疫普通杀）不启动传导——非属性防止证据 | 9 | 通过 |
| test_f4a_chain_conduction | T47-B：传导中间目标被完全防止（阶段夹具契约验证）→ 不重置且后续继续 | 33 | 通过 |
| test_f4a_chain_conduction | T47-C：传导中途阵亡触发终局 → 立即停止后续传导并完成技术收尾 | 20 | 通过 |
| test_f4a_chain_conduction | T51：回合／来源／最初目标互异，起点本人横置时首先检查本人（5 人 anchor=3） | 26 | 通过 |
| test_f4a_chain_conduction | T51：八人跨环对照（anchor=3 → [3,2,1,8,7,6,5,4]） | 9 | 通过 |
| test_f4a_chain_conduction | T52：初始目标实际受伤后救援失败阵亡且未终局 → 后续横置者仍按本批顺序受伤 | 23 | 通过 |
| test_f4a_chain_conduction | T53：中途受传导者救援失败阵亡但未终局 → 完整结算后继续，且保留原回合席位锚点 | 21 | 通过 |
| test_f4a_chain_conduction | T54：A 1 火伤→B 藤甲 2→C 1；A 藤甲原始 1 实际 2→后续 2（含白银狮子） | 25 | 通过 |
| test_f4a_chain_conduction | T54：来源酒增伤只作用于初始伤害，传导子伤害不得再次加（真实出牌流程） | 19 | 通过 |
| test_f4a_chain_conduction | T55：到达席位时检查当前连环状态（阶段夹具：启动后新增／解除横置均可验证） | 18 | 通过 |
| test_f4a_chain_conduction | T56-A：初始救援 NEED_INPUT 中导出并在新规则对象恢复，续跑与不中断对照一致 | 19 | 通过 |
| test_f4a_chain_conduction | T56-B：传导子救援 NEED_INPUT（初始者已死亡）中导出并恢复，续跑与对照一致 | 25 | 通过 |
| test_f4a_chain_conduction | T56-C：传导调度上下文与旧 schema 篡改一律原子拒绝，且原会话不变、不返回半载入对象 | 20 | 通过 |
| test_f4a_chain_conduction | T57：初始／中途死亡 × 终局／非终局对照；终局仅一次 GAME_FINISHED 且无后续伤害／询问 | 48 | 通过 |
| test_f4a_chain_conduction | Q03：启动事件只记录计划检查环，调度器只记录真实进度（不再有预填完成集合） | 34 | 通过 |
| test_f4a_chain_conduction | T58-A：Q04 子救援快照的范围内错位游标、归属键删除、现存错误父引用必须原子拒绝 | 114 | 通过 |
| test_f4a_chain_conduction | T58-B：Q05 初始救援快照的资格字段删除／类型错误／上下文不一致必须原子拒绝 | 104 | 通过 |
| test_f4a_chain_conduction | T58-C：Q06 固定上下文一致性——合法类型／枚举但上下文冲突必须原子拒绝 | 143 | 通过 |
| test_f3_basic_cards | 正常：杀→闪抵消无伤害；杀→未闪造成 1 点普通伤害（A 3.2 / 2.6） | 21 | 通过 |
| test_f3_basic_cards | 正常：火杀／雷杀分别造成火焰／雷电伤害（A 3.2 / 2.8） | 14 | 通过 |
| test_f3_basic_cards | 嵌套：火杀的属性伤害传导给其他横置角色并各自重置（A 2.11 / T7） | 14 | 通过 |
| test_f3_basic_cards | 边界：黑色雷杀被仁王盾免疫，不造成伤害（A 3.5.2） | 8 | 通过 |
| test_f3_basic_cards | 边界：杀受距离与每回合次数限制且不能指定自己（A 2.7 / 2.6 / 2.13） | 10 | 通过 |
| test_f3_basic_cards | 边界：闪只能被动打出，不产生主动使用动作（A 2.6 / 2.13 第 2 问） | 6 | 通过 |
| test_f3_basic_cards | 正常＋边界：桃回复 1 点且封顶；满体力不可使用（A 3.2 / 2.13 第 1 问） | 14 | 通过 |
| test_f3_basic_cards | 桃出牌仅限自己：他人受伤不生成目标，非法提交不改变状态（P-010） | 16 | 通过 |
| test_f3_basic_cards | 正常＋边界：酒增伤不回复体力且每回合限 1 次（A 3.2 / B 14.2） | 9 | 通过 |
| test_f3_basic_cards | 正常：增伤酒后下一张杀的伤害 +1（A 3.2 / B 14.2 / CONF-F3-002） | 10 | 通过 |
| test_f3_basic_cards | 嵌套：闪抵消后青龙偃月刀继续使用杀，内层杀先完整结算（A 3.5.1 / 2.12） | 13 | 通过 |
| test_f3_basic_cards | 嵌套：杀造成濒死后桃救援插入并恢复父结算（A 2.9 / 2.12） | 12 | 通过 |
| test_f3_tricks | T31/T34：南蛮逐目标无懈窗口从使用者起逆时针，且逐目标完整结算（A 2.6） | 16 | 通过 |
| test_f3_tricks | 5 人 AOE 20：响应消耗手牌并公开展示，未响应者受伤 | 33 | 通过 |
| test_f3_tricks | 5 人 AOE 42：响应消耗手牌并公开展示，未响应者受伤 | 33 | 通过 |
| test_f3_tricks | 8 人 AOE 20：响应消耗手牌并公开展示，未响应者受伤 | 57 | 通过 |
| test_f3_tricks | 8 人 AOE 42：响应消耗手牌并公开展示，未响应者受伤 | 57 | 通过 |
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
