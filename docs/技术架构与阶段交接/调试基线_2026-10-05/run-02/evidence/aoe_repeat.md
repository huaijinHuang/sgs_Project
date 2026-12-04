# 南蛮／万箭实体响应回归

- 依据：A v1.10
- 执行命令：`run_aoe_response_tests.gd`
- 结果：全部通过
- 套件数：4
- 用例数：56（通过 56，失败 0）
- 断言数：1008（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_aoe_playable_response | 用户试玩种子：南蛮三人出杀、一人受伤，公共牌区展示三张响应牌 | 19 | 通过 |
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
