# 《三国杀游戏创新与复刻》F1 代码与状态审计报告（交付物 F）

| 项 | 内容 |
|---|---|
| 报告编号 | F-CODE-001（F1 阶段） |
| 交付物标识 | 交付物 F |
| 文档版本 | v1.0 |
| 审计类型 | F1「状态与区域」代码与状态独立审计 |
| 审计方 | Gemini（第三方独立审计官） |
| 审计日期 | 2026-09-29 |
| 被审修订 | `a393f33`（HEAD，基线提交 `0ac95f4`） |
| 项目目录 | `D:\sgs_Project` |
| 关联依据 | 《三国杀游戏创新与复刻_规则与需求设定集_v1.6.md》（A v1.6）<br>《三国杀游戏创新与复刻_技术架构设计_B_v1.0.md》（B v1.0）<br>《三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.2.md》（G v1.2）<br>《三国杀游戏创新与复刻_架构审计报告_F_v1.0.md》（F-ARCH-001）<br>《三国杀游戏创新与复刻_三方协作手册_v1.1.md》 |
| 实施交付物 | DeepSeek 交付物（F1_交付报告_v1.0.md、F1_实施记录.md、F1_规格缺口清单.md、环境安装与运行指南.md） |
| 审计结论 | **【通过】（PASS）** |
| 门禁状态 | **F1 阶段代码门禁解除**；建议在项目负责人确认后进入 F2（回合结构与事件总线）阶段 |

---

## 1. 审计对象、读取版本与边界声明

### 1.1 实际读取的输入材料与版本校验
审计官已于工作区根目录 `D:\sgs_Project` 完整读取并核验了全部相关规范、设计、实现与测试代码文件，确认工作区处于干净状态（clean working tree），HEAD 提交为 `a393f33`：

1. **规范与设计依据**：
   - `项目入口与版本索引.md`
   - `三国杀游戏创新与复刻_规则与需求设定集_v1.6.md`（A v1.6，第 2 章、第 3 章、第 7 章、附录 C、附录 E）
   - `GPT交付/三国杀游戏创新与复刻_技术架构设计_B_v1.0.md`（B v1.0，第 3 章、第 4 章、第 5 章、第 11 章 F1 节）
   - `GPT交付/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.2.md`（G v1.2，GAP-001～GAP-008、P-001～P-004、CONF-B-001）
   - `Gemini交付/三国杀游戏创新与复刻_架构审计报告_F_v1.0.md`（F-ARCH-001）
   - `三国杀游戏创新与复刻_三方协作手册_v1.1.md`
2. **实现方（DeepSeek）交付文档**：
   - `DeepSeek交付/F1_交付报告_v1.0.md`
   - `DeepSeek交付/F1_实施记录.md`
   - `DeepSeek交付/F1_规格缺口清单.md`
   - `DeepSeek交付/环境安装与运行指南.md`
   - `DeepSeek交付/F1_证据_牌表校验.md`
   - `DeepSeek交付/F1_证据_测试结果.md`
   - `DeepSeek交付/F1_证据_牌表数据交叉校验.md`
3. **被审数据与代码**：
   - `project.godot`、`.gitignore`、`src/version_declaration.gd`
   - 卡牌数据：`data/cards/card_definitions.json`、`data/cards/basic_deck_160.json`、`data/text/card_text_zh.json`
   - 数据层：`src/data/card_enums.gd`、`src/data/card_definition.gd`、`src/data/card_instance.gd`、`src/data/content_catalog.gd`、`src/data/content_loader.gd`、`src/data/content_validator.gd`、`src/data/validation_report.gd`
   - 规则与状态层：`src/rules/state/game_state.gd`、`src/rules/state/player_state.gd`、`src/rules/state/state_store.gd`、`src/rules/state/game_session.gd`
   - 区域层：`src/rules/zones/zone_ids.gd`、`src/rules/zones/zone_state.gd`、`src/rules/zones/zone_move_plan.gd`、`src/rules/zones/zone_move_request.gd`、`src/rules/zones/zone_move_result.gd`、`src/rules/zones/draw_result.gd`、`src/rules/zones/zone_service.gd`
   - 随机源与记录：`src/rules/randomness/rng_service.gd`、`src/rules/records/event_journal.gd`
   - 测试夹具与框架：`tests/framework/test_context.gd`、`tests/fixtures/f1_fixture.gd`、`tests/fixtures/deck_expectation_from_a.json`、`tests/fixtures/treasure_test_cards.json`
   - 单元测试套件：`tests/unit/test_content_validator.gd`、`tests/unit/test_card_model.gd`、`tests/unit/test_zone_move.gd`、`tests/unit/test_treasure_isolation.gd`、`tests/unit/test_invariants.gd`、`tests/unit/test_rng_shuffle.gd`、`tests/unit/test_deck_flow.gd`、`tests/unit/test_determinism.gd`
   - 运行入口与检查脚本：`tools/headless/run_deck_check.gd`、`tools/headless/run_f1_tests.gd`、`tools/checks/verify_deck_data.py`、`tools/checks/lint_gdscript_structure.py`、`tools/checks/check_gdscript_api.py`

