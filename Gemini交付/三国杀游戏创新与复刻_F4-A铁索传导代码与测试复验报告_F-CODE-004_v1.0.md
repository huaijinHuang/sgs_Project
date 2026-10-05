# 三国杀游戏创新与复刻 · F4-A 铁索传导代码与测试复验报告

| 项 | 内容 |
|---|---|
| 报告编号与版本 | F-CODE-004，v1.0，2026-10-01，America/New_York |
| 复验方 | Gemini（定向代码与测试复验，只读，不修改既有代码与测试） |
| 授权单据 | [HANDOVER-F4-A-CHAIN-IMPL-001 v1.0](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_铁索传导定向工程实施交接_v1.0.md) |
| 规则依据 | [A v1.10](file:///D:/sgs_Project/三国杀游戏创新与复刻_规则与需求设定集_v1.10.md)（2.11、2.12、附录 E T46/T47/T51～T57）；[P-009 v1.0](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_铁索传导顺序与阵亡补丁_P-009_v1.0.md)（第 2/3/4/5 节，继承 P-008 v1.0） |
| 架构依据 | [B v1.3.3](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md) 第 15.3 节（交叉 14.4/16.8/17/20）；[F-ARCH-003 v1.0](file:///D:/sgs_Project/Gemini交付/三国杀游戏创新与复刻_铁索传导架构增量审计_F-ARCH-003_v1.0.md)（CHAIN-ARCH-01～07 全 PASS，必要修订 0；SUG-01～03 为实现参考） |
| 协调依据 | [G v1.16](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.16.md)；CONF-F4A-001～003 |
| 被复验材料 | [F4-A 铁索传导定向实施与复验材料 v1.0](file:///D:/sgs_Project/DeepSeek交付/F4-A_铁索传导定向实施与复验材料_v1.0.md) |
| 工程版本声明 | [`VersionDeclaration`](file:///D:/sgs_Project/src/version_declaration.gd) 声明 A v1.10 / B v1.3.3 / G v1.16 / P-009 v1.0 / F-ARCH-003 v1.0 / `f4a-proto-1` / `content-f3-1` |
| 复验身份与边界 | **只读复验**；复验方**不是验收方**，**本结论不表述为「F4-A 最终验收通过」，不构成架构新增 PASS，不放行 F4-B/C/F5/F6**。 |

---

## 1. 复核范围与冻结修订哈希核对结果

复验方对授权与交接范围内的 14 份源码、夹具、测试及运行入口文件进行了工作区现场 SHA-256 小写完整哈希校验（使用工作区内 Python 3.12 `hashlib.sha256` 独立计算），核对结果如下表：

| 文件路径 | 期望 SHA-256 | 实测 SHA-256 | 状态 |
|---|---|---|:---:|
| [`src/rules/settlement/damage_frame.gd`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd) | `79d284132a949345081af863839e6436755aa4296c8eb9be9e5ed6ea9c034db2` | `79d284132a949345081af863839e6436755aa4296c8eb9be9e5ed6ea9c034db2` | **一致** |
| [`src/rules/settlement/chain_conduction_frame.gd`](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd) | `6f4aa07983aefb6a01d300e2d87e8be16cd34f26ee0a6a5e47a92b212cd8a75e` | `6f4aa07983aefb6a01d300e2d87e8be16cd34f26ee0a6a5e47a92b212cd8a75e` | **一致** |
| [`src/rules/state/session_kernel.gd`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd) | `cd4b38871e243a82e863f34d761341e4de146e5c11c3047bb132b0cb0294ed25` | `cd4b38871e243a82e863f34d761341e4de146e5c11c3047bb132b0cb0294ed25` | **一致** |
| [`src/rules/settlement/frame_codec_registry.gd`](file:///D:/sgs_Project/src/rules/settlement/frame_codec_registry.gd) | `3d0ff895427a0f2ba92ad543e0f849319039d59b239c8c5f36489a22c3d8d897` | `3d0ff895427a0f2ba92ad543e0f849319039d59b239c8c5f36489a22c3d8d897` | **一致** |
| [`src/rules/state/session_snapshot.gd`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd) | `b24f36bd5fe4e8f0ad41cb89ea1307a2a63332a84ba57e023a602da23a9973b8` | `b24f36bd5fe4e8f0ad41cb89ea1307a2a63332a84ba57e023a602da23a9973b8` | **一致** |
| [`src/data/f2_enums.gd`](file:///D:/sgs_Project/src/data/f2_enums.gd) | `9f1dba2dc50a64e3168d5fdcd0b4cb3ac0cf211d36c0166ad4b50d7d39423f58` | `9f1dba2dc50a64e3168d5fdcd0b4cb3ac0cf211d36c0166ad4b50d7d39423f58` | **一致** |
| [`src/version_declaration.gd`](file:///D:/sgs_Project/src/version_declaration.gd) | `a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261` | `a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261` | **一致** |
| [`tests/unit/test_f4a_chain_conduction.gd`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd) | `54975831250b6f3249686419d86044778e84eb0514b6352ee306188a60312986` | `54975831250b6f3249686419d86044778e84eb0514b6352ee306188a60312986` | **一致** |
| [`tests/fixtures/f4a_chain_scheduler_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_scheduler_stage.gd) | `af9e25a3d2ff84e4a226b816c479d10541101da4926fe0a3f252f787bcd0661a` | `af9e25a3d2ff84e4a226b816c479d10541101da4926fe0a3f252f787bcd0661a` | **一致** |
| [`tests/unit/test_f4a_frame_codec.gd`](file:///D:/sgs_Project/tests/unit/test_f4a_frame_codec.gd) | `c21fe964f5a5dfd7526458373506fef4969f72f9c881c638eeae29ac6fc1caa9` | `c21fe964f5a5dfd7526458373506fef4969f72f9c881c638eeae29ac6fc1caa9` | **一致** |
| [`tests/unit/test_f3_basic_cards.gd`](file:///D:/sgs_Project/tests/unit/test_f3_basic_cards.gd) | `9f1127343d671c3cfae9bdda779fd281b7300f90a0bd8828aa9a9a3d5bd2ecd3` | `9f1127343d671c3cfae9bdda779fd281b7300f90a0bd8828aa9a9a3d5bd2ecd3` | **一致** |
| [`tests/fixtures/f4a_chain_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_stage.gd) | `20d05a947d5801965d91761b820019c1505f844b442133da6165441007b3a708` | `20d05a947d5801965d91761b820019c1505f844b442133da6165441007b3a708` | **一致** |
| [`tools/headless/run_f4a_tests.gd`](file:///D:/sgs_Project/tools/headless/run_f4a_tests.gd) | `75c026951c216ddaa45be67e02ec95efae8a2646a2fee9913e99612ab88a0c00` | `75c026951c216ddaa45be67e02ec95efae8a2646a2fee9913e99612ab88a0c00` | **一致** |
| [`tools/headless/run_f3_tests.gd`](file:///D:/sgs_Project/tools/headless/run_f3_tests.gd) | `5e278a30cd54ca775aa8b66535d65830ecbcb747ae576a7ec8ea52a47f645fea` | `5e278a30cd54ca775aa8b66535d65830ecbcb747ae576a7ec8ea52a47f645fea` | **一致** |

**核对结论**：14 份文件全部与冻结基线一致（14/14 MATCH），未发生基线漂移。

---

## 2. 必须复验的 7 项逐项结论

### 2.1 起点与方向 —— 【通过】
- **固化回合锚点**：[`damage_frame.gd:660-662`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L660-L662) 在批次启动时读取 `host.state.turn.turn_seat_id`，并经 [`SessionKernel.push_chain_conduction_frame()`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L773-L800) 存入调度帧 `local["anchor_seat_id"]`。
- **完整逆时针座位环（含起点本人）**：[`session_kernel.gd:162-177`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L162-L177) 实现 `seat_ring_counter_clockwise(from_seat_id)`，采用 `seat_id_list()` 升序集合经 `(start_index - offset + size * size) % size` 计算逆时针环。
  - 5 人局 anchor=3 实测环为 `[3, 2, 1, 5, 4]`（含起点本人 3，T51 验证）；
  - 5 人局 anchor=1 实测环为 `[1, 5, 4, 3, 2]`（T51 验证）；
  - 8 人局 anchor=3 实测环为 `[3, 2, 1, 8, 7, 6, 5, 4]`（T51 跨环对照验证）。
- **显式错误出口与禁止兜底**：[`damage_frame.gd:663-673`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L663-L673) 严格判定 `anchor_seat_id < 0 or host.store.player(anchor_seat_id) == null` 或环为空时，直接显式返回 `StepResultScript.make_error(&"CHAIN_NO_TURN_ANCHOR", ...)`，不存在任何以伤害来源或初始目标代填的兜底代码。
- **锚点阵亡保留原席位**：T53 与 T57-c 实测确认，当前回合角色中途阵亡后，`turn.turn_seat_id` 与调度帧 `anchor_seat_id` 依然稳定保留其原席位数（如席位 3），不发生漂移。

### 2.2 资格捕获时机 —— 【通过】
- **前置捕获点与行号**：位于 [`damage_frame.gd:385`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L385)（方法 `_step_apply()` 内）。在 `host.apply_health_loss(target_seat_id(), applied)` 扣血生效（行 369）、写入 `applied_amount`（行 370）后，立即调用 `_capture_chain_qualification(applied)`（行 420-465），**严格早于** `_step_dying()`（行 589 起）与死亡清理。
- **捕获与固化内容**：固化 `chain_qualified`、`chain_origin_target_seat_id`、`chain_source_seat_id`、`chain_attribute`、`chain_card_id`、`chain_base_amount`（行 448-452）。
- **不依赖死亡或清理后标记**：[`damage_frame.gd:626-629`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L626-L629) 的 `_step_chain()` 传导启动时仅检查固化的 `local["chain_qualified"]`，不读取 `target.alive`，不读取目标死亡清理后的横置标记；[`chain_conduction_frame.gd:236-240`](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd#L236-L240) 先按 `origin_target_seat_id` 跳过最初目标（早于存活检查），故初始目标阵亡不影响批次推进。
- **完全防止/零实际伤害不启动**：[`damage_frame.gd:427-431`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L427-L431) 将 `applied > 0` 设为资格硬性约束；T47-A 实测寒冰剑防止火杀伤害后，`chain_qualified = false`，不产生 `chain_conduction`，不重置，批次不启动。

### 2.3 单目标推进与父子生命周期 —— 【通过】
- **单目标分派**：[`chain_conduction_frame.gd:213-214`](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd#L213-L214) 步骤调度在 `STEP_DISPATCH`（行 266-289）中**仅调用一次** `host.push_chain_damage_frame()` 压入单个子帧，并记录 `current_child_frame_id` 与 `active_child_seat_id`。
- **父帧等待不提前结束**：[`chain_conduction_frame.gd:296-305`](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd#L296-L305) 的 `_step_wait()` 阶段，活动子帧未完成（`not child.done`）时直接返回 `make_ok()`，不推进检查游标、不记录完成、不置 `done = true`。
- **子伤害完整结算后才推进**：子帧自身的伤害、救援、死亡奖惩与胜负检查全部结束并出栈后，调度帧才进入 `_step_resume()`（行 310-325），将该席位加入 `completed_seat_ids`，递增 `check_cursor`，切回 `STEP_SCAN` 检查下一席。
- **全仓旧残留路径排查**：对 `src/**`、`tests/**`、`tools/**` 全量检索确认：
  - `push_chain_damage_frames` 在 `src/` 中**零命中**，全仓仅在已被取代的旧夹具 [`tests/fixtures/f4a_chain_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_stage.gd) 的历史注释中有 2 处说明，该文件已标明零引用废弃；
  - 旧字段 `chained_targets`、`chain_processed`、`chain_pending` 在 `src/` 中**零命中**。

### 2.4 基数与局部修正 —— 【通过】
- **固定基数不回写**：[`damage_frame.gd:452`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L452) 固化 `local["chain_base_amount"] = applied`；子帧由 `push_chain_damage_frame()` 注入固定基数（[`session_kernel.gd:765`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L765)）；T54 实测确认白银狮子使席位 5 减为 1 点后，后续席位 4 依然按基数 2 结算，基数从未被局部修正回写。
- **不重复加酒增伤**：子帧 `local` 不携带 `wine_boost`（[`session_kernel.gd:757-767`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L757-L767)）；T54 实测确认出牌阶段酒火杀传导时，`wine_damage_boost` 事件恰好记录 1 次，传导子帧数值不再次 +1。
- **不二次传导**：子帧带 `chain_origin_frame_id`，[`damage_frame.gd:639-646`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L639-L646) 在子帧结算收尾时调用 `_conduct_reset_once` 与 `_note_child_result_if_chain_child()` 后直接置 `STEP_DONE`，不创建新传导帧；实测整场 `chain_conduction` 启动事件恒为 1 次。
- **cause 与防具适用**：子帧 `cause` 恒为 `"chain_conduction"`（[`session_kernel.gd:759`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L759)）；`_apply_armor_modifiers()` 未对传导做任何特殊旁路；中途完全防止（阶段夹具仁王盾）不重置、不中断且继续推进后续席位。

### 2.5 进度与真实性 —— 【通过】
- **独立建模分离**：计划检查环（`planned_seat_ids`/`seat_ring`）、真实检查游标（`check_cursor`）、活动子帧（`current_child_frame_id`/`active_child_seat_id`）、真实完成/跳过序列（`completed_seat_ids`/`checked_seat_ids`/`skipped_seat_ids`）在调度帧中作为独立字段建模。
- **启动事件不含已完成列表**：[`damage_frame.gd:679-694`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L679-L694) 的 `chain_conduction` 事件字典仅记录批次与计划检查环，无 `completed_seat_ids`、`chained_targets` 或 `chain_processed`；Q03 实测断言启动事件在整环结算后依然保持原样、不被回溯改写。
- **权威事件顺序真实性**：
  - `chain_seat_checked` 在到达某席位判定时立即记录（`chain_conduction_frame.gd:348-363`）；
  - `chain_child_completed` 在子帧完整结束后的 `_step_resume()` 阶段由 `_record_completion()` 记录（行 369-393），完整记录 `applied_amount`、`prevented`、`result_captured`；
  - `chain_conduction_closed` 在整环检查完毕后记录实际的三序列。

### 2.6 死亡与终局 —— 【通过】
- **非终局死亡继续**：最初目标阵亡未终局（T52/T57-a）与中途受传导者阵亡未终局（T53/T57-c）均在完整执行濒死、救援、死亡弃牌与奖惩后，继续分派后续存活连环角色的子伤害。
- **终局立即停止且仅一次 GAME_FINISHED**：初始死亡触发终局（T57-b）批次不启动；中途受传导者死亡触发终局（T47-C/T57-d）立即熔断停止后续子帧分派，沿 14.4 技术收尾移除结算帧，`termination_state = FINISHED (2)`，`GAME_FINISHED` 事件全场严格恰好一次，后续 `advance()` 不再产生伤害与询问。
- **结果明确区分**：
  - 跳过席位：`chain_seat_checked.result` 分别为 `skip_origin_target`、`skip_dead`、`skip_not_chained`、`skip_missing`，不派发子帧，不触发传导重置；
  - 完全防止：派发子帧，`chain_child_completed` 记录 `applied_amount = 0`、`prevented = true`，不产生 `chain_damaged_and_reset`，目标保持横置；
  - 成功受伤害：派发子帧，`chain_child_completed` 记录 `applied_amount > 0`、`prevented = false`，产生 `chain_damaged_and_reset`，目标在进入濒死前被重置。

### 2.7 快照与兼容 —— 【通过】
- **真实 NEED_INPUT 挂起恢复**：
  - T56-A（初始救援挂起导出）在新规则对象中独立恢复成功，待答救援请求保留，续跑权威状态投影与不中断对照 100% 逐项吻合；
  - T56-B（传导子救援挂起、最初目标已死亡）恢复成功，活动子帧按 ID 重连，权威状态投影与对照完全一致。
- **严格校验与原子拒绝**：T56-C 覆盖 10 类篡改场景（`chain_scheduler_version` 缺失/非法、检查环不等价、游标越界、活动子帧缺失、子帧目标席位不匹配、固定基数被改、锚点被改、原伤害帧不存在、子帧归属其它批次），全部返回 `ok = false` 且 `session = null`，原会话状态指纹不变，待答请求可用，无半载入对象泄露。
- **初始者已死亡为合法状态**：[`session_snapshot.gd:507-512`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd#L507-L512) 严格遵守规格，校验时只读结构与一致性，不校验 `origin_target_seat_id` 的存活标记，初始者已死亡可正常恢复。

---

## 3. 必须独立复核的实现事实

1. **帧类型枚举与注册**：
   - [`src/data/f2_enums.gd:67`](file:///D:/sgs_Project/src/data/f2_enums.gd#L67) 中 `FrameKind.CHAIN_CONDUCTION = 13`（既有 0..12 未重排）；
   - [`FRAME_KIND_TOKENS`](file:///D:/sgs_Project/src/data/f2_enums.gd#L73) 下标 13 为 `"CHAIN_CONDUCTION"`；
   - [`FRAME_SCHEMAS`](file:///D:/sgs_Project/src/data/f2_enums.gd#L107) 登记为 `"CHAIN_CONDUCTION.v1"`；
   - [`frame_codec_registry.gd:34`](file:///D:/sgs_Project/src/rules/settlement/frame_codec_registry.gd#L34) 注册重建预加载脚本；
   - 行 189-197 在 `relink` 中按 `local["current_child_frame_id"]` 重新链接成员变量 `_active_child_frame`，对象内存地址不持久化。
2. **子帧完成结果交接与防具防止记录**：
   - [`session_kernel.gd:810-829`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L810-L829) 实现 `note_chain_child_result()`，将子帧结果写入调度帧；
   - [`damage_frame.gd:152-165`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L152-L165) 在子帧完成各路径调用交接；
   - [`damage_frame.gd:228`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L228) 防具完全防止路径显式写入 `local["applied_amount"] = 0`（非哨兵 -1），满足独立复验 N-1 修订要求。
3. **受传导者实际受伤后立即重置（幂等性）**：
   - [`damage_frame.gd:390-406`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L390-L406) 在 `_step_apply` 扣血后立即调用 `_conduct_reset_once()`；
   - 依赖处理令牌 `"CHAIN_RESET:%d" % frame_id` 确保同一帧恰好重置一次且幂等；
   - 发生在进入濒死之前，避免阵亡后残留横置标记；完全防止分支不经过此逻辑，不产生重置事件。
4. **席位集合校验（1..N）**：
   - [`chain_conduction_frame.gd:435-441`](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd#L435-L441) 与 [`session_snapshot.gd:528-531`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd#L528-L531) 按 `host.state.seat_id_list()` 实际席位集合（1..N）判定合法性，不误用 `0 <= seat < seat_count`，避免了上一轮误拒合法 5 人局席位 5 的问题。

---

## 4. 实测命令与原始统计

本轮复验所有测试与检查均在本机环境实际执行，实测命令、统计结果与日志记录如下：

### 4.1 测试套件执行结果

| 测试套件 | 实际命令 | 套件数 | 用例数 | 断言数 | 失败用例 | 运行期错误 | 退出码 | 结论 |
|---|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **F4-A 全量测试**（含 F1/F2/F3 回归） | `tools\godot.cmd --headless --path . --script res://tools/headless/run_f4a_tests.gd -- <可写证据路径>` | **25** | **230** | **3203** | **0** | **0** | **0** | **全部通过** |
| **F3 回归测试**（含 F1/F2） | `tools\godot.cmd --headless --path . --script res://tools/headless/run_f3_tests.gd -- <可写证据路径>` | **18** | **177** | **2186** | **0** | **0** | **0** | **全部通过** |

> **解释器与运行入口说明**：
> - 本机 `python` 不在系统默认 PATH，静态结构检查与 API 检查使用 DSH 内置 Python 解释器：
>   `C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`
> - 无界面 Godot 测试入口使用工程内置便携版 `D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe`（经 `tools\godot.cmd`）。
> - 环境诊断记录：由于当前控制台会话父子进程链的环境与权限继承限制，直接在当前终端子进程派生 Godot 控制台二进制可能遭遇 Windows DLL 初始化异常（`STATUS_DLL_INIT_FAILED / 0xC0000142`）；经由 WMI 清洁交互进程入口调用 `tools\godot.cmd`，Godot 4.7.2 headless 顺利执行完毕，两套件测试退出码均为 0，无任何脚本执行错误。

### 4.2 静态结构与 API 检查

```text
> & "C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe" tools/checks/lint_gdscript_structure.py
FILES=110 LINES=33500 PROBLEMS=0

> & "C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe" tools/checks/check_gdscript_api.py
FILES=110 PRELOADS=352 PROBLEMS=0
```
静态检查结果与预期 `PROBLEMS=0` 完全一致。

### 4.3 stdout / stderr 原始关键行与退出期告警（分开报告）

- **标准输出与测试结果输出**：
  ```text
  === F4-A「规则补丁与统一交互」· 无界面测试入口（含 F1/F2/F3 全量回归）===
  引擎版本：4.7.2-stable (official)
  规则依据：A v1.10
  架构依据：B v1.3.3
  缺口依据：G v1.16
  补丁依据：P-009 v1.0
  当前批次：F4-A 规则补丁与统一交互
  内容版本：content-f3-1
  协议版本：f4a-proto-1

  ---- F1 回归 ----
  ---- F2 黄金路径回归 ----
  ---- F3 卡牌与机制全量回归 ----
  ---- F4-A 规则补丁与统一交互 ----
  套件数：25，用例数：230，断言数：3203
  通过用例：230，失败用例：0，失败断言：0
  运行期错误：0
  结论：全部通过
  ```
- **stderr 启动诊断**：
  启动初期包含关于用户数据目录及根证书库读取的环境诊断信息（发生在规则代码执行前）：
  `ERROR: Could not create directory: 'C:/Users/junxu/AppData/Roaming/Godot/app_userdata'`
  `ERROR: Failed to read the root certificate store.`
  全过程**无**任何 `SCRIPT ERROR`、`Parse Error` 或 `Compile Error`。
- **退出期资源残留告警（既有 F4-L01 / GAP-F4A-006，独立报告，不计入规则失败）**：
  - F4-A 退出期原始告警：
    ```text
    WARNING: 63219 ObjectDB instances were leaked at exit (run with `--verbose` for details).
       at: cleanup (core/object/object.cpp:2536)
    ERROR: 41 resources still in use at exit (run with --verbose for details).
       at: clear (core/io/resource.cpp:822)
    ```
  - F3 回归退出期原始告警：
    ```text
    WARNING: 38663 ObjectDB instances were leaked at exit (run with `--verbose` for details).
       at: cleanup (core/object/object.cpp:2536)
    ERROR: 40 resources still in use at exit (run with --verbose for details).
       at: clear (core/io/resource.cpp:822)
    ```

---

## 5. 断言强度审查结论

复验方对 [`tests/unit/test_f4a_chain_conduction.gd`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd) 的 T46、T47、T51～T57 及 Q03 进行了逐行断言强度审查：

1. **真实事件发生顺序与强时序断言**：
   - 用例未使用泛化的集合包含检查，而是使用严格的序列数组断言（如 `_damage_targets(session) == [2, 3, 5, 4]`、`Stage.seats_of(completed) == [5, 4, 3]`）；
   - 对关键步骤的相对时序进行了显式因果断言，例如 T52 中 `ctx.check(death_index < _damage_index(session, 2))` 断言最初目标的死亡弃牌必须先于后续子伤害；T54 中 `ctx.check(_damage_index(second, 5) < _damage_index(second, 4))` 断言白银狮子独立修正必须发生在后续席位受伤害之前。
2. **断言未被削弱，且关键断言已收紧**：
   - 审查未发现任何将新规则改回旧 LIFO 顺序的断言或弱化断言；
   - 在 T47-B 中，对完全防止子帧完成记录的断言从 `<= 0` 收紧为严格的 `== 0`（行 512-513：`ctx.eq(int((completed[0] as Dictionary).get("applied_amount", -1)), 0)`），断言强度显著提高。
3. **阶段夹具范围声明诚实度**：
   - [`tests/fixtures/f4a_chain_scheduler_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_scheduler_stage.gd) 在文件头及方法注释中诚实、详细地登记了夹具的边界：
     - `substitute_active_child_context`：仅替换当前活动子帧的 `cause` 与 `card_id`，用于命中仁王盾黑色杀的完全防止分支。复验方核实代码逻辑确认：正式规则中子伤害固定为 `cause = chain_conduction`，而所有能完全防止伤害的来源（藤甲/仁王盾/寒冰剑）均要求 `cause ≠ chain_conduction`；目标死亡或已解除横置又已被调度帧在到达时拦截。因此「传导中途受害者横置但被完全防止」在**正式牌集端到端确实自然不可达**，夹具声明完全属实，无任何夸大。
     - `advance_until_action`：仅单步暂停在两次结算之间用于观测，未跳过内核任何结算步骤。
   - 复验方检索确认：`src/**` 生产代码中**不存在任何针对测试的特殊后门、测试开关或按特定测试牌名做特殊处理的代码**。

---

## 6. 问题清单（分级报告）

### 6.1 阻塞级缺陷（0 项）
本次复验在规则语义实现、调度逻辑、断言强度与快照校验中**未发现阻塞级缺陷**。

### 6.2 非阻塞项与已知项追踪

| 编号 | 状态 | 类别 | 现象与根因 | 位置 | 影响与建议 |
|---|---|---|---|---|---|
| **N-1** | **已闭合** | 字段精度 | 防具完全防止路径曾返回哨兵 `-1`。现已显式置 `applied_amount = 0`，T47-B 已收紧断言 `== 0` 并通过。 | [`damage_frame.gd:228`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L228) | 已修复并闭合。 |
| **N-2** | 保持开放 | 快照完整性 | 规则快照导出键不包含 `victory` 与 `finished`。对已终局会话导出快照后再恢复，虽返回 `ok=true`，但因 `victory=null` 导致后续 `advance()` 报 `NO_ACTIVE_FRAME` 错误。 | [`session_snapshot.gd:85-129`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd#L85-L129) | 不影响本批门禁（本批 T56 只要求 NEED_INPUT 挂起时往返）；建议在 F4-B 完整快照中统一支持。 |
| **N-3** | **已处置** | 代码整洁 | 旧夹具 [`f4a_chain_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_stage.gd) 零引用，其注释引用已删除的旧函数。已添加历史资产头注释说明其被取代。 | [`tests/fixtures/f4a_chain_stage.gd:1-10`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_stage.gd#L1-L10) | 已处置，保持现状保留追溯。 |
| **N-4** | **已解决** | 文书一致性 | DeepSeek 交付材料与 4 份历史材料同步，14 份冻结修订文件哈希全量一致。 | `DeepSeek交付/` | 已解决。 |
| **N-5** | 保持登记 | 文书滞后 | [`项目入口与版本索引.md:17`](file:///D:/sgs_Project/项目入口与版本索引.md#L17) 当前工程版本描述滞后（仍写 A v1.9 等）。 | `项目入口与版本索引.md:17` | 属 GPT 侧文书，代码中 `version_declaration.gd` 已切到 A v1.10 等现行标准，不影响实现。 |
| **N-6** | 保持开放 | 调试接口 | 使用调试单步 `step_once()` 步进到终局时，`advance()` 因 `finished=true` 在顶部短路，导致技术收尾未运行。正式 `advance()` 运行路径正常。 | [`session_kernel.gd:1323-1326`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L1323-L1326) | 预先存在，非本批引入，不影响正式游戏推进。 |
| **N-7** | 保持登记 | 文书细节 | 材料 §3.1 记录行数 33489，当前实测 33500（因夹具注释与测试编辑增加 11 行）；`DeepSeek交付/__write_probe.md` 存在 0 字节探针残留文件。 | `DeepSeek交付/__write_probe.md` | 由具备目录 ACL 权限方删除临时空文件即可，不影响规则交付。 |
| **GAP-F4A-002** | 保持开放 | 规格缺口 | 传导子伤害被完全防止在正式牌集端到端不可达，仅阶段夹具验证契约。 | `DeepSeek交付/F4-A_规格缺口清单.md` | 属规则与牌集设计特性，已诚实声明。 |
| **GAP-F4A-008** | 保持开放 | 规格缺口 | 批次中途改变连环状态在正式牌集端到端不可达，仅阶段夹具验证契约。 | `DeepSeek交付/F4-A_规格缺口清单.md` | 属规则与牌集设计特性，已诚实声明。 |
| **GAP-F4A-006** | 保持开放 | 资源残留 | 退出期存在 ObjectDB 与资源残留告警（F4-L01）。 | 引擎退出日志 | 属 F4 生命周期治理范围，与规则结论分开汇报。 |

---

## 7. 未复验项与残余风险

1. **未复验项**：
   - 附录 E L4 的整局回归用例（R-01～R-05）：不属于本批 F4-A 定向工程范围（本批范围为 F4-A 全量 25 套件与 F3 回归 18 套件）；
   - F4-B 控制器层跨场景快照、磁盘持久化与回放驱动：不属于本批规则层实施范围。
2. **残余风险评估**：
   - 规则核心层（起点逆时针、伤害资格不可变捕获、单子帧调度、固定基数防回写、真实进度建模、死亡与终局熔断、快照拒绝矩阵）表现高度稳健；
   - 剩余非阻塞风险主要在于终局状态导出未包含 `victory`（N-2，属 F4-B 快照治理范围）以及退出期 ObjectDB 泄漏（F4-L01，属生命周期管理范围）。

---

## 8. 一句话总体结论

**本次定向代码与测试复验确认：F4-A／P-009 铁索传导的 14 份代码与测试冻结修订哈希完全一致，所检 7 项关键规则契约与 4 项实现事实全部通过，断言强度符合新规则且夹具范围诚实声明，无阻塞级缺陷；但本报告仅作为定向技术复验意见，明确不构成 F4-A 最终验收通过，不构成架构新增 PASS，亦不放行 F4-B/C/F5/F6。**
