# F4-A／P-009 铁索传导固定上下文一致性补修汇总 v1.0

| 项 | 内容 |
|---|---|
| 编号、版本与日期 | DSH-F4-A-CHAIN-Q06-FIX-001，v1.0，2026-10-02，America/New_York |
| 方向 | GPT 发布 HANDOVER-F4-A-CHAIN-FIX-001 **v1.1** → DeepSeek 定向补修 AUD-F4A-Q06 → Gemini 增量补验（建议 F-CODE-004-CHAIN-SUPP v1.1） |
| 授权范围 | 只补齐**已有技术契约**中的固定上下文一致性校验（Q06-A～E）与其正式反例；不含 F4-B／C、F5、F6，不改游戏规则 |
| 依据 | A v1.10；[B v1.3.3 第 15.3 节](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md)；[P-009 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导顺序与阵亡补丁_P-009_v1.0.md)；工程声明 G v1.16、协调记录 [G v1.18](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.18.md) |
| 执行依据 | [HANDOVER-F4-A-CHAIN-FIX-001 v1.1](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.1.md)；[GPT 复验接收与二次分流 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F4-A铁索快照修复复验接收与二次分流_v1.0.md) |
| 冻结指纹 | [F4-A_铁索快照修复后核查工程指纹_2026-10-01.json](../../docs/技术架构与阶段交接/F4-A_铁索快照修复后核查工程指纹_2026-10-01.json)（120 个工程文件 + 7 项他方证据／探针 + 5 项 DeepSeek 上一轮提交的交付材料） |
| 复现入口 | GPT 入口 [`.tools/gpt-f4a-chain-fix-closeout/probe_fixed_context.gd`](../.tools/gpt-f4a-chain-fix-closeout/probe_fixed_context.gd)（**原文未改**，SHA-256 `fb66d2eb…915661`）；本轮用逐行派生副本（仅输出路径不同）运行 |
| 工程身份 | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的未提交 F3＋F4-A＋P-009 增量；未创建提交，未改动 A/B/P、牌表与他方交付 |
| 结论边界 | 本材料**不自行宣布 F4-A 最终验收**、不放行 F4-B／C／F5／F6；交 Gemini 出增量补验报告后再由 GPT 核对并提交需求方 |

## 1. 本轮修复的既有契约缺口（不是新规则）

**Q04-A/B/C 与 Q05 的既有修复成果全部保留**（T58-A 114 断言、T58-B 104 断言、T47-B 加强、
导出 `local` 深拷贝 D6 及其断言均未删除或弱化）。本轮只闭合 HANDOVER v1.1 登记的
**AUD-F4A-Q06：固定上下文只校验「类型／枚举合法」，未校验与已保存捕获事实的一致性**。

B v1.3.3 15.3「最小恢复与兼容」已明确要求「原帧／调度器／子帧引用一致……及**固定上下文一致**」，
「启动与上下文」要求保存资格、原伤害帧 ID、最初目标、原来源、属性、牌引用与实际扣血基数。
因此 Q06 **不是新规则**，无需再次请求游戏规则确认，也**未**改变传导 `cause`、武器／防具适用范围或牌表。

