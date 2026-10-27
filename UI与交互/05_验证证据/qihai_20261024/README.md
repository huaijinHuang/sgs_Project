# 气海老祖：正式武将接入与验收

2026-10-25 修订：“气海”后增加“乎”已改为强制执行，移除原可选询问；最新验证见 [强制增长修订](../qihai_required_hu_20261025/README.md)。下表与截图保留 2026-10-24 初版验收记录。

工作树：`C:\Users\junxu\.codex\worktrees\2b68\sgs_Project`；分支：`codex/project-development4`；起点：`7b30bee5c9288899dff8216de37a0d0feca2dc08`。本轮未提交。原有 Android、移动端和无懈界面等未提交改动已保留。

设计来源：用户提供的 `C:\Users\junxu\Desktop\角色设计\气海老祖.txt`，以及本次聊天补充与确认。

## 已采用的规则

- 正式武将 `qihai_laozu`，基础体力 5/5，方源势力，蛊杀世界观；分别归入八转篇、亚仙尊篇、方源篇。主公沿用模式的普通体力加成。
- x 为当时存活人数，包含本人；气海与绝计的全场目标均排除本人。
- 无量：手牌上限为当前体力加存活人数；摸牌阶段摸 `ceil(x / 2.0) + 3` 张。五人时摸 6 张，八人时摸 7 张。人数变化后即时重新计算。
- 气海：弃置 x 张可弃置的手牌，对所有其他存活角色使用一张虚拟杀，无距离限制、无视防具。记录这张杀实际造成伤害的目标；其余仍存活且有手牌或装备的目标，逐个提供清空或保留选项。宝物和判定区不在清空范围内；既有技能保护及不可弃置规则仍生效。
- 乎昂：开局从牌堆顶扣置 x 张实体牌为乎；气海完整结算后自动扣置一张，不能放弃。发动乎昂先选其他目标，再弃与乎等量的手牌；结算伤害前可再弃等量手牌使伤害增加乎的数量。无距离限制、无视防具、无需闪响应，但既有技能伤害防止仍可生效。乎昂不消耗乎。
- 气海与乎昂按各自弃牌费用发动，原文未设每阶段次数上限；视为使用杀仍记录使用次数并消耗已生效的酒增伤。
- 绝计：出牌阶段主动发动，须明确确认；取消保留限定次数和全部乎。确认后保存 y 与各目标朝本人计算的距离 z，弃置全部乎，各造成 `ceil(y / float(z + 1))` 点普通伤害。目标死亡或装备变化不改写已保存的伤害值。全部目标结算完，再直接阵亡，自己不进入濒死救援；胜负判定等待这一完整过程结束。绝计未声明无视防具，因此普通伤害修正仍适用；y=0 时没有额外的 1 点伤害。
- 乎只公开数量，扣置牌面保持隐藏。实体牌、数量、限定状态及技能帧均支持保存恢复；支持中途继续乎昂增伤选择、绝计目标间的伤害结算。

## 界面与集成

三个独立技能按钮按“气海、乎昂、绝计”排列。手牌不足、非操作窗口或绝计已使用时，对应按钮保留显示并禁用；提示包含费用、可取消的选择及绝计阵亡后果。武将牌公开显示乎的数量与绝计状态，虚拟杀进入中央展示区，战况使用中文技能名称。选将保持原来的随机五选一，没有强行加入气海老祖。

已接入武将目录、初始化、摸牌及弃牌阶段、主动动作校验、杀与伤害流程、阵亡清理、胜负流程、公开投影、AI、技能帧注册、存读档。旧版六名武将目录的已知 LF/CRLF 指纹可恢复；其他未知内容变化仍被拒绝。

验证中同时修复：选牌请求未拒绝重复实体牌；UI 延迟绑定使用实例 ID 触发既有源码检查（改用弱引用）；AI 距离计算中“大宛、紫骍”的牌名与正式数据不一致。截图检查修正了气海清空提示中的编号，使其使用界面显示的座次。

## 最终验证

| 验证 | 用例 | 断言 | 结果 |
|---|---:|---:|---|
| [气海老祖规则](run_qihai_tests/results.md) | 14 | 3185 | 全部通过 |
| [真实控件与截图](ui_final/results.md) | 13 | 300 | 全部通过 |
| [F1–F4-B 全量回归](f4b_results.md) | 291 | 6950 | 全部通过 |
| [薄青回归](run_boqing_tests/results.md) | 17 | 3289 | 全部通过 |
| [秦百胜回归](run_qinbaisheng_tests/results.md) | 17 | 2250 | 全部通过 |
| [原有正式武将 AI](run_official_heroes_ai_tests) | 9 | 109 | 全部通过 |
| [随机五选一](selection/results.md) | 2 | 938 | 全部通过 |
| [桌面和移动端布局](mobile/results.md) | 12 | 187 | 全部通过 |

规则测试包含五人、八人普通/困难 AI 完整对局，以及开局乎、动态存活人数、重复或伪造弃牌、取消、群体防具穿透、闪避后的可选清空、技能保护、乎昂可选增伤与剑遁防止、绝计分母和取整、主公先死亡后的完整结算、零乎、中途恢复、旧目录存档恢复。

UI 验证为 Windows 上用合成鼠标点击真实控件，覆盖 1440×900、1100×800 和 1280×720 的移动端界面配置；不等同于人工鼠标试玩或 Android 真机验证。存读档、技能按钮、选牌、选目标、清空选择、扣置乎、绝计取消和确认均经控件操作验证。最终日志扫描未发现脚本错误、引擎错误、警告或泄漏；F4-B 的 20 轮生命周期检查对象增量为 0。

## 截图

- [三个主动按钮](ui_final/qihai_three_buttons_1100x800.png)
- [移动端界面配置](ui_final/qihai_three_buttons_1280x720.png)
- [气海清空选择](ui_final/qihai_clear_1100x800.png)
- [乎昂额外弃牌增伤](ui_final/huang_boost_1440x900.png)
- [绝计确认](ui_final/jueji_confirm_1100x800.png)
- [武将录四技能](ui_final/qihai_skills_gusha_fangyuan.png)

## 复现

在本工作树运行，使用 `tools/resolve_godot.ps1` 解析到的真实 Godot 4.7.2，并显式指定本工作树 `--path`。本轮把 `APPDATA` 和 `LOCALAPPDATA` 指到 `.local/qihai_runtime` 下的 Roaming 与 Local，避免沙箱下写入系统用户目录失败。

```powershell
$engine = & ./tools/resolve_godot.ps1
& $engine --headless --path $PWD --script res://tools/headless/run_qihai_tests.gd -- res://.local/QihaiRecheck
& $engine --path $PWD --rendering-method gl_compatibility --audio-driver Dummy --script res://tools/headless/run_qihai_ui_tests.gd -- res://.local/QihaiUIRecheck capture
& $engine --headless --path $PWD --script res://tools/headless/run_f4b_tests.gd -- res://.local/QihaiF4BRecheck.md
```
