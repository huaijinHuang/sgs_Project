# F4-A 铁索传导定向实施与复验材料 v1.0

| 项 | 内容 |
|---|---|
| 材料编号与版本 | F4-A-CHAIN-IMPL-REPORT-001，v1.0，2026-10-01，America/New_York |
| 实施方 | DeepSeek（规则层工程实施与测试） |
| 授权单据 | [HANDOVER-F4-A-CHAIN-IMPL-001 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导定向工程实施交接_v1.0.md) |
| 规则依据 | [A v1.10](../../docs/rules/三国杀游戏创新与复刻_规则与需求设定集_v1.10.md)（2.11、2.12、附录 E T46／T47／T51～T57）；[P-009 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导顺序与阵亡补丁_P-009_v1.0.md)（第 2／3／4／5 节，继承 P-008 v1.0 未改条文） |
| 架构依据 | [B v1.3.3](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md) 第 15.3 节（交叉 14.4／16.8／17／20）；[F-ARCH-003 v1.0](../独立审计与策略返修/三国杀游戏创新与复刻_铁索传导架构增量审计_F-ARCH-003_v1.0.md)（CHAIN-ARCH-01～07 全部 PASS，必要修订 0；SUG-01～03 为实现参考） |
| 协调依据 | [G v1.16](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.16.md)；CONF-F4A-001～003 |
| 工程版本声明 | **A v1.10 / B v1.3.3 / G v1.16**（唯一声明点 `src/version_declaration.gd`）；补丁 **P-009 v1.0**；架构审计 **F-ARCH-003 v1.0** |
| 协议／内容版本 | `f4a-proto-1`（输入协议未变）、`content-f3-1`（牌表未变）；**均未递增** |
| 工作区身份 | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的**未提交工作区**（F3 已验收增量 + F4-A 增量 + 本轮 P-009 增量），未创建新提交 |
| 结论边界 | 本材料只声明实施了交接单范围内的规则修正、最小规则快照／帧 codec 与测试及其实测结果；**不自行宣布 F4-A 最终验收、不宣布架构新增 PASS、不放行 F4-B／C／F5／F6**；交 Gemini 定向代码与测试复验 |
| 历史身份 | 上一轮材料（[F4-A 交付报告 v1.0](F4-A_交付报告_v1.0.md)、[F4-A 实施记录](F4-A_实施记录.md)、[F4-A 证据_测试结果](F4-A_证据_测试结果.md) 第 1～3 节、[F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md)、[F4-A 规格缺口清单](F4-A_规格缺口清单.md) 第 1～4 节）**原样保留**；其中的 222／2906、177／2184 只作历史对照，不是本轮结果 |

---

## 1. 范围、契约落位与实现选择

### 1.1 交接单第 2 节七项要求的落位

| 要求 | 落位（文件与方法） | 说明 |
|---|---|---|
| 1 初始横置者实际受伤时保存传导资格与固定上下文；初始伤害／救援／死亡完成后未终局则启动；移除「初始者已死亡即取消传导」 | `damage_frame.gd` `_capture_chain_qualification()`（在 `STEP_APPLY` 扣血生效后、`STEP_DYING` 之前）、`_step_chain()` | 固化 `chain_qualified`／`chain_origin_target_seat_id`／`chain_source_seat_id`／`chain_attribute`／`chain_card_id`／`chain_base_amount`；`_step_chain` 不再读取目标存活或当前横置标记来决定是否启动 |
| 2 以当前回合角色原席位为锚点，完整逆时针环含起点本人；到达时检查当前状态、跳过最初目标、死者、非连环者；锚点阵亡仍保留原席位 | `damage_frame._step_chain()` 读取并固化 `turn.turn_seat_id` 与 `seat_ring_counter_clockwise(anchor)`；`chain_conduction_frame._step_scan()` 逐席实时判定 | 五人锚点 3 的环为 `[3,2,1,5,4]`；无有效锚点返回显式错误 `CHAIN_NO_TURN_ANCHOR`（不以来源／初始目标兜底） |
| 3 一次只分派一个子伤害，完整结算后才推进下一席；父帧不提前结束；不一次压入全体子帧靠 LIFO 排序 | `chain_conduction_frame.gd` 步骤 `SCAN → DISPATCH → WAIT → RESUME → DONE`；`session_kernel.push_chain_damage_frame()` 一次只压一个 | 原 `push_chain_damage_frames()`（批量压栈）已删除；全仓无残留调用 |
| 4 同来源同属性、基数固定为最初目标最终实际伤害；子目标独立修正、不回写、不重复加酒、不二次传导；保留 `chain_conduction` 与武器／防具适用范围；初始完全防止不启动、中途完全防止不重置且继续 | `_capture_chain_qualification()`（基数）、`push_chain_damage_frame()`（子帧只带固定基数）、`damage_frame._step_before_cause()`（防具路径不变）、子帧不发起新批次 | 子帧 `cause="chain_conduction"`，`local` 不含 `wine_boost`，防具修正仍在 `_apply_armor_modifiers()` 内按 `cause`／属性判定 |
| 5 分离计划检查环、真实检查游标、活动子帧与实际完成结果；日志只记录真实进度 | 调度帧 `local`：`planned_seat_ids`／`seat_ring`、`check_cursor`、`current_child_frame_id`／`active_child_seat_id`、`completed_seat_ids`／`checked_seat_ids`／`skipped_seat_ids`；事件 `chain_conduction`（只含批次与计划环）、`chain_seat_checked`、`chain_child_dispatched`、`chain_child_completed`、`chain_conduction_closed` | 启动事件**不含**任何已完成列表；`chain_seat_checked` 每个到达席位恰一条（`damaged` / `skip_origin_target` / `skip_dead` / `skip_not_chained` / `skip_missing`） |
| 6 扩充既有最小规则快照／帧 codec，支持初始救援与传导子救援等待中导出与独立恢复；严格校验、原子拒绝非法或旧不兼容状态 | 新增 `FrameKind.CHAIN_CONDUCTION = 13` 与 `CHAIN_CONDUCTION.v1`；`frame_codec_registry` 注册与 relink；`session_snapshot` 新增 `versions.chain_scheduler_version` 与导入后严格校验 | schema 仍为 `f4a-rule-snapshot-1`；旧状态（缺 `chain_scheduler_version`）与非法状态一律原子拒绝且原会话不变；初始者已死亡是合法可恢复状态 |
| 7 保留 Q01／Q02 既有成果；只改本批及其必要直接依赖，不顺带重构，不合并 F4-B／C | 见第 4 节改动清单 | 未改 F4-B 控制器／磁盘记录／回放／玩家界面；未改 GPT／Gemini 文书 |