| 编号 | 缺陷（修复前，GPT 冻结实测 `ok=true`） | 根因 | 本轮修复 |
|---|---|---|---|
| AUD-F4A-Q06-A | 初始 DAMAGE 的 `chain_attribute` 火 2→雷 3，原伤害 `local.attribute` 仍为火：恢复后最初目标受火伤、后续全部变雷伤 | `_collect_chain_damage_frame_problems()` 对 `chain_attribute` **只校验火／雷枚举**，未与原伤害属性比对 | `chain_attribute` 必须等于本帧已提交伤害属性 `local["attribute"]`；调度帧属性必须等于原伤害帧捕获的 `chain_attribute` |
| AUD-F4A-Q06-B | 已成立 `chain_qualified` true→false，成立时保存的固定上下文与资格记录仍在：恢复后整个传导取消（`[3,2,5,4]`→`[3]`） | `if not bool(qualified): continue` 把 **false 当成跳过一致性检查的通道** | false 时不得保留任何**资格成立专属**上下文（`QUALIFICATION_ONLY_CONTEXT_KEYS`）；已有调度帧的原伤害帧必须仍是 `qualified=true`；真实 false 路径（无这些键）继续合法 |
| AUD-F4A-Q06-C | `chain_card_id` 由合法无实体引用 -1 改为现存实体 ID 1，原 `card_id` 与捕获记录仍为 -1：启动事件牌引用漂移 | `chain_card_id` **只校验整数类型**（也未校验实体存在性） | `chain_card_id` 必须等于本帧已提交牌引用 `local["card_id"]`；调度帧 `card_id` 必须等于原伤害帧捕获值 |
| AUD-F4A-Q06-D | 调度帧 `attribute` 火→雷，原伤害与当前活动子帧仍为火：同一批次后续目标改受雷伤 | `_collect_chain_frame_problems()` 只校验调度帧属性枚举合法与键为整数，**未与批次原伤害／子帧联合核验** | 调度帧属性＝原伤害帧 `chain_attribute`；活动子帧 `local["attribute"]`＝本批固定属性 |
| AUD-F4A-Q06-E | 活动子 DAMAGE 通用 `source_seat_id` 1→4，其 `chain_origin_source_seat_id` 与调度帧来源仍为 1：矛盾状态仍可恢复 | 只核验子帧自述的 `chain_origin_*` 字段与调度帧一致，**未核验子帧实际 `source_seat_id`** | 活动子帧实际 `source_seat_id` 必须等于本批来源与自身保存的 `chain_origin_source_seat_id` |

修复位置（全部在 `import_snapshot()` 成功返回／替换会话**之前**执行；失败 `ok=false`、
`session=null`、原因可定位、原会话与原待答请求保持可继续）：

- `src/rules/state/session_snapshot.gd`
  - 新增常量 `QUALIFICATION_ONLY_CONTEXT_KEYS`；
  - `_collect_chain_damage_frame_problems()`：Q06-A／B／C（初始／非子 DAMAGE 帧的固定属性、
    固定牌引用与资格事实一致性）；
  - `_collect_chain_frame_problems()` 及其新增静态辅助 `_collect_scheduler_origin_conflicts()`：
    Q06-A／C／D／E（原伤害帧 → 调度帧 → 活动子帧三方固定上下文联合校验）；
  - 两处函数文档注释同步说明 Q06 契约（不含行为变更）。
- `tests/unit/test_f4a_chain_conduction.gd`：新增 `T58-C`（143 断言）与辅助 `_assert_rejection_reason()`，
  并在 `run()` 注册；文件头用例清单同步。

未改动任何其他生产文件：`chain_conduction_frame.gd`、`frame_codec_registry.gd`、`damage_frame.gd`、
`session_kernel.gd`、`version_declaration.gd`、夹具与全部牌表／data 逐字节不变。

## 2. 修复实现要点（只用已保存捕获事实，不从当前状态反推）

1. **初始 DAMAGE 帧（非传导子，步骤 5／6／7）**
   - `chain_qualified` 缺失／非布尔：拒绝（Q05 既有）。
   - `chain_qualified == false`：若存在 `chain_origin_target_seat_id`／`chain_source_seat_id`／
     `chain_attribute`／`chain_card_id`／`chain_base_amount` 任一键即拒绝（这些键只在
     `_capture_chain_qualification()` 的**成立分支**写入）。真实 false（普通伤害／无实际伤害／
     完全防止／受伤时非横置）只写 `chain_qualification_reason`，**不写**这些键，仍可恢复。
   - `chain_qualified == true`：保留既有「`applied_amount>0`、原目标＝帧目标、来源＝帧来源、
     基数＝已提交实际伤害」校验；新增 **`chain_attribute == local["attribute"]`**、
     **`chain_card_id == local["card_id"]`**；并拒绝「成立却保留不成立原因」的自相矛盾。
