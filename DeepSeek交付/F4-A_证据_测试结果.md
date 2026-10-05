# F4-A 证据_测试结果

> ## 固定上下文一致性补修轮（现行版本，2026-10-02）
>
> 下方各历史同步块（CHAIN-FIX-001 轮、P-009 轮）与第 1～4 节数字**原样保留、未改写**；
> 其「现行版本」措辞由本块覆盖。本轮依据
> [HANDOVER-F4-A-CHAIN-FIX-001 v1.1](../GPT交付/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.1.md)
> 补修 **AUD-F4A-Q06**（固定上下文一致性），上一轮 Q04／Q05 成果全部保留。
>
> | 入口 | 命令 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | 脚本错误 | 退出码 | ObjectDB／资源残留 |
> |---|---|---|---|---|---|---|---|---|---|
> | F4-A 全量（含 F1～F3）**本轮修复后** | `godot --headless --path <项目根目录> --script res://tools/headless/run_f4a_tests.gd -- <证据路径>` | 25 | **233** | **3568** | 0 | 0 | 0 | 0 | 82200／41 |
> | F3 回归（含 F1／F2）**本轮修复后** | `godot --headless --path <项目根目录> --script res://tools/headless/run_f3_tests.gd -- <证据路径>` | 18 | 177 | 2186 | 0 | 0 | 0 | 0 | 38663／40 |
> | 结构检查 | 捆绑 Python `tools/checks/lint_gdscript_structure.py` | — | — | `FILES=110 LINES=34534 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
> | API 检查 | 捆绑 Python `tools/checks/check_gdscript_api.py` | — | — | `FILES=110 PRELOADS=352 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
> | Q06 派生复现入口 | `probe_q06_fixed_context_derived.gd`（GPT 原文逐行副本，仅输出路径不同） | — | — | 5 反例 `ok=false`／2 对照 `ok=true`／`original_unchanged=true` | — | — | 0 | 0 | 2374／29 |
> | 冻结指纹核对 | `python .tools/deepseek-f4a-q06-fix/verify_q06_fingerprint.py` | — | — | 120＝118 不变／2 变化／0 缺失；他方（GPT／Gemini）证据与探针 7/7 不变 | — | — | 0 | 0 | 不适用 |
>
> 历史对照（不作本轮结果）：修复前 F4-A 25／232／3425、F3 18／177／2186；本轮净增 **1 用例 +143 断言**
> （T58-C）。所有运行退出码 0，`SCRIPT ERROR／Parse Error／Compile Error` 均为 0；结束时仍有
> `ObjectDB instances were leaked at exit` 与 `resources still in use at exit`（F4-L01，分列报告，
> 不以退出码 0 声称告警消失）。证据目录 `.tools/deepseek-f4a-q06-fix/`
> （命令／退出码／stdout／stderr 见 `execution-results.json`）；逐项见文末第 5 节与
> [F4-A 铁索传导固定上下文一致性补修汇总 v1.0](F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md)。

> ## 快照校验定向修复轮（现行版本，2026-10-01）
>
> 本轮依据 [HANDOVER-F4-A-CHAIN-FIX-001 v1.0](../GPT交付/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.0.md)
> （A v1.10／B v1.3.3 15.3／P-009 v1.0；工程声明 G v1.16、协调记录 G v1.17）做 AUD-F4A-Q04／Q05
> 定向修复。下表为**真实运行**结果；下方 P-009 轮同步块与第 1～3 节的 230／3203、177／2186
> 等数字为**历史轮次身份**，仅作对照。本轮的逐项改动、反例实测与完整哈希见
> [F4-A 铁索传导快照校验定向修复与补验材料 v1.0](F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md)
> 与文末第 4 节。
>
> | 入口 | 命令 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | 脚本错误 | 退出码 | ObjectDB／资源残留 |
> |---|---|---|---|---|---|---|---|---|---|
> | F4-A 全量（含 F1～F3）**修复后** | `godot --headless --path <项目根目录> --script res://tools/headless/run_f4a_tests.gd -- <证据路径>` | 25 | **232** | **3425** | 0 | 0 | 0 | 0 | 74142／41 |
> | F3 回归（含 F1／F2）**修复后** | `godot --headless --path <项目根目录> --script res://tools/headless/run_f3_tests.gd -- <证据路径>` | 18 | 177 | 2186 | 0 | 0 | 0 | 0 | 38663／40 |
> | 结构检查 | 捆绑 Python `tools/checks/lint_gdscript_structure.py` | — | — | `FILES=110 LINES=34143 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
> | API 检查 | 捆绑 Python `tools/checks/check_gdscript_api.py` | — | — | `FILES=110 PRELOADS=352 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
> | GPT 复现入口派生运行 | 见第 4 节（脚本与 GPT 原文逐行相同，仅输出路径不同） | — | — | 4 反例 `ok=false`／2 对照 `ok=true` | — | — | 0 | 0 | 2117／29 |
> | 扩展定向诊断（19 变体 + 1 条指纹断言） | `probe_fix_verification.gd` | — | — | 见补验材料 5.2 | — | — | 0 | 0 | 6293／30 |
>
> 历史对照（不作本轮结果）：修复前 F4-A 25／230／3203、F3 18／177／2186；本轮新增 2 用例 +222 断言
> （T58-A 114、T58-B 104、T47-B 加强 +4）。所有运行退出码 0，`SCRIPT ERROR／Parse Error／Compile Error`
> 均为 0；结束时仍有 `ObjectDB instances were leaked at exit` 与 `resources still in use at exit`
> （F4-L01，分列报告，不以退出码 0 声称告警消失）。证据目录
> `.tools/deepseek-f4a-chain-fix/`（命令／退出码／stdout／stderr 见 `execution-results.json`）。

