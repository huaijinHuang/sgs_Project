# F4-A「规则补丁与统一交互」交付报告 v1.0

> ## 固定上下文一致性补修轮同步（现行版本，2026-10-02）
>
> 下方各历史同步块（CHAIN-FIX-001 轮、P-009 轮、v1.0 正文）**原样保留、未改写**；其「现行版本」
> 措辞由本块覆盖。本轮依据 [HANDOVER-F4-A-CHAIN-FIX-001 v1.1](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.1.md)
> 补修 **AUD-F4A-Q06**（固定上下文只校验类型／枚举、未与已保存捕获事实一致）：Q06 属
> **既有技术契约**（B v1.3.3 15.3），不需重新裁决游戏规则，不改传导 `cause`、武器／防具适用范围、牌表或输入协议。
> 上一轮 Q04-A／B／C、Q05、T58-A／B、T47-B 加强、导出 `local` 深拷贝与所有既有通过条件**全部保留**。
> 逐项见文末第 11 节与
> [F4-A 铁索传导固定上下文一致性补修汇总 v1.0](F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md)。
>
> | 项 | 本轮实际采用 |
> |---|---|
> | 工程版本声明 | **A v1.10 / B v1.3.3 / G v1.16 / P-009 v1.0**（唯一声明点 `src/version_declaration.gd` 逐字节未改；G v1.18 为协调记录，不入工程常量） |
> | 协议／内容／schema | `f4a-proto-1`、`content-f3-1`、`f4a-rule-snapshot-1`、`FRAME_SCHEMA_VERSION=1`、`chain_scheduler_version=1` **全部未变** |
> | 改动范围 | 1 个源码 + 1 个正式测试；冻结指纹 120 文件中 **118 逐字节不变、2 变化、0 缺失**；他方（GPT／Gemini）证据与探针 **7/7 未改**，DeepSeek 自身交付材料按本轮要求更新 |
> | F4-A 实测 | 25 套件 / **233 用例 / 3568 断言** / 失败 0 / 运行期错误 0 / 脚本错误 0 / 退出码 0（ObjectDB／资源 82200／41） |
> | F3 回归实测 | 18 套件 / 177 用例 / **2186 断言** / 失败 0 / 退出码 0（38663／40） |
> | 结构／API 检查 | `FILES=110 LINES=34534 PROBLEMS=0`；`FILES=110 PRELOADS=352 PROBLEMS=0` |
> | 复现 | GPT 入口派生运行：Q06-A～E 五反例全部 `ok=false`（原因可定位）、两个有效对照仍 `ok=true` 且完整续跑 |
> | 结论边界 | 不自行宣布 F4-A 最终验收、不放行 F4-B／C／F5／F6；交 Gemini 增量补验（建议编号 F-CODE-004-CHAIN-SUPP v1.1） |

> ## 快照校验定向修复轮同步（现行版本，2026-10-01）
>
> 本报告历史正文与下方 P-009 轮同步块**原样保留、未改写**。本轮为
> **HANDOVER-F4-A-CHAIN-FIX-001 v1.0** 定向修复（AUD-F4A-Q04-A／B／C、AUD-F4A-Q05）：
> 只补齐 B v1.3.3 15.3 **既有已审契约**的实现／测试缺口，不需重新裁决游戏规则，
> 不改传导 `cause`、武器／防具适用范围、牌表或输入协议。逐项见文末第 10 节与
> [F4-A 铁索传导快照校验定向修复与补验材料 v1.0](F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md)
> （SHA-256 `4f5a8a44a1982f22b144b41d8a3943b4719d0de489b131c1e92d7c7e67d5d368`）。
>
> | 项 | 本轮实际采用 |
> |---|---|
> | 工程版本声明 | **A v1.10 / B v1.3.3 / G v1.16 / P-009 v1.0**（唯一声明点 `src/version_declaration.gd` 逐字节未改；G v1.17 为协调记录，不入工程常量） |
> | 协议／内容／schema | `f4a-proto-1`、`content-f3-1`、`f4a-rule-snapshot-1`、`FRAME_SCHEMA_VERSION=1`、`chain_scheduler_version=1` **全部未变** |
> | 改动范围 | 3 个源码 + 1 个正式测试；冻结指纹 120 文件中 **116 逐字节不变、4 变化、0 缺失** |
> | F4-A 实测 | 25 套件 / **232 用例 / 3425 断言** / 失败 0 / 运行期错误 0 / 脚本错误 0 / 退出码 0 |
> | F3 回归实测 | 18 套件 / 177 用例 / **2186 断言** / 失败 0 / 退出码 0 |
> | 结构／API 检查 | `FILES=110 LINES=34143 PROBLEMS=0`；`FILES=110 PRELOADS=352 PROBLEMS=0` |
> | 结论边界 | 不自行宣布 F4-A 最终验收、不放行 F4-B／C／F5／F6；交 Gemini 定向补验（建议编号 F-CODE-004-CHAIN-SUPP v1.0） |

> ## P-009 定向实施轮同步（历史轮次，2026-10-01）
>
> 本报告 v1.0 正文为**上一轮历史身份**（HANDOVER-F4-A-001 + HANDOVER-F4-A-FIX-001；
> 工程声明 A v1.9／B v1.3.2／G v1.12／P-008 v1.0，统计 25／222／2906 与 18／177／2184），
> **原样保留、未改写**。本轮（**HANDOVER-F4-A-CHAIN-IMPL-001 v1.0**）的完整交付材料见新增文件
> [F4-A 铁索传导定向实施与复验材料 v1.0](F4-A_铁索传导定向实施与复验材料_v1.0.md)。
>
> | 项 | 本轮（P-009）实际采用 |
> |---|---|
> | 工程版本声明 | **A v1.10 / B v1.3.3 / G v1.16**（唯一声明点 `src/version_declaration.gd`） |
> | 补丁与审计 | **P-009 v1.0**（继承 P-008 v1.0 未改条文）；架构审计纳入 **F-ARCH-003 v1.0（PASS，CHAIN-ARCH-01～07）** |
> | 协议／内容版本 | `f4a-proto-1`（输入协议未变）、`content-f3-1`（牌表未变）**均未递增** |
> | 快照兼容决策 | schema 仍为 `f4a-rule-snapshot-1`；`versions` 新增 `chain_scheduler_version`；旧版本／不兼容状态原子拒绝（`UNSUPPORTED_SNAPSHOT`） |
> | F4-A 实测 | 25 套件 / **230 用例 / 3203 断言** / 失败 0 / 运行期错误 0 / 引擎退出码 0 |
> | F3 回归实测 | 18 套件 / 177 用例 / **2186 断言** / 失败 0 / 引擎退出码 0 |
> | 结构／API 检查 | `lint_gdscript_structure.py` `FILES=110 LINES=33462 PROBLEMS=0`；`check_gdscript_api.py` `FILES=110 PRELOADS=352 PROBLEMS=0` |
> | 结论边界 | 不自行宣布 F4-A 最终验收、不宣布架构新增 PASS、不放行 F4-B／C／F5／F6；交 Gemini 定向代码与测试复验 |
>
> 上一轮的历史统计与证据（222／2906、177／2184、136项历史缺口登记）
> 保留在 [F4-A 证据_测试结果](F4-A_证据_测试结果.md) 第 1～3 节、
> [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md) 与
> [F4-A 实施记录](F4-A_实施记录.md) 中，**不作为本轮结果**。