### 1.2 F-ARCH-003 三项非阻塞建议的实施解释

| 建议 | 本批选择 | 理由 |
|---|---|---|
| SUG-01 调度状态机与父子帧生命周期 | 选择**专属调度帧** `ChainConductionFrame`（`FrameKind.CHAIN_CONDUCTION = 13`），原伤害帧 ID（`origin_frame_id`）与调度帧 ID（`scheduler_frame_id`）**分别保存、不强制相同** | 交接单第 21 行明确授权该分别处理；专属帧使「父帧等待期不提前结束」由帧身份本身保证（原帧在启动后即结束，调度帧独立持有游标） |
| SUG-02 资格与不可变上下文的前置捕获时机 | 采纳，且**前置到 `STEP_APPLY` 扣血生效之后、`STEP_DYING` 之前**（比建议中的「进入濒死或死亡处理之前」更早一个步骤边界） | 实际伤害数值 `applied_amount` 恰在 `STEP_APPLY` 产生；在此处捕获可同时满足「最终实际伤害基数」与「死亡清理之前」两项要求 |
| SUG-03 快照数据结构版本隔离与旧格式显式拒绝 | 采纳但**不照抄示例字段名与错误码**：使用 `versions.chain_scheduler_version`（值 = `FRAME_SCHEMA_VERSION`），拒绝信息含 `UNSUPPORTED_SNAPSHOT` 文本；不新增固定协议 | 交接单第 21 行明确「不把建议中的示例字段和错误码当成新增固定协议」 |

### 1.3 事件与字段契约（本批新增，供复验对照）

| 事件（`PHASE_ACTION` 的 `action`） | 关键字段 | 语义 |
|---|---|---|
| `chain_qualification_evaluated` | `qualified`、`reason`、`applied_amount`、`attribute`、`source_seat_id`、`card_id`、`chain_base_amount`（成立时） | 实际扣血后、死亡清理前的资格判定 |
| `chain_conduction` | `origin_frame_id`、`origin_target_seat_id`、`source_seat_id`、`attribute`、`chain_base_amount`、`amount`、`card_id`、`anchor_seat_id`、`planned_seat_ids`、`scheduler_frame_id`、`scheduler_parent_frame_id` | 批次启动；**只记录批次与计划检查环** |
| `chain_seat_checked` | `seat_id`、`ring_index`、`result`、`applied_amount`／`prevented`（`damaged` 时）、`checked_count_after` | 到达每一席的真实结果 |
| `chain_child_dispatched` | `scheduler_frame_id`、`child_frame_id`、`seat_id`、`ring_index`、`chain_base_amount` | 分派单个子伤害 |
| `chain_child_completed` | `scheduler_frame_id`、`child_frame_id`、`seat_id`、`applied_amount`、`prevented`、`result_captured`、`ring_index` | 子伤害完整结束后的真实结果 |
| `chain_damaged_and_reset` | `seat_id`、`source_seat_id`、`attribute`、`amount`、`card_id`、`origin_frame_id` | **实际受伤**后按既有规则重置（完全防止者不产生） |
| `chain_conduction_closed` | `planned_seat_ids`、`checked_seat_ids`、`completed_seat_ids`、`skipped_seat_ids`、`anchor_seat_id` | 整环检查完毕的真实序列 |