> ## P-009 定向实施轮（历史轮次，2026-10-01）
>
> 本批次依据 **A v1.10 / B v1.3.3 / G v1.16 / P-009 v1.0（继承 P-008 v1.0）/ F-ARCH-003 v1.0**，
> 授权单据 **HANDOVER-F4-A-CHAIN-IMPL-001 v1.0**。下表为本轮**真实运行**结果；第 1～3 节的
> 222／2906 与 177／2184 等数字是**上一轮（HANDOVER-F4-A-FIX-001）的历史身份**，
> 仅作历史对照，**不是本轮结果**。
>
> | 入口 | 命令 | 套件 | 用例 | 断言 | 失败用例 | 失败断言 | 运行期错误 | SCRIPT/Parse/Compile Error | 引擎退出码 | ObjectDB／资源残留 |
> |---|---|---|---|---|---|---|---|---|---|---|
> | F4-A 全量（F1+F2+F3 回归 + F4-A 新增）**（本轮 P-009）** | `godot --headless --path <项目根目录> --script res://tools/headless/run_f4a_tests.gd` | 25 | **230** | **3203** | 0 | 0 | 0 | 0 | 0 | 63219／41（F4-L01 残留，单独报告） |
> | F3 回归入口（含 F1／F2）**（本轮 P-009）** | `godot --headless --path <项目根目录> --script res://tools/headless/run_f3_tests.gd` | 18 | 177 | **2186** | 0 | 0 | 0 | 0 | 0 | 见 `.tools/f4a-chain/final/f3-run.log` 原始行 |
> | 结构检查 `tools/checks/lint_gdscript_structure.py` **（本轮）** | 捆绑 Python 3 | — | — | — | — | — | — | — | 0 | `FILES=110 LINES=33500 PROBLEMS=0` |
> | API 检查 `tools/checks/check_gdscript_api.py` **（本轮）** | 捆绑 Python 3 | — | — | — | — | — | — | — | 0 | `FILES=110 PRELOADS=352 PROBLEMS=0` |
>
> 原始引擎输出（stdout＋stderr 合并，未改写）：
> - F4-A：`.tools/f4a-chain/final/f4a-run.log`（含对象／资源残留原始行）、`.tools/f4a-chain/final/f4a-run3.log`（写入本文件第 4 节逐用例表的同内容运行）、`.tools/f4a-chain/final/f4a-evidence.md`（引擎生成的逐用例表）
> - F3：`.tools/f4a-chain/final/f3-run.log`、`.tools/f4a-chain/final/f3-evidence.md`
> - 结构／API 检查：`.tools/f4a-chain/lint.log`、`.tools/f4a-chain/api.log`
> - 定向探针（终局／非终局、快照往返与拒绝矩阵、子帧完成结果）：`.tools/f4a-chain/probe-term2.log`、`probe-snap14.log`、`probe-child2.log`
>
> 统计变更解释：本轮 F4-A 由 222／2906 → **230／3203**。用例 +8 来自 T51～T57 定向用例（T51×2、T52、T53、T54×2、T55、T56×3、T57、Q03 等按新规则重写后归并计数：`test_f4a_chain_conduction` 共 17 个用例）；断言 +297 来自按新规则重写与加强 T46／T47／Q03 及新增 T51～T57（**未删测、未跳测、未使用恒真断言**，具体见 [F4-A 铁索传导定向实施与复验材料 v1.0](F4-A_铁索传导定向实施与复验材料_v1.0.md)）。F3 入口 2184 → **2186**（火杀传导用例按新事件契约加强 2 条断言）。
> 引擎退出码均为 0；`tools/checks/run_headless_check.ps1` 的 stdout＋stderr 扫描在本轮日志中未发现 `SCRIPT ERROR`／`Parse Error`／`Compile Error`。结束时引擎仍报 `ObjectDB instances were leaked at exit` 与 `resources still in use at exit`（F4-L01，见规格缺口清单 GAP-F4A-006），按要求分别报告，不以退出码 0 声称告警消失。
> `DeepSeek交付/` 目录对本机 Godot 进程不可写（`FileAccess.open` 返回错误码 12），因此本文件由「引擎输出（原样复制）＋ 映射说明」组成；原始证据未做任何改写。

## 2. 本轮（P-009）引擎生成的逐用例明细

> 以下为 Godot 4.7.2 在**本轮 P-009 工作区**实测生成的逐用例表（25 套件／230 用例／3203 断言，失败 0）；完整原始输出见 `.tools/f4a-chain/final/f4a-evidence.md` 与 `.tools/f4a-chain/final/f4a-run3.log`。
> 原始输出末尾的失败明细为空；本节不再重复粘贴整份引擎输出，逐用例表已在
> `.tools/f4a-chain/final/f4a-evidence.md` 中保留原文（本文件第 3.5 节给出该次运行的
> 摘要行原文）。旧轮（222／2906）的引擎输出原文保留在本文件第 3 节的历史身份材料中。

---

# 3. 历史身份：HANDOVER-F4-A-FIX-001 轮材料（原样保留）

> **历史说明**：本节为**上一轮**（A v1.9／B v1.3.2／G v1.12／P-008 v1.0，
> HANDOVER-F4-A-FIX-001）的原始证据与映射，**原样保留、未改写**；其中的 222／2906、
> 177／2184 等数字只作历史对照，**不是本轮 P-009 结果**。
> 其内部的「1／2／3／4」小节编号属于该历史材料自身的编号体系，与本文件第 1～5 节无关。

### 3.1 执行命令与实测结果（历史）

| 项 | 内容 |
|---|---|
| 批次 | F4-A「规则补丁与统一交互」（HANDOVER-F4-A-001）；定向修复 HANDOVER-F4-A-FIX-001 |
| 日期 | 2026-10-01，America/New_York |
| 引擎 | Godot 4.7.2-stable |
| 工程声明 | A v1.9 / B v1.3.2 / **G v1.12** / P-008 v1.0；协议版本 `f4a-proto-1`；内容版本 `content-f3-1` |
| 工作区身份 | F2 HEAD `3819788cb23be6084d78c911f7067be580bc8967` 上的未提交工作区（F3 已验收增量 + F4-A 增量） |
| 口径 | 本节同时列出**定向修复后**与**修复前**的统计；两者不是同一次运行，逐项材料见 [F4-A 定向修复与复验材料 v1.0](F4-A_定向修复与复验材料_v1.0.md) |

```text
# F4-A 全量（F1 + F2 + F3 回归 + F4-A 新增）—— 定向修复后
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 `
  -Script res://tools/headless/run_f4a_tests.gd `
  -EvidencePath res://.tools/dsh-f4a-fix/final-f4a-evidence.md `
  -LogPath .tools/dsh-f4a-fix/final-f4a-log.txt

# F3 回归入口（含 F1 / F2）—— 定向修复后
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 `
  -Script res://tools/headless/run_f3_tests.gd `
  -EvidencePath res://.tools/dsh-f4a-fix/final-f3-evidence.md `
  -LogPath .tools/dsh-f4a-fix/final-f3-log.txt

# 修复前历史入口（同一包装脚本，证据见 .tools/f4a/，本轮未覆盖）
  -EvidencePath res://.tools/f4a/f4a-evidence-final.md   -LogPath .tools/f4a/final-f4a-log.txt
  -EvidencePath res://.tools/f4a/final-f3-regression-evidence.md -LogPath .tools/f4a/final-f3-regression-log.txt