| 项 | 内容 |
|---|---|
| 交付物 | E（工程实施与实测证据），批次 **F4-A** |
| 版本与日期 | v1.0，2026-10-01，America/New_York |
| 交接依据 | [F4 实施交接单 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_阶段交接单_F4完整交互与表现层_v1.0.md)（HANDOVER-F4-A-001） |
| 规则依据 | [A v1.9](../../docs/rules/history/三国杀游戏创新与复刻_规则与需求设定集_v1.9.md)／[P-008 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F3后续规格补丁_P-008_v1.0.md) |
| 架构依据 | [B v1.3.2](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_技术架构设计_B_v1.3.2.md) 第 15／16 章；[G v1.12](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.12.md)（发布时为 G v1.11，定向修复轮同步）；[F-ARCH-002-SUPP v1.1](../独立审计与策略返修/三国杀游戏创新与复刻_F4架构定向复核补充报告_F-ARCH-002_v1.1.md) |
| 工程声明 | A v1.9／B v1.3.2／**G v1.12**（定向修复轮采用本轮协调决定后同步；修复前为 G v1.11）／P-008 v1.0；当前批次 F4-A；协议版本 `f4a-proto-1`；CONTENT_VERSION `content-f3-1` |
| 工作区身份 | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的**未提交工作区**（F3 已验收增量 + F4-A 增量），未创建新提交 |
| 本轮修订 | v1.0 + **HANDOVER-F4-A-FIX-001 定向修复同步**（2026-10-01）：AUD-F4A-Q01 修复、Q02 分支补证、Q03 调度与记录说明；修复前统计（F4-A 25／213／2695、F3 18／177／2181）作为历史保留。逐项材料见 [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md) |
| 结论边界 | 本报告只声明 F4-A 范围内已实施与实测；**不自行宣布验收**，不表示 F4-B／C／F5／F6 已放行 |

## 1. 实施范围与验收映射

| 工作项 | 已实施行为 | 新增用例 | 承载位置 |
|---|---|---|---|
| 无牌判定 | 主牌堆空先重洗；仍空 → `status=NO_RESULT`／`reason=DECK_EXHAUSTED`，无虚假判定牌、无判定时机、无移牌；延时牌弃置一次；闪电不传递；八卦阵不获虚拟闪并继续正常闪响应 | T43（A/B/C）、T44（A/B） | `src/rules/settlement/judgment_frame.gd`、`src/rules/effects/handlers/delayed_tricks.gd`、`src/rules/settlement/slash_frame.gd` |
| 方天画戟 | 移牌前捕获最后手牌；普通／火／雷杀统一；使用者主动声明 1～3 个目标；取消内核自动补齐；数量／范围／存活／非本人／去重校验在生成、预览与提交共用；**本轮修复**：本次适用的杀多目标序列按既定逆时针座次规范化（原始点击顺序不改规则），预览／提交／结算／记录同序列，且不全局重排其它牌的目标 | T45（0、A～G）、F4-I02 | `src/rules/actions/action_validator.gd`、`src/rules/state/session_kernel.gd`、`src/rules/settlement/card_use_frame.gd` |
| 铁索传导 | 基数固定为初始触发者实际受到的属性伤害；各目标独立修正、不回写基数；不二次传导；完全防止不重置且不阻断后续；传导子帧重查可适用状态；终局立即收尾；**本轮补证**：T46 按真实结算顺序断言、T47 初始改为真实属性伤害（含未防止对照）、中间完全防止契约验证（测试置景）、终局时仍有待处理目标，并直接断言 `chain_target_no_longer_chained` | T46、T47（A、A'、B、B2、B3、C、D）、Q03 | `src/rules/settlement/damage_frame.gd`、`src/rules/state/session_kernel.gd`、`tests/fixtures/f4a_chain_stage.gd` |
| 雌雄双股剑 | 先问使用者发动／不发动；发动后问目标；`can_pass=false`；无手牌仅摸牌选项；有牌可弃恰一张或令来源摸牌；拒绝伪造 pass／空选项／空弃；先技能后闪，未答复等待 | T48（A～E）、F4-I03 | `src/rules/settlement/slash_frame.gd` |
| 五谷丰登 | 会话内唯一专属池 + 实体 `transient_pool_id` 原子一致；逐目标先无懈再由当前目标经标准 `CHOOSE_CARDS` 选牌（允许非最小 ID）；拒绝外来／重复／已取得牌；抵消或空池不询问；取牌、清池与终局收尾不重复移动 | T49（A～C）、T50（A～C）、F4-I01 | `src/rules/effects/handlers/instant_tricks.gd`、`src/rules/settlement/trick_frame.gd`、`src/rules/state/transient_pool.gd`、`src/rules/zones/*`、`src/rules/state/state_store.gd` |
| 统一输入 | 请求／答复携带会话 ID、协议版本、请求 ID／序号、依赖令牌与依据修订；固定校验次序；payload 白名单与组合复核；成功输入序号只由权威端分配；`preview_decision` 与提交复用同一无副作用核心 | F4-I04（A～F）、F4-I05 | `src/rules/settlement/choice_request.gd`、`src/rules/settlement/decision_result.gd`、`src/rules/state/session_kernel.gd` |
| DEF-04 / T50 保存恢复 | 独立 `FrameKind.EFFECT_CHOICE`（追加值 12，既有枚举不重排）、稳定 token、`EFFECT_CHOICE.v1` schema；最小规则状态导出、独立重建与双向校验；未知类型／schema／池冲突拒绝；恢复失败不返回半载入对象 | `test_f4a_frame_codec`（DEF-04 A～E）、T50-B／T50-C | `src/data/f2_enums.gd`、`src/rules/settlement/effect_choice_frame.gd`、`src/rules/settlement/frame_codec_registry.gd`、`src/rules/state/session_snapshot.gd`、`src/rules/state/game_session.gd` |

