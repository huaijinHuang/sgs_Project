# 三国杀游戏创新与复刻 · F4-A 铁索传导快照校验定向修复独立补验报告

| 项目 | 内容 |
|---|---|
| **报告编号** | **F-CODE-004-CHAIN-SUPP** |
| **版本** | **v1.0** |
| **复验方** | **Gemini（独立只读复验方）** |
| **日期** | 2026-10-01 |
| **工程身份** | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的未提交 F3＋F4-A＋P-009 增量代码区（只读检查，未创建新提交，未修改生产源码与测试） |
| **被测修复方** | DeepSeek（定向修复实施方） |
| **被测交付物** | [DeepSeek交付/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md](file:///D:/sgs_Project/DeepSeek交付/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md)（SHA-256 `4f5a8a44a1982f22b144b41d8a3943b4719d0de489b131c1e92d7c7e67d5d368`） |
| **依据标准** | 规则集 [A v1.10](file:///D:/sgs_Project/三国杀游戏创新与复刻_规则与需求设定集_v1.10.md)；技术架构设计 [B v1.3.3 第 15.3 节](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md)；规格补丁 [P-009 v1.0](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_铁索传导顺序与阵亡补丁_P-009_v1.0.md)；工程声明 [G v1.16](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.16.md)；协调记录 [G v1.17](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.17.md)；[HANDOVER-F4-A-CHAIN-FIX-001 v1.0](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.0.md) |
| **问题来源** | [GPT交付/三国杀游戏创新与复刻_F4-A铁索传导复验接收与修复分流_v1.0.md](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_F4-A铁索传导复验接收与修复分流_v1.0.md) 的 AUD-F4A-Q04／Q05 审计反例 |
| **复验结论** | **【复验通过】** DeepSeek 针对 AUD-F4A-Q04-A/B/C 及 AUD-F4A-Q05 的定向修复实现完备，反例全部实现原子拒绝并定位明确，有效快照未被误拒，解耦深拷贝修复有效且未改变 schema，既有通过条件未弱化，正式测试与全量回归 100% 通过且完全可复现。 |
| **边界声明** | 本报告仅对「铁索传导最小快照校验定向修复」进行闭环补验判定；**不得视作宣布 F4-A 最终验收通过，亦不得放行 F4-B／C／F5／F6**。 |

---

## 一、接收材料清单与完整 SHA-256 核验

Gemini 作为独立复验方，严格遵循只读原则，对工作区交付物与依据标准文件进行了逐项 SHA-256 物理哈希核验。

### 1. 交付物与依据清单

| 文件路径 | 字节数 | 实际 SHA-256 | 状态 / 校验判定 |
|---|---|---|---|
| [DeepSeek交付/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md](file:///D:/sgs_Project/DeepSeek交付/F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md) | 26,741 | `4f5a8a44a1982f22b144b41d8a3943b4719d0de489b131c1e92d7c7e67d5d368` | 一致（被测主材料） |
| [GPT交付/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.0.md](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.0.md) | 5,346 | `fd20b7e52eca65664ffda6c3e2f87606aa10e48496a19323d5243a8813dc79df` | 一致（任务交接单） |
| [GPT交付/三国杀游戏创新与复刻_F4-A铁索传导复验接收与修复分流_v1.0.md](file:///D:/sgs_Project/GPT交付/三国杀游戏创新与复刻_F4-A铁索传导复验接收与修复分流_v1.0.md) | 11,656 | `eea0bea78ec936a3fc2464316c3b180342f5303bee7676f80b797fdd6ca440cd` | 一致（缺陷来源单） |
| [GPT交付/F4-A_铁索传导核查工程指纹_2026-10-01.json](file:///D:/sgs_Project/GPT交付/F4-A_铁索传导核查工程指纹_2026-10-01.json) | 29,060 | `0e4bcee4d7f0786329c1918e79599ef18c5f021546a3096cf0f8e7c5bf031ba8` | 一致（120 文件比对基线） |
| [.tools/gpt-f4a-chain-closeout/probe_snapshot_validation.gd](file:///D:/sgs_Project/.tools/gpt-f4a-chain-closeout/probe_snapshot_validation.gd) | 3,074 | `934828eb1088c8a69e6f38ec6ed14430d6a9186a6298d6d4514d169b52ca2679` | 一致（GPT 冻结探针，未被篡改） |
| [.tools/gpt-f4a-chain-closeout/snapshot-probe-results.json](file:///D:/sgs_Project/.tools/gpt-f4a-chain-closeout/snapshot-probe-results.json) | 7,520 | `617fc1a553fe74706478a74376f144b58d85a4680bce6fefc3eb4fa859435dcb` | 一致（GPT 冻结证据，未被篡改） |

### 2. 本轮修改的 4 个代码/测试文件核对

| 文件路径 | 字节数 | 实际 SHA-256 | 预期 SHA-256 | 判定 |
|---|---|---|---|---|
| [src/rules/settlement/chain_conduction_frame.gd](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd) | 25,864 | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` | 一致 |
| [src/rules/state/session_snapshot.gd](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd) | 37,149 | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` | 一致 |
| [src/rules/settlement/frame_codec_registry.gd](file:///D:/sgs_Project/src/rules/settlement/frame_codec_registry.gd) | 11,075 | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` | 一致 |
| [tests/unit/test_f4a_chain_conduction.gd](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd) | 108,986 | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` | 一致 |

---

## 二、工程身份、基线指纹比对与实测环境

### 1. 工程身份与版本控制边界
- 当前仓库处于 F2 HEAD commit `3819788cb23be6084d78c911f7067be580bc8967`。
- 本轮验证范围为未提交的 F3＋F4-A＋P-009 增量，复验期间**完全保持只读**，未进行任何 `git commit`、`git checkout` 或修改源码/牌表/官方报告操作。
- 确认未覆盖原有 Gemini 报告（`F-CODE-004 v1.0` 仍完好保留在 [Gemini交付/三国杀游戏创新与复刻_F4-A代码审计报告_F-CODE-004_v1.0.md](file:///D:/sgs_Project/Gemini交付/三国杀游戏创新与复刻_F4-A代码审计报告_F-CODE-004_v1.0.md) 与 [Gemini交付/三国杀游戏创新与复刻_F4-A铁索传导代码与测试复验报告_F-CODE-004_v1.0.md](file:///D:/sgs_Project/Gemini交付/三国杀游戏创新与复刻_F4-A铁索传导代码与测试复验报告_F-CODE-004_v1.0.md)），未改写任何 GPT 交付。

### 2. 冻结指纹比对结果（116 不变 / 4 变化 / 0 缺失）
以 [GPT交付/F4-A_铁索传导核查工程指纹_2026-10-01.json](file:///D:/sgs_Project/GPT交付/F4-A_铁索传导核查工程指纹_2026-10-01.json) 的 120 个文件为基线比对：
- **总文件数**：120
- **完全未变（逐字节一致）**：116
- **本轮变化**：恰好 4 个（即上述 [chain_conduction_frame.gd](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd)、[session_snapshot.gd](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd)、[frame_codec_registry.gd](file:///D:/sgs_Project/src/rules/settlement/frame_codec_registry.gd)、[test_f4a_chain_conduction.gd](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd)）
- **缺失文件**：0

### 3. 核心契约点与牌表逐字节核实
Gemini 独立脚本对关键契约控制点和全部卡牌/枚举数据进行了逐字节哈希核对：
- [src/version_declaration.gd](file:///D:/sgs_Project/src/version_declaration.gd) = `a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261`（**未改动**）
  - 声明版本保持：`RULESET_VERSION = "A v1.10"`，`ARCHITECTURE_VERSION = "B v1.3.3"`，`SPEC_GAP_VERSION = "G v1.16"`，`SPEC_PATCH_VERSION = "P-009 v1.0"`，`BATCH = "F4-A 规则补丁与统一交互"`，`PROTOCOL_VERSION = "f4a-proto-1"`，`CONTENT_VERSION = "content-f3-1"`。
  - 确认：**协议版本未虚增、内容版本未虚增、快照与帧 schema 版本未递增**（保持 `f4a-rule-snapshot-1` 与 `FRAME_SCHEMA_VERSION=1`）。
- [src/data/f2_enums.gd](file:///D:/sgs_Project/src/data/f2_enums.gd) = `9f1dba2dc50a64e3168d5fdcd0b4cb3ac0cf211d36c0166ad4b50d7d39423f58`（**未改动**）
- [tests/fixtures/f4a_chain_scheduler_stage.gd](file:///D:/sgs_Project/tests/fixtures/f4a_chain_scheduler_stage.gd) = `af9e25a3d2ff84e4a226b816c479d10541101da4926fe0a3f252f787bcd0661a`（**未改动**）
- [src/rules/settlement/damage_frame.gd](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd) = `79d284132a949345081af863839e6436755aa4296c8eb9be9e5ed6ea9c034db2`（**未改动**）
- [src/rules/state/session_kernel.gd](file:///D:/sgs_Project/src/rules/state/session_kernel.gd) = `cd4b38871e243a82e863f34d761341e4de146e5c11c3047bb132b0cb0294ed25`（**未改动**）
- 全部 19 个卡牌配置与数据定义文件（`src/data/*`）逐项哈希完全匹配，无任何篡改。

### 4. 独立实测环境
- **宿主 OS**：Windows 11 (build 26100)
- **Godot 引擎**：[D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe](file:///D:/sgs_Project/.tools/godot/Godot_v4.7.2-stable_win64_console.exe) (v4.7.2.stable.official.ed1daf0bf)
- **Python 运行时**：Python 3.12.7 (Anaconda x64)
- **环境隔离说明**：为避免在非交互式桌面站（Session 5 / Medium Integrity）中由 GDI/User32 产生 `0xC0000142`（STATUS_DLL_INIT_FAILED），测试执行器显式绑定 `WinSta0\Default` 桌面句柄，确保与主控机原生交互环境严格一致。

---

## 三、行为项独立判定（A～H 逐项判定）

复验方基于代码静态审计、探针执行分析与测试用例验证，对 A～H 八个行为项进行了逐项独立判定：

### A. Q04-A 调度游标与真实进度联合校验
- **行为要求**：
  1. 游标在合法界限内但与真实已提交前缀错位（如 `check_cursor` 0→4，而已检查前缀仍为空）必须判定 `ok=false`。
  2. 相邻界限内错位（如 0→1，已检查前缀仍为空）必须判定 `ok=false`。
  3. 合法非零游标（第二个传导子救援：游标 3、已检查前缀 `[3, 2, 1]`、活动子帧席位 5）必须仍可成功恢复且续跑完成完整伤害序列 `[2, 3, 5, 4]`。
  4. 同一非零快照若游标错位（3→4）必须判定 `ok=false`。
- **复验实测与代码证据**：
  - 在 [`ChainConductionFrame.collect_context_problems()`](file:///D:/sgs_Project/src/rules/settlement/chain_conduction_frame.gd#L509-L557) 中，建立了「真实已检查前缀长度必须恰等于游标」、「前缀元素逐项匹配环前缀」、「完成与跳过席位必须是前缀子集」、「活动子帧必须与 `seat_ring[cursor]` 席位一致」、「`current_result_ring_index` 必须等于游标」的联合约束。
  - 实测 `probe-fix-verification.json`：
    - `Q04-A-in-range-cursor`：`ok=false`，`problems` 精确报出「真实已检查进度 0 与检查游标 4 不一致」、「检查游标 4 指向席位 4 与活动子帧席位 3 不一致」；
    - `Q04-A-cursor-without-progress`：`ok=false`，精确报出游标 1 与真实进度 0 冲突；
    - `Q04-valid-advanced-cursor`：`ok=true`，恢复后续跑伤害目标 `[2, 3, 5]` 正常推进；
    - `Q04-A-advanced-cursor-mismatch`：`ok=false`，游标 4 与真实进度 3 冲突。
- **判定结论**：**【通过 (PASS)】**

### B. Q04-B 活动子帧批次归属与完成状态记录
- **行为要求**：
  1. 缺失 `chain_origin_frame_id`、归属指向其他批次值、字段类型为非整数（如字符串）均必须判定 `ok=false`（禁止「有键才检查」）。
  2. 合法子救援恢复后，完成记录必须明确交接 `applied_amount=1`、`result_captured=true`（禁止退化为 `-1` 或 `result_captured=false`）。
  3. 完全防止路径下，完成记录必须明确 `applied_amount=0`、`prevented=true`、`result_captured=true`。
- **复验实测与代码证据**：
  - 在 [`SessionSnapshot._collect_chain_frame_problems()`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd#L609-L630) 中，将 `chain_origin_frame_id`、`chain_base_amount`、`chain_origin_source_seat_id`、`chain_origin_target_seat_id` 设为强制必填项，且用 `_is_integer_value()` 校验类型，与当前调度帧批次强校验一致。
  - 实测 `probe-fix-verification.json`：
    - `Q04-B-missing-owner`：`ok=false`，明确报错「缺少必需归属／上下文字段 chain_origin_frame_id」；
    - `Q04-B-wrong-owner-value`：`ok=false`，明确报错「chain_origin_frame_id 为 99999，与本批 30 不一致」；
    - `Q04-B-wrong-owner-type`：`ok=false`，明确报错「类型非法：30（必须为整数）」；
  - 实测 [test_f4a_chain_conduction.gd](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd) 的 T58-A 断言（第 1610-1613 行）与 T47-B 加强断言（第 521-533 行）：有效恢复完成记录均断言 `result_captured=true`、`applied_amount=1`；完全防止记录明确断言 `applied_amount=0`、`prevented=true`，无任何 `-1` 残留。
- **判定结论**：**【通过 (PASS)】**

### C. Q04-C 实际父子引用关系
- **行为要求**：
  1. 子帧 `parent_frame_id` 指向「现存但错误的原伤害帧」必须拒绝（禁止仅校验父帧 ID 存在）。
  2. 子帧 `parent_frame_id` 指向不存在的帧必须拒绝。
  3. 调度帧 `origin_frame_id` 必须是指向 `DAMAGE` 帧，且调度帧自身实际 `parent_frame_id` 必须等于该原伤害帧 ID。
- **复验实测与代码证据**：
  - 在 [`SessionSnapshot._collect_chain_frame_problems()`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd#L567-L608) 中增加显式拓扑检查：
    - 核验 `int(frame.parent_frame_id) == origin_frame_id`，且原帧类型必须为 `DAMAGE`；
    - 核验 `int(child.parent_frame_id) == frame_id`，若指向原伤害帧则直接报错「活动子帧实际父帧为 27（应为调度帧 30）」。
  - 实测 `probe-fix-verification.json`：
    - `Q04-C-wrong-parent`：`ok=false`，准确拦截现存错误原伤害帧；
    - `Q04-C-parent-missing`：`ok=false`，准确拦截不存在父帧。
- **判定结论**：**【通过 (PASS)】**

### D. Q05 初始救援已捕获资格与固定上下文
- **行为要求**：
  1. 初始 DAMAGE 帧进入实际扣血之后阶段（步骤 5/6/7）必须具备 `chain_qualified`（布尔值）；删除该字段或类型非法必须判定 `ok=false`，不得默认成 `false` 取消传导。
  2. 资格为 `true` 时，`chain_base_amount` 与已提交实际伤害不一致、缺失 `chain_origin_target_seat_id`、`chain_source_seat_id` 不一致、`chain_attribute` 非火雷等均必须判定 `ok=false`。
  3. 严禁从当前角色状态或死亡清理后的连环标记反推补齐上下文。
- **复验实测与代码证据**：
  - [`SessionSnapshot._collect_chain_damage_frame_problems()`](file:///D:/sgs_Project/src/rules/state/session_snapshot.gd#L643-L717) 专门在 `import_snapshot` 阶段扫描扣血后（`DAMAGE_STEPS_AFTER_CAPTURE = [5, 6, 7]`）的非子伤害帧。若无 `chain_qualified` 报错「缺少已捕获的传导资格（不得默认成 false）」；为 true 时严格核对 `applied_amount > 0`、原目标、来源席位、火雷属性及卡牌 ID。
  - 实测 `probe-fix-verification.json`：
    - `Q05-missing-qualification`：`ok=false`；
    - `Q05-qualification-wrong-type`：`ok=false`；
    - `Q05-base-mismatch`：`ok=false`；
    - `Q05-missing-origin-target`：`ok=false`；
    - `Q05-attribute-mismatch`：`ok=false`。
  - 代码中完全没有调用角色当前连环状态或猜测补齐逻辑，彻底根治静默吞传导缺陷。
- **判定结论**：**【通过 (PASS)】**

### E. 正向恢复未被误拒与合法语义保留
- **行为要求**：
  1. 有效初始救援快照（续跑伤害 `[3, 2, 5, 4]`）与有效传导子救援快照（续跑伤害 `[2, 3, 5, 4]`）在新规则对象独立恢复后与不中断对照权威投影一致。
  2. 合法资格 `false`（普通非属性伤害，续跑无传导）可恢复，不强制要求固定上下文。
  3. 完全防止路径（寒冰剑武器替代询问阶段，资格尚未捕获）可恢复，不启动传导。
  4. 初始者已死亡（最初目标已阵亡）的传导子救援快照必须仍可恢复，特别确认「初始者已死亡」不是拒绝理由。
- **复验实测与代码证据**：
  - 实测 `probe-fix-verification.json` 与测试 T58-A / T58-B：
    - `Q04-valid-control`：`ok=true`，续跑伤害 `[2, 3, 5, 4]`；
    - `Q05-valid-control`：`ok=true`，续跑伤害 `[3, 2, 5, 4]`，权威状态投影逐项一致；
    - `Q05-legal-false-normal-damage`：`ok=true`，普通伤害合法 `chain_qualified=false` 恢复后只伤害最初目标，无传导；
    - `Q05-legal-prevention-before-capture`：`ok=true`，寒冰剑询问阶段恢复后正常处理替代效果，不误拒；
    - `Q05-child-frame-not-initial`（最初目标阵亡）：`ok=true`，调度帧保留 `origin_target_seat_id=2`，目标保持阵亡，合法继续推进。
- **判定结论**：**【通过 (PASS)】**

### F. 原子拒绝强度（Atomic Rejection）
- **行为要求**：
  - 对每一种非法快照变体，必须各自独立断言：`ok=false`、`session=null`、`problems` 给出可定位原因、原会话完整指纹逐项不变、原待答请求 ID 与令牌不变，且原待答请求仍可被继续答复。
  - 严禁「全部操作结束后只查一次」。
- **复验实测与代码证据**：
  - 查看 [test_f4a_chain_conduction.gd](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd) 的 `_assert_atomic_rejection()` 辅助函数（第 1458-1492 行）：
    - 每个变体调用时均传入原会话指纹 `fingerprint_before`、`request_id_before`、`token_before`；
    - 校验拒绝后不仅比对指纹与待答请求，还在原会话导出的独立副本上实际执行 `F4A.answer(...)` 证明可答复性；
    - T58-A 与 T58-B 针对每一种非法快照各自单次调用该断言函数，共计覆盖 15 次独立的原子拒绝核查。
- **判定结论**：**【通过 (PASS)】**

### G. 快照与活会话解耦（DeepCopy of local）
- **行为要求**：
  - [`FrameCodecRegistry.serialize()`](file:///D:/sgs_Project/src/rules/settlement/frame_codec_registry.gd#L98-L130) 对 `frame.local` 的值执行深拷贝（`_plain`），杜绝因 GDScript 引用传递导致恢复副本续跑反向污染原会话调度进度。
  - 确认该改动未改变快照 schema 结构。
- **复验实测与代码证据**：
  - 静态审计 [frame_codec_registry.gd](file:///D:/sgs_Project/src/rules/settlement/frame_codec_registry.gd) 第 128 行：`filtered[key_name] = _plain(value)`，递归解包字典与数组，确保导出字典中不包含活对象底层引用；
  - 测试 T58-A 第 1616-1621 行实测断言：恢复副本推进并完成多个传导席位后，原会话的 `original_local["checked_seat_ids"]` 仍为 `[]`，`check_cursor` 仍为 `0`；
  - 快照键名、字段类型均与 `f4a-rule-snapshot-1` 规格严格保持一致，未增减 schema 字段。
- **判定结论**：**【通过 (PASS)】**

### H. 测试套件完整性与断言强度未弱化
- **行为要求**：
  - 既有测试套件中 T46～T57、Q03、T50（五谷池）、T56-A/B/C 等通过条件与断言未被删除或弱化。
  - 本轮正式测试新增 T58-A（114 断言）、T58-B（104 断言），并对 T47-B 补充 4 个完成记录断言。
- **复验实测与代码证据**：
  - 静态扫描确认：`test_f4a_chain_conduction.gd` 中包含完整的 19 个测试函数，无一缺失；
  - 既有 T50 位于 `test_f4a_harvest_pool.gd` 中，该文件 SHA-256 完全在 116 个未变文件之内；
  - 本轮测试统计由修复前的 230 用例 / 3203 断言，严格递增为 232 用例 / 3425 断言（净增 2 用例、222 断言）；
  - T47-B 明确增加了对 `result_captured=true` 与 `applied_amount=0` 的全量检查，无任何断言被注释、删除或弱化。
- **判定结论**：**【通过 (PASS)】**

---

## 四、命令独立复跑真实记录与修复前后对照

Gemini 独立执行了全部 6 项命令，完整记录控制台输出、退出码、脚本错误与资源残留：

### 1. 独立复跑执行汇总表

| 序号 | 验证命令 | 退出码 | 关键控制台输出行 | 脚本错误 | 资源残留 / 诊断 | 结论 |
|---|---|---|---|---|---|---|
| **1** | `<Godot> --headless --path D:\sgs_Project --script res://tools/headless/run_f4a_tests.gd -- <Gemini证据路径>` | **0** | `套件数：25，用例数：232，断言数：3425`<br>`通过用例：232，失败用例：0，失败断言：0`<br>`运行期错误：0`<br>`结论：全部通过` | **0** | ObjectDB: 74142<br>Resources: 41 | **PASS** |
| **2** | `<Godot> --headless --path D:\sgs_Project --script res://tools/headless/run_f3_tests.gd -- <Gemini证据路径>` | **0** | `套件数：18，用例数：177，断言数：2186`<br>`通过用例：177，失败用例：0，失败断言：0`<br>`运行期错误：0`<br>`结论：全部通过` | **0** | ObjectDB: 38663<br>Resources: 40 | **PASS** |
| **3** | `python tools/checks/lint_gdscript_structure.py` | **0** | `FILES=110 LINES=34143 PROBLEMS=0` | **0** | 无 | **PASS** |
| **4** | `python tools/checks/check_gdscript_api.py` | **0** | `FILES=110 PRELOADS=352 PROBLEMS=0` | **0** | 无 | **PASS** |
| **5** | `<Godot> --headless --path D:\sgs_Project --script res://.tools/deepseek-f4a-chain-fix/probe_snapshot_validation_derived.gd` | **0** | `valid_child ok=true`<br>`in_range_cursor ok=false`<br>`missing_child_owner ok=false`<br>`wrong_parent ok=false`<br>`valid_initial ok=true`<br>`missing_initial_qualification ok=false`<br>`ORIGINAL_UNCHANGED true` | **0** | ObjectDB: 2117<br>Resources: 29 | **PASS** |
| **6** | `<Godot> --headless --path D:\sgs_Project --script res://.tools/deepseek-f4a-chain-fix/probe_fix_verification.gd` | **0** | `PROBE_VERIFY_DONE`<br>19 变体与指纹核验全部符合第 5.2 节 | **0** | ObjectDB: 6293<br>Resources: 30 | **PASS** |

> **证据文件确定性哈希**：Gemini 独立运行生成的 `gemini-f4a-evidence.md`（SHA-256 `6ad9eece7fc04bd5382c96bec16e043ce22daef173ee23eddd6896da4f06cb00`）和 `gemini-f3-evidence.md`（SHA-256 `a775bcd6ba9a3764a9c1b580d91d2a7bca4c54ee081d91e88fafe5aa90c9ffae`），与 DeepSeek 最终交付证据逐字节完全一致，证实了测试环境与输出逻辑的严格确定性。

### 2. 原始缺陷修复前后对比（GPT 冻结证据 vs 本轮实测）

| 缺陷场景 | 修复前（GPT 冻结实测，`snapshot-probe-results.json`） | 修复后（Gemini 独立复验实测，`snapshot-probe-results-derived.json`） | 差异性验证结论 |
|---|---|---|---|
| **AUD-F4A-Q04-A**<br>游标 0→4（界限内错位） | **`ok=true`，静默接受**。<br>续跑伤害变为 `[2, 3]`，**严重漏掉席位 5 与 4**。 | **`ok=false`，原子拒绝**。<br>`problems` 准确指明已检查进度 0 与游标 4 冲突、游标席位 4 与活动席位 3 冲突。 | **缺陷已修复**，无法再绕过进度校验。 |
| **AUD-F4A-Q04-B**<br>删除 `chain_origin_frame_id` | **`ok=true`，静默接受**。<br>首个子帧完成记录 `applied_amount=-1`、`result_captured=false`。 | **`ok=false`，原子拒绝**。<br>`problems` 明确指出活动子帧缺少必需归属键 `chain_origin_frame_id`。 | **缺陷已修复**，无法再以破坏归属状态恢复。 |
| **AUD-F4A-Q04-C**<br>父帧指向现存原伤害帧 | **`ok=true`，静默接受**。<br>子帧拓扑错误但因引用存在而被接纳。 | **`ok=false`，原子拒绝**。<br>`problems` 明确指出活动子帧实际父帧为 27（应为调度帧 30）。 | **缺陷已修复**，拓扑父子一致性得以保证。 |
| **AUD-F4A-Q05**<br>删除初始 `chain_qualified` | **`ok=true`，静默接受**。<br>伤害帧进入传导步但缺失资格被默认成 `false`，伤害序列退化为 `[3]`，**传导被静默取消**。 | **`ok=false`，原子拒绝**。<br>`problems` 明确指出伤害帧已进入步骤 7 但缺少已捕获资格 `chain_qualified`（不得默认成 false）。 | **缺陷已修复**，传导资格不再静默丢失。 |

---

## 五、有效快照未被误拒的明确结论

复验方对所有正向合法快照路径进行了遍历核查，确认收紧后的快照校验**没有产生任何误拒（False Positives）**：

1. **有效初始救援快照**：初始属性伤害触发濒死、捕获资格为 `true`，快照恢复后 `ok=true`，续跑准确产生完整的 `[3, 2, 5, 4]` 伤害序列，与无中断对照的权威状态投影 100% 相同。
2. **有效传导子救援快照**：传导过程中任一子伤害触发濒死、调度帧处于 `STEP_WAIT`、活动子帧指向合法席位，快照恢复后 `ok=true`，续跑完成整环结算，完成记录准确交接。
3. **合法非零游标快照**：中间席位结算完毕后（如席位 3 结算完成并阵亡，游标推进至 3、已检查前缀为 `[3, 2, 1]`、活动子席位为 5），快照恢复后 `ok=true`，续跑完整执行后续传导。
4. **合法资格 `false` 快照**：普通（非属性）伤害或未横置受创，捕获资格为 `false`，快照恢复后 `ok=true`，且不要求任何传导固定上下文，续跑不启动传导。
5. **完全防止前置快照**：寒冰剑等武器替代效果在造成伤害时（步骤 3）提出询问，此时尚未捕获资格，快照恢复后 `ok=true`，待答选项保持完整，选择完全防止后正常收尾。
6. **初始者已死亡快照**：最初目标在初始受创后阵亡（`alive=false`），随后传导子伤害触发濒死，快照恢复后 `ok=true`。**确认引擎不读取当前角色的存活状态或死亡清理后的标记来拒绝快照，「初始者已死亡」完全不构成拒绝理由**。

---

## 六、残余风险、未决项与后续工程边界说明

按照任务边界，本轮复验仅闭环解决铁索传导在濒死救援（NEED_INPUT）阶段的最小快照一致性校验，明确以下各项状态不变：

1. **N-2 缺口（GAP-F4A-002，属性伤害完全防止端到端可达性）仍保持开放**：
   - 当前正式牌集中，除寒冰剑（攻击方造成伤害时替代，属初始伤害完全防止）外，传导子伤害被受伤害方防具（如仁王盾免疫黑杀）完全防止在正式牌集仍无法自然端到端触发（传导子伤害的 `cause` 为技能传导，不受仁王盾防御影响）。
   - 本轮 T47-B 依靠测试夹具进行依赖替身验证，T58-B 仅验证了寒冰剑快照，该缺口仍属后续阶段待处理项。
2. **N-6 / F4-L01 缺口（GAP-F4A-006，引擎退出期资源残留）仍保持开放**：
   - F4-A 全量测试退出时残留 74,142 个 ObjectDB 实例及 41 个 Resource；F3 回归测试退出时残留 38,663 个 ObjectDB 实例及 40 个 Resource。
   - 该现象为 Godot 无界面测试环境下的对象生命周期管理缺口，不影响规则状态机判定，维持现状记录，不在本轮处置。
3. **GAP-F4A-001（视为杀 × 方天画戟）与 GAP-F4A-004（答复超时机制）**：状态未变，仍不在 F4-A 闭环范围内。
4. **F4-B 与后续批次严格物理隔离**：
   - 包含活对象处理器（`handler`）的帧快照仍明确拒绝（GAP-F4A-003）；
   - 完整的跨场景 `SessionSnapshot`、控制器装配、落盘记录与回放系统、表现层及整局回归仍严格属于 F4-B/C/F5 范围。
   - **本批次属于 F4-A NEED_INPUT 阶段的规则快照校验缺陷已在此彻底修复，没有任何 NEED_INPUT 校验遗留项推迟至 F4-B。**

---

## 七、复验结论

Gemini 独立复验方针对 DeepSeek 交付的「F4-A／P-009 铁索传导快照校验定向修复」给出明确结论：

> **【复验判定】：通过 (PASS)**
> 
> 1. **改动范围严格受控**：120 个基线文件中，116 个逐字节完全一致，恰好 4 个文件修改，无任何缺失；版本声明常量、牌表与卡牌枚举完全未变。
> 2. **缺陷闭环定位准确**：AUD-F4A-Q04-A、Q04-B、Q04-C 与 AUD-F4A-Q05 对应的全部反例均实现原子拒绝并附带明确诊断，未再出现静默吞传导或遗漏席位现象。
> 3. **合法语义保持完整**：有效快照、合法资格 false、完全防止以及初始者死亡等合法状态均未被误拒。
> 4. **测试断言显著增强**：F4-A 套件测试 100% 通过（25 套件 / 232 用例 / 3425 断言，净增 222 断言），F3 回归测试 100% 通过（18 套件 / 177 用例 / 2186 断言），无任何脚本错误，无任何既有断言弱化。

**特别声明**：本复验报告仅代表对 DeepSeek 定向修复代码与测试的复验通过。根据工程管理原则，Gemini 作为代码复验方，**不自行宣布 F4-A 批次最终验收通过，亦不放行 F4-B、F4-C、F5 及 F6 批次**。本报告提交后，由 GPT 核对验收门禁并呈报需求方做最终验收决策。
