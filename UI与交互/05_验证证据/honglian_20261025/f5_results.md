# F5 整局与全部既有回归：GPT/Codex自验

- 依据：A v1.10 / B v1.3.5 / G v1.26 / P-009 v1.0 / baseline-visible:1
- 执行命令：`run_f5_tests.gd -- <evidence> <per-game directory>`
- 结果：存在失败
- 套件数：30
- 用例数：339（通过 298，失败 41）
- 断言数：8642（失败 64）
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
| test_f3_equipment | 正常：22 张装备牌的槽位与攻击范围与数据一致（A 3.5 / 2.7） | 145 | 通过 |
| test_f3_equipment | 边界：同类型装备顶替，旧装备进弃牌堆（A 2.4 / 2.5） | 65 | 通过 |
| test_f3_equipment | 边界：宝物不能进装备区、装备不能进宝物区（TR-01 / TR-02） | 4 | 通过 |
| test_f3_equipment | 正常：使用诸葛连弩置入装备区且出杀无次数限制（A 2.5 / 3.5.1） | 13 | 通过 |
| test_f3_equipment | 边界：仁王盾免疫黑色杀、不免疫红色杀（A 3.5.2） | 13 | 通过 |
| test_f3_equipment | 正常＋边界：藤甲免疫普通杀与南蛮；火焰伤害 +1（A 3.5.2） | 23 | 通过 |
| test_f3_equipment | 藤甲普通杀无效：多目标杀继续结算其他目标，且不触发闪后武器 | 44 | 通过 |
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
| test_session_lifecycle | F4-L01-G：外部持有全部帧／服务／技能句柄不得延长宿主寿命 | 93 | **失败** |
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
| test_f4a_harvest_pool | 5 人使用者内部席位 1：本人先选，随后逆时针且逐人等待 | 24 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 2：本人先选，随后逆时针且逐人等待 | 28 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待 | 27 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 4：本人先选，随后逆时针且逐人等待 | 26 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 5：本人先选，随后逆时针且逐人等待 | 25 | 通过 |
| test_f4a_harvest_pool | 5 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡） | 28 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 1：本人先选，随后逆时针且逐人等待 | 24 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 2：本人先选，随后逆时针且逐人等待 | 31 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待 | 30 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 4：本人先选，随后逆时针且逐人等待 | 29 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 5：本人先选，随后逆时针且逐人等待 | 28 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 6：本人先选，随后逆时针且逐人等待 | 27 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 7：本人先选，随后逆时针且逐人等待 | 26 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 8：本人先选，随后逆时针且逐人等待 | 25 | 通过 |
| test_f4a_harvest_pool | 8 人使用者内部席位 3：本人先选，随后逆时针且逐人等待（逆时针邻座阵亡） | 31 | 通过 |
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
| test_f4b_control_records | public card objects survive projection, including nested nullify | 20 | 通过 |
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
| test_f4b_snapshot | F4-R01 malformed schema, graph, counters, pending dependencies and content rejected atomically | 42 | 通过 |
| test_f4b_snapshot | F4-R01 typed JSON file, full session replacement and clear I/O failures | 9 | 通过 |
| test_f4b_snapshot | F4-L01 twenty create/load/close cycles return objects and report memory trend | 21 | 通过 |
| test_f5_integration_fixes | F5 fire attack to self with last hand card ends without impossible show or damage | 5 | 通过 |
| test_f5_integration_fixes | F5 nested event log text independent of dictionary insertion order | 1 | 通过 |
| test_f5_integration_fixes | F5 cross-zone discard sorts textual zone IDs independently of StringName intern order | 2 | 通过 |
| test_f5_integration_fixes | F5 vision candidates accepted; self target from other action union rejected with zero side effects | 12 | 通过 |
| test_f5_integration_fixes | F5 compact and default full recording execute identical rule inputs and events | 11 | 通过 |
| test_f5_full_games | F5 frozen terminal baseline schema and all 40 fixed seeds | 2 | 通过 |
| test_f5_full_games | F5 limits, missing controllers and corrupt compact traces fail explicitly | 13 | 通过 |
| test_f5_full_games | F5 5 seats seed 500100 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500101 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500102 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500103 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500104 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500105 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500106 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500107 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500108 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500109 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500110 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500111 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500112 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500113 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500114 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500115 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500116 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500117 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500118 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 5 seats seed 500119 R-01..05 | 38 | **失败** |
| test_f5_full_games | F5 8 seats seed 800100 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800101 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800102 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800103 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800104 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800105 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800106 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800107 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800108 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800109 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800110 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800111 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800112 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800113 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800114 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800115 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800116 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800117 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800118 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 8 seats seed 800119 R-01..05 | 44 | **失败** |
| test_f5_full_games | F5 per-game machine-readable evidence persists | 3 | 通过 |

## 失败明细