无 UI 场景一律由测试脚本通过标准输入（`submit_decision`）驱动：不让牌效脚本代替玩家选择，不提前实现策略 AI。

## 2. 实测结果（真实运行）

| 入口 | 命令 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | 脚本错误 | 退出码 |
|---|---|---|---|---|---|---|---|---|
| F4-A 全量（F1+F2+F3 回归 + F4-A 新增）**（定向修复后）** | `godot --headless --path <项目根> --script res://tools/headless/run_f4a_tests.gd` | 25 | **222** | **2906** | 0 | 0 | 0 | 0 |
| F3 回归入口（含 F1／F2）**（定向修复后）** | `godot --headless --path <项目根> --script res://tools/headless/run_f3_tests.gd` | 18 | 177 | **2184** | 0 | 0 | 0 | 0 |
| F4-A 全量（修复前，历史） | 同上 | 25 | 213 | 2695 | 0 | 0 | 0 | 0 |
| F3 回归（修复前，历史） | 同上 | 18 | 177 | 2181 | 0 | 0 | 0 | 0 |

- 上表数字由 `tools/checks/run_headless_check.ps1` 包装实测：同时扫描 **stdout＋stderr** 的 `SCRIPT ERROR`／`Parse Error`／`Compile Error`，不只看「全部通过」或退出码。
- **定向修复轮统计变更解释**：F4-A 新增 9 个用例（T45-0／E／F／G、T47-A'／B2／B3／D、Q03，共 172 条断言），并对既有用例补强（T45-A +6、T45-B +4、T45-D +2、T46 +5、T47-A 改写 +17、T47-B +2；F3 方天 2 个用例 +3），合计 +211（2695→2906）；F3 入口为 2181→2184（+3）。未删测、未跳测、未使用恒真断言。修复前数字仅作历史对照。
- 分批回归明细（同一次 F3 回归入口运行，按套件归属汇总）：**F1 8 套件／57 用例／356 断言**、**F2 5 套件／53 用例／602 断言**、**F3 5 套件／67 用例／1226 断言**，合计 18／177／2184，全部通过。F1 数字与 F1 交付基线完全一致，未发生回退。
- 实施前基线（同命令、改动前工作区）：F3 入口 18 套件／177 用例／2163 断言，失败 0，脚本错误 0，退出码 0。F3 断言数由 2163 → 2181 的变化全部来自第 3 节列出的「阶段例外升级」用例改写，不是新行为证据；2181 → 2184 为定向修复轮补的座次序列断言。
- F3 历史 177／2163 **不作为 F4-A 新行为证据**：T43～T50／F4-I01～I05 的证据是 F4-A 新增的 7 个套件（定向修复后 45 用例）。
- 证据文件：[F4-A 证据_测试结果](F4-A_证据_测试结果.md)；定向修复轮原始引擎输出见 `.tools/dsh-f4a-fix/final-f4a-log.txt`、`final-f3-log.txt`、`final-f4a-evidence.md`、`final-f3-evidence.md`；修复前历史输出见 `.tools/f4a/final-f4a-log.txt`、`final-f3-regression-log.txt`（未覆盖）。

## 3. 检查 ID → 用例 → 命令／证据 → 实际结果

命令统一为 `godot --headless --path <项目根> --script res://tools/headless/run_f4a_tests.gd`（证据见 `archive/阶段实施与测试证据/F4-A_证据_测试结果.md`）。