- 已**废弃**的旧字段：`chain_pending`、`chain_processed`、`chained_targets`（旧「压栈前预填计划集合」语义）。新模型用「计划环 + 真实游标 + 活动子帧 + 真实完成序列」四者替代。
- 调度帧 `local` 字段（持久化）：`origin_frame_id`、`origin_target_seat_id`、`source_seat_id`、`attribute`（`int`，`CardEnums.DamageAttribute`）、`chain_base_amount`、`card_id`、`anchor_seat_id`、`seat_ring`、`planned_seat_ids`、`check_cursor`、`completed_seat_ids`、`checked_seat_ids`、`skipped_seat_ids`、`current_child_frame_id`、`active_child_seat_id`。

---

## 2. 逐项实施／用例映射

| 用例 | 承载实现 | 用例函数（`tests/unit/test_f4a_chain_conduction.gd`） | 断言数 | 实测 |
|---|---|---|---|---|
| T46 | 计划环／真实游标分离、固定基数、逐席实时检查 | `_test_t46_new_ring_fixed_base_and_independent_modifiers` | 51 | 通过 |
| T47 | 初始完全防止不启动（真实寒冰剑 + 对照） | `_test_t47_initial_full_prevention_no_start` | 30 | 通过 |
| T47 | 普通伤害从不传导（保留原覆盖方向） | `_test_t47_normal_damage_never_conducts` | 9 | 通过 |
| T47 | 中途完全防止不中断（阶段夹具） | `_test_t47_middle_full_prevention_continues` | 29 | 通过 |
| T47 | 中途终局立即停止 | `_test_t47_terminal_stops_remaining_chain` | 20 | 通过 |
| T51 | 五人锚点 3 的完整逆时针环（起点本人首先检查） | `_test_t51_five_player_ring_from_anchor` | 26 | 通过 |
| T51 | 八人局跨环对照 | `_test_t51_eight_player_cross_ring` | 9 | 通过 |
| T52 | 最初目标阵亡且未终局继续传导 | `_test_t52_origin_death_nonterminal_continues` | 22 | 通过 |
| T53 | 中途阵亡且未终局、锚点保留原席位 | `_test_t53_mid_death_nonterminal_anchor_preserved` | 20 | 通过 |
| T54 | 两组固定基数例证 + 白银狮子独立修正 | `_test_t54_two_fixed_base_examples_and_baiyin` | 25 | 通过 |
| T54 | 酒不重复增伤（真实出牌流程） | `_test_t54_wine_not_reapplied_to_children` | 19 | 通过 |
| T55 | 到达时实时检查连环状态（阶段夹具） | `_test_t55_arrival_time_chain_state_check` | 18 | 通过 |
| T56 | 初始救援等待中导出与独立恢复 | `_test_t56_restore_initial_rescue` | 19 | 通过 |
| T56 | 传导子救援等待中恢复（含初始者已死亡） | `_test_t56_restore_child_rescue_after_origin_death` | 25 | 通过 |
| T56 | 篡改快照原子拒绝且原会话不变 | `_test_t56_snapshot_tamper_rejected` | 20 | 通过 |
| T57 | 初始／中途 × 终局／非终局四组合 | `_test_t57_death_terminal_vs_nonterminal_matrix` | 47 | 通过 |
| Q03 | 真实进度语义（旧 LIFO 断言按新规则重写） | `_test_q03_real_progress_not_plan` | 34 | 通过 |

- 本套件合计 **17 用例 / 423 断言**，全部通过。
- 冲突与终局对照（T57）、拒绝矩阵（T56）与中途死亡续传（T52／T53）的**独立第三方期望**另由本轮定向探针复算：`.tools/f4a-chain/probe_term2.log`（初始终局／初始非终局／中途非终局三条伤害序列）、`.tools/f4a-chain/probe-snap14.log`（快照往返与 7 类拒绝）、`.tools/f4a-chain/probe-child2.log`（成功受伤与完全防止的完成记录区别）。
- 既有 F3 火杀传导用例（`tests/unit/test_f3_basic_cards.gd`）按新事件契约加强：`chained_targets` → `planned_seat_ids` + `anchor_seat_id` + 由 `chain_seat_checked(result=damaged)` 推得的真实受伤席位，断言数 2184 → 2186，**未删除任何断言**。

---

## 3. 真实测试结果与原始日志路径

### 3.1 命令与统计（全部为本轮真实运行）

