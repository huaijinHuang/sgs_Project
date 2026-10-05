# 已知失败修复前

- 依据：A v1.10
- 执行命令：`reproduce.gd`
- 结果：存在失败
- 套件数：2
- 用例数：18（通过 16，失败 2）
- 断言数：223（失败 2）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_rng_shuffle | 同种子两次洗牌结果一致（U-05 / DT-04） | 4 | 通过 |
| test_rng_shuffle | 不同种子产生不同洗牌结果 | 2 | 通过 |
| test_rng_shuffle | 洗牌保持元素多重集不变 | 3 | 通过 |
| test_rng_shuffle | 随机状态可快照与恢复 | 4 | 通过 |
| test_rng_shuffle | 规则源码不使用全局随机与不确定来源（DT-02 / DT-03） | 3 | **失败** |
| test_rng_shuffle | outer display and measurement clock exemption never allows rule/AI clocks or global RNG | 5 | 通过 |
| test_f3_resolution | S-01：闪电传递不改写原使用者锚点，跨轮窗口仍从其起问（A 3.4 / B 14.1） | 18 | 通过 |
| test_f3_resolution | S-01：闪电原使用者阵亡后锚点保留、从其下家存活者起问（B 14.1） | 9 | 通过 |
| test_f3_resolution | T39/T40：负体力连续酒自救不限次数且不占增伤额度（A 3.2 / B 14.2） | 19 | 通过 |
| test_f3_resolution | T41：已增伤后自救不改标记，第二次增伤仍被拒绝（B 14.2） | 15 | 通过 |
| test_f3_resolution | T42：自救插入结算后恢复同一救援上下文；非法救他人被拒绝（B 14.2） | 24 | 通过 |
| test_f3_resolution | S-02：非法／未来作用域答复无副作用且候选与提交共用校验（B 14.1） | 25 | 通过 |
| test_f3_resolution | S-02：无懈 one_effect 词表与内容版本一致（B 14.1 / 交接单 S-02） | 12 | **失败** |
| test_f3_resolution | P-007/T4：乐不思蜀的无懈窗口在判定阶段建立并跳过出牌阶段（A 2.5 / 2.12 T4） | 18 | 通过 |
| test_f3_resolution | P-007/T4：兵粮寸断判定未通过时跳过摸牌阶段（A 2.5 / 3.4） | 17 | 通过 |
| test_f3_resolution | P-007：零牌主公惩罚只有一条摘要且总数为 0（B 14.3） | 11 | 通过 |
| test_f3_resolution | P-007：终局收尾只记录一次 GAME_FINISHED 且幂等（B 14.4） | 12 | 通过 |
| test_f3_resolution | S-04：目标响应期间插入结算后父帧游标不变且重新询问（B 第 4、6 章） | 22 | 通过 |

## 失败明细

- [test_rng_shuffle / 规则源码不使用全局随机与不确定来源（DT-02 / DT-03）] 规则源码出现被禁止的随机或时间调用：res://src/presentation/ui/game_ui.gd 使用了 全局 randi_range()（类内同名调用会被全局函数截获）；res://src/presentation/ui/game_ui.gd 使用了 randomize()；res://src/presentation/ui/game_ui.gd 使用了 自建随机数发生器（应只由 RngService 持有）；res://src/presentation/ui/hero_pool.gd 使用了 全局 randi_range()（类内同名调用会被全局函数截获）；res://src/presentation/ui/hero_pool.gd 使用了 自建随机数发生器（应只由 RngService 持有）
- [test_f3_resolution / S-02：无懈 one_effect 词表与内容版本一致（B 14.1 / 交接单 S-02）] F3 内容版本应与 one_effect 与牌定义变更同步递增（期望 content-f3-1，实际 content-f3-2）
