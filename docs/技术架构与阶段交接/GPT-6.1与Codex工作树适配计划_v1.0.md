# GPT-6.1 与 Codex 工作树适配计划 v1.0

日期：2026-10-05。项目：《三国杀游戏创新与复刻》。状态：原改造计划暂时搁置，尚未实施。

## 最新方向：继续使用 Codex 开发与调试

需求方说明：前期使用 Work 模式开发，接下来希望启用 Codex 接续现有项目；当前不需要 API，模型迁移适配暂时搁置。本计划以下内容保留为备选，不自动启动模型配置、API 接入、大规模目录调整或内核拆分。

近期顺序：在 Codex 选择现有本地项目与正确工作目录 → 核对当前 B v1.3.13 代码与规范 → 确认当前工作树的 Godot 运行入口 → 运行必要的基础/定向检查 → 根据实际 bug 复现、修复、回归。Work 阶段产出的代码与文件继续沿用。

本次确认 D 盘已有所需 Godot 可执行文件，当前工作树缺少包装器指定的本地副本；尚未修改运行入口。本次版本探测未返回结果，已中止，不将其记作环境验证通过。

本计划依据 OpenAI Docs 官方文档与当前工作树只读梳理。范围包括整个仓库文件清单、资源引用扫描，以及关键规则、AI、UI、存档、测试与工具入口的人工阅读；不是逐行完整审计，也没有重新运行游戏或宣称全量测试通过。本轮仅新增这份计划文档。

## 1. 目标与范围

将承担开发工作的 Codex/GPT 角色迁移到 GPT-6.1，建立可复现的工作树环境，使 Agent 能按“入口定位 → 依赖追踪 → 影响分析 → 定向测试 → 必要回归 → 证据交付”完成开发。

当前 `src/`、`tools/`、`data/` 与工程配置扫描没有发现 OpenAI SDK、模型请求或 OpenAI API 调用。游戏中的 AI 是本地控制器。因此本次主要迁移开发环境与协作契约。以后若增加大模型对战 AI，另立功能计划，不能将该功能混入开发模型升级。

完成标准是环境、导航、依赖与验证机制能够被实际使用，而不是只替换文档中的模型名称。自动分析能提升连带 bug 的发现率，但不能保证找到所有缺陷。

保留当前正式武将与相关 function 模块暂缓、吞吐优化暂缓的项目状态。结构治理不扩大为正式技能制作、联网或美术重做。模型升级本身不改变游戏规则、存档协议与已验收范围。

## 2. 当前工程事实与优先问题

### 2.1 基线

| 项 | 当前观察 |
|---|---|
| Git 基线 | `09bab7c`，提交说明为 `chore: checkpoint playable version B v1.3.13` |
| 工作树 | `D:/sgs_Project` 是 `main`；本次位于 `C:/Users/junxu/.codex/worktrees/e49f/sgs_Project`，detached HEAD；梳理前无工作区改动 |
| 仓库规模 | 1499 个 Git 跟踪文件；活动目录中 src 105、tests 51、tools 59、data 6、scenes 2 个文件 |
| GDScript | 活动目录共 190 个 `.gd`；37 个 `tests/unit` 套件都能在 `tools/headless/run*.gd` 中找到直接引用；这不表示有统一全量入口或运行覆盖充分 |
| 默认游戏入口 | `project.godot` → `scenes/game_ui.tscn`；旧原型为 `scenes/prototype_table.tscn` |
| 当前核心版本 | `src/version_declaration.gd`：规则 A v1.10 + P-010、核心 B v1.3.13、协议 f4b-proto-1、内容 content-f3-2；UI、原型、AI 分别有版本声明 |
| 引擎约定 | 工具包装器指定 Godot 4.7.2；`project.godot` features 声明 4.2。二者语义需要澄清，不能仅凭数字不同判定为 bug |
| 测试资产 | 已有 F1–F6、桃、五谷顺序、座次、完整目标、原型、UI 信号与整局等入口，应在现有资产上整合 |

### 2.2 确认存在的治理问题