2. **原伤害 → 调度器（`_collect_scheduler_origin_conflicts()`）**：调度帧只可能由**资格已成立**的
   初始伤害帧创建（`damage_frame.gd::_step_chain()` 在 `chain_qualified` 为 false 时直接结束），
   因此要求原伤害帧 `chain_qualified=true` 且保存全部固定上下文，并逐项核验
   `调度帧.attribute == 原帧.chain_attribute`、`调度帧.card_id == 原帧.chain_card_id`、
   `调度帧.chain_base_amount == 原帧.chain_base_amount`、
   `调度帧.source_seat_id == 原帧.chain_source_seat_id`、
   `调度帧.origin_target_seat_id == 原帧.chain_origin_target_seat_id`；
   原帧固定上下文**缺失／非整数**即报「批次上下文不完整」，**不猜测补齐**。
3. **活动子帧**：保留 Q04-B／C 的四项归属键与实际父子关系校验；新增
   **子帧实际 `source_seat_id`＝本批来源**、**子帧 `local["attribute"]`＝本批固定属性**、
   **子帧 `local["card_id"]`＝本批固定牌引用**。
4. **明确的合法语义（不被误拒）**：
   - 初始者已死亡、来源已阵亡：全部比较**只读已保存的整数 ID**，不读取 `alive` 或死亡清理后的
     横置标记；
   - 合法无实体牌引用 `-1`：`chain_card_id`／调度帧 `card_id`／子帧 `card_id` 同为 -1 时一致；
   - 真实资格 `false`：无成立专属上下文即可恢复；
   - 子目标经藤甲／白银狮子等修正后的**实际伤害不被强制等于批次基数**：三方比较只用
     `chain_base_amount`（捕获时固定的基数），不使用子帧 `applied_amount`。

## 3. 改动文件与完整 SHA-256

以 GPT 冻结指纹 120 个工程文件逐项重算：**118 逐字节不变、2 变化、0 缺失**
（`round-changes.json`）。他方（GPT／Gemini）证据与探针 **7/7 未改**（含本入口原文与结果）；
`received_documents_and_gpt_evidence` 中另有 5 项 DeepSeek 自身交付材料，其中上一轮材料未改、
本轮的 4 件按交接要求更新（材料哈希随文书更新变化，不属工程源码）；
`gemini_hash_checks` 的 10 项中 8 项不变，另 2 项正是本轮修改的 2 个文件（其余为历史报告值）。

| 文件 | 字节 | SHA-256（本轮修复后） | 冻结指纹值（上一轮） |
|---|---|---|---|
| `src/rules/state/session_snapshot.gd` | 46158 | `d5edcd9418e677f7ce4546d9b8ae68147658f6275882232edfbea047c26fb307` | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` |
| `tests/unit/test_f4a_chain_conduction.gd` | 124877 | `3bf4a0c3530c5ac067efc978cd10e58e6660539c61d4e37bddc6671d06fc2881` | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` |

未改动（逐字节一致，抽样复核）：`src/version_declaration.gd`
（`a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261`）、
`src/rules/settlement/chain_conduction_frame.gd`
（`a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c`）、
`src/rules/settlement/frame_codec_registry.gd`
（`285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a`）、
`src/rules/settlement/damage_frame.gd`、`src/rules/state/session_kernel.gd`、
`tests/fixtures/*` 与全部 `data/` 牌表。

**GPT 冻结证据未被改动**（本轮只读引用）：`probe_fixed_context.gd`
（`fb66d2eb09ec7e44402cdb4ba3a02f0a8108efe0e871fe931e098e65ee915661`）、
`fixed-context-results.json`（`624ed86e413f9cb4edd535da6c15cb91d315713b787f19ddba667cb1f072b372`）、
`fixed-context-execution.json`（`a51f0ed3a0a43adfc080e7ffc26667bc4bf2d3e0647dbe7f6b01eb14888496c9`）。
本轮复现使用**派生副本**（逐行相同、仅输出路径不同，
`probe_q06_fixed_context_derived.gd` = `9aa312bea5f0c226d3055a67b6997ebec4c7dc17ad2d57bc2e30d2b042659ded`）。

## 4. 修复设计对照（B v1.3.3 15.3 原文 → 本轮落点）

