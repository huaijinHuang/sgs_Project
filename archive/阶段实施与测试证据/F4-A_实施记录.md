# F4-A 实施记录

> ## 固定上下文一致性补修轮（现行版本，2026-10-02）
>
> 下方各历史同步块（CHAIN-FIX-001 轮、P-009 轮）与历史正文**原样保留、未改写**；其「现行版本」
> 措辞由本块覆盖。本轮依据
> [HANDOVER-F4-A-CHAIN-FIX-001 v1.1](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.1.md)
> 补修 **AUD-F4A-Q06**（固定上下文一致性），记录见文末**第 10 节**；上一轮 Q04／Q05 成果与
> 全部既有断言保留。汇总材料见
> [F4-A 铁索传导固定上下文一致性补修汇总 v1.0](F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md)。
>
> | 项 | 本轮实际 |
> |---|---|
> | 改动文件 | 1 个源码（`session_snapshot.gd`）+ 1 个正式测试（`test_f4a_chain_conduction.gd`）；冻结指纹 118 不变／2 变化／0 缺失 |
> | 版本声明 | 未改（A v1.10／B v1.3.3／G v1.16／P-009 v1.0；协议／内容／schema／`chain_scheduler_version` 均未递增；G v1.18 为协调记录） |
> | F4-A 实测 | 25／**233**／**3568**，失败 0，运行期错误 0，脚本错误 0，退出码 0（ObjectDB／资源 82200／41） |
> | F3 回归 | 18／177／2186（与上一轮逐字节一致），退出码 0（38663／40） |
> | 结构／API | `FILES=110 LINES=34534 PROBLEMS=0`／`FILES=110 PRELOADS=352 PROBLEMS=0` |

> ## 快照校验定向修复轮（现行版本，2026-10-01）
>
> 本轮为 **HANDOVER-F4-A-CHAIN-FIX-001 v1.0** 定向工程修复（AUD-F4A-Q04-A／B／C、AUD-F4A-Q05），
> 记录见文末**第 9 节**；汇总材料见
> [F4-A 铁索传导快照校验定向修复与补验材料 v1.0](F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md)
> （SHA-256 `4f5a8a44a1982f22b144b41d8a3943b4719d0de489b131c1e92d7c7e67d5d368`）。
> 历史正文与下方 P-009 轮记录**原样保留**。
>
> | 项 | 本轮实际 |
> |---|---|
> | 改动文件 | 3 个源码（`chain_conduction_frame.gd`／`session_snapshot.gd`／`frame_codec_registry.gd`）+ 1 个正式测试（`test_f4a_chain_conduction.gd`）；冻结指纹 116 不变／4 变化／0 缺失 |
> | 版本声明 | 未改（A v1.10／B v1.3.3／G v1.16／P-009 v1.0；协议 `f4a-proto-1`、内容 `content-f3-1`、schema 与 `chain_scheduler_version` 均未递增） |
> | F4-A 实测 | 25／**232**／**3425**，失败 0，运行期错误 0，脚本错误 0，退出码 0 |
> | F3 回归 | 18／177／2186（与修复前逐项一致），退出码 0 |
> | 结构／API | `FILES=110 LINES=34143 PROBLEMS=0`／`FILES=110 PRELOADS=352 PROBLEMS=0` |

> ## P-009 定向实施轮（历史轮次，2026-10-01）
>
> 本记录正文为**上一轮历史身份**（HANDOVER-F4-A-001 + HANDOVER-F4-A-FIX-001，
> 工程声明 A v1.9／B v1.3.2／G v1.12／P-008 v1.0），**原样保留、未改写**。
> 本轮授权的定向工程实施记录以 **第 8 节「P-009 铁索传导定向实施」**为准
> （见本文件末尾），汇总材料见
> [F4-A 铁索传导定向实施与复验材料 v1.0](F4-A_铁索传导定向实施与复验材料_v1.0.md)。
>
> 本轮实际改动文件与 SHA-256、逐项实施映射、快照兼容决策、夹具范围与未解决限制，
> 均登记在该汇总材料中；本节不重复。

| 项 | 内容 |
|---|---|
| 批次 | F4-A「规则补丁与统一交互」（HANDOVER-F4-A-001） |
| 日期 | 2026-10-01，America/New_York |
| 工程起点 | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的已验收 F3 未提交增量，内容版本 `content-f3-1` |
| 交付身份 | 未提交工作区（F3 增量 + F4-A 增量），未创建新提交、未回退任何既有成果 |
| 引擎 | Godot 4.7.2 stable（`.tools/godot/`，`tools/godot.cmd`） |
| 本轮追加 | HANDOVER-F4-A-FIX-001 定向修复（AUD-F4A-Q01／Q02／Q03）：见第 7 节；工程声明同步为 G v1.12 |

## 1. 实施前真实基线

在改动任何源码之前，用同一包装脚本实测 F3 入口：

| 项 | 值 |
|---|---|
| 命令 | `powershell -NoProfile -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_f3_tests.gd -EvidencePath res://.tools/f4a/baseline-f3-evidence.md -LogPath .tools/f4a/baseline-f3-log.txt` |
| 结果 | 18 套件 / 177 用例 / 2163 断言，失败 0，运行期错误 0，无脚本错误，退出码 0 |
| 工程声明（改动前） | A v1.8 / B v1.2 / G v1.7 / content-f3-1，批次「F3 卡牌与机制全量」 |
| 证据 | `.tools/f4a/baseline-f3-evidence.md`、`.tools/f4a/baseline-f3-log.txt` |

该基线只作为「改动前工程状态」记录；F3 的 177／2163 全程按交接单要求**只作历史对照**，不充当 F4-A 新行为证据。

