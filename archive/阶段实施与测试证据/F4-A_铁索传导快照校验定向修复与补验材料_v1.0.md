# F4-A／P-009 铁索传导快照校验定向修复与补验材料 v1.0

| 项 | 内容 |
|---|---|
| 编号、版本与日期 | DSH-F4-A-CHAIN-FIX-001，v1.0，2026-10-01，America/New_York |
| 方向 | GPT 发布 HANDOVER-F4-A-CHAIN-FIX-001 → DeepSeek 定向工程修复 → Gemini 定向补验 |
| 授权范围 | 只修复本批**初始／传导子救援最小快照**的既有一致性校验（AUD-F4A-Q04-A／B／C、AUD-F4A-Q05），补正式测试与证据；不含 F4-B／C、F5、F6 |
| 依据 | A v1.10／[B v1.3.3 第 15.3 节](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md)／[P-009 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导顺序与阵亡补丁_P-009_v1.0.md)；工程声明 G v1.16、协调记录 [G v1.17](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.17.md)；[F-ARCH-003 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导定向架构复核交接_v1.0.md) |
| 问题来源 | [GPT 复验接收与修复分流 v1.0](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F4-A铁索传导复验接收与修复分流_v1.0.md) AUD-F4A-Q04／Q05；[冻结工程指纹](../../docs/技术架构与阶段交接/F4-A_铁索传导核查工程指纹_2026-10-01.json) |
| 复现入口 | [`.tools/gpt-f4a-chain-closeout/probe_snapshot_validation.gd`](../.tools/gpt-f4a-chain-closeout/probe_snapshot_validation.gd)（GPT 原文**未改动**）；本轮派生运行见第 5 节 |
| 工程身份 | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的未提交 F3＋F4-A＋P-009 增量；未创建新提交 |
| 结论边界 | 本材料不自行宣布 F4-A 最终验收、不放行 F4-B／C／F5／F6；交 Gemini 出定向补验报告 |

## 1. 本轮修复的既有契约缺口（不是新规则）

Q04／Q05 属**既有已审契约的实现／测试缺口**，不是新的游戏规则歧义。B v1.3.3 15.3「最小恢复与兼容」
已明确要求「游标界限、原帧／调度器／子帧引用一致、当前子帧与游标席位一致、完成进度无重复／越界及固定上下文一致」，
并要求按帧阶段保存已捕获资格及条件必需固定上下文、禁止猜测补齐；T56 已要求篡改上下文拒绝。
因此本轮**不需要**需求方重新裁决游戏规则，也**未**改变传导 `cause`、武器／防具适用范围或牌表。

| 编号 | 缺陷（修复前实测） | 根因 | 本轮修复 |
|---|---|---|---|
| AUD-F4A-Q04-A | 调度帧 `local.check_cursor` 由 0 改为仍在合法范围内的 4，恢复返回 `ok=true`，续跑伤害由 `[2,3,5,4]` 变为 `[2,3]`，遗漏席位 5、4 | `chain_conduction_frame.gd::collect_context_problems()` 只校验游标**界限**与若干数量／集合约束，未把活动席位与 `seat_ring[check_cursor]`、分派环索引及真实已提交进度绑定 | 联合校验「调度步骤／检查游标／活动子目标／分派环索引／真实已检查前缀」；范围内错位与相邻错位都拒绝 |
| AUD-F4A-Q04-B | 删除活动子 DAMAGE 帧的 `chain_origin_frame_id`，恢复仍 `ok=true`，首个 `chain_child_completed` 变为 `applied_amount=-1`、`result_captured=false` | `session_snapshot.gd::_collect_chain_frame_problems()` 对子帧归属与固定上下文采用「**存在才检查**」 | 归属与固定上下文改为**必需字段**：缺失、类型非法、与本批不一致都拒绝 |
| AUD-F4A-Q04-C | 把子帧 `parent_frame_id` 改成现存但错误的原伤害帧，仍被接受 | 通用父引用检查只要求父帧 ID **存在** | 核验实际父子关系：子帧实际父帧必须等于调度帧 ID；调度帧实际父帧必须等于批次原伤害帧 ID；引用对象帧类型必须为 `DAMAGE` |
| AUD-F4A-Q05 | 删除初始 DAMAGE 帧 `chain_qualified` 后恢复仍 `ok=true`，伤害序列由 `[3,2,5,4]` 变为 `[3]`，整个传导被取消 | 初始救援时尚无 CHAIN_CONDUCTION 帧，现有传导校验不覆盖初始 DAMAGE；`damage_frame.gd::_step_chain()` 的 `get("chain_qualified", false)` 把缺失默认为不传导 | 按伤害帧阶段校验已捕获资格及条件必需固定上下文；缺失／类型错误／不一致拒绝，不默认 false、不按当前角色状态猜测补齐 |

