# 无懈窗口运行闪烁回归

- 依据：accepted-response gaps, real runner, persistent panel, history scroll and rendered frame fingerprints
- 执行命令：`run_nullify_flicker_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：10（通过 10，失败 0）
- 断言数：1235（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| nullify_live_handoff_stability | 5 seats human pass/use=false and foreign counter handoff | 226 | 通过 |
| nullify_live_handoff_stability | 5 seats human pass/use=true and foreign counter handoff | 231 | 通过 |
| nullify_live_handoff_stability | 5 seats real runner preserves panel through every AI pass | 61 | 通过 |
| nullify_live_handoff_stability | 5 seats long history keeps manual scroll across handoff and forced refresh | 49 | 通过 |
| nullify_live_handoff_stability | 5 seats real insertion still pauses outer chain while inner handoff stays full | 31 | 通过 |
| nullify_live_handoff_stability | 8 seats human pass/use=false and foreign counter handoff | 226 | 通过 |
| nullify_live_handoff_stability | 8 seats human pass/use=true and foreign counter handoff | 231 | 通过 |
| nullify_live_handoff_stability | 8 seats real runner preserves panel through every AI pass | 100 | 通过 |
| nullify_live_handoff_stability | 8 seats long history keeps manual scroll across handoff and forced refresh | 49 | 通过 |
| nullify_live_handoff_stability | 8 seats real insertion still pauses outer chain while inner handoff stays full | 31 | 通过 |