```

| 入口 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | SCRIPT ERROR / Parse Error / Compile Error | 退出码 | ObjectDB／资源残留 |
|---|---|---|---|---|---|---|---|---|
| F4-A 全量（定向修复后） | 25 | 222 | 2906 | 0 | 0 | 0 | 0 | 56180／40 |
| F3 回归（定向修复后） | 18 | 177 | 2184 | 0 | 0 | 0 | 0 | 38663／40 |
| F4-A 全量（修复前，历史） | 25 | 213 | 2695 | 0 | 0 | 0 | 0 | 51229／40（GPT 复跑记录） |
| F3 回归（修复前，历史） | 18 | 177 | 2181 | 0 | 0 | 0 | 0 | 见 `.tools/f4a/final-f3-regression-log.txt` |
| 实施前基线（改动前 F3，历史） | 18 | 177 | 2163 | 0 | 0 | 0 | 0 | 见 `.tools/f4a/baseline-f3-log.txt` |
| 受控回退实验（临时停用座次规范化；**仅作对照，不作结果**） | 25 | 222 | 2906 | 7 用例／32 断言 | 0 | 0 | **1** | 56180／40 |

- 包装脚本 `tools/checks/run_headless_check.ps1` 同时扫描 **stdout＋stderr** 的 `SCRIPT ERROR`／`Parse Error`／`Compile Error`；定向修复后两次运行均为 0 条，退出码均 0。本机执行策略默认拒绝未签名脚本，故以 `-ExecutionPolicy Bypass` 运行**同一脚本**（未修改脚本）。
- 统计变更解释：F4-A 新增 9 个用例（T45-0／E／F／G、T47-A'／B2／B3／D、Q03，共 172 条断言），既有用例补强（T45-A +6、T45-B +4、T45-D +2、T46 +5、T47-A 改写 +17、T47-B +2；F3 方天 2 个用例 +3）→ 2695→2906；F3 入口 2181→2184（+3）。**未删测、未跳测、未使用恒真断言**。
- 分批回归明细（同一次 F3 回归入口运行）：F1 8 套件／57 用例／356 断言；F2 5 套件／53 用例／602 断言；F3 5 套件／67 用例／1226 断言；合计 18／177／2184。
- 原始引擎输出（引擎生成、未改写）：`.tools/dsh-f4a-fix/final-f4a-evidence.md`（本轮 222 用例逐用例表）、`.tools/dsh-f4a-fix/final-f4a-log.txt`、`final-f3-evidence.md`、`final-f3-log.txt`；修复前历史输出 `.tools/f4a/f4a-evidence-final.md`、`.tools/f4a/final-f4a-log.txt`、`.tools/f4a/final-f3-regression-evidence.md`、`.tools/f4a/final-f3-regression-log.txt`（**未覆盖**）。
- 说明：`DeepSeek交付/` 目录对本机引擎进程不可写（`FileAccess.open` 返回错误码 12），因此本文件由「引擎输出（原样复制）」＋「映射说明」组成；原始证据未做任何改写。

### 3.2 检查 ID → 用例 → 命令／证据路径 → 实际结果（历史）

命令均为上表 F4-A 全量入口；证据路径为 `.tools/dsh-f4a-fix/final-f4a-evidence.md`（逐用例表）与对应日志。

| 检查 ID | 用例（套件 / 用例名） | 实际结果 |
|---|---|---|
| T43 | `test_f4a_judgment_no_result`：T43-A 乐不思蜀、T43-B 兵粮寸断、T43-C 闪电 | 通过（各 1 次 `judgment_no_result`／NO_RESULT／DECK_EXHAUSTED；0 翻牌、0 判定生效、0 阶段跳过、0 伤害、闪电不传且 0 传递事件、无虚假移牌） |
| T44 | `test_f4a_judgment_no_result`：T44-A 八卦阵无结果、T44-B 主牌空弃牌非空 | 通过（无虚拟闪、无 `SLASH_DODGED`，继续正常闪响应；对照场景重洗后正常翻牌且花色取自实际翻出牌） |
| T45 | `test_f4a_halberd_targets`：T45-0 座次契约、T45-A 1／2／3 目标、T45-B 自身／重复／死亡／第四目标、T45-C 范围外与非最后手牌、T45-D 预览与提交同源、T45-E 非席位 1／跨环／不同点击排列、T45-F 普通／火／雷杀一致、T45-G 顺序影响后续结算 | 通过（声明／移牌前捕获／`SLASH_STARTED`／预览回显／实际伤害顺序四处一致并按逆时针座次规范化；0 次自动补齐；非法集合拒绝且状态指纹完全不变；顺序改变时终局截断后续目标） |
| F4-I02 | 同 T45-0～G | 通过（生成／预览／提交共用同一目标数量、范围、存活、非本人与去重校验，且预览与提交同序列） |
| T46 | `test_f4a_chain_conduction`：T46 先中间减伤、后续仍按固定基数 | 通过（真实顺序 `[2,5,3]`：初始 2 点、白银狮子减为 1、后续藤甲按固定基数 2+1=3；事件顺序与数值逐项断言；1 次传导、不二次传导、全部重置） |
| T47 | `T47-A 真实属性伤害完全防止（含未防止对照）`、`T47-A' 普通伤害不传导`、`T47-B 中间局部修正不阻断`、`T47-B2 中间完全防止契约验证`、`T47-B3 目标已不横置`、`T47-C 传导中终局`、`T47-D 终局时仍有待处理目标` | 通过（真实火焰杀被寒冰剑完全防止时 0 扣血／0 传导／0 重置且保持横置，未防止对照传导 `[2,4]`；T47-B2 为**测试置景契约验证**（非正式牌集端到端）：仍横置、0 扣血／0 受到伤害后／0 重置、后续按固定基数 2；`chain_target_no_longer_chained` 命中 1 次且不阻断；终局（含待处理 `[3,5]`）清栈、1 次 `GAME_FINISHED`、未结算者不受伤不重置、终局后 0 伤害 0 请求） |
| Q03（说明） | `test_f4a_chain_conduction`：Q03 pending／压栈顺序／实际 LIFO 与 `chain_processed` 含义 | 通过（`chain_pending`＝`chain_processed`＝`[4,5]`（压栈前预填的计划集合）、帧栈自底向上 `[4,5]`、实际 `DAMAGE_APPLIED=[2,5,4]`；未重排事件、未改变调度） |
| T48 | `test_f4a_dual_sword`：T48-A～E | 通过（不发动时 0 次目标询问；目标请求 `can_pass=false`；伪造 pass／空选项／错误席位／空弃／候选外／超量全部拒绝且零副作用；弃牌恰一张；技能先于闪；未答复保持等待） |
| F4-I03 | 同 T48-A～E | 通过 |
| T49 | `test_f4a_harvest_pool`：T49-A 池身份与非最小 ID、T49-B 外来／已取牌、T49-C 清理恰一次 | 通过（`pool_id>0`、5 名成员逐张标签一致且均在处理区；候选等于池剩余；非最小 ID 被执行并记录；外来处理区牌与已取得牌拒绝且零副作用；清池幂等、标签全清、池一致性 0 问题） |
| T50 | `test_f4a_harvest_pool`：T50-A 抵消不问选牌、T50-B 保存恢复、T50-C 冲突拒绝 | 通过（被抵消目标不询问且其亮出牌恰 1 张进入弃牌堆；新规则对象恢复后请求 ID／序号／席位／令牌／候选／数量约束／池状态／修订与计数器与对照一致，后续 5 次选牌轨迹与清理结果逐项一致；6 类篡改快照全部拒绝且不返回半载入对象、原会话不变） |
| F4-I01 | 同 T49／T50 | 通过 |
| F4-I04 | `test_f4a_input_protocol`：F4-I04-A～F | 通过（请求携带会话／协议／白名单且投影不含内部令牌；跨会话／协议不匹配／未来修订／修订字段冲突／白名单外字段／客户端指定序号／旧请求 ID／错误席位／重复提交／依赖已变全部零副作用拒绝；成功提交输入序号由权威端 +1） |
| F4-I05 | `F4-I05 白名单完整性` + T45-D／T48 实际请求 | 通过（6 个 `ChoiceKind` 均有显式 payload 白名单；预览与提交复用同一无副作用核心） |
| F4-R01（F4-A 部分） | `test_f4a_frame_codec`：DEF-04-A～E + T50-B／C | 通过（帧往返字段一致；未知类型／schema／版本／含活对象状态的帧拒绝） |
| DEF-04 | 同 F4-R01 | 通过（`EFFECT_CHOICE=12`、稳定 token、`EFFECT_CHOICE.v1`；清除 PHASE 借用；既有序号未重排；全部帧类型均有 schema 与重建脚本） |