修复位置（均在**成功返回或替换会话之前**执行，失败返回 `ok=false`、`session=null`、可定位原因，
原会话与待答请求保持可继续）：

- `src/rules/settlement/chain_conduction_frame.gd`：`collect_context_problems()` 增加 Q04-A 联合校验。
- `src/rules/state/session_snapshot.gd`：`_collect_chain_frame_problems()` 增加 Q04-B／Q04-C 必需字段与实际父子关系校验；
  新增 `_collect_chain_damage_frame_problems()` 覆盖 Q05，并在 `import_snapshot()` 中与既有传导校验合并、原子拒绝。
- `src/rules/settlement/frame_codec_registry.gd`：`serialize()` 对 `local` 深拷贝（见第 2 节 D6）。
- `tests/unit/test_f4a_chain_conduction.gd`：新增 T58-A／T58-B，并加强 T47-B。

## 2. 修复实现要点

1. **Q04-A 联合校验**（`chain_conduction_frame.gd`）：`checked_seat_ids` 长度必须恰等于 `check_cursor`，
   且逐元素等于 `seat_ring` 前缀；`completed_seat_ids`／`skipped_seat_ids` 必须落在该前缀内；
   有活动子帧时 `step_cursor` 必须为等待子帧（2）、`check_cursor` 必须在环内、`seat_ring[check_cursor]`
   必须等于 `active_child_seat_id`、`current_result_ring_index` 必须等于 `check_cursor`；
   处于等待步骤却无活动子帧同样拒绝。**游标在范围内不等于与真实进度一致。**
2. **Q04-B／Q04-C 必需字段与实际父子关系**（`session_snapshot.gd`）：活动子帧必须是 `DAMAGE`，
   其 `parent_frame_id` 必须等于调度帧 ID；`chain_origin_frame_id`／`chain_base_amount`／
   `chain_origin_source_seat_id`／`chain_origin_target_seat_id` 必须存在、为整数且与本批一致；
   调度帧 `origin_frame_id` 必须 ≥ 0、指向 `DAMAGE` 帧，且调度帧实际父帧必须等于该 ID。
3. **Q05 按帧阶段校验资格**（`session_snapshot.gd`）：非传导子 DAMAGE 帧处于实际扣血之后的步骤
   （`STEP_AFTER_RECEIVE=5`／`STEP_DYING=6`／`STEP_CHAIN=7`，必经 `_step_apply` 的资格捕获）时，
   `chain_qualified` 必须存在且为布尔；为 `true` 时 `applied_amount` 必须为正整数，且
   `chain_origin_target_seat_id`／`chain_source_seat_id`／`chain_base_amount` 必须与已提交伤害一致，
   `chain_attribute` 必须为火／雷，`chain_card_id` 必须为整数；为 `false` 时**不要求**固定上下文。
   **不读取当前角色存活／连环标记，不默认 false，不扫描现存角色补齐。**
4. **合法语义保留**：初始者已死亡、最初目标已重置、来源已阵亡均为合法可恢复状态；
   完全防止／普通（非属性）伤害在尚未捕获资格的阶段（如造成伤害时的武器替代询问）不被误拒，
   资格 `false` 的已捕获帧同样可恢复。