| 入口 | 实际命令 | 套件 | 用例 | 断言 | 失败用例 | 失败断言 | 运行期错误 | SCRIPT/Parse/Compile Error | 引擎退出码 |
|---|---|---|---|---|---|---|---|---|---|
| F4-A 全量（F1+F2+F3 回归 + F4-A 新增） | `& .\tools\godot.cmd --headless --path . --script res://tools/headless/run_f4a_tests.gd -- ".tools/f4a-chain/final/f4a-evidence.md"` | 25 | **230** | **3203** | 0 | 0 | 0 | 0 | **0** |
| F3 回归（含 F1／F2） | `& .\tools\godot.cmd --headless --path . --script res://tools/headless/run_f3_tests.gd -- ".tools/f4a-chain/final/f3-evidence.md"` | 18 | 177 | **2186** | 0 | 0 | 0 | 0 | **0** |
| 结构检查 | `& <bundled-python> tools/checks/lint_gdscript_structure.py` | — | — | — | — | — | — | — | **0**（`FILES=110 LINES=33500 PROBLEMS=0`） |
| API 检查 | `& <bundled-python> tools/checks/check_gdscript_api.py` | — | — | — | — | — | — | — | **0**（`FILES=110 PRELOADS=352 PROBLEMS=0`） |

> `<bundled-python>` = `C:\Users\junxu\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`
> （本机 `python` 不在 PATH；未安装任何新工具，未修改检查脚本）。

### 3.2 stdout／stderr 与资源残留（分别报告）

| 项目 | 结果 |
|---|---|
| stdout | `.tools/f4a-chain/final/f4a-run.log`、`.tools/f4a-chain/final/f4a-run3.log`（F4-A）；`.tools/f4a-chain/final/f3-run.log`（F3）；`.tools/f4a-chain/lint.log`、`.tools/f4a-chain/api.log`（检查） |
| stderr | 无 `SCRIPT ERROR`／`Parse Error`／`Compile Error`；含 `Could not create directory: 'C:/Users/junxu/AppData/Roaming/Godot/app_userdata'`、`Error attempting to create data dir`、`Failed to read the root certificate store.`（引擎启动期的沙箱／环境诊断，发生在规则代码运行之前） |
| 退出资源残留 | F4-A 入口：`WARNING: 63219 ObjectDB instances were leaked at exit`、`ERROR: 41 resources still in use at exit`；F3 入口原始行见 `.tools/f4a-chain/final/f3-run.log`。属既有 **F4-L01**（GAP-F4A-006），本批如实分别报告，**不以引擎退出码 0 声称告警消失**，也不把全部残留归因于运行环境 |
| 引擎生成的逐用例表 | `.tools/f4a-chain/final/f4a-evidence.md`（F4-A，230 用例）、`.tools/f4a-chain/final/f3-evidence.md`（F3，177 用例） |
| 证据文件回填 | `archive/阶段实施与测试证据/F4-A_证据_测试结果.md` 与 `archive/阶段实施与测试证据/F3_证据_测试结果.md` 本轮采用「顶部新增本轮摘要 + 保留历史身份」的方式同步；本机 Godot 进程对 `archive/阶段实施与测试证据/` 无写权限（`FileAccess.open` 错误码 12），引擎输出以副本形式保存在 `.tools/f4a-chain/final/` 并在材料中引用 |

### 3.3 历史基线的处理

| 基线 | 数字 | 本轮处理 |
|---|---|---|
| F4-A（HANDOVER-F4-A-FIX-001 轮） | 25 套件／222 用例／2906 断言 | 仅作历史对照，**不作为本轮结果**；原文保留于 [F4-A 证据_测试结果](F4-A_证据_测试结果.md) 第 1～3 节与 [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md) |
| F3（上一轮） | 18 套件／177 用例／2184 断言 | 同上；本轮 2186（加强 2 条断言） |
| F3 修复基线 | 18 套件／177 用例／2163 断言 | 同上 |
| F3 原验收 | 18 套件／173 用例／2048 断言 | 同上（保留为 F3 交付时的历史身份） |

---

## 4. 改动文件清单与完整 SHA-256

> 快照时间：2026-10-01（本轮工作区最终状态）。SHA-256 为**小写十六进制完整值**。

### 4.1 新增文件

| 文件 | 字节 | SHA-256 | 说明 |
|---|---:|---|---|
| `src/rules/settlement/chain_conduction_frame.gd` | 23007 | `6f4aa07983aefb6a01d300e2d87e8be16cd34f26ee0a6a5e47a92b212cd8a75e` | 传导批次专属调度帧（`FrameKind.CHAIN_CONDUCTION`） |
| `tests/fixtures/f4a_chain_scheduler_stage.gd` | 14317 | `af9e25a3d2ff84e4a226b816c479d10541101da4926fe0a3f252f787bcd0661a` | 测试用阶段夹具（回合锚点、单步中途观测、活动子帧依赖替身、权威投影、快照篡改辅助） |
| `archive/阶段实施与测试证据/F4-A_铁索传导定向实施与复验材料_v1.0.md` | 本文件 | 见第 4.4 节（自引用哈希不写入本文件，避免自指失真） | 本批新增汇总材料 |