| 检查 ID | 用例 | 证据路径 | 实际结果 |
|---|---|---|---|
| T43 | `test_f4a_judgment_no_result / T43-A 乐不思蜀无结果`、`T43-B 兵粮寸断无结果`、`T43-C 闪电无结果不传递` | 同上 | 通过：各恰 1 次 `judgment_no_result`（status=NO_RESULT、reason=DECK_EXHAUSTED、含发起帧、无虚构 card_id）；0 次 `judgment_revealed`／`judgment_effective`；延时牌按 `delayed_trick_no_result` 恰弃置 1 次；0 次阶段跳过；闪电不传递、0 伤害 |
| T44 | `T44-A 八卦阵无结果不获虚拟闪`、`T44-B 主牌空弃牌非空先重洗` | 同上 | 通过：无结果时不产生虚拟闪与 `SLASH_DODGED`，继续正常 `slash_target_response`；对照场景重洗后正常翻牌且 `judged_suit` 等于实际翻出牌 |
| T45 | `T45-0 座次契约`、`T45-A 声明 1／2／3 目标`、`T45-B 自身／重复／死亡／第四目标拒绝`、`T45-C 范围外与非最后手牌多目标拒绝`、`T45-D 预览与提交同源`、`T45-E 非席位 1／跨环／不同点击排列座次规范化`、`T45-F 普通／火／雷杀一致`、`T45-G 顺序影响后续结算` | 同上 | 通过：声明（`CARD_USED`／移牌前捕获／`SLASH_STARTED`）、预览回显、实际伤害顺序四处一致，且按既定逆时针座次规范化（席位 3 提交 `[1,2]`→`[2,1]`；席位 4 跨环 `[5,1]`→`[1,5]`）；目标集合与提交一致、0 次自动补齐、移牌前捕获 1 次；非法集合全部拒绝且状态指纹（修订、输入游标、日志长度、全部区域、RNG、待答请求）逐项不变；终局先结算时后续目标不受伤（对照场景受伤）。修复前该序列为席位升序（AUD-F4A-Q01） |
| F4-I02 | 同 T45-0～G | 同上 | 通过：生成／预览／提交共用同一目标数量、范围、存活、非本人与去重校验，且预览与最终提交使用同一规范化序列 |
| T46 | `test_f4a_chain_conduction / T46 先中间减伤、后续仍按固定基数` | 同上 | 通过（按**真实结算顺序**）：初始实际 2；先结算的白银狮子目标受 1、后结算的藤甲目标受 3（= 固定基数 2 + 1）；事件顺序 `[2,5,3]`、数值 `[2,1,3]`；`chain_base_amount=2`；仅 1 次 `chain_conduction`；3 次伤害；全部重置、不二次传导 |
| T47 | `T47-A 真实属性伤害完全防止（含未防止对照）`、`T47-A' 普通伤害不传导`、`T47-B 中间局部修正不阻断`、`T47-B2 中间完全防止契约验证`、`T47-B3 目标已不横置`、`T47-C 传导中终局`、`T47-D 终局时仍有待处理目标` | 同上 | 通过：真实火焰杀被寒冰剑完全防止时 0 扣血／0 传导／0 重置且保持横置，未防止对照正常传导 `[2,4]`；局部修正下后续仍承受固定基数；中间完全防止（测试置景／依赖替身）下仍横置、0 扣血／0 受到伤害后／0 重置且后续按固定基数 2 结算（**非正式牌集端到端**，见材料 3.3）；`chain_target_no_longer_chained` 命中一次且不阻断后续；终局（含仍有待处理目标 `[3,5]` 时）`termination_state=FINISHED`、帧栈清空、`GAME_FINISHED` 1 次、未结算者不受伤不重置、终局后 0 伤害 0 请求 |
| Q03（说明） | `test_f4a_chain_conduction / Q03 pending／压栈顺序／实际 LIFO 与 chain_processed 含义` | 同上 | 通过：`chain_pending`／`chain_processed` 均为 `[4,5]`（计划集合，压栈前预填）、帧栈自底向上 `[4,5]`、实际 `DAMAGE_APPLIED=[2,5,4]`；`chain_processed` 不等于执行顺序；未重排事件、未改变调度；规范歧义登记 GAP-F4A-007 |
| T48 | `test_f4a_dual_sword / T48-A～E` | 同上 | 通过：不发动时 0 次目标询问；目标请求 `can_pass=false`、选项集合正确；伪造 pass／空选项／错误席位／空弃／候选外／超量全部拒绝且零副作用；弃牌恰一张；技能先于闪 |
| F4-I03 | 同 T48-A～E | 同上 | 通过：两级询问、显式摸牌编码、无手牌仅摸牌、先技能后闪 |
| T49 | `test_f4a_harvest_pool / T49-A 池身份与非最小 ID`、`T49-B 外来／已取牌拒绝`、`T49-C 清理恰一次` | 同上 | 通过：`pool_id>0`、初始成员 5 且逐张标签一致；候选等于池剩余；选择非最小 ID 被执行并记录；外来处理区牌与已取得牌被拒绝且零副作用；收尾后剩余为空、池关闭、标签全清、池一致性 0 问题、重复清池不重复移动 |
| T50 | `T50-A 抵消目标不问选牌`、`T50-B 等待选牌时保存恢复`、`T50-C 冲突快照拒绝` | 同上 | 通过：被抵消目标不收到选牌请求且其亮出牌恰 1 张进入弃牌堆；保存后在新规则对象中恢复，请求 ID／序号／席位／令牌／候选／数量约束／池剩余／修订与计数器与对照一致，后续 5 次选牌轨迹与清理结果逐项一致；6 类篡改快照（缺标签／错标签／重复成员／区域冲突／未知帧类型／schema 冲突／协议版本）全部拒绝且不返回半载入对象 |
| F4-I01 | 同 T49／T50 | 同上 | 通过：专属池、逐目标无懈、非最小 ID、空池、外来与重复拒绝 |
| F4-I04 | `test_f4a_input_protocol / F4-I04-A～F` | 同上 | 通过：请求携带会话／协议／白名单且投影不含内部令牌；跨会话、协议不匹配、未来修订、修订字段冲突、白名单外字段、客户端指定 `input_seq`、旧请求 ID、错误席位、重复提交、依赖已变全部拒绝且零副作用；成功提交输入序号由权威端 +1 |
| F4-I05 | `F4-I05 请求种类与白名单完整性` + T45-D／T48 实际请求 | 同上 | 通过：6 个 `ChoiceKind` 均有显式 payload 白名单；出牌／选牌／选项／技能确认／判定选择在真实场景中按白名单接受或拒绝 |
| F4-R01（F4-A 部分） | `test_f4a_frame_codec / DEF-04-A～E` + T50-B／C | 同上 | 通过：EFFECT_CHOICE=12、token 与 `EFFECT_CHOICE.v1`；帧往返字段一致；未知类型／schema／版本与含活对象状态的帧拒绝 |
| DEF-04 | `DEF-04-A～E` | 同上 | 通过：独立枚举、稳定 token／schema、清除 PHASE 借用、既有序号未重排、全部帧类型均有 schema 与重建脚本 |

## 4. 完整改动清单（未提交工作区）

### 4.1 F4-A 新增文件

| 文件 | 用途 |
|---|---|
| `src/rules/state/transient_pool.gd` | 专属亮出池对象（pool_id、所属帧／作用域、初始／剩余成员、关闭标记） |
| `src/rules/settlement/frame_codec_registry.gd` | 帧类型 → 脚本表、schema 校验、帧导出／重建／重链接、活对象状态拒绝 |
| `src/rules/state/session_snapshot.gd` | 最小规则状态导出、独立重建与双向校验（版本、内容指纹、一牌一区、引用、帧树、池一致性、RNG） |
| `tests/fixtures/f4a_fixture.gd` | F4-A 夹具：空两堆、批量移区、标准输入驱动、快照转发、状态指纹 |
| `tests/fixtures/f4a_chain_stage.gd`（定向修复轮新增） | 传导调度／完全防止的测试专用置景与依赖替身（真实子帧压栈时刻捕获、中间完全防止契约置景）；只用于 `tests/`，不进入 `src/` |
| `tests/unit/test_f4a_judgment_no_result.gd` | T43／T44（5 用例） |
| `tests/unit/test_f4a_halberd_targets.gd` | T45／F4-I02（定向修复后 8 用例：T45-0／A～G） |
| `tests/unit/test_f4a_chain_conduction.gd` | T46／T47／Q03（定向修复后 9 用例） |
| `tests/unit/test_f4a_dual_sword.gd` | T48／F4-I03（5 用例） |
| `tests/unit/test_f4a_harvest_pool.gd` | T49／T50／F4-I01（6 用例） |
| `tests/unit/test_f4a_input_protocol.gd` | F4-I04／F4-I05（7 用例） |
| `tests/unit/test_f4a_frame_codec.gd` | DEF-04／F4-R01 部分（5 用例） |
| `tools/headless/run_f4a_tests.gd` | F4-A 无界面入口（F1／F2／F3 全量回归 + F4-A 套件，自动写证据） |