| B 15.3 要求 | 本轮落点 |
|---|---|
| 「固定上下文一致」（Q06 核心） | 原伤害帧↔调度帧↔活动子帧三方逐项相等：资格、属性、牌引用、固定基数、原目标、来源（新增） |
| 「保存……属性、牌引用」且「不按当前状态反推」 | 只与**同帧／同批已保存字段**比较；`chain_attribute==attribute`、`chain_card_id==card_id`（新增） |
| 「启动与上下文」资格为真的不可变事实 | false 不得与成立专属上下文共存；已存在调度帧则原伤害帧必须为 true（新增） |
| 「子目标……独立防具／技能修正」 | 只比较 `chain_base_amount` 与 ID 类固定值；**不**把 `applied_amount` 等于批次基数（避免误拒白银狮子／藤甲） |
| 「当前子帧与游标席位一致」「原帧／调度器／子帧引用一致」 | Q04-A／C 既有校验保留；新增实际来源、属性、牌引用的一致（Q06-D／E） |
| 「初始者已死亡是合法状态」 | 三方校验不读取 `alive`／横置标记；T56-B／T58-B／T58-C 继续断言可恢复 |
| 「无效拒绝且原会话不变」 | 全部校验位于返回／替换会话之前；`ok=false`、`session=null`、原会话指纹与待答请求不变 |

## 5. 反例与合法对照实测

### 5.1 GPT 复现入口派生运行（五变体逐一被拒，两对照仍可恢复）

命令：`godot --headless --path <项目根> --script res://.tools/deepseek-f4a-q06-fix/probe_q06_fixed_context_derived.gd`
（退出码 0，脚本错误 0，`original_unchanged=true`；结果 `q06-fixed-context-derived.json`）。

| 变体 | 修复前（GPT 冻结 `fixed-context-results.json` 实测） | 本轮修复后（派生运行实测） |
|---|---|---|
| 有效初始对照 | `ok=true`；席位 `[3,2,5,4]` 全火伤、来源 1、`card_id=-1` | `ok=true`；`[3,2,5,4]` 全火、来源 1、牌引用 -1（逐项一致） |
| **Q06-A** 初始 `chain_attribute` 火→雷 | `ok=true`；最初火、后续 2／5／4 变雷 | **`ok=false`**：`伤害帧 27 的固定属性 chain_attribute=3 与本帧已提交伤害属性 attribute=2 不一致` |
| **Q06-B** `chain_qualified` true→false | `ok=true`；伤害 `[3,2,5,4]`→`[3]`（传导取消） | **`ok=false`**：`伤害帧 27 的传导资格为 false，但仍保留资格成立时的固定上下文 chain_*（5 项）` |
| **Q06-C** `chain_card_id` -1→现存实体 ID 1 | `ok=true`；启动事件 `card_id` 变为 1 | **`ok=false`**：`伤害帧 27 的固定牌引用 chain_card_id=1 与本帧已提交牌引用 card_id=-1 不一致` |
| 有效子救援对照 | `ok=true`；`[2,3,5,4]` 全火、活动子帧与批次来源均 1 | `ok=true`；`[2,3,5,4]`，完成记录 `applied_amount=1`／`result_captured=true` |
| **Q06-D** 调度帧 `attribute` 火→雷 | `ok=true`；最初 2、子目标 3 火，后续 5／4 变雷（批次混合属性） | **`ok=false`**：`调度帧 30 的固定上下文 attribute=3 与原伤害帧 27 的 chain_attribute=2 不一致`（并附带子帧属性不一致） |
| **Q06-E** 活动子帧实际 `source_seat_id` 1→4 | `ok=true`；保留「实际来源 4／记录来源 1」矛盾 | **`ok=false`**：`调度帧 30 的活动子帧 31 实际来源席位 4 与本批来源 1 不一致` |

五个变体的 `ok=false` 原因均可定位到具体帧与字段（非泛化「加载失败」）；两个有效对照
在新对象中**完整续跑**到整环结束，`original_unchanged=true`。

### 5.2 正式测试 T58-C（完整续跑对照 ＋ 原因可定位）

