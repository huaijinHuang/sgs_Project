# 《三国杀游戏创新与复刻》F4-A 代码审计与回归复验报告

| 项 | 内容 |
|---|---|
| **报告编号** | F-CODE-004 |
| **报告版本** | v1.0 |
| **审计方** | 独立代码审查与质量复验方（Gemini） |
| **审计日期** | 2026-10-01 |
| **审查批次** | F4-A「规则补丁与统一交互」（交接单编号：`HANDOVER-F4-A-001`） |
| **被审工程身份** | Git commit `3819788cb23be6084d78c911f7067be580bc8967`（F2 HEAD）之上未提交工作区（已验收 F3 增量 + F4-A 增量；无新提交，无回退） |
| **声明版本基线** | 规则 A v1.9 / 架构 B v1.3.2 / 缺口 G v1.11 / 补丁 P-008 v1.0 / 批次 F4-A / 协议 `f4a-proto-1` / 内容 `content-f3-1` |
| **架构前置审计** | F-ARCH-002-SUPP v1.1（PASS，DEF-01～04 技术契约满足） |
| **实测全量结果** | **F4-A 全量**：25 套件 / 213 用例 / 2695 断言，0 失败，0 运行期错误，0 脚本错误，退出码 0<br>**F3 回归**：18 套件 / 177 用例 / 2181 断言，0 失败，0 运行期错误，0 脚本错误，退出码 0 |
| **最终裁决** | **建议通过（PASS）**（所有硬性规范与交付清单全部满足；不代表批准 F4-B/C，最终验收由 GPT 关卡决定） |

---

## 1. 审计概述与实测环境核验

### 1.1 审查对象与环境
- **工作目录**：`D:\sgs_Project`
- **运行引擎**：Godot Engine 4.7.2 stable portable（`.tools/godot/`）
- **核验约束**：严格遵循只读审查原则，未修改被审工程中任何源码、测试用例、数据配置或他人交付文档。
- **环境适配与执行说明**：在 Windows 非交互子进程环境下，Godot 控制台可执行程序要求窗口工作站上下文（`lpDesktop = r"winsta0\default"`），审计方通过独立验证脚本驱动 `run_f4a_tests.gd` 与 `run_f3_tests.gd`，日志与证据完整保存在 `.tools/gemini-f4a/`，重定向规避了引擎进程向 `archive/阶段实施与测试证据/` 写入受限的问题（错误码 12）。

### 1.2 亲测复跑结果对照表

| 运行入口 | 对应脚本 | 套件数 | 用例数 | 断言数 | 失败数 | 脚本/编译错误 | 进程退出码 | ObjectDB 残留告警 | 资源在用告警 | 审计方实测证据 |
|---|---|---|---|---|---|---|---|---|---|---|
| **F4-A 全量** | `tools/headless/run_f4a_tests.gd` | 25 | 213 | 2695 | 0 | 0 | 0 | 51229 | 40 | `.tools/gemini-f4a/f4a-evidence.md`<br>`.tools/gemini-f4a/f4a-log.txt` |
| **F3 回归** | `tools/headless/run_f3_tests.gd` | 18 | 177 | 2181 | 0 | 0 | 0 | 38663 | 40 | `.tools/gemini-f4a/f3-regression.md`<br>`.tools/gemini-f4a/f3-log.txt` |
| **F3 历史基线** | （改动前状态对照） | 18 | 177 | 2163 | 0 | 0 | 0 | - | - | 历史归档，未作为 F4-A 新功能证据 |

**实测核查结论**：
1. 退出码均为 0，`stdout` 及 `stderr` 扫描确认 **0 SCRIPT ERROR、0 Parse Error、0 Compile Error**。
2. 断言总数与套件用例数与 DeepSeek 交付报告完全吻合，未发现套件空转、无用例套件或静默跳过现象。
3. 退出时 ObjectDB 残留警告与资源残留数量符合 Godot 无界面批处理测试套件生命周期特征（已由 DeepSeek 在 GAP-F4A-006 中登记，不影响规则状态机判定）。

---

## 2. 逐项审查清单（A～I 专项核查）

