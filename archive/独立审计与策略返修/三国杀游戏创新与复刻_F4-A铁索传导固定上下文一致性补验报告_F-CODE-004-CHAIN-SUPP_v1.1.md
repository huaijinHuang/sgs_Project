# 《三国杀游戏创新与复刻》F4-A 铁索传导固定上下文一致性补验报告

> 归档说明：本报告全文由需求方于 2026-10-02 在 GPT 聊天转交，并明确授权“如果没有请帮它记录”。GPT 整理终端换行、表格及路径后新增本文件；审计陈述与结论归属 Gemini。本文件不覆盖 v1.0，不把归档行为记为 Gemini 新增执行。GPT 自己的核对另见接收记录。

| 项 | 内容 |
|---|---|
| 报告编号与版本 | F-CODE-004-CHAIN-SUPP v1.1（增量补验报告，不覆盖既有报告） |
| 审计角色 | 本项目独立代码审计方（Gemini） |
| 审计日期 | 2026-10-02 |
| 被审对象 | F4-A／P-009 铁索传导快照定向修复，AUD-F4A-Q06 固定上下文一致性补修 |
| 执行依据 | HANDOVER-F4-A-CHAIN-FIX-001 v1.1；GPT 复验接收与二次分流 v1.0；B v1.3.3 §15.3；G v1.18 |
| 实施材料 | DeepSeek Q06 补修汇总 v1.0、更新的四件交付材料及本轮证据目录 |
| 执行原则 | 只报不改：Gemini 声明本轮未修改工程文件、证据与交付；不回写 PASS 至他方材料；不宣布 F4-A 最终验收；不放行 F4-B／C／F5／F6 |

## 0. 被验身份与工作区身份

被审对象是基于已验收 F2 提交 `3819788cb23be6084d78c911f7067be580bc8967`（docs(F2): 记录 HF-01/HF-02 修复、实测证据与复验材料）之上的未提交增量。

| 基线 | 版本 |
|---|---|
| 规则 | A v1.10 |
| 架构 | B v1.3.3，第15.3节传导（P-009）及第16章 |
| 缺口 | 工程声明 G v1.16，当前协调记录 G v1.18 |
| 补丁 | P-009 v1.0，继承 P-008 v1.0 |
| 协议／内容 | f4a-proto-1／content-f3-1 |
| 当前批次 | F4-A 规则补丁与统一交互 |

被验改动文件仅两项：`src/rules/state/session_snapshot.gd`、`tests/unit/test_f4a_chain_conduction.gd`。

## 1. 材料与哈希核对

Gemini 声明在隔离运行时环境对工程指纹、改动文件、生产锚点、他方证据和交付材料独立重算 SHA-256，不仅信任脚本输出。

### 1.1 两个被验改动文件

| 文件路径 | 大小（字节） | 转交报告完整 SHA-256 |
|---|---:|---|
| [src/rules/state/session_snapshot.gd](../../src/rules/state/session_snapshot.gd) | 46,158 | `d5edcd9418e677f7ce4546d9b8ae68147658f6275882232edfbea047c26fb307` |
| [tests/unit/test_f4a_chain_conduction.gd](../../tests/unit/test_f4a_chain_conduction.gd) | 124,877 | `3bf4a0c3530c5ac067efc978cd10e58e6660539c61d4e37bddc6671d06fc2881` |

上一轮冻结值：session_snapshot.gd 为 `f869241b4a3a05da0ebc66d4cb75ffeaa3c4d3caef976d673df5e74b9b1d6b43`；test_f4a_chain_conduction.gd 为 `e34cfbb83f02653c1d6720eae70b53180465f7772ff39f763a56a88688a7242b`。均为符合补修／补测范围的修改。

### 1.2 冻结指纹120项比对

以 `docs/技术架构与阶段交接/F4-A_铁索快照修复后核查工程指纹_2026-10-01.json` 的 files[] 为基线：118 未变、2 修改、0 缺失，无其他未登记工程改动。

### 1.3 核心生产未改锚点