### 4.2 F4-A 修改文件（本批实际改动点）

| 文件 | 改动 |
|---|---|
| `src/data/f2_enums.gd` | 追加 `FrameKind.EFFECT_CHOICE`（=12）与 token；`FRAME_KINDS_BY_TOKEN`／`FRAME_SCHEMAS`／`FRAME_SCHEMA_VERSION`；`frame_schema_of`／`is_known_frame_type`／`frame_kind_from_token` |
| `src/data/card_instance.gd` | 新增运行期元数据 `transient_pool_id`（并入 `to_dict`） |
| `src/rules/state/game_state.gd` | 新增 `protocol_version`、`transient_pools`、`next_pool_id` 与 `transient_pool()` |
| `src/rules/state/state_store.gd` | 移牌提交内原子应用池操作（create／take／clear）与池自洽性校验 |
| `src/rules/zones/zone_move_request.gd` / `zone_move_plan.gd` / `zone_service.gd` | 池操作字段与三重一致性校验（成员／区域／标签） |
| `src/rules/state/session_kernel.gd` | 池 API（`reveal_into_pool`／`pool_member_problem`／`pool_choice_candidates`／`take_pool_card`／`finalize_transient_pool`／`finalize_pools_of_frame`／`collect_pool_consistency_problems`）替代扫描式 `harvest_pool`；统一输入信封校验与 payload 白名单；`preview_decision`；目标去重校验；方天画戟声明上限放宽；链式传导基数与上下文；**定向修复轮**：新增 `_apply_canonical_slash_target_order`（:1781）／`_order_targets_counter_clockwise`（:1802）并在提交（:1616）／预览（:1691）调用，杀多目标按逆时针座次规范化 |
| `src/rules/state/game_session.gd` | 新增 `preview_decision`、`export_rule_snapshot`、`restore_rule_snapshot` |
| `src/rules/settlement/judgment_frame.gd` | 两堆皆空 → `NO_RESULT`／`DECK_EXHAUSTED` 结果与诊断（替代 SPEC_GAP） |
| `src/rules/settlement/delayed_trick_frame.gd`（F3 新增文件） | 无结果时延时牌弃置一次（沿用 `_step_finish`） |
| `src/rules/effects/handlers/delayed_tricks.gd` | 三种延时锦囊消费无结果：不跳阶段、不造成伤害、不传递，只弃置本张 |
| `src/rules/settlement/slash_frame.gd` | 八卦阵无结果不授予虚拟闪并继续闪响应；雌雄双股剑两级询问（使用者 CONFIRM_SKILL → 目标二选一 `can_pass=false`） |
| `src/rules/effects/handlers/instant_tricks.gd` | 五谷丰登改为专属池 + 全局亮出建池；`resolve()` 不再自动取第一张 |
| `src/rules/settlement/trick_frame.gd` | 新增逐目标池选牌步骤（`TARGET_POOL_CHOICE`／`TARGET_POOL_RESOLVE`）与池收尾 |
| `src/rules/settlement/effect_choice_frame.gd` | 改用独立 `EFFECT_CHOICE` 帧类型；`frame_type`／`frame_schema` 与游标状态字段 |
| `src/rules/settlement/card_use_frame.gd` | 移除方天画戟自动补齐，改为移牌前捕获事实；传递全局池 ID；收尾清理专属池 |
| `src/rules/settlement/damage_frame.gd` | 传导基数固定为实际伤害、待处理／已处理集合、传导子帧重查横置状态、寒冰剑完全防止不再启动传导；**定向修复轮**：注释与日志 `note` 诊断文案写明 `chain_pending`／`chain_processed` 的记录语义（未改结算分支／时机／条件／数值，核验方式见定向修复材料 6.2） |
| `src/rules/actions/action_validator.gd` | 取消方天画戟动作候选自动声明 3 目标；新增 `fangtian_target_limit_applies`／`fangtian_declarable_max` |
| `src/rules/settlement/choice_request.gd` / `decision_result.gd` | 协议字段（session／protocol／白名单／依赖摘要）、`PROTOCOL_MISMATCH`／`CROSS_SESSION` 错误码、`based_on_revision` 结果字段 |
| `src/rules/turns/play_frame.gd` | 新增 `frame_type()="PLAY"`（出牌阶段帧的稳定持久化类型） |
| `src/version_declaration.gd` | A v1.9／B v1.3.2／**G v1.12**（定向修复轮同步；修复前为 G v1.11）／P-008 v1.0、批次 F4-A、协议版本；CONTENT_VERSION 保持 `content-f3-1` |
| `tests/fixtures/f3_fixture.gd` | 夹具支持 CONFIRM_SKILL 与 `harvest_plan`；新增 `answer_cixiong_confirm` |
| `tests/unit/test_f3_equipment.gd` | 方天／雌雄用例按 P-008／F4-A 改写（见第 6 节）；**定向修复轮**：2 个方天用例补「序列按座次规范化」断言（保留原集合一致／不补齐断言） |
| `docs/项目入口与版本索引.md` | 新增 F4-A 实施状态节；**定向修复轮**：更新当前状态节（G v1.12、新统计），历史节保留 |
| `tools/headless/run_f4a_tests.gd` | 新增；**定向修复轮**：证据依据字符串同步 G v1.12 |

> 其余 `M`／`??` 条目属于**已验收 F3 增量**（在 `3819788` 之上、本批之前已存在），本批未回退或重写；F4-A 只在其上追加。

## 5. 版本声明与协议／兼容拒绝策略（显式记录）