## 2. 实施顺序与逐项记录

### 2.1 DEF-04 前置（先于任何持久化选择帧）

1. `src/data/f2_enums.gd`：追加 `FrameKind.EFFECT_CHOICE = 12` 与 token `EFFECT_CHOICE`；既有 `TURN=0 … PIN_DIAN=11` **未重排**。新增 `FRAME_KINDS_BY_TOKEN`（含出牌阶段帧的持久化别名 `PLAY`）、`FRAME_SCHEMAS`、`FRAME_SCHEMA_VERSION=1` 与 `frame_schema_of`／`is_known_frame_type`／`frame_kind_from_token`。
2. `src/rules/settlement/effect_choice_frame.gd`：`kind` 由 `FrameKind.PHASE` 改为 `FrameKind.EFFECT_CHOICE`，`kind_token()` 改走枚举 token，新增 `frame_type()`／`frame_schema()`，`cursor_state()` 输出 `frame_type`／`frame_schema`。**清除 PHASE 借用**。
3. `src/rules/turns/play_frame.gd`：新增 `frame_type() = "PLAY"`。原因：`PlayFrame.kind_token()` 与通用阶段帧同为 `PHASE`，若不区分，快照恢复会把出牌阶段帧重建为通用阶段帧（这是恢复语义缺陷，不是日志问题）。
4. 新增 `src/rules/settlement/frame_codec_registry.gd`：帧类型 → 脚本表、类型／schema 白名单校验、共用字段导出、`local` 中对象引用的分类处理（可重链接键 `nullify_frame`／`trick_frame`；活对象键 `handler` → 拒绝加载）、按帧 ID 重链接子帧引用。
5. 新增 `src/rules/state/session_snapshot.gd`：导出与**独立重建**（新对象），导入前完成版本组、内容指纹、一牌一区、引用、帧树、请求归属、池一致性、RNG 完整性校验；失败返回 `ok=false` 且 `session=null`。

### 2.2 T50 依赖：专属池

1. `src/data/card_instance.gd`：新增运行期元数据 `transient_pool_id`（不进入内容数据，只用于三重一致性校验）。
2. `src/rules/state/transient_pool.gd`：池对象（`pool_id`、`owner_frame_id`、`scope_id`、`source_card_id`、初始序列、剩余成员、`closed`）。
3. `src/rules/state/game_state.gd`：`transient_pools`、`next_pool_id`、`protocol_version`。
4. `zone_move_request.gd`／`zone_move_plan.gd`／`zone_service.gd`／`state_store.gd`：把池操作（`create`／`take`／`clear`）与移牌放在**同一次提交**内；`move_cards` 与 `apply_move_plan` 双重校验「成员属于本池、当前区域为 processing、标签等于 pool_id」，任一不符整体拒绝、移牌与标签都不变。
5. `session_kernel.gd`：以 `reveal_into_pool`／`pool_member_problem`／`pool_choice_candidates`／`take_pool_card`／`finalize_transient_pool`／`finalize_pools_of_frame`／`collect_pool_consistency_problems` **替代**原 `harvest_pool()` 的「扫描处理区并排除五谷自身」启发式（该启发式会把无懈、判定、拼点、救援等留在处理区的牌误当池成员）。
6. `instant_tricks.gd`（HarvestEffect）：`prepare_global` 一次完成亮出 + 建池；`resolve()` 不再自动取第一张，返回 `pool_selection_required`。
7. `trick_frame.gd`：新增 `TARGET_POOL_CHOICE`（向当前目标发标准 `CHOOSE_CARDS`，候选＝池剩余，`min_count=max_count=1`，`can_pass=false`，允许非最小 ID）与 `TARGET_POOL_RESOLVE`（原子取牌）；被抵消／已死亡／空池不发请求；目标耗尽与终局分别触发池收尾。
8. `card_use_frame.gd`：把全局 `pool_id` 交给 TrickFrame；帧收尾兜底调用 `finalize_pools_of_frame`（幂等，不重复移动）。

### 2.3 无牌判定（T43／T44）

1. `judgment_frame.gd`：两堆皆空由 `SPEC_GAP` 改为显式 `NO_RESULT`／`DECK_EXHAUSTED`：写入 `status`／`reason`，只写一次 `judgment_no_result` 业务诊断；不产生翻牌、判定生效时机或任何移牌；`judgment_result()` 增加 `status`／`reason`。
2. `delayed_tricks.gd`：乐不思蜀／兵粮寸断无结果**不跳过阶段**；闪电无结果**不造成伤害、不传递**；三者都只按 `delayed_trick_no_result` 弃置发起判定的那一张（沿用 `DelayedTrickFrame._step_finish` 的「仍在本判定区才移动」条件）。
3. `slash_frame.gd`：八卦阵判定无结果时不做虚拟闪、不写 `SLASH_DODGED`，回到 `STEP_ASK_DODGE` 继续正常闪响应。

### 2.4 方天画戟（T45／F4-I02）

1. `action_validator.gd`：删除动作候选阶段的「自动声明 3 个目标」分支（原 `declared_targets_for_card` 会返回 3 个最低座位）；新增 `fangtian_target_limit_applies()`（判定事实与声明阶段一致：实体杀仍在使用者手牌区且为唯一手牌）与 `fangtian_declarable_max()`。
2. `card_use_frame.gd`：删除 `_step_declare` 中的自动补齐与 `_legal_extra_targets()`；改为在**移牌前**捕获最后手牌事实并记录 `fangtianhuaji_last_hand_card_declared`（`captured_before_move: true`）。
3. `session_kernel.gd::_targets_against_action_core`：原实现按 `target_rule.count_max`（杀＝1）硬性封顶，导致内核自己生成的多目标候选在提交时被拒；现按方天条件把上限扩为 `count_max+2`（杀＝3），**同时补上目标去重校验**（原实现缺该检查，`[2,3,2]` 会被接受）。
4. 结果：生成、`preview_decision` 与最终提交消费同一数据化事实与同一校验核心；提交 1 个目标不再被补齐（T45 实测）。

