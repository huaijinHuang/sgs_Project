# 《三国杀游戏创新与复刻》F3 定向修复复验补充报告（交付物 F · F-CODE-003 v1.1）

| 项 | 内容 |
|---|---|
| **报告编号** | F-CODE-003（v1.1 定向复验补充报告） |
| **交付物标识** | 交付物 F |
| **文档版本** | v1.1 |
| **审计/复验类型** | AUD-F3-Q01 / AUD-F3-Q02 定向修复独立复验与全量回归（只报不改） |
| **审计方** | Gemini（本项目唯一独立审计方） |
| **复验日期** | 2026-10-01 |
| **工程基线** | `3819788cb23be6084d78c911f7067be580bc8967`（F2 验收基线，分支 `main`） |
| **被审版本** | F3 未提交工作区（内容版本 `content-f3-1`，本轮无新提交） |
| **项目根目录** | `D:\sgs_Project` |
| **审计依据** | 《三国杀游戏创新与复刻_规则与需求设定集_v1.8.md》（A v1.8）<br>《三国杀游戏创新与复刻_技术架构设计_B_v1.2.md》（B v1.2）<br>《三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.7.md》（G v1.7）<br>《三国杀游戏创新与复刻_F3前置规格补丁_P-007_v1.1.md》（P-007 v1.1）<br>《三国杀游戏创新与复刻_F3审计校对与修复分流_v1.0.md》（GPT 交付）<br>《三国杀游戏创新与复刻_F3代码审计报告_F_v1.0.md》（Gemini 原报告，保持原文不改写） |
| **被审实施材料** | DeepSeek 交付材料：<br>- `archive/阶段实施与测试证据/F3_定向修复与复验材料_v1.0.md`<br>- `archive/阶段实施与测试证据/F3_交付报告_v1.0.md`（2026-09-30 基线材料保持未改动）<br>- `archive/阶段实施与测试证据/F3_证据_测试结果.md`（时间戳保持 2026-09-30 17:51 未覆盖） |
| **复验裁决** | **【通过】（PASS）** |
| **门禁状态** | **硬性失败 0 项；AUD-F3-Q01、AUD-F3-Q02 两项登记差异已全部独立复核闭合；软性建议 3 项（非阻塞）；全量回归 18 套件 / 177 用例 / 2163 断言 100% 通过；F1/F2 基线未受破坏。**<br>**建议提交需求方签署 F3 阶段验收。** |

---

## 0. 审计边界与纪律声明

1. **只读审计与零修改纪律**：复验全过程严格执行只报不改。未修改 `D:\sgs_Project` 中任何工程源码、卡牌数据、现有测试用例及交付文档；此前出具的《三国杀游戏创新与复刻_F3代码审计报告_F_v1.0.md》原文完全保留，本报告作为独立的 v1.1 补充报告归档。
2. **拒绝采信自证结论**：本审计官独立复现、独立构造测试、独立扫描输出，不以 DeepSeek 交付材料的自测结论作为任何判定依据。
3. **未越界判定**：严格区分 F3 批次范围与 F4 增量规范（A v1.9 / P-008 v0.1）；F4 涉及的主动选目标交互协议、使用者“可不发动”询问、未答复超时默认及 UI 层，均按待确认边界处理，不作为本轮 F3 的硬性失败。
4. **测试证据口径澄清**：修复前基线 18 套件 / 173 用例 / 2048 断言严格按“修复前旧基线”记录，绝不计入本轮修复的新增测试证据。新增测试证据以本轮独立实测净增的 4 个用例 / 115 条断言及受控回退突变拦截为准。
5. **验收建议职责定位**：本报告仅提供独立审计方之技术判断与“是否建议提交需求方签署”之建议，不代填需求方验收，不僭越给出“F3 已验收”之法律或业务裁决。

---

## 1. 审计对象与指纹一致性核验

### 1.1 工作区与 Git 状态核验

- **Git HEAD**：`3819788cb23be6084d78c911f7067be580bc8967`（F2 验收基线提交，分支 `main`）。
- **工作区状态**：F3 为基于该基线的未提交工作区，内容版本声明为 `content-f3-1`，本轮无新增 git commit。
- **运行引擎**：Godot Engine v4.7.2.stable.official.ed1daf0bf，可执行文件为 `D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe`。

