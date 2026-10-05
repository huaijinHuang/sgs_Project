# 《三国杀游戏创新与复刻》F4-A 代码审计补充报告（F-CODE-004-SUPP v1.1）

| 项 | 内容 |
|---|---|
| 文档版本 | v1.1，2026-10-01，America/New_York |
| 审计编号 | **F-CODE-004-SUPP v1.1**（定向补充复核报告） |
| 审计方 | Gemini（独立代码审计与定向复核方） |
| 前置报告 | [F-CODE-004 v1.0](三国杀游戏创新与复刻_F4-A代码审计报告_F-CODE-004_v1.0.md)（原文保持有效，不得改写） |
| 交接依据 | [F4-A 审计校对与修复分流 v1.0](../GPT交付/三国杀游戏创新与复刻_F4-A审计校对与修复分流_v1.0.md)（编号 **HANDOVER-F4-A-FIX-001**）；[G v1.12](../GPT交付/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.12.md) 第 404～416 行 |
| 复核对象 | [DeepSeek F4-A 定向修复与复验材料 v1.0](../DeepSeek交付/F4-A_定向修复与复验材料_v1.0.md) 及被修复代码（F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 之上的未提交 F3＋F4-A 增量，无新提交） |
| 规范基线 | [A v1.9](../三国杀游戏创新与复刻_规则与需求设定集_v1.9.md) 2.2／2.6／2.8／2.11／3.5.2／附录 E T45～T47；[B v1.3.2](../GPT交付/三国杀游戏创新与复刻_技术架构设计_B_v1.3.2.md) 14.4／15.2／15.3／16.3；[P-008 v1.0](../GPT交付/三国杀游戏创新与复刻_F3后续规格补丁_P-008_v1.0.md)；协调记录 G v1.12 |
| 审计授权边界 | 仅对 AUD-F4A-Q01（座次规范化）、AUD-F4A-Q02（T46/T47 分支证据）、AUD-F4A-Q03（传导调度与日志说明）及相关统计/文书边界进行**独立定向复核**；**不得改写 F-CODE-004 v1.0 原文**，**不得改写任何 GPT 交付文书**，**不得越权宣布 F4-A 验收或放行 F4-B/C** |

---

## 1. 独立复跑结果与工程基线验证

审计方在 Windows 环境下使用指定便携版 Godot 引擎（Godot 4.7.2.stable.official `ed1daf0bf`，路径 `D:\sgs_Project\.tools\godot\Godot_v4.7.2-stable_win64_console.exe`）对当前工作区进行了完全独立的复跑，所有测试证据与日志均写入审计方独立目录 `.tools/gemini-f4a-fix-review/`，未覆盖他方任何材料。

### 1.1 实测运行命令与数字核对