### 2.5 铁索传导（T46／T47）

1. `damage_frame.gd`：传导基数改取**实际伤害**（`applied_amount`，回退 `final_amount`），写入 `chain_base_amount` 并记录 `origin_frame_id`／待处理与已处理集合；子帧只携带固定基数与来源上下文，不回写原帧。
2. 传导子帧在结算前重新校验目标是否仍横置：不再横置则不造成伤害、不重置、不阻断同批后续（`chain_target_no_longer_chained`）。
3. 寒冰剑「防止伤害」路径原先把游标指向传导步骤，导致初始伤害被完全防止时仍重置并整批传导；现改为直接收尾（T47-A）。
4. 终局沿既有 14.4 收尾：帧栈清空、不再产生效果与请求（T47-C 实测）。

### 2.6 雌雄双股剑（T48／F4-I03）

1. `slash_frame.gd`：`TARGET_CONFIRMED` 改为两级询问——先向使用者发 `CONFIRM_SKILL`（选项 `activate_cixiong_shuang_gu_jian`／`decline`，`can_pass=false`），不发动则直接进入闪响应；发动后再向目标发 `CHOOSE_OPTION`。
2. 目标请求由 `can_pass=true` 改为 `can_pass=false`；无手牌时候选只含 `let_source_draw_one`；「放弃弃牌」由数据化 `option_requirements` 与显式选项编码表达，不生成 `pass` 或空提交。
3. 弃牌子请求保持 `min_count=max_count=1`、`can_pass=false`；技能处理完成后才发布闪询问；未答复保持 `NEED_INPUT`，不设墙钟超时。
4. 新增 `SlashFrame._resolve_dual_sword_confirm()`；`_step_resolve()` 增加 `cixiong_source_confirm` 分支。

### 2.7 统一输入协议（F4-I04／F4-I05）

1. `choice_request.gd`：新增 `session_id`、`protocol_version`、`payload_whitelist`、`dependency_note`（投影只给本人必要参数，**不含内部令牌**）。
2. `session_kernel.gd::publish_request`：发布时填充上述字段与白名单。
3. `submit_decision` 重排为固定次序：类型 → 协议与会话 → 请求 ID／序号／席位 → 活动栈帧 → payload 白名单与候选／数量／重复／组合 → 依赖令牌 → 一次性提交；`input_seq` 仍只由权威端在成功提交后分配。
4. 新增 `_decision_envelope_problem()`（提交与预览共用）与 `preview_decision()`：预览复用同一无副作用核心，返回合法性、`can_confirm` 与允许补选集合，不推进 RNG／区域／修订／日志／输入游标。
5. `decision_result.gd`：新增 `PROTOCOL_MISMATCH`／`CROSS_SESSION` 与 `based_on_revision` 结果字段。

### 2.8 T50 保存恢复

`session_snapshot.gd` 导出：版本组、会话元数据、计数器（修订／帧 ID／请求序号／输入游标／作用域 ID／池 ID／终局状态）、RNG 快照、回合、区域、实体牌（含池标签）、席位、作用域、专属池、锚点／酒额度／阶段跳过、未答请求（含令牌）、帧列表（稳定类型 + schema）、事件日志；导入在**新对象**中重建并完成前述全部校验后才返回。

## 3. 实施中发现并修复的真实缺陷（超出交接单逐条列举）

| 编号 | 现象 | 根因 | 处理 |
|---|---|---|---|
| IMP-F4A-01 | 玩家显式声明 2～3 个方天目标在提交层被拒（内核自己生成的多目标候选反而不可提交） | `_targets_against_action_core` 用 `target_rule.count_max` 硬性封顶，全代码无方天感知 | 按方天条件放宽上限并与生成／预览共用同一事实 |
| IMP-F4A-02 | `[2,3,2]` 这类重复目标被接受 | 目标校验缺少去重 | 在共用校验核心中显式拒绝重复席位 |
| IMP-F4A-03 | 五谷亮出时同一张牌被重复指定（`同一请求内重复指定实体牌`） | 逐张 `peek_top(1)` 后未移牌，一次性建池时取到同一张 | 改为一次取 `min(需要数, 堆张数)` 的批量亮出 |
| IMP-F4A-04 | 池剩余成员在恢复后与原会话「同步清空」，取牌报「不是池的剩余成员」；`initial_card_ids` 被取牌逐步清空 | GDScript 的 `Array(existing_array)` **不是深拷贝**而是同一引用；`remaining_card_ids = Array(initial_card_ids)`、快照中的 `Array(pool.remaining_card_ids)`、`from_dict` 均发生别名共享 | 所有需要副本的位置改用 `.duplicate()`（池初始／剩余成员、快照导出、请求恢复、作用域询问顺序）；并在 `from_dict` 中**不做**去重排序，使重复成员能在导入校验中被显式拒绝 |
| IMP-F4A-05 | 池所属帧为 -1，导致帧收尾无法清理池 | `_prepare_global_effect` 调用 `prepare_global` 时未传 `frame_id` | 补传 `frame_id`／`scope_id` |
| IMP-F4A-06 | 环境侧 `ctx.end_suite()` 不存在、套件名与文件基名不一致导致「套件没有产生任何用例」误报 | F4-A 新套件初版未遵循既有套件命名与 API 约定 | 移除 `end_suite()`，`begin_suite` 与文件基名一致 |
| IMP-F4A-07 | `zone.card_ids = []` 运行期报类型错误 | `ZoneState.card_ids` 为 `Array[int]` | 改用 `card_ids.clear()` |