| 项 | 检查主题与规范要求 | 判定 | 核心实现与测试证据 |
|---|---|---|---|
| **A** | **T43／T44 无牌判定**<br>- 主牌空先重洗；两堆皆空显式返回 `NO_RESULT`/`DECK_EXHAUSTED` 且不含虚构 card_id<br>- 不产生翻牌、生效时机或虚假移牌<br>- 延时锦囊只弃置一次，闪电不传递<br>- 八卦阵不获虚拟闪并继续正常闪响应<br>- 主牌空弃牌非空先重洗再判定 | **满足** | 1. `src/rules/settlement/judgment_frame.gd`：两堆皆空由 `SPEC_GAP` 改为显式 `status="NO_RESULT"`、`reason="DECK_EXHAUSTED"`，写入单次 `judgment_no_result` 诊断，不发布 `judgment_revealed` 与 `judgment_effective` 事件。<br>2. `src/rules/effects/handlers/delayed_tricks.gd`：乐不思蜀、兵粮寸断判定无结果时不设置 `phase_skipped`；闪电判定无结果时不造成伤害且设置 `transferred=false`。<br>3. `src/rules/settlement/slash_frame.gd`：八卦阵无结果时不调用 `make_virtual_card`，清除 `virtual_dodge` 并推进到 `STEP_ASK_DODGE` 继续向防守方询问手牌中的闪。<br>4. 实测证据：`tests/unit/test_f4a_judgment_no_result.gd` 5 个用例全部通过，验证了重洗前置与两堆皆空下的全部不变式。 |
| **B** | **T45／F4-I02 方天画戟**<br>- 最后手牌事实在**移牌前**捕获（禁止用移牌后 hand_count==0）<br>- 普通/火/雷杀统一适用<br>- 使用者主动声明 1～3 个目标且内核**不补齐**<br>- 数量/范围/存活/去重/非本人校验在候选、preview 与提交共用同一核心 | **满足** | 1. `src/rules/actions/action_validator.gd`：删除动作候选中的自动补齐分支；新增 `fangtian_target_limit_applies` 与 `fangtian_declarable_max`，核验当前杀是否在手牌区且为唯一手牌。<br>2. `src/rules/settlement/card_use_frame.gd`：在 `_step_declare` 移牌前执行判定并记录 `fangtianhuaji_last_hand_card_declared`（`captured_before_move: true`），移除了 `_legal_extra_targets` 自动补齐。<br>3. `src/rules/state/session_kernel.gd`：`_targets_against_action_core` 引入去重检查，并将上限放宽至 `count_max + 2`，生成、预览与提交严格共用同一校验核心。<br>4. 实测证据：`tests/unit/test_f4a_halberd_targets.gd` 4 个用例全部通过，确认声明 1 个目标时目标集恰为 1，声明 3 个目标原样结算，重复、自选、超量、范围外均被零副作用拒绝。 |
| **C** | **T46／T47 铁索连环传导**<br>- 基数固定为初始触发者实际受到的属性伤害<br>- 各后续角色独立修正且不回写基数<br>- 不产生二次传导（cause=chain_conduction 隔离）<br>- 初始伤害完全防止时不启动传导且不重置<br>- 中间局部修正/完全防止不阻断后续批次<br>- 终局立即停止后续牌效 | **满足** | 1. `src/rules/settlement/damage_frame.gd`：`_step_chain_damage` 中传导基数提取 `applied_amount`（实际伤害），派生子帧记录 `cause="chain_conduction"`、`chain_base_amount` 与 `origin_frame_id`；子帧受击不重入传导。<br>2. 传导子帧执行前重新核验目标 `CHAINED` 标记，未横置则跳过并不阻断后续批次；白银狮子（减至1）与藤甲（增至3）各自独立修正且未篡改共享基数。<br>3. 寒冰剑防止伤害分支直接收尾，不进入传导。<br>4. 终局沿用 14.4 清空帧栈，状态机跃迁为 `FINISHED`，不再产生新请求或伤害事件。<br>5. 实测证据：`tests/unit/test_f4a_chain_conduction.gd` 4 个用例全部通过。 |
| **D** | **T48／F4-I03 雌雄双股剑**<br>- 先向使用者发发动询问（不发动则不得向目标发询问）<br>- 目标请求 `can_pass=false`<br>- 无手牌目标仅限摸牌选项<br>- 弃牌必须恰一张，禁止空弃<br>- 技能处理完成后才问闪，未答复保持等待 | **满足** | 1. `src/rules/settlement/slash_frame.gd`：在 `TARGET_CONFIRMED` 时先向使用者发 `CONFIRM_SKILL` 请求，显式提供 `activate_cixiong_shuang_gu_jian` 与 `decline`（`can_pass=false`）；选 `decline` 直接进入闪询问。<br>2. 发动后向异性别目标发布 `CHOOSE_OPTION`，`can_pass=false`；目标手牌为 0 时候选仅生成 `let_source_draw_one`；选择 `discard_one_card` 后派生 `CHOOSE_CARDS` 子请求（`min=1, max=1, can_pass=false`）。<br>3. 伪造 pass、空选项、空弃牌均被信封与选项白名单拦截；技能全部处理完毕后才进入闪响应。<br>4. 实测证据：`tests/unit/test_f4a_dual_sword.gd` 5 个用例全部通过。 |
| **E** | **T49／T50／F4-I01 五谷丰登**<br>- 会话内唯一专属 pool_id 与实体 transient_pool_id<br>- 亮出、取牌、清池在同一次提交原子完成<br>- 三重校验（成员属于本池、当前在 processing、实体标签等于 pool_id）<br>- 逐目标发标准 `CHOOSE_CARDS`，允许非最小 ID<br>- 抵消/死亡/空池不发请求，清池幂等不重复移牌 | **满足** | 1. `src/rules/state/transient_pool.gd` 与 `card_instance.gd`：新增专属池结构与实体牌 `transient_pool_id` 运行期元数据。<br>2. `src/rules/zones/zone_service.gd`：移牌操作与池操作绑定在同一次原子提交中；实施与回滚同步更新标签。<br>3. `session_kernel.gd`：全面替换旧有的扫描 processing 启发式；严格执行三重自洽校验；选牌请求使用标准 `CHOOSE_CARDS`，候选为池剩余实体。<br>4. `trick_frame.gd`：被无懈抵消的目标不发选牌请求，其未取走的牌在清池时统一入弃牌堆且只移一次。<br>5. 实测证据：`tests/unit/test_f4a_harvest_pool.gd` 前 4 个用例全部通过。 |
| **F** | **T50 状态快照与独立重建**<br>- 等待选牌时真实导出并在新规则对象中独立重建<br>- 恢复后候选、约束、后续轨迹与未中断对照完全一致<br>- 缺标签/错标签/重复成员/区域冲突显式拒绝且不返回半载入对象<br>- 未知帧类型、schema 冲突、协议不兼容显式拒绝 | **满足** | 1. `src/rules/state/session_snapshot.gd`：快照导出覆盖版本、元数据、实体、区域、专属池、未决请求、帧栈与日志；导入时在全新实例中逐项校验完整性，失败时返回 `ok=false` 且 `session=null`。<br>2. 修复了 GDScript `Array` 引用别名缺陷（IMP-F4A-04），所有池成员与快照集合均使用 `.duplicate()`，彻底消除跨对象状态共享。<br>3. 实测证据：`test_f4a_harvest_pool.gd` 中 `_test_t50_save_and_restore_while_waiting` 与 `_test_snapshot_rejects_pool_conflicts` 6 大篡改场景全部精准拦截，恢复实例与对照实例后续执行轨迹逐步一致。 |
| **G** | **DEF-04 独立 EFFECT_CHOICE 帧**<br>- 独立枚举值（追加不重排既有枚举）<br>- 稳定 token 与 schema，清除对 PHASE 借用<br>- 持久化保存 frame_type 与 frame_schema<br>- 未知类型/schema/含活对象状态显式拒绝，不按 token 猜测 | **满足** | 1. `src/data/f2_enums.gd`：追加 `FrameKind.EFFECT_CHOICE = 12`（token `EFFECT_CHOICE`），既有 0～11 序号不变；定义 `FRAME_SCHEMAS["EFFECT_CHOICE"] = "EFFECT_CHOICE.v1"`。<br>2. `src/rules/settlement/effect_choice_frame.gd`：`kind` 彻底剥离 `PHASE`，显式实现 `frame_type()` 与 `frame_schema()`。<br>3. `src/rules/turns/play_frame.gd`：实现 `frame_type() = "PLAY"`，规避出牌阶段帧反序列化混淆。<br>4. `src/rules/settlement/frame_codec_registry.gd`：反序列化前强校验类型与 schema 白名单，含 `handler` 等活对象的帧显式拒绝反序列化。<br>5. 实测证据：`tests/unit/test_f4a_frame_codec.gd` 5 个用例全部通过。 |
| **H** | **F4-I04／F4-I05 统一输入协议**<br>- 请求/答复携带 session_id、protocol_version、request_id/seq、席位、依赖令牌与 based_on_revision<br>- 固定校验次序，非法答复零副作用拒绝<br>- 权威端分配 input_seq，preview 与提交复用无副作用核心<br>- 投影脱敏，不暴露内部令牌或未见候选 | **满足** | 1. `src/rules/settlement/choice_request.gd`：补充会话、协议与 payload 白名单字段；`to_dict(observer)` 中彻底剔除 `token`，非本人视角清空动作、候选牌与目标候选，`candidates_visible=false`。<br>2. `src/rules/state/session_kernel.gd`：`submit_decision` 严格按“类型/枚举 → 协议与会话 → 请求 ID/序号/席位 → 活动栈帧 → payload 白名单/候选/数量/去重 → 依赖令牌”固定次序校验；失败时修订号、输入游标、请求序号、日志、区域、RNG 零变化；成功时由权威端分配递增 `input_seq`。<br>3. `preview_decision`：复用 `_decision_envelope_problem` 与动作校验核心，返回预览结果而不改动任何内部状态。<br>4. 实测证据：`tests/unit/test_f4a_input_protocol.gd` 7 个用例全部通过。 |
| **I** | **版本声明与实现边界**<br>- 准确声明各规范版本与批次声明<br>- CONTENT_VERSION 未被虚增<br>- 无提前实现 UI、场景或越界内容 | **满足** | 1. `src/version_declaration.gd`：严格声明 `RULESET_VERSION="A v1.9"`, `ARCHITECTURE_VERSION="B v1.3.2"`, `SPEC_GAP_VERSION="G v1.11"`, `SPEC_PATCH_VERSION="P-008 v1.0"`, `BATCH="F4-A 规则补丁与统一交互"`, `PROTOCOL_VERSION="f4a-proto-1"`。<br>2. `CONTENT_VERSION` 保持 `"content-f3-1"` 未递增，符合内容未变更标准。<br>3. 工作区内未创建任何 `.tscn`、UI 排版脚本、素材绑定、控制器外壳（F4-B）或 AI（F6），严格限定在 F4-A 无界面规则与统一交互内核范围内。 |

