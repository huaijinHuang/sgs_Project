# F4-B 控制器与记录：交付报告 v1.0

**实施归属：本报告由 GPT／Codex 总结；本次架构、编码和自验均由 GPT／Codex 代为实施，依据 AUTH-F4-B-001 一次性特许。文件按需求方要求存放于 阶段实施与测试证据，不表示 DeepSeek 参与或背书。Gemini 独立审查待执行，未登记阶段最终验收。**

日期：2026-10-02，America/New_York。继承 F4-A 已验收＋F4-L01 修复工作区；HEAD `3819788cb23be6084d78c911f7067be580bc8967`，本次未创建 Git 提交。此前未提交修改保留，通过历史指纹区分本次增量。

## 1. 范围与依据

A v1.10／P-009 v1.0；B v1.3.3 §16～17＋[F4-B 架构增量 B v1.3.4](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F4-B架构实施增量_B_v1.3.4.md)；G v1.24；协议 f4b-proto-1、内容 content-f3-1。授权见 [特许记录](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F4-B一次性特许与权责边界记录_v1.0.md)。新增架构未经 Gemini 审查，旧 PASS 只继承原范围。

已完成 SessionRunner／ControllerRegistry、Player／Scripted／BaselineAI、DecisionCodec／SelectionModel、ObservationBuilder／EventProjector、完整快照、类型保留落盘、成功输入记录及确定性回放。F4-C 表现树和动画、F5 五人／八人各20局、F6 三档 AI 不在本次范围；未实现选将界面，现有已装配的选将状态写入初始快照。

## 2. 可核查成果

| 检查 | 实施与证据 |
|---|---|
| F4-I04／I05 | 唯一调度、六种现有请求、共享只读预览、玩家等待／重复确认、非法零副作用、自动策略失败停止；旧 F4-A 信封／依赖／方天／雌雄用例保持 |
| F4-O01 | -1／权威类型／不存在席位拒绝，其它负值公共降级；本人复制数据、公开牌面；半提交拼点对 AI／旁观／请求／日志／投影隐藏，揭示后公开；无具体节点树故 metadata 动画检查留 F4-C |
| F4-R01 | 14个真实场景独立重建并与不中断对照续跑：决斗、过拆、顺手、火攻展示／弃牌、五谷、嵌套无懈、濒死、半提交拼点、判定与真实延时牌 handler、借刀、传导子濒死、雌雄选择；完成弹栈子结果、预算／回合交接、真实 CLEANUP／FINISHED 另测 |
| F4-R01 拒绝 | 未知版本／内容／类型、悬空／循环图、非法字段／游标／计数、过期请求、卡牌不可变内容和畸形值；F4-A 池／传导一致性反例继续拒绝；失败保留旧会话与 epoch |
| F4-R02 | 仅成功接受的规范输入入账；记录请求依赖及输入前后状态／事件／输入三摘要；文件回放不调用 AI，篡改版本／内容／输入／依赖及畸形结构拒绝并定位 |
| F4-L01 | 20 次创建、推进、成功读档与关闭循环，存活对象净增0；原生命周期回归保留；无退出 ObjectDB／资源残留告警 |

## 3. 实际验证

实施前基线：F4-A 26套件／240用例／5599断言通过，[基线日志](F4-B_证据_实施前F4-A基线.log)原样归档，不改历史交付。最终全量：**28套件／268用例／6235断言，268通过、0失败、0运行期错误、0脚本错误，引擎和外层检查均退出0**。本次新增2套件／28用例，包含全部既有 F1～F4-A 回归。

[测试明细](F4-B_证据_测试结果.md)、[最终原始输出](F4-B_证据_引擎输出.log)、[静态检查](F4-B_证据_静态检查.md)。结构和 API 检查均0问题。完整工程与证据 SHA-256 见 [冻结指纹](../../docs/技术架构与阶段交接/F4-B_工程与交付证据指纹_2026-10-02.json)。

最终命令（实际执行后将两个暂存文件逐字节归档至本目录，哈希相同）：

```powershell
& tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_f4b_tests.gd -EvidencePath res://.local/F4-B/final_tests.md -LogPath 'D:/sgs_Project/.local/F4-B/final_tests.log'
```

20循环 Godot 静态内存：基线 42035935 bytes，首样本 42294495，末样本 42303563，样本最小／最大 42292183／42305683；首末差 9068 bytes。样本保留原日志；这不是进程驻留集，也不将首轮分配及小幅波动宣称为绝对零内存增长。

## 4. 文件与兼容性

历史121项工程指纹中 116项未变、5项修改、0项缺失；新增18项工程文件。另增 `.gitignore` 的本批临时目录忽略规则及交付文书。工程增量清单：

- `src/data/f2_enums.gd`
- `src/rules/settlement/choice_request.gd`
- `src/rules/state/session_kernel.gd`
- `src/rules/state/session_snapshot.gd`
- `src/version_declaration.gd`
- `src/ai/controllers/baseline_ai_controller.gd`
- `src/ai/controllers/replay_controller.gd`
- `src/ai/controllers/scripted_controller.gd`
- `src/ai/sessions/controller_registry.gd`
- `src/ai/sessions/session_runner.gd`
- `src/presentation/controllers/decision_codec.gd`
- `src/presentation/controllers/player_controller.gd`
- `src/presentation/controllers/selection_model.gd`
- `src/rules/observation/event_projector.gd`
- `src/rules/observation/observation_builder.gd`
- `src/rules/records/canonical_codec.gd`
- `src/rules/records/full_session_snapshot.gd`
- `src/rules/records/record_writer.gd`
- `src/rules/records/runtime_graph_codec.gd`
- `src/rules/records/snapshot_codec.gd`
- `tests/unit/test_f4b_control_records.gd`
- `tests/unit/test_f4b_snapshot.gd`
- `tools/headless/run_f4b_tests.gd`

完整格式 f4b-session-1／f4b-runner-1／f4b-record-1／f4b-file-1、runtime-graph-1；嵌入既有 f4a-rule-snapshot-1 与逐帧字符串 schema，采用新版本声明，旧工程版本文件明确拒绝，不猜测迁移。内容文件未改。保存完整权威文件不向 AI／旁观者开放；公开信息用投影。

## 5. 保留事项与审查状态

Godot 中文目录写入失败与根证书读取诊断为既有环境项：本次直接中文输出尝试因证据写入失败正确退出1，原输出保存在 [失败记录](F4-B_证据_中文路径写入失败.log)。最终改用 ASCII 暂存并由外层原样归档；最终仍有根证书读取启动诊断，不宣称 stderr 无任何 ERROR。具体 UI／动画和整局性能未验证。简单基线策略稳定可复现，不代表高级对战能力。

[Gemini 架构与代码审查交接](../../docs/技术架构与阶段交接/三国杀游戏创新与复刻_F4-B架构与代码审查交接_v1.0.md)已准备。当前没有直连 Gemini 通道，尚未实际送达／收到独立报告；本报告是实施自验，不代写审查 PASS，不代需求方最终验收。后续任务恢复协作手册三方分工。