### 3.3 原始证据（引擎输出，原样保留，历史）

> 以下为 Godot 4.7.2 定向修复后实测生成的逐用例表（F4-A 新增 45 个用例）与总结部分；完整 222 用例表（含 F1／F2／F3 回归 177 行）见 `.tools/dsh-f4a-fix/final-f4a-evidence.md`。本次失败明细为空（0 失败）。

```text
引擎版本：4.7.2-stable (official)
生成入口：godot --headless --path <项目根目录> --script res://tools/headless/run_f4a_tests.gd
内容版本：content-f3-1
协议版本：f4a-proto-1
缺口依据：G v1.12

# F4-A「规则补丁与统一交互」测试结果证据（含 F1/F2/F3 全量回归）

- 依据：A v1.9（2.6/2.10/2.11/3.3/3.5.1/附录 E T43～T50）/ B v1.3.2（第 15/16 章）/ G v1.12 / P-008 v1.0 / F-ARCH-002-SUPP v1.1
- 执行命令：godot --headless --path <项目根目录> --script res://tools/headless/run_f4a_tests.gd
- 结果：全部通过
- 套件数：25
- 用例数：222（通过 222，失败 0）
- 断言数：2906（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）
```

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f4a_judgment_no_result | T43-A：两堆皆空时乐不思蜀判定无结果，不跳过出牌阶段 | 18 | 通过 |
| test_f4a_judgment_no_result | T43-B：两堆皆空时兵粮寸断判定无结果，不跳过摸牌阶段 | 16 | 通过 |
| test_f4a_judgment_no_result | T43-C：两堆皆空时闪电判定无结果，不造成伤害也不传递 | 24 | 通过 |
| test_f4a_judgment_no_result | T44-A：两堆皆空时八卦阵判定无结果，不获得虚拟闪并继续正常闪响应 | 16 | 通过 |
| test_f4a_judgment_no_result | T44-B：主牌堆空而弃牌堆非空时先重洗，再正常判定 | 14 | 通过 |
| test_f4a_halberd_targets | T45-0：逆时针座次契约（内核既有座次查询前置） | 3 | 通过 |
| test_f4a_halberd_targets | T45-A：最后手牌杀按使用者声明 1／2／3 个目标结算且不自动补齐（F4-I02） | 39 | 通过 |
| test_f4a_halberd_targets | T45-B：自身／重复／死亡／第四目标拒绝且零副作用 | 25 | 通过 |
| test_f4a_halberd_targets | T45-C：范围外目标与非最后手牌多目标拒绝 | 17 | 通过 |
| test_f4a_halberd_targets | T45-D：预览与提交共用目标校验且预览无副作用（B 16.3） | 14 | 通过 |
| test_f4a_halberd_targets | T45-E：非席位 1／跨环／不同点击排列的杀多目标座次规范化（AUD-F4A-Q01） | 54 | 通过 |
| test_f4a_halberd_targets | T45-F：普通／火／雷杀多目标规范化一致且属性正确 | 30 | 通过 |
| test_f4a_halberd_targets | T45-G：结算顺序改变后续结算（终局截断后续目标；A 2.6 第 5 步 / B 14.4） | 22 | 通过 |
| test_f4a_chain_conduction | T46：先中间减伤、后续仍按固定基数（真实结算顺序 + 事件顺序与数值） | 22 | 通过 |
| test_f4a_chain_conduction | T47-A：真实属性伤害被完全防止时不启动传导也不重置（含未防止对照） | 25 | 通过 |
| test_f4a_chain_conduction | T47-A'：普通伤害（藤甲免疫普通杀）不启动传导——非属性防止证据 | 8 | 通过 |
| test_f4a_chain_conduction | T47-B：中间局部修正不阻断后续，完全防止的子目标不阻断原批次 | 13 | 通过 |
| test_f4a_chain_conduction | T47-B2：传导中间目标被完全防止（测试置景契约验证，非正式牌集端到端） | 16 | 通过 |
| test_f4a_chain_conduction | T47-B3：传导子帧目标已不横置时跳过且不阻断后续（chain_target_no_longer_chained） | 10 | 通过 |
| test_f4a_chain_conduction | T47-C：传导中终局立即停止后续牌效并完成技术收尾（B 14.4） | 9 | 通过 |
| test_f4a_chain_conduction | T47-D：终局时仍有待处理传导目标，未结算者不受伤且不重置 | 18 | 通过 |
| test_f4a_chain_conduction | Q03：pending／压栈顺序／实际 LIFO 执行顺序与 chain_processed 含义校对 | 11 | 通过 |
| test_f4a_dual_sword | T48-A：使用者不发动时不得向目标发任何询问 | 12 | 通过 |
| test_f4a_dual_sword | T48-B：目标二选一 can_pass=false，伪造 pass 与空选项被拒绝且零副作用 | 17 | 通过 |
| test_f4a_dual_sword | T48-C：无手牌目标只有摸牌选项，禁止空弃与弃牌分支 | 11 | 通过 |
| test_f4a_dual_sword | T48-D：显式摸牌选项、先技能后闪且未答复保持等待 | 13 | 通过 |
| test_f4a_dual_sword | T48-E：选择弃牌时必须恰弃一张且不可空弃或选候选外的牌 | 22 | 通过 |
| test_f4a_harvest_pool | T50-A：被有效抵消的目标不询问选牌 | 17 | 通过 |
| test_f4a_harvest_pool | T49-A：专属池唯一、标签一致，当前目标可选非最小 ID 并被执行 | 28 | 通过 |
| test_f4a_harvest_pool | T49-B：外来处理区牌与已取得的牌被拒绝且零副作用 | 14 | 通过 |
| test_f4a_harvest_pool | T49-C：剩余亮出牌清理恰好一次并清除标签 | 16 | 通过 |
| test_f4a_harvest_pool | T50-B：等待选牌时保存并在新规则对象中恢复，续跑结果与未中断一致 | 34 | 通过 |
| test_f4a_harvest_pool | T50-C：池成员／标签／区域冲突的快照必须被拒绝且不返回半载入对象 | 12 | 通过 |
| test_f4a_input_protocol | F4-I04-A：请求携带会话 ID／协议版本／payload 白名单 | 10 | 通过 |
| test_f4a_input_protocol | F4-I04-B：跨会话与协议不匹配必须拒绝且零副作用 | 6 | 通过 |
| test_f4a_input_protocol | F4-I04-C：未来修订与 based_on_revision／revision 冲突必须拒绝 | 8 | 通过 |
| test_f4a_input_protocol | F4-I04-D：白名单外字段与客户端指定权威序号必须拒绝 | 6 | 通过 |
| test_f4a_input_protocol | F4-I04-E：重复提交、旧请求 ID、错误席位与依赖已变必须零副作用拒绝 | 9 | 通过 |
| test_f4a_input_protocol | F4-I04-F：输入序号由权威端分配，预览无副作用且与提交同源 | 7 | 通过 |
| test_f4a_input_protocol | F4-I05：请求种类覆盖（选将未实现不计）与白名单完整性 | 13 | 通过 |
| test_f4a_frame_codec | DEF-04-A：EFFECT_CHOICE 为独立枚举且不再借用 PHASE，既有序号不变 | 15 | 通过 |
| test_f4a_frame_codec | DEF-04-B：EFFECT_CHOICE 帧导出／独立重建往返一致 | 15 | 通过 |
| test_f4a_frame_codec | DEF-04-C：未知类型与 schema 冲突必须拒绝 | 6 | 通过 |
| test_f4a_frame_codec | DEF-04-D：含无法重建的活对象状态的帧必须明确拒绝（不伪造状态） | 4 | 通过 |
| test_f4a_frame_codec | DEF-04-E：白名单内每个帧类型都有 schema 与重建脚本 | 3 | 通过 |