5. **D6 快照与活会话解耦**（实现中发现并修复的真实缺陷）：`FrameCodecRegistry.serialize()`
   原先对 `local` 直接写入引用。GDScript 的 `Array(arr)` **不产生副本**（同一底层数组），
   因此导出的快照与活会话共享可变数组，`import_snapshot()` 又把同一数组交给恢复对象——
   恢复对象继续推进时会**反向改写原会话**的调度进度，使「原会话不变」失效。
   本轮在与 `COMMON_FIELDS` 一致的位置对 `local` 值做深拷贝（`_plain`），并在 T58-A 中
   断言「恢复副本续跑后原会话游标／已检查进度不变」。该修复不改变 schema。

## 3. 改动文件与完整 SHA-256

以 GPT 冻结指纹（120 个文件）逐项比对：**116 个逐字节不变、4 个变化、0 缺失**（详见
`round-changes.json`）。

| 文件 | 字节 | SHA-256（本轮修复后） | 修复前 SHA-256（冻结指纹） |
|---|---|---|---|
| `src/rules/settlement/chain_conduction_frame.gd` | 25864 | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` | `6f4aa07983aefb6a01d300e2d87e8be16cd34f26ee0a6a5e47a92b212cd8a75e` |
| `src/rules/state/session_snapshot.gd` | 37149 | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` | `b24f36bd5fe4e8f0ad41cb89ea1307a2a63332a84ba57e023a602da23a9973b8` |
| `src/rules/settlement/frame_codec_registry.gd` | 11075 | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` | `3d0ff895427a0f2ba92ad543e0f849319039d59b239c8c5f36489a22c3d8d897` |
| `tests/unit/test_f4a_chain_conduction.gd` | 108986 | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` | `54975831250b6f3249686419d86044778e84eb0514b6352ee306188a60312986` |

未改动（逐字节一致，含声明点与夹具）：`src/version_declaration.gd`（`a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261`）、
`src/data/f2_enums.gd`（`9f1dba2dc50a64e3168d5fdcd0b4cb3ac0cf211d36c0166ad4b50d7d39423f58`）、
`tests/fixtures/f4a_chain_scheduler_stage.gd`（`af9e25a3d2ff84e4a226b816c479d10541101da4926fe0a3f252f787bcd0661a`）、
`src/rules/settlement/damage_frame.gd`、`src/rules/state/session_kernel.gd` 及牌表／data 全部文件。

**GPT 冻结证据未被改动**：`.tools/gpt-f4a-chain-closeout/probe_snapshot_validation.gd`
（`934828eb1088c8a69e6f38ec6ed14430d6a9186a6298d6d4514d169b52ca2679`）、
`snapshot-probe-results.json`（`617fc1a553fe74706478a74376f144b58d85a4680bce6fefc3eb4fa859435dcb`）、
`execution-results.json`（`ed954079111fa5cf6810383648be42d1f528a2d5b887964d4f4fb493fa7fb4d9`）、
`snapshot-probe-execution.json`（`2cd764edf3a313f2787094a25196c968aa13a75164d6f2a12e83a0ac8f20f404`）四项复核一致。
本轮复现使用**派生副本**（仅输出路径不同，
`probe_snapshot_validation_derived.gd` = `7a1437def5f5856c016a7a70a93d51504e978d4103ebf11a63871b98c902bdec`），
不覆盖 GPT 原文与其结果。

## 4. 修复设计对照（B v1.3.3 15.3 原文 → 本轮落点）