### 4.2 修改文件（本批）

| 文件 | 字节 | SHA-256 | 本批改动摘要 |
|---|---:|---|---|
| `src/rules/settlement/damage_frame.gd` | 32877 | `79d284132a949345081af863839e6436755aa4296c8eb9be9e5ed6ea9c034db2` | 资格前置捕获；`_step_chain` 改为唯一启动点（锚点／环节／单帧分派）；子帧受伤即重置（幂等）并在完成时交接结果；提前防止路径也交接结果；完全防止分支显式 `applied_amount = 0`（不留哨兵 -1） |
| `src/rules/state/session_kernel.gd` | 110075 | `cd4b38871e243a82e863f34d761341e4de146e5c11c3047bb132b0cb0294ed25` | 删除批量压栈 `push_chain_damage_frames`；新增 `push_chain_damage_frame`、`push_chain_conduction_frame`、`conduct_chain_reset`、`note_chain_child_result` |
| `src/rules/settlement/frame_codec_registry.gd` | 10413 | `3d0ff895427a0f2ba92ad543e0f849319039d59b239c8c5f36489a22c3d8d897` | 注册 `CHAIN_CONDUCTION` 重建脚本；relink 按帧 ID 重连 `_active_child_frame` |
| `src/rules/state/session_snapshot.gd` | 30414 | `b24f36bd5fe4e8f0ad41cb89ea1307a2a63332a84ba57e023a602da23a9973b8` | `versions.chain_scheduler_version` 门禁；导入后 CHAIN_CONDUCTION 严格校验（按席位集合判定合法性） |
| `src/data/f2_enums.gd` | 10773 | `9f1dba2dc50a64e3168d5fdcd0b4cb3ac0cf211d36c0166ad4b50d7d39423f58` | 追加 `CHAIN_CONDUCTION=13`、token、token→枚举、`CHAIN_CONDUCTION.v1`（既有 0..12 未重排） |
| `src/version_declaration.gd` | 2797 | `a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261` | A v1.10／B v1.3.3／G v1.16／P-009 v1.0／F-ARCH-003 v1.0；协议与内容版本未变 |
| `tools/headless/run_f4a_tests.gd` | 5941 | `75c026951c216ddaa45be67e02ec95efae8a2646a2fee9913e99612ab88a0c00` | 证据依据字符串同步现行版本（A v1.10 / B v1.3.3 / G v1.16 / P-009 v1.0 / F-ARCH-003 v1.0） |
| `tools/headless/run_f3_tests.gd` | 5707 | `5e278a30cd54ca775aa8b66535d65830ecbcb747ae576a7ec8ea52a47f645fea` | 证据依据字符串标注「F3 原依据 + 本次在现行规范下回归」 |
| `tests/unit/test_f4a_chain_conduction.gd` | 81791 | `54975831250b6f3249686419d86044778e84eb0514b6352ee306188a60312986` | 整文件重写：T46／T47 按新规则更新，新增 T51～T57 与 Q03 真实进度语义；T47-B「完全防止子帧」断言由 `<= 0` 收紧为 `== 0`（独立复验 N-1；此哈希为 13:35:32 收紧后版本） |
| `tests/unit/test_f4a_frame_codec.gd` | 9067 | `c21fe964f5a5dfd7526458373506fef4969f72f9c881c638eeae29ac6fc1caa9` | 帧类型 token 表 13 → 14；新增 `CHAIN_CONDUCTION` 枚举／schema／重建脚本断言 |
| `tests/unit/test_f3_basic_cards.gd` | 24306 | `9f1127343d671c3cfae9bdda779fd281b7300f90a0bd8828aa9a9a3d5bd2ecd3` | 火杀传导用例按新事件契约加强（2184 → 2186 断言，未删断言） |
| `tests/fixtures/f4a_chain_stage.gd` | 6357 | `20d05a947d5801965d91761b820019c1505f844b442133da6165441007b3a708` | **逻辑未改动**；按独立复验 N-3 只新增文件头历史资产注释（上一轮 AUD-F4A-Q02／Q03 资产、已被 `f4a_chain_scheduler_stage.gd` 取代、全仓零引用保留追溯；其注释引用的 `push_chain_damage_frames` 已在本批删除，不得作为实现／断言依据） |
| `archive/阶段实施与测试证据/F4-A_交付报告_v1.0.md` | — | — | 顶部新增「P-009 定向实施轮同步」，正文历史身份原样保留 |
| `archive/阶段实施与测试证据/F4-A_实施记录.md` | — | — | 顶部同步 + 新增第 8 节「P-009 铁索传导定向实施」 |
| `archive/阶段实施与测试证据/F4-A_证据_测试结果.md` | — | — | 顶部新增 P-009 轮结果与第 5 节原始输出摘要，原第 1～4 节标注为历史身份保留 |
| `archive/阶段实施与测试证据/F3_证据_测试结果.md` | — | — | 顶部新增 P-009 回归轮结果，正文标注为历史身份保留 |
| `archive/阶段实施与测试证据/F4-A_规格缺口清单.md` | — | — | 顶部新增本轮缺口状态变更（GAP-F4A-007 闭合、GAP-F4A-002 保持开放、新增 GAP-F4A-008） |