```text
失败明细：（空）

结论：全部通过
```

#### 3.3.1 修复前原始证据（历史，未改写）

```text
# 修复前 F4-A 全量（证据文件 .tools/f4a/f4a-evidence-final.md）
- 套件数：25
- 用例数：213（通过 213，失败 0）
- 断言数：2695（失败 0）
- 运行期错误：0
修复前 F4-A 新增用例逐用例表（36 行）见 .tools/f4a/f4a-evidence-final.md 与 GPT 复核材料。
```

#### 3.3.2 受控回退实验（对照，不作结果）

```text
# 临时停用 session_kernel 的两处座次规范化调用（其余不变）
套件数：25，用例数：222，断言数：2906
通过用例：215，失败用例：7，失败断言：32
运行期错误：0
结论：存在失败（引擎退出码 1）
失败用例：test_f3_equipment 2 个方天用例、T45-A、T45-D、T45-E、T45-F、T45-G
还原后 session_kernel.gd SHA-256 与备份一致（8FAD49737EFC2304…），随后全量恢复 0 失败。
证据：.tools/dsh-f4a-fix/prefix-repro-evidence2.md、prefix-repro-log2.txt、prefix-restore-hashes.txt
```

### 3.4 资源与环境告警（与结论分开记录，历史）

```text
# 定向修复后 F4-A 入口（.tools/dsh-f4a-fix/final-f4a-log.txt）
ERROR: Could not create directory: 'C:/Users/junxu/AppData/Roaming/Godot/app_userdata'.
ERROR: Error attempting to create data dir: C:/Users/junxu/AppData/Roaming/Godot/app_userdata/sgs_rule_kernel.
ERROR: Failed to read the root certificate store.
WARNING: 56180 ObjectDB instances were leaked at exit (run with `--verbose` for details).
ERROR: 40 resources still in use at exit (run with `--verbose` for details).

# 定向修复后 F3 入口（.tools/dsh-f4a-fix/final-f3-log.txt）
WARNING: 38663 ObjectDB instances were leaked at exit (run with `--verbose` for details).
ERROR: 40 resources still in use at exit (run with `--verbose` for details).
```

- 上述告警在**退出码 0、0 失败、0 脚本错误**的同时出现；计数上升与本轮新增 9 个用例各自新建会话／帧直接相关，但未定位全部原因，不把残留全部归因于运行环境，也不把退出码 0 表述为没有退出错误日志。
- `Could not create directory …/Godot/app_userdata` 与 `Error attempting to create data dir` 来自本会话的 DSH 文件沙箱（工作区外不可写）；`Failed to read the root certificate store.` 为既有环境诊断。三者均在规则代码运行之前出现，不计入脚本错误，也不据此宣称「无任何告警」。
- 归因与治理按 B 16.9 / F4-L01 交 F4 生命周期批次（重复开局／读档／退出实验与内存趋势）。
- 未修改包装脚本或引擎配置来规避上述告警。

---

## 3.5 本轮（P-009）原始引擎输出摘要与资源告警

> 以下为**本轮 P-009 工作区**真实运行的原始 stdout 摘要（原文摘录，未改写）；完整输出见
> `.tools/f4a-chain/final/f4a-run.log`、`.tools/f4a-chain/final/f4a-run3.log`、
> `.tools/f4a-chain/final/f3-run.log`。

```text
# F4-A 全量入口（.tools/f4a-chain/final/f4a-run3.log）
=== F4-A「规则补丁与统一交互」· 无界面测试入口（含 F1/F2/F3 全量回归）===
引擎版本：4.7.2-stable (official)
规则依据：A v1.10
架构依据：B v1.3.3
缺口依据：G v1.16
补丁依据：P-009 v1.0
当前批次：F4-A 规则补丁与统一交互
内容版本：content-f3-1
协议版本：f4a-proto-1
---- F1 回归 ----
---- F2 黄金路径回归 ----
---- F3 卡牌与机制全量回归 ----
---- F4-A 规则补丁与统一交互 ----
套件数：25，用例数：230，断言数：3203
通过用例：230，失败用例：0，失败断言：0
运行期错误：0
证据文件：.tools/f4a-chain/final/f4a-evidence.md
结论：全部通过
# 引擎退出码：0；stderr 中无 SCRIPT ERROR / Parse Error / Compile Error
# stderr 告警（F4-L01，单独报告，不改写为「无告警」）：
WARNING: 63219 ObjectDB instances were leaked at exit (run with `--verbose` for details).
ERROR: 41 resources still in use at exit (run with `--verbose` for details).
```