### 1.2 被审核心文件 SHA-256 哈希校验

按照审计要求，对受检工作区中 6 个核心修复与测试文件进行 SHA-256 计算，前 16 位与全量哈希如下表所示：

| 文件路径 | 预期 SHA-256（前 16 位） | 实测 SHA-256（前 16 位） | 实测完整 SHA-256 | 比对结果 |
|---|---|---|---|---|
| `src/rules/settlement/card_use_frame.gd` | `1446C45D82F07483` | `1446C45D82F07483` | `1446c45d82f0748395b5399b57631bef3880e108455f434fc6848fe18ce105d1` | **一致 (MATCH)** |
| `src/rules/actions/action_validator.gd` | `43BBD533BFA7E5A9` | `43BBD533BFA7E5A9` | `43bbd533bfa7e5a960712d9e64b8ccd5a091ecea82b8c403d0c779726f5ff990` | **一致 (MATCH)** |
| `src/rules/settlement/slash_frame.gd` | `B9C45E3AFB6A5C3C` | `B9C45E3AFB6A5C3C` | `b9c45e3afb6a5c3cc29cd8a10dee1af98cb0b92a8d685e1ac2ec408d91fb342b` | **一致 (MATCH)** |
| `src/rules/state/session_kernel.gd` | `93188AA797C60FC1` | `93188AA797C60FC1` | `93188aa797c60fc1ede68468008ed299ee93dd0bc95c374e725caee145fd7596` | **一致 (MATCH)** |
| `tests/unit/test_f3_equipment.gd` | `C38C1C50BB721E89` | `C38C1C50BB721E89` | `c38c1c50bb721e890118678fc51142ed0e7d457f8f307844c6f5a6d93adad209` | **一致 (MATCH)** |
| `tests/fixtures/f3_fixture.gd` | `81085D4B6CF57F98` | `81085D4B6CF57F98` | `81085d4b6cf57f9851d8886661616c40e92fc166b54803058ae9d78fbb46da8c` | **一致 (MATCH)** |

核对结论：受检文件 SHA-256 前 16 位 100% 吻合，确认受检工作区对象完全匹配，允许进入实质复验。

---

## 2. AUD-F3-Q01 / AUD-F3-Q02 逐项独立复验

### 2.1 AUD-F3-Q01：方天画戟「最后手牌杀」分支未命中与杀类别复验

#### 2.1.1 结论
**【已闭合】（PASS）**。

#### 2.1.2 独立复验命令与关键输出
- **命令 A（GPT 原核查入口）**：
  ```powershell
  & '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . -s .tools/gpt-f3-f4-review/probe_equipment.gd
  ```
  **实测关键输出**：
  ```text
  FANGTIAN_HAND_BEFORE=1
  FANGTIAN_SUBMIT_ACCEPTED=true
  FANGTIAN_DECLARED_TARGETS=[2, 5, 4]
  FANGTIAN_EXTRA_EVENTS=1
  ```
  *(对照：修复前输出为 `FANGTIAN_DECLARED_TARGETS=[2]`, `FANGTIAN_EXTRA_EVENTS=0`)*

- **命令 B（DeepSeek 独立探针）**：
  ```powershell
  & '.tools/godot/Godot_v4.7.2-stable_win64_console.exe' --headless --path . -s .tools/deepseek-f3-fix/probe_f3_fix.gd
  ```
  **实测关键输出**：
  ```text
  FIX_FANGTIAN_HAND_BEFORE=1
  FIX_FANGTIAN_SUBMIT_ACCEPTED=true
  FIX_FANGTIAN_DECLARED_TARGETS=[2, 5, 4]
  FIX_FANGTIAN_EXTRA_EVENTS=1
  FIX_FANGTIAN_ADDED=[5, 4]
  FIX_FANGTIAN_DAMAGE_APPLIED=3
  FIX_FANGTIAN_HEALTH=[5, 3, 4, 3, 3]
  FIX_FANGTIAN_HUOSHA_TARGETS=[2, 5, 4]
  FIX_FANGTIAN_HUOSHA_EXTRA_EVENTS=1
  FIX_FANGTIAN_LEISHA_TARGETS=[2, 5, 4]
  FIX_FANGTIAN_LEISHA_EXTRA_EVENTS=1
  ```