| 文件路径 | 大小（字节） | 转交报告完整 SHA-256 |
|---|---:|---|
| [src/version_declaration.gd](../../src/version_declaration.gd) | 2,797 | `a8c729b4cef0136d887590016490621055c45500d8006830ff62262c9b41f261` |
| [src/rules/settlement/chain_conduction_frame.gd](../../src/rules/settlement/chain_conduction_frame.gd) | 25,864 | `a6b5579cf981075a0f8e245cba4b7b27ddfe44e061fa094ab51bdaa506cb7a5c` |
| [src/rules/settlement/frame_codec_registry.gd](../../src/rules/settlement/frame_codec_registry.gd) | 11,075 | `285016b8db4c431b9ca379ac211f7a0975f73be55f1c4b8d480818b977e3bd9a` |

三项均与冻结指纹逐字节吻合。

### 1.4 他方证据与探针7项

| 文件路径 | 大小（字节） | 转交报告完整 SHA-256 |
|---|---:|---|
| [独立审计与策略返修/三国杀游戏创新与复刻_F4-A铁索传导快照校验补验报告_F-CODE-004-CHAIN-SUPP_v1.0.md](三国杀游戏创新与复刻_F4-A铁索传导快照校验补验报告_F-CODE-004-CHAIN-SUPP_v1.0.md) | 29,257 | `2114966b1fddd4e00fc77d9b9527dc15f265810db3bb8961994336f68503687f` |
| [.tools/gpt-f4a-chain-fix-closeout/probe_fixed_context.gd](../.tools/gpt-f4a-chain-fix-closeout/probe_fixed_context.gd) | 3,708 | `fb66d2eb09ec7e44402cdb4ba3a02f0a8108efe0e871fe931e098e65ee915661` |
| [.tools/gpt-f4a-chain-fix-closeout/fixed-context-results.json](../.tools/gpt-f4a-chain-fix-closeout/fixed-context-results.json) | 50,890 | `624ed86e413f9cb4edd535da6c15cb91d315713b787f19ddba667cb1f072b372` |
| [.tools/gpt-f4a-chain-fix-closeout/fixed-context-execution.json](../.tools/gpt-f4a-chain-fix-closeout/fixed-context-execution.json) | 267 | `a51f0ed3a0a43adfc080e7ffc26667bc4bf2d3e0647dbe7f6b01eb14888496c9` |
| [.tools/gpt-f4a-chain-fix-closeout/execution-results.json](../.tools/gpt-f4a-chain-fix-closeout/execution-results.json) | 4,470 | `60d31cd26d9b42527bb9449fb622019b325e8c64f36f5cf5a23a3fce11737a47` |
| [.tools/gpt-f4a-chain-fix-closeout/original-probe-results.json](../.tools/gpt-f4a-chain-fix-closeout/original-probe-results.json) | 3,440 | `6fcefa61af33e8ecdf2bb5d57651f210c53c5753bf15f6a5506ee6944b234249` |
| [.tools/gpt-f4a-chain-fix-closeout/expanded-probe-results.json](../.tools/gpt-f4a-chain-fix-closeout/expanded-probe-results.json) | 6,826 | `2855a810e4828220cb1fc3d1df82687c19e04abfd31a8d06d8f710bcb86a6c69` |

7/7 项均与冻结期望吻合、未改动。

### 1.5 关键交付物与本轮证据