| B 15.3 要求 | 本轮落点 |
|---|---|
| 「游标界限」 | 既有界限校验保留（`check_cursor < 0 或 > 环长` 拒绝） |
| 「当前子帧与游标席位一致」 | `seat_ring[check_cursor] == active_child_seat_id`（新增，Q04-A） |
| 「原帧／调度器／子帧引用一致」 | 调度帧 `origin_frame_id` 指向 DAMAGE 且等于调度帧实际父帧；子帧实际父帧等于调度帧（新增，Q04-C） |
| 「完成进度无重复／越界」 | 既有去重／越界校验 + 已检查前缀与游标一致、完成／跳过 ⊆ 已检查前缀（新增，Q04-A） |
| 「固定上下文一致」 | 调度帧既有整数校验 + 子帧四项归属／上下文**必需**且与本批一致（Q04-B） |
| 「按帧阶段保存资格及条件必需固定上下文，禁止猜测补齐」 | 步骤 5／6／7 的非子 DAMAGE 帧 `chain_qualified` 必需；为 true 时逐项核验（Q05） |
| 「初始者已死亡是合法状态」 | 不读取 `alive`、不读取死亡清理后的连环标记；T56-B／T58-B 继续断言可恢复 |

## 5. 反例与合法对照实测（修复后）

### 5.1 GPT 复现入口派生运行

命令：`godot --headless --path <项目根> --script res://.tools/deepseek-f4a-chain-fix/probe_snapshot_validation_derived.gd`
（脚本内容与 GPT 入口逐行相同，仅把输出文件改为本目录）。退出码 0，脚本错误 0，`ORIGINAL_UNCHANGED true`。

| 变体 | 修复前（GPT 实测） | 修复后（本轮实测） |
|---|---|---|
| 有效子救援对照 | `ok=true`，伤害 `[2,3,5,4]` | `ok=true`，伤害 `[2,3,5,4]`，完成记录 `applied_amount=1`、`result_captured=true` |
| Q04-A 游标 0→4 | `ok=true`，伤害 `[2,3]`（漏 5、4） | **`ok=false`**（游标 4 指向席位 4 ≠ 活动席位 3；真实进度 0 ≠ 游标 4；分派环索引 0 ≠ 4） |
| Q04-B 删除归属键 | `ok=true`，`applied_amount=-1` | **`ok=false`**（缺少必需归属／上下文字段 `chain_origin_frame_id`） |
| Q04-C 父帧指向原伤害帧 | `ok=true` | **`ok=false`**（活动子帧 31 实际父帧 27，应为调度帧 30） |
| 有效初始救援对照 | `ok=true`，伤害 `[3,2,5,4]` | `ok=true`，伤害 `[3,2,5,4]` |
| Q05 删除初始 `chain_qualified` | `ok=true`，伤害 `[3]` | **`ok=false`**（伤害帧 27 已进入传导阶段（步骤 7）但缺少已捕获资格） |

### 5.2 扩展定向诊断

命令：`godot --headless --path <项目根> --script res://.tools/deepseek-f4a-chain-fix/probe_fix_verification.gd`
（退出码 0，脚本错误 0；`probe-fix-verification.json`）。共 **19 个快照变体**（另含 1 条
「原会话指纹在全部变体执行后保持不变」断言，合计 20 条记录），逐项断言
`ok`／`session=null`／`problems` 非空／原会话指纹不变／原待答请求仍在：

| 类别 | 变体 | 结果 |
|---|---|---|
| Q04 合法对照 | 子救援快照（游标 0，活动子帧 3） | `ok=true` |
| Q04-A | 游标 0→4（范围内错位） | `ok=false` |
| Q04-A | 游标 0→1（相邻范围内错位、无已提交进度） | `ok=false` |
| Q04-A | 合法非零游标 3（第二个传导子救援） | `ok=true` |
| Q04-A | 同一非零快照游标 3→4 | `ok=false` |
| Q04-B | 删除 `chain_origin_frame_id` | `ok=false` |
| Q04-B | 归属值指向其它批次（99999） | `ok=false` |
| Q04-B | 归属字段类型非法（字符串） | `ok=false` |
| Q04-C | 子帧 `parent_frame_id` 指向现存的批次原伤害帧 | `ok=false` |
| Q04-C | 子帧 `parent_frame_id` 指向不存在的帧 | `ok=false` |
| Q05 合法对照 | 初始救援快照（资格 true） | `ok=true` |
| Q05 | 删除 `chain_qualified` | `ok=false` |
| Q05 | 资格字段类型非法（字符串 `"true"`） | `ok=false` |
| Q05 | `chain_base_amount` 与已提交伤害不一致 | `ok=false` |
| Q05 | 删除 `chain_origin_target_seat_id` | `ok=false` |
| Q05 | `chain_attribute` 改为普通（非火雷） | `ok=false` |
| 合法 false | 普通（非属性）伤害的初始救援快照 | `ok=true` |
| 完全防止 | 寒冰剑武器替代询问阶段快照（资格尚未捕获） | `ok=true` |
| 初始者已死亡 ＋ 子帧不适用 | 传导子救援快照（最初目标已阵亡；活动子帧处于步骤 7、`chain_qualified=false`） | `ok=true`（Q05 不误拒传导子帧，且不因初始者已死亡拒绝） |

