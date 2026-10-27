# 红莲魔尊完整对局验证

- 依据：正式开局，普通/困难、5/8人，逐席AI，独立存档恢复后继续至终局
- 执行命令：`run_honglian_match_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：4（通过 4，失败 0）
- 断言数：2670（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| honglian_complete_games | Honglian full game 5 normal | 357 | 通过 |
| honglian_complete_games | Honglian full game 5 hard | 255 | 通过 |
| honglian_complete_games | Honglian full game 8 normal | 1279 | 通过 |
| honglian_complete_games | Honglian full game 8 hard | 779 | 通过 |