| 文件路径 | 大小（字节） | 转交报告完整 SHA-256 |
|---|---:|---|
| [技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.1.md](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_铁索传导快照定向修复交接_v1.1.md) | 4,555 | `6e0bef7747410ca7ed437f774dc83746f314a082aa1cef051077395748ea0bf5` |
| [技术架构与阶段交接/三国杀游戏创新与复刻_F4-A铁索快照修复复验接收与二次分流_v1.0.md](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F4-A铁索快照修复复验接收与二次分流_v1.0.md) | 10,081 | `d533122c577cc84cf94466f9ba84c6e2189bd9c083f092366f215a67d2edea20` |
| [技术架构与阶段交接/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_技术架构设计_B_v1.3.3.md) | 71,361 | `f273764b8ace4d167f4326a45b7e06c43c75b1cc8e851ee7e0939b372318377f` |
| [技术架构与阶段交接/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.18.md](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_规格缺口与补丁记录_G_v1.18.md) | 64,491 | `4fa89b3fef13351a7c07aeba49c911cc56c25f5e7c1f22bad3538f9d6834ad0c` |
| [技术架构与阶段交接/F4-A_铁索快照修复后核查工程指纹_2026-10-01.json](../../docs/技术架构与阶段交接/F4-A_铁索快照修复后核查工程指纹_2026-10-01.json) | 26,576 | `8575743b53aa48a908434534b45067948b46e9b88edccd9c313a5fbbddb88125` |
| [阶段实施与测试证据/F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md](../阶段实施与测试证据/F4-A_铁索传导固定上下文一致性补修汇总_v1.0.md) | 28,369 | `d1f6079a133269923e101cf1da7bcf61f7cfd90103cc640fd334e081eaed7f70` |
| [阶段实施与测试证据/F4-A_交付报告_v1.0.md](../阶段实施与测试证据/F4-A_交付报告_v1.0.md) | 43,750 | `a6e0807f0868a7c02daf544d0262ea7462cdcba4584c7b910f4cece98b177e33` |
| [阶段实施与测试证据/F4-A_实施记录.md](../阶段实施与测试证据/F4-A_实施记录.md) | 39,345 | `5e5576bb43dcd6f48f8864e130dc7a1847193fa60703af096bb9be1bfc025c72` |
| [阶段实施与测试证据/F4-A_证据_测试结果.md](../阶段实施与测试证据/F4-A_证据_测试结果.md) | 46,800 | `7fd6ba9a63cb98e7e6ed15354dcbbc1ee25299ed6d76d6054521aa7e1346a250` |
| [阶段实施与测试证据/F4-A_规格缺口清单.md](../阶段实施与测试证据/F4-A_规格缺口清单.md) | 24,374 | `41b4ade47f62af050626d6ad1cc4ead61f6b31bfb3e611d41b635010611c8c59` |
| [.tools/deepseek-f4a-q06-fix/probe_q06_fixed_context_derived.gd](../.tools/deepseek-f4a-q06-fix/probe_q06_fixed_context_derived.gd) | 4,569 | `9aa312bea5f0c226d3055a67b6997ebec4c7dc17ad2d57bc2e30d2b042659ded` |
| [.tools/deepseek-f4a-q06-fix/q06-fixed-context-derived.json](../.tools/deepseek-f4a-q06-fix/q06-fixed-context-derived.json) | 17,865 | `522e46d5da015ad38142ba74ee5c41dab2d9b2fec61215b54b0622a8592ccec2` |
| [.tools/deepseek-f4a-q06-fix/round-changes.json](../.tools/deepseek-f4a-q06-fix/round-changes.json) | 3,009 | `0fe14c06da544b2085ed754bb36412fd93fcaf5aef8709d40938f21a0d2dcfe5` |
| [.tools/deepseek-f4a-q06-fix/verify_q06_fingerprint.py](../.tools/deepseek-f4a-q06-fix/verify_q06_fingerprint.py) | 5,169 | `949ef4ba41e09f0548f4008acc608efd4978320ea10897f29ae21a4bd4a27dae` |

DeepSeek 四件材料均增加 2026-10-02 Q06 同步块，下方历史轮次保留。牌表、牌名定义、A/B/P、协议及内容版本无非授权修改。

## 2. Gemini 独立复跑实测

Gemini 声明独立完成五项入口：官方 Godot `Godot_v4.7.2-stable_win64_console.exe`，Python `C:/Users/junxu/.dsh/dsh-runtimes/dsh-primary-runtime/dependencies/python/python.exe`；指定 `winsta0\default`，分别捕获 stdout／stderr。

### 2.1 实测汇总

