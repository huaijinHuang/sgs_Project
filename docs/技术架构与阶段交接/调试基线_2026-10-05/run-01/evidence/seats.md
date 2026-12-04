# 主公一号位与座次顺序定向回归

- 依据：B v1.3.11 / B-UI v1.1 / C-UI v1.3
- 执行命令：`run_seat_numbering_tests.gd`
- 结果：全部通过
- 套件数：7
- 用例数：80（通过 80，失败 0）
- 断言数：2154（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_seat_numbering | 5 人实际回合事件从一号位开始按座次递增并绕回 | 11 | 通过 |
| test_seat_numbering | 5 人多种子开局：主公固定一号位，真人身份仍随机且无隐私泄漏 | 114 | 通过 |
| test_seat_numbering | 5 人死亡跳位、濒死轮询与存档恢复保持座次 | 7 | 通过 |
| test_seat_numbering | 8 人实际回合事件从一号位开始按座次递增并绕回 | 17 | 通过 |
| test_seat_numbering | 8 人多种子开局：主公固定一号位，真人身份仍随机且无隐私泄漏 | 162 | 通过 |
| test_seat_numbering | 8 人死亡跳位、濒死轮询与存档恢复保持座次 | 7 | 通过 |
| test_seat_numbering | 无主公的非法开局不能任意选一个角色作为一号位 | 2 | 通过 |
| test_f2_turn_flow | 开局装配：身份/阵营/主公体力加成/起始手牌（A 2.2 / 5.2.3） | 37 | 通过 |
| test_f2_turn_flow | 六阶段按 准备→判定→摸牌→出牌→弃牌→结束 推进（A 2.5 / FR-03） | 22 | 通过 |
| test_f2_turn_flow | 准备阶段与结束阶段不做事，只提供时机（A 2.5） | 5 | 通过 |
| test_f2_turn_flow | 摸牌阶段从主牌堆摸 2 张（A 2.5） | 6 | 通过 |
| test_f2_turn_flow | 回合按逆时针交给下一名存活角色（A 5.2.3 / 2.2） | 5 | 通过 |
| test_f2_turn_flow | 弃牌阶段弃至手牌数等于当前体力值（A 2.5 / 2.13 第 19 问） | 18 | 通过 |
| test_f2_turn_flow | 正式入口拒绝测试置景参数并使用随机身份分配（B 第 9 章 / GAP-008） | 18 | 通过 |
| test_f2_damage_dying | 伤害结算流程与时机顺序（A 2.8：BEFORE_CAUSE → BEFORE_RECEIVE → 扣减 → AFTER_RECEIVE） | 10 | 通过 |
| test_f2_damage_dying | 伤害来源可以是无来源，且不产生击杀奖惩（A 2.8 / 2.9） | 5 | 通过 |
| test_f2_damage_dying | 体力值可以低于 0，且需要累计回复到 1 才脱离濒死（A 2.8 / 2.9） | 4 | 通过 |
| test_f2_damage_dying | 同一救援者在未救回前被连续询问（A 2.9 第 3 条 / 2.13 第 39 问） | 18 | 通过 |
| test_f2_damage_dying | 只有放弃或无法继续救援才询问下一位（A 2.9 第 3 条） | 8 | 通过 |
| test_f2_damage_dying | 任何角色均可使用桃救援濒死角色（A 2.9 第 2 条） | 8 | 通过 |
| test_f2_damage_dying | 无人救回时角色阵亡（A 2.9 第 4 条） | 4 | 通过 |
| test_f2_damage_dying | 回复体力不可超过体力上限（A 2.8） | 4 | 通过 |
| test_f2_damage_dying | 部分回复但未脱离濒死时继续询问下一批救援者（A 2.9） | 5 | 通过 |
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