以上除 IMP-F4A-04 外均由新增用例在真实运行中捕获；IMP-F4A-04 由「恢复实例取的牌不是池成员／初始序列被清空」断言捕获，属本批最重要的正确性修复（若未修复，T50 的「独立重建」实际会共享可变状态，即名义独立、实际同体）。

## 4. 测试资产

- 新增夹具 `tests/fixtures/f4a_fixture.gd`：真实移牌清空两堆、批量移区、标准输入驱动、快照转发、状态指纹（修订／输入游标／请求序号／日志长度／全部区域／RNG 状态与调用数／待答请求 ID）。
- 新增 7 个套件、36 个用例，逐项对应用例见交付报告第 3 节。
- `tools/headless/run_f4a_tests.gd`：F1（8 套件）+ F2（5）+ F3（5）+ F4-A（7），自动写 `archive/阶段实施与测试证据/F4-A_证据_测试结果.md`；默认路径可被 `-- <路径>` 覆盖（保留工具层「失败要显式回显路径」的要求）。
- `tests/fixtures/f3_fixture.gd`：新增 `answer_cixiong_confirm()`、`CONFIRM_SKILL` 与 `harvest_plan` 支持，使既有用例能以标准输入驱动新协议。

## 5. 实测与证据

| 运行 | 命令 | 结果 |
|---|---|---|
| 实施前基线 | `run_f3_tests.gd`（包装脚本） | 18／177／2163，失败 0，脚本错误 0，退出码 0 |
| F4-A 全量（修复前，历史） | `run_f4a_tests.gd`（包装脚本） | 25／213／2695，失败 0，运行期错误 0，脚本错误 0，退出码 0 |
| F3 回归（修复前，历史） | `run_f3_tests.gd`（包装脚本） | 18／177／2181，失败 0，运行期错误 0，脚本错误 0，退出码 0 |
| F4-A 全量（定向修复后） | `run_f4a_tests.gd`（包装脚本） | **25／222／2906**，失败 0，运行期错误 0，脚本错误 0，退出码 0；资源 56180／40 |
| F3 回归（定向修复后） | `run_f3_tests.gd`（包装脚本） | **18／177／2184**，失败 0，运行期错误 0，脚本错误 0，退出码 0；资源 38663／40 |

迭代过程中的 10 次中间运行日志保存在 `.tools/f4a/`（`f4a-run1..10-log.txt`），保留失败与修复轨迹，便于复核「断言是否真实命中分支」；最终日志为 `.tools/f4a/final-f4a-log.txt` 与 `.tools/f4a/final-f3-regression-log.txt`。定向修复轮的日志、证据与受控回退实验见 `.tools/dsh-f4a-fix/`（**未覆盖**上述历史证据）。

## 6. 未做与边界

- 未实现任何 UI、场景、排版或素材绑定；C/D 未交付。
- 未实现 F4-B 的完整控制器、观察投影、记录写入、完整快照与回放；未实现 F5 整局与 F6 AI。
- 未给未答复请求增加超时或默认答复。
- 未修改 `data/cards/card_definitions.json` 的牌名定义（该文件在 F3 增量中已有改动，本批未再改），故不递增 `CONTENT_VERSION`。
- 未创建 git 提交；工作区为未提交状态。
- 未修改任何 `docs/技术架构与阶段交接/`、`archive/独立审计与策略返修/` 下他方文件。

## 7. HANDOVER-F4-A-FIX-001 定向修复（2026-10-01 追加）

### 7.1 AUD-F4A-Q01 方天多目标结算顺序

1. `session_kernel.gd`：新增 `_apply_canonical_slash_target_order()`（:1781）与 `_order_targets_counter_clockwise()`（:1802），在 `submit_decision`（:1616）与 `preview_decision`（:1691）的「规范化之后、合法性校验之前」调用。
2. 适用范围严格限定「`CHOOSE_ACTION` + `use_card` + 杀类实体牌 + 目标数 ≥ 2」：只重排**本次适用的杀多目标序列**，不全局重排 `targets`（保护借刀杀人辅助目标、铁索连环、全体类锦囊的位置语义）。
3. 只重排既有元素，保留重复项（重复仍由既有校验拒绝），不新增／不补齐／不放宽目标；预览、提交、实际结算与事件记录共用同一函数，四处序列一致。
4. 既有 F3 方天用例与 T45-A／D 的顺序断言同步补强；新增 T45-0／E／F／G。

### 7.2 AUD-F4A-Q02 分支补证

1. `test_f4a_chain_conduction.gd::T46`：按真实 LIFO 顺序重排置景（白银狮子在**先结算**的席位 5、藤甲在后结算的席位 3），断言事件顺序 `[2,5,3]` 与数值 `[2,1,3]`。
2. `T47-A`：改为真实火焰杀属性伤害被寒冰剑完全防止（并给出未防止时会传导的对照）；原「普通伤害不传导」覆盖保留为 `T47-A'` 并标注其非属性防止证据。
3. 新增 `tests/fixtures/f4a_chain_stage.gd`（测试专用置景／依赖替身）与 `T47-B2`：以真实初始帧、真实传导子帧、真实 `DamageFrame`、真实仁王盾验证「中间完全防止」契约分支；**仅替换子帧 `cause`／`card_id`**，不修改免疫规则、不新增牌效、不在规则代码加测试开关。正式牌集端到端仍不可达（GAP-F4A-002）。
4. 新增 `T47-B3`（`chain_target_no_longer_chained` 直接断言）与 `T47-D`（终局时仍有待处理传导目标）；原 `T47-B`／`T47-C` 覆盖保留。

