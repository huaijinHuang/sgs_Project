# F6 random baseline regression with old F5/F6 files

- 依据：A v1.10 / B v1.3.8 / old policy and rule baselines unchanged
- 执行命令：`run_f6_random_regression.gd`
- 结果：全部通过
- 套件数：35
- 用例数：371（通过 371，失败 0）
- 断言数：6687（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_card_model | 合法重复牌面被接受（A 3.8 C12 / U-15） | 5 | 通过 |
| test_card_model | 宝物牌无花色无点数，且定义不含装备位与攻击范围（TR-10 / 3.6.3） | 51 | 通过 |
| test_card_model | 引用未定义牌名的实体牌被拒绝（C14） | 2 | 通过 |
| test_card_model | 重复实体 ID 被拒绝（C12a / GAP-006） | 2 | 通过 |
| test_card_model | 非法花色记号的实体牌被拒绝（C14） | 4 | 通过 |
| test_card_model | 非法牌名定义被拒绝（D1/D3/D5） | 5 | 通过 |
| test_content_validator | 160 张牌表通过全部 C1–C16 校验（A 3.8） | 36 | 通过 |
| test_content_validator | 牌名定义通过全部 D1–D8 校验（B 第 4 章） | 17 | 通过 |
| test_content_validator | 缺少一张牌时 C1 失败（A 3.8 C1） | 2 | 通过 |
| test_content_validator | 花色张数不平衡时 C10 失败（A 3.8 C10） | 3 | 通过 |
| test_content_validator | 牌名数量不符时 C11 失败（A 3.8 C11） | 3 | 通过 |
| test_content_validator | 牌面与 3.7 一览表不符时 C12b 失败（A 3.8 C12 / 3.7） | 2 | 通过 |
| test_content_validator | 重复牌面数量不符时被拒绝（A 3.8 C12） | 3 | 通过 |
| test_content_validator | 基础牌堆混入宝物牌时 C13 失败（A 3.6.1） | 2 | 通过 |
| test_content_validator | EX 来源标记不符时 C16 失败（附录 C.5） | 3 | 通过 |
| test_content_validator | 定义契约不满足时 D5/D7 失败（B 第 4 章 / A 3.1） | 4 | 通过 |
| test_content_validator | 正式入口拒绝测试内容（B 第 5 章 create_session） | 3 | 通过 |
| test_content_validator | 牌表校验失败时拒绝开局（A 3.8 / 7.6） | 4 | 通过 |
| test_zone_move | 合法单张移动后两侧区域与实体记录一致 | 13 | 通过 |
| test_zone_move | 合法批量移动保持顺序且两侧一致 | 7 | 通过 |
| test_zone_move | 主牌堆→手牌移动后手牌数正确 | 3 | 通过 |
| test_zone_move | 非法来源区域被拒绝 | 1 | 通过 |
| test_zone_move | 非法目标区域被拒绝 | 1 | 通过 |
| test_zone_move | 实体牌不在来源区域时被拒绝 | 1 | 通过 |
| test_zone_move | 同一请求内重复指定实体牌时被拒绝 | 1 | 通过 |
| test_zone_move | 来源与目标区域相同时被拒绝 | 1 | 通过 |
| test_zone_move | 空移动请求被拒绝 | 1 | 通过 |
| test_zone_move | 不存在的实体牌被拒绝 | 1 | 通过 |
| test_zone_move | 批量请求含非法项时整体拒绝且不留下部分修改 | 5 | 通过 |
| test_zone_move | 装备位已占用且未允许顶替时被拒绝 | 4 | 通过 |
| test_zone_move | 装备同类型顶替时旧装备进入弃牌堆 | 8 | 通过 |
| test_treasure_isolation | 装备牌置入宝物区被拒绝（TR-01 / U-11） | 4 | 通过 |
| test_treasure_isolation | 宝物牌置入装备区被拒绝（TR-02 / U-12） | 4 | 通过 |
| test_treasure_isolation | 宝物区无容量上限，叠加多张不顶替（TR-05 / U-13） | 16 | 通过 |
| test_treasure_isolation | 手牌区宝物计入手牌数并可被弃置（TR-09 / TR-18 / U-16） | 9 | 通过 |
| test_treasure_isolation | 装备区四个槽位各限一张 | 5 | 通过 |
| test_treasure_isolation | 判定区只接受延时锦囊 | 4 | 通过 |
| test_treasure_isolation | 宝物区与装备区互不影响（TR-03 / TR-04） | 6 | 通过 |
| test_invariants | 开局状态满足一牌一区与区域一致性 | 8 | 通过 |
| test_invariants | 多次合法移动后不变量仍成立 | 6 | 通过 |
| test_invariants | 任何变更后牌张守恒 | 9 | 通过 |
| test_invariants | 被拒请求不改变状态签名 | 4 | 通过 |
| test_rng_shuffle | 同种子两次洗牌结果一致（U-05 / DT-04） | 4 | 通过 |
| test_rng_shuffle | 不同种子产生不同洗牌结果 | 2 | 通过 |
| test_rng_shuffle | 洗牌保持元素多重集不变 | 3 | 通过 |
| test_rng_shuffle | 随机状态可快照与恢复 | 4 | 通过 |
| test_rng_shuffle | 规则源码不使用全局随机与不确定来源（DT-02 / DT-03） | 3 | 通过 |
| test_rng_shuffle | outer display and measurement clock exemption never allows rule/AI clocks or global RNG | 5 | 通过 |
| test_deck_flow | 开局主牌堆 160 张、弃牌堆 0 张 | 3 | 通过 |
| test_deck_flow | 开局洗牌经 RngService 并写日志（DK-03 / DK-04） | 9 | 通过 |
| test_deck_flow | 摸牌从主牌堆顶依次取牌 | 7 | 通过 |
| test_deck_flow | 主牌堆耗尽时弃牌堆重洗入主牌堆（U-06 / T8） | 11 | 通过 |
| test_deck_flow | 两堆皆空时摸牌不产生牌且不报错（U-07 / DK-06） | 9 | 通过 |
| test_deck_flow | 跨越牌堆耗尽边界摸牌 | 11 | 通过 |
| test_deck_flow | 洗牌事件记录洗牌前后的张数（DK-04） | 7 | 通过 |
| test_determinism | 同种子同操作序列得到相同状态与随机状态（DT-04） | 5 | 通过 |
| test_determinism | 同种子两次运行的事件日志逐行一致（R-02 子集） | 3 | 通过 |
| test_determinism | 不同种子产生不同的洗牌顺序 | 2 | 通过 |
| test_f2_turn_flow | 开局装配：身份/阵营/主公体力加成/起始手牌（A 2.2 / 5.2.3） | 37 | 通过 |
| test_f2_turn_flow | 六阶段按 准备→判定→摸牌→出牌→弃牌→结束 推进（A 2.5 / FR-03） | 22 | 通过 |
| test_f2_turn_flow | 准备阶段与结束阶段不做事，只提供时机（A 2.5） | 5 | 通过 |
| test_f2_turn_flow | 摸牌阶段从主牌堆摸 2 张（A 2.5） | 6 | 通过 |
| test_f2_turn_flow | 回合按逆时针交给下一名存活角色（A 5.2.3 / 2.2） | 5 | 通过 |
| test_f2_turn_flow | 弃牌阶段弃至手牌数等于当前体力值（A 2.5 / 2.13 第 19 问） | 18 | 通过 |
| test_f2_turn_flow | 正式入口拒绝测试置景参数并使用随机身份分配（B 第 9 章 / GAP-008） | 18 | 通过 |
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
| test_f2_actions | 救援候选由数据化标签与 target_rule 决定：杀不得因目标合法而成为救援牌（A 2.9 / 3.1） | 8 | 通过 |
| test_f2_damage_dying | 伤害结算流程与时机顺序（A 2.8：BEFORE_CAUSE → BEFORE_RECEIVE → 扣减 → AFTER_RECEIVE） | 10 | 通过 |
| test_f2_damage_dying | 伤害来源可以是无来源，且不产生击杀奖惩（A 2.8 / 2.9） | 5 | 通过 |
| test_f2_damage_dying | 体力值可以低于 0，且需要累计回复到 1 才脱离濒死（A 2.8 / 2.9） | 4 | 通过 |
| test_f2_damage_dying | 同一救援者在未救回前被连续询问（A 2.9 第 3 条 / 2.13 第 39 问） | 18 | 通过 |
| test_f2_damage_dying | 只有放弃或无法继续救援才询问下一位（A 2.9 第 3 条） | 8 | 通过 |
| test_f2_damage_dying | 任何角色均可使用桃救援濒死角色（A 2.9 第 2 条） | 8 | 通过 |
| test_f2_damage_dying | 无人救回时角色阵亡（A 2.9 第 4 条） | 4 | 通过 |
| test_f2_damage_dying | 回复体力不可超过体力上限（A 2.8） | 4 | 通过 |
| test_f2_damage_dying | 部分回复但未脱离濒死时继续询问下一批救援者（A 2.9） | 5 | 通过 |
| test_f2_death_victory | 死亡结算顺序与事件次序（A 2.9 六步） | 10 | 通过 |
| test_f2_death_victory | 任何角色杀死反贼，击杀者摸 3 张牌（A 2.9 / 2.13 第 17 问） | 7 | 通过 |
| test_f2_death_victory | 主公杀死忠臣：弃置所有手牌、装备区与宝物区的牌（A 2.13 第 16 问） | 9 | 通过 |
| test_f2_death_victory | 身份牌在阵亡时翻开（A 2.2） | 4 | 通过 |
| test_f2_death_victory | 存活阵营集合仅主公阵营 → 主公阵营胜（A 2.3 判定表第 1 行） | 7 | 通过 |
| test_f2_death_victory | 主公阵亡且存活阵营恰为内奸阵营 → 内奸阵营胜（A 2.3 判定表第 3 行） | 5 | 通过 |
| test_f2_death_victory | 主公阵亡的其余情形 → 反贼阵营胜（A 2.3 判定表第 4 行） | 5 | 通过 |
| test_f2_death_victory | 经典身份局判定表四行与全员阵亡（A 2.3；5 人与 8 人） | 18 | 通过 |
| test_f2_death_victory | T7 主公与最后一名反贼同时阵亡判反贼胜（A 附录 T7） | 4 | 通过 |
| test_f2_death_victory | 游戏开始时不判定胜负，只有完成阵亡结算后才判定（A 2.3） | 6 | 通过 |
| test_f2_resolution | 嵌套濒死：新濒死先完整结算，再恢复原濒死询问（A 2.12 / T1） | 18 | 通过 |
| test_f2_resolution | 插入结算期间父帧的步骤与游标保持不变（B 第 4 章） | 15 | 通过 |
| test_f2_resolution | 结算帧的游标状态可序列化且不含闭包/协程/节点引用（B 第 4 章） | 65 | 通过 |
| test_f2_resolution | 非法/重复/过期答复不得改变状态、随机状态或事件日志（B 第 5/6/10 章） | 20 | 通过 |
| test_f2_resolution | 请求所依赖的状态变化后，旧答复按过期拒绝（B 第 10 章） | 7 | 通过 |
| test_f2_resolution | 同种子同输入得到完全一致的状态签名与事件日志（DT-04） | 6 | 通过 |
| test_f2_resolution | 黄金路径整段重放：同种子同输入状态与日志一致 | 5 | 通过 |
| test_f2_resolution | 不同种子产生不同的状态与日志（DT-01 / DT-02） | 2 | 通过 |
| test_f2_resolution | 单步推进与整段推进得到一致状态（调试单步接口） | 2 | 通过 |
| test_f2_resolution | 每个阶段的阶段结束时机恰好记录一次（A 2.5） | 9 | 通过 |
| test_f2_resolution | 结算栈内每帧的父帧 ID 都指向仍存在的帧（B 第 4 章） | 62 | 通过 |
| test_f2_resolution | 观察者投影不得泄露他人手牌候选（B 第 4 章） | 25 | 通过 |
| test_f3_basic_cards | 正常：杀→闪抵消无伤害；杀→未闪造成 1 点普通伤害（A 3.2 / 2.6） | 21 | 通过 |
| test_f3_basic_cards | 正常：火杀／雷杀分别造成火焰／雷电伤害（A 3.2 / 2.8） | 14 | 通过 |
| test_f3_basic_cards | 嵌套：火杀的属性伤害传导给其他横置角色并各自重置（A 2.11 / T7） | 14 | 通过 |
| test_f3_basic_cards | 边界：黑色雷杀被仁王盾免疫，不造成伤害（A 3.5.2） | 8 | 通过 |
| test_f3_basic_cards | 边界：杀受距离与每回合次数限制且不能指定自己（A 2.7 / 2.6 / 2.13） | 10 | 通过 |
| test_f3_basic_cards | 边界：闪只能被动打出，不产生主动使用动作（A 2.6 / 2.13 第 2 问） | 6 | 通过 |
| test_f3_basic_cards | 正常＋边界：桃回复 1 点且封顶；满体力不可使用（A 3.2 / 2.13 第 1 问） | 14 | 通过 |
| test_f3_basic_cards | 正常＋边界：酒增伤不回复体力且每回合限 1 次（A 3.2 / B 14.2） | 9 | 通过 |
| test_f3_basic_cards | 正常：增伤酒后下一张杀的伤害 +1（A 3.2 / B 14.2 / CONF-F3-002） | 10 | 通过 |
| test_f3_basic_cards | 嵌套：闪抵消后青龙偃月刀继续使用杀，内层杀先完整结算（A 3.5.1 / 2.12） | 13 | 通过 |
| test_f3_basic_cards | 嵌套：杀造成濒死后桃救援插入并恢复父结算（A 2.9 / 2.12） | 12 | 通过 |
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
| test_f3_equipment | 正常：22 张装备牌的槽位与攻击范围与数据一致（A 3.5 / 2.7） | 145 | 通过 |
| test_f3_equipment | 边界：同类型装备顶替，旧装备进弃牌堆（A 2.4 / 2.5） | 65 | 通过 |
| test_f3_equipment | 边界：宝物不能进装备区、装备不能进宝物区（TR-01 / TR-02） | 4 | 通过 |
| test_f3_equipment | 正常：使用诸葛连弩置入装备区且出杀无次数限制（A 2.5 / 3.5.1） | 13 | 通过 |
| test_f3_equipment | 边界：仁王盾免疫黑色杀、不免疫红色杀（A 3.5.2） | 13 | 通过 |
| test_f3_equipment | 正常＋边界：藤甲免疫普通杀与南蛮；火焰伤害 +1（A 3.5.2） | 18 | 通过 |
| test_f3_equipment | 正常：白银狮子把大于 1 的伤害防止为 1（A 3.5.2） | 7 | 通过 |
| test_f3_equipment | 正常：古锭刀对无手牌目标造成 2 点伤害（A 3.5.1） | 8 | 通过 |
| test_f3_equipment | 正常：加一马／减一马按定义修正距离（A 2.7 / 3.5.3） | 12 | 通过 |
| test_f3_equipment | 正常＋边界：八卦阵判定红色视为闪、黑色仍需出闪（A 3.5.2） | 18 | 通过 |
| test_f3_equipment | 正常：贯石斧弃两张牌令被闪抵消的杀仍造成伤害（A 3.5.1） | 12 | 通过 |
| test_f3_equipment | 正常：雌雄双股剑异性别目标二选一（A 3.5.1） | 9 | 通过 |
| test_f3_equipment | 正常：寒冰剑弃两张牌防止伤害；麒麟弓弃置坐骑（A 3.5.1） | 20 | 通过 |
| test_f3_equipment | 规范：青釭剑无视防具，黑色杀应命中仁王盾目标（A 3.5.1） | 9 | 通过 |
| test_f3_equipment | 规范：方天画戟最后手牌杀由使用者声明 3 个合法目标并全部结算（A v1.9 3.5.1 / B 15.2） | 34 | 通过 |
| test_f3_equipment | 规范：方天画戟适用于火杀／雷杀且受最后手牌与 +2 上限约束（A 3.1 / 3.5.1） | 48 | 通过 |
| test_f3_equipment | 边界：雌雄双股剑无手牌目标只剩令使用者摸牌，空弃牌答复被拒绝（AUD-F3-Q02） | 33 | 通过 |
| test_f3_equipment | 正常：雌雄双股剑目标弃一张手牌，使用者不摸牌（A 3.5.1 / AUD-F3-Q02） | 20 | 通过 |
| test_f3_treasure_judgment_pindian | 正常＋边界：宝物区无上限不顶替、类型隔离、无花色点数（TR-01/05/10） | 16 | 通过 |
| test_f3_treasure_judgment_pindian | 正常：判定自然翻出牌堆顶并由调用者读取结果（A 2.10） | 10 | 通过 |
| test_f3_treasure_judgment_pindian | 边界：改判替换判定牌并重走走查流程（A 2.10 第 2 步） | 10 | 通过 |
| test_f3_treasure_judgment_pindian | 正常：宝物判定由判定对象选定花色与点数且不改宝物本体（A 3.6.6） | 14 | 通过 |
| test_f3_treasure_judgment_pindian | 边界：宝物判定的非法花色／越界点数被拒绝且无副作用（A 3.6.6） | 9 | 通过 |
| test_f3_treasure_judgment_pindian | 正常：拼点点数比较与并列全员没赢，结果只有 WIN／NOT_WIN（A 2.11） | 19 | 通过 |
| test_f3_treasure_judgment_pindian | 正常＋边界：宝物拼点规则（A 3.6.7） | 15 | 通过 |
| test_f3_treasure_judgment_pindian | T37/S-05：拼点全提交前遮蔽、全部提交后一次性揭示（B 14.6） | 27 | 通过 |
| test_f3_treasure_judgment_pindian | S-04：拼点中断恢复保留私有提交且不重问已提交者（B 14.6） | 19 | 通过 |
| test_f3_treasure_judgment_pindian | 边界：已阵亡的拼点参与者被跳过（A 2.9） | 8 | 通过 |
| test_f3_treasure_judgment_pindian | 边界：拼点非法／重复答复被拒绝且不改变提交（B 14.6） | 13 | 通过 |
| test_f3_treasure_judgment_pindian | 规范：拼点面朝下移牌的 ZONE_MOVE 遮蔽实体关联（P-007 变更 6 第 6 条） | 7 | 通过 |
| test_f3_resolution | S-01：闪电传递不改写原使用者锚点，跨轮窗口仍从其起问（A 3.4 / B 14.1） | 18 | 通过 |
| test_f3_resolution | S-01：闪电原使用者阵亡后锚点保留、从其下家存活者起问（B 14.1） | 9 | 通过 |
| test_f3_resolution | T39/T40：负体力连续酒自救不限次数且不占增伤额度（A 3.2 / B 14.2） | 19 | 通过 |
| test_f3_resolution | T41：已增伤后自救不改标记，第二次增伤仍被拒绝（B 14.2） | 15 | 通过 |
| test_f3_resolution | T42：自救插入结算后恢复同一救援上下文；非法救他人被拒绝（B 14.2） | 24 | 通过 |
| test_f3_resolution | S-02：非法／未来作用域答复无副作用且候选与提交共用校验（B 14.1） | 25 | 通过 |
| test_f3_resolution | S-02：无懈 one_effect 词表与内容版本一致（B 14.1 / 交接单 S-02） | 12 | 通过 |
| test_f3_resolution | P-007/T4：乐不思蜀的无懈窗口在判定阶段建立并跳过出牌阶段（A 2.5 / 2.12 T4） | 18 | 通过 |
| test_f3_resolution | P-007/T4：兵粮寸断判定未通过时跳过摸牌阶段（A 2.5 / 3.4） | 17 | 通过 |
| test_f3_resolution | P-007：零牌主公惩罚只有一条摘要且总数为 0（B 14.3） | 11 | 通过 |
| test_f3_resolution | P-007：终局收尾只记录一次 GAME_FINISHED 且幂等（B 14.4） | 12 | 通过 |
| test_f3_resolution | S-04：目标响应期间插入结算后父帧游标不变且重新询问（B 第 4、6 章） | 22 | 通过 |
| test_session_lifecycle | F4-L01-A：20次丢弃会话，帧／服务／handler／技能实例不得保留内核 | 400 | 通过 |
| test_session_lifecycle | F4-L01-B：20次真实终局保留结果与日志，丢弃后自动回收 | 240 | 通过 |
| test_session_lifecycle | F4-L01-C：20次待答关闭幂等，旧请求／旧帧不得继续执行，牌区及日志保留 | 460 | 通过 |
| test_session_lifecycle | F4-L01-D：20次真实待答快照恢复替换，旧对象回收且新对象可继续答复 | 320 | 通过 |
| test_session_lifecycle | F4-L01-E：20轮早拒绝／重建后拒绝均无内部对象增长，原会话不变 | 402 | 通过 |
| test_session_lifecycle | F4-L01-F：20次同一会话外壳重新装配，旧内核／状态释放且新会话可推进 | 140 | 通过 |
| test_session_lifecycle | F4-L01-G：外部持有全部帧／服务／技能句柄不得延长宿主寿命 | 69 | 通过 |
| test_f4a_judgment_no_result | T43-A：两堆皆空时乐不思蜀判定无结果，不跳过出牌阶段 | 18 | 通过 |
| test_f4a_judgment_no_result | T43-B：两堆皆空时兵粮寸断判定无结果，不跳过摸牌阶段 | 16 | 通过 |
| test_f4a_judgment_no_result | T43-C：两堆皆空时闪电判定无结果，不造成伤害也不传递 | 24 | 通过 |
| test_f4a_judgment_no_result | T44-A：两堆皆空时八卦阵判定无结果，不获得虚拟闪并继续正常闪响应 | 16 | 通过 |
| test_f4a_judgment_no_result | T44-B：主牌堆空而弃牌堆非空时先重洗，再正常判定 | 14 | 通过 |
| test_f4a_halberd_targets | T45-0：逆时针座次契约（内核既有座次查询前置） | 3 | 通过 |
| test_f4a_halberd_targets | T45-A：最后手牌杀按使用者声明 1／2／3 个目标结算且不自动补齐（F4-I02） | 39 | 通过 |
| test_f4a_halberd_targets | T45-B：自身／重复／死亡／第四目标拒绝且零副作用 | 25 | 通过 |
| test_f4a_halberd_targets | T45-C：范围外目标与非最后手牌多目标拒绝 | 17 | 通过 |
| test_f4a_halberd_targets | T45-D：预览与提交共用目标校验且预览无副作用（B 16.3） | 14 | 通过 |
| test_f4a_halberd_targets | T45-E：非席位 1／跨环／不同点击排列的杀多目标座次规范化（AUD-F4A-Q01） | 54 | 通过 |
| test_f4a_halberd_targets | T45-F：普通／火／雷杀多目标规范化一致且属性正确 | 30 | 通过 |
| test_f4a_halberd_targets | T45-G：结算顺序改变后续结算（终局截断后续目标；A 2.6 第 5 步 / B 14.4） | 22 | 通过 |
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
| test_f4a_dual_sword | T48-A：使用者不发动时不得向目标发任何询问 | 12 | 通过 |
| test_f4a_dual_sword | T48-B：目标二选一 can_pass=false，伪造 pass 与空选项被拒绝且零副作用 | 17 | 通过 |
| test_f4a_dual_sword | T48-C：无手牌目标只有摸牌选项，禁止空弃与弃牌分支 | 11 | 通过 |
| test_f4a_dual_sword | T48-D：显式摸牌选项、先技能后闪且未答复保持等待 | 13 | 通过 |
| test_f4a_dual_sword | T48-E：选择弃牌时必须恰弃一张且不可空弃或选候选外的牌 | 22 | 通过 |
| test_f4a_harvest_pool | T49-A：专属池唯一、标签一致，当前目标可选非最小 ID 并被执行 | 28 | 通过 |
| test_f4a_harvest_pool | T49-B：外来处理区牌与已取得的牌被拒绝且零副作用 | 14 | 通过 |
| test_f4a_harvest_pool | T50-A：被有效抵消的目标不询问选牌 | 17 | 通过 |
| test_f4a_harvest_pool | T49-C：剩余亮出牌清理恰好一次并清除标签 | 16 | 通过 |
| test_f4a_harvest_pool | T50-B：等待选牌时保存并在新规则对象中恢复，续跑结果与未中断一致 | 34 | 通过 |
| test_f4a_harvest_pool | T50-C：池成员／标签／区域冲突的快照必须被拒绝且不返回半载入对象 | 12 | 通过 |
| test_f4a_input_protocol | F4-I04-A：请求携带会话 ID／协议版本／payload 白名单 | 10 | 通过 |
| test_f4a_input_protocol | F4-I04-B：跨会话与协议不匹配必须拒绝且零副作用 | 6 | 通过 |
| test_f4a_input_protocol | F4-I04-C：未来修订与 based_on_revision／revision 冲突必须拒绝 | 8 | 通过 |
| test_f4a_input_protocol | F4-I04-D：白名单外字段与客户端指定权威序号必须拒绝 | 6 | 通过 |
| test_f4a_input_protocol | F4-I04-E：重复提交、旧请求 ID、错误席位与依赖已变必须零副作用拒绝 | 9 | 通过 |
| test_f4a_input_protocol | F4-I04-F：输入序号由权威端分配，预览无副作用且与提交同源 | 7 | 通过 |
| test_f4a_input_protocol | F4-I05：请求种类覆盖（选将未实现不计）与白名单完整性 | 13 | 通过 |
| test_f4a_frame_codec | DEF-04-A：EFFECT_CHOICE 为独立枚举且不再借用 PHASE，既有序号不变 | 15 | 通过 |
| test_f4a_frame_codec | DEF-04-B：EFFECT_CHOICE 帧导出／独立重建往返一致 | 15 | 通过 |
| test_f4a_frame_codec | DEF-04-C：未知类型与 schema 冲突必须拒绝 | 6 | 通过 |
| test_f4a_frame_codec | DEF-04-D：含无法重建的活对象状态的帧必须明确拒绝（不伪造状态） | 4 | 通过 |
| test_f4a_frame_codec | DEF-04-E：白名单内每个帧类型都有 schema 与重建脚本 | 7 | 通过 |
| test_f4b_control_records | F4-O01-A observer authorization, complete card faces and detached copies | 13 | 通过 |
| test_f4b_control_records | F4-O01-B half-submitted pin dian: AI, spectator, request, log and projection secrecy | 21 | 通过 |
| test_f4b_control_records | F4-I05 SelectionModel shared readonly preview and player waiting | 9 | 通过 |
| test_f4b_control_records | F4-I05 baseline handles all current request types and unknown requests fail explicitly | 16 | 通过 |
| test_f4b_control_records | F4-R02 runner accepted inputs, request dependencies, authoritative replay without AI | 33 | 通过 |
| test_f4b_control_records | F4-R02 rejected attempts stay outside authoritative record and preserve all summaries | 10 | 通过 |
| test_f4b_control_records | F4-R01 load controller states and reject stale controller callbacks atomically | 9 | 通过 |
| test_f4b_control_records | F4-R02 same seed and deterministic visible strategy yield identical inputs/state/events | 14 | 通过 |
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
| test_f4b_snapshot | F4-R01 malformed schema, graph, counters, pending dependencies and content rejected atomically | 36 | 通过 |
| test_f4b_snapshot | F4-R01 typed JSON file, full session replacement and clear I/O failures | 9 | 通过 |
| test_f4b_snapshot | F4-L01 twenty create/load/close cycles return objects and report memory trend | 21 | 通过 |
| test_f5_integration_fixes | F5 fire attack to self with last hand card ends without impossible show or damage | 5 | 通过 |
| test_f5_integration_fixes | F5 nested event log text independent of dictionary insertion order | 1 | 通过 |
| test_f5_integration_fixes | F5 cross-zone discard sorts textual zone IDs independently of StringName intern order | 2 | 通过 |
| test_f5_integration_fixes | F5 vision candidates accepted; self target from other action union rejected with zero side effects | 12 | 通过 |
| test_f5_integration_fixes | F5 compact and default full recording execute identical rule inputs and events | 11 | 通过 |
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
| test_f6_harvest_short_deck | partial main deck then reshuffle extends one pool atomically and survives snapshot | 15 | 通过 |
| test_f6_harvest_short_deck | partial main with empty discard reveals fewer cards without duplicate or forced empty choice | 9 | 通过 |
| test_f6_harvest_short_deck | both decks empty creates no pool and no empty mandatory request | 7 | 通过 |
| test_f6_harvest_short_deck | extension rejects foreign owner and extension after taking with no partial mutation | 11 | 通过 |
| test_f6_serialization_optimization | legacy bytes preserve mixed typed keys escaping unicode and 64-bit integers | 6 | 通过 |
| test_f6_serialization_optimization | real waiting snapshot matches frozen encoder and subsequent mutations are not cached | 6 | 通过 |
| test_f6_serialization_optimization | terminal seal reuse yields authoritative three hashes and profiling cannot alter a game | 7 | 通过 |
| test_f6_uniform_ai | exact uniform actions and stable visible candidates, no identity heuristic | 7 | 通过 |
| test_f6_uniform_ai | exact subset uniformity and independent pass/count branches | 7 | 通过 |
| test_f6_uniform_ai | options confirmations judgment ranges and vision cost | 19 | 通过 |
| test_f6_uniform_ai | reject invisible unknown empty ranges bad tickets and versions | 7 | 通过 |
| test_f6_uniform_ai | 32 fixed seed frequency evidence for candidate lengths 2 3 7 | 19 | 通过 |
| test_f6_uniform_ai | 5 seats uniform repeat real pending save continuation replay and tamper | 30 | 通过 |
| test_f6_uniform_ai | 8 seats uniform repeat real pending save continuation replay and tamper | 30 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500100 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500101 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500102 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500103 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500104 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500105 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500106 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500107 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500108 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500109 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500110 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500111 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500112 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500113 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500114 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500115 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500116 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500117 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500118 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 5:500119 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800100 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800101 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800102 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800103 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800104 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800105 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800106 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800107 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800108 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800109 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800110 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800111 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800112 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800113 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800114 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800115 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800116 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800117 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800118 | 2 | 通过 |
| test_f5_final_trace_recheck | frozen F5 trace 8:800119 | 2 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:easy:600100 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:easy:600101 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:easy:600102 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:easy:600103 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:normal:600100 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:normal:600101 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:normal:600102 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:normal:600103 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:hard:600100 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:hard:600101 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:hard:600102 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 5:hard:600103 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:easy:900100 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:easy:900101 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:easy:900102 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:easy:900103 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:normal:900100 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:normal:900101 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:normal:900102 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:normal:900103 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:hard:900100 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:hard:900101 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:hard:900102 | 3 | 通过 |
| test_f6_compatibility_trace | frozen F6 trace 8:hard:900103 | 3 | 通过 |