| 项 | 值 | 说明 |
|---|---|---|
| RULESET_VERSION | `A v1.9` | 实际采用的正式规则（含 CONF-F3-003／004 与 P-008 五项） |
| ARCHITECTURE_VERSION | `B v1.3.2` | 第 15／16 章实施契约与第 18／19 章状态同步 |
| SPEC_GAP_VERSION | `G v1.12` | 当前协调记录。依据分流记录第 4 节第 2 条「若正式采用 G v1.12 的协调决定，再同步工程声明，不因纯文书发布伪改常量」；修复前为 G v1.11，G v1.12 正文中「工程仍声明 G v1.11」指本轮实施之前的状态 |
| SPEC_PATCH_VERSION | `P-008 v1.0` | 五项已确认规则 |
| BATCH | `F4-A 规则补丁与统一交互` | 仅本批；F4-B／C 未放行 |
| PROTOCOL_VERSION | `f4a-proto-1` | 请求与答复同时携带；不一致拒绝 |
| CONTENT_VERSION | `content-f3-1`（未递增） | 牌表与牌名定义未变化；新增的 `transient_pool_id` 是运行期元数据、池表与协议字段，按 B 17 章不虚增内容版本 |
| ARCHITECTURE_AUDIT | `F-ARCH-002-SUPP v1.1（PASS，DEF-01～04 满足）` | 架构规范通过，不等于工程验收 |

**兼容与拒绝策略**（B v1.3.2 16.4）：

1. **会话**：答复携带 `session_id` 时必须等于本会话；不一致返回 `PROTOCOL_MISMATCH`，状态／区域／RNG／日志／修订／输入游标零变化。未携带时按「本地权威默认」处理（无界面 ScriptedController 与既有 F1／F2／F3 用例路径），**跨会话值绝不接受**。
2. **协议版本**：显式携带且不等于 `f4a-proto-1` 一律拒绝；不提供旧协议静默迁移。
3. **依据修订**：`based_on_revision` 与兼容字段 `revision` 同时出现且不一致 → 拒绝（不允许静默取其一）；大于当前修订 → `STALE_REVISION`；较旧修订在同一请求仍有效且依赖未变时**接受**（不因无关状态变化错误作废）。
4. **快照**：`schema` 不为 `f4a-rule-snapshot-1`，或版本组（规则／架构／缺口／内容／批次／协议／帧 schema 版本）任一不匹配 → 拒绝；首版不承诺旧 F3 记录自动升级为 F4 记录。
5. **帧**：未知 `frame_type`、未登记 schema、不支持 `frame_schema_version`、或含无法重建的活对象状态 → 拒绝，不按请求 token 猜测帧类型。
6. **池**：缺标签／错标签／重复成员／成员区域不一致／剩余成员不在初始序列／带标签实体不对应存活池 → 拒绝；禁止扫描 processing 补齐缺失池。
7. 所有拒绝路径不返回半载入对象：恢复在**新对象**中构建，失败时原会话保持不变。

## 6. 相对 F3 已验收行为的规范升级（必须如实标注）

P-008 确认的五项规则**取代**了 F3 阶段验收时接受的部分行为，因此 3 个 F3 用例按新规范改写（其余 F3 用例与断言保持不变）：

| F3 原行为（阶段例外／旧实现） | F4-A 新行为 | 被改写用例 |
|---|---|---|
| 方天画戟由内核自动补齐至多 2 个目标（`fangtianhuaji_extra_targets`） | 使用者主动声明 1～3 个目标，内核不补齐；记录 `fangtianhuaji_last_hand_card_declared` | `test_f3_equipment._test_fangtian_last_hand_card_extra_targets`、`_test_fangtian_slash_class_and_limits` |
| 雌雄双股剑直接询问目标二选一 | 先询问使用者发动／不发动，再询问目标（`can_pass=false`） | `test_f3_equipment._test_cixiongshuangguijian_choice`、`_test_cixiong_no_hand_forgery_path`、`_test_cixiong_discard_normal_path` |
| 五谷丰登按剩余池最小 ID 自动分配（F3 已接受阶段例外） | 当前目标经标准 `CHOOSE_CARDS` 选择，允许非最小 ID | `test_f3_tricks._test_instant_tricks_fire_attack_and_harvest`、`_test_harvest_reveal_and_grant`（由夹具按标准输入驱动） |

改写只把用例改为驱动新协议，**不删除任何原有断言方向**；断言总数由 2163 增至 2181（定向修复轮再为其中 2 个方天用例补「序列按座次规范化」断言 → 2184）。原 F3 证据与 177／2163 历史数字保留，不作为 F4-A 证据。

## 7. 完成状态分类

**已完成（有真实运行证据）**：第 1 节全部工作项与第 3 节全部检查 ID；工程版本声明同步（G v1.12）；4 件交付材料 + 定向修复材料；F1／F2／F3 回归。**定向修复轮**：AUD-F4A-Q01 修复、AUD-F4A-Q02 分支补证、AUD-F4A-Q03 调度与记录说明均已完成并自测（详见 [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md)）。

**未完成（本批范围外，未擅自实施）**：F4-B 完整控制器／ObservationBuilder／EventProjector／RecordWriter／完整 SessionSnapshot 与 FrameCodecRegistry／回放；F4-C 玩家场景、节点绑定、输入状态与动画屏障；F5 五人后八人整局回归；F6 三档 AI；C/D 相关任何排版、美术或场景绑定。

**失败项**：无。F4-A 入口与 F3 回归入口均为 0 失败、0 运行期错误、0 脚本错误、退出码 0（定向修复后统计：F4-A 25／222／2906；F3 18／177／2184）。