#### 2.1.3 核心要点逐项核查结论
1. **多目标结算真实性**：声明 1 个目标 `[2]` 后自动追加到 3 个目标 `[2, 5, 4]`，追加事件 `fangtianhuaji_extra_targets` 恰好 1 次（`added: [5, 4]`）。自动推进后，席位 2、4、5 体力均由 4 扣减至 3，席位 3（未追加）体力保持 4，`EVENT_DAMAGE_APPLIED` 恰好发生 3 次，证明三个目标均独立经历了完整伤害流程，非仅打印事件日志。
2. **判定时机修正**：`card_use_frame.gd` 中 `_step_declare()` 在移牌至处理区（`STEP_TO_PROCESSING`）之前调用 `_fangtian_extra_targets_available()`。该函数通过新增的 `_used_card_is_last_hand_card()` 以实体牌 ID 判定 `hand.size() == 1 and int(hand[0]) == used_card_id()`。代码中已彻底根除移牌后 `host.hand_count(source_seat_id) == 0` 的错误残余逻辑。
3. **杀类别全面性（普通杀／火杀／雷杀）**：代码全面消费 `action_validator.is_slash_definition()`。检查确认 `card_use_frame.gd`（行 185）与 `action_validator.gd`（行 198、224、358、430）的所有分支已统一支持火杀与雷杀，不存在孤立遗留的 `definition_id == &"sha"` 缺陷分支。
4. **约束边界未被放宽（独立构造验证）**：
   - 构造提交本人目标 `[1]`：被 `validate_use` 拒绝（`牌不能指定自己`）。
   - 构造提交包含本人的多目标 `[2, 1]`：被拒绝（`目标数量不合法`）。
   - 构造提交重复目标 `[2, 3, 2]`：被拒绝（`目标席位重复：2`）。
   - 构造提交 4 个目标 `[2, 3, 4, 5]`（超出上限+2）：被拒绝（`目标数量不合法：4`）。
   - 构造提交已阵亡目标：被拒绝（`目标不是合法目标`）。
   - 构造手牌为 2 张时声明 3 目标：被拒绝。
   - 追加目标严格按当前角色起逆时针依次从合法目标池（存活、非本人、在武器攻击范围内）选取。
5. **协议边界明确**：确认 `GAP-F3-008` 维持开放（由谁选定、能否少选待 P-008 明确），F4 的主动声明交互协议未在此次修复中越界偷跑。

---

### 2.2 AUD-F3-Q02：雌雄双股剑「无手牌目标空弃牌绕过代价」复验

#### 2.2.1 结论
**【已闭合】（PASS）**。

#### 2.2.2 独立复验命令与关键输出
- **命令 A（GPT 原核查入口）**：
  **实测关键输出**：
  ```text
  DUAL_TARGET_HAND_BEFORE=0
  DUAL_SUBMIT_ACCEPTED=true
  DUAL_REQUEST_KIND=CHOOSE_OPTION
  DUAL_REQUEST_OPTIONS=["let_source_draw_one"]
  DUAL_EMPTY_DISCARD_ACCEPTED=false
  DUAL_SOURCE_DRAW_EVENTS=0
  ```
  *(对照：修复前输出为 `DUAL_REQUEST_OPTIONS=["discard_one_card", "let_source_draw_one"]`, `DUAL_EMPTY_DISCARD_ACCEPTED=true`)*

- **命令 B（DeepSeek 独立探针）**：
  **实测关键输出**：
  ```text
  FIX_DUAL_NO_HAND_TARGET_HAND=0
  FIX_DUAL_NO_HAND_KIND=CHOOSE_OPTION
  FIX_DUAL_NO_HAND_OPTIONS=["let_source_draw_one"]
  FIX_DUAL_NO_HAND_FORGED_ACCEPTED=false
  FIX_DUAL_NO_HAND_FORGED_REVISION_UNCHANGED=true
  FIX_DUAL_NO_HAND_PENDING_KEPT=true
  FIX_DUAL_NO_HAND_VALID_ACCEPTED=true
  FIX_DUAL_NO_HAND_SOURCE_HAND_DELTA=1
  FIX_DUAL_NO_HAND_SOURCE_DRAW_EVENTS=1
  FIX_DUAL_DISCARD_TARGET_HAND=1
  FIX_DUAL_DISCARD_PUBLISHED_OPTIONS=["discard_one_card", "let_source_draw_one"]
  FIX_DUAL_DISCARD_OPTION_ACCEPTED=true
  FIX_DUAL_DISCARD_CANDIDATES=[47]
  FIX_DUAL_DISCARD_EMPTY_REJECTED=true
  FIX_DUAL_DISCARD_PICK_ACCEPTED=true
  FIX_DUAL_DISCARD_CARD_ZONE=zone:discard_pile
  FIX_DUAL_DISCARD_SOURCE_DRAW_EVENTS=0
  FIX_DUAL_DISCARD_NEXT_REASON=slash_target_response
  ```