---

## 3. 对抗性验证复核

针对被审代码的关键承诺，审计方在代码与用例层面逐一核验了对抗性防御路径：

### 3.1 零副作用拒绝路径核查
- **核查方法**：在 `tests/fixtures/f4a_fixture.gd` 中定义 `state_fingerprint`，在非法答复提交前后完整比对 8 个核心状态维度：
  `revision`, `input_seq`, `request_seq`, `journal_size`, `zones`（全场所有区域卡牌列表完全一致）, `pending_request_id`, `rng_state`, `rng_calls`。
- **覆盖分支与证据**（`test_f4a_input_protocol.gd`）：
  1. **跨会话**（`session_id="session_other"`）：返回 `PROTOCOL_MISMATCH`，指纹前后一致。
  2. **协议不匹配**（`protocol_version="f4a-proto-0"`）：返回错误，指纹一致。
  3. **未来修订**（`based_on_revision = current + 1`）：返回 `STALE_REVISION`，指纹一致。
  4. **修订字段冲突**（`based_on_revision != revision`）：显式拒绝，不盲目选其一，指纹一致。
  5. **白名单外未知字段**（常规请求混入 `effect_scope_id`）：信封校验拒绝，指纹一致。
  6. **客户端伪造权威字段**（答复中携带 `input_seq=99`）：信封校验拒绝，指纹一致。
  7. **重复提交**（同一请求二次提交相同内容）：被拒且 `input_seq` 不推进。
  8. **依赖已变**（生成请求后给手牌区塞牌导致依赖变化）：重新派生令牌不符，返回 `STALE_TOKEN`。