**待裁决／待 Gemini 复核**：
1. F4-A 是否满足验收门禁由 Gemini 定向复验与 GPT 核对判定 —— 本报告不自行宣布。
2. `视为杀（丈八蛇矛）+ 方天画戟` 的多目标表达仍未实现（既有视为协议无法表达实际耗用是否为最后手牌），已登记缺口并建议补齐方案（见 [F4-A 规格缺口清单](F4-A_规格缺口清单.md) GAP-F4A-001）。
3. 铁索传导「完全防止」：原始根因是传导子帧 `cause` 固定为 `chain_conduction`，与正式牌集中全部「完全防止」来源的条件不匹配，因此「传导中间目标被完全防止」在正式牌集端到端**仍不可达**；定向修复轮已用**测试专用置景／依赖替身**验证该分支契约（仍横置、0 扣血／0 受到伤害后／0 重置、后续仍按固定基数），并补「初始真实属性伤害完全防止 + 未防止对照」「目标已不横置」「终局时仍有待处理目标」等可达路径（GAP-F4A-002、材料 3.3；**不宣称端到端闭合**）。
4. 无界面阶段按 B 15.4 不设未答复超时；超时策略须另行授权并作为输入记录（GAP-F4A-004）。
5. F4-A 快照覆盖「等待选牌」场景；含活对象处理器（`local["handler"]`）的帧在本批明确拒绝加载而不是伪造状态，完整帧 codec 属 F4-B（GAP-F4A-003）。
6. 传导调度与记录语义（`chain_pending` 升序 vs 实际 LIFO 逆序；`chain_processed` 为压栈前预填的计划集合）在 A 2.11／B 15.3 中未单列，属规范歧义，已登记 GAP-F4A-007 交 GPT 裁决；本轮未自行裁决起点／排序，也未重排事件。

## 8. 资源与环境告警（如实记录，不全部归因于环境）

- 修复前实测结束时引擎报告：`**** ObjectDB instances were leaked at exit` 与 `** resources still in use at exit`。**运行身份分别标注**：DeepSeek 修复前的中间运行记录为 51222／40，GPT 复核的修复前最终运行与保留日志为 **51229／40**（两者属不同运行，不混写为「本次」）；F3 回归入口见其日志，历史 F3 为 38397／39。
- **定向修复轮复测**：F4-A 入口 56180／40、F3 入口 38663／40（F3 数字与 GPT 复跑记录一致）。计数上升的直接来源是本批新增用例各自创建会话与帧对象（每个用例独立开新会话），未被引擎在内核退出前释放；**这不等于**已定位全部泄漏原因，也**不表示**退出码 0 即无退出错误日志。
- 环境侧另有 Godot 启动期 `Failed to read the root certificate store.` 等与规则代码无关的诊断；定向修复轮因本会话文件沙箱（工作区外不可写）另见 `Could not create directory: …/Godot/app_userdata`。包装脚本不将上述计为脚本错误，本报告也不据此宣称「无任何告警」。
- 归因与治理仍按 B 16.9 / F4-L01 交 F4 生命周期批次：需要显式结束与释放路径、重复开局／读档／退出实验与内存趋势，本批不提前完成未放行的 UI 生命周期测试。
- 未创建新提交：工作区身份为未提交状态（F2 HEAD + F3 已验收增量 + F4-A 增量），供 Gemini 按当前文件复核。

## 9. 交付材料与后续

| 材料 | 路径 |
|---|---|
| 交付报告（本文件） | `archive/阶段实施与测试证据/F4-A_交付报告_v1.0.md` |
| 实施记录 | `archive/阶段实施与测试证据/F4-A_实施记录.md` |
| 证据_测试结果 | `archive/阶段实施与测试证据/F4-A_证据_测试结果.md` |
| 规格缺口清单 | `archive/阶段实施与测试证据/F4-A_规格缺口清单.md` |
| 定向修复与复验材料（FIX-001 轮） | `archive/阶段实施与测试证据/F4-A_定向修复与复验材料_v1.0.md` |
| **快照校验定向修复与补验材料（本轮新增，CHAIN-FIX-001）** | `archive/阶段实施与测试证据/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md` |

下一步：DeepSeek 提交上述材料 → Gemini 对 Q01／Q02、Q03 说明与实际受影响代码做**定向复核**并出 F-CODE-004 补充报告 → GPT 核对门禁与交接。**不自行宣布 F4-A 已验收，不放行 F4-B／C。**

## 10. 快照校验定向修复轮汇总（HANDOVER-F4-A-CHAIN-FIX-001）

本轮只修复 **AUD-F4A-Q04-A／B／C** 与 **AUD-F4A-Q05** 四项**既有已审契约的实现／测试缺口**
（B v1.3.3 15.3 最小恢复与兼容；不需要重新裁决游戏规则），详细内容见
[F4-A 铁索传导快照校验定向修复与补验材料 v1.0](F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md)。

| 项 | 修复前实测 | 修复后实测 |
|---|---|---|
| Q04-A 调度游标 0→4（仍在合法范围） | `ok=true`；伤害 `[2,3,5,4]`→`[2,3]`（漏席位 5、4） | **`ok=false`**（游标指向席位 4 ≠ 活动子帧席位 3；真实进度 0 ≠ 游标 4；分派环索引 0 ≠ 4） |
| Q04-B 删除活动子帧 `chain_origin_frame_id` | `ok=true`；`chain_child_completed.applied_amount=-1`、`result_captured=false` | **`ok=false`**（缺少必需归属／上下文字段） |
| Q04-C 子帧 `parent_frame_id` 指向现存但错误的原伤害帧 | `ok=true` | **`ok=false`**（实际父帧 27 ≠ 调度帧 30） |
| Q05 删除初始 DAMAGE 帧 `chain_qualified` | `ok=true`；伤害 `[3,2,5,4]`→`[3]`（传导被取消） | **`ok=false`**（伤害帧已进入传导阶段步骤 7 却缺少已捕获资格） |
| 有效子救援／初始救援对照 | 可恢复 | **仍可恢复**：子救援续跑 `[2,3,5,4]`、初始救援续跑 `[3,2,5,4]`，与不中断对照权威投影一致 |
| 合法资格 false／完全防止／初始者已死亡 | 可恢复 | **仍可恢复**（不被误拒） |

**改动文件与完整 SHA-256**（其余 116 个冻结指纹文件逐字节不变）：

| 文件 | SHA-256（修复后） |
|---|---|
| `src/rules/settlement/chain_conduction_frame.gd` | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` |
| `src/rules/state/session_snapshot.gd` | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` |
| `src/rules/settlement/frame_codec_registry.gd` | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` |
| `tests/unit/test_f4a_chain_conduction.gd` | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` |

**实现中发现并一并修复的真实缺陷（D6）**：`FrameCodecRegistry.serialize()` 原先对帧 `local`
直接写入引用；GDScript 的 `Array(arr)` **不产生副本**（同一底层数组），导致导出的快照与活会话
共享可变数组，恢复对象继续推进时会**反向改写原会话**的调度进度，使「原会话不变」失效。
本轮对 `local` 值做深拷贝（与 `COMMON_FIELDS` 一致），并在 T58-A 中直接断言该解耦；schema 未变。