#### 2.2.3 核心要点逐项核查结论
1. **无手牌目标候选集合**：目标席位手牌为 0 时，发布的请求候选严格仅为 `["let_source_draw_one"]`；向其提交 `discard_one_card` 答复被底层拒绝（`accepted == false`），且状态修订号不递增、原请求保持挂起等待、无任何摸牌或弃牌副作用。
2. **生成校验与提交校验一体化复核（防伪造与时序陈旧）**：
   - 请求上下文携带数据化校验契约：`context["option_requirements"] = {"discard_one_card": {"seat_id": target, "hand_min": 1}}`。
   - `session_kernel.gd` 的 `_validate_choose_option` 严格调用 `option_requirement_problem()` 进行动态复核。
   - 即使发布请求时目标有手牌，但在答复提交前目标失去了手牌，提交校验仍会精确识别出该选项当前不满足手牌条件并予以拦截，杜绝了网络协议伪造或时序陈旧漏洞。
3. **正常弃牌路径无回退污染**：
   - 目标有手牌时，正常发布两个选项 `["discard_one_card", "let_source_draw_one"]`。
   - 目标选择 `discard_one_card` 后，进入 `CHOOSE_CARDS` 询问；候选牌严格为其手牌；空牌答复 `[]` 或非手牌答复均被拒绝；合法选牌后牌进入 `zone:discard_pile`；使用者不摸牌（`draw_events == 0`）。
4. **令使用者摸牌时序**：选择 `let_source_draw_one` 后，使用者摸牌 1 张（`reason=cixiongshuangguijian`）；该子帧结算完成先于后续的 `slash_target_response`（询问闪）。
5. **反向误伤隔离**：`session_kernel.gd` 中若请求上下文不含 `option_requirements`，`option_requirement_problem` 立即返回空串，不附加任何校验。经查证，八卦阵、寒冰剑、麒麟弓、青龙偃月刀、贯石斧、朱雀羽扇属性转换及宝物判定等全量选择请求均未受任何干扰。
6. **协议边界明确**：确认 `GAP-F3-010` 剩余部分（使用者“可不发动”询问、未答复超时）未被宣称关闭，未违规提前实施。

---

## 3. 全量测试与独立实测数据对比

### 3.1 独立复跑全量汇总表

本审计官在本机环境下独立执行全量测试套件、F1/F2 回归套件以及全量脚本错误扫描，实测数据如下：

| 测试入口 / 检查项 | 执行命令（基于 Godot 4.7.2 控制台） | 套件数 | 用例数 | 断言数 | 通过数 | 失败数 | 运行期错误 | 退出码 | 脚本错误扫描（SCRIPT/Parse/Compile Error） |
|---|---|---|---|---|---|---|---|---|---|
| **F3 全量测试入口（含 F1/F2 回归）** | `run_f3_tests.gd -- res://.tools/deepseek-f3-fix/gemini-reverify-f3.md` | **18** | **177** | **2163** | **177** | **0** | **0** | **0** | **0 条** |
| **F1 单独回归入口** | `run_f1_tests.gd -- res://.tools/deepseek-f3-fix/gemini-reverify-f1.md` | 8 | 57 | 356 | 57 | 0 | 0 | 0 | 0 条 |
| **F2 黄金路径回归入口** | `run_f2_tests.gd -- res://.tools/deepseek-f3-fix/gemini-reverify-f2.md` | 13 | 110 | 958 | 110 | 0 | 0 | 0 | 0 条 |
| **GPT 探针复验** | `-s .tools/gpt-f3-f4-review/probe_equipment.gd` | — | — | — | — | — | 0 | 0 | 0 条 |
| **DeepSeek 探针复验** | `-s .tools/deepseek-f3-fix/probe_f3_fix.gd` | — | — | — | — | — | 0 | 0 | 0 条 |
| **Gemini 独立综合探针** | `-s <scratch>/gemini_detailed_probe.gd` | 1 | 2 | 27 | 27 | 0 | 0 | 0 | 0 条 |