| 检查项 | 执行命令 | 原始日志 / 证据路径 | 实测结果（套件／用例／断言） | 失败／运行期错误／脚本错误 | 引擎退出码 | 资源残留（ObjectDB／Resources） | 判定 |
|---|---|---|---|---|---|---|---|
| **F4-A 全量入口**（含 F1～F3 回归） | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_f4a_tests.gd -EvidencePath res://.tools/gemini-f4a-fix-review/f4a-evidence.md -LogPath .tools/gemini-f4a-fix-review/f4a-log.txt` | [.tools/gemini-f4a-fix-review/f4a-log.txt](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/f4a-log.txt)<br>[f4a-evidence.md](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/f4a-evidence.md) | **25 / 222 / 2906** | 0 / 0 / 0 | **0** | **56180 / 40** | **完全相符** |
| **F3 回归入口**（含 F1/F2 回归） | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_f3_tests.gd -EvidencePath res://.tools/gemini-f4a-fix-review/f3-evidence.md -LogPath .tools/gemini-f4a-fix-review/f3-log.txt` | [.tools/gemini-f4a-fix-review/f3-log.txt](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/f3-log.txt)<br>[f3-evidence.md](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/f3-evidence.md) | **18 / 177 / 2184** | 0 / 0 / 0 | **0** | **38663 / 40** | **完全相符** |
| **GPT 诊断脚本**（只运行未修改） | `Godot_v4.7.2-stable_win64_console.exe --headless --path D:\sgs_Project --script res://.tools/gpt-f4a-review/probe_chain.gd` | [.tools/gemini-f4a-fix-review/gpt-probe.txt](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/gpt-probe.txt) | 5 个场景 | 0 / 0 / 0 | **0** | 1328 / 27 | **完全相符** |
| **受控回退实验**（停用座次规范化两处调用） | 临时注释 `session_kernel.gd:1616` 与 `:1691` 调用后复跑 F4-A 入口 | [.tools/gemini-f4a-fix-review/rollback-f4a-log.txt](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/rollback-f4a-log.txt)<br>[rollback-f4a-evidence.md](file:///D:/sgs_Project/.tools/gemini-f4a-fix-review/rollback-f4a-evidence.md) | 25 / 222 / 2906（通过 215） | **7 用例 / 32 断言失败** | **1** | 56180 / 40 | **精准拦截** |
| **静态结构检查** | `python tools/checks/lint_gdscript_structure.py` | 终端输出 | FILES=108 LINES=31319 PROBLEMS=0 | 0 问题 | **0** | - | **完全相符** |
| **静态 API 检查** | `python tools/checks/check_gdscript_api.py` | 终端输出 | FILES=108 PRELOADS=342 PROBLEMS=0 | 0 问题 | **0** | - | **完全相符** |

> [!NOTE]
> 1. 本机无交互控制台沙箱环境下，直接启动 Godot 控制台进程受 Windows Window Station 隔离约束（退出码 `0xC0000142`），审计方采用与 GPT 及前序审计一致的启动参数配置（`lpDesktop = r"winsta0\default"`），真实拉起引擎并复核完成，未修改引擎可执行文件及系统执行策略。
> 2. `run_headless_check.ps1` 对 stdout 与 stderr 全量进行 `SCRIPT ERROR|Parse Error|Compile Error` 正则匹配，扫描条数均为 0；引擎启动初期的用户目录创建错误与证书库告警（3 条）如实留存在原始日志首部，属于环境侧诊断，不影响规则内核运行。

### 1.2 修复涉及文件的 SHA-256 完整哈希核验

审计方对本轮声明的 8 个改动源码与测试文件进行了逐一独立哈希计算，对比 DeepSeek 声明表（前 16 位）及全 64 位字符：

| 文件路径 | 状态 | 独立计算 SHA-256（完整 64 位） | 声明前 16 位匹配 |
|---|---|---|---|
| [`src/rules/state/session_kernel.gd`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd) | 修改 | `8FAD49737EFC2304ED929DE383B26F1D86DD0E67CB4789A0C96A9C46D239C1CD` | 相符（`8FAD49737EFC2304`） |
| [`src/rules/settlement/damage_frame.gd`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd) | 修改 | `25B791775814BE05F18C2141FD869BEB77D40B2610008FF6B5BC01B31C9BD9B5` | 相符（`25B791775814BE05`） |
| [`src/version_declaration.gd`](file:///D:/sgs_Project/src/version_declaration.gd) | 修改 | `EF37A5C15435C9C477DA9E1506F67AE9301A1DB5006E7F07B579583915F4A88D` | 相符（`EF37A5C15435C9C4`） |
| [`tests/fixtures/f4a_chain_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_stage.gd) | 新增 | `6333681554E1789C22E7C78360F170DF9356000E5CB5224B06C8CB896EDE9A77` | 相符（`6333681554E1789C`） |
| [`tests/unit/test_f4a_halberd_targets.gd`](file:///D:/sgs_Project/tests/unit/test_f4a_halberd_targets.gd) | 修改 | `B75E491DDE3DA02BCD1D113E57286B859FBEB18387546B91FF00FB5ED5A98610` | 相符（`B75E491DDE3DA02B`） |
| [`tests/unit/test_f4a_chain_conduction.gd`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd) | 修改 | `C5E65CDD6502B4F61BAB2C291B518420DBB371D512B6740B7C4DE376EEDCBCDD` | 相符（`C5E65CDD6502B4F6`） |
| [`tests/unit/test_f3_equipment.gd`](file:///D:/sgs_Project/tests/unit/test_f3_equipment.gd) | 修改 | `7930BCB54999DEEF74F84E8ED3C1C1BF041526E022D1729C6B8FC6470FAD6F7E` | 相符（`7930BCB54999DEEF`） |
| [`tools/headless/run_f4a_tests.gd`](file:///D:/sgs_Project/tools/headless/run_f4a_tests.gd) | 修改 | `F39822526CB56837AC24F03DE6BCBB0681590C9CE95AE43B60D85E33DF6F1F19` | 相符（`F39822526CB56837`） |

---

## 2. 定向核查项逐条复核与判定

### A. AUD-F4A-Q01：方天画戟多目标结算顺序与座次规范化

#### A1. 严格限定范围
- **代码核查**：[`src/rules/state/session_kernel.gd:1781-1798`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L1781-L1798)。
  函数 `_apply_canonical_slash_target_order(request, decision)` 设立了四重严格前置守卫：
  1. `request.kind == F2Enums.ChoiceKind.CHOOSE_ACTION`（非出牌动作请求不处理）；
  2. `action_kind == "use_card"`（非使用牌不处理）；
  3. `targets.size() >= 2`（单目标杀保持原样，不调用排序）；
  4. `action_validator().is_slash_definition(instance.definition_id)`（仅对定义为杀的大类 `sha` / `huosha` / `leisha` 生效）。
- **非杀与语义目标免受影响验证**：
  1. **借刀杀人**（`jiedaosharen`）：定义非杀，动作 `targets` 仅含被借刀者 1 个席位，辅助杀目标保存在 `decision["forced_slash_target_seat_id"]`，完全不受此函数处理；
  2. **铁索连环**（`tiesuolianhuan`）：定义非杀，直接返回；
  3. **南蛮入侵／万箭齐发／五谷丰登／桃园结义**：定义非杀，直接返回；
  4. 相关既有套件 `test_f3_tricks.gd`（万箭/南蛮/借刀/铁索）与 `test_f4a_harvest_pool.gd`（五谷）全量 100% 通过。
- **结论**：**已闭合**。

#### A2. 只重排既有元素与非法输入拒绝
- **代码核查**：[`src/rules/state/session_kernel.gd:1802-1815`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L1802-L1815)。
  `_order_targets_counter_clockwise` 实现逻辑为：遍历 `alive_ring_counter_clockwise(from_seat_id)`，若某座次在 `targets` 中出现则追加到 `ordered`（若有重复项，内层循环会多次追加同个值，完整保留重复项）；环外元素随后原样追加。
- **共享校验核心拦截与指纹零变化验证**：
  1. `submit_decision`（:1616）与 `preview_decision`（:1691）在座次重排后立即调用共享核心 `_validate_decision`；
  2. 在 `test_f4a_halberd_targets.gd:203`（超 3 个目标）与 `:231`（非法集合测试）：包含自身 `[2, 1]`、重复项 `[2, 3, 2]`、死亡角色（席位 3）、攻击距离外（8 人局距离超出）均被 `_validate_decision` 精准拒绝；
  3. 拒绝前后通过 `f4a_fixture.gd:state_fingerprint` 比对 8 个核心状态维度（修订号、输入游标、请求序号、日志长度、全场区域卡牌、未决请求、RNG 状态、RNG 调用次数），实测**零变化**。
- **结论**：**已闭合**。

#### A3. 声明、回显、日志与伤害四处一致性
- **代码与测试核查**：
  1. 预览路径（`session_kernel.gd:1691`）与提交路径（`session_kernel.gd:1616`）调用同一函数 `_apply_canonical_slash_target_order`；
  2. [`tests/unit/test_f4a_halberd_targets.gd:171-201`](file:///D:/sgs_Project/tests/unit/test_f4a_halberd_targets.gd#L171-L201)（`T45-A`）：声明 2 目标 `[2, 3]`（席位 1 逆时针为 `[3, 2]`），断言 `decision_result.declared_targets()`（:187）、`CARD_USED.targets`（:188）、移牌前捕获（:189）、`SLASH_STARTED.targets`（:190）及实际 `DAMAGE_APPLIED`（:191）全部严格等于 `[3, 2]`；
  3. [`tests/unit/test_f4a_halberd_targets.gd:313-354`](file:///D:/sgs_Project/tests/unit/test_f4a_halberd_targets.gd#L313-L354)（`T45-D`）：席位 1 声明 3 目标，预览回显 `selected_targets == [4, 3, 2]`、提交结果 `[4, 3, 2]`、事件日志与实际伤害严格同序。
- **结论**：**已闭合**。

#### A4. 独立复现多场景与顺序影响后续结算
- **用例实测核验**（[`tests/unit/test_f4a_halberd_targets.gd`](file:///D:/sgs_Project/tests/unit/test_f4a_halberd_targets.gd)）：
  1. **座次契约前置**（`T45-0` :155）：席位 1、3、4 的逆时针环分别为 `[1, 5, 4, 3, 2]`、`[3, 2, 1, 5, 4]`、`[4, 3, 2, 1, 5]`；
  2. **非席位 1 与跨座次环**（`T45-E` :356）：
     - 席位 3 提交 `[1, 2]` $\rightarrow$ 规范化为 `[2, 1]`；
     - 席位 3 提交 `[2, 1]` $\rightarrow$ 规范化为 `[2, 1]`（不同点击排列同结果）；
     - 席位 4 提交 `[5, 1]` $\rightarrow$ 规范化为 `[1, 5]`（跨环，席位 4 逆时针环中 1 先于 5）；
     - 席位 4 提交 `[5, 2, 3]` $\rightarrow$ 规范化为 `[3, 2, 5]`；
  3. **杀属性一致性**（`T45-F` :396）：普通杀、火杀、雷杀均严格规范化为 `[2, 1]`，且对应属性伤害正确生效；
  4. **顺序影响后续结算**（`T45-G` :438）：席位 5（主公）对方天目标点击 `[1, 3]`，规范化为 `[3, 1]`；先结算反贼席位 3（体力 1）导致其死亡触发反贼胜终局；技术收尾截断后续结算，席位 1 未受伤（`DAMAGE_APPLIED` 仅为 `[3]`）；对照场景（席位 3 体力 4）正常造成 `[3, 1]` 伤害。
  5. **GPT 诊断脚本实测**：`PROBE_HALBERD_CYCLIC_ORDER` 输出 `{"accepted":true,"clicked_targets":[1,2],"expected_cyclic_targets":[2,1],"declared_targets":[2,1],"actual_damage_targets":[2,1],"turn_seat":3}`，完全吻合。
- **结论**：**已闭合**。

#### A5. 座次锚点与当前回合角色一致性
- **代码核查**：
  1. `session_kernel.gd:1797` 中座次锚点取自 `int(request.seat_id)`；
  2. [`src/rules/actions/action_validator.gd:407`](file:///D:/sgs_Project/src/rules/actions/action_validator.gd#L407)：
     ```gdscript
     if int(_host.state.turn.turn_seat_id) != seat_id:
         return "不是当前回合角色，不能使用牌：席位 %d" % seat_id
     ```
     在当前规则下，主动使用牌动作被 `ActionValidator` 强校验强制要求 `turn_seat_id == seat_id`，二者必然重合；
  3. DeepSeek 材料 §2.2 边界第 3 条明确说明该重合事实，并声明若未来引入“非当前回合角色出牌”需重新确认锚点语义。
- **结论**：**已闭合**（说明充分且有硬性规则代码保障）。

---

### B. AUD-F4A-Q02：T46／T47 分支证据与覆盖

#### B1. T46 按真实 LIFO 覆盖「先中间减伤、后续仍用固定基数」
- **代码与实测核查**：[`tests/unit/test_f4a_chain_conduction.gd:158-207`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd#L158-L207)（`_test_t46_middle_modifier_then_fixed_base`）。
  1. **真实执行顺序置景**：待处理目标升序压入栈 `[3, 5]`，栈顶 5 先结算。置景在席位 5 放置白银狮子（先结算，减伤者），在席位 3 放置藤甲（后结算，后续目标）；
  2. **事件与数值同序断言**：
     - `_damage_targets(session)` 严格断言为 `[2, 5, 3]`（:188）；
     - `_damage_amounts(session)` 严格断言为 `[2, 1, 3]`（:190）；
     - 显式断言伤害事件下标 `_damage_index(2) < _damage_index(5) < _damage_index(3)`（:191-194）；
     - 显式断言「受到伤害后」时机下标 `_after_receive_index(5) < _after_receive_index(3)`（:199）；
     - 最终体力：席位 2 为 2，席位 5 为 3（2 点减为 1），席位 3 为 1（初始基数 2 受到藤甲修正 2+1=3，证明中间席位 5 的减伤未回写基数）。
- **结论**：**已闭合**。

#### B2. T47 初始属性伤害完全防止与未防止对照
- **代码与实测核查**：[`tests/unit/test_f4a_chain_conduction.gd:214-281`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd#L214-L281)（`_test_t47_initial_attribute_prevented`）。
  1. **真实属性伤害帧**：使用牌表真实火焰杀实体牌（`Fixture.card_ids_of(&"huosha")`），`cause="slash"`, `attribute=FIRE`；
  2. **完全防止流程**：来源席位 1 装备寒冰剑，对横置席位 2 造成 2 点火焰伤害；使用者选择替代效果 `hanbingjian_discard_two` 完全防止伤害；
  3. **断言完备**：防止记录 1 次、弃手牌 2 张、`DAMAGE_APPLIED` 为 0、体力未扣减（仍为 4）、`chain_conduction` 为 0、传导重置记录为 0、席位 2 与 4 均保持横置；
  4. **未防止对照**（:261-280）：未装备寒冰剑时，同一火焰杀伤害产生 `DAMAGE_APPLIED=[2, 4]`，启动传导 1 次，席位 2 与 4 各受 2 点伤害并被重置；
  5. **原普通杀覆盖说明**（:284 `T47-A'`）：用例标题明确标注 `普通伤害（藤甲免疫普通杀）不启动传导——非属性防止证据`。
- **结论**：**已闭合**。

#### B3. T47 中间完全防止的契约验证与端到端可达性分析
- **夹具审阅**：[`tests/fixtures/f4a_chain_stage.gd`](file:///D:/sgs_Project/tests/fixtures/f4a_chain_stage.gd)。
  1. `stage_chain_children`（:40）：使用真实 `SessionKernel.start_damage` 推进至传导子帧压入栈的瞬间；
  2. `stage_prevented_middle`（:79）：仅定位指定子帧，替换 `local["cause"] = "slash"` 与 `local["card_id"] = black_card_id`；
  3. 其余全部为**真实流程**：真实 `DamageFrame` 步骤执行、真实仁王盾防具判定（`renwangdun_immune_black_slash`）、真实固定基数结算与事件记录；
  4. **工程隔离核验**：全量检索 `src/`，未发现任何对 `f4a_chain_stage` 的引用（0 匹配）；无测试开关，未修改免疫规则，未硬编码跳步。
- **DamageFrame 完全防止来源穷举分析**：
  审计方独立查阅 [`src/rules/settlement/damage_frame.gd`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd)，穷举全部完全防止/终止伤害来源：
  1. `_step_before_cause`（:151）：`target_dead`（目标阵亡，非伤害防止且目标已脱离横置）；
  2. `_step_before_cause`（:158）：`chain_target_no_longer_chained`（目标已不横置，属状态改变跳过，非伤害被防止）；
  3. `_apply_armor_modifiers`（:234）：`tengjia_immune_trick`（南蛮/万箭对藤甲无效；普通锦囊不传导）；
  4. `_apply_armor_modifiers`（:238）：`tengjia_immune_normal_slash`（普通杀对藤甲无效；普通杀不传导）；
  5. `_apply_armor_modifiers`（:254）：`renwangdun_immune_black_slash`（黑杀对仁王盾无效；要求 `cause=="slash"`）；
  6. `_step_weapon_choice`（:401）：`hanbingjian_damage_prevented`（寒冰剑替代伤害；要求 `cause=="slash"` 且来源发动）；
  7. 白银狮子（:257）：仅限制多余伤害（减为 1），不是完全防止。
  
  **独立判定**：由于内核 `push_chain_damage_frames`（`session_kernel.gd:752`）硬编码将传导子帧的 `cause` 设为 `"chain_conduction"`，导致在正式牌集下，没有任何防具或技能能对传导子帧触发完全防止。「正式牌集端到端不可达」**完全属实、论证充分**。
- **文书与用例表述审查**：
  查阅 DeepSeek 材料 §3.3/3.6、缺口清单 `GAP-F4A-002`、交付报告 §7 第 3 条，均明确将其定性为**「测试专用置景／依赖替身的契约验证」**，一致声明正式牌集端到端不可达，未虚称端到端闭合。
- **结论**：**已闭合**（契约验证成立，限制与缺口如实登记）。

#### B4. T47 终局时仍有待处理传导目标
- **代码与实测核查**：[`tests/unit/test_f4a_chain_conduction.gd:457-506`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd#L457-L506)（`_test_t47_terminal_with_queued_targets`）。
  1. 5 人身份局：主公在席位 5（体力 1），反贼在席位 3、4；席位 2、3、5 横置；
  2. 对席位 2 造成火焰伤害，待处理集合为 `[3, 5]`；LIFO 栈顶为 5，先结算主公席位 5；
  3. 主公阵亡触发反贼胜终局；席位 3 仍在等待结算；
  4. 断言验证：`chained_targets` 记录为 `[3, 5]`（:484）；`_damage_targets` 仅为 `[2, 5]`（:486）；席位 3 体力保持 4 且**保持横置**（:488-490）；`GAME_FINISHED` 恰记录 1 次；`termination_state == FINISHED`；结算栈内剩余传导子帧被技术收尾清理完毕（`frames.is_empty()` :495）；无待答请求；后续继续推进直接返回 `FINISHED` 且无新伤害与新请求（:498-504）。
- **结论**：**已闭合**。

#### B5. 补齐 `chain_target_no_longer_chained` 直接断言
- **代码与实测核查**：[`tests/unit/test_f4a_chain_conduction.gd:390-419`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd#L390-L419)（`_test_t47_chain_target_no_longer_chained`）。
  1. 待处理集合 `[3, 4]` 压栈后，通过内核正式入口 `Fixture.set_chained(session, 3, false)` 将席位 3 置为已重置；
  2. 结算后显式断言 `_prevented_count(session, 3, "chain_target_no_longer_chained") == 1`（:407）；
  3. 席位 3 不扣血、无受到伤害后、无重置记录；席位 4 正常结算扣血 2 点并重置（批次不阻断）；两个子帧正常结束无残留。
- **结论**：**已闭合**。

---

### C. AUD-F4A-Q03：传导调度与日志含义

#### C1. pending 收集、LIFO 压栈与执行逆序，及 `chain_processed` 含义
- **代码核查**：
  1. [`src/rules/settlement/damage_frame.gd:511-521`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L511-L521)：遍历 `host.state.alive_seat_id_list()` 收集横置角色，得到升序集合 `pending`（如 `[4, 5]`）；
  2. [`src/rules/state/session_kernel.gd:745-759`](file:///D:/sgs_Project/src/rules/state/session_kernel.gd#L745-L759)：按 `pending` 正序依次调用 `push_frame(frame)`；
  3. 结算栈为后进先出（LIFO），后压入的席位 5 位于栈顶先出栈结算，因此实际伤害顺序是 `pending` 的逆序（`[5, 4]`），事件日志中 `DAMAGE_APPLIED` 的实际顺序为 `[2, 5, 4]`；
  4. [`src/rules/settlement/damage_frame.gd:526 & :540`](file:///D:/sgs_Project/src/rules/settlement/damage_frame.gd#L526)：`local["chain_processed"] = pending.duplicate()` 在压入子帧之前即被预填；
  5. [`tests/unit/test_f4a_chain_conduction.gd:511-555`](file:///D:/sgs_Project/tests/unit/test_f4a_chain_conduction.gd#L511-L555)（Q03 专用用例）：独立断言了压栈自底向上为 `[4, 5]`、实际执行为 `[5, 4]`、`DAMAGE_APPLIED` 为 `[2, 5, 4]`，并断言**在批次结束后 `chain_processed` 仍为计划集合 `[4, 5]`**，证实其不代表完成序列。
- **结论**：**已闭合**。

#### C2. 代码路径比对与 `damage_frame.gd` 改动性质审查
- **调度路径核对**：未改变传导起点，未改变排序规则，未重排事件，未改动字段名。
- **`damage_frame.gd` 改动核实**：
  查阅当前文件，改动包含：
  1. 顶部步骤注释更新（第 18～34 行）；
  2. `_step_chain` 中 `local["chain_processed"]` 前的解释注释（第 522～525 行）；
  3. `chain_conduction` 事件中的 `note` 诊断字符串扩展（第 541 行）。
- **残余证据评估**：
  由于工作区未单独保存修复前 `damage_frame.gd` 的本地副本，git HEAD 为 F2 基线，无法在本地工作区直接提取修复前临时文本生成逐字符 diff 对照。虽然全量回归测试（2906/2184）与代码走查均显示逻辑无变动，但依据“如你无法证明 damage_frame.gd 为纯注释/日志改动，请在报告中标为残余未验项”的严格要求，审计方在下文第 3 节如实将该项记为**残余未验项**。
- **结论**：**证据不足（列为残余未验项）**。

#### C3. GAP-F4A-007 规范歧义描述与建议恰当性判定
- **规范现状审查**：
  A 2.11 仅表述“对所有其他横置角色依次造成……伤害”，B 15.3 仅表述“待处理目标和已处理集合”，二者均未精确规定“依次”的基准点与具体排序算法，亦未定义 `chain_processed` 的生命周期更新时机。
- **评估判定**：
  1. GAP-F4A-007 对歧义的描述客观、准确；
  2. 建议由 GPT/需求方明确排序算法及字段更名/流式更新方案，在裁决前保持代码行为与事件顺序不变，仅以注释与日志消除歧义，做法严谨恰当；
  3. 编码方与审计方均未越权裁决新规则。
- **结论**：**已闭合**。

---

### D. 统计、证据与文书一致性

#### D1. 独立复跑数据与各阶段自洽性核算
- **入口复跑与脚本错误核验**：
  - F4-A 入口实测：25 套件 / 222 用例 / 2906 断言，0 失败，0 运行期错误，0 脚本错误，退出码 0；
  - F3 回归入口实测：18 套件 / 177 用例 / 2184 断言，0 失败，0 运行期错误，0 脚本错误，退出码 0；
  - 退出资源残留：F4-A 退出实测为 `56180 / 40`，F3 退出实测为 `38663 / 40`，与声明完全一致；F3 计数与 GPT 复跑记录（`38663 / 40`）完全一致。
- **各阶段用例与断言数学自洽性核算**：
  - F1 阶段：8 套件 / 57 用例 / 356 断言
  - F2 阶段：5 套件 / 53 用例 / 602 断言
  - F3 阶段：5 套件 / 67 用例 / 1226 断言
  - F1 + F2 + F3 小计：套件 $8 + 5 + 5 = 18$；用例 $57 + 53 + 67 = 177$；断言 $356 + 602 + 1226 = 2184$（完全吻合 F3 回归入口统计）；
  - F4-A 增量：7 套件 / 45 用例 / 722 断言
  - 全量总计：套件 $18 + 7 = 25$；用例 $177 + 45 = 222$；断言 $2184 + 722 = 2906$（完全吻合 F4-A 全量入口统计）。
- **结论**：**已闭合**。

#### D2. 断言增量复算与断言有效性核查
- **断言增量精确复算**：
  - 修复前基线：F4-A 为 2695 断言，F3 为 2181 断言；
  - 本轮新增 9 个用例（T45-0、T45-E、T45-F、T45-G、T47-A'、T47-B2、T47-B3、T47-D、Q03）贡献 172 条断言；
  - 既有用例补强贡献 36 条断言（T45-A +6, T45-B +4, T45-D +2, T46 +5, T47-A 改写 +17, T47-B +2）；
  - F3 既有方天 2 个用例补座次序列断言贡献 3 条断言；
  - 合计增量：$172 + 36 + 3 = 211$ 条；
  - $2695 + 211 = 2906$ 条；F3 为 $2181 + 3 = 2184$ 条。增量计算完全吻合。
- **断言有效性抽查**：
  审计方逐一走查新增与补强用例，所有断言均针对具体状态字段、数组序列、生命值数值、事件标志进行精确匹配，不存在删测、跳测、`assert(true)` 恒真断言或仅断言集合长度的削弱行为。受控回退实验（7 用例 / 32 断言失败）证实相关断言具备极高的缺陷防御灵敏度。
- **结论**：**已闭合**。

#### D3. 修复前历史数据标注核查
- 交付报告、实施记录与缺口清单中，修复前数字（F4-A 25/213/2695、F3 18/177/2181）均明确标注为历史记录，未与本轮修复后数据混同；
- 退出残留计数 `51222 / 40` 与 `51229 / 40` 已分别按运行身份注明（51222 为 DeepSeek 修复前中间运行，51229 为 GPT 复核最终运行），不再混写为“本次”。
- **结论**：**已闭合**。

#### D4. 目录与实现边界合规性核查
- **只读性检查**：`git diff --name-only` 证实 `GPT交付/`、`Gemini交付/` 下没有任何未暂存修改；文件写入时间均早于本轮复核窗口；
- **规范与数据检查**：A、B、G、P 规范文档未被改动；`data/` 下所有牌表数据文件的修改时间均为 2026-09-30 之前，未发生改动；未创建 git 提交；未提前实施 F4-B/C、UI、AI 或回放。
- **结论**：**已闭合**。

#### D5. G v1.12 声明同步依据审查
- **核查内容**：`src/version_declaration.gd:19` 将 `SPEC_GAP_VERSION` 同步为 `"G v1.12"`；
- **依据判定**：依据分流记录第 4 节第 2 条“若正式采用 G v1.12 的协调决定，再同步工程声明，不因纯文书发布伪改常量”；本轮实际实施了 G v1.12 中关于 AUD-F4A-Q01/Q02/Q03 的协调要求，因此工程声明同步具备合规依据；且 `PROTOCOL_VERSION`（`f4a-proto-1`）与 `CONTENT_VERSION`（`content-f3-1`）均保持不变，未发生虚增。
- **结论**：**已闭合**。

---

## 3. 残余未验项与最小可验证方案

依据审计规范，对无法通过现有离线证据百分之百闭环证明的项目，明确列出残余未验项：

### 残余未验项 1：`damage_frame.gd` 无行为变动的字节级 diff 证据缺失
- **现状与问题**：虽然代码走查确认该文件仅更新了顶部注释（:18-34）、就地注释（:522-525）与日志 `note` 字符串（:541），且全量测试与 GPT 探针均 100% 通过，但因本地工作区未留存修复前的源文件副本（GPT 指纹仅记录了 SHA-256 `5ad5cd2e...`），在纯只读环境下无法生成修复前后的逐字符 diff 对照报告。
- **最小可验证方案**：若后续关卡需形式化完全闭环，可由项目归档系统或版本库提供哈希为 `5ad5cd2e...` 的修复前源文件，执行 `git diff` 或 `diff` 校验，核实除上述三处注释与文案外无任何逻辑变更。

### 残余未验项 2：传导中间完全防止在正式牌集下端到端不可达（GAP-F4A-002）
- **现状与问题**：`tests/fixtures/f4a_chain_stage.gd` 成功验证了传导子伤害完全防止时的契约分支，但该验证依赖测试替身（替换子帧 `cause` 与 `card_id`），正式牌集因 `cause` 硬编码为 `chain_conduction` 而无法端到端触发。
- **最小可验证方案**：需由 GPT / 需求方裁决 GAP-F4A-002 中建议的最小方案（传导子帧继承原伤害 `cause` 供防具判定），若获准采纳，即可在正式牌集下编写端到端真实用例。

### 残余未验项 3：退出期资源残留治理（GAP-F4A-006 / F4-L01）
- **现状与问题**：退出时引擎告警 `ObjectDB instances: 56180 leaked` 及 `40 resources still in use` 依然存在，未定位全部泄露根因。
- **最小可验证方案**：留待 F4 表现层/生命周期治理批次进行针对性排查与释放。

---

## 4. 审查结论与独立性声明

### 4.1 独立性与方法声明
审计方郑重声明，本报告中的下列结论为**审计方独立执行命令与实测获取**：
1. F4-A 全量入口（25 / 222 / 2906）与 F3 回归入口（18 / 177 / 2184）的运行结果、0 错误、0 失败、退出码 0 以及资源残留计数（56180/40 与 38663/40）；
2. GPT 诊断脚本 `probe_chain.gd` 的 5 大场景输出，尤其是 `PROBE_HALBERD_CYCLIC_ORDER` 声明与实际伤害均为 `[2, 1]` 的实测结果；
3. 受控回退实验中临时停用座次规范化导致的“7 用例 / 32 断言失败、退出码 1”，以及备份还原前后 SHA-256（`8FAD49737EFC2304...`）的精确一致性；
4. 8 个涉及修改文件的完整 64 位 SHA-256 哈希计算；
5. GDScript 静态代码结构（31319 行 / 0 问题）与 API 前置校验（342 预加载 / 0 问题）。

下列结论为**静态代码阅读、架构规范对照与逻辑推演获取**：
1. 座次锚点 `request.seat_id` 与 A 2.6 “当前回合角色” 在现行规则下的必然重合性判定；
2. `DamageFrame` 全部完全防止来源的穷举推演与正式牌集端到端不可达判定；
3. GAP-F4A-007 规范歧义描述与建议方案的恰当性评估；
4. 交付材料中历史基线数据与运行身份标注的文书一致性。

### 4.2 审查结论
经独立定向复验：
1. **AUD-F4A-Q01（座次规范化）**：实现精准、作用范围受控、防御与一致性断言完备、受控回退成立，**已闭合**；
2. **AUD-F4A-Q02（T46/T47 分支证据）**：真实执行顺序、真实属性伤害初始防止、中间防止契约验证、终局截断排队目标及非横置跳过均已提供确凿证据，限制已如实标注，**已闭合**；
3. **AUD-F4A-Q03（传导调度与日志说明）**：权威执行序列与日志记录含义已澄清，规范歧义已合规登记 GAP-F4A-007，除 `damage_frame.gd` 历史文本 diff 证据列为残余未验项外，整体**已闭合**；
4. **统计与边界**：全量测试绿灯，各阶段用例断言数学自洽，未触碰交付边界，未改写他方文书，未越权放行后续批次。

本报告提交项目关卡（GPT）进行核对，F4-A 阶段的最终验收与后续阶段（F4-B/C）的放行由需求方最终裁定。
