# F1 分阶段 Git 提交脚本
#
# 用途：在正常的 Windows 账户下按阶段提交 F1 的工作成果。
# 背景：本次实施所用的受限进程无法写入 D:\sgs_Project\.git（该目录属另一账户所有），
#       因此由具备正常写权限的账户运行本脚本完成提交，或直接在 Git GUI 中按同样的
#       暂存清单与提交说明操作。
#
# 用法（在项目根目录执行，任选一种）：
#   pwsh -NoProfile -ExecutionPolicy Bypass -File tools\git_commit_f1.ps1
#   powershell -NoProfile -Command "Invoke-Expression (Get-Content -Raw tools\git_commit_f1.ps1)"
#
# 若本机执行策略禁止运行未签名脚本，可用第二种方式（不落盘、不触发签名检查）。
#
# 说明：只暂存各阶段相关文件；不执行 git push，不重写历史，不清理工作区。

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $root

function Invoke-Stage {
    param(
        [string]$Title,
        [string[]]$Paths,
        [string]$MessageFile
    )
    Write-Host "== $Title =="
    git add -- $Paths
    if ($LASTEXITCODE -ne 0) { throw "git add 失败：$Title" }
    git commit -F $MessageFile
    if ($LASTEXITCODE -ne 0) { throw "git commit 失败：$Title" }
    git --no-pager log --oneline -1
    Write-Host ""
}

# 阶段一：工程与数据层（卡牌定义/实体/160 张牌表/牌表校验）
Invoke-Stage -Title '阶段一：工程与数据层' -Paths @(
    'project.godot',
    'src/version_declaration.gd',
    'src/data',
    'data',
    'tests/fixtures/deck_expectation_from_a.json',
    'tests/fixtures/treasure_test_cards.json',
    'tools/checks/verify_deck_data.py',
    'tools/checks/lint_gdscript_structure.py',
    'tools/checks/check_gdscript_api.py',
    'archive/阶段实施与测试证据/F1_证据_牌表数据交叉校验.md'
) -MessageFile 'tools/commit_messages/stage1.txt'

# 阶段二：规则层状态、区域与随机
Invoke-Stage -Title '阶段二：状态与区域' -Paths @(
    'src/rules'
) -MessageFile 'tools/commit_messages/stage2.txt'

# 阶段三：测试套件与无界面入口
Invoke-Stage -Title '阶段三：测试与无界面入口' -Paths @(
    'tests/framework',
    'tests/fixtures/f1_fixture.gd',
    'tests/unit',
    'tools/headless'
) -MessageFile 'tools/commit_messages/stage3.txt'

# 阶段四：交付文档、缺口清单与入口索引
Invoke-Stage -Title '阶段四：交付文档与索引' -Paths @(
    'archive/阶段实施与测试证据',
    'docs/项目入口与版本索引.md',
    'tools/git_commit_f1.ps1',
    'tools/commit_messages'
) -MessageFile 'tools/commit_messages/stage4.txt'

Write-Host '全部阶段提交完成。'