### 4.3 未改动的关键约束

- 未修改 GPT 规范（A／B／G／P／交接单）与 Gemini 报告（含 F-ARCH-003）任何文件。
- 未修改牌表与内容数据（`data/**`），未修改 F4-A 其他套件（`test_f4a_dual_sword`／`test_f4a_harvest_pool`／`test_f4a_halberd_targets`／`test_f4a_input_protocol`／`test_f4a_judgment_no_result`）。
- 未创建提交，未回退任何既有成果。

### 4.4 交付材料的哈希记录方式（含一处本机权限限制）

- 源码与测试文件的完整 SHA-256 见第 4.1／4.2 节（由 `Get-FileHash -Algorithm SHA256` 实测）。
- **本材料自身不写入自引用哈希**（任何写入都会改变其哈希，写入值必然失真）；复核时请直接对工作区
  文件计算 SHA-256。独立复验方在 N-4 复核时对本材料的**中间修订**记录为
  `5f604df5e8e1f92e5315a24ee7baf70579c58492abfc4333d07e54f70b48f4ba`（32146 字节，13:36:23），
  其后本材料又做了 N-7 文书刷新（`LINES` 计数与哈希表说明），因此**当前文件哈希以工作区实测为准**；
  本材料在最终定稿后由第三方独立复算并记录（见独立复验报告 §9 的第 2 轮收尾复验一节，以及
  材料定稿后的冻结运行日志 `.tools/f4a-chain/final/`）。**本文件内不记录自引用哈希值**，
  以免每次写入都使该值失效——这是有意的记录方式，而非缺少哈希。
- 最终一致性冻结运行（材料定稿后）：F4-A `25 套件 / 230 用例 / 3203 断言 / 失败 0 / 运行期错误 0 / 退出码 0`
  （`.tools/f4a-chain/final/f4a-freeze.log`）；F3 `18 / 177 / 2186 / 失败 0 / 退出码 0`
  （`.tools/f4a-chain/final/f3-freeze.log`）；两日志 `SCRIPT ERROR|Parse Error|Compile Error` 计数均为 0。
- 本机限制（如实登记）：`archive/阶段实施与测试证据/` 目录对本机 Godot 进程**不可写**（`FileAccess.open` 错误码 12），
  且对本会话的 `pwsh` 无删除／移动权限（`Remove-Item`／`Move-Item`／`[IO.File]::Delete` 均返回
  「访问被拒绝」）。因此：
  1. 引擎输出以副本形式保存在 `.tools/f4a-chain/final/`，交付材料以「人工写入」方式回填（内容来自引擎输出原文）；
  2. 探针期由本文件写工具在 `archive/阶段实施与测试证据/` 创建了一个**零字节**临时文件
     `__write_probe.md`（用于判定该目录的写入能力），因上述权限限制无法由本会话删除，
     **内容为空、不参与任何交付内容**；建议由具备目录 ACL 维护权限的一方删除。


---

## 5. 快照兼容决策

| 决策项 | 结果 | 依据 |
|---|---|---|
| 快照 schema | 保留 `f4a-rule-snapshot-1`（同批次内的最小规则快照结构） | 交接单第 54 行要求「快照／帧结构不兼容则采用必要 schema／快照版本隔离」；本批以**字段级显式版本**隔离传导调度状态，未改变既有快照 schema 字符串 |
| 传导调度兼容版本 | `versions.chain_scheduler_version = FRAME_SCHEMA_VERSION`（当前 1） | 旧快照缺该键 → **原子拒绝**（`problems` 含 `UNSUPPORTED_SNAPSHOT`，`session=null`），不猜测补齐、不静默迁移 |
| 帧类型与 schema | 新增 `CHAIN_CONDUCTION`（枚举值 13，追加在既有 0..12 之后）与 `CHAIN_CONDUCTION.v1`；`FRAME_SCHEMA_VERSION` 保持 1 | 既有帧类型不重排；未登记类型／schema 冲突／含活对象状态仍一律拒绝 |
| 活动子帧引用 | 只持久化 `current_child_frame_id`（整数）；恢复后按帧 ID 重连到帧对象 `_active_child_frame`，对象地址与闭包不入快照 | 与既有 relink 机制一致 |
| 导入后严格校验 | 锚点属会话席位集合、环非空且长度为席位数、环元素合法且无重复、环与「锚点起算的逆时针环」逐元素等价、`0 <= check_cursor <= ring.size()`、完成／已检查序列无重复且不越界、固定上下文为整数且基数非负、属性仅火／雷、原帧与活动子帧引用存在于重建帧集合、活动子帧席位与其目标席位一致、子帧归属与基数／来源一致 | B v1.3.3 15.3「最小恢复与兼容」；F-ARCH-003 SUG-03 |
| 合法但「危险」的状态 | **初始者已死亡**、最初目标已重置、来源已阵亡：均为合法可恢复状态，导入校验**不读取其存活标记**、不扫描现存角色重造批次信息 | 交接单第 30 行、B 15.3 |
| 协议／内容版本 | `f4a-proto-1`、`content-f3-1` 保持不变 | 输入协议语义未变、牌表未变 |