## 6. 正式测试新增与加强

| 用例 | 定位 | 新增断言 | 覆盖 |
|---|---|---|---|
| T58-A | `test_f4a_chain_conduction._test_t58_q04_child_snapshot_joint_validation` | 114 | 有效子救援对照（伤害 `[2,3,5,4]`、完成记录 1／`captured=true`）；游标 0→4、0→1 拒绝；归属键删除／错值／错类型拒绝；父帧指向现存原伤害帧／不存在帧拒绝；合法非零游标 3 可恢复且续跑 `[2,3,5,4]`，同快照 3→4 拒绝 |
| T58-B | `test_f4a_chain_conduction._test_t58_q05_initial_qualification_validation` | 104 | 有效初始救援对照（伤害 `[3,2,5,4]`、与不中断对照权威投影一致）；资格删除／类型非法／基数不一致／目标缺失／来源不一致／属性非法拒绝；合法资格 false（普通伤害，续跑无传导）可恢复；完全防止路径快照可恢复且继续不启动传导；初始者已死亡仍可恢复 |
| T47-B（加强） | `_test_t47_middle_full_prevention_continues` | +4 | 三条完成记录均 `result_captured=true`；完全防止仍明确 `applied_amount=0`／`prevented=true` |

原子拒绝断言（`_assert_atomic_rejection`）对**每个**非法变体逐项断言：
`ok=false`、`session=null`、`problems` 非空、原会话完整指纹逐项不变、原待答请求 ID／令牌不变，
并在「原会话当前状态」的独立恢复副本上真实答复同一救援请求（`accepted=true`）以证明仍可继续。
**不是**只在全部操作结束后检查一次。

T50、T56-A／B／C 与其余既有通过条件全部保留，未删除或弱化任何断言；本轮未改动
`test_f4a_harvest_pool.gd`、`test_f4a_frame_codec.gd` 等既有套件。

## 7. 全量实测（真实运行，退出码与资源残留如实记录）

证据目录：`.tools/deepseek-f4a-chain-fix/`；命令、退出码、stdout／stderr 原文与诊断见
`execution-results.json` 及各 `*-stdout.txt`／`*-stderr.txt`。

| 入口 | 命令 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | 脚本错误 | 退出码 | ObjectDB／资源残留 |
|---|---|---|---|---|---|---|---|---|---|
| F4-A 全量（含 F1～F3）**修复后** | `godot --headless --path <项目根> --script res://tools/headless/run_f4a_tests.gd -- <证据路径>` | 25 | **232** | **3425** | 0 | 0 | 0 | 0 | 74142／41 |
| F3 回归（含 F1／F2）**修复后** | `godot --headless --path <项目根> --script res://tools/headless/run_f3_tests.gd -- <证据路径>` | 18 | 177 | 2186 | 0 | 0 | 0 | 0 | 38663／40 |
| 结构检查 | `python tools/checks/lint_gdscript_structure.py` | — | — | `FILES=110 LINES=34143 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
| API 检查 | `python tools/checks/check_gdscript_api.py` | — | — | `FILES=110 PRELOADS=352 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
| 派生复现入口 | 见 5.1 | — | — | 见 5.1（不计入正式断言数） | — | — | 0 | 0 | 2117／29 |
| 扩展定向诊断 | 见 5.2 | — | — | 19 变体 + 1 条指纹断言（不计入正式断言数） | — | — | 0 | 0 | 6293／30 |
| 只读状态导出诊断 | `probe_state_dump.gd` | — | — | 场景帧栈导出（不计入正式断言数） | — | — | 0 | 0 | 2650／30 |

