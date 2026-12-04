# 薄青初版验证证据

当前工程：b820 / `codex/project-development`；Godot 4.7.2。

- [规则：17用例、1787断言](rules/results.md)；[引擎输出](rules/engine.log)。五人AI对局4回合、八人26回合完成。
- [真实控件与GPU渲染：8用例、190断言](ui/results.md)；[引擎输出](ui/engine.log)。通过合成鼠标事件点击真实选将、手牌、选项和确认/放弃控件。
- [核心F1–F4-B：291用例、6947断言](regression/f4b/results.md)；[引擎输出](regression/f4b/engine.log)。包含F1、F2、F3、F4-A，不重复累加。
- [秦百胜规则](regression/qinbaisheng/results.md)、[龙公规则](regression/longgong/results.md)、[武庸规则](regression/wuyong/results.md)、[秦百胜控件](regression/qinbaisheng_ui/results.md)。
- [通用五人/八人整局UI：4用例、4491断言](regression/ui_interaction_complete/results.md)；[最终日志](regression/ui_interaction_complete/engine.log)。此项使用控件信号驱动，不能与专项合成鼠标事件验证混同。

最终控件截图共14张，覆盖1440×900、1100×800、五人/八人选将与入桌、技能详情、剑遁和拳剑。已检查原图中的六位候选、五项技能与剑遁提示。

![小窗口选将](ui/boqing_selection_5_1100x800.png)

![薄青技能](ui/boqing_skills_1100x800.png)

![剑遁实际选牌](ui/boqing_jiandun_1440x900.png)

重跑命令示例（在当前工程目录执行）：

```powershell
$engine = & ./tools/resolve_godot.ps1
& $engine --headless --path . --log-file "$PWD/.local/boqing_engine.log" --script tools/headless/run_boqing_tests.gd -- res://.local/BoqingRulesNew
& $engine --path . --rendering-method gl_compatibility --log-file "$PWD/.local/boqing_ui_engine.log" --script tools/headless/run_boqing_ui_tests.gd -- res://.local/BoqingUINew capture
```

GPU采集包含既有着色器缓存目录告警；最终专项与核心日志无脚本、解析或运行期错误。历史 `ui_interaction`、`ui_interaction_final` 为通用测试驱动尚未兼容新增正式武将时的诊断输出，不作为最终验收结果。