`T58-C`（`test_f4a_chain_conduction._test_t58_q06_fixed_context_consistency`，143 断言）在
真实 `NEED_INPUT` 置景（初始救援种子 7901／子救援种子 7903）上覆盖：

| 类别 | 变体 | 断言结果 |
|---|---|---|
| 有效初始对照 | 恢复后完整续跑 `[3,2,5,4]`，与不中断对照**权威状态与事件序列逐项一致** | `ok=true` |
| Q06-A | 初始固定属性 火→雷（原伤害仍为火） | `ok=false` ＋原因含「与本帧已提交伤害属性」 |
| Q06-B | 已成立资格 true→false（成立上下文仍在） | `ok=false` ＋原因含「仍保留资格成立时的固定上下文」 |
| Q06-C | 固定牌引用 -1→现存实体 ID（原 `card_id` 仍为 -1） | `ok=false` ＋原因含「与本帧已提交牌引用」 |
| 真实资格 false 对照 | 普通（非属性）伤害：无成立专属上下文 | `ok=true`（不得误拒） |
| 有效子救援对照 | 恢复后完整续跑 `[2,3,5,4]`，与不中断对照权威投影一致 | `ok=true` |
| Q06-D | 调度帧属性 火→雷（原伤害／活动子帧仍为火） | `ok=false` ＋原因可定位 |
| Q06-E | 活动子帧实际来源 1→4（记录来源仍为 1） | `ok=false` ＋原因含「实际来源席位」 |
| Q06-C′／C″ | 调度帧／原伤害帧固定牌引用 -1→现存实体 ID | 均 `ok=false`（三方互为参照） |
| Q06-D′／A′ | 活动子帧属性 火→雷／原伤害固定属性 火→雷 | 均 `ok=false` |

每个非法变体都由 `_assert_atomic_rejection()` **逐项**断言：`ok=false`、`session=null`、
`problems` 非空、原会话**完整指纹逐项不变**、原待答请求 ID／令牌不变，并在「原会话当前状态」
的独立恢复副本上真实答复同一救援请求（`accepted=true`）证明仍可继续——不是全部操作后只查一次。

## 6. 正式测试新增与保留

| 用例 | 定位 | 断言 | 覆盖 |
|---|---|---|---|
| **T58-C（新增）** | `_test_t58_q06_fixed_context_consistency` | **143** | Q06-A～E 五种单字段改写的原子拒绝与原因可定位；真实资格 false；有效初始／子救援**完整续跑**与不中断对照权威投影一致；4 个同源扩展变体 |
| T58-A（保留） | `_test_t58_q04_child_snapshot_joint_validation` | 114 | Q04-A／B／C 原反例与合法非零游标 |
| T58-B（保留） | `_test_t58_q05_initial_qualification_validation` | 104 | Q05 原反例、合法 false、完全防止、初始者已死亡 |
| T47-B（保留） | `_test_t47_middle_full_prevention_continues` | 33 | 中间完全防止不重置不阻断（含上轮 +4） |
| T50／T56-A／B／C／T46～T57／Q03 等 | 原样 | 原样 | 未删除、未弱化、未回改期望；未新增恒真断言 |

## 7. 全量实测（真实运行；stdout／stderr、退出码、诊断与资源残留分开记录）

证据目录：`.tools/deepseek-f4a-q06-fix/`；命令、退出码、摘要与诊断见
`execution-results.json`，输出原文见各 `final-*-stdout.txt`／`-stderr.txt`。

