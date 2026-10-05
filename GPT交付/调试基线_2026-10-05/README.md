# 当前版本与可复现调试基线

日期：2026-10-05（America/New_York）。需求方选择以主项目当前未提交内容为准。

**基线已经建立，当前版本尚有2个已知失败断言。**版本标识：`DBG-20261005-cd2f9f8bdf4b`。实际运行内容SHA-256：`cd2f9f8bdf4bdfacf48c9303617f569b8a07b28411d078607eb37d70504989c5`。捕获时间为2026-10-05 14:50:06 EDT（18:50:06 UTC），见 [manifest.json](manifest.json)。

## 版本身份与两份工作目录

| 项目 | 检查结果 |
|---|---|
| Git HEAD | `09bab7cc3d2ddacd6932b4adebf7e23e101bb4ac`，两边相同 |
| 主项目 | `D:\sgs_Project`，分支main，6个修改文件及2个新增未跟踪文件 |
| 当前工作树 | `C:\Users\junxu\.codex\worktrees\e49f\sgs_Project`，仍为detached HEAD，保留未提交改动 |
| 规则/补丁 | `A v1.10 + P-010 v1.0`；补丁声明`P-009 v1.0 + P-010 v1.0` |
| 核心架构 | `B v1.3.13`，实际运行包含主项目未提交的南蛮/万箭响应与公共牌展示增量 |
| 协议/内容 | `f4b-proto-1` / `content-f3-2` |
| UI | `A-UI v1.0`、`B-UI v1.1`、`C-UI v1.3`、`D-UI v1.0` |
| 引擎 | `4.7.2.stable.official.ed1daf0bf`；两程序内容哈希锁定，Medium标签修复已生效 |

版本声明并不能单独识别当前内容：主项目的未提交增量没有增加B版本号，本基线因此同时固定HEAD、dirty补丁、逐文件指纹和运行包。基线身份不能简写为“09bab7c已通过”。

## 安全保存与整合结果

整合前分别保存两边所有Git可见文件，包含未跟踪文件，核对采集过程中无并发修改。完整原始快照保留于 `.local/DebugBaseline/20261005-main-current/main_before` 和 `worktree_before`，各含文件包、状态、staged/unstaged补丁及指纹。

已在本目录 [recovery/](recovery/) 单独归档两边原未提交文件的字节副本、Git状态、HEAD和补丁，便于从原HEAD在新目录恢复。恢复动作必须在新副本进行；没有自动覆盖任何现有工作目录。完整原始文件包位于忽略的`.local`中；持久保存的dirty恢复包和最终运行包位于本交付目录。

主项目6个修改文件与工作树原12个修改文件没有路径重叠，先`git apply --check`再应用主项目补丁，新增两文件从主项目快照复制。引入了实际响应牌消耗/弃置、公共事件对象投影及UI牌说明改动；工作树入口、Godot定位与证据检查修复保持。详见 [integration.json](recovery/integration.json)。

8个引入文件与主项目内容核对一致；其中`trick_frame.gd`仅发生Git换行规范化，原始CRLF字节保留于恢复包。对照见 [integration_content_comparison.json](recovery/integration_content_comparison.json)。运行包固定的是整合后实际字节，避免仅凭相同HEAD推定两份工作目录完全相同。

整合后核对主项目1501个Git可见文件，内容差异0、Git状态保持；工作树HEAD、暂存区及原有运行工具内容保持。两边均没有commit、stash、reset、checkout、切分支或合并提交。详见 [preservation.json](recovery/preservation.json)。

## 运行内容与冷启动前置

[project.zip](project.zip) 包含239个运行相关文件：源码、数据、场景、测试、工具、工程配置和根启动脚本。保留原始字节及换行；逐文件SHA-256见manifest。历史交付图片、Godot可执行文件、`.godot`、旧存档和本地设置不进入包，已有历史版本回放输入不作为当前基线运行前置。

`tools/debug_baseline.py`从包恢复全新副本，核对引擎与源码指纹，所有测试产物写到副本或新证据目录。固定种子来自各现有测试：南蛮真实试玩用例`484789079`；UI整局为5人种子3、8人种子2；原型续玩也使用既有固定测试种子。

首轮干净恢复发现完整目标测试直接向`res://.local/F4-B`写盘，但该入口未创建父目录，导致`test_f4b_snapshot.gd:275`读取失败字典的`value`而发生脚本异常。基线运行器已仅补齐`.local/F4-B`父目录，保留`missing/subdirectory`负向测试路径不存在；没有修改游戏测试或放宽断言。首次快照、失败证据与源代码包保留于 [首次冷启动快照](../调试基线_2026-10-05_首次冷启动/manifest.json) 及 [run-01](run-01/summary.json)。最终包重新解压运行结果见run-02。