| ID | 事实依据 | 影响 | 优先级 |
|---|---|---|---|
| ENV-01 | `.gitignore` 忽略 `.tools/`，当前工作树缺少工具脚本要求的 `.tools/godot/Godot_v4.7.2-stable_win64_console.exe` | 新工作树不能按现有入口直接运行 | P0 |
| ENV-02 | `tools/godot.cmd`、`tools/checks/run_headless_check.ps1`、多个 Python 证据/渲染脚本各自拼接同一引擎路径；PATH 中的 godot 包装器又固定指向 D 盘主仓库 | 工具解析分散；若用 PATH 容易误跑主仓库入口 | P0 |
| FIX-01 | `run_f6_random_regression.gd` 读取 `.local/F5/final/*_record.json`、`.local/F6Opt/games/results.json` 等 | 干净工作树缺少隐式前置输入；旧协议与新规则兼容范围需明确 | P0 |
| NAV-01 | 仓库未发现 `AGENTS.md`、根 README、项目 `.codex` 配置、统一测试清单或 CI 工作流 | 新会话需反复从大量历史材料推导当前状态 | P0 |
| DEP-01 | `src/ai/sessions/controller_registry.gd` 引用 presentation 的 player_controller；session_runner 引用 presentation 的 decision_codec | AI 会话与显示层耦合，不利于独立验证 | P1 |
| VER-01 | F5/F6 当前运行器的部分 Markdown 标题仍硬编码 B v1.3.5 / B v1.3.6；版本声明已有 B v1.3.13 | 新测试结果可能带旧身份；历史结论容易被错误扩大 | P0 |
| NAV-02 | session_kernel 与 frame_codec_registry 等文件头保留早期 F2/F4-A 范围说明，实际实现已跨多个阶段 | Agent 可能把历史范围误认为当前限制 | P1 |
| TOOL-01 | `verify_deck_data.py` 固定读取 `D:\三国杀军争160张牌堆完整花色点数表.xlsx`，默认输出指向历史交付报告 | 环境不可移植，运行时可能覆盖归档证据 | P1 |
| SIZE-01 | session_kernel 2711 行、session_snapshot 909 行、game_ui 810 行；部分测试/夹具更大 | 修改影响集中且难以导航，应在契约与回归建立后拆分 | P2 |

### 2.3 应保留的工程基础

规则层已有状态、区域、随机、结算栈、效果注册、观察投影、记录与快照划分；所扫描的资源字面引用没有发现规则层直接引用 AI/UI。已有测试框架检查未结束用例，运行包装器也会扫描脚本错误。已有独立审查、原始证据和版本门禁必须保留。

本轮提取 862 条去重后的 GDScript `res://` 字面资源引用，只能作为依赖索引原料，包含输入/输出路径，不能当作完整调用图。高扇入资源包括 f2_enums、card_enums、event_journal、zone_ids、full_session_snapshot，变更这些文件应扩大验证范围。

## 3. GPT-6.1 迁移方案

### 3.1 目标与配置