- **核查结论**：**通过**。所有拒绝路径均确保状态机与实体完全未被污染。

### 3.2 方天画戟取消内核自动补齐与合法性校验
- **核查方法**：比对声明目标集合与事件记录中的目标集合，核查 `fangtianhuaji_extra_targets` 事件。
- **核查证据**（`test_f4a_halberd_targets.gd`）：
  - 声明 1 个目标：记录目标恰为 1 个，补齐事件记录数为 0，造成 1 次伤害。
  - 声明 3 个目标：原样记录 3 个目标，造成 3 次伤害。
  - 声明第 4 个目标（超上限）：被拒且零副作用。
  - 声明包含自身（`[2, 1]`）、重复（`[2, 3, 2]`）、死亡角色（`player(3).alive=false`）、攻击距离外（8 人局距离 5）：均被共用校验核心拦截拒绝。
- **核查结论**：**通过**。内核自动补齐已被彻底废除，改为使用者显式声明与严格统一校验。

### 3.3 T50 独立重建与 GDScript 别名共享复核
- **历史真实缺陷排查（IMP-F4A-04）**：
  在 GDScript 中，使用 `Array(source_array)` 构造的数组仅为浅层浅包装，若 `source_array` 为已存在数组，两者指向底层同一引用。DeepSeek 在早期版本中曾导致原会话与恢复实例共享 `remaining_card_ids` 引用。