历史对照（**仅作对照，不作为本轮结果**）：修复前 F4-A 25／230／3203，F3 18／177／2186；
本轮新增 2 个用例 +222 断言（T58-A 114、T58-B 104、T47-B +4）。

引擎退出诊断（与规则代码无关，逐项如实记录，不据此宣称「无任何告警」）：
`Could not create directory: 'C:/Users/<用户>/AppData/Roaming/Godot/app_userdata'`、
`Error attempting to create data dir`、`Could not create directory: 'user://logs'`、
`Failed to open log file for writing: user://logs/godot.log`、
`Failed to read the root certificate store.`，以及 `ObjectDB instances were leaked at exit`／
`resources still in use at exit`（F4-L01，仍开放）。`SCRIPT ERROR／Parse Error／Compile Error` 均为 0。

## 8. 版本与兼容决策（不虚增）

- 工程版本声明**未改**：`src/version_declaration.gd` 逐字节不变（A v1.10／B v1.3.3／G v1.16／
  P-009 v1.0／`f4a-proto-1`／`content-f3-1`／批次 F4-A）。G v1.17 保持**协调记录**身份，
  未写入工程常量；本轮不因文书或校验修复虚增 A／B／P、协议或内容版本。
- `SNAPSHOT_SCHEMA` 仍为 `f4a-rule-snapshot-1`；`FRAME_SCHEMA_VERSION` 与
  `versions.chain_scheduler_version` 仍为 1。本轮只**收紧校验**、不改变结构，因此不升 schema；
  与既有契约冲突的旧／非法状态继续**显式原子拒绝**（`UNSUPPORTED_SNAPSHOT` 等），无静默迁移。
- 未改动：传导 `cause`、武器／防具适用范围、牌表与牌名定义、输入协议语义、F4-B 完整快照、
  控制器、磁盘记录、回放、UI。

## 9. 未做与保留项（不冒称已解决）

- 仍属 F4-B：完整 SessionSnapshot、控制器状态、跨场景快照、持久记录与回放；含活对象处理器
  （`local["handler"]`）的帧仍明确拒绝加载（GAP-F4A-003）。
- GAP-F4A-002（传导子伤害被完全防止在正式牌集端到端不可达）**仍开放**：本轮只把「完全防止
  路径的合法快照不被误拒」纳入 T58-B；未改变 `cause`，未宣称端到端可达。
- GAP-F4A-006／F4-L01（退出资源残留）仍开放，只如实记录计数，未做生命周期治理。
- GAP-F4A-001（视为杀 × 方天画戟）、GAP-F4A-004（未答复超时）、GAP-F4A-007（记录语义）
  状态不变，不在本轮范围。
- 本轮**未**自行宣布 F4-A 最终验收，**未**放行 F4-B／C／F5／F6。

## 10. Gemini 定向补验要求（建议编号 F-CODE-004-CHAIN-SUPP v1.0）

1. 核对第 3 节 4 个改动文件的完整 SHA-256 与第 4 节映射；确认其余冻结文件逐字节不变。
2. 独立复跑 F4-A 入口、F3 回归、结构与 API 检查，核对真实统计、退出码、stdout／stderr 与资源残留；
   不要把 `.tools/` 诊断计为正式套件断言。
3. **分别判定** Q04-A、Q04-B、Q04-C、Q05、正向恢复（T50／T56-A／T56-B／T58-A／T58-B）与原子拒绝，
   并确认**有效快照未被误拒**（有效初始／子救援、合法资格 false、完全防止、初始者已死亡）。
