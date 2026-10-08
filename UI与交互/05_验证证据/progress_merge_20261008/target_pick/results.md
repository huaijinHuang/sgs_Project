# 过河拆桥 / 顺手牵羊暗牌交互回归

- 依据：real UI signals and hidden hand projection
- 执行命令：`run_target_pick_ui_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：10（通过 10，失败 0）
- 断言数：884（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| target_pick_ui | 5 seats / 8 blind pick, secrecy, save/load and stale clicks | 80 | 通过 |
| target_pick_ui | 5 seats / 8 public equipment and judgment selection | 45 | 通过 |
| target_pick_ui | 5 seats / 9 blind pick, secrecy, save/load and stale clicks | 80 | 通过 |
| target_pick_ui | 5 seats / 9 public equipment and judgment selection | 45 | 通过 |
| target_pick_ui | 5 seats long hand scroll, next request, autoplay and lobby cleanup | 168 | 通过 |
| target_pick_ui | 8 seats / 8 blind pick, secrecy, save/load and stale clicks | 86 | 通过 |
| target_pick_ui | 8 seats / 8 public equipment and judgment selection | 57 | 通过 |
| target_pick_ui | 8 seats / 9 blind pick, secrecy, save/load and stale clicks | 86 | 通过 |
| target_pick_ui | 8 seats / 9 public equipment and judgment selection | 57 | 通过 |
| target_pick_ui | 8 seats long hand scroll, next request, autoplay and lobby cleanup | 180 | 通过 |