| 项目 | 入口 | 结果 | 失败／运行期／脚本错误 | 退出码 | ObjectDB／资源残留 |
|---|---|---|---|---:|---|
| F4-A，含F1～F3 | `godot --headless --path D:\sgs_Project --script res://tools/headless/run_f4a_tests.gd` | 25套件／233用例／3568断言 | 0／0／0 | 0 | 82200／41 |
| F3 | `godot --headless --path D:\sgs_Project --script res://tools/headless/run_f3_tests.gd` | 18／177／2186 | 0／0／0 | 0 | 38663／40 |
| 结构 | `python tools/checks/lint_gdscript_structure.py` | FILES=110 LINES=34534 PROBLEMS=0 | 无问题 | 0 | — |
| API | `python tools/checks/check_gdscript_api.py` | FILES=110 PRELOADS=352 PROBLEMS=0 | 无问题 | 0 | — |
| Q06派生复现 | `godot --headless --path D:\sgs_Project --script res://.tools/deepseek-f4a-q06-fix/probe_q06_fixed_context_derived.gd` | 5反例拒绝＋2有效对照恢复 | 0／0／0 | 0 | 2374／29 |

### 2.2 stdout摘要

F4-A 声明规则 A v1.10、架构 B v1.3.3、缺口 G v1.16、补丁 P-009 v1.0、内容 content-f3-1、协议 f4a-proto-1；全部通过。F3 全部通过，两入口失败用例、失败断言、运行期错误均0。

### 2.3 stderr与生命周期分列

Gemini 转交内容列出启动环境诊断：无法创建 `C:/Users/junxu/AppData/Roaming/Godot/app_userdata`、其下 `sgs_rule_kernel`、`user://logs`；无法写入 `user://logs/godot.log`；无法读取系统根证书库。

退出残留单独保留：F4-A 82200 ObjectDB／41资源；F3 38663／40；Q06派生2374／29。SCRIPT ERROR、Parse Error、Compile Error 均0。退出码0不替代对诊断与残留的记录，F4-L01保持开放。

## 3. Q06-A～E逐项判定

Gemini 对冻结证据中原先 ok=true 的五个单字段变体，判定当前全部 PASS：ok=false、session=null、problems可定位、原会话指纹不变，原请求可在独立恢复副本上答复。拒绝由上下文矛盾触发，非旧类型／枚举非法分支误拦。下列行号为转交报告提供的当前源码定位。

### Q06-A 初始 chain_attribute 火2→雷3

改后3为合法 THUNDER，原 attribute 仍2。session_snapshot.gd:833–843 拦截。定位原因：“伤害帧 27 的固定属性 chain_attribute=3 与本帧已提交伤害属性 attribute=2 不一致”。原会话、请求ID／Token保持，独立副本真实答复 accepted=true。

### Q06-B 已成立 chain_qualified true→false

false是合法布尔，成立上下文仍在。session_snapshot.gd:770–782 拦截，分别指出 `chain_origin_target_seat_id`、`chain_source_seat_id`、`chain_attribute`、`chain_card_id`、`chain_base_amount` 与资格false冲突。拒绝无半载入，原会话保留。

### Q06-C chain_card_id -1→现存实体ID1

1是合法整数和现存实体牌ID，原card_id仍-1。session_snapshot.gd:853–863 拦截。原因：“伤害帧 27 的固定牌引用 chain_card_id=1 与本帧已提交牌引用 card_id=-1 不一致”。原请求令牌保留，独立答复成功。

### Q06-D 调度属性火2→雷3

3为合法伤害属性，原伤害及活动子帧仍火。session_snapshot.gd:705–731（原伤害比对）及660–679（child_fixed比对）双侧拦截：调度attribute=3与原chain_attribute=2不一致，活动子attribute=2与批次固定3不一致。原会话无损。

### Q06-E 活动子通用source_seat_id 1→4

席位4真实存在、存活，子帧chain_origin_source与调度来源仍1。session_snapshot.gd:656–659 拦截。原因：“传导调度帧 30 的活动子帧 31 实际来源席位 4 与本批来源 1 不一致”。原待答请求保留。

## 4. 正向对照与未误拒

审计确认只校验持久化捕获事实，不从当前存活／横置状态反推。

