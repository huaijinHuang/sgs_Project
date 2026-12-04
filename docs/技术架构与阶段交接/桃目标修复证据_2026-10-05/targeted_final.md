# P-010 桃目标修复定向回归

- 依据：A v1.10 + P-010 v1.0 / B v1.3.10
- 执行命令：`run_tao_self_tests.gd`
- 结果：全部通过
- 套件数：5
- 用例数：75（通过 75，失败 0）
- 断言数：929（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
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
| test_f2_damage_dying | 伤害结算流程与时机顺序（A 2.8：BEFORE_CAUSE → BEFORE_RECEIVE → 扣减 → AFTER_RECEIVE） | 10 | 通过 |
| test_f2_damage_dying | 伤害来源可以是无来源，且不产生击杀奖惩（A 2.8 / 2.9） | 5 | 通过 |
| test_f2_damage_dying | 体力值可以低于 0，且需要累计回复到 1 才脱离濒死（A 2.8 / 2.9） | 4 | 通过 |
| test_f2_damage_dying | 同一救援者在未救回前被连续询问（A 2.9 第 3 条 / 2.13 第 39 问） | 18 | 通过 |
| test_f2_damage_dying | 只有放弃或无法继续救援才询问下一位（A 2.9 第 3 条） | 8 | 通过 |
| test_f2_damage_dying | 任何角色均可使用桃救援濒死角色（A 2.9 第 2 条） | 8 | 通过 |
| test_f2_damage_dying | 无人救回时角色阵亡（A 2.9 第 4 条） | 4 | 通过 |
| test_f2_damage_dying | 回复体力不可超过体力上限（A 2.8） | 4 | 通过 |
| test_f2_damage_dying | 部分回复但未脱离濒死时继续询问下一批救援者（A 2.9） | 5 | 通过 |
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
| test_f4b_snapshot | F4-R01 malformed schema, graph, counters, pending dependencies and content rejected atomically | 40 | 通过 |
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
