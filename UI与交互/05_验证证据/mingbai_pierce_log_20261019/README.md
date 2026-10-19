# 命败穿透清贵光环／尊雅的战况提示（2026-10-19）

## 背景

需求方试玩反馈：「玩的是芳菲仙子，明明还是第一轮，但是我的清贵光环却没有起作用，多个角色能对我造成伤害。」

对需求方本局存档 `.local/PlayablePrototype/slot1.json`（8 人身份局，1 号位主公芳菲仙子，保存于 2026-10-19 08:58:20）的权威事件流逐条解码后确认：

- 第 1 轮（第 1～7 回合）清贵光环实际生效 6 次：8 号【同风】、7 号【乐不思蜀】、7 号【雷杀】、6 号【过河拆桥】、6 号【万箭齐发】、5 号【五谷丰登】均被 `fairy_effect_prevented` 防止。
- 第 1 轮共 3 次实际伤害，**全部**紧跟在 7 号位监天塔主（反贼）发动【命败】之后：
  - 第 3 回合：6 号【雷杀】→ 命败（耐久 5→4）→ 芳菲仙子体力 4→3；
  - 第 7 回合：2 号【火攻】→ 命败（4→3）→ 体力 3→2；
  - 第 7 回合：2 号【杀】→ 命败（3→2）→ 体力 2→1。

现有实装与 `UI与交互/03_GPT实施/UI-19_监天塔主初版实装与自验_2026-10-13.md` 第 17 条一致：命败穿透响应、抵消、牌效免疫及伤害防止，包括芳菲仙子的清贵光环／尊雅。因此这不是清贵光环失效或结算错序。

需求方选择**保持命败优先规则不变，只强化战况提示**：在伤害结算处明确写出仙命技被命败穿透，避免玩家误以为技能失效。

## 改动

| 文件 | 内容 |
|---|---|
| `src/rules/skills/fairy_rules.gd` | 抽出 `protection_skill()`，统一返回当前生效的 `zunya`／`qinggui_guanghuan`；`prevent()` 行为不变。 |
| `src/rules/settlement/damage_frame.gd` | 命败强制命中且目标正处于仙命技保护时，记录 `PHASE_ACTION / mingbai_pierced_fairy`（目标、牌来源、保护的技能、效果类别、牌 ID）。 |
| `src/rules/observation/event_projector.gd` | 将新事件按公开战况白名单投影 `effect_kind`、`protection_skill`、`card_id`。 |
| `src/presentation/ui/battle_log.gd` | 新增战况行：「X 的【清贵光环／尊雅】被【命败】强制穿透，未能防止本次伤害。」 |

规则判定、AI 决策、命败耐久消耗、清贵光环／尊雅的原本防止逻辑均未改变。

## 实际战况输出

见 [battle_log_lines.txt](battle_log_lines.txt)，关键三行：

```
5号位（监天塔主）发动【命败】，消耗1点耐久，使本次伤害牌强制命中原目标；监天塔剩余耐久4/5。
4号位（芳菲仙子）的【清贵光环】被【命败】强制穿透，未能防止本次伤害。
3号位（测试席位3）以【杀·♠黑桃7】对4号位（芳菲仙子）造成1点普通伤害（体力 3→2）。
```

## 验证

命令（Windows PowerShell，工作树 `C:/Users/junxu/.codex/worktrees/2b68/sgs_Project`，Godot 4.7.2）：

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_jiantian_tests.gd
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_battle_log_ui_tests.gd
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_fairy_tests.gd
powershell -NoProfile -ExecutionPolicy Bypass -File tools/checks/run_headless_check.ps1 -Script res://tools/headless/run_zunya_self_effect_tests.gd
```

| 套件 | 用例 | 断言 | 结果 | 证据 |
|---|---:|---:|---|---|
| 监天塔主规则（含命败穿透清贵／尊雅日志断言） | 20 | 3528 | 全部通过 | [jiantian_results.md](jiantian_results.md) |
| 详细战况（含真实命败穿透清贵光环端到端用例与投影／格式化断言） | 11 | 261 | 全部通过 | [battle_log_results.md](battle_log_results.md) |
| 芳菲仙子规则回归 | 30 | 741 | 全部通过 | [fairy_regression_results.md](fairy_regression_results.md) |
| 尊雅自身牌效回归 | 7 | 216 | 全部通过 | [zunya_regression_results.md](zunya_regression_results.md) |

四个套件运行期脚本错误均为 0。

## 新增测试覆盖

- `tools/headless/run_jiantian_tests.gd` `_immunity()`：命败穿透芳菲仙子清贵光环（第 1 轮）与尊雅（第 2 轮）时，断言 `mingbai_pierced_fairy` 事件的目标、牌来源与 `protection_skill`。
- `tools/headless/run_battle_log_ui_tests.gd` 新增 `_mingbai_pierce_log()`：真实会话中 1 号位监天塔主、2 号位芳菲仙子（第 1 轮）、3 号位使用【杀】，经真实【命败】询问后断言目标掉血、战况出现穿透行，并在保存／载入后仍能重建该行；另在 `_skill_logs()` 与 `_edge_cases()` 覆盖事件投影与清贵／尊雅两种文本。
