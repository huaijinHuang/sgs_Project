# 当前工作树的 Godot 入口

日期：2026-10-05。游戏规则与版本保持，本次仅调整运行工具。

## 引擎定位

`resolve_godot.ps1` 是批处理、PowerShell 测试包装器和 Python 证据/渲染工具的共同定位入口，按以下顺序查找真实可执行文件：

1. 环境变量 `SGS_GODOT_EXE`，允许绝对路径或相对于当前项目根的路径；设置错误时明确失败，不静默换用别的引擎。
2. 当前工作树的 `.tools/godot/Godot_v4.7.2-stable_win64_console.exe`。
3. 从当前工作树的 Git 元数据定位主仓库，复用主仓库 `.tools/godot/` 中相同版本的引擎。

不调用 PATH 中的 `godot.cmd`，不在源码中固定 D 盘主仓库路径。复用的是引擎可执行文件，工程 `--path`、存档和测试输出仍属于当前工作树。原有 Godot 4.7.2 不升级、不复制、不重新安装。

命令行/测试使用控制台引擎，保证 PowerShell 能等待退出并收集输出；试玩使用定位器的 `-Gui` 选项查找对应图形程序。显式 SGS_GODOT_EXE 应选择适合该入口的程序。

## 运行

在当前工作树双击 `开始试玩.cmd` 或 `打开项目编辑器.cmd`。

命令行先核对引擎：

```powershell
& .\tools\resolve_godot.ps1
& .\tools\godot.cmd --headless --version
```

指定其他安装位置时，传入真实 Godot `.exe`，不要传另一工程的包装脚本：

```powershell
$env:SGS_GODOT_EXE = 'E:\Godot\Godot_v4.7.2-stable_win64_console.exe'
& .\tools\godot.cmd --headless --version
```

## 测试

双击基础功能、F2、F5 或 F6 检查入口；自动运行使用 `--no-pause`：

```powershell
& .\检查基础功能.cmd --no-pause
& .\检查F2黄金路径.cmd --no-pause
& .\检查F5整局.cmd --no-pause
& .\检查F6三档AI.cmd --no-pause
```

基础/F2 输出位于当前工作树 `.local/environment-check/`，F5/F6 输出位于当前工作树 `.local/F5/` 与 `.local/F6/`。这些手工检查入口使用固定输出名，重复运行会刷新本地结果；需要保留每次证据时，用新的运行目录/名称：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_complete_target_tests.gd -EvidencePath res://.local/MyCheck/results.md -LogPath .local/MyCheck/engine.log
```

PowerShell 检查入口同时核对退出码、脚本错误和进程输出；指定证据路径时还必须在本轮更新该证据文件。空输出、缺失证据或遗留旧证据均不能通过。失败断言及证据写入警告会显示在终端，完整输出另存日志。相对证据路径以当前项目根解析。

Python 工具保持原命令参数，内部自动使用相同定位器；`run_engine_evidence.py` 保存 stdout/stderr 和执行元数据，它的退出码检查不代表截图、存档或其他产物已成功生成，这些产物须按对应套件核验。历史回放套件可能另需其指定版本的输入文件；本次没有改动这些游戏测试前置资产或历史证据。

如果 Codex 受限环境报 Windows DLL 初始化失败，而普通终端能运行，应保留诊断并在允许的本机环境复验。引擎未启动不能算游戏测试通过。

## 2026-10-05 实跑状态

Godot 4.7.2 的运行与缓存/证据写入入口已实跑验证。写入故障根因是主仓库两个引擎 exe 继承 Low 完整性标签；经用户精确授权，仅将两文件恢复 Medium 后，普通用户引擎进程回到 Medium，工作树、`.godot`、`user://` 三处写入读回成功。编辑器导入退出0、缓存生成，默认场景启动10帧后退出0，均无引擎错误。

引擎内容、所有者/组/DACL与目录权限保持。以后重建或替换引擎文件时，需复查新 exe 的完整性标签，因为上级目录仍保留原Low继承设置。见 [根因与已完成修复](../docs/技术架构与阶段交接/Godot写入失败_根因与修复方案_2026-10-05.md)。

基础牌表31项通过；F1为57/58、F2（含F1）为110/111，三个报告均已实际写入 `.local/environment-check`。基础/F2入口仍正确返回失败，原因是同一个已有随机源扫描断言；本轮未修改该测试或游戏代码。F5/F6尚未实跑。完整验收记录与原始证据见 [本轮入口修复报告](../docs/技术架构与阶段交接/工作树运行入口修复_2026-10-05.md)。

## 可复现调试基线

`debug_baseline.py` 按文件字节捕获当前源码、数据、场景、测试和工具，即使 detached HEAD 或存在未提交文件也能保留实际运行内容。它不修改 Git 分支、索引或主项目，不覆盖已有基线和运行目录。历史交付图片、引擎和本地存档/缓存不进入运行包；本轮整合前两边的完整安全快照另存 `.local/DebugBaseline/20261005-main-current`。

当前基线以需求方选择的主项目未提交代码为准，并保留工作树运行工具修复。版本身份和新回归结果见 [调试基线说明](../docs/技术架构与阶段交接/调试基线_2026-10-05/调试基线与复现说明.md)。

```powershell
python tools/debug_baseline.py verify docs/技术架构与阶段交接/调试基线_2026-10-05
python tools/debug_baseline.py run docs/技术架构与阶段交接/调试基线_2026-10-05 .local/DebugBaseline/replay-new
```

运行前后检查源码指纹；解压到新目录，在隔离副本运行。报告、存档和设置均写副本或新证据目录。引擎内容SHA-256须与捕获时相同。新失败、脚本异常、缺失证据及超时均保持失败，已知失败也不改写成通过。未来修复后应选择新目录捕获新基线：`python tools/debug_baseline.py capture .local/DebugBaseline/baseline-next`。