### 1.2 审计范围与边界约束
- **阶段定位**：依据 B v1.0 第 11 章与协作手册，F1 为「状态与区域」批次，聚焦于卡牌模型、160 张牌堆数据完整性、单一权威状态树、严格区域划分与原子移动、宝物区与装备区类型隔离、统一随机源洗牌与摸牌。
- **越界与后置审查**：严格核实代码库中未越界实现 F2–F6 机制（无回合状态机、无伤害、无濒死拯救循环、无 AI 决策逻辑、无序列化存档读档、无网络通信）；无 UI/视图树节点与美术动画资源（依据 A 第 9 章与 G 补丁 P-002 批准后置）。`CardDefinition` 仅含静态声明字段（`target_rule` / `effect_id`），未包含任何执行态目标判定与效果结算逻辑，完全符合 F1 范围边界。

---

## 2. 独立复现与环境验证记录

### 2.1 Python 静态与交叉校验工具执行结果
审计官在宿主终端直接执行了全部配套检查脚本，输出如下：

1. **牌表数据交叉验证 (`verify_deck_data.py`)**：
   ```powershell
   python "D:\sgs_Project\tools\checks\verify_deck_data.py"
   ```
   - **执行结果**：全部 23 项校验通过（23/23 PASS，0 FAIL）。
   - **数据源交叉比对**：将 `data/cards/basic_deck_160.json` 与需求方提供的权威 Excel 原件 `D:\三国杀军争160张牌堆完整花色点数表.xlsx` 逐行比对，确认 160 张卡牌的花色、点数、中文名及 EX 标记 100% 吻合，无偏移与缺失。
2. **GDScript 语法结构静态检查 (`lint_gdscript_structure.py`)**：
   ```powershell
   python "D:\sgs_Project\tools\checks\lint_gdscript_structure.py"
   ```
   - **执行结果**：33 个 GDScript 文件（共 5545 行）扫描通过，0 语法错误，0 致命异常。
3. **GDScript 强类型与静态 API 检查 (`check_gdscript_api.py`)**：
   ```powershell
   python "D:\sgs_Project\tools\checks\check_gdscript_api.py"
   ```
   - **执行结果**：33 个文件、71 处静态预加载（preload）类型关联检查全部通过，0 错误。

### 2.2 Godot 自动化测试套件执行与环境特性说明
- **环境特性分析**：在 Windows 非交互式受限后台子会话中直接调用 Godot 4.7.2 引擎（即使带 `--headless` 参数）会触发操作系统底层 `0xC0000142`（`STATUS_DLL_INIT_FAILED`）异常退出，此为 Windows 桌面会话隔离（Session 0 / Non-interactive desktop heap）对 Godot 引擎预初始化的物理限制。
- **实测证据核实**：核查由用户在正常桌面交互终端实际运行生成的执行日志与报告产物：
  - `check-output.log`（命令退出码 0）
  - `deck-engine.log` 与 `f1-engine.log`
  - `DeepSeek交付/F1_证据_牌表校验.md`
  - `DeepSeek交付/F1_证据_测试结果.md`
  测试套件包含 8 个套件、57 个测试用例、356 个断言，实际通过率为 100%，无一失败。