- **当前代码核验**：
  查验 `transient_pool.gd`、`session_snapshot.gd` 与 `session_kernel.gd`：
  - `remaining_card_ids = initial_card_ids.duplicate()`
  - 快照序列化与反序列化全面采用 `.duplicate(true)` 与显式深拷贝；
  - `test_f4a_harvest_pool.gd` 中恢复实例取牌后，原会话的池成员、初始序列与实体标签未发生任何改变；
  - 恢复失败场景下，原会话对象及待决请求保持原样，未产生半载入残留对象。
- **核查结论**：**通过**。别名隐患已彻底排除，独立重建真实成立。

### 3.4 专属池与实体标签原子一致性防御
- **核查方法**：人为构造快照篡改数据并注入 `restore_snapshot`，以及在运行期注入非法牌。
- **核查证据**（`test_f4a_harvest_pool.gd`）：
  1. 实体上清除标签（`transient_pool_id=0`）→ 恢复失败，返回 `ok=false, session=null`。
  2. 实体标签篡改为其他池 ID（`pool_id + 7`）→ 恢复失败。
  3. 池剩余成员中人为放入重复牌 ID → 恢复失败。
  4. 池成员物理位置移至 `zone:discard_pile` 但仍留在池成员列表 → 恢复失败。
  5. 答复时提交池外实体牌或已取走的实体牌 → 被 `pool_member_problem` 拦截拒绝且零副作用。
- **核查结论**：**通过**。实体、区域与池标签三重校验严密有效。

### 3.5 传导过程中触发终局的技术收尾
- **核查方法**：在 5 人局（席位 3、4 为反贼，席位 4 已阵亡，席位 3 仅剩 1 点体力）中触发火焰伤害与传导，传导伤害击杀席位 3 后触发终局。
- **核查证据**（`test_f4a_chain_conduction.gd::_test_t47_terminal_stops_remaining_effects`）：
  - 席位 3 阵亡后产生反贼全灭终局判定；
  - `session.state.termination_state == 2`（FINISHED）；
  - `session.state.frames.is_empty() == true`（剩余结算帧被即刻清理清空）；
  - `EVENT_GAME_FINISHED` 在整个事件日志中恰好只记录一次；
  - 终局后再调用 `advance()` 直接返回 `FINISHED`，不再产生任何后续伤害结算或待答请求。
- **核查结论**：**通过**。终局收尾严格阻断了剩余牌效。

### 3.6 观察者投影脱敏与私有令牌防穿透
- **核查方法**：查验 `ChoiceRequest.to_dict(observer_seat_id)` 的序列化输出。
- **核查证据**（`src/rules/settlement/choice_request.gd`）：
  - 内部依赖校验令牌 `token` 无论在何种视角下，均未包含在 `to_dict` 输出字段内；
  - 传入其他席位或公共旁观席位时，`owner_visible` 为 `false`，返回的 `actions`、`card_candidates`、`target_candidates`、`options`、`context` 全部被强制置为空集合；
  - 观察者仅能得知存在询问事实及种类（`candidates_visible: false`），无法探测隐藏候选。
- **核查结论**：**通过**。完全符合 B 第 4 章与 DEF-01 的信息隔离设计。

---

## 4. F3 回归用例改写之削弱性审查

交接单明确要求，审查方必须对 DeepSeek 声称改写的 3 处 F3 用例进行**防削弱审查**，核查断言数由 2163 增至 2181 的真实性与合理性：