## 最终隔离副本实跑

| 检查 | 实际结果 |
|---|---|
| GDScript结构 | 192文件 / 43228行 / 0问题 |
| 跨文件接口 | 192文件 / 625 preloads / 0问题 |
| 牌表 | 31项校验通过，证据写出 |
| 南蛮/万箭实体响应回归 | 4套件 / 56用例 / 1008断言全部通过 |
| 完整目标及存档定向回归 | 7套件 / 112用例 / 2429断言全部通过 |
| F4-B全量（含F1/F2/F3/F4-A） | 28套件 / 290用例 / 6880断言；288通过，2个断言失败，退出1 |
| F6三档AI定向 | 19用例 / 81断言全部通过 |
| 座次与相关机制 | 7套件 / 80用例 / 2154断言全部通过 |
| 五人/八人原型、文件续玩 | 2用例 / 60断言全部通过 |
| 真实UI控件整局 | 4用例 / 6881断言全部通过；285次真人控制信号、283次公共牌展示 |
| 默认场景启动 | Compatibility渲染，10帧后退出0，无引擎错误 |
| 基线工具保护检查 | 3测试通过：字节恢复、拒绝覆盖/漂移、拒绝路径穿越 |

最终原生检查均无脚本错误、无缓存/证据写入错误、无超时。各检查存在覆盖重叠，不将用例数相加冒充独立用例总数。静态检查只检查结构与部分接口，语法和行为证据来自实际引擎运行。

南蛮回归在每个副本重复一次，4份报告SHA-256一致。补齐冷启动前置后，所有未变检查的摘要、失败明细和报告SHA-256与首轮一致；完整目标检查成功。详见 [repeatability.json](repeatability.json)。原始日志与报告为 [run-02/execution.json](run-02/execution.json)，证据文件SHA-256为 [evidence_hashes.json](evidence_hashes.json)。

## 已知失败与边界

1. `test_rng_shuffle`：扫描全部`src`，把`game_ui.gd`和`hero_pool.gd`中的UI随机选将调用纳入规则层禁用扫描。该失败已有历史记录，未在本轮缩小扫描范围。
2. `test_f3_resolution.gd:379`：旧断言仍要求`content-f3-1`，实际单一版本声明为`content-f3-2`。测试及版本声明与原HEAD一致，主项目本轮增量未改动它们。待结合已接受内容变更核对后修正过期用例，不能将生产版本倒退来消除失败。

详见 [F4-B完整失败报告](run-02/evidence/f4b.md)。基线运行器在这两项失败存在时仍退出1，`all_checks_passed=false`，不把“可复现”解释为“全部通过”。

本轮没有验收历史F5/F6轨迹、随机实验吞吐或独立Gemini复核。核心规则变更尚以B v1.3.13+dirty身份存在；正式发版前需核对架构/存档/回放兼容身份，并在将来的提交中记录实际源码版本。detached HEAD下的Git提交无法代替未提交内容快照，继续改代码前后应对照本基线指纹。

## 复现与分步验证

在当前工作树的PowerShell中使用已验证的Python：

```powershell
$py = 'C:\Users\junxu\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe'
& $py tools/debug_baseline.py verify GPT交付/调试基线_2026-10-05
& $py tools/debug_baseline.py run GPT交付/调试基线_2026-10-05 .local/DebugBaseline/replay-03
```

输出目录必须是全新路径。预期当前基线运行退出1，只有F4-B检查失败，详情是上述两项；AoE重复一致、其他检查通过且无原生错误。每步证据缺失、脚本异常、超时或源码/引擎漂移都应作为新的失败，不能混入历史已知项。

复现顺序固定为：结构与接口→牌表→南蛮响应→完整目标/存档→F4-B全量→AI→座次→原型续玩→真实UI整局→同种子南蛮重复→默认场景。产物默认是新目录中的`execution.json`、`summary.json`与`evidence`。对照本次run-02的摘要、失败明细与报告哈希；内存采样、进程路径和机器显示信息可随环境变化，不作为规则确定性指纹。

后续修复先在独立变更中处理两个已知失败，复验其定向入口和F4-B，再运行本基线范围；源码变化后选择新的基线目录捕获，不覆盖本次包或既有证据。当前工作树可以继续调试主项目这批最新未提交代码，主项目本身保持原状态。