| 入口 | 命令 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | SCRIPT/Parse/Compile | 退出码 | ObjectDB／资源残留 |
|---|---|---|---|---|---|---|---|---|---|
| F4-A 全量（含 F1～F3）**本轮** | `godot --headless --path <根> --script res://tools/headless/run_f4a_tests.gd -- <证据>` | 25 | **233** | **3568** | 0 | 0 | 0 | 0 | 82200／41 |
| F3 回归（含 F1／F2）**本轮** | `godot --headless --path <根> --script res://tools/headless/run_f3_tests.gd -- <证据>` | 18 | 177 | 2186 | 0 | 0 | 0 | 0 | 38663／40 |
| 结构检查 | `python tools/checks/lint_gdscript_structure.py` | — | — | `FILES=110 LINES=34534 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
| API 检查 | `python tools/checks/check_gdscript_api.py` | — | — | `FILES=110 PRELOADS=352 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
| Q06 派生复现入口 | 见 5.1 | — | — | 5 反例 `ok=false` ＋ 2 对照 `ok=true`（不计入正式断言） | — | — | 0 | 0 | 2374／29 |
| 冻结指纹核对 | `python .tools/deepseek-f4a-q06-fix/verify_q06_fingerprint.py` | — | — | `120 = 118 不变 / 2 变化 / 0 缺失`；他方（GPT／Gemini）证据与探针 7/7 不变 | — | — | 0 | 0 | 不适用 |

**历史对照（仅作对照，不作为本轮结果）**：修复前 F4-A 25／232／3425（含上一轮 T58-A/B），
F3 18／177／2186。本轮净增 **1 用例／143 断言**（T58-C），未删除或弱化任何既有断言。

引擎退出诊断（与规则代码无关，逐项如实记录，不据此宣称「无任何告警」）：
`Could not create directory: 'C:/Users/<用户>/AppData/Roaming/Godot/app_userdata'`、
`Error attempting to create data dir`、`Could not create directory: 'user://logs'`、
`Failed to open log file for writing: user://logs/godot.log`、
`Failed to read the root certificate store.`，以及 `ObjectDB instances were leaked at exit`／
`resources still in use at exit`（F4-L01，仍开放）。`SCRIPT ERROR／Parse Error／Compile Error` 均为 0。
本轮 F4-A 残留计数高于上一轮，直接来源是新用例额外创建会话；ObjectDB 计数在相同配置的不同运行间
本身有波动（本轮同配置两次运行分别为 80901／41 与 82200／41），**不据此推断已定位泄漏根因**。
`*-stderr.txt` 含 PowerShell 对 Godot stderr 的原生命令错误装饰（会回显调用命令行），
因此其哈希随调用方式变化，按本次运行时间点登记，核对以内容与退出码为准。

## 8. 版本与兼容决策（不虚增）

- 工程版本声明**未改**：`src/version_declaration.gd` 逐字节不变
  （A v1.10／B v1.3.3／G v1.16／P-009 v1.0／`f4a-proto-1`／`content-f3-1`／批次 F4-A）。
  G v1.18 保持**协调记录**身份，未写入工程常量。
- `SNAPSHOT_SCHEMA` 仍为 `f4a-rule-snapshot-1`；`FRAME_SCHEMA_VERSION` 与
  `versions.chain_scheduler_version` 仍为 1。本轮只**收紧校验**、不改变结构或字段，
  因此不升 schema、不升协议／内容版本；与既有契约冲突的旧／非法状态继续**显式原子拒绝**，
  无静默迁移。
- 未改动：传导 `cause`、武器／防具适用范围、牌表与牌名定义、输入协议语义；
  未实现 F4-B 完整快照／控制器／磁盘记录／回放／UI。

## 9. 未做与保留项（未解决限制，如实登记）

- **未自行复跑「修复前」基线**：五个 Q06 变体「修复前 `ok=true`」引用的是 GPT 冻结证据
  `fixed-context-results.json`（本轮核对 SHA-256 `624ed86e…b372` 未变）；本轮只做修复后实测。
- **未做整体伪造防御**：只闭合已保存数据之间的具体矛盾（五类单字段改写及其同源扩展），
  不承诺「与已提交事件完全一致的整体快照伪造」也一定被拒——那属 F4-B 完整记录／回放范围。
- **未用日志事件做资格交叉校验**：`chain_qualification_evaluated` 事件不含帧 ID，按席位／来源
  匹配存在歧义；本轮改用同一帧已保存的固定上下文判定，避免误拒。该限制在 F4-B 记录设计时处理。
