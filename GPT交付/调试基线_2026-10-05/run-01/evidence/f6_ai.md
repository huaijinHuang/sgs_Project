# F6 AI 定向功能自验

- 依据：A v1.10 / B v1.3.6 outer AI / difficulty-visible:2
- 执行命令：`run_f6_unit_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：19（通过 19，失败 0）
- 断言数：81（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| test_f6_ai | configuration rejects unknown difficulty and invalid delays | 7 | 通过 |
| test_f6_ai | three tiers protect publicly known ally including group attacks | 3 | 通过 |
| test_f6_ai | normal chooses wounded enemy rather than lowest card or seat | 1 | 通过 |
| test_f6_ai | quality tiers retain defensive card during discard | 3 | 通过 |
| test_f6_ai | public lord attacks infer tendency exactly once and persist | 5 | 通过 |
| test_f6_ai | hard tendency changes target preference using only public evidence | 1 | 通过 |
| test_f6_ai | own high-rank pin dian and public harvest value | 2 | 通过 |
| test_f6_ai | rescue friends and self, pass enemy or unknown rescue | 3 | 通过 |
| test_f6_ai | unsupported mode, wrong observer and unknown request fail explicitly | 3 | 通过 |
| test_f6_ai | controller snapshot tampering fails atomically | 19 | 通过 |
| test_f6_ai | secret identity changes do not change visible decisions | 3 | 通过 |
| test_f6_ai | registry preserves policy and rejects unknown AI | 4 | 通过 |
| test_f6_ai | nonblocking display delay leaves rules and input deterministic | 6 | 通过 |
| test_f6_ai | live wait snapshot resets wallclock and restores beliefs | 6 | 通过 |
| test_f6_ai | saved AI cursor and belief seats are checked against the restored session | 2 | 通过 |
| test_f6_ai | chain flags use the actual public array and exact discard counts | 3 | 通过 |
| test_f6_ai | unknown opposing card faces cannot affect projected AI decisions | 3 | 通过 |
| test_f6_ai | target option confirmation and judgment stay within visible candidates | 5 | 通过 |
| test_f6_ai | spy preserves the lord before duel and attacks lord in the final duel | 2 | 通过 |