### 7.3 AUD-F4A-Q03 调度与记录说明

1. `damage_frame.gd`：仅注释与日志 `note` 诊断文案（**未改结算分支／时机／条件／数值**，核验方式见定向修复材料 6.2），写明 `chain_pending` 为待处理集合、`chain_processed` 为**压栈前预填的计划集合**（不是完成序列）、实际执行顺序为子帧压栈后的 LIFO 逆序；`session_kernel.gd::push_chain_damage_frames` 注释同步。
2. 新增 Q03 用例（11 条断言）逐项核对 pending 记录、帧栈顺序、实际执行顺序与 `chain_processed` 含义；**未**改变调度顺序、**未**重排事件、**未**裁决新的传导起点或排序规则。
3. 规范歧义登记为 GAP-F4A-007，交 GPT 裁决。

### 7.4 版本声明与文书同步

- `src/version_declaration.gd`：`SPEC_GAP_VERSION` = `G v1.12`（依据 HANDOVER-F4-A-FIX-001 与分流记录第 4 节第 2 条「若正式采用 G v1.12 的协调决定，再同步工程声明，不因纯文书发布伪改常量」）；A／B／P、`f4a-proto-1`、`content-f3-1` 均未变。
- `tools/headless/run_f4a_tests.gd`：证据依据字符串同步 G v1.12。
- 新增 [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md)；本文件、交付报告、证据与缺口清单同步本轮结果，修复前数字以「历史」标注保留。

## 8. P-009 铁索传导定向实施（2026-10-01 追加，现行版本）

授权：HANDOVER-F4-A-CHAIN-IMPL-001 v1.0；依据 A v1.10 2.11 与附录 E T46／T47／T51～T57、
P-009 v1.0 第 2／3／4／5 节、B v1.3.3 15.3（含 14.4／16.8 交叉）、F-ARCH-003 v1.0
（CHAIN-ARCH-01～07 与 SUG-01～03）。逐项实施映射、改动文件清单与完整 SHA-256、
快照兼容决策、夹具范围与未解决限制，全部登记在
[F4-A 铁索传导定向实施与复验材料 v1.0](F4-A_铁索传导定向实施与复验材料_v1.0.md)；
本节只记录实施要点与顺序，避免同一信息出现两处权威副本。

### 8.1 实施要点（按依赖顺序）

1. **资格前置捕获**（`damage_frame.gd`）：新增 `_capture_chain_qualification(applied)`，在
   `STEP_APPLY` 实际扣血生效之后、进入 `STEP_DYING`（濒死／死亡清理）之前，固化
   `chain_qualified`、`chain_origin_target_seat_id`、`chain_source_seat_id`、`chain_attribute`、
   `chain_card_id`、`chain_base_amount`（= 最终实际扣血数值）。此后不再用 `alive` 或
   死亡清理后的横置标记否定资格；完全防止／零实际伤害不成立资格。
2. **批次启动**（`damage_frame._step_chain`）：本帧若是传导子帧则只完成自身重置并结束
   （不二次传导）；否则在 `RUNNING` 下读取并固化 `turn.turn_seat_id` 作为锚点，建立完整
   逆时针检查环，压入**唯一**的 `ChainConductionFrame`，并发布只含批次与计划检查环的
   `chain_conduction` 事件。无有效锚点返回显式错误 `CHAIN_NO_TURN_ANCHOR`（不兜底）。
3. **专属调度帧**（新增 `chain_conduction_frame.gd`，`FrameKind.CHAIN_CONDUCTION = 13`）：
   `SCAN → DISPATCH → WAIT → RESUME → DONE`。到达每一席时实时查询存活与连环状态；
   一次只分派一个子伤害，等待其伤害、救援、死亡奖惩与胜负检查**完整结束**后才推进游标；
   计划环／真实检查游标／当前活动子帧／实际完成序列分别建模，启动事件不预报任何完成。
4. **子帧结果交接**（`session_kernel.note_chain_child_result`）：子帧在其全部检查完成的
   那一刻把 `applied_amount`／`prevented` 交接给调度帧，覆盖「走到传导步骤」与
   「在造成伤害时被完全防止／目标已阵亡／目标已不横置」三条完成路径，使完成记录能区分
   成功受伤与完全防止（B 15.3）。交接幂等，每子帧一次。
5. **受伤即重置**（`session_kernel.conduct_chain_reset`）：受传导者（含初始目标）**实际**
   受伤后按既有规则重置，且子帧在扣血生效后、进入濒死之前完成重置，避免阵亡者残留横置标记；
   完全防止者不重置、不产生该记录（`processed_tokens` 幂等令牌，每帧一次）。
6. **持久化与兼容**：`f2_enums` 追加 `CHAIN_CONDUCTION`／token／token→枚举／`CHAIN_CONDUCTION.v1`；
   `frame_codec_registry` 注册重建脚本与按帧 ID 重连活动子帧（对象引用不入快照）；
   `session_snapshot` 的 `versions` 新增 `chain_scheduler_version` 并在导入前原子拒绝缺失／非法值，
   导入后对调度帧做严格上下文校验（锚点、环元素与长度、环与锚点重算等价、游标界限、
   完成／已检查序列去重与越界、固定上下文整数、原帧与活动子帧引用及席位一致、子帧归属与基数一致）。