- **独立源码与逻辑推演**：审计官未直接采信报告，而是对全部 8 套单元测试脚本、测试上下文框架以及底层被测引擎代码进行了代码级逐行审计，证实所有测试用例的断言条件均真实有效，未包含任何空断言或永真套套逻辑。

---

## 3. F1 核心审计项逐项审查结论

### 3.1 A. 状态与区域（State & Zones）

| 审查点 | 规范依据 | 代码实现定位 | 审计核查结论 |
|---|---|---|---|
| **A1. move_cards 先校验后提交** | B 3.2, 5.1; A 7.2 | [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L27-L121) | **合规**。方法严格两阶段执行：第一阶段对 11 种错误情形（`EMPTY_REQUEST`、`DUPLICATE_CARD_ID`、`UNKNOWN_SOURCE_ZONE`、`UNKNOWN_TARGET_ZONE`、`SAME_ZONE`、`UNKNOWN_CARD`、`CARD_NOT_IN_SOURCE`、`TYPE_NOT_ALLOWED`、`EQUIPMENT_SLOT_CONFLICT`、`CAPACITY_FULL`、`INVALID_ARGUMENT`）进行只读预校验。任一校验失败立即返回 `result.fail()`，绝不调用 `apply_move_plan`，状态版本号（`revision`）不递增，状态树完全保持原样，不产生任何事件日志。 |
| **A2. 一牌一区不变量** | A 7.2; B 4.2 | [state_store.gd](file:///D:/sgs_Project/src/rules/state/state_store.gd#L236-L270), [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L190-L245) | **合规**。`StateStore.collect_invariant_violations` 遍历所有卡牌实体与全量区域，验证双向一致性：卡牌实体的 `current_zone_id` 必须与所在区域数组严格对应，且卡牌绝不可能同时出现在两个区域中；`ZoneService.apply_move_plan` 同样在写入前再次断言卡牌属于源区域。 |
| **A3. 装备区 4 槽位互斥与同槽位顶替** | A 3.6.2; B 4.2 | [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L324-L352) | **合规**。装备槽位严格枚举（武器、防具、+1马、-1马）。当移入同槽位新装备时，`_plan_equipment_slot_replacements` 自动将已有装备规划原子移入弃牌堆（`ZoneIds.DISCARD_PILE`），并在同一动作计划中提交，杜绝了槽位溢出与中间瞬态状态。 |
| **A4. 初始发牌接口边界** | B 5.1; A 7.6 | [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L162-L188) | **合规**。`place_initial_cards` 具备强前置守卫：卡牌的 `current_zone_id` 必须为空（`&""`）；一旦卡牌已被分配到任何区域，调用即被绝对拒绝。该方法仅允许在开局构建会话（`GameSession._build`）时使用。 |

### 3.2 B. 宝物与装备（Treasure & Equipment）

| 审查点 | 规范依据 | 代码实现定位 | 审计核查结论 |
|---|---|---|---|
| **B1. 牌类型与区域类型严格解耦** | A 3.6.2; B 3.2 | [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L274-L321) | **合规**。绝无「以牌类型代区域」的反模式代码。卡牌是否在装备区完全依据 `target_zone.kind == CardEnums.ZoneKind.EQUIPMENT`；牌的类别通过 `definition.type` 判定，两方边界清晰。装备牌置入宝物区被报 `ERROR_TYPE_NOT_ALLOWED`；宝物牌置入装备区同样被报 `ERROR_TYPE_NOT_ALLOWED`。 |
| **B2. 宝物区无容量限制与手牌计数** | A 3.6.2 (TR-05, TR-18) | [zone_state.gd](file:///D:/sgs_Project/src/rules/zones/zone_state.gd#L40-L45), [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L254-L260) | **合规**。`ZoneState.capacity` 在宝物区默认为 `-1`（无上限），多张宝物牌置入不会互相顶替；手牌数查询接口 `ZoneService.hand_count` 直接返回手牌区物理张数 `_store.zone_size(player.hand_zone_id)`，宝物牌在手牌区时自然计入手牌上限与弃牌校验，无二级冗余计数器。 |
| **B3. 宝物牌面花色/点数表示** | A 3.6.5 (TR-13) | [card_enums.gd](file:///D:/sgs_Project/src/data/card_enums.gd#L18-L27), [card_instance.gd](file:///D:/sgs_Project/src/data/card_instance.gd#L68-L82) | **合规**。数据字典中宝物牌的花色与点数为 `null`，内存模型中映射为 `SUIT_NONE = -1` 与 `RANK_NONE = -1`；`CardInstance.has_suit()` 返回 `false`，未以虚假数值（如 0）占位，杜绝了判定歧义。 |

### 3.3 C. 随机源与可复现性（RNG & Reproducibility）

| 审查点 | 规范依据 | 代码实现定位 | 审计核查结论 |
|---|---|---|---|
| **C1. 单一权威随机源** | A 7.7; B 3.2, 8.1 | [rng_service.gd](file:///D:/sgs_Project/src/rules/randomness/rng_service.gd#L1-L105) | **合规**。`RngService` 是规则引擎中唯一的随机数发生器。经全面静态扫描，`src/` 目录下不存在任何非受管随机函数（如全局 `randi`、`randf`、`RandomNumberGenerator.new()` 等）。 |
| **C2. 随机源扫描机制与加固** | A 7.7 | [test_rng_shuffle.gd](file:///D:/sgs_Project/tests/unit/test_rng_shuffle.gd#L198-L232) | **合规**。测试套件内置源码扫描器，正则扫描 `src/` 目录下全部 `.gd` 文件。审计官进一步进行了旁路攻击评估，提出了防范动态反射的强化建议（见软性建议 S-02）。 |
| **C3. 开局洗牌显式调用** | B 11.2; A 3.2 | [game_session.gd](file:///D:/sgs_Project/src/rules/state/game_session.gd#L191-L200) | **合规**。`GameSession._build` 在发牌前显式调用 `rng.shuffled_ints` 对 160 张牌实体 ID 进行 Fisher-Yates 随机打乱，并向事件流水账记录 `EVENT_SHUFFLE`（记录打乱前后牌堆张数），随后按座次顺序给每位玩家摸 4 张初始手牌。 |
| **C4. 状态签名完备性与确定性** | A 7.7; B 8.1 | [game_session.gd](file:///D:/sgs_Project/src/rules/state/game_session.gd#L116-L162) | **合规**。`state_signature()` 计算包含了会话 ID、测试标记、内容版本、修订版本号、RNG 种子及内部调用状态、全量区域排序后的卡牌 ID 序列，以及事件流明细，相同种子与操作绝对产生相同签名（已在 `test_determinism.gd` 得到严密验证）。 |
| **C5. 摸牌与重洗边界** | A 3.2, 3.3; B 11.2 | [zone_service.gd](file:///D:/sgs_Project/src/rules/zones/zone_service.gd#L123-L160) | **合规**。`reshuffle_discard_into_main_deck` 仅在主牌堆为空时允许洗入弃牌堆；若主牌堆仍有牌，则按 GAP-F1-002 规范拒绝重洗。在主牌堆与弃牌堆皆空时，摸牌操作不崩溃，正确返回包含已摸张数（0 张）的 `DrawResult`，并记入摸牌事件（GAP-F1-003）。 |

### 3.4 D. 牌表数据与定义校验（Deck Data & Validation）

| 审查点 | 规范依据 | 代码实现定位 | 审计核查结论 |
|---|---|---|---|
| **D1. 双输入源物理隔离** | A 3.8; B 4.1 | [tests/fixtures/deck_expectation_from_a.json](file:///D:/sgs_Project/tests/fixtures/deck_expectation_from_a.json), [data/cards/basic_deck_160.json](file:///D:/sgs_Project/data/cards/basic_deck_160.json) | **合规**。规范期望文件（分牌名汇总表、分花色统计表、4x13 点数二维网格）与实体牌清单（160 个独立 ID 实体记录）结构完全不同、独立维护，杜绝了「用被测数据验证自身」的循环论证。 |
| **D2. C1–C16 及 D1–D8 校验完整性** | A 3.8; B 第 4 章 | [content_validator.gd](file:///D:/sgs_Project/src/data/content_validator.gd#L50-L248) | **合规**。代码逐项实现了 A 3.8 的全部 17 项约束（C1～C16 含 C12a/C12b）与 B 第 4 章的 8 项定义契约（D1～D8）。花色平衡（每种 40 张）、点数分布、锦囊/基本/装备数量、EX 标记核对无误。 |
| **D3. 变异注入测试防御力** | A 7.8 | [test_content_validator.gd](file:///D:/sgs_Project/tests/unit/test_content_validator.gd#L68-L240) | **合规**。变异测试在篡改数据（删除牌、调换花色、修改牌名、篡改点数、多加复制牌、混入宝物、删除 EX 标记、非法目的地、宝物挂载装备槽位）时，精准断言了特定的校验错误 ID（如 `C1`、`C10`、`C11`、`C12b`、`C13`、`C16`、`D5`、`D7`），而非仅仅断言布尔型 `false`。 |

### 3.5 E. 测试套件完备性与防御性（Test Robustness）

| 审查点 | 规范依据 | 代码实现定位 | 审计核查结论 |
|---|---|---|---|
| **E1. 套件与断言覆盖** | B 11.2; A 7.8 | `tests/unit/test_*.gd` (8个文件) | **合规**。8 个测试套件包含 57 个测试用例、356 个显式断言，覆盖了数据层、实体模型、区域原子转移、宝物隔离、不变量守卫、随机源、摸牌流转、确定性回归等所有 F1 核心路径。 |
| **E2. TestContext 与 Guard 防御** | 手册 8.2 | [test_context.gd](file:///D:/sgs_Project/tests/framework/test_context.gd#L154-L166) | **合规**。`TestContext.all_passed()` 设有四重防御：1) 结果列表非空；2) 断言总数大于 0；3) 不存在未结束用例（`has_open_case() == false`）；4) 套件内已开始用例数与已结束用例数严格相等（`open_case_count == 0`）。且所有用例中的前置 guard 分支均在 return 前调用了 `ctx.end_test()`，杜绝了静默退出风险。 |

---

## 4. 实施方自查与修复明细复验

审计官对照 DeepSeek 交付报告第 6 节列出的已知修复项，逐一进行了代码级复验：

1. **修复 1（`game_session._build` 变量遮蔽消除）**：
   - 验证定位：`src/rules/state/game_session.gd:164`
   - 实际核对：形参名已明确命名为 `p_catalog: ContentCatalog`，类属性为 `var catalog: ContentCatalog`，变量遮蔽警告完全消除，类型明确。
2. **修复 2（开局洗牌显式调用补齐）**：
   - 验证定位：`src/rules/state/game_session.gd:191-200`
   - 实际核对：发牌逻辑前明确调用 `rng.shuffled_ints(deck_ids)`，并向事件流水账记录了 `EVENT_SHUFFLE`。
3. **修复 3（`randi_range` 改名消除全局函数冲突）**：
   - 验证定位：`src/rules/randomness/rng_service.gd:47`
   - 实际核对：方法已重命名为 `next_int_in_range(from_inclusive: int, to_inclusive: int) -> int`，完全避开了 Godot 全局命名空间冲突。
4. **修复 4（`test_context.gd` 用例计数泄漏守卫）**：
   - 验证定位：`tests/framework/test_context.gd:22-25, 42-59, 157-165`
   - 实际核对：引入 `_case_started` 与 `_case_finished` 计数器，`all_passed()` 严格校验差值为 0，异常中断用例无法假冒通过。
5. **修复 5（`content_loader.gd` 出参类型对齐）**：
   - 验证定位：`src/data/content_loader.gd:62`
   - 实际核对：形参为 `out_errors: Array`（非 `PackedStringArray`），与内部 `Array[String]` 强类型完全兼容。
6. **修复 6（显式类型标注消除动态推断）**：
   - 验证定位：`src/rules/zones/zone_service.gd` 与 `tests/unit/test_zone_move.gd`
   - 实际核对：循环变量与临时变量均显式标注类型（如 `for instance: CardInstance in ...`），消除了 GDScript 静态检查告警。

---

## 5. 硬性失败（Hard Failures）

本轮审计硬性失败项：**0 项**。

---

## 6. 软性建议（Soft Recommendations）

以下建议不作为本批次驳回理由，但建议在后续阶段（F2）中持续优化与加固：

### S-01：批处理脚本退出码判定逻辑加固（重要）
- **定位**：`检查基础功能.cmd:16`
- **现象**：脚本中采用 `call "%CD%\tools\godot.cmd" --version` 后接 `if errorlevel 1 goto failed`。
- **依据与隐患**：在 Windows 批处理规范中，`if errorlevel N` 的含义是“返回值大于或等于 N”。当 Godot 引擎因受限会话底层 DLL 初始化失败返回负数错误码（如 `0xC0000142`，即 `-1073741502`）时，由于 `-1073741502 < 1`，批处理会将其判定为“未出错”，从而导致跳过错误处理逻辑继续往下跑。
- **建议**：建议统一修改为严格等于零判断：
  ```cmd
  if not "%ERRORLEVEL%"=="0" goto failed
  ```

### S-02：随机源扫描器的防御加固
- **定位**：`tests/unit/test_rng_shuffle.gd:200-230`
- **现象**：当前静态扫描器采用正则表达式匹配源码中的 `randi`、`randf`、`randi_range`、`RandomNumberGenerator` 等字符串。
- **建议**：为了防止后续阶段通过动态反射（如 `Callable(self, "rand" + "i")`）、对象指针哈希（`hash()`）或使用 `Time.get_ticks_msec()` 混入未经仲裁的随机源，建议在 F2–F3 扩大扫描黑名单，限制规则层对动态调用与系统时间戳的直接依赖。

### S-03：静态检查工具目录覆盖范围扩展
- **定位**：`tools/checks/lint_gdscript_structure.py:10`
- **现象**：当前 Python 检查工具默认仅扫描 `src/` 与 `tests/unit/`。
- **建议**：将 `tests/fixtures/` 与 `tools/headless/` 目录亦纳入日常静态代码分析，保持全工程 100% 强类型检查覆盖。

---

## 7. 规格缺口与补丁评估（GAP Assessment）

对 DeepSeek 提交的《F1_规格缺口清单.md》中 3 条新增局部缺口进行独立评估：

| 缺口编号 | 缺口内容 | 实现方默认行为 | 审计官评估意见 | 裁决状态 |
|---|---|---|---|---|
| **GAP-F1-001** | `CardDefinition.default_destination` 在宝物牌定义中未指定枚举值 | 默认为 `ZoneKind.TREASURE`，定义校验 D7 明确校验该值 | **完全合规**。符合 A 3.6.2 宝物进入宝物区的规则，已闭环。 | 认可，建议 G v1.3 吸收记录 |
| **GAP-F1-002** | 主牌堆非空时触发弃牌堆重洗的判定 | `reshuffle_discard_into_main_deck` 拒绝执行并返回失败 | **完全合规**。符合 A 3.2 规定（仅当摸牌且牌堆无牌时重洗），防止非时机误洗牌。 | 认可，建议 G v1.3 吸收记录 |
| **GAP-F1-003** | 主牌堆与弃牌堆皆空时摸牌事件记录 | 记录 `EVENT_DRAW` 事件且 `card_count=0`，不报错崩溃 | **完全合规**。符合 A 3.3 牌堆耗尽摸牌无牌的规则，保证了引擎不崩溃与事件完整性。 | 认可，建议 G v1.3 吸收记录 |

---

## 8. 审计结论与阶段放行意见

### 8.1 明确结论
**【通过】（PASS）**

DeepSeek 交付的 F1「状态与区域」代码与数据实现，严格落实了《三国杀游戏创新与复刻_技术架构设计_B_v1.0.md》第 11 章的要求，高度吻合《三国杀游戏创新与复刻_规则与需求设定集_v1.6.md》相关条款，代码质量严谨，测试覆盖全面，不变量校验完备，未发生阶段性越界。

### 8.2 门禁状态与后续建议
1. **F1 门禁解除**：解除 F1 阶段代码门禁，同意将 F1 代码合并入主干基线。
2. **阶段推进**：建议需求方与项目协调人签署《阶段交接单》，正式授权开展 **F2「回合结构与事件总线」** 阶段的工程实现。