- [test_session_lifecycle / F4-L01-G：外部持有全部帧／服务／技能句柄不得延长宿主寿命] 已释放宿主帧不得消费答复（期望 HOST_RELEASED，实际 ）
- [test_f5_full_games / F5 5 seats seed 500100 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "3039d4dfb7d2757557e02c753792dd82fbbaef6631ed6146abf80e785813e87b", "inputs": "862ccd74e29e2ca054bafd1bf995823af227c6a45c2cd0cd38c9c136c0819154", "state": "c38d154c664986482c1f2b088e44bad2fe1591eca73c10be69f5b7fe1c7be914" }，实际 { "state": "b6fe876cbd02c1458894e1424a375789d628ce047a16fe21bd19dae7bfeb0d6d", "events": "bc738be9a52fcf69608d52daf15fdbce138addba43feec3c6176d8b2a6ae6a54", "inputs": "0b461c9eebf299999858b4c15e47d54a26d660bf1e7466c4321402aeda236191" }）
- [test_f5_full_games / F5 5 seats seed 500101 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "4a7a8292e7da640de05d33f1f11e2b834cc70e8889d3edf81fe961f0f26cbf03", "inputs": "956b42fc224f15395902ab155db252ec7631565d39299413524ebb514f0095a6", "state": "593edbc2d42082d97716e528cb9e246139c051b6bb5b0ac106e23efe8a90b9b2" }，实际 { "state": "2a7917bc76f38ec1aa6deb547c4638626bd9c11b19c9965c58b1769fcb58f652", "events": "0b5f104aaba85185b3f02465b78c497db319b94b5402048e52677ff33dec29ac", "inputs": "4cd79b3f62e959527691640232badf02372afc762dac3d23ced912bb38304036" }）
- [test_f5_full_games / F5 5 seats seed 500102 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "d40f5f370f984f32d0fb9935d1e784ace95af92d867c18adc63f2f8e685bd683", "inputs": "6975b1e053b130ec94aba502ddd3d9ed04b6085a0fa0ac3d678b26cb8a603eb1", "state": "658abaa0a9742745b332dffad3c67d4a3ea37a32575033b15332354f39773262" }，实际 { "state": "6c783e9038b1908dcb68f33fac95db58f5f24c28eec4c7a9daa13f4da2fda8cf", "events": "04de4e95b13b78d853dc1c0a7df3ce52e183eb54de56da19ce9ee77b64a1300c", "inputs": "841f3a5fc952c82241dd9ddd3a6f1397c51ceda34ce144ece726064542d7cb32" }）
- [test_f5_full_games / F5 5 seats seed 500103 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "7713fd284f9b46bb57ae42212a894f7366ce15b2bb7ef3c04cf618ccb48e8d50", "inputs": "35380a6724dd4b0fa227188e258ac0e19ee4e60db194aa7242be421787a9b9a9", "state": "efbc1048c8e61b903b2d15e8bd28f8312bb9369f2ba1c5c2756a3ce9902c4aa6" }，实际 { "state": "0a3b0b3f93f34cafb58e2d6a7dac92929c0c133e3f92f7b7030738168f246572", "events": "3af06acd6a358e99dc7ee609b4655c11964c56e198151be8a06f438cf7b513ab", "inputs": "00b47a2ec868dfd354d201f06198f00f2c0842b2efa4be627f7cf364936650c6" }）
- [test_f5_full_games / F5 5 seats seed 500104 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "73c2f000b98069aad587a5b6b399b432102b15d5a83b7f63f89ea110e4a038de", "inputs": "ff5f9a60ec8c5ad15a8d4be0984145ed0a8b464c0b26ee30d9f8b921b0cceee2", "state": "dcf90788a8243d1da9dc8d9b2681af0e35ba4153fe7699b3f194cfd28c573a04" }，实际 { "state": "63645227aa9d3d23088f0a79113fb6f5fa2e94324c4f4bca7e1843e2fa492e41", "events": "7c38dcf91b827df66b402d9aeac7251c2911c606dbc219c2647dcac45399a8aa", "inputs": "23e1d2ab452b4a96c991f8c770fddf2f7e21397f0375a1c9988638a58281424d" }）
- [test_f5_full_games / F5 5 seats seed 500104 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0, 5.0], "trigger_seat_id": 1.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0, 5.0], "trigger_seat_id": 3.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 5 seats seed 500105 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "e331567fd573ebe7cc4352685f3c313730b1204bf26b1db2449fa7f0614cd7db", "inputs": "f8a0e473ff9b4d1340d64ec94edd106d5cb22bb96729f52d27d6e83a14e5cc9c", "state": "0ac9f448e1de0dfe7f5da2f3b1ffe20758b2c260830d62228b9d828e13380926" }，实际 { "state": "05d13d0b25614655d50739100337f14b57252957001d5449a525232cc1a68236", "events": "a7861223e71a6ed6f34024c4d372b3a343ca517c75cd371193a670e01ddd7d8e", "inputs": "d2964d81c036e926c7625a399539a5b6dbadb4d97fcadaeb94e1374da688f13b" }）
- [test_f5_full_games / F5 5 seats seed 500106 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "ae99679e832227017babb22a35eab9630f6688d25ec24b45aad24161452368a9", "inputs": "19de0a1595742396e2a7a22f445f20bc90792d25018ac0d7df52de73947d44a9", "state": "5b15f1e0bb0caf7b14dc1ca1d0645882b5effea93719d4aa42f87d0cc65bc4c6" }，实际 { "state": "ea7e5c8507090c80a98a7cac2341c7692183eb4d2146bb8211b08caa89ed00d7", "events": "3e6ebe527aac456be925c7ad40b199658776d4fb2ecba8d55e5509f783d872b6", "inputs": "18ddbf07d3255422e01097d80650f6f7cf4cf5481dda4a66f42da083a6198564" }）
- [test_f5_full_games / F5 5 seats seed 500106 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [2.0], "trigger_seat_id": 4.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0, 5.0], "trigger_seat_id": 2.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 5 seats seed 500107 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "efc5d7a3ef4ecc62e989bcb759120ec91a786af9da4baedc9b263cad243cd855", "inputs": "7c567a394bf30ae266baa999d19aa1085987884a1c06f7b619b599b5374ab723", "state": "785f333f2ba03ee40685bc43c0ca39abb262b874bf2229996cfc28f910fe9eff" }，实际 { "state": "c14da5d548a5417a7e6e5be344ae0c4369000571afa81e20eec4500e4df9359c", "events": "e48ee825661e5ade170333d188cd6b3f017bc11a08625ea9381a03b22a05144f", "inputs": "9e17ce17235ed1b49671dc395ec06a3b1b2877181f73869b729b3cf549bf858e" }）
- [test_f5_full_games / F5 5 seats seed 500107 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0], "trigger_seat_id": 4.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0], "trigger_seat_id": 5.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 5 seats seed 500108 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "3485640142074408fd01e77e66098ef2c461f921419e561b95d731bc9a53c233", "inputs": "ded0d777aa3961686084b26d6e4cfae7db1449800c4a93ef43a146e7c5273d48", "state": "4718ee986584094bd3042d7319c14de2cdd11b9cab8b9851380d399b22467e92" }，实际 { "state": "0c2374afe8916b8f67dad8684ad596b63f9f95900694e50bb4b1c83708cddecb", "events": "5ef5bc7986420402c307c972bc4db4b487bd863bc5d3f6866a91e6ea1d2dc9e1", "inputs": "648fa3d488f73cab4c6ec89fb90feea4fafc2885d458e9007d2c3b0ecc8191d6" }）
- [test_f5_full_games / F5 5 seats seed 500108 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0], "trigger_seat_id": 2.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0, 4.0], "trigger_seat_id": 2.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 5 seats seed 500109 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "c2d233e9be0052e37d6b87cbcdd61c4846de4b0da55108551bee5fc5451c0448", "inputs": "199365dd56b2b5832eb6a17b0bcc78b933af6326823203a0ca901ac1c69747a7", "state": "589f41d65066bbb9e45476b66626b8453096cc99af3a75ee4b1467a3880ba654" }，实际 { "state": "35632852190f4a17413a9039172fdf82fa22c352b09e386dbe8c11eede4acc5f", "events": "441fcb295fa5f9355a3fa317f70bcb510919485d2766ad0f7b3548bd48ecb3d5", "inputs": "9e8e0c9a7c57b167e3c15ca970d73edc3a6b4df8c07892c2694a96934f4a8553" }）
- [test_f5_full_games / F5 5 seats seed 500110 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "983b97f834fbe302c5b58ef714d57eb15e8be7b7cdef63177401a82a80fa6e05", "inputs": "bd4334ec5f8195ede7370713f0c0141fd82382485dc1d193676943f204a59f97", "state": "ad5403dd92988aa5f69b1d394234821198e575b09b34c83dc3737c892049d9dd" }，实际 { "state": "28cf9b6d5de7ed541c9d93e1ce38afec7b751b46ded2b88452f2abe207ddf75e", "events": "acca9ec98bbc0445a517ddfc38a8b6bb4c6c95ccacbb7805cd3bbf09fe70da52", "inputs": "449a29c3a460690b1187f6d86bd72413d0d682b986d92bee7a4ae7f6bd9b1d6e" }）
- [test_f5_full_games / F5 5 seats seed 500111 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "5d1bed0a0e0f291b2002374c80cdfccffdb7d4980746cd4517bc604b9c983078", "inputs": "93addc0a73bee93981489852e2f58e3bef47f0b55d2775798ce0af4b9663eb3a", "state": "5e094349b6b2773b03302ac8fd6b8a760fbb258512a8de453cb274b21146fa69" }，实际 { "state": "e63b7a399c67ecd73b3e731e2e8f41af938d91f0bfa4080a3590e4aa3bc77a4b", "events": "8f6a19e2638681c94e649dbb14f38e6bf00654ec2a1087a5069b2160a4a72569", "inputs": "0d284e0c69f50d0a9596d69f93741f5a9b60346d41003c43bf991b11ddc9d4f4" }）
- [test_f5_full_games / F5 5 seats seed 500111 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [1.0, 4.0], "trigger_seat_id": 3.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [2.0, 3.0], "trigger_seat_id": 1.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 5 seats seed 500112 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "33dca62a40724c8a923d3e34b821597d0425a9ad9e1a5b4b21052322238ca1d1", "inputs": "190902c721af8398e1ed95b0ef9ebbf6e4fea0265a7311465e1374fbd90d7397", "state": "435f5c1784a86b3a92fcd82925a6156d6a04e15d8ad469db4e0a28cf95eac0fb" }，实际 { "state": "1df7a416046c098d814c006f1af7ffc24fdc853b67447fb60f288aab6f572e35", "events": "0e2b45aca45ae619079d241dc9d37ddeed9534502743aa612c0eb3528bfc3032", "inputs": "dc3ad7dd4112f401dd6c371cb8c9c3d38544d86c4b3b115dc5e21aabe7bf7392" }）
- [test_f5_full_games / F5 5 seats seed 500113 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "d788c5fe82d7e2669b40f58fdb6c99bef7740ea909065d4fa1bf578090089091", "inputs": "49d0ca1e0ce11f9acf0f12ad2cf2d8f36222d18475545d78702b4e4823110780", "state": "12ad997aaca1a46e8c24359295782e985ecede62fdfb618a32760cd79f81602e" }，实际 { "state": "9c3c885e4e0322c975670454a38ec7bb6f93836fbf356ebb7dfac170f5714538", "events": "d1658f266e62dde2a3430943e00b13bc90e9da36d030224029cf7bb216d85e97", "inputs": "8d386548fc1a04acac41fde1cbf3c77f9b60f17b10dbccfb4036f24e19fb787d" }）
- [test_f5_full_games / F5 5 seats seed 500114 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "5b671e87e0bf1022d48b0c4b66f4df620bdacfb9a29b4958d4b1a8b090ed5c06", "inputs": "4a4a0566c86820a733159e3e80e23064a117f862728a02f40f863bf25d00aaca", "state": "342ed1c7e214fa361e96b44b76a9a21be6c30d784e6ee098fa715b7d563e54e4" }，实际 { "state": "bb87d2f524f18c1b2db5be20ef2d1c07afc8cd17693fca7072efa7898eefd64a", "events": "a3674e5418873163a046a7815c3dbcbb1905a7aba562a738f2f7000c70169bec", "inputs": "ecb8682ff5ed616ab9777cfcfbfd593b0ff61133726cc11f3fc891e76f48f593" }）
- [test_f5_full_games / F5 5 seats seed 500114 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0], "trigger_seat_id": 5.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0], "trigger_seat_id": 4.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 5 seats seed 500115 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "d337153a3eaa1d13631f99f923123709d3e191c018d77e0ab032c085e1da9a59", "inputs": "07e3ac88d8be080dd3477bbc42eacaaa13e0daa0d30695e77b649a4672847387", "state": "a6a3126650ccc60cd94a7637843865df6d47ae8021a8f19369c274a14f9c84be" }，实际 { "state": "4f0c8f87d3c3944c23ed8282fc652e7aa26c431b61360471b85d960d579532c3", "events": "fdaf057809aa515fc37914c748e429f356267a4d6fcfc04f20d605809fe3c28c", "inputs": "436a1a1cd3214a7f59d183804a12524c3712780fba9873650f932f9ff01962bb" }）
- [test_f5_full_games / F5 5 seats seed 500115 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0], "trigger_seat_id": 4.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0], "trigger_seat_id": 3.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 5 seats seed 500116 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "c5ca10e6b327362465976538ac97601962e17f7163d956a4658d8811bae60b10", "inputs": "1153f8c077776b3ecff25e9bd34543df4629c153aa943746472751dd985d147b", "state": "70baf4c3e0a8e7a368558754964c9f49f51d3bf3ad9ca27fa6d653ddbd5443ff" }，实际 { "state": "427890a1d36b998b699f618f2215d7eddae8733173405bc81b7c465edac1168a", "events": "8ea5f556ffe1b83236eb717f3b3dd260b91042307593240228c09a96da926503", "inputs": "993ef02b8532ad00a277a73ff55cf6948b55725b6958073cef2ac9d3f84314dd" }）
- [test_f5_full_games / F5 5 seats seed 500116 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0], "trigger_seat_id": 5.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0], "trigger_seat_id": 4.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 5 seats seed 500117 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "b18a8891120ae7b6394ac67e4d90673e1fcaba2e8e211a0aa5496eeaf0986adf", "inputs": "92aee2e8dde4bedd5cee6f20800421910eb1bf23f0b233f2265f7dbc64b445c1", "state": "ef6e60f6f62a23da900c1560225a35e515f4ec8eb72a31c60539b7f37492ec37" }，实际 { "state": "9bd6f322bc93ccf43836b43bb24fcb3f62386e5074266825616379fd57985805", "events": "f2328484ac718d53f529b4e825b3db6b29d865fb158bdc0c1e302e26bf6f831c", "inputs": "3f1ce3dc80816203c5a01de64518ac84a10b2e283adf91e3635e7bfe18fa584b" }）
- [test_f5_full_games / F5 5 seats seed 500118 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "68e2b0e911829d05722b599c91f63d3c298e5005a27f384816d8ec4168e969aa", "inputs": "e3980b6d7fd55ec3b5c1592125c97666fd7d28488d1fa10eb5e2ac7b04a88bcd", "state": "abfc3948cd161e0ca29fef4b05864d6bcc5dc4502369b95ca52f9b9682272fd5" }，实际 { "state": "01319393e91646cc728a3b0f6d17b916add3fa8408b8fea3388fd21ec9f91050", "events": "55d4de31f50206a9c7925b182ebb15f6563167e23d4eb31e3910769298b06a9e", "inputs": "f696941a58f04de95457919a32675cc44f0201c92c78095d2ac6a234ac6afb97" }）
- [test_f5_full_games / F5 5 seats seed 500119 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "8d24c4358ec321fd710ff34a3e73a9748273cd04d6c787c031c19f39a2ab5fb0", "inputs": "60998709f98c991541527a8ef4b790887890d0c030b7ae6cf54af918cb586e73", "state": "a471cb05bfdbae732ccb6e832022d77ec5160fddaa00bf31b79d9433b3282605" }，实际 { "state": "deae47e5fff960bc1fa51689ccba016bbff490eda4d4834cbaad50479c5ac3b7", "events": "13c3727452fa2134a73411c757a8354ffd1723bd18ef4c87ee07ed46e6f1f101", "inputs": "eaefa27ecaae5f4de80126f77f9b7416473b50cd9358d306bc686048dc813625" }）
- [test_f5_full_games / F5 8 seats seed 800100 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "1811c8726b7aea8c2fa20200fba13eb49cddffc5c9f6bb21f4ffbe3fe6f44be8", "inputs": "3e5bf40e9d5ed6796ed464d27ff300af6694a662637a13de289be80ce0277653", "state": "06a9849f76278d2f278ca840f056624da000943429d570785ff9f665c6d21b68" }，实际 { "state": "93ab717b58fc753a492904cb43fea5bd58c84e88138e284ea518f0cb6108d6a5", "events": "247805a18c940050c55f3f4e7c764ed176460aac3f8b11f0538cc965a920466a", "inputs": "9909729c137cf87004b2fd37f16bf8fc2d47380833d61a66c6da8f758ed022aa" }）
- [test_f5_full_games / F5 8 seats seed 800100 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0, 4.0], "trigger_seat_id": 2.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0, 7.0, 8.0], "trigger_seat_id": 2.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800101 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "cca189f525fa21bcbc2ef958386d4781a5d6875242b8c6ec4032c5964134896b", "inputs": "71d9b883dea9696969ead3be1272add330cac7156bb714f746cf49490bddb401", "state": "1f494a6f0180cc2f9bf7da71c4c6f7519bb471a9885e443de913c6a35edccdb4" }，实际 { "state": "39920e0871bced77df28860b08be0d5e68c98d3d78a399a17c5f4f69562d9230", "events": "b1c7cf15c1b4181aa38118b232d3cc6c1c34e3f834f76829b89589fe888eeed4", "inputs": "3c556b915e3bcbdb9dc8983148a94617a28cab49d1188aff55a57728f8b6b098" }）
- [test_f5_full_games / F5 8 seats seed 800102 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "5c7baea326eadf0afc9b7923307480f74af93842dd31f38c0d7c28b3662620d3", "inputs": "99b17ee4519edee2167ab8243f424c32dad0b7f259ae282d286f57335156303e", "state": "4b0d628086f8fff0ae3cc2205bb77688514a421916c901eca47879f615b52433" }，实际 { "state": "4971d4507ee2b16f6680823c89c4a43524a25c47c6ac146a8736bf00d8cde1b9", "events": "5e3c57614bbcc1c86c529b0103fdf71b1f35a52209a25f6dc47a22bf292b3ecb", "inputs": "791e2ee0e2acd865b386acc12aa435ad13efcc6d82bed5f10bef57fc56b94098" }）
- [test_f5_full_games / F5 8 seats seed 800102 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0, 6.0, 8.0], "trigger_seat_id": 5.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [6.0, 8.0], "trigger_seat_id": 5.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800103 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "c276b86b67cc7c66e56bb30065096bcf7147aac529afd76e180c48786ca04475", "inputs": "5db9dda3f3e6d7b5beaf5517bd84d522a57747a584566ca3afb1d89405522844", "state": "aa826372b54cd714a0fd0d17cacfea6173b6d6d5fbb60e094529e17ecb6d1df1" }，实际 { "state": "edcbc143d37aa08fd98cf522cec50709c3b7d3fed52e390e23e9606859117577", "events": "0ae44f8f95b58254f2cecfc0218723acb461a7af9c75954a5478027c2762008a", "inputs": "518f2ad0073fe159969d82bab2f41be7ad0638c9981cde9f61d15b377c43dd2f" }）
- [test_f5_full_games / F5 8 seats seed 800103 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [6.0, 7.0, 8.0], "trigger_seat_id": 3.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [6.0, 7.0, 8.0], "trigger_seat_id": 5.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 8 seats seed 800104 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "4a0edba50db66617861a433fe12c22e0c48345caac36c1ea3e6903f28c983929", "inputs": "a4d62475b79922009ce423585a7273bdc633f181392c8e2153972575bb794cff", "state": "5da27d0db14fbbdd4a8b9034cdde2706e6e3aa8ed1ce71d5fabd9b8a96f449f8" }，实际 { "state": "26b4b68aa24ae0970c111014d60d34dcb1e39fcc2c891f99df82b3d85dcd5ee4", "events": "2ddfaa53314a8538862fbccaeda628b9a3588950dd2643d9a5ba0e3c9e4578c8", "inputs": "32cc262435d796ce59a6c460b1f988bb6c3a2ac2a785ed3b31387a6ea918eb90" }）
- [test_f5_full_games / F5 8 seats seed 800104 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0], "trigger_seat_id": 6.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [6.0, 8.0], "trigger_seat_id": 5.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800105 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "072e5aaf81116d421c216b4532d2205a5c9f5c15cbac53f9d1cc5fd838b1ebf0", "inputs": "57eb819f1a894a9f9068cb4ee83e4c9511cecbd12329206023f5e3a25744cd94", "state": "2aede6500db480eee8fffaa59b4eb06ed3e03a6126699a3c05f383cc6ac3085a" }，实际 { "state": "9b80d2d27d7b7b8f86321e7c6b2f7d82e2f94533a73e5cc13121f42ea156958f", "events": "5b2931f0c0d95758ea4e9e2095ad9d7f28fe38d54175ad5f174e2ba3d5cc268c", "inputs": "1d949f55b70fd5c512ac1a3a97baea5fec570804c4e141e78e5995ed5f62845e" }）
- [test_f5_full_games / F5 8 seats seed 800105 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0, 7.0], "trigger_seat_id": 6.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0], "trigger_seat_id": 8.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 8 seats seed 800106 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "b0108e8e240f8c961489ed320946759134451038167b11911a898d2f98b55013", "inputs": "d3f3a02230f9a5fe11d331e0f05dec8ff220e3889cfd897f6a38856c36a79457", "state": "ebea5f3911e9cbfad139fa09113f31486babf3c26b76b8733c6c123d67bf647d" }，实际 { "state": "85620d04ecdebe845d53881c46df57b391bd17bd979a3523d317aff6d3b0397f", "events": "9df05d85fe76621d9508180318cc05812c8f8969318f55f7d816213d2942a219", "inputs": "b2b36e5feef1d4dbd9a610fd81c760f29283b85cfa22f571b6d7c9c239151d8a" }）
- [test_f5_full_games / F5 8 seats seed 800106 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [8.0], "trigger_seat_id": 7.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 3.0, "reason_text": "内奸阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0], "trigger_seat_id": 8.0, "winning_camp": "camp_spy" }）
- [test_f5_full_games / F5 8 seats seed 800107 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "1313e7f2f6764c4b6a730c043062f859b5696662d0e2be0f5d7835a47ed9af98", "inputs": "a3253d09f147c0ffc91cc55a44d803b7c8fbab5fb5b6d79dc106d42b911b2df8", "state": "89793d76bef5260046adc3f8e77c1d83ae5b19ed33d98c475ee0c624f8d2684c" }，实际 { "state": "c07c07d088e9222d7733f809b2a0e34b732105d8842c0cf37e6f9d3371d291a0", "events": "3f25e12d011b016adc68a1fa8d025dd30a08b843d80d19fdd63551a5cd3cb163", "inputs": "563dc5787c1b76e0aee1b59b533fb57a9b4b0c6f03bbac050e0e9126d2602f94" }）
- [test_f5_full_games / F5 8 seats seed 800107 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [8.0], "trigger_seat_id": 7.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0], "trigger_seat_id": 8.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 8 seats seed 800108 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "7d0ba4b1f07f364befc27f722f9d7e0c8b3c15cc52c6d2e244d81c25f26391a5", "inputs": "e6e3ab3720479f375eaba37d096884fddaea0072875f94479e8d0bcc4bf2718d", "state": "54ae055127fc96abe799aff911c0a2874a691a99b7a54bd3b5a78bc654f25338" }，实际 { "state": "50acea0ba8bda529ef6d296c4ca08ebc74650475f6d0448343dd49b1e27b1a9f", "events": "0e4c4ae45b32d0021fdb2a9a71ba2a570d86961a90d395ba8f6fd9f6936fdaae", "inputs": "e746ed9c2632223989c7f8fa9b3b27f05f7337fac7229ba97e36ac61268d9748" }）
- [test_f5_full_games / F5 8 seats seed 800109 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "bcace42d05641ef002b588082afccc0d7f3abed19a55cf696fef7fd02ba444d6", "inputs": "584c9f2079269b44e125db04c7c4440455934779827b66d54a6ad9ffa2e12e60", "state": "abee824015cb44193ac0eeb6929f2789d75535ca62f8c3c66365df6dbc28cc31" }，实际 { "state": "98d8768bde3333458889a55167248c5d5802891f3acaa3936e09eafb1c5bca9d", "events": "97f79d154fcf7ed6104d75b4e2babc00e0c2daccd72447949f5d1eaeb57923db", "inputs": "ce1173711a12d17e9b36f01fe0efc1e6f304efffc0712fbb438ad8707a843c55" }）
- [test_f5_full_games / F5 8 seats seed 800110 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "3ea1523000b95721172abda2d538da1d4a199da1fb7227f1be74079b705904af", "inputs": "c777dfa15460cd77e7132067864ce5c2b55dfdd35c4e0b550cff90093060e5e9", "state": "b50ed3f4edf03a123e483e6a1df1387684939d9e6bfab8a20c289d386f3d2960" }，实际 { "state": "9f8279d9d5cf31b6bcf8f0f46c1c8072c3c8ecbc4321d30a0de480d180162896", "events": "8ed3807703ea0393e9ca93e09032f9f177ac2961d89839e50ce5fe710028f31b", "inputs": "193ffa30544bd867443645e3a4b113b21b4085e9bfaa3921bf1c5b83ac9d9f17" }）
- [test_f5_full_games / F5 8 seats seed 800110 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [6.0, 7.0], "trigger_seat_id": 8.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0, 8.0], "trigger_seat_id": 7.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 8 seats seed 800111 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "140283b1b2c5c779bb672e1b345a565a2a6176e428251d022225be512a57a017", "inputs": "be35ab301509265997db958f657bdee5675ab6e206f947f3c4f1e77c603f4d70", "state": "9067e4c6cf5f34a42cd83fe2281b06f03c377d5057f588d7f3e04ea8abdc4137" }，实际 { "state": "9bc46cae34bd7673611edc4e3db219b1b87a20d66314545d0bab6a7e6e315b46", "events": "7c483f55a5950c9ce6bee72ff1abd485b415082dc250e6dd873c48cf53ae7bac", "inputs": "7c6b0fa2d88df59a07d79c04d333ff32ab92cef28c66a5f0c009bf02c6fb3ebb" }）
- [test_f5_full_games / F5 8 seats seed 800111 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0], "trigger_seat_id": 8.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [8.0], "trigger_seat_id": 7.0, "winning_camp": "camp_lord" }）
- [test_f5_full_games / F5 8 seats seed 800112 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "87004c8b7cf8d54d38474034aa805e0179e319bc720b132c30898e7c27eb373d", "inputs": "48241edbd4f1da841907acc4c6c05db3f8c249b4785a97c0f6f248138c1464b9", "state": "e78cf14788b599d95a0157ad32f5733136eadf7e4e5f2195858644a5f59e84be" }，实际 { "state": "f4999bf63d05b95bbc5774a70ec162996fb6ece0f696e2f4d7dcdf7dc8cf24ab", "events": "1cb7712dfc26bf4f654070f5cde1d6a2176748ed10124a5d5282b9d12daf03b4", "inputs": "7f2645bd6ffe0289c6ea47676324e376ab9903bc56a3661118d639fa4f3b4d02" }）
- [test_f5_full_games / F5 8 seats seed 800112 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [6.0, 7.0, 8.0], "trigger_seat_id": 4.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [3.0, 6.0, 7.0, 8.0], "trigger_seat_id": 4.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800113 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "520464220cdc23c1db75473d7594c6d705a78873103cdc205c1e34c4a380d953", "inputs": "fd74109acd9e90ed3e26e7af242c14af28d549f91db8119796966419dc530abb", "state": "1b4be482f96190bfd5e106c2acd8cc7b56c88ef45b82b0b8b1cb0a73f6e763d6" }，实际 { "state": "1ac500c1b93a8a511e611c5bf912df0cf3e8b8dcc2cf23016aa7382f25fb804e", "events": "6f5ed251ded38cbd166c97aa82813d8f2a1514df8af682ae64594aa5d2dd3bd0", "inputs": "13bdd33118011ec728cf78bec32e7e56858d86bf2a5de538851f7988ad58c7da" }）
- [test_f5_full_games / F5 8 seats seed 800113 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 1.0, "reason_text": "主公阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0], "trigger_seat_id": 5.0, "winning_camp": "camp_lord" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 6.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [8.0], "trigger_seat_id": 7.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800114 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "45ea104bea666ca3b5819fb40be6db232df14c3e1e681258c02ae9428be0af17", "inputs": "d9bb98f86b041454bff03d2fc232437c7dc0272fb1a09b086cad99fbdda46e71", "state": "6c596e18409149f93068b3eaab0fbc9040c8f951fc7f3b2aeb2d946e7e4a72ae" }，实际 { "state": "d4f224510985fe8ba742627fd7082371c2bca4f970918b94d5fe4e8009cb935c", "events": "cb4fb7c44fe05e58f71445b364edef93f3cd42de4becc38c8a16a21247901a0a", "inputs": "28cc6a8a03f334845cd6277c94144a04e495f308e2aced87096748f2dca9c023" }）
- [test_f5_full_games / F5 8 seats seed 800114 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [4.0, 7.0, 8.0], "trigger_seat_id": 5.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0, 8.0], "trigger_seat_id": 5.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800115 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "e3086235fc5243299c78fb4633e409b92d5404a16238b24635c28a257785eff9", "inputs": "c12a03248b3dac75d0f5d8f8a403bdf62fb9228fd6f891f81fe91c0843d332ca", "state": "8348c58aac1613994699b9d52f5cb2bb492a9da527627df7a0bd32e84bbb47fa" }，实际 { "state": "373b76c043992808185d9c4b3c5967109964c9ab742ebfb7b73d9b0e96d364f4", "events": "2eadc4047940309620c58dde9ac694ac9b579c83b71888458b8198a8a9e2218c", "inputs": "ca3d912f220b4aac0e45acf376ae0006361177a35f35635cdc2dc101e248391e" }）
- [test_f5_full_games / F5 8 seats seed 800116 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "e6571b1d50c77f1e97c8e98c6ed96eb6b563f15d5c750bb9ad9dcadd0539979a", "inputs": "f403ecb49d7f87b89dff69374fab79db92ed6403cdc1fafca3d7af0606c825cf", "state": "a823f4fb72b9b5afa007d2a991d2f0f1430810936ee4339ddddca7b90299798a" }，实际 { "state": "1d8a97334438817aec83223ca6d07cc59580c02d4aa296fdcefca7b4cf9aff47", "events": "3463325845ca7489cd694a79ba76e54fdb50b777be5fa40ad7feb4ed93ecfbf0", "inputs": "293ed330a9597de813f3d5ff8a97780881108986fcf56cde944bbee6d584975c" }）
- [test_f5_full_games / F5 8 seats seed 800117 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "e88592c997314f9bd9e34608884709f85df1cf2efba2adbb0d675ed877348e88", "inputs": "542d3c2770e5a795dc9b65883f3d06452eede71abdda687b8671d5aee8f8e4a3", "state": "b289e16bc13b579de69e97cc462cbe72187d044271014516e524057cff359333" }，实际 { "state": "ad3d57ea35efdbc8c5618dd2d7469029c9899064df8e94aae37dcd238ce89aca", "events": "abac2e35cc6aa9bc219bb5d1e9c1fd3c70f33326c68c7ff4854bbb87df7dd1a6", "inputs": "ad224330ef34ee503c66619f439e43954328a99a12fe4319a51fc3a2dd703d02" }）
- [test_f5_full_games / F5 8 seats seed 800117 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0, 8.0], "trigger_seat_id": 2.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 1.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [5.0, 6.0, 8.0], "trigger_seat_id": 2.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800118 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "96259a17723766c6d5f8af2e4e51b6da788a92d31f5e8bee4af92e5a12156bb4", "inputs": "2f0b08846d7b6c31892039829f3112b1829787177e5ed17072e935645f924ba1", "state": "4e0a1a4c244e4d29bf4043d90a7e73ed035c75fd242a10e5d0a754daa61541b7" }，实际 { "state": "15b800102efe5de8545958e7611153cd8efbb9b239d576d4d9a5bded61f261d5", "events": "6a456437fc99730be221cd07dfa0b39b9ca16f231dd85e365e524a672c77ecd2", "inputs": "29fe5f99d2409f2e6fadd35766e81bd07df9c94a2a1023796aac74a1fda5a794" }）
- [test_f5_full_games / F5 8 seats seed 800118 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [8.0], "trigger_seat_id": 6.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 1.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 2.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 3.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 4.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 5.0 }, { "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0, 8.0], "trigger_seat_id": 6.0, "winning_camp": "camp_rebel" }）
- [test_f5_full_games / F5 8 seats seed 800119 R-01..05] R-01 frozen terminal state/events/inputs（期望 { "events": "608b7a3a3084b3c1f521cb5836ceda8e3b55f136c847ee8ea5dd2e0cd3028cfb", "inputs": "8b8754186347fbbe97eb83f9602a1775531a7fe49fd26baecb37b678dd95bc97", "state": "d7bd91eeee1582cdf0de8a1864ad95f85147feef3c39ce0dafcf7b2817b3406f" }，实际 { "state": "3c35065e3171034b7699bbab115756f6da54d8b10e0315bf005c96cd09da7baf", "events": "d0097c371aa0254b64d63a69057ba63bf4ac6881c769623ab77fc3e7831817a2", "inputs": "7b145abd22e509d9f1a91c3f1d1107c12a7d42b634f6902d9c883161596cb1b7" }）
- [test_f5_full_games / F5 8 seats seed 800119 R-01..05] R-01 frozen victory JSON representation（期望 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [7.0], "trigger_seat_id": 1.0, "winning_camp": "camp_rebel" }，实际 { "finished": true, "reason_code": 4.0, "reason_text": "反贼阵营胜", "revealed_identities": [{ "camp_id": "camp_lord", "identity_id": "lord", "seat_id": 1.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 2.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 3.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 4.0 }, { "camp_id": "camp_spy", "identity_id": "spy", "seat_id": 5.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 6.0 }, { "camp_id": "camp_rebel", "identity_id": "rebel", "seat_id": 7.0 }, { "camp_id": "camp_lord", "identity_id": "loyalist", "seat_id": 8.0 }], "strategy_id": "classic_identity", "surviving_members": [2.0, 6.0, 7.0], "trigger_seat_id": 1.0, "winning_camp": "camp_rebel" }）