7. **版本声明同步**：`version_declaration.gd` 唯一声明点同步为 A v1.10／B v1.3.3／G v1.16／
   P-009 v1.0、枚举入 F-ARCH-003 v1.0；协议与内容版本不变。

### 8.2 实施中由本方向发现并修复的真实缺陷（均以最小复现确认）

| 编号 | 现象 | 根因 | 修复 |
|---|---|---|---|
| D1 | 传导子受击者不重置、无 `chain_damaged_and_reset` | `_step_chain` 对子帧直接提前返回，重置从未执行 | 重置前移到扣血生效后（`STEP_APPLY`），并加幂等令牌 |
| D2 | 子帧阵亡后残留横置标记 | 重置发生在阵亡判定之后 | 同上（濒死／死亡之前完成重置） |
| D3 | `chain_child_completed` 的 `applied_amount/prevented` 恒为 -1／false | 调度帧等待时子帧已出栈，`stack.find` 取不到对象 | 新增 `note_chain_child_result` 子帧完成即交接，覆盖三条完成路径 |
| D4 | 合法传导中的快照恢复被误拒（「检查环含非法席位：5」） | 导入自检把席位 ID 当作 `0..N-1`，本工程实际为 `1..N` | 帧侧按 `state.seat_id_list()` 判定；快照侧按 `store.player(anchor)` 判定 |
| D5 | `chain_damaged_and_reset` 重复记录 | 重置在两条路径各执行一次 | 幂等令牌按帧 ID 去重 |

D3 由独立复验方（`verifier`）先行报出并给出一手证据，D1／D2／D4／D5 由本方探针与代码审查发现；
所有修复均按契约修实现，**未削弱或删除任何测试断言**。

### 8.3 本轮边界（未做）

- 不实现 F4-B 控制器／投影／输入记录／完整快照／回放，不合并完整 FrameCodecRegistry；
- 不实现 F4-C 表现树与动画，不引入玩家界面；
- 不新增武将技能、不改变牌表、不改变 `chain_conduction` cause 与武器／防具适用范围；
- 不为正式牌集端到端不可达的两条路径（传导子伤害被完全防止、批次中途改变连环状态）
  伪造可达性：只用明确标注的阶段夹具验证契约分支（GAP-F4A-002 保留）；
- 不自行宣布 F4-A 最终验收，不放行 F4-B／C／F5／F6。

## 9. 快照校验定向修复轮（HANDOVER-F4-A-CHAIN-FIX-001，2026-10-01）

依据 [HANDOVER-F4-A-CHAIN-FIX-001](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.0.md)，
只修复 AUD-F4A-Q04-A／B／C 与 AUD-F4A-Q05 四项**既有已审契约（B v1.3.3 15.3）的实现／测试缺口**。
不重新裁决游戏规则，不改传导 `cause`、武器／防具规则、牌表、输入协议，不扩大到 F4-B 完整快照、
控制器、磁盘记录、回放或 UI。全部校验在**成功返回或替换会话之前**执行；失败返回
`ok=false`、`session=null`、可定位原因，原会话与待答请求保持可继续。

### 9.1 实施顺序与逐项改动

1. **先复现后修复**：直接运行 GPT 入口
   `.tools/gpt-f4a-chain-closeout/probe_snapshot_validation.gd` 的场景构造辅助，导出真实帧栈
   （`.tools/deepseek-f4a-chain-fix/probe_state_dump.gd`／`probe-state-dump.json`），确认四个反例
   在修复前全部 `ok=true`，并记录活动子帧 `parent_frame_id=30`、`chain_origin_frame_id=30`、
   调度帧 `parent_frame_id=27=origin_frame_id`、初始伤害帧 `step_cursor=7` 等真实建模事实。
2. **`chain_conduction_frame.gd::collect_context_problems()`**：新增 Q04-A 联合校验——
   `checked_seat_ids` 长度必须等于 `check_cursor` 且逐元素等于 `seat_ring` 前缀；
   `completed_seat_ids`／`skipped_seat_ids` 必须落在该前缀内；有活动子帧时 `step_cursor` 必须为
   `STEP_WAIT(2)`、`check_cursor` 必须在环内、`seat_ring[check_cursor]` 必须等于
   `active_child_seat_id`、`current_result_ring_index` 必须等于 `check_cursor`；等待步骤无活动子帧同样拒绝。
   游标越界已由既有界限校验报出，此处避免越界索引。
3. **`session_snapshot.gd::_collect_chain_frame_problems()`**：
   - Q04-C：调度帧 `origin_frame_id` 必须 ≥ 0、必须指向 `DAMAGE` 帧、且调度帧**实际父帧**必须等于它；
   - Q04-B／C：活动子帧必须是 `DAMAGE`、实际父帧必须等于调度帧 ID；
     `chain_origin_frame_id`／`chain_base_amount`／`chain_origin_source_seat_id`／
     `chain_origin_target_seat_id` 改为**必需字段**（缺失、类型非法、与本批不一致均拒绝），
     替换原「存在才检查」。
4. **`session_snapshot.gd::_collect_chain_damage_frame_problems()`（新增）**：Q05 按帧阶段校验。
   非传导子 DAMAGE 帧处于 `STEP_AFTER_RECEIVE=5`／`STEP_DYING=6`／`STEP_CHAIN=7`（必经
   `_step_apply` 的资格捕获）时，`chain_qualified` 必须存在且为布尔；为 `true` 时
   `applied_amount` 必须为正整数，`chain_origin_target_seat_id`／`chain_source_seat_id`／
   `chain_base_amount` 必须与已提交伤害一致，`chain_attribute` 必须为火／雷，`chain_card_id`
   必须为整数；为 `false` 时**不要求**固定上下文。不读当前存活／连环标记，不默认 false。
   在 `import_snapshot()` 中与既有传导校验合并后原子拒绝。