| 被改写用例文件与函数 | 改写前行为（F3 历史例外） | 改写后行为（F4-A 新规范） | 是否存在断言削弱、跳过、恒真或只断言不报错 | 审查判定 |
|---|---|---|---|---|
| `test_f3_equipment.gd`<br>`_test_fangtian_last_hand_card_extra_targets` | 期望内核自动补齐至多 2 个额外目标（`fangtianhuaji_extra_targets`） | 使用者显式声明 3 个目标，断言目标集原样结算；断言移牌前捕获（`captured_before_move`）；**追加**单目标声明子用例，断言只声明 1 个目标时不补齐 | **无削弱**。未删除目标结算断言，反而增加了移牌前捕获与单目标不补齐的双重防守断言。 | **合格（强化）** |
| `test_f3_equipment.gd`<br>`_test_fangtian_slash_class_and_limits` | 期望火杀/雷杀由内核自动补齐目标 | 使用者显式声明 3 个目标，断言普通杀/火杀/雷杀均适用方天上限 +2，且内核不自动补齐 | **无削弱**。保留了杀种类覆盖、非最后手牌、未装备与超上限的全部原有断言。 | **合格（强化）** |
| `test_f3_equipment.gd`<br>`_test_cixiongshuanggujian_choice`<br>`_test_cixiong_no_hand_forgery_path`<br>`_test_cixiong_discard_normal_path` | 杀指定目标后直接向目标发布二选一询问 | 杀指定目标后先向使用者询问发动（`CONFIRM_SKILL`），发动后再向目标询问；断言目标 `can_pass=false`；断言无手牌不可伪造弃牌；断言恰弃一张手牌且先技能后问闪 | **无削弱**。强化了使用者前置询问、`can_pass=false`、空弃牌防御以及与闪响应时序的前后关系断言。 | **合格（强化）** |
| `test_f3_tricks.gd`<br>`_test_instant_tricks_fire_attack_and_harvest`<br>`_test_harvest_reveal_and_grant` | 五谷丰登亮出牌后由内核按最小 ID 自动分牌 | 五谷丰登亮出后通过测试夹具以标准 `CHOOSE_CARDS` 驱动，允许非最小 ID，断言 5 名角色各得 1 张互不重复的实体牌 | **无削弱**。原有的 5 张亮出、5 个独立无懈窗口、5 张手牌净增与互不重复断言完整保留，驱动方式由内核旁路改为标准输入。 | **合格（强化）** |

**断言数增量核算**：
- 改写前 F3 全量断言基线：2163
- 改写后 F3 全量断言实测：2181（净增 18 个断言）
- **核查结论**：改写的 3 个模块完全由于 P-008 取代 F3 阶段例外而引起，没有出现任何删除断言、注销测试、空测试或 `check(true)` 恒真断言的削弱行为。

---

## 5. 证据链核验与分支命中抽查

审计方对 3 个关键通过用例进行了深入的分支逻辑命中推演与抽查：

### 抽查用例 1：`test_f4a_judgment_no_result.gd::_test_t44_main_deck_empty_discard_nonempty_reshuffles`
- **目标分支**：八卦阵判定时，主牌堆为空但弃牌堆非空，必须先触发弃牌堆重洗进入主牌堆，再翻开判定牌。
- **分支命中核查**：
  - 代码第 177 行记录 `shuffles_before`；
  - 第 192 行断言重洗事件数增加：`Fixture.event_count(session, EVENT_SHUFFLE) > shuffles_before`；
  - 第 194～196 行断言 `judgment_revealed` 恰好 1 次，`judgment_no_result` 恰好 0 次，`baguazhen_judgment` 恰好 1 次；
  - 第 202 行断言判定花色完全等于实际翻出的卡牌花色。
  - **推演**：若未执行重洗直接判定，牌堆为空必然触发 `judgment_no_result`，导致 194 行与 195 行直接硬失败。该用例确凿命中了重洗分支。

### 抽查用例 2：`test_f4a_chain_conduction.gd::_test_t46_fixed_base_and_independent_modifiers`
- **目标分支**：铁索连环固定基数传导，中间席位 3 白银狮子减伤为 1，席位 5 藤甲增伤为 3，基数不得被局部修正篡改回写。
- **分支命中核查**：
  - 初始受到 2 点火焰伤害；
  - 席位 3 体力减 1（4 -> 3）；
  - 席位 5 体力减 3（4 -> 1）；
  - 第 53 行断言 `chain_base_amount == 2`；
  - 第 60 行断言 `EVENT_DAMAGE_APPLIED == 3`。
  - **推演**：若席位 3 结算后将基数错误回写为 1，则席位 5 受藤甲 +1 修正后伤害将是 2（剩余体力 2 而非 1），断言第 48 行必将失败。断言精准切中“基数不回写且独立修正”的分支。