```text
# F3 回归入口（.tools/f4a-chain/final/f3-run.log）
套件数：18，用例数：177，断言数：2186
通过用例：177，失败用例：0，失败断言：0
运行期错误：0
证据文件：.tools/f4a-chain/final/f3-evidence.md
结论：全部通过
# 引擎退出码：0
```

```text
# 结构检查（.tools/f4a-chain/lint.log）
FILES=110 LINES=33462 PROBLEMS=0
# 退出码 0

# API 检查（.tools/f4a-chain/api.log）
FILES=110 PRELOADS=352 PROBLEMS=0
# 退出码 0
```

### 3.5.1 本轮逐用例明细（引擎生成，原文保留）

> 完整逐用例表（25 套件 / 230 用例 / 3203 断言，失败 0）由引擎写入
> `.tools/f4a-chain/final/f4a-evidence.md`（同内容副本
> [.tools/f4a-chain/final/f4a-run3.log](.tools/f4a-chain/final/f4a-run3.log) 的控制台输出）。
> 本节只列出与 P-009 直接相关的用例断言数，完整表以该文件为准（避免人工转录失真）。

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f4a_chain_conduction | T46：新检查环下的固定基数与独立修正 | 51 | 通过 |
| test_f4a_chain_conduction | T47-A：初始伤害被完全防止时不启动传导（真实寒冰剑＋对照） | 30 | 通过 |
| test_f4a_chain_conduction | T47-A'：普通伤害从不传导 | 9 | 通过 |
| test_f4a_chain_conduction | T47-B：中途完全防止不中断（阶段夹具契约验证） | 29 | 通过 |
| test_f4a_chain_conduction | T47-C：中途终局立即停止后续传导 | 20 | 通过 |
| test_f4a_chain_conduction | T51：五人局按锚点 3 的完整逆时针环 | 26 | 通过 |
| test_f4a_chain_conduction | T51：八人局跨环对照 | 9 | 通过 |
| test_f4a_chain_conduction | T52：最初目标阵亡且未终局继续传导 | 22 | 通过 |
| test_f4a_chain_conduction | T53：中途阵亡且未终局、锚点保留原席位 | 20 | 通过 |
| test_f4a_chain_conduction | T54：两组固定基数例证与白银狮子 | 25 | 通过 |
| test_f4a_chain_conduction | T54：酒不重复增伤 | 19 | 通过 |
| test_f4a_chain_conduction | T55：到达时实时检查连环状态（阶段夹具） | 18 | 通过 |
| test_f4a_chain_conduction | T56：初始救援等待中保存恢复 | 19 | 通过 |
| test_f4a_chain_conduction | T56：传导子救援等待中保存恢复（含初始者已死亡） | 25 | 通过 |
| test_f4a_chain_conduction | T56：篡改快照原子拒绝且原会话不变 | 20 | 通过 |
| test_f4a_chain_conduction | T57：初始／中途 × 终局／非终局四组合 | 47 | 通过 |
| test_f4a_chain_conduction | Q03：真实进度而非计划集合（旧 LIFO 断言已按新规则重写） | 34 | 通过 |
| test_f4a_frame_codec | DEF-04-A～E（含 CHAIN_CONDUCTION 类型与 schema 断言） | — | 通过 |
| test_f3_basic_cards | 火杀属性伤害传导给其他横置角色并各自重置（按新事件契约加强） | — | 通过 |

- 本套件合计 17 用例 / 423 断言（`test_f4a_chain_conduction`），全部通过。
- 断言数变化解释：F4-A 由 222／2906 → **230／3203**；用例 +8（T51×2、T52、T53、T54×2、T55、T56×3、T57、Q03 等按新规则重写后的净计数）；F3 入口 2184 → **2186**（火杀传导用例加强）。未删测、未跳测、未使用恒真断言。

## 4. 快照校验定向修复轮（HANDOVER-F4-A-CHAIN-FIX-001）实测证据

### 4.1 真实运行结果（本轮，修复后）

| 入口 | 命令 | 套件 | 用例 | 断言 | 失败用例 | 失败断言 | 运行期错误 | SCRIPT/Parse/Compile Error | 退出码 | ObjectDB／资源残留 |
|---|---|---|---|---|---|---|---|---|---|---|
| F4-A 全量（含 F1～F3） | `godot --headless --path <项目根目录> --script res://tools/headless/run_f4a_tests.gd -- <证据路径>` | 25 | **232** | **3425** | 0 | 0 | 0 | 0 | 0 | 74142／41 |
| F3 回归（含 F1／F2） | `godot --headless --path <项目根目录> --script res://tools/headless/run_f3_tests.gd -- <证据路径>` | 18 | 177 | **2186** | 0 | 0 | 0 | 0 | 0 | 38663／40 |
| GPT 复现入口派生副本 | `godot --headless --path <项目根目录> --script res://.tools/deepseek-f4a-chain-fix/probe_snapshot_validation_derived.gd` | — | — | 不计入正式断言 | — | — | 0 | 0 | 0 | 2117／29 |
| 扩展定向诊断（19 变体 + 1 条指纹断言） | `godot --headless --path <项目根目录> --script res://.tools/deepseek-f4a-chain-fix/probe_fix_verification.gd` | — | — | 不计入正式断言 | — | — | 0 | 0 | 0 | 6293／30 |
| 只读状态导出诊断 | `godot --headless --path <项目根目录> --script res://.tools/deepseek-f4a-chain-fix/probe_state_dump.gd` | — | — | 不计入正式断言 | — | — | 0 | 0 | 0 | 2650／30 |
| 结构检查 | `python tools/checks/lint_gdscript_structure.py` | — | — | `FILES=110 LINES=34143 PROBLEMS=0` | — | — | — | 0 | 0 | 不适用 |
| API 检查 | `python tools/checks/check_gdscript_api.py` | — | — | `FILES=110 PRELOADS=352 PROBLEMS=0` | — | — | — | 0 | 0 | 不适用 |

修复前历史对照：F4-A 25／230／3203（ObjectDB 63219／41）、F3 18／177／2186（38663／40）。
本轮断言净增 +222：T58-A 114、T58-B 104、T47-B 加强 +4（**未删测、未跳测、未弱化既有断言**）。

### 4.2 本轮新增／加强用例（引擎生成逐用例表原文摘录）

