# 完整目标动作候选回归

- 依据：B v1.3.13
- 执行命令：`run_complete_target_tests.gd`
- 结果：存在失败
- 套件数：7
- 用例数：107（通过 100，失败 7）
- 断言数：1479（失败 32）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_complete_action_targets | 5 人单目标牌 21：所有合法目标均有可见动作且可提交 | 6 | 通过 |
| test_complete_action_targets | 5 人单目标牌 2：所有合法目标均有可见动作且可提交 | 8 | 通过 |
| test_complete_action_targets | 5 人单目标牌 8：所有合法目标均有可见动作且可提交 | 8 | 通过 |
| test_complete_action_targets | 5 人单目标牌 17：所有合法目标均有可见动作且可提交 | 8 | 通过 |
| test_complete_action_targets | 5 人单目标牌 9：所有合法目标均有可见动作且可提交 | 6 | 通过 |
| test_complete_action_targets | 5 人单目标牌 46：所有合法目标均有可见动作且可提交 | 9 | 通过 |
| test_complete_action_targets | 5 人牌 34：完整多目标组合，最多 2 人 | 16 | 通过 |
| test_complete_action_targets | 5 人牌 21：完整多目标组合，最多 3 人 | 5 | **失败** |
| test_complete_action_targets | 5 人借刀：全部被借刀者与辅助杀目标组合 | 9 | **失败** |
| test_complete_action_targets | 8 人单目标牌 21：所有合法目标均有可见动作且可提交 | 6 | 通过 |
| test_complete_action_targets | 8 人单目标牌 2：所有合法目标均有可见动作且可提交 | 11 | 通过 |
| test_complete_action_targets | 8 人单目标牌 8：所有合法目标均有可见动作且可提交 | 11 | 通过 |
| test_complete_action_targets | 8 人单目标牌 17：所有合法目标均有可见动作且可提交 | 11 | 通过 |
| test_complete_action_targets | 8 人单目标牌 9：所有合法目标均有可见动作且可提交 | 6 | 通过 |
| test_complete_action_targets | 8 人单目标牌 46：所有合法目标均有可见动作且可提交 | 12 | 通过 |
| test_complete_action_targets | 8 人牌 34：完整多目标组合，最多 2 人 | 37 | 通过 |
| test_complete_action_targets | 8 人牌 21：完整多目标组合，最多 3 人 | 8 | **失败** |
| test_complete_action_targets | 8 人借刀：全部被借刀者与辅助杀目标组合 | 9 | **失败** |
| test_complete_action_targets | 自身与全体目标牌不会展开为任意目标 | 10 | 通过 |
| test_f2_actions | 杀的合法目标必须存活且距离不大于攻击范围（A 2.7 / 2.6） | 12 | 通过 |
| test_f2_actions | 杀不能指定自己（A 2.13 第 22 问） | 2 | 通过 |
| test_f2_actions | 杀每回合默认限 1 次（A 2.6 / 2.13 第 3 问） | 6 | 通过 |
| test_f2_actions | 攻击范围来自武器，距离上限取下限 1（A 2.7） | 5 | 通过 |
| test_f2_actions | 桃只能对已受伤角色使用（A 3.2 / 2.13 第 1 问） | 8 | 通过 |
| test_f2_actions | 闪只能在被杀指定时打出，不能主动使用（A 2.6 / 2.13 第 2 问） | 3 | 通过 |
| test_f2_actions | F3 同步：已实现效果生成合法动作；未注册效果处理器仍显式拒绝且不留部分状态（B 第 6 章） | 14 | 通过 |
| test_f2_actions | 杀被闪抵消后不产生伤害（A 3.2） | 13 | 通过 |
| test_f2_actions | 已阵亡角色不是杀与桃的合法目标（A 2.6） | 4 | 通过 |
| test_f2_actions | 阵亡角色不占距离间隔：中间角色阵亡后两侧存活角色距离 2→1 且杀目标合法（A 2.9 / 2.7） | 12 | 通过 |
| test_f2_actions | target_rule.range 被消费：范围改为 none 后超出攻击范围的目标变为合法（A 3.1 / 2.7） | 5 | 通过 |
| test_f2_actions | target_rule 数量区间被消费：count_max/count_min 改变目标数量合法性（A 2.6 / 3.1） | 5 | 通过 |
| test_f2_actions | target_rule.kind/requires 被消费：kind 与 wounded 要求改变桃的合法性（A 3.1 / 3.2） | 5 | 通过 |
| test_f2_actions | F3 同步：词表内 all_others 被接受；未登记词表 token 仍被显式拒绝且不留部分状态（B 第 6 章 / A 3.1） | 12 | 通过 |
| test_f2_actions | 救援候选由数据化标签与 target_rule 决定：杀不得因目标合法而成为救援牌（A 2.9 / 3.1） | 14 | 通过 |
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
| test_f3_tricks | T33：有效抵消只跳过当前目标的响应与牌效，下一目标独立开窗（A 2.6） | 14 | 通过 |
| test_f3_tricks | T31：非目标角色用无懈保护当前目标，只抵消该目标（A 2.6 / B 14.1） | 18 | 通过 |
| test_f3_tricks | T32/T35：反无懈抵消后原窗口续问且目标仍被询问出闪（A 2.6 / 3.3） | 12 | 通过 |
| test_f3_tricks | T35：顺序错误与非法／过期答复被拒绝且无副作用（A 2.6 / B 6、10） | 19 | 通过 |
| test_f3_tricks | T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5） | 22 | **失败** |
| test_f3_tricks | 规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5） | 9 | **失败** |
| test_f3_tricks | 铁索连环：正常横置两个目标；一张无懈只抵消其中一个（A 2.11 / B 14.1） | 15 | 通过 |
| test_f3_tricks | T36：主公在首个目标结算中阵亡后，后续 AOE 目标无新牌效（A 2.3 / B 14.4） | 27 | 通过 |
| test_f3_tricks | 正常：无中生有摸 2；顺手牵羊获得；过河拆桥弃置（A 3.3） | 22 | 通过 |
| test_f3_tricks | 正常：桃园结义全体回复；决斗轮流出杀且未打出者受伤（A 3.3） | 25 | 通过 |
| test_f3_tricks | 火攻展示与同花色弃置；五谷丰登逐目标窗口（A 3.3 / B 14.1） | 29 | 通过 |
| test_f3_tricks | 规范：五谷丰登亮出存活数张牌且每名角色各获得一张（A 3.3） | 8 | 通过 |
| test_f3_tricks | 规范：kind=self 的牌只能指定自己（A 3.1 / 3.9 第 2 条） | 4 | 通过 |
| test_f4a_halberd_targets | T45-0：逆时针座次契约（内核既有座次查询前置） | 3 | 通过 |
| test_f4a_halberd_targets | T45-A：最后手牌杀按使用者声明 1／2／3 个目标结算且不自动补齐（F4-I02） | 39 | 通过 |
| test_f4a_halberd_targets | T45-B：自身／重复／死亡／第四目标拒绝且零副作用 | 25 | 通过 |
| test_f4a_halberd_targets | T45-C：范围外目标与非最后手牌多目标拒绝 | 17 | 通过 |
| test_f4a_halberd_targets | T45-D：预览与提交共用目标校验且预览无副作用（B 16.3） | 14 | 通过 |
| test_f4a_halberd_targets | T45-E：非席位 1／跨环／不同点击排列的杀多目标座次规范化（AUD-F4A-Q01） | 54 | 通过 |
| test_f4a_halberd_targets | T45-F：普通／火／雷杀多目标规范化一致且属性正确 | 30 | 通过 |
| test_f4a_halberd_targets | T45-G：结算顺序改变后续结算（终局截断后续目标；A 2.6 第 5 步 / B 14.4） | 22 | 通过 |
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
| test_f4b_snapshot | F4-R01 real runtime restore: borrowed_sword | 3 | **失败** |
| test_f4b_snapshot | F4-R01 real runtime restore: chain | 19 | 通过 |
| test_f4b_snapshot | F4-R01 real runtime restore: dual_sword | 19 | 通过 |
| test_f4b_snapshot | F4-R01 completed child result remains available after stack pop and handler sharing retained | 39 | 通过 |
| test_f4b_snapshot | F4-R01 real victory CLEANUP and FINISHED restoration, no repeated game effects/events | 18 | 通过 |
| test_f4b_snapshot | F4-R01 budget yields and empty-stack next-turn handoff preserve deterministic continuation | 28 | 通过 |
| test_f4b_snapshot | F4-R01 malformed schema, graph, counters, pending dependencies and content rejected atomically | 42 | 通过 |
| test_f4b_snapshot | F4-R01 typed JSON file, full session replacement and clear I/O failures | 9 | 通过 |
| test_f4b_snapshot | F4-L01 twenty create/load/close cycles return objects and report memory trend | 21 | 通过 |
| test_f6_ai | configuration rejects unknown difficulty and invalid delays | 7 | 通过 |
| test_f6_ai | three tiers protect publicly known ally including group attacks | 3 | 通过 |
| test_f6_ai | normal chooses wounded enemy rather than lowest card or seat | 1 | 通过 |
| test_f6_ai | quality tiers retain defensive card during discard | 3 | 通过 |
| test_f6_ai | public lord attacks infer tendency exactly once and persist | 5 | 通过 |
| test_f6_ai | hard tendency changes target preference using only public evidence | 1 | 通过 |
| test_f6_ai | own high-rank pin dian and public harvest value | 2 | 通过 |
| test_f6_ai | rescue friends and self, pass enemy or unknown rescue | 3 | 通过 |
| test_f6_ai | unsupported mode, wrong observer and unknown request fail explicitly | 3 | 通过 |
| test_f6_ai | controller snapshot tampering fails atomically | 19 | 通过 |
| test_f6_ai | secret identity changes do not change visible decisions | 3 | 通过 |
| test_f6_ai | registry preserves policy and rejects unknown AI | 4 | 通过 |
| test_f6_ai | nonblocking display delay leaves rules and input deterministic | 6 | 通过 |
| test_f6_ai | live wait snapshot resets wallclock and restores beliefs | 6 | 通过 |
| test_f6_ai | saved AI cursor and belief seats are checked against the restored session | 2 | 通过 |
| test_f6_ai | chain flags use the actual public array and exact discard counts | 3 | 通过 |
| test_f6_ai | unknown opposing card faces cannot affect projected AI decisions | 3 | 通过 |
| test_f6_ai | target option confirmation and judgment stay within visible candidates | 5 | 通过 |
| test_f6_ai | spy preserves the lord before duel and attacks lord in the final duel | 2 | 通过 |