5. **`frame_codec_registry.gd::serialize()`（D6）**：`local` 值改为经 `_plain` 深拷贝。
   实现中发现：GDScript `Array(arr)` 不产生副本（`probe_array_copy.gd` 最小复现），原实现使
   快照与活会话共享可变数组，`import_snapshot()` 又把同一数组交给恢复对象，
   恢复对象推进时反向改写原会话调度进度，破坏「原会话不变」。本轮一并修复并在 T58-A 断言解耦；
   schema 未变。
6. **`tests/unit/test_f4a_chain_conduction.gd`**：新增 T58-A（Q04，114 断言）与 T58-B（Q05，104 断言）；
   新增辅助 `_assert_atomic_rejection`（逐变体断言 `ok=false`／`session=null`／`problems` 非空／
   原会话完整指纹不变／原请求 ID 与令牌不变／在独立恢复副本上真实答复证明可继续）、
   `_build_second_child_rescue_session`（合法非零游标 3 对照）、
   `_build_normal_damage_rescue_session`（合法 `chain_qualified=false`）、
   `_build_prevention_weapon_choice_session`（完全防止路径尚未捕获资格）；
   并加强 T47-B（+4 断言：三条完成记录 `result_captured=true`）。
7. **未改**：`version_declaration.gd`、`f2_enums.gd`、`damage_frame.gd`、`session_kernel.gd`、
   夹具与全部牌表／data。版本与 schema 未递增（本轮只收紧校验，不改变结构）。

**本轮改动文件完整 SHA-256**（其余 116 个冻结指纹文件逐字节不变）：

| 文件 | SHA-256（修复后） |
|---|---|
| `src/rules/settlement/chain_conduction_frame.gd` | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` |
| `src/rules/state/session_snapshot.gd` | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` |
| `src/rules/settlement/frame_codec_registry.gd` | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` |
| `tests/unit/test_f4a_chain_conduction.gd` | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` |

### 9.2 实施中由本方向发现并修复的其他真实缺陷

| 编号 | 现象 | 根因 | 修复 |
|---|---|---|---|
| D6 | 恢复对象继续推进后，**原会话**的调度进度被改写（已检查序列被填充、游标仍为 0），再次导出原会话会被自己的校验判为非法 | `FrameCodecRegistry.serialize()` 对 `local` 直接写入引用；GDScript `Array(arr)` 为同一底层数组，不产生副本 | `local` 值经 `_plain` 深拷贝（与 `COMMON_FIELDS` 一致）；T58-A 直接断言解耦 |

（D1～D5 为 P-009 轮已登记项，见第 8.2 节；本轮不重复。）

### 9.3 实测与证据

| 入口 | 结果 | 退出码 | 证据 |
|---|---|---|---|
| F4-A 全量（含 F1～F3） | 25／**232**／**3425**，失败 0，运行期错误 0，脚本错误 0 | 0 | `.tools/deepseek-f4a-chain-fix/final-f4a-evidence.md`、`f4a-stdout.txt`／`f4a-stderr.txt` |
| F3 回归（含 F1／F2） | 18／177／2186（与修复前逐项一致） | 0 | `.tools/deepseek-f4a-chain-fix/final-f3-evidence.md`、`f3-stdout.txt`／`f3-stderr.txt` |
| 结构检查 | `FILES=110 LINES=34143 PROBLEMS=0` | 0 | `lint-stdout.txt`（stderr 空） |
| API 检查 | `FILES=110 PRELOADS=352 PROBLEMS=0` | 0 | `api-stdout.txt`（stderr 空） |
| GPT 复现入口派生运行 | 4 个反例全部 `ok=false`，两个有效对照仍 `ok=true`，`ORIGINAL_UNCHANGED true` | 0 | `snapshot-probe-results-derived.json` |
| 扩展定向诊断（19 变体 + 1 条指纹断言） | 见补验材料 5.2 | 0 | `probe-fix-verification.json` |

资源残留如实记录：F4-A 74142／41、F3 38663／40（F3 与 GPT 复跑一致）；新增用例各开新会话是计数上升
的直接来源，**不等于**已定位全部泄漏原因；`ObjectDB`／`resources still in use` 与 Godot 启动期
`app_userdata`／证书库诊断分别记录，未把退出码 0 表述为「无任何告警」。
证据运行器 `.ps1` 因本机执行策略禁止直接执行，最终运行按其同内容内联执行，已在补验材料第 11 节如实登记。

### 9.4 本轮边界（未做）

- 不实现 F4-B 控制器／投影／输入记录／完整快照／回放，不合并完整 FrameCodecRegistry；
- 不实现 F4-C 表现树与动画，不引入玩家界面；
- 不改传导 `cause`、武器／防具适用范围、牌表、输入协议语义；不升协议／内容／schema 版本；
- 不宣称 F4-A 最终验收，不放行 F4-B／C／F5／F6。

## 10. Q06 固定上下文一致性补修（HANDOVER-F4-A-CHAIN-FIX-001 v1.1，2026-10-02 追加）

### 10.1 实施顺序与逐项改动

1. **先读契约与证据**：HANDOVER v1.1、GPT 二次分流、B v1.3.3 15.3、G v1.18、
   修复后核查工程指纹、GPT 复现入口 `probe_fixed_context.gd` 与其结果。
   确认 Q04／Q05 成果闭合，本轮只补 Q06，且属既有技术契约（无需规则确认）。