### 3.2 与 DeepSeek 自述数据核对说明
- **套件数/用例数/断言数**：DeepSeek 自述 F3 为 `18 套件 / 177 用例 / 2163 断言，失败 0`。Gemini 独立实测数据完全一致，无偏差。
- **与修复前基线差异**：
  - 修复前基线：18 套件 / 173 用例 / 2048 断言；
  - 修复后当前：18 套件 / 177 用例 / 2163 断言；
  - **真实净增**：4 个测试用例，115 条断言，全部位于 `tests/unit/test_f3_equipment.gd` 中。

---

## 4. 强证据：受控回退突变测试（Mutation Testing）

为验证新增的 4 个用例是否真正具备缺陷拦截能力（排除“断言空转”或“恒真断言”之嫌疑），本审计官在隔离沙箱副本中，将两处修复代码精确回退为修复前缺陷形态，并运行 F3 全量套件：

- **回退缺陷注入点**：
  1. `card_use_frame.gd`：回退为仅判定 `definition_id == &"sha"` 与 `host.hand_count(source_seat_id) == 0`。
  2. `slash_frame.gd`：回退为无条件提供两个选项，且无手牌候选为空时直接 `STEP_ASK_DODGE` 跳过代价。
  3. `session_kernel.gd`：移除 `option_requirement_problem` 提交校验。
- **突变执行结果**：
  - 套件数：18，用例数：177，断言数：2154；
  - 通过用例：174，**失败用例：3**，**失败断言：16**；
  - **退出码：1**。
  - **3 个失败用例明细**：
    1. `test_f3_equipment / 规范：方天画戟最后一张手牌杀追加两个合法目标并全部结算（A 3.5.1 / AUD-F3-Q01）`（失败断言 5 条：目标未追加、追加事件为 0、各目标未受伤害）；
    2. `test_f3_equipment / 规范：方天画戟适用于火杀／雷杀且受最后手牌与 +2 上限约束（A 3.1 / 3.5.1）`（失败断言 6 条：火杀/雷杀未追加、追加事件为 0、方天条件不满足）；
    3. `test_f3_equipment / 边界：雌雄双股剑无手牌目标只剩令使用者摸牌，空弃牌答复被拒绝（AUD-F3-Q02）`（失败断言 5 条：获得了弃牌选项、伪造提交未被拒绝、修订号被篡改、未摸牌）。
  - *注：第 4 个新增用例（正常弃牌路径）在回退状态下正常通过，证明其覆盖的是不受缺陷影响的正常业务路径。*
- **测试有效性结论**：新增测试用例与两个缺陷强绑定，能 100% 击杀回退突变，证据确凿有效。

---

## 5. 问题分流与状态裁决

### 5.1 硬性失败清单
- **本轮硬性失败：0 项**。

### 5.2 历史与当前问题闭合状态表

| 编号 | 类别 | 问题描述 | 涉及模块 | 当前复验裁决 | 最终状态 |
|---|---|---|---|---|---|
| **AUD-F3-Q01** | 登记差异 | 方天画戟「最后手牌杀」分支未命中、火杀/雷杀未适用 | `card_use_frame.gd`<br>`action_validator.gd` | 声明阶段实体卡匹配、杀类别一体适用、多目标完整结算 | **【已闭合 / PASS】** |
| **AUD-F3-Q02** | 登记差异 | 雌雄双股剑无手牌目标可空弃牌绕过摸牌代价 | `slash_frame.gd`<br>`session_kernel.gd` | 候选仅发布摸牌、生成与提交共用校验拦截伪造答复 | **【已闭合 / PASS】** |

### 5.3 软性建议（非阻塞）