## 失败明细

- [test_complete_action_targets / 5 人牌 21：完整多目标组合，最多 3 人] 所有合法单人及多目标组合恰好出现一次（期望 ["[2, 3, 4]", "[2, 3, 5]", "[2, 3]", "[2, 4, 5]", "[2, 4]", "[2, 5]", "[2]", "[3, 4, 5]", "[3, 4]", "[3, 5]", "[3]", "[4, 5]", "[4]", "[5]"]，实际 ["[2]", "[3]", "[4]", "[5]"]）
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 5 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人牌 21：完整多目标组合，最多 3 人] 所有合法单人及多目标组合恰好出现一次（期望 ["[2, 3, 4]", "[2, 3, 5]", "[2, 3, 6]", "[2, 3, 7]", "[2, 3, 8]", "[2, 3]", "[2, 4, 5]", "[2, 4, 6]", "[2, 4, 7]", "[2, 4, 8]", "[2, 4]", "[2, 5, 6]", "[2, 5, 7]", "[2, 5, 8]", "[2, 5]", "[2, 6, 7]", "[2, 6, 8]", "[2, 6]", "[2, 7, 8]", "[2, 7]", "[2, 8]", "[2]", "[3, 4, 5]", "[3, 4, 6]", "[3, 4, 7]", "[3, 4, 8]", "[3, 4]", "[3, 5, 6]", "[3, 5, 7]", "[3, 5, 8]", "[3, 5]", "[3, 6, 7]", "[3, 6, 8]", "[3, 6]", "[3, 7, 8]", "[3, 7]", "[3, 8]", "[3]", "[4, 5, 6]", "[4, 5, 7]", "[4, 5, 8]", "[4, 5]", "[4, 6, 7]", "[4, 6, 8]", "[4, 6]", "[4, 7, 8]", "[4, 7]", "[4, 8]", "[4]", "[5, 6, 7]", "[5, 6, 8]", "[5, 6]", "[5, 7, 8]", "[5, 7]", "[5, 8]", "[5]", "[6, 7, 8]", "[6, 7]", "[6, 8]", "[6]", "[7, 8]", "[7]", "[8]"]，实际 ["[2]", "[3]", "[4]", "[5]", "[6]", "[7]", "[8]"]）
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_complete_action_targets / 8 人借刀：全部被借刀者与辅助杀目标组合] 每个借刀组合可预览
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 对席位 2 使用借刀应被接受
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 命令生效后应询问被借刀者是否对已声明目标使用杀（P-007 变更 5 第 3 条）（期望 [2]，实际 []）
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 未使用杀应把其武器交给借刀使用者（期望 1，实际 0）
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 被借刀者的武器应进入借刀使用者手牌
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 武器实体应移动到借刀使用者手牌区（期望 zone:hand:1，实际 zone:equipment:2）
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 使用借刀应被接受
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 借刀命令的单一作用域应被标记为已抵消（P-007 变更 5 第 2 条）
- [test_f3_tricks / T38：借刀未被抵消时不出杀只转移武器；被无懈后不出杀也不交武器（A 3.3 / B 14.5）] 借刀的无懈窗口应从其使用者起问（P-007 变更 4 第 5 条）（期望 1，实际 -1）
- [test_f3_tricks / 规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5）] 使用借刀应被接受
- [test_f3_tricks / 规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5）] 应询问被借刀者是否使用杀（期望 [2]，实际 []）
- [test_f3_tricks / 规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5）] 被借刀者使用杀后应产生标准杀结算帧（A 3.3 / P-007 变更 5 第 3 条）（期望 1，实际 0）
- [test_f3_tricks / 规范：借刀命令下使用杀应走标准杀与闪响应（A 3.3 / P-007 变更 5）] 该杀应产生闪响应询问（验收用例「有效出杀可被闪」）（期望 1，实际 0）
- [test_f4b_snapshot / F4-R01 real runtime restore: borrowed_sword] preparation answer: { "ok": false, "error": "借刀杀人的提交目标不在本次动作候选内（A 3.3 / B 14.5）" }
- [test_f4b_snapshot / F4-R01 real runtime restore: borrowed_sword] required nested boundary reached: borrowed_sword