### 抽查用例 3：`test_f4a_halberd_targets.gd::_test_declare_one_two_three_targets`
- **目标分支**：使用者声明 1 个目标时，内核不得自动补齐额外目标。
- **分支命中核查**：
  - 第 63 行断言 `_declared_targets` 严格等于提交的单个目标；
  - 第 65 行断言 `fangtianhuaji_extra_targets` 事件数为 0；
  - 第 71 行断言伤害事件数恰为 1 次。
  - **推演**：若内核沿用 F3 旧逻辑自动补齐到 3 个目标，则实际伤害数将为 3，事件数将大于 0，63、65 与 71 行均会立即报错。断言真实有效覆盖目标不补齐分支。

---

## 6. 审查发现与工程观察（无阻塞性硬伤）

本次代码审查未发现违反 A v1.9 / B v1.3.2 / P-008 的硬性缺陷，但记录以下 3 项工程观察与后续联调提示：

### OBS-F4A-01（观察项）：LIFO 栈导致铁索连环子帧按逆序结算
- **位置**：`src/rules/state/session_kernel.gd` 第 736～760 行。
- **现象**：传导启动时遍历横置席位列表 `[3, 5]`，依次将子 `DamageFrame` 压入结算栈。由于结算栈属于后进先出（LIFO），后压入的席位 5 会先于席位 3 弹出结算。
- **评估**：在规则层面，所有传导目标均承受同一固定基数且无交互输入，体力扣减与横置解除最终结果一致；但在实体面杀习惯中，传导通常沿座次顺序结算。建议在 F4-B 控制器层或子帧调度时留意事件流呈现顺序。

### OBS-F4A-02（环境项）：Godot Windows 控制台子进程初始化环境要求
- **现象**：在 Windows 平台脱离用户桌面会话启动 Godot 进程（如某些 CI/CD 代理或无窗口背景任务）时，控制台程序可能因缺少 Window Station 上下文抛出 `STATUS_DLL_INIT_FAILED` (`0xC0000142`)。
- **评估**：属于操作系统与运行环境交互机制，已通过显式指定 `lpDesktop = r"winsta0\default"` 成功驱动与解决，建议后续自动化流水线参考此项配置。

### OBS-F4A-03（资源项）：无界面测试进程退出时的资源残留告警
- **现象**：测试脚本执行完毕并调用 `quit()` 退出时，引擎上报 `ObjectDB instances leaked at exit: 51229` 及 `Resources still in use at exit: 40`。
- **评估**：该现象源于 headless 模式下运行完数十个包含深层数据结构的大型测试套件后，未显式递归释放测试夹具引用的全局资源。所有测试用例本身的断言均在退出前成功完成，不影响规则机逻辑正确性；后续可在 F4-B/F5 构建更完善的测试清理套件。

---

## 7. 审查结论与后续移交建议

### 7.1 最终裁决
**建议通过（PASS）**。

### 7.2 裁决依据
1. **规范完整闭合**：DEF-01～DEF-04 四项技术契约、P-008 补丁以及 T43～T50、F4-I01～I05 的所有硬性条文均在代码中得到严密实现，逻辑自洽；
2. **测试全量绿灯**：审计方独立复跑 F4-A（25 套件 / 213 用例 / 2695 断言）与 F3 回归（18 套件 / 177 用例 / 2181 断言）全部通过，0 错误，0 失败；
3. **未发现断言削弱**：改写的 3 处 F3 用例均为配合 P-008 规范升级的强化断言，断言净增 18 个，无静默跳过；
4. **防御机制完备**：零副作用拒绝、快照独立重建、专属池三重校验、终局收尾及私有令牌脱敏均经受住了对抗性核验；
5. **版本与范围受控**：`version_declaration.gd` 声明准确，内容版本未虚增，严格限定在 F4-A 边界内，无越界代码。

### 7.3 移交声明与后续建议
- **职责边界声明**：本报告仅代表独立审查方对 **F4-A「规则补丁与统一交互」交付物** 的代码与测试复验负责，**不代表批准或放行后续 F4-B（表现层与控制器）及 F4-C（场景与表现）**；
- **最终阶段验收**：本报告作为专业审查输入，最终阶段验收与交接签发由 **项目负责人 / GPT 关卡** 裁定。