4. 核对断言强度：每种拒绝均断言 `ok=false`、`session=null`、原会话指纹不变且原待答请求仍可继续；
   确认既有 T46～T57、Q03 与 T50 断言未被删除或弱化。
5. 复核「快照与活会话解耦」（D6）是否确实消除恢复对象反向改写原会话的路径，以及该修复未改变 schema。
6. 报告已有 N-2／N-6／F4-L01 的后续边界；**不把本批 NEED_INPUT 校验缺陷推迟到 F4-B**。
7. 本批修复复验无未决项后，由 GPT 核对并提交需求方最终验收；两方不自行宣布 F4-A 最终接受或放行后续批次。

## 11. 证据文件清单（`.tools/deepseek-f4a-chain-fix/`）

| 文件 | SHA-256 | 身份 |
|---|---|---|
| `execution-results.json` | `370faf160c5f3d9e57223aff7fbb1641caba04c426bf882bc9986010314646d1` | 最终：命令／退出码／摘要／诊断／资源残留汇总（含 stderr 诊断原文，故其哈希随调用方式变化，见下注） |
| `final-f4a-evidence.md` | `6ad9eece7fc04bd5382c96bec16e043ce22daef173ee23eddd6896da4f06cb00` | 最终：F4-A 全量证据（232／3425） |
| `final-f3-evidence.md` | `a775bcd6ba9a3764a9c1b580d91d2a7bca4c54ee081d91e88fafe5aa90c9ffae` | 最终：F3 回归证据（177／2186） |
| `f4a-stdout.txt`／`f4a-stderr.txt` | `3993b428b310502bc2daa2cc8aa1f3a06cdf8bb549868355349811149556834f`／`e7aa9978565b4035dc7d15bdf7aae45c5b6dc6e577997418924ca84e9e1090c7` | 最终：F4-A 分离 stdout／stderr（stderr 含 PowerShell 自身错误记录装饰，见下注） |
| `f3-stdout.txt`／`f3-stderr.txt` | `52a20ccb00a8f83a9fb279c6d3aecf8234a885f6d9f92813073c4be464cd2cb8`／`18e75c2b075b62f898102d2235df9b302aabcd3bfb7abe78ba3f0ff2565b324e` | 最终：F3 分离 stdout／stderr（同上） |
| `lint-stdout.txt`／`api-stdout.txt` | `d745838d1e48df8f8263d1d1ef5c6f134f83b5a8edbc26dd3e93948df7527642`／`643e394a3c5c9765fa8c0f0771e5b90ee907b574d3a7e21a878602c8393e3dde` | 最终：结构／API 输出（stderr 均为空，SHA-256 `e3b0c44…b855`） |
| `probe_snapshot_validation_derived.gd` | `7a1437def5f5856c016a7a70a93d51504e978d4103ebf11a63871b98c902bdec` | GPT 复现入口派生副本（仅输出路径不同） |
| `snapshot-probe-results-derived.json` | `6fcefa61af33e8ecdf2bb5d57651f210c53c5753bf15f6a5506ee6944b234249` | 派生运行结果（修复后全部反例 `ok=false`） |
| `snapshot-probe-derived-stdout.txt`／`-stderr.txt` | `fb53094d39ed1a2d516bc13e80bbaa86232538a54b51d731f580f0813fdc3a6e`／`b9bf7b807c2ef8a2aaab704b7526aac6df143f34a0d69b009e165549e34e092f` | 派生运行分离输出 |
| `probe_fix_verification.gd` | `2468e7c5598b95bea9969957e1371cce9e9631447569e1b48cda7e93854b011a` | 扩展定向诊断（19 变体 + 1 条指纹断言） |
| `probe-fix-verification.json`／`-stdout.txt`／`-stderr.txt` | `2855a810e4828220cb1fc3d1df82687c19e04abfd31a8d06d8f710bcb86a6c69`／`fdcfbe277ebab9428d983506af0018a78c9cfdab11a78779fe8505bfd2ae7f6d`／`670603031726aa5ea9dcabf43c2e904c9eb44e19db2dd6721885ff9f6c1fbbe0` | 扩展诊断结果与输出 |
| `probe_state_dump.gd`／`probe-state-dump.json` | `604857a7388871fad384effa68c3f444588c48637383da301870dac3918949e5`／`9c3a1baca928f44de7ce0e3c6c1c72f0909204f25e739d66315345382f2f7bc1` | 只读状态导出（修复前场景帧栈证据） |
| `probe_array_copy.gd` | `05ddab96609dcd9e1bf4404cb3b35b4b36b667082acd4db21247e53a4c4d34f0` | 只读：`Array(Array)` 别名语义最小复现（D6 依据） |
| `probe_second_child_debug.gd` | `6547d142cedf87f65eef0f7e926b6a36b462879484e347c934b9a9b4dc3ebe90` | 只读：救援请求逐席语义驱动轨迹（构造合法非零游标场景） |
| `verify_fingerprint.py`／`fingerprint-check-stdout.txt`／`round-changes.json` | `b31985653b5f27dff9268e585ce3af2d97e0cb050d8b74a193ab868f92674004`／`2b8183d090018174de4e177e1b9750b5c1062d679fc3949719eb7a5ad9b3eb26`／`ab23421268f4df992649bfb3d9b55efe029aa5f0bd05ce933c8a44e290f4167b` | 指纹逐项核对（116 不变／4 变化／0 缺失） |
| `baseline-f4a-*`／`pre-test-f4a-*`／`t58-f4a-*`／`probe-verify-*`／`probe-dump-*` | 见目录内实际文件 | 中间过程证据（保留作历史对照，不作为最终统计） |
| `run_evidence.ps1` | `0593e2d52904122dffdcbbbf6e2862a4119940df175eeda0814d884a30d1e706` | 证据运行器（本机执行策略禁止直接运行 `.ps1`，最终运行按同内容内联执行，如实登记） |

