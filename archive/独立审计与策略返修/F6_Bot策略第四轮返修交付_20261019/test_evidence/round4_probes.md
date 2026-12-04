# F6 Round 4 Bot Verification Probes

- 依据：Version registry v2-v6, Real save continuation, Information isolation, Malformed rejection
- 执行命令：`run_f6_round4_probes.gd`
- 结果：全部通过
- 套件数：1
- 用例数：5（通过 5，失败 0）
- 断言数：283（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| f6_round4_verification_probes | version registry resolution: v2, v3, v4, v5, v6 | 25 | 通过 |
| f6_round4_verification_probes | 5 seats v6 actual file save/load and next 30 ticks | 93 | 通过 |
| f6_round4_verification_probes | 8 seats v6 actual file save/load and next 30 ticks | 93 | 通过 |
| f6_round4_verification_probes | information isolation: hidden roles, hand cards, and draw deck mutations | 70 | 通过 |
| f6_round4_verification_probes | malformed snapshot rejection: cancelled_actions type safety | 2 | 通过 |