---

## 6. 夹具范围与自然可达性声明

| 夹具／场景 | 性质 | 声明 |
|---|---|---|
| 回合锚点建立（`f4a_chain_scheduler_stage.establish_turn_anchor`） | **正式入口可达** | 用 `advance`／`submit_decision` 真实推进整回合；不使用来源或初始目标兜底 |
| 传导子伤害被完全防止（T47-B） | **阶段夹具／非正式牌集自然可达** | 正式牌集中能完全防止传导子伤害的来源（藤甲免疫类、仁王盾黑色杀、寒冰剑替代效果）均要求 `cause ≠ chain_conduction`；本批不改 `cause`。夹具**只替换当前活动子帧的 `cause`／`card_id`**，其余（真实 `DamageFrame` 步骤、真实帧栈、真实防具判定、真实事件日志、真实固定基数与前缀子帧）完全未经替换。对应 GAP-F4A-002 |
| 批次中途改变连环状态（T55） | **阶段夹具／非正式牌集自然可达** | 当前无界面阶段没有正式牌效能在调度器两次检查之间行动；夹具用 `step_once` 停在两次真实结算之间，改变本身仍走内核既有 `set_chained` 入口，不私有写状态。对应新增 GAP-F4A-008 |
| 初始／中途死亡、终局截断、固定基数与防具修正、酒不重复增伤、快照往返与拒绝 | **正式入口／正式牌集可达** | 均经真实伤害帧、真实救援与死亡结算驱动；T54 酒用例走真实出牌流程（酒 + 火杀） |
| 无有效回合锚点的异常状态 | **置景可构造（非自然对局状态）** | `turn.turn_seat_id < 0` 时传导批次返回显式错误 `CHAIN_NO_TURN_ANCHOR`；正常对局在回合开始时即写入合法锚点 |
| 未引入任何正式测试开关 | — | 未在 `src/` 添加测试开关、未按牌名特判、未修改免疫规则、未跳过结算步骤 |

---

## 7. 未解决限制与待裁决项

1. **GAP-F4A-002（保持开放，MINOR）**：传导子伤害被完全防止在正式牌集端到端不可达；T47-B 仅以阶段夹具验证契约分支。是否让正式牌集可达（最小方案：传导子帧保留原伤害 `cause` 供防具判定）需先由 GPT／需求方裁决「传导伤害是否继承原 `cause`」这一规范歧义，本批不擅自变更。
2. **GAP-F4A-008（新增，INFO）**：批次中途改变连环状态在正式牌集端到端不可达；T55 仅以阶段夹具验证「到达时实时检查」的调度契约。
3. **GAP-F4A-006／F4-L01（保持开放）**：退出时 ObjectDB 与资源残留（本轮 F4-A 63219／41），未定位全部来源；本批只如实报告，不宣称告警消除。
4. **GAP-F4A-003（保持开放）**：持有活对象处理器（`local["handler"]`）的帧仍拒绝加载；完整 FrameCodecRegistry 属 F4-B。
5. **GAP-F4A-001／004／005**：状态不变（视为杀 × 方天、未答复超时、F3 阶段例外）。
6. **本批未做**：F4-B 控制器／投影／输入记录／完整快照／回放；F4-C 表现树与动画；玩家界面；武将技能内容；牌表变更。
7. **验收边界**：本批不宣布 F4-A 最终验收、不宣布架构新增 PASS、不放行 F4-B／C／F5／F6；由 Gemini 对源码修改、新增测试与回归证据做定向复验，再由 GPT 核对并提交需求方。

### 7.1 实施中由本方向发现并修复的缺陷（含独立复验方先行报出项）