- **未治理资源残留**：F4-L01／GAP-F4A-006 仍开放，只报告现象与计数。
- GAP-F4A-002（传导子伤害被完全防止在正式牌集端到端不可达）仍开放；本轮未改 `cause`。
- GAP-F4A-001／003／004／007、N-2、N-6 状态不变，不在本轮范围。
- **未自行宣布 F4-A 最终验收，未放行 F4-B／C／F5／F6。**

## 10. Gemini 增量补验要求（建议编号 F-CODE-004-CHAIN-SUPP **v1.1**）

1. 核对第 3 节 2 个改动文件的完整 SHA-256、字节数与冻结指纹值；独立重算 120 个工程文件，
   确认 **118 不变／2 变化／0 缺失**，并确认他方（GPT／Gemini）证据与探针 7/7、A/B/P 与牌表
   未被改动；DeepSeek 自身交付材料按本轮交接要求更新，不属于工程源码变更。
2. 独立复跑 F4-A 入口、F3 回归、结构与 API 检查，核对真实统计、退出码、stdout／stderr 与资源残留；
   不要把 `.tools/` 诊断计为正式套件断言，也不把退出码 0 表述为「无任何告警」。
3. **逐项判定** Q06-A、Q06-B、Q06-C、Q06-D、Q06-E：确认五种单字段改写均为 `ok=false`、
   `session=null`、原因可定位、原会话完整指纹不变、原待答请求可继续；确认不是被旧的
   「类型／枚举非法」分支误拦（改后值本身合法：雷属火／雷、false 属布尔、实体 ID 存在、席位存在）。
4. **确认未误拒**：真实资格 false（普通伤害）、完全防止路径、初始者已死亡、来源已阵亡、
   合法无实体牌引用 `-1`、以及子目标经藤甲／白银狮子修正后的实际伤害。
5. 核对正向强度：有效初始／子救援对照必须在**新对象中完整续跑**（不是只推进到下一个请求），
   并与不中断对照的权威状态与事件序列一致；确认 T50、T56、T58-A／B、原 Q04／Q05 反例、
   T46～T57、Q03 与导出 `local` 深拷贝断言均未被删除或弱化。
6. 原 N-2／N-6／GAP-F4A-002／F4-L01 分开记录；全量通过结论**限于实际检查范围**，
   不扩大为「所有可能快照已获保证」。
7. 本批增量补验无未决项后，由 GPT 核对并提交需求方最终验收；两方均不自行宣布 F4-A 最终接受
   或放行后续批次。

## 11. 证据文件清单与完整 SHA-256（`.tools/deepseek-f4a-q06-fix/`）