> 完整逐用例表由引擎写入 `.tools/deepseek-f4a-chain-fix/final-f4a-evidence.md`
> （与 `t58-f4a-evidence.md` 同内容，SHA-256 `6ad9eece…f06cb00`）；本节只列与本轮直接相关的行。

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f4a_chain_conduction | T58-A：Q04 子救援快照的范围内错位游标、归属键删除、现存错误父引用必须原子拒绝 | **114** | 通过 |
| test_f4a_chain_conduction | T58-B：Q05 初始救援快照的资格字段删除／类型错误／上下文不一致必须原子拒绝 | **104** | 通过 |
| test_f4a_chain_conduction | T47-B：传导中间目标被完全防止（阶段夹具契约验证）→ 不重置且后续继续（本轮 +4） | 33 | 通过 |
| test_f4a_chain_conduction | T56-A：初始救援 NEED_INPUT 中导出并在新规则对象恢复 | 19 | 通过 |
| test_f4a_chain_conduction | T56-B：传导子救援 NEED_INPUT（初始者已死亡）中导出并恢复 | 25 | 通过 |
| test_f4a_chain_conduction | T56-C：传导调度上下文与旧 schema 篡改一律原子拒绝 | 20 | 通过 |

T58-A／T58-B 逐变体断言 `ok=false`、`session=null`、`problems` 非空、原会话完整指纹不变、
原待答请求 ID／令牌不变，并在「原会话当前状态」的独立恢复副本上真实答复同一救援请求
（`accepted=true`）证明仍可继续；有效对照（子救援 `[2,3,5,4]`、初始救援 `[3,2,5,4]`）与
合法资格 `false`、完全防止路径、初始者已死亡均仍可恢复。逐项结果见
[补验材料](F4-A_铁索传导快照校验定向修复与补验材料_v1.0.md) 第 5 节。

### 4.3 修复后反例行为（GPT 复现入口派生运行，原文摘录）

```text
SNAPSHOT_PROBE {"variant":"valid_child","ok":true,"problems":[],"damage_targets":[2,3,5,4],...}
SNAPSHOT_PROBE {"variant":"in_range_cursor","input_cursor":4,"ok":false,"problems":[
  "传导调度帧 30 的真实已检查进度 0 与检查游标 4 不一致（游标必须等于真实已提交前缀长度）",
  "传导调度帧 30 的检查游标 4 指向席位 4，与活动子帧席位 3 不一致",
  "传导调度帧 30 的分派环索引 0 与检查游标 4 不一致"]}
SNAPSHOT_PROBE {"variant":"missing_child_owner","ok":false,"problems":[
  "传导调度帧 30 的活动子帧 31 缺少必需归属／上下文字段 chain_origin_frame_id"]}
SNAPSHOT_PROBE {"variant":"wrong_parent","ok":false,"problems":[
  "传导调度帧 30 的活动子帧 31 实际父帧为 27（应为调度帧 30）"]}
SNAPSHOT_PROBE {"variant":"valid_initial","ok":true,"problems":[],"damage_targets":[3,2,5,4]}
SNAPSHOT_PROBE {"variant":"missing_initial_qualification","ok":false,"problems":[
  "伤害帧 27 已进入传导阶段（步骤 7）但缺少已捕获的传导资格 chain_qualified（不得默认成 false）"]}
ORIGINAL_UNCHANGED true
# 退出码 0；stderr 中无 SCRIPT ERROR / Parse Error / Compile Error
```

修复前同入口实测（GPT 冻结证据）：`in_range_cursor`／`missing_child_owner`／`wrong_parent`／
`missing_initial_qualification` 四项均为 `ok=true` 且 `problems` 为空，续跑分别漏掉席位 5、4／
退化为 `applied_amount=-1`／接受错误归属／把伤害序列变为 `[3]`。GPT 原文与结果文件保持逐字节不变
（SHA-256 见补验材料第 3 节），本轮使用派生副本，不覆盖历史证据。

### 4.4 引擎输出与资源残留（原文摘录）

```text
# F4-A 全量（.tools/deepseek-f4a-chain-fix/f4a-stdout.txt / f4a-stderr.txt）
套件数：25，用例数：232，断言数：3425
通过用例：232，失败用例：0，失败断言：0
运行期错误：0
结论：全部通过
# 退出码 0

# 结构／API（lint-stdout.txt / api-stdout.txt，stderr 均为空）
FILES=110 LINES=34143 PROBLEMS=0
FILES=110 PRELOADS=352 PROBLEMS=0

# stderr 诊断（与规则代码无关，逐项如实记录，不表述为「无任何告警」）
ERROR: Could not create directory: 'C:/Users/<用户>/AppData/Roaming/Godot/app_userdata'.
ERROR: Error attempting to create data dir: .../sgs_rule_kernel.
ERROR: Could not create directory: 'user://logs'.
ERROR: Failed to open log file for writing: user://logs/godot.log
ERROR: Failed to read the root certificate store.
WARNING: 74142 ObjectDB instances were leaked at exit (run with `--verbose` for details).
ERROR: 41 resources still in use at exit (run with --verbose for details).
```

### 4.5 本轮改动文件完整 SHA-256

| 文件 | SHA-256（修复后） |
|---|---|
| `src/rules/settlement/chain_conduction_frame.gd` | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` |
| `src/rules/state/session_snapshot.gd` | `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43` |
| `src/rules/settlement/frame_codec_registry.gd` | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` |
| `tests/unit/test_f4a_chain_conduction.gd` | `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b` |

其余 116 个冻结指纹文件逐字节不变（`round-changes.json`：116 unchanged／4 changed／0 missing）；
`src/version_declaration.gd`、`src/data/f2_enums.gd`、`tests/fixtures/f4a_chain_scheduler_stage.gd`
与全部牌表／data 未改，协议／内容／schema 版本未递增。

## 5. Q06 固定上下文一致性补修轮实测证据（HANDOVER-F4-A-CHAIN-FIX-001 v1.1）

### 5.1 真实运行结果（本轮，修复后）