**正式测试**：新增 T58-A（114 断言）、T58-B（104 断言），加强 T47-B（+4）；
每个非法变体逐项断言 `ok=false`、`session=null`、`problems` 非空、原会话完整指纹不变、
原待答请求 ID／令牌不变，并在独立恢复副本上真实答复同一救援请求证明仍可继续。
T50、T56-A／B／C、T46～T57、Q03 与全部既有断言保留，未删除或弱化。

**实测**：F4-A 25／**232**／**3425**（失败 0、运行期错误 0、脚本错误 0、退出码 0，
ObjectDB／资源残留 74142／41）；F3 回归 18／177／2186（逐项与修复前一致，退出码 0，38663／40）；
结构检查 `FILES=110 LINES=34143 PROBLEMS=0`；API 检查 `FILES=110 PRELOADS=352 PROBLEMS=0`。
修复前 230／3203 与 177／2186 **仅作历史对照**。

**版本与边界**：工程声明未改（A v1.10／B v1.3.3／G v1.16／P-009 v1.0；G v1.17 为协调记录），
协议／内容／schema 版本均未递增；未扩大到 F4-B 完整快照、控制器、磁盘记录、回放或 UI；
未改变传导 `cause`、武器／防具规则或牌表。**不自行宣布 F4-A 最终验收，不放行后续批次。**

## 11. 固定上下文一致性补修轮汇总（HANDOVER-F4-A-CHAIN-FIX-001 v1.1）

本轮继承上一节全部成果（Q04-A／B／C、Q05、T58-A／B、T47-B 加强、导出 `local` 深拷贝 D6、
T50／T56／T46～T57／Q03 与所有既有通过条件**均保留，未删除或弱化**），只补齐
**AUD-F4A-Q06**：固定上下文此前只校验「类型／枚举合法」，未与已保存捕获事实一致。
Q06 属既有技术契约（B v1.3.3 15.3「固定上下文一致」／「保存资格、来源、属性、牌引用、固定基数」），
**不需要再次规则裁决**。详细内容见
[F4-A 铁索传导固定上下文一致性补修汇总 v1.0](F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md)。

| 编号 | 缺陷（修复前被错误接受） | 修复后实测 |
|---|---|---|
| Q06-A 初始固定属性 火→雷（原伤害仍为火） | `ok=true`；最初目标火伤、后续全部变雷伤 | **`ok=false`**：固定属性 ≠ 本帧已提交伤害属性（且调度帧 ≠ 原伤害帧捕获值） |
| Q06-B 已成立资格 true→false（成立上下文仍在） | `ok=true`；伤害 `[3,2,5,4]`→`[3]`，整个传导取消 | **`ok=false`**：false 不得保留资格成立专属上下文；有调度帧则原伤害帧必须为 true |
| Q06-C 固定牌引用 -1→现存实体 ID（原 `card_id` 仍 -1） | `ok=true`；启动事件 `card_id` 漂移 | **`ok=false`**：固定牌引用 ≠ 本帧已提交牌引用（调度帧／原伤害帧互为参照） |
| Q06-D 调度帧属性 火→雷（原伤害／活动子帧仍为火） | `ok=true`；同一批次后续目标改受雷伤 | **`ok=false`**：调度帧属性 ≠ 原伤害帧捕获属性（并核验活动子帧属性） |
| Q06-E 活动子帧实际来源 1→4（记录来源仍为 1） | `ok=true`；保留矛盾状态 | **`ok=false`**：活动子帧实际来源 ≠ 本批来源与自身记录来源 |
| 有效初始／子救援对照 | 可恢复 | **仍可恢复**：在新对象中**完整续跑** `[3,2,5,4]`／`[2,3,5,4]`，与不中断对照权威状态与事件序列一致 |
| 真实资格 false／完全防止／初始者已死亡／无实体牌引用 -1 | 可恢复 | **仍可恢复**（不被误拒）；子目标经藤甲／白银狮子修正后的实际伤害不被强制等于批次基数 |

**改动文件与完整 SHA-256**（冻结指纹 120 文件中 **118 逐字节不变、2 变化、0 缺失**；
他方（GPT／Gemini）证据与探针 **7/7 未改**，DeepSeek 自身交付材料按本轮要求更新）：

| 文件 | SHA-256（本轮修复后） |
|---|---|
| `src/rules/state/session_snapshot.gd` | `d5edcd9418e677f7ce4546d9b8ae68147658f6275882232edfbea047c26fb307` |
| `tests/unit/test_f4a_chain_conduction.gd` | `3bf4a0c3530c5ac067efc978cd10e58e6660539c61d4e37bddc6671d06fc2881` |

（`chain_conduction_frame.gd`、`frame_codec_registry.gd`、`damage_frame.gd`、`session_kernel.gd`、
`version_declaration.gd`、夹具与全部牌表未改。）

**正式测试**：新增 **T58-C（143 断言）**，登记 5 个 Q06 单字段篡改变体与 4 个同源扩展变体，
每个拒绝逐项断言 `ok=false`、`session=null`、原因可定位（断言 `problems` 文本命中具体缺陷片段）、
原会话完整指纹不变、原待答请求仍可继续；并断言有效初始／子救援对照完整续跑且与不中断对照一致。

**实测**：F4-A 25／**233**／**3568**（失败 0、运行期错误 0、脚本错误 0、退出码 0，ObjectDB／资源 82200／41）；
F3 回归 18／177／2186（退出码 0，38663／40）；结构检查 `FILES=110 LINES=34534 PROBLEMS=0`；
API 检查 `FILES=110 PRELOADS=352 PROBLEMS=0`；GPT 复现入口派生运行 5 反例全部 `ok=false`。
历史对照（仅对照）F4-A 232／3425，本轮净增 1 用例／143 断言。

**版本与边界**：工程声明与协议／内容／schema 版本均未递增（G v1.18 保持协调记录）；
未扩大到 F4-B 完整快照、控制器、磁盘记录、回放或 UI；未改传导 `cause`、武器／防具规则或牌表。
**不自行宣布 F4-A 最终验收，不放行后续批次。**