> 哈希口径说明：引擎生成的证据（`final-*-evidence.md`）、控制台 stdout、探针结果 JSON 与
> 结构／API 输出在两次独立运行中**逐字节一致**（本轮已复跑核对）。`*-stderr.txt` 与
> `execution-results.json` 内含 PowerShell 自身的错误记录装饰（会回显调用命令行与位置），
> 因此其哈希随调用方式变化，按**本次最终运行时间点**登记；核对时以内容与退出码为准，
> 不以该哈希作为冻结常量。两次独立运行的核心统计完全一致：F4-A 25／232／3425（ObjectDB 74142／41）、
> F3 18／177／2186（38663／40）、结构 `FILES=110 LINES=34143 PROBLEMS=0`、
> API `FILES=110 PRELOADS=352 PROBLEMS=0`，全部退出码 0、脚本错误 0。

## 12. 交付材料与后续

| 材料 | 路径 |
|---|---|
| 本材料（本轮汇总与补验依据） | `archive/阶段实施与测试证据/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md` |
| 交付报告（含本轮同步块） | `archive/阶段实施与测试证据/F4-A_交付报告_v1.0.md` |
| 实施记录（含本轮同步块） | `archive/阶段实施与测试证据/F4-A_实施记录.md` |
| 证据_测试结果（含本轮统计与用例表） | `archive/阶段实施与测试证据/F4-A_证据_测试结果.md` |
| 规格缺口清单（含本轮同步块，并修正「初始者已死亡」误写） | `archive/阶段实施与测试证据/F4-A_规格缺口清单.md` |
| P-009 原实施材料（历史身份，原样保留） | `archive/阶段实施与测试证据/F4-A_铁索传导定向实施与复验材料_v1.0.md` |

下一步：DeepSeek 提交本材料与更新的四件交付 → Gemini 按第 10 节出
**F-CODE-004-CHAIN-SUPP v1.0** 定向补验报告（不覆盖其原两份 F-CODE-004 v1.0）→ GPT 核对门禁与交接。