2. **定位根因**（与 GPT 判定一致）：
   - `_collect_chain_damage_frame_problems()` 对 `chain_attribute` 只校验火／雷枚举、
     对 `chain_card_id` 只校验整数；`qualified=false` 直接 `continue`；
   - `_collect_chain_frame_problems()` 只校验调度帧固定上下文「是否为整数」，未与原伤害帧
     及活动子帧的已保存值比对；活动子帧只核验自述的 `chain_origin_*`，未核验实际 `source_seat_id`。
3. **实现校验**（`src/rules/state/session_snapshot.gd`，全部位于返回／替换会话之前）：
   - 新增 `QUALIFICATION_ONLY_CONTEXT_KEYS`（资格成立专属上下文键集合）；
   - 初始／非子 DAMAGE 帧：`chain_attribute == local["attribute"]`（Q06-A）、
     `chain_card_id == local["card_id"]`（Q06-C）、false 不得保留成立专属上下文（Q06-B）、
     成立却保留 `chain_qualification_reason` 亦拒绝；
   - 新增 `_collect_scheduler_origin_conflicts()`：调度帧与原伤害帧的资格、属性、牌引用、
     固定基数、来源、原目标逐项相等；原帧固定上下文缺失／非整数按「批次上下文不完整」拒绝，
     不猜测补齐（Q06-A／C／D）；
   - 活动子帧：实际 `source_seat_id`＝本批来源（Q06-E）、`local["attribute"]`／`local["card_id"]`
     ＝本批固定值（Q06-D 子帧侧）；
   - 三方比较只用已保存整数与 `chain_base_amount`，**不**把子帧 `applied_amount` 强制等于基数，
     **不**读取 `alive`／横置标记。
4. **正式测试**：新增 `T58-C`（143 断言）与 `_assert_rejection_reason()`；在 `run()` 注册；
   文件头用例清单同步。既有 T58-A／B、T47-B 与其余断言原样保留。
5. **派生复现入口**：GPT 入口逐行副本（仅输出路径不同）写入本目录，跑出 5 反例 `ok=false`、
   2 有效对照 `ok=true`、`original_unchanged=true`；**未覆盖 GPT 原文与结果**。
6. **证据与核对**：完整 F4-A、F3 回归、结构／API、指纹逐项核对，stdout／stderr／退出码／
   诊断／资源残留分开保存（`.tools/deepseek-f4a-q06-fix/`）。

### 10.2 本轮改动文件

| 文件 | 改动点 |
|---|---|
| `src/rules/state/session_snapshot.gd` | 新增 `QUALIFICATION_ONLY_CONTEXT_KEYS`；`_collect_chain_damage_frame_problems()` 增 Q06-A／B／C；`_collect_chain_frame_problems()` 增子帧实际来源／属性／牌引用校验并调用新增 `_collect_scheduler_origin_conflicts()`；文档注释同步 |
| `tests/unit/test_f4a_chain_conduction.gd` | 新增 T58-C 与 `_assert_rejection_reason()`；`run()` 注册；文件头清单 |

其余文件（含 `chain_conduction_frame.gd`、`frame_codec_registry.gd`、`damage_frame.gd`、
`session_kernel.gd`、`version_declaration.gd`、夹具、牌表）逐字节不变。

### 10.3 实测与证据

| 入口 | 结果 | 退出码 | 证据 |
|---|---|---|---|
| F4-A 全量（含 F1～F3） | 25／**233**／**3568**，失败 0，运行期错误 0，脚本错误 0 | 0 | `.tools/deepseek-f4a-q06-fix/final-f4a-evidence.md`、`final-f4a-stdout.txt`／`-stderr.txt` |
| F3 回归（含 F1／F2） | 18／177／2186（与上一轮逐字节一致） | 0 | `final-f3-evidence.md`、`final-f3-stdout.txt`／`-stderr.txt` |
| 结构检查 | `FILES=110 LINES=34534 PROBLEMS=0` | 0 | `lint-stdout.txt`（stderr 空） |
| API 检查 | `FILES=110 PRELOADS=352 PROBLEMS=0` | 0 | `api-stdout.txt`（stderr 空） |
| Q06 派生复现入口 | 5 反例 `ok=false`（原因可定位）＋2 对照 `ok=true`＋`original_unchanged=true` | 0 | `q06-fixed-context-derived.json`、`q06-probe-stdout.txt` |
| 冻结指纹核对 | 120＝118 不变／2 变化／0 缺失；他方（GPT／Gemini）证据与探针 7/7 不变；DeepSeek 交付材料按本轮更新 | 0 | `round-changes.json`、`fingerprint-stdout.txt` |

资源残留如实记录：F4-A 82200／41、F3 38663／40；同配置两次 F4-A 运行本身的计数即不同
（80901／41 与 82200／41），本轮**不据此推断已定位泄漏根因**；Godot 启动期
`app_userdata`／证书库诊断另记，未把退出码 0 表述为「无任何告警」（F4-L01 仍开放）。

### 10.4 本轮边界（未做）

- 未自行复跑「修复前」基线：五反例修复前 `ok=true` 引用 GPT 冻结证据（哈希已复核未变）。
- 不做整体快照／事件完全一致防御（属 F4-B 完整记录与回放），只闭合已保存数据间的具体矛盾。
- 不用日志事件交叉校验资格（`chain_qualification_evaluated` 不含帧 ID，按席位匹配有歧义）。
- 不改 `cause`、武器／防具范围、牌表；不升协议／内容／schema；不治理资源生命周期。
- 不宣称 F4-A 最终验收，不放行 F4-B／C／F5／F6。