| 编号 | 现象 | 根因 | 修复 | 发现方 |
|---|---|---|---|---|
| D1 | 传导子受击者不重置 | `_step_chain` 对子帧提前返回，重置从未执行 | 重置前移到扣血生效后（`STEP_APPLY`） | 本方 |
| D2 | 子帧阵亡后残留横置标记 | 重置发生在阵亡判定之后 | 同上 | 本方 |
| D3 | `chain_child_completed.applied_amount`／`prevented` 恒为 -1／false | 调度帧等待时子帧已出栈，无法取回结果 | `note_chain_child_result` 由子帧完成时交接，覆盖三条完成路径 | **独立复验方（verifier）先行报出并给一手证据** |
| D4 | 合法传导中的快照恢复被误拒（「检查环含非法席位：5」） | 导入自检把席位 ID 当作 `0..N-1`（本工程为 `1..N`） | 帧侧按 `state.seat_id_list()`；快照侧按 `store.player(anchor)` | 本方（探针） |
| D5 | `chain_damaged_and_reset` 重复记录 | 同一子帧在两条路径各重置一次 | 按帧 ID 的幂等令牌 | 本方 |
| D6 | 完全防止子帧的完成记录 `applied_amount` 为哨兵 `-1` | 防具／武器替代效果的完全防止分支未显式置零 | 在完全防止步骤显式 `local["applied_amount"] = 0`；测试断言由 `<= 0` 收紧为 `== 0` | **独立复验方（verifier）以严格读法报出（N-1）** |

以上修复均按契约修实现，**未删除或弱化任何测试断言**；D3 的修复使独立复验方与测试方共同指出的两条红断言转为通过。

---

## 8. 复验状态（本材料发布时）

| 事项 | 状态 |
|---|---|
| Gemini F-ARCH-003 v1.0（架构规范） | 已 PASS（CHAIN-ARCH-01～07，必要修订 0），**不是工程保证** |
| 本方向对实现与测试的复跑 | 完成（第 3 节统计，退出码 0，脚本错误 0） |
| 独立复验方（`verifier`，只读） | 已完成首轮并出具报告 `.tools/f4a-chain/verify/F4-A_P-009_独立复验报告.md`：规则语义层无阻塞缺陷；第 1～8 项通过；发现并报出 P-1／D3（已修复并复验闭合）、N-1（已修复：完全防止分支置 0 且测试断言收紧为 `== 0`）、N-3（已处置：旧夹具加历史资产注释）、N-5（版本索引属 GPT 侧）、N-2／N-6（非本批门禁的既有边界）；**未发现被削弱／被替换的断言**。本材料发布后由其对 N-1／N-4 收尾做二次确认，**本材料不代替该报告** |
| Gemini 定向代码与测试复验 | **待发起**（本材料即复验输入之一） |
| F4-A 最终验收 / F4-B／C 放行 | **未宣布、未放行** |

### 8.1 独立复验提出项的处置对照

| 复验项 | 分级（复验方） | 本方向处置 |
|---|---|---|
| P-1／D3 `chain_child_completed` 结果缺失 | 阻塞（已闭合） | 修复并由复验方独立复测通过 |
| N-1 完全防止路径 `applied_amount = -1` | 非阻塞（严格读法） | 已修复（置 0）且 T47-B 断言收紧为 `== 0` |
| N-2 终局后快照不含 `victory` | 非阻塞（F4-B 范围） | 不在本批范围；已在第 7 节限制中登记（终局后导出→导入的 `victory` 恢复属 F4-B 完整快照） |
| N-3 旧夹具 `f4a_chain_stage.gd` 零引用 | 非阻塞（清理项） | 已按建议加历史资产注释（不删除、不重构） |
| N-4 交付材料与缺口清单未同步 | 阻塞（文书侧） | 已落地：新增本材料 + 四件材料同步 + 缺口清单新增本轮状态变更（历史正文保留） |
| N-5 `docs/项目入口与版本索引.md` 版本滞后 | 非阻塞 | 该文件属 GPT 侧文书，本批不改；已登记为待同步项 |
| N-6 `step_once()` 推到终局后收尾短路 | 非阻塞、预先存在 | 非本批引入；正式 `advance()` 路径正常；本批不改动终局收尾机制 |
| N-7 材料内 `LINES` 计数滞后（33489 vs 33500） | 非阻塞（文书准确性） | 已刷新为实测值（`FILES=110 LINES=33500 PROBLEMS=0`）；`__write_probe.md` 残留已在本材料 4.4 节如实登记 |

---

## 9. 材料索引

| 材料 | 用途 |
|---|---|
| 本文件 | 本批（P-009）汇总：逐项映射、实测、改动与哈希、兼容决策、夹具范围、限制 |
| [F4-A 交付报告 v1.0](F4-A_交付报告_v1.0.md) | 顶部已同步本轮版本与统计；正文为上一轮历史身份 |
| [F4-A 实施记录](F4-A_实施记录.md) | 第 8 节为本轮 P-009 实施记录 |
| [F4-A 证据_测试结果](F4-A_证据_测试结果.md) | 顶部为本轮结果与第 5 节原始输出摘要；第 1～4 节为历史身份 |
| [F3 证据_测试结果](F3_证据_测试结果.md) | 顶部为本轮回归结果 |
| [F4-A 规格缺口清单](F4-A_规格缺口清单.md) | 顶部为本轮缺口状态变更 |
| [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md) | 上一轮（Q01／Q02／Q03）历史材料，原样保留 |