| 入口 | 命令 | 套件 | 用例 | 断言 | 失败 | 运行期错误 | SCRIPT/Parse/Compile | 退出码 | ObjectDB／资源残留 |
|---|---|---|---|---|---|---|---|---|---|
| F4-A 全量（含 F1～F3） | `godot --headless --path <根> --script res://tools/headless/run_f4a_tests.gd -- <证据>` | 25 | **233** | **3568** | 0 | 0 | 0 | 0 | 82200／41 |
| F3 回归（含 F1／F2） | `godot --headless --path <根> --script res://tools/headless/run_f3_tests.gd -- <证据>` | 18 | 177 | 2186 | 0 | 0 | 0 | 0 | 38663／40 |
| Q06 派生复现入口 | `godot --headless --path <根> --script res://.tools/deepseek-f4a-q06-fix/probe_q06_fixed_context_derived.gd` | — | — | 5 反例 `ok=false`＋2 对照 `ok=true`（不计入正式断言） | — | 0 | 0 | 0 | 2374／29 |
| 冻结指纹核对 | `python .tools/deepseek-f4a-q06-fix/verify_q06_fingerprint.py` | — | — | 120＝118 不变／2 变化／0 缺失；他方（GPT／Gemini）证据与探针 7/7 不变 | — | — | 0 | 0 | 不适用 |
| 结构检查 | `python tools/checks/lint_gdscript_structure.py` | — | — | `FILES=110 LINES=34534 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |
| API 检查 | `python tools/checks/check_gdscript_api.py` | — | — | `FILES=110 PRELOADS=352 PROBLEMS=0` | — | — | 0 | 0 | 不适用 |

历史对照（仅对照，不作为本轮结果）：修复前 F4-A 25／232／3425、F3 18／177／2186。
本轮净增 **1 用例／143 断言**（T58-C）；**未删测、未跳测、未弱化任何既有断言**。
完整输出原文：`final-f4a-stdout.txt`／`final-f4a-stderr.txt`、`final-f3-stdout.txt`／`final-f3-stderr.txt`、
`execution-results.json`。

### 5.2 本轮新增用例（引擎生成逐用例表原文摘录）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f4a_chain_conduction | T58-C：Q06 固定上下文一致性——合法类型／枚举但上下文冲突必须原子拒绝 | **143** | 通过 |
| test_f4a_chain_conduction | T58-A：Q04 子救援快照的范围内错位游标、归属键删除、现存错误父引用必须原子拒绝（保留） | 114 | 通过 |
| test_f4a_chain_conduction | T58-B：Q05 初始救援快照的资格字段删除／类型错误／上下文不一致必须原子拒绝（保留） | 104 | 通过 |
| test_f4a_chain_conduction | T47-B：传导中间目标被完全防止 → 不重置且后续继续（保留，含上轮 +4） | 33 | 通过 |

完整逐用例表由引擎写入 `.tools/deepseek-f4a-q06-fix/final-f4a-evidence.md`
（SHA-256 `9b7df210…c716654f`）。

### 5.3 修复后反例行为（GPT 复现入口派生运行，原文摘录）

```text
FIXED_CONTEXT_PROBE {"variant":"valid_initial","ok":true,"problems":[],...}
FIXED_CONTEXT_PROBE {"variant":"initial_attribute_swap","ok":false,"problems":[
  "伤害帧 27 的固定属性 chain_attribute=3 与本帧已提交伤害属性 attribute=2 不一致"]}
FIXED_CONTEXT_PROBE {"variant":"initial_card_swap","ok":false,"problems":[
  "伤害帧 27 的固定牌引用 chain_card_id=1 与本帧已提交牌引用 card_id=-1 不一致"]}
FIXED_CONTEXT_PROBE {"variant":"initial_qualification_false","ok":false,"problems":[
  "伤害帧 27 的传导资格为 false，但仍保留资格成立时的固定上下文 chain_origin_target_seat_id（已提交资格事实与捕获上下文冲突）",
  "... chain_source_seat_id / chain_attribute / chain_card_id / chain_base_amount ..."]}
FIXED_CONTEXT_PROBE {"variant":"valid_child","ok":true,"problems":[],...}
FIXED_CONTEXT_PROBE {"variant":"scheduler_attribute_swap","ok":false,"problems":[
  "传导调度帧 30 的固定上下文 attribute=3 与原伤害帧 27 的 chain_attribute=2 不一致",
  "传导调度帧 30 的活动子帧 31 的 attribute 为 2，与本批固定值 3 不一致"]}
FIXED_CONTEXT_PROBE {"variant":"child_source_swap","ok":false,"problems":[
  "传导调度帧 30 的活动子帧 31 实际来源席位 4 与本批来源 1 不一致"]}
# 退出码 0；SCRIPT ERROR / Parse Error / Compile Error 均为 0；全部变体 original_unchanged=true
```

修复前同入口实测（GPT 冻结证据 `fixed-context-results.json`，SHA-256 `624ed86e…f072b372`，
本轮核对未变）：上述 5 个变体均为 `ok=true` 且 `problems` 为空，分别造成后续变雷伤、
传导整体取消（`[3,2,5,4]`→`[3]`）、启动事件牌引用漂移、批次混合属性、实际来源／记录来源矛盾。
GPT 原文与结果文件保持逐字节不变，本轮使用**派生副本**（仅输出路径不同），不覆盖历史证据。

### 5.4 引擎输出与资源残留（原文摘录）

```text
# F4-A 全量（final-f4a-stdout.txt / final-f4a-stderr.txt）
套件数：25，用例数：233，断言数：3568
通过用例：233，失败用例：0，失败断言：0
运行期错误：0
结论：全部通过
# 退出码 0

# 结构／API（lint-stdout.txt / api-stdout.txt，stderr 均为空）
FILES=110 LINES=34534 PROBLEMS=0
FILES=110 PRELOADS=352 PROBLEMS=0

# stderr 诊断（与规则代码无关，逐项如实记录，不表述为「无任何告警」）
ERROR: Could not create directory: 'C:/Users/<用户>/AppData/Roaming/Godot/app_userdata'.
ERROR: Error attempting to create data dir: .../sgs_rule_kernel.
ERROR: Could not create directory: 'user://logs'.
ERROR: Failed to open log file for writing: user://logs/godot.log
ERROR: Failed to read the root certificate store.
WARNING: 82200 ObjectDB instances were leaked at exit (run with `--verbose` for details).
ERROR: 41 resources still in use at exit (run with `--verbose` for details).
```

F3 入口同项为 38663／40（与上一轮及 GPT 复跑一致）。本轮 F4-A 残留计数高于上一轮的直接来源是
新用例额外创建会话；同配置两次运行计数本身不同（80901／41、82200／41），**未定位全部泄漏根因**
（F4-L01／GAP-F4A-006 仍开放）。

### 5.5 本轮改动文件完整 SHA-256

| 文件 | 字节 | SHA-256（本轮修复后） |
|---|---|---|
| `src/rules/state/session_snapshot.gd` | 46158 | `d5edcd9418e677f7ce4546d9b8ae68147658f6275882232edfbea047c26fb307` |
| `tests/unit/test_f4a_chain_conduction.gd` | 124877 | `3bf4a0c3530c5ac067efc978cd10e58e6660539c61d4e37bddc6671d06fc2881` |

其余 118 个冻结指纹文件逐字节不变（`round-changes.json`：118 unchanged／2 changed／0 missing）；
`src/version_declaration.gd`（`a8c729b4…f261`）、`chain_conduction_frame.gd`
（`a6b5579c…b7a5c`）、`frame_codec_registry.gd`（`285016b8…e3bd9a`）与全部牌表／data 未改，
协议／内容／schema 版本未递增。证据文件完整哈希见
[固定上下文补修汇总](F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md) 第 11 节。

