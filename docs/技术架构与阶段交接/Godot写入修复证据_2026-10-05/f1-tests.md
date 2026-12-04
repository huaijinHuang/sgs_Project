引擎版本：4.7.2-stable (official)
生成入口：godot --headless --path <项目根目录> --script res://tools/headless/run_f1_tests.gd

# F1「状态与区域」测试结果证据

- 依据：A v1.6 / B v1.0（第 11 章 F1）/ G v1.3 / F-ARCH-001
- 执行命令：`godot --headless --path <项目根目录> --script res://tools/headless/run_f1_tests.gd`
- 结果：存在失败
- 套件数：8
- 用例数：58（通过 57，失败 1）
- 断言数：361（失败 1）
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
| test_rng_shuffle | 规则源码不使用全局随机与不确定来源（DT-02 / DT-03） | 3 | **失败** |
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

## 失败明细

- [test_rng_shuffle / 规则源码不使用全局随机与不确定来源（DT-02 / DT-03）] 规则源码出现被禁止的随机或时间调用：res://src/presentation/ui/game_ui.gd 使用了 全局 randi_range()（类内同名调用会被全局函数截获）；res://src/presentation/ui/game_ui.gd 使用了 randomize()；res://src/presentation/ui/game_ui.gd 使用了 自建随机数发生器（应只由 RngService 持有）；res://src/presentation/ui/hero_pool.gd 使用了 全局 randi_range()（类内同名调用会被全局函数截获）；res://src/presentation/ui/hero_pool.gd 使用了 自建随机数发生器（应只由 RngService 持有）
