# 气海老祖规则验证

- 依据：5/5 方源；存活人数、排除自己、两式括号与向上取整；实体乎与快照
- 执行命令：`run_qihai_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：15（通过 15，失败 0）
- 断言数：3208（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| qihai_laozu | catalog, opening physical Hu and private faces in 5/8 seats | 222 | 通过 |
| qihai_laozu | Wuliang ceil(x/2)+3 draw and health+x hand limit update with deaths | 12 | 通过 |
| qihai_laozu | three legal actions, exact/duplicate/foreign costs rejected and cancellation safe | 14 | 通过 |
| qihai_laozu | one global virtual Slash, armor ignored at every seat, missed targets individually cleared | 30 | 通过 |
| qihai_laozu | Hu gain is automatic once per Qihai, including after restoring an old optional prompt | 27 | 通过 |
| qihai_laozu | skill/card protection prevents both Qihai damage and its discard effect | 12 | 通过 |
| qihai_laozu | Huang exact two-stage costs, forced hit, armor ignore, save/continue boost=false | 17 | 通过 |
| qihai_laozu | Huang exact two-stage costs, forced hit, armor ignore, save/continue boost=true | 17 | 通过 |
| qihai_laozu | forced hit still permits skill damage prevention | 8 | 通过 |
| qihai_laozu | Jueji ceil(y/(z+1)), distance frozen, damage before mandatory death lethal=false | 26 | 通过 |
| qihai_laozu | Jueji ceil(y/(z+1)), distance frozen, damage before mandatory death lethal=true | 38 | 通过 |
| qihai_laozu | Jueji explicit cancel and zero Hu boundary | 7 | 通过 |
| qihai_laozu | exact previous catalog saves import, arbitrary content changes still rejected | 4 | 通过 |
| qihai_laozu | visible-only AI skill costs/options and suicidal lord avoidance | 8 | 通过 |
| qihai_laozu | 5/8-seat normal/hard games progress with Qihai and legal public decisions | 2766 | 通过 |