| 文件 | 字节 | SHA-256 | 身份 |
|---|---|---|---|
| `execution-results.json` | 9687 | `f5fe47c139fbaa4b1f0032ff8404da7de67c4ee6b2533816e5bf12b380c9dd34` | 命令／退出码／摘要／诊断／资源残留汇总 |
| `final-f4a-evidence.md` | 27477 | `9b7df210709bc2d7d3266aa98bff6b487d2d362ec321593ad29b7c08c716654f` | 引擎生成 F4-A 逐用例证据（25／233／3568） |
| `final-f3-evidence.md` | 20335 | `a775bcd6ba9a3764a9c1b580d91d2a7bca4c54ee081d91e88fafe5aa90c9ffae` | 引擎生成 F3 回归证据（18／177／2186；与上一轮逐字节一致） |
| `final-f4a-stdout.txt`／`final-f4a-stderr.txt` | 807／2482 | `a0056d9de2bdfd855620a23591b409eb4d748fa18f40b11d64d0c452289b1df3`／`cddd7ff0d3aa3b6d1af491a9ac8e440ae2eb65cf5e546f1e08000d83adc65c12` | F4-A 分离输出（stderr 含 Godot 诊断与 PowerShell 装饰） |
| `final-f3-stdout.txt`／`final-f3-stderr.txt` | 690／2482 | `9f8583df0b87c7e47b177ac4e569f1d5aad44112d1fe7041dc863fd9b9274e23`／`b1979b1bc7f6bf8cc74776c910ce65f2965483ddf9c027f6cd26cc6ce9385695` | F3 分离输出 |
| `lint-stdout.txt`／`lint-stderr.txt` | 39／0 | `e8934bccd23e91d740139d6a4db9e524efc15833c3114beda01e18aa5fbed37f`／`e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` | 结构检查输出（stderr 空） |
| `api-stdout.txt`／`api-stderr.txt` | 40／0 | `5ca8ff7317bc447492ff1822e52d531a06b6dd9af3500bbfef5fdcb151955895`／`e3b0c442…b855` | API 检查输出（stderr 空） |
| `probe_q06_fixed_context_derived.gd` | 4569 | `9aa312bea5f0c226d3055a67b6997ebec4c7dc17ad2d57bc2e30d2b042659ded` | GPT 入口逐行派生副本（仅输出路径不同） |
| `q06-fixed-context-derived.json` | 17865 | `522e46d5da015ad38142ba74ee5c41dab2d9b2fec61215b54b0622a8592ccec2` | 派生运行结果（5 反例 `ok=false`／2 对照 `ok=true`／`original_unchanged=true`） |
| `q06-probe-stdout.txt`／`q06-probe-stderr.txt` | 11820／2480 | `25342558b47e0ce9a68300f1f57068d2e5c6dd0a2830fbc0bae4b9a3741ef027`／`8e8bd127c3139bc61382704257508e86714f7a3241ecb0f4475d33d2a257d6ad` | 派生运行分离输出（逐变体 `FIXED_CONTEXT_PROBE` 原文） |
| `verify_q06_fingerprint.py` | 5169 | `949ef4ba41e09f0548f4008acc608efd4978320ea10897f29ae21a4bd4a27dae` | 冻结指纹逐项核对脚本 |
| `round-changes.json` | 3009 | `0fe14c06da544b2085ed754bb36412fd93fcaf5aef8709d40938f21a0d2dcfe5` | 核对结果（118／2／0；他方证据与探针 7/7 不变；DeepSeek 交付材料 4 项更新） |
| `fingerprint-stdout.txt`／`fingerprint-stderr.txt` | 833／0 | `ba349f40cb73c6f66ee5279015664703678a368f28fe6842001653cbd261da9a`／`e3b0c442…b855` | 核对输出 |
| `run_q06_evidence.ps1` | 4813 | `539fe80367d5ab527bafe7ed375c54fae967830f03a81d1acb7c825908096f00` | 证据运行器（本机执行策略禁止直接运行 `.ps1`，按同内容内联执行并如实登记） |

> 哈希口径：引擎生成的 `final-*-evidence.md`、探针结果 JSON 与 Python 检查输出在独立复跑中
> **逐字节一致**；`*-stderr.txt` 与 `execution-results.json` 含 PowerShell 自身错误记录装饰，
> 哈希随调用方式变化，按本次运行时间点登记，核对以内容与退出码为准。

## 12. 交付材料与后续

| 材料 | 路径 |
|---|---|
| **本材料（本轮补修汇总与 Gemini 增量补验依据）** | `archive/阶段实施与测试证据/F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md` |
| 交付报告（新增第 11 节本轮同步块） | `archive/阶段实施与测试证据/F4-A_交付报告_v1.0.md` |
| 实施记录（新增第 10 节本轮追加） | `archive/阶段实施与测试证据/F4-A_实施记录.md` |
| 证据_测试结果（新增第 5 节本轮证据） | `archive/阶段实施与测试证据/F4-A_证据_测试结果.md` |
| 规格缺口清单（新增第 6 节本轮记录） | `archive/阶段实施与测试证据/F4-A_规格缺口清单.md` |
| CHAIN-FIX-001 上一轮材料（历史身份，原样保留） | `archive/阶段实施与测试证据/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md` |
| P-009 原实施材料（历史身份，原样保留） | `archive/阶段实施与测试证据/F4-A_铁索传导定向实施与复验材料_v1.0.md` |

下一步：DeepSeek 提交本材料与更新的四件交付 → Gemini 按第 10 节出
**F-CODE-004-CHAIN-SUPP v1.1** 增量补验报告（不覆盖其既有报告）→ GPT 核对门禁与交接 →
需求方最终验收。**当前 F4-A 未接受，后续批次未放行。**