1. 有效初始救援7901：test_f4a_chain_conduction.gd:1954–1974，恢复为新对象并完整续跑，伤害 `[3,2,5,4]`，Stage.authoritative_projection与不中断对照一致。
2. 有效子救援7903：2067–2083，恢复并完整续跑 `[2,3,5,4]`，权威投影一致。
3. 普通无属性伤害真实资格false：2010–2026，无成立专属键，ok=true，未被Q06-B误拒。
4. 完全防止前资格尚未捕获：1863–1890，寒冰剑扣血前询问可恢复；选弃牌替代后不扣血、不传导、保持横置。
5. 初始者已死亡、来源已阵亡合法性：1891–1907及校验实现，保存整数字段比对不读取alive或清理后的横置状态；初始者已死亡的子救援继续合法恢复。
6. 无实体牌引用-1：1950–1965，各层card_id=-1保持有效。
7. 子目标局部修正：session_snapshot.gd:632仅比对chain_base_amount，不强制子目标applied_amount等于批次基数，保留藤甲／白银狮子独立修正。

## 5. 断言强度与既有成果

### 5.1 原子拒绝的10项检查

_assert_atomic_rejection()逐变体检查：

1. outcome.ok=false。
2. outcome.session=null。
3. problems非空。
4. 原会话完整state_fingerprint等于拒绝前。
5. 原pending_request仍存在。
6. request_id不变。
7. token不变。
8. 原会话可独立导出／恢复为有效副本。
9. 副本请求context.reason为rescue_dying。
10. 副本真实答复accepted=true。

_assert_rejection_reason()进一步检查问题明细中的针对性语义片段，不仅在所有测试结束后抽查。

### 5.2 既有成果保留

| 成果 | 断言／内容 | 证据定位 |
|---|---|---|
| T50-A/B/C | 17／34／12；选牌恢复与池冲突拒绝 | tests/unit/test_f4a_harvest_pool.gd |
| T56-A/B/C | 19／25／20；救援恢复及旧schema拒绝 | test_f4a_chain_conduction.gd:1411–1456 |
| T58-A Q04 | 114；游标、归属、实际父引用与合法非零游标 | 1620–1744 |
| T58-B Q05 | 104；资格缺失、类型／上下文冲突、合法false | 1747–1907 |
| T47-B | 33；中间完全防止不重置，后续继续 | 318–382 |
| T46～T57 | 既有传导规则套件全部保留 | tests/unit/test_f4a_chain_conduction.gd |
| Q03 | 34；启动计划环与真实进度分离 | 1570–1618 |
| 导出local深拷贝 | local.duplicate(true)保留，文件哈希未变 | src/rules/settlement/frame_codec_registry.gd |

### 5.3 增量统计

基线25／232／3425，本轮25／233／3568，净增1用例T58-C、143断言。既有成果无删除／弱化。

## 6. 残余事项独立登记

1. 原N-2：终局victory／finished完整快照归F4-B，本轮最小恢复之外，不阻塞当前阶段。
2. 原N-6：step_once至终局后advance收尾短路，属运行器／调试工具治理。
3. GAP-F4A-002：正式牌集中传导子伤害完全防止端到端不可达，仍以MINOR开放；f4a_chain_scheduler_stage.gd明确为阶段夹具契约验证，不改变cause定义或冒称自然可达。
4. F4-L01／GAP-F4A-006：退出ObjectDB／资源残留保持开放；启动app_userdata／日志／证书环境诊断如实列出，退出0不等于无引擎警告。

本批NEED_INPUT恢复问题AUD-F4A-Q06已按本轮反例范围闭合，未推迟F4-B。

## 7. 结论与边界

Gemini确认 HANDOVER-F4-A-CHAIN-FIX-001 v1.1 的Q06-A～E定向补修与正反对照符合B v1.3.3 §15.3；断言真实、可定位，既有成果保留。通过结论限实际检查／反例范围，不扩展为所有可能构造快照的形式化保证。

Gemini不宣布F4-A最终验收；报告原门禁声明将需求方与总协调方GPT列为阶段验收协调方，不放行F4-B／C／F5／F6。GPT汇总核对后提请需求方审阅。

## 8. 未决项

本轮增量补验阻塞缺陷0、规则分歧0。Q06属于既有架构契约，无需新规则裁决。以上是需求方转交的Gemini报告归档，现提交GPT汇总核对。
