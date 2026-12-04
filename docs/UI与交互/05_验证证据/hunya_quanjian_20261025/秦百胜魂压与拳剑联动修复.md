# 秦百胜魂压与拳剑联动修复

日期：2026-10-25。工作树：`C:/Users/junxu/.codex/worktrees/2b68/sgs_Project`，分支：`codex/project-development4`。

## 修复内容

拳剑原来直接建立虚拟杀结算帧，明确跳过魂压计数，因此即使魂压仍有次数，对方也能出闪。本次按反馈修正：每张拳剑杀声明时独立消耗一次剩余魂压次数，并将不可响应标记传入该张杀的结算帧。次数耗尽后恢复正常响应。

例如魂压剩余2次，则前两张拳剑杀不能被闪或八卦阵响应，后三张可以正常响应。藤甲免疫及其他伤害防止保持原有规则。拳剑仍不消耗普通杀次数或酒；每次实际命中才累计后续伤害。技能资料说明同步更新。

联动验证发现，拳剑第三至第五张杀的存档被通用目标游标校验拒绝。拳剑以 `target_cursor` 保存五次连击进度，而目标只有一人；现将该技能帧的游标合法上限限定为5，其他帧及其他秦百胜技能保持原校验。

## 验证结果

| 范围 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| 秦百胜规则 | 22 | 2856 | 全通过 |
| 秦百胜真实控件自动化 | 10 | 231 | 全通过 |
| F1–F4-B核心回归 | 291 | 6953 | 全通过 |
| 合计 | 323 | 10040 | 全通过 |

规则新增覆盖实际弃牌发动魂压后剩余1、2、5、6次的拳剑连击，逐张检查是否开放闪、真实闪的消耗、递增伤害、剩余次数，以及每张杀开始前存读档且不重复消耗次数。保留无魂压时五张杀均可闪、取消、目标死亡停止、普通牌、延时锦囊、五人和八人AI整局等原有覆盖。另检查八卦阵不能响应但藤甲仍免疫。

控件测试在1440×900及1100×800下，以合成鼠标输入点击实际魂压选牌、拳剑按钮、目标和确认控件。对方持有五张真实闪，断言只有第3、4、5张杀开放闪窗口，并在连击中途实际保存及加载。对方回答使用自动化夹具；本次未进行人工鼠标游玩或Android APK运行验证。

测试脚本使用现有音频释放辅助程序关闭画面并等待资源释放，最终日志无对象泄漏、脚本错误、解析错误或编译错误。三项日志均出现Windows引擎环境信息 `Failed to read the root certificate store`，修复前也有同样信息；该信息与离线规则结算无关，保留原始日志供检查。

## 复现命令

在该工作树使用 `tools/resolve_godot.ps1` 解析实际引擎，并明确传入本工作树 `--path`：

```powershell
$godot = & ./tools/resolve_godot.ps1
& $godot --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --script res://tools/headless/run_qinbaisheng_tests.gd -- res://.local/hunya_quanjian_20261025/rules
& $godot --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --script res://tools/headless/run_qinbaisheng_ui_tests.gd -- res://.local/hunya_quanjian_20261025/ui
& $godot --headless --path 'C:/Users/junxu/.codex/worktrees/2b68/sgs_Project' --script res://tools/headless/run_f4b_tests.gd -- res://.local/hunya_quanjian_20261025/core.md
```

本目录保存最终测试报告和引擎日志。修复前新增回归失败记录保留在 `.local/hunya_quanjian_20261025/before` 与 `before.log`。未提交Git，保留工作树内其他既有改动。