| 编号 | 类别 | 建议内容 | 建议处理方式 |
|---|---|---|---|
| **S-01** | 软性建议 | **引擎退出期资源泄漏与 ObjectDB 告警（继承 F-CODE-003 S-04 / F4-L01）**：F3 入口退出时报告 `38397 ObjectDB instances were leaked`, `39 resources still in use`；F2 入口报告 `14841 / 32`。 | 保持开放，不影响逻辑断言正确性，纳入 F4 生命周期及交互层架构阶段统一治理。 |
| **S-02** | 软性建议 | **工程版本声明同步（版本维护）**：当前代码 `src/version_declaration.gd` 中声明 `SPEC_GAP_VERSION = "G v1.7"`，而仓库中文档已演进至记录本轮发现的 `G v1.8`。 | 建议在 F3 签署及 F4 启动交接时，由 GPT 统筹统一推进版本常量同步。 |
| **S-03** | 软性建议 | **规格缺口编号与口径统合**：DeepSeek《F3 规格缺口清单》与 GPT《P-008 v0.1》同时使用了 `GAP-F3-007～011` 编号，部分细节文字口径有微差。 | 建议由 GPT 在正式发布 A v1.9 及最终交接清单时统一对齐口径。 |

---

## 6. 新发现与仍开放的规则/协议边界

经本次复验，未发现新增代码缺陷；既有规范边界状态如下：

1. **GAP-F3-008（方天画戟额外目标的选择主体、顺序与少选机制）**：**仍开放**。
   - 当前 F3 实现：出牌阶段如满足方天条件，内核在声明阶段自动按当前角色起逆时针从合法候选池补齐至多 2 个额外目标（总计至多 3 目标）。
   - 目标状态：P-008 提议在 F4 改为由玩家/Agent 主动声明 1～3 个目标；本轮未擅自提前实现 F4 协议，该行为符合 F3 阶段边界。
2. **GAP-F3-010（雌雄双股剑使用者“可不发动”、超时及拒绝机制）**：**仍开放（除已修复部分）**。
   - 当前 F3 实现：目标无手牌时候选收紧为摸牌，伪造空弃提交被内核硬拦截；顺序固定为先二选一、后询问闪。
   - 目标状态：使用者发动前的主动询问与超时默认属于 F4 交互范畴，本轮未违规实现，该边界清晰可控。
3. **GAP-F3-007（牌堆耗尽判定）、GAP-F3-009（属性传导边界）、GAP-F3-011（五谷分配交互）**：维持原 F-CODE-003 报告与 P-008 记录，待需求方确认 A v1.9 后在后续批次落地。

---

## 7. 最终裁决与建议

1. **两项差异是否可作为已闭合事项**：
   **可以**。AUD-F3-Q01 与 AUD-F3-Q02 均有清晰的代码行级落位、完整的生成与提交双重校验逻辑、真实多目标结算支撑，且经受控回退突变测试证实其守护测试的有效性，两项差异完全闭合。
2. **当前是否建议提交需求方签署 F3 阶段验收**：
   **建议提交需求方签署 F3 验收**。
3. **裁决理由**：
   - 工作区指纹一致，硬性失败项为 0；
   - 修复严格在 A v1.8 / B v1.2 / P-007 v1.1 授权范围内闭环，未越界引入未生效草案（A v1.9 / P-008 v0.1）；
   - 18 套件 / 177 用例 / 2163 断言全部通过，0 脚本错误，F1/F2 黄金路径基线零破坏；
   - 遗留边界全部登记在册且与 F4 交互层形成良好衔接，满足项目交接门禁标准。

---

## 8. 未覆盖范围与环境级限制声明

1. **引擎启动期环境错误**：
   - 输出中包含 `ERROR: Could not create directory: 'C:/Users/junxu/AppData/Roaming/Godot/app_userdata'`、`ERROR: Could not create directory: 'user://logs'`、`ERROR: Failed to open log file for writing: user://logs/godot.log`、`ERROR: Failed to read the root certificate store`。
   - **原因**：受限于 Windows 自动化沙箱运行环境的安全上下文与桌面堆隔离（参见 F-CODE-003 1.1 节），非特权沙箱进程对用户 roaming 目录无写权限且无法访问系统根证书库。该错误在引擎初始化最早期抛出，先于任何测试代码运行，与游戏业务逻辑完全无关，GPT 及 DeepSeek 的原始运行日志中均如实记录了相同现象。
2. **退出期 ObjectDB 泄漏告警**：
   - 引擎退出时的 ObjectDB 及资源告警系 Godot 在 headless 批量跑测模式下销毁 SceneTree 的底层宿主行为，已在 F2/F3 多轮审计中作为统一环境特性跟踪，不影响规则状态机与断言正确性。