官方模型名称是 GPT-6.1 Sol，API ID 为 `gpt-6.1-sol`。官方 API 支持 low、medium、high、xhigh、max，默认 medium；不支持 none/minimal；工具调用使用 Responses API。[GPT-6.1 官方模型文档](https://developers.openai.com/api/docs/models/gpt-6.1-sol)

建议项目级配置的最小候选如下，实施时再按当前客户端有效配置核对：

```toml
# .codex/config.toml
model = "gpt-6.1-sol"
model_reasoning_effort = "medium"
```

这是拟议配置，尚未写入。CLI/IDE 的项目配置需要受信任项目；显式参数和其他高优先级设置可能覆盖它。桌面已有聊天应核对实际模型选择，新会话应记录实际生效模型，不能只凭文件判断迁移成功。[配置基础](https://learn.chatgpt.com/docs/config-file/config-basic)、[推理配置字段](https://learn.chatgpt.com/docs/config-file/config-reference)

保留当前有效推理档位作为比较基线；若原档位不可用，记录映射原因。medium 是常规候选，复杂内核修改比较 high；只在同任务评估证明确有收益时提升档位。Codex 客户端提供的档位与 API 参数不要混用。

### 3.2 文档与工作契约

1. 将活动开发角色写为“Codex 开发 Agent（GPT-6.1 Sol）”，将职责与模型名称分离。
2. 对协作手册发布增量/新版或迁移补充说明，更新当前角色映射；保留 GPT 制作、Gemini 独立审查的当前阶段授权和交付归属。
3. 规则 A 文档旧版及历史报告保持原发布身份；通过活动索引解释旧模型名称。不进行全仓库机械替换。
4. 根 `AGENTS.md` 给出当前事实源、代码入口、运行命令、完成标准和变更边界。长规则按链接读取，不把 A/B/C/D/G 全量粘入提示。
5. 面向任务的输入统一为：目标、复现、适用规则版本、允许改动范围、成功条件。输出统一为：修改原因、影响链、验证结果、剩余问题与证据位置。
6. 当前规划仅授权规划产物；以后明确要求修复时，Agent 可以完成范围内本地改动与相关验证。规则语义不明时登记具体缺口，不因常规可逆开发反复暂停。

根与分目录 `AGENTS.md` 要简短；Codex 按目录链发现指令，不会在根会话启动时自动注入所有子目录说明，因此根文件要显式指向相关模块说明。[AGENTS.md 官方文档](https://learn.chatgpt.com/docs/agent-configuration/agents-md)

### 3.3 开发模型验证

从同一提交在隔离环境中安排至少六项代表任务：新会话定位入口、桃的目标与救援影响分析、五谷顺序影响分析、借刀第二目标影响分析、存档字段变更的影响分析、复现一个已知历史 bug。复现任务使用适用的历史提交或专用夹具，不在活动分支故意引入缺陷。

比较原有效模型与 GPT-6.1：定位正确性、关联文件/测试召回、错误建议数量、完成验证率、人工纠正次数、耗时及可见用量。每项输出必须有具体文件、调用/数据关系和测试证据；不能只按文字是否流畅评分。若旧模型不可用，使用已有人工参考答案与已知缺陷作为基准，披露未做模型对照。

### 3.4 未来 API 接入时的条件项

只有发现或新增自建 OpenAI 请求代码时才执行：统一 model 配置；带工具的 Chat Completions 流程迁至 Responses；检查工具调用结果关联与多轮状态；清除不兼容的 temperature/top_p/logprobs 类参数；设定超时、重试、预算与结构化决策校验。不能将 API 参数塞入 Godot 本地 AI 控制器，也不为开发模型升级新增 API key 依赖。[官方迁移指南](https://developers.openai.com/api/docs/guides/latest-model)

## 4. 目标项目结构

优先新增导航与工具，保持现有 `res://src`、`scenes`、`data` 路径。历史证据暂时原地保留；大规模移动会影响交接链接、资源路径和指纹。

```text
README.md                         # 开始开发、试玩与测试
AGENTS.md                         # Agent 最小工作契约
.codex/config.toml                # 项目级模型候选配置
.codex/...                        # 桌面生成的 local environment 配置
docs/
  current-state.md                # 当前活动规范/状态/待验事项索引
  architecture.md                 # 层级、入口、状态写入权、关键调用链
  testing.md                     # 快测/全量/历史兼容/UI/复验说明
  worktrees.md                   # 创建、初始化、分支、handoff 与归档
  plans/                         # 分批实施与验证记录
tools/
  dev.ps1                        # 统一命令入口
  setup.ps1                      # 幂等初始化
  checks/                        # 已有检查 + 新增依赖/边界检查
  headless/                      # 保留当前测试运行器
  manifests/                     # 工具链、测试、输入资产与语义依赖清单
src/data/                        # 内容模型、枚举与加载
src/rules/                       # 权威规则与状态
src/application/                 # 经验证后迁入会话编排与控制协议
src/ai/controllers/              # 本地决策策略
src/presentation/                # UI 与显示适配
tests/                           # 保留现有套件与夹具
.local/<run-id>/                  # 每次运行独立输出，Git 忽略
docs/技术架构与阶段交接/ archive/阶段实施与测试证据/ archive/独立审计与策略返修/ docs/UI与交互/
                                 # 原有交付与证据身份保留
```

`docs/current-state.md` 是活动入口索引，字段引用原权威规范与代码版本，不复制规则形成第二事实源。`docs/项目入口与版本索引.md` 可保留为历史时间线，并链接到简明活动入口。交付路径沿当前约定，不因结构优化擅自迁移独立审查材料。

## 5. 改造清单

| 编号 | 优先级 | 改造内容 | 主要位置/产物 | 验收要点 |
|---|---|---|---|---|
| M01 | P0 | 固定迁移基线与活动规范清单 | 当前状态索引、基线 manifest | commit、规则/UI/AI版本、待验事项可核对 |
| M02 | P0 | 核实并配置 GPT-6.1 | 项目配置、会话有效配置记录 | 新会话实际模型正确；六项代表任务达标 |
| M03 | P0 | 增加 Agent 导航与工作契约 | README、AGENTS、模块说明 | 新会话能定位入口、事实源与验证命令 |
| M04 | P0 | 合并引擎/运行时发现逻辑 | setup、dev、现有包装器 | 全部入口使用同一个解析结果，不固定主仓库 |
| M05 | P0 | 工作树自动初始化 | `.codex` local environment | 干净工作树可执行 doctor、导入与快测 |
| M06 | P0 | 测试输入显式化 | suite/fixture manifests、输入恢复工具 | 依赖 `.local` 的套件可恢复；缺少输入明确失败 |
| M07 | P0 | 统一结果与版本身份 | runner、execution/results JSON | 动态版本、实际命令、工作树、源码hash可追溯 |
| M08 | P0 | 修复通过判定与证据覆盖风险 | 全部测试入口与包装器 | 脚本错误、零用例、超时、证据失败均非零退出 |
| M09 | P1 | 生成资源依赖与反向索引 | 新 checks 工具、生成 JSON/Markdown | 静态路径可解析，动态关系明确标记 |
| M10 | P1 | 生成变更影响与测试计划 | 语义依赖、suite manifest、dev affected | 关键业务影响链得到关联测试，不因无引用而跳过 |
| M11 | P1 | 建立架构边界检查 | boundaries manifest、checks | 规则不依赖 AI/UI；既有例外可见、禁止新增 |
| M12 | P1 | 内容/注册/序列化联检 | data、registries、records | 新字段、新帧、新效果需要配套契约与往返验证 |
| M13 | P1 | 单独整理过时活动说明 | 当前代码注释、活动文档 | 历史身份与当前职责清晰区分 |
| M14 | P1 | 接入 CI 的快测与分层回归 | 拟新增 `.github/workflows` | 干净 checkout 可重复执行、失败上传原始输出 |
| M15 | P2 | 抽离 application 控制协议 | session_runner、controller_registry、decision_codec/player_controller | UI/AI 共用契约；规则层依赖方向不反转 |
| M16 | P2 | 逐项拆分内核与快照/UI | session_kernel、session_snapshot、game_ui | 每批职责单一、行为/序列化兼容可对照 |
| M17 | P2 | 工作树交付与恢复演练 | 工作树手册、完整验证证据 | 双工作树隔离、handoff、恢复与新会话接续可用 |

### 5.1 工作树环境设计

引擎定位顺序建议为显式 `SGS_GODOT_EXE` → 工作树内便携文件 → 已登记并校验的共享引擎绝对路径。PATH 可作为 doctor 的候选发现来源，必须解开包装器、核实真实可执行文件及版本后才能运行；不能把主仓库包装器当作当前工程入口。

初始化采用工具链清单记录版本、文件hash、平台与获取方式；优先复用已有 Godot 4.7.2，避免本批同时升级引擎。Python/PowerShell 也要记录实际路径与版本；若需要 openpyxl 做原始表格校验，明确列为该套件依赖。设置脚本重复运行不覆盖存档、不改规则、缺少依赖明确诊断。

桌面 local environment 的 setup 调用仓库脚本，配置从桌面生成后检入 `.codex`，避免猜测配置格式。Actions 至少包含 Doctor、Play、Quick、Affected、Full、UI。[Local environments](https://learn.chatgpt.com/docs/environments/local-environment)

`.worktreeinclude` 只按需白名单复制小型、确实需要的忽略配置；本项目当前不需要复制 API 密钥。Godot 约 170 MB 的引擎应复用校验后的工具路径或缓存，不复制 `.godot`、旧存档和整棵 `.local`。本地工作树是独立文件副本，分支占用与忽略文件需要单独处理；同一分支不能同时占用两个工作树。[Git worktrees](https://learn.chatgpt.com/docs/environments/git-worktrees)

所有运行都显式传当前仓库 `--path`；测试 HOME/APPDATA 或引擎用户数据影响须在 doctor 与双工作树验证中实际确认。现有 res://.local 路径在源码运行时具有目录隔离性，继续保持并扩展 run-id；若以后用于发布包，再设计可写 user 数据目录及项目/工作树命名空间。

### 5.2 统一运行与证据

拟新增命令接口如下，尚未实现：

```powershell
pwsh -NoProfile -File tools/setup.ps1
pwsh -NoProfile -File tools/dev.ps1 doctor
pwsh -NoProfile -File tools/dev.ps1 quick
pwsh -NoProfile -File tools/dev.ps1 affected -Base <明确的基线提交>
pwsh -NoProfile -File tools/dev.ps1 full
pwsh -NoProfile -File tools/dev.ps1 ui
```

保留中文双击入口，但内部全部转调统一工具；自动运行无 pause，明确输出路径。现有结构/API 检查继续使用，补充 Godot 实际导入/解析验证；轻量正则检查不能代替编译与运行。

统一结果包含 run-id、commit、dirty diff hash、工作树根、引擎与运行时版本、实际命令、规则/内容/UI/AI身份、种子、输入证据hash、预期/实际套件与用例、断言/失败/未完成用例、退出码、超时、脚本错误、环境诊断、stdout/stderr、截图与存档hash。

环境告警独立分类并保留原文；脚本错误绝不过滤。通过条件须同时满足进程成功、无脚本错误、全部要求用例完成且至少有效执行、断言通过、必需产物存在。未跑项目记录 NOT_RUN，缺前置资产记录 BLOCKED，不能都写 PASS。

旧 F5/F6 报告与旧指纹不改。当前 runner 用 `VersionDeclaration` 生成实际运行身份，同时另记 fixture/历史基线来源版本。旧 `.local` 输入先恢复到新 run-id 下，用真实hash核对，再执行与当前版本相容的测试；拒绝旧存档也可能是正确的门禁结果，应按兼容矩阵判断。

### 5.3 依赖追踪与连带 bug 检查

第一层扫描：GDScript preload/load/字符串 extends、场景 ext_resource/脚本绑定、数据文件与文本 key、显式效果/帧/控制器注册。保留来源行号与关系类型；计算缺失路径、重复注册、循环、模块间依赖与反向引用。识别输出路径，避免误列为输入依赖。

第二层补充语义 manifest：规则条款/补丁 → 动作字段 → 候选生成/终验 → 输入编码 → AI/UI消费 → 日志/快照 → 关联套件。动态对象调用、Dictionary 字段、信号、运行时注册与存档 ABI 不能靠 grep 自动证明完整，必须有显式映射或实际运行契约测试。

第三层影响分析：从基线到工作区的 diff 收集提交、暂存、未暂存及相关新增文件；用反向依赖闭包与语义映射合并测试集合。每个建议测试输出触发原因。图过期、未映射文件或核心公共接口变化时回退扩大回归，不能给出空列表就认定安全。生成结果带 commit/hash并可复现，禁止手改生成图。

第四层运行验证：先构造能失败的最小复现，再修复，最后验证影响链上的消费方。候选集合与终验的一致性、UI/AI得到相同合法动作、保存/载入后候选不变、秘密投影不漏信息等是高价值契约。新增测试应验证可观察结果，不复制实现分支。

应支持的具体影响链：

| 变更触发 | 必须追踪的消费者 | 最低验证集合 |
|---|---|---|
| 桃的目标条件 | target_rule_evaluator/action_validator → AI/UI 候选 → dying 救援 → 保存恢复 | tao_self + F2 damage/dying + F3 basic + snapshot + AI + 真人选择 |
| 五谷顺序/池 | instant_tricks → multi_effect/子帧 → seat ring → 无懈/阵亡 → pool/日志/快照 | harvest_order + short_deck + F3 tricks + F4A harvest + snapshot + 五/八人 UI |
| 完整目标/借刀第二目标 | action_validator → decision_codec/selection → trick/slash → AI候选 → 快照 | complete_target + F3 tricks + halberd + snapshot + AI + target_choices真实鼠标 |
| 座次/回合环 | session_kernel → observation → opening/UI → public_tracker → 顺序牌效 | seat_numbering + turn_flow + harvest_order + 五/八人真实界面与整局 |
| 快照对象字段 | frame/effect/controller → registry → runtime_graph/session_snapshot → replay | F4B snapshot/control records + 序列化 + 待答载入 + 整局文件回放 |
| 内容数据/效果注册 | content_loader/validator → effect_id → target_rule → text → UI/AI | 数据交叉核对 + F1 + 对应牌效 + 内容加载完整性 + 整局 |

效果注册表已有显式 HANDLER_CLASS_TABLE，帧注册表已有 FRAME_SCRIPTS，runtime_graph_codec 已有保存字段表；在这些已有机制上做一致性检查，不另建与其竞争的权威注册系统。

### 5.4 渐进拆分

先抽离 UI/AI 共用的决策协议与控制器接口至 application，建立兼容入口，随后迁移会话编排。旧 presentation/prototype_session 的共用编排逐步上移，prototype 保留旧界面适配。任何 script 路径、get_script 白名单与快照识别变更都要一起核对。

session_kernel 先补职责地图，再按座次查询、选择协议/作用域、结算辅助、终局生命周期等独立职责逐批提取；host 外观接口先保持。不能把唯一规则推进/状态写入权散落到新服务。对象间回调遵守项目现有约束，不为了依赖图强行引入动态反射。

session_snapshot 按格式编码、兼容检查、图引用/字段验证拆分；game_ui 按大厅、选将、牌桌组件和交互适配拆分。记录 ABI 保持稳定；若确需协议变化，则作为单独行为/兼容变更，提供版本门禁与新旧矩阵，不能伪装成纯重构。

## 6. 风险与处置

| 风险 | 等级 | 处置与验证 |
|---|---|---|
| 工作树误调用 D 盘主工程或写入主工程产物 | 高 | 解析真实引擎、每次固定当前 --path、日志记工作树根；双工作树运行后检查两边 diff 与输入/输出路径 |
| 测试“通过”但脚本异常跳过后续断言 | 高 | 统一双流扫描 + 用例闭合/数量门禁；专用探针验证零用例、非零退出、超时、脚本错误与无法写证据 |
| 旧 PASS/旧版本被当作 B v1.3.13 当前结论 | 高 | 源码身份与 fixture 身份分开；仅复验实际运行版本；历史材料原地保持 |
| 历史轨迹在新候选集合下改变 | 高 | 先分离历史版本重放、当前规则基线、旧存档拒绝用例；确定性比较使用同规则/同策略/同输入，禁止无解释更新黄金值 |
| 调整类路径破坏序列化或 get_script 检查 | 高 | 每批检查 registry 与 runtime graph；待答存档往返、文件回放与旧版本门禁验证 |
| 依赖图漏掉 Dictionary 字段、动态方法与信号 | 高 | 图标注盲区；语义 manifest 与契约测试补足；未知影响回退全量/核心回归 |
| 候选增加导致 AI 抽样分布及计算耗时变化 | 中高 | 将候选正确性与 AI 策略表现分别评估；测枚举规模与长局耗时，不宣称已达100局/分钟 |
| 文件移动破坏中文 Markdown 链接/证据指纹 | 中高 | 第一轮保持历史路径；未来移动单独提供路径迁移表与旧链接入口，不改旧指纹 |
| 共享用户配置/存档导致跨工作树串扰 | 中 | run-id与存档槽位隔离；检查实际用户数据目录，验证并发设置/存档互不污染 |
| 中文路径、字符编码与截图环境差异 | 中 | 分别验证当前长工作树路径与含中文路径；UTF-8明确；UI在真实渲染环境执行并记录环境差异 |
| GPT-6.1 能访问但实际会话模型未切换 | 中 | 配置优先级/桌面选择核对；记录实际模型；不能把 API 可用性等同桌面账号可用性 |
| 重构与规则修正同时进行，无法归因 | 高 | 一个提交/批次只处理一个职责；纯重构与行为修改分开，失败回退到上一通过检查点 |

## 7. 分步实施与验证方案

以下时间是单名熟悉项目的实施者工作量估算，不是模型运行时承诺。完整实施约 10–18 个工作日，实际按第一轮环境与回归结果调整；先完成前四阶段即可获得可用的 Agent 开发基础。

| 阶段 | 工作与依赖 | 分步验证 | 放行条件 | 估算 |
|---|---|---|---|---|
| S0 基线 | M01；记录09bab7c与活动规范/待验范围 | 核对 tracked/source hash、关键版本、旧证据身份；列出全部runner及前置输入 | 基线与当前未验项目清晰，缺失输入已列明 | 0.5天 |
| S1 模型与导航 | M02/M03，依赖S0 | 新会话实际模型与指令发现验证；只读完成六项代表定位任务，保存人工参考 | 模型正确、事实源定位正确、没有因旧说明误判当前职责 | 0.5–1天 |
| S2 工作树环境 | M04/M05，依赖S0 | 干净工作树setup两次、doctor、真实Godot版本、编辑器导入/解析、基础F1；检查 --path 和引擎真实路径 | 幂等、无主仓库依赖写入、源码无意外变更；引擎解析通过 | 1–2天 |
| S3 验证统一 | M06/M07/M08，依赖S2 | 恢复夹具到独立run-id；快测、当前定向测试；失效探针；F1–F6与UI套件兼容分类 | 无虚假PASS；每套件有输入/输出与运行身份；当前新基线可冻结 | 2–3天 |
| S4 依赖/影响 | M09–M12，依赖S3 | 验证资源断链/注册缺失/非法跨层被检出；六条业务影响链映射；对已知历史bug验证关联测试召回 | 静态关系可追溯、语义盲区明确、未知变更扩大回归 | 2–3天 |
| S5 工程集成 | M13/M14，依赖S4 | CI干净checkout快测；当前工作树全量与渲染job；检查旧归档hash未变 | 本地与CI结果同身份可比、失败产物完整 | 1–2天 |
| S6 渐进重构 | M15/M16，依赖S5 | 每次抽离先定向后影响回归；核心变更做五/八人固定种子、真实待答存档续跑、文件回放和生命周期检查 | 纯重构同版本行为摘要/日志可比；协议变化另批处理 | 2–5天 |
| S7 开发演练 | M17，依赖S6 | 两工作树同种子隔离运行；合并后全量；新会话从文档接续；handoff/恢复检查忽略产物 | 环境、导航、依赖、验证、交付可端到端使用 | 0.5–1天 |

S0/S3 若遇历史基线与当前 B v1.3.13 不兼容，先登记不兼容类别与最小复现，不降低门禁。历史版本可在明确历史提交验证；当前 B v1.3.13 建立自己的基线。结构改造只与相同规则身份的前置基线比较。

### 7.1 分层测试安排

| 层 | 用途 | 实际入口/资产 | 通过判定 |
|---|---|---|---|
| L0 工具/静态 | 每次改动 | 现有lint_gdscript_structure、check_gdscript_api；新图/边界/版本检查；Godot实际解析 | 无阻塞问题；静态检查边界明确 |
| L1 内容与规则快测 | 环境或核心小改动 | run_deck_check、run_f1_tests、相关F2/F3套件 | 预期套件与用例全部执行，数据/区域/RNG不变量通过 |
| L2 连带定向 | 业务变更 | run_tao_self_tests、run_harvest_order_tests、run_complete_target_tests、run_seat_numbering_tests及关联套件 | 原失败复现先失败后通过；消费方结果一致 |
| L3 存档与整局 | 核心/AI/序列化修改 | F4B snapshot/control records、F5/F6、随机/优化相关入口 | 当前兼容矩阵、固定输入重复、保存载入续跑、实际文件回放通过 |
| L4 UI与秘密隔离 | 表现/候选/座次修改 | run_prototype_tests、run_prototype_ui_tests、run_ui_interaction_tests、target/seat渲染、terminal checks | 实际控件信号与鼠标可执行；五/八人；观察不泄漏私密字段；终局与托管/接管可用 |
| L5 集成复验 | 每批交付/合并后 | 去重后的统一full + 图/边界 + 必要UI | 被要求的集合全部完成；未跑项明确；原始证据和版本一致 |

UI截图必须来自实际游戏渲染，不能用示意图代替；有屏幕/渲染条件时执行，条件不足时标 NOT_RUN。套件在历史runner中有引用不等于已被当前full执行，统一入口须去重统计并报告未执行集合。

### 7.2 重点不变量

牌实例守恒与唯一归属；无非法区间/目标；输入令牌仅消费一次且过期输入被拒绝；权威状态只由规则层修改；私密信息只能通过观察投影访问；同种子同决策的规则行为可复现；待答保存/加载恢复候选、结算栈、RNG与控制器状态；阵亡跳位不重编号；终局收尾与资源关闭不追加游戏效果。

性能只要求重构后在同机器、同规则/策略、同工作负载下没有未经解释的退化。把耗时、候选数量、内存/对象净增记录为对照；不以本批结构治理宣布性能历史待验事项完成。

## 8. 回滚与交付

每阶段使用独立提交，必要时在 `codex/gpt61-worktree-*` 分支实施。工作树基准显式选择，不依赖默认分支恰好包含最新业务。无需为一份计划创建新分支或改当前 detached HEAD。

回滚以撤销单个改造提交/恢复上一通过检查点为主，不通过覆盖旧存档或旧审查材料回退。环境产物可重新生成；应保留需要的 `.local/<run-id>` 证据并按现有交付规范归档，然后再清理工作树。

每批交付至少提供：改造清单完成状态、设计/规则依据、diff、实际有效模型/工具链、影响图与测试选择理由、结构化结果、原始日志、必要截图/存档、hash清单、风险与NOT_RUN/BLOCKED项目、回滚点。Gemini独立审查报告保持其作者/版本身份；自验结果不得代替独立PASS与需求方最终验收。

## 9. 总体验收清单

- [ ] 任意干净工作树经过setup可运行当前项目，且重复setup安全。
- [ ] 全部入口使用当前工作树与同一已校验工具链，不隐式依赖D盘主仓库包装器。
- [ ] 新会话实际使用GPT-6.1 Sol，并从根导航定位当前规范、入口、模块与验证命令。
- [ ] 全部37个现有unit套件及其他UI/整局入口被manifest登记；每个集合有完整执行/未执行报告。
- [ ] 隐式历史输入变为可校验前置资产；旧协议拒绝与当前回归有独立判定。
- [ ] 依赖图支持正向、反向与架构边界检查；动态/语义关系和遗漏明确记录。
- [ ] 桃、五谷、借刀完整目标、座次、快照、内容注册六条影响链能选择关联测试并说明原因。
- [ ] 零用例、脚本错误、超时、缺证据等失败模式不会被记录为PASS。
- [ ] 内核拆分每批都有相同规则身份下的行为、存档、回放与生命周期验证。
- [ ] 双工作树存档、设置、日志、截图与测试产物互不覆盖，归档后可恢复所需证据。
- [ ] 历史报告/指纹保持，当前待独立复验与需求方验收状态没有被自动升级。

建议首批落地范围：M01–M08。先交付“可复现、可导航、可验证”的工程基础，再做依赖自动化与内核拆分。
